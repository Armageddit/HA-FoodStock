"""FoodStock's authenticated REST API.

It is intentionally a small, self-contained FastAPI service suited to a Home
Assistant add-on.  All changes go through transactional server-side commands,
which also makes offline replay idempotent.
"""
import asyncio
import logging
import os
from base64 import urlsafe_b64decode, urlsafe_b64encode
from binascii import Error as BinasciiError
from collections.abc import Callable
from contextlib import contextmanager
from datetime import date, datetime, timedelta, timezone
from hashlib import scrypt, sha256
from hmac import compare_digest, digest as hmac_digest
from pathlib import Path
from secrets import token_bytes
from threading import Lock
from time import monotonic
from typing import Annotated, Literal
from urllib.parse import quote
from uuid import UUID

import httpx
import jwt
from fastapi import Depends, FastAPI, Header, HTTPException, Query, Request, Response
from fastapi.concurrency import run_in_threadpool
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from fastapi.staticfiles import StaticFiles
from pydantic import AfterValidator, BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import case, func, select, text
from sqlalchemy.exc import DataError, IntegrityError, OperationalError
from sqlalchemy.orm import Session

from app import homeassistant
from app.database import Base, SessionLocal, engine, wait_until_ready
from app.models import (Inventory, InventoryStatus, Product, ShoppingListItem,
                        ShoppingStatus, StorageLocation, Transaction, User, UserRole)

API_VERSION = "1.0.4"
DATA_DIR = Path(os.getenv("FOODSTOCK_DATA_DIR", "/data/foodstock"))
JWT_SECRET = os.getenv("JWT_SECRET", "")
DEFAULT_JWT_SECRET = "CHANGE-ME-use-a-random-secret-with-at-least-32-characters"
JWT_EXPIRES_HOURS = int(os.getenv("JWT_EXPIRES_HOURS", "168"))
LOGIN_ATTEMPTS, LOGIN_PAUSE_SECONDS = 5, 60
LOCK_SECONDS = 10  # Far longer than any booking takes. Nothing waits for another one without an end.
MAX_STOCK_TARGET = 100_000  # Below every barcode, which can end up in the wrong field when scanning.
MAX_IMAGE_BYTES = 10 * 1024 * 1024
EXTERNAL_IMAGE_SECONDS = 20
IMAGE_TYPES = {".jpg": "image/jpeg", ".png": "image/png", ".webp": "image/webp"}
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/token")

app = FastAPI(title="FoodStock API", version=API_VERSION, description="Private authenticated FoodStock API")
app.mount("/ui", StaticFiles(directory=Path(__file__).parent / "static", html=True), name="ui")

def db_session():
    db = SessionLocal()
    try: yield db
    finally: db.close()
DB = Annotated[Session, Depends(db_session)]

FIELD_NAMES = {
    "username": "Benutzername", "password": "Passwort", "role": "Rolle", "active": "Aktiv", "name": "Name", "barcode": "Barcode", "manufacturer": "Marke", "category": "Kategorie", "unit": "Einheit",
    "minimum_stock": "Sollbestand", "ideal_stock": "Idealbestand", "default_storage_location_id": "Lagerort", "storage_location_id": "Lagerort", "parent_id": "Übergeordneter Lagerort",
    "product_id": "Produkt", "inventory_id": "Packung", "quantity": "Menge", "quantity_delta": "Menge", "expiration_date": "MHD", "reason": "Grund", "client_operation_id": "Vorgangsnummer", "status": "Status", "status_filter": "Status", "days": "Tage", "limit": "Anzahl", "body": "Anfrage",
}
PROBLEMS = {
    "missing": "fehlt", "string_too_short": "braucht mindestens {min_length} Zeichen", "string_too_long": "darf höchstens {max_length} Zeichen haben",
    "greater_than_equal": "muss mindestens {ge} sein", "less_than_equal": "darf höchstens {le} sein", "value_error": "{error}",
}
@app.exception_handler(RequestValidationError)
async def invalid_input(_: Request, error: RequestValidationError):
    """Answer with one readable text like all other errors, instead of FastAPI's English list."""
    texts = [f"{FIELD_NAMES.get(e['loc'][-1], e['loc'][-1])} {PROBLEMS.get(e['type'], 'ist ungültig').format(**e.get('ctx', {}))}" for e in error.errors() if e["type"] != "json_invalid"]
    return JSONResponse({"detail": ", ".join(texts) or "Die Anfrage ist nicht lesbar"}, 422)
@app.exception_handler(DataError)
async def unstorable_input(_: Request, error: DataError):
    """The database refuses a value that passed the checks below, for example a far too large number in the address."""
    logging.getLogger("uvicorn.error").warning("Eingabe abgelehnt: %s", type(error.orig).__name__)
    return JSONResponse({"detail": "Die Eingabe enthält ein Zeichen oder eine Zahl, die sich nicht speichern lässt"}, 422)

def without_nul(text: str) -> str:
    if "\0" in text: raise ValueError("enthält ein ungültiges Zeichen")  # PostgreSQL cannot store it.
    return text
Text = Annotated[str, AfterValidator(without_nul)]

class UserCreate(BaseModel):
    username: str = Field(min_length=3, max_length=80, pattern=r"^[A-Za-z0-9_.-]+$")
    password: str = Field(min_length=12, max_length=128)
    role: UserRole = UserRole.USER
class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int; username: str; role: UserRole; active: bool; created_at: datetime
class UserUpdate(BaseModel):
    password: str | None = Field(default=None, min_length=12, max_length=128)
    role: UserRole | None = None
    active: bool | None = None
class Token(BaseModel): access_token: str; token_type: str = "bearer"
class LocationIn(BaseModel): name: Text = Field(min_length=1, max_length=120); parent_id: int | None = None
class LocationOut(LocationIn):
    model_config = ConfigDict(from_attributes=True)
    id: int; active: bool
class LocationUpdate(BaseModel):
    # Name and active can be left out, but not emptied with null.
    name: Text = Field(default=None, min_length=1, max_length=120)
    parent_id: int | None = None
    active: bool = None
class ProductIn(BaseModel):
    barcode: Text | None = Field(default=None, max_length=32)
    name: Text = Field(min_length=1, max_length=255)
    manufacturer: Text | None = Field(default=None, max_length=255)
    category: Text | None = Field(default=None, max_length=120)
    unit: Text = Field(default="Stück", min_length=1, max_length=50)
    default_storage_location_id: int | None = None
    minimum_stock: int = Field(default=0, ge=0, le=MAX_STOCK_TARGET)
    ideal_stock: int | None = Field(default=None, ge=0, le=MAX_STOCK_TARGET)

    @field_validator("barcode")
    @classmethod
    def empty_is_none(cls, barcode: str | None) -> str | None:
        """Barcodes are unique, so only one product could have an empty one."""
        return barcode if barcode and barcode.strip() else None
class ProductUpdate(ProductIn): active: bool = None  # Can be left out, but not emptied with null.
class ProductOut(BaseModel):
    """Has no limits on purpose: values stored by older versions must stay readable."""
    model_config = ConfigDict(from_attributes=True)
    barcode: str | None; name: str; manufacturer: str | None; category: str | None; unit: str
    default_storage_location_id: int | None; minimum_stock: int; ideal_stock: int | None
    id: int; image_path: str | None; active: bool; created_at: datetime; updated_at: datetime
    stock: int = 0
class InventoryIn(BaseModel):
    product_id: int; quantity: int = Field(default=1, ge=1, le=1000)
    expiration_date: date | None = None; storage_location_id: int | None = None
    save_expiration_image: bool = False; client_operation_id: UUID | None = None
class ConsumeIn(BaseModel):
    quantity: int = Field(default=1, ge=1, le=1000); reason: Text | None = Field(default="verbraucht", max_length=1000)
    inventory_id: int | None = None; client_operation_id: UUID | None = None
class CorrectIn(BaseModel):
    quantity_delta: int = Field(ge=-1000, le=1000); reason: Text = Field(min_length=3, max_length=1000)
    client_operation_id: UUID | None = None
class ShoppingUpdate(BaseModel): status: ShoppingStatus
class BookingOut(BaseModel):
    """`already_applied` means that the same `client_operation_id` was booked before and nothing has changed now."""
    status: Literal["created", "consumed", "corrected", "already_applied"]
    inventory_id: int = Field(default=None, description="Only for `created`")
    stock: int
class InventoryOut(BaseModel):
    id: int; product_id: int; product_name: str; manufacturer: str | None; unit: str; quantity: int
    expiration_date: date | None; storage_location_id: int | None; status: InventoryStatus
class ShoppingOut(BaseModel): product_id: int; name: str; manufacturer: str | None; unit: str; quantity: int; status: ShoppingStatus
class ShoppingStatusOut(BaseModel): status: ShoppingStatus
class TransactionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int; product_id: int; inventory_id: int | None; user_id: int; event: str; quantity_delta: int
    reason: str | None; client_operation_id: UUID | None; created_at: datetime
class TransactionRow(BaseModel): Transaction: TransactionOut; name: str = Field(description="Product name"); username: str
class ExpiringCounts(BaseModel): expired: int; urgent: int; soon: int; upcoming: int
class DashboardOut(BaseModel): inventory_units: int; expiring: ExpiringCounts; shopping_items: int
class PromptOut(BaseModel): prompt: str
class DeactivatedOut(BaseModel): status: Literal["deactivated"]; id: int
class Suggestion(BaseModel): barcode: str; name: str | None; manufacturer: str | None; category: str | None; remote_image_url: str | None
class ExternalOut(BaseModel): found: bool; source: Literal["openfoodfacts"] | None; suggestion: Suggestion | None
class ScanOut(BaseModel):
    """A known product comes with `product`, an unknown one with `suggestion`, which is null if Open Food Facts does not know it either."""
    found: bool; source: Literal["local", "openfoodfacts"] | None; product: ProductOut = None; suggestion: Suggestion | None = None
class Problem(BaseModel): detail: str = Field(description="German text that can be shown to the user")

def problems(texts: dict[int, str]) -> dict:
    """Describe the errors of an endpoint for the API documentation. See openapi() for 401, 403 and 422."""
    return {status: {"model": Problem, "description": text} for status, text in texts.items()}
NO_PRODUCT = {404: "Unknown product"}
BUSY = {503: "Another change of this product takes too long, the request can be repeated"}


def hash_password(password: str) -> str:
    """Return a salted stdlib-scrypt password hash.

    This avoids the incompatible passlib/bcrypt combination shipped with the
    current Python 3.14 Home Assistant base image.  Parameters need about
    16 MiB working memory only while a password is being processed.
    """
    salt = token_bytes(24)  # Until 1.0.3 it was 16 bytes long, see token_matches().
    digest = scrypt(password.encode("utf-8"), salt=salt, n=2**14, r=8, p=1, dklen=32)
    return "scrypt$16384$8$1$%s$%s" % (
        urlsafe_b64encode(salt).decode("ascii"),
        urlsafe_b64encode(digest).decode("ascii"),
    )


def verify_password(password: str, stored_hash: str) -> bool:
    """Constant-time verification of FoodStock scrypt hashes."""
    try:
        algorithm, n, r, p, salt_value, digest_value = stored_hash.split("$")
        if algorithm != "scrypt":
            return False
        salt = urlsafe_b64decode(salt_value.encode("ascii"))
        expected = urlsafe_b64decode(digest_value.encode("ascii"))
        actual = scrypt(password.encode("utf-8"), salt=salt, n=int(n), r=int(r), p=int(p), dklen=len(expected))
        return compare_digest(actual, expected)
    except (BinasciiError, ValueError, TypeError):
        return False

# Checked for unknown users, otherwise the shorter answer time would reveal which names exist.
NOBODY = "scrypt$16384$8$1$%s$%s" % (urlsafe_b64encode(bytes(24)).decode("ascii"), urlsafe_b64encode(bytes(32)).decode("ascii"))

def password_mark(user: User) -> str:
    """A short mark of the current password hash. It is part of each token, so a new password ends all sessions."""
    return hmac_digest(JWT_SECRET.encode("utf-8"), user.password_hash.encode("utf-8"), "sha256").hex()[:16]
def token_matches(user: User, mark: str | None) -> bool:
    """Tell whether a token still belongs to the current password.

    Tokens issued until 1.0.3 have no mark. They stay valid as long as the password is just as old,
    which its 16 byte salt shows. Can be removed once all of them have expired, 30 days at most.
    """
    if mark is None: return len("".join(user.password_hash.split("$")[4:5])) == len(urlsafe_b64encode(bytes(16)))
    return compare_digest(str(mark).encode("utf-8"), password_mark(user).encode("utf-8"))

_attempts: dict[tuple[str, str], list[float]] = {}
_attempts_lock = Lock()
def count_attempt(who: tuple[str, str]) -> int:
    """Note a login attempt. Returns the seconds to wait if there were too many, otherwise 0.

    Counted per name and address, so nobody can lock out other people or other devices.
    """
    now = monotonic()
    with _attempts_lock:
        for key, times in list(_attempts.items()):
            if times[-1] <= now - LOGIN_PAUSE_SECONDS: del _attempts[key]
        times = [t for t in _attempts.get(who, []) if t > now - LOGIN_PAUSE_SECONDS]
        if len(times) >= LOGIN_ATTEMPTS: return int(times[0] + LOGIN_PAUSE_SECONDS - now) + 1
        _attempts[who] = [*times, now]
        return 0

def current_user(token: Annotated[str, Depends(oauth2_scheme)], db: DB) -> User:
    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=["HS256"])
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise HTTPException(401, "Ungültiges oder abgelaufenes Token", headers={"WWW-Authenticate": "Bearer"})
    user = db.get(User, user_id)
    if not user or not user.active: raise HTTPException(401, "Benutzer ist nicht aktiv")
    if not token_matches(user, payload.get("pwd")): raise HTTPException(401, "Das Passwort wurde geändert, bitte neu anmelden", headers={"WWW-Authenticate": "Bearer"})
    return user
CurrentUser = Annotated[User, Depends(current_user)]
def admin(user: CurrentUser) -> User:
    if user.role != UserRole.ADMIN: raise HTTPException(403, "Administratorrechte erforderlich")
    return user
Admin = Annotated[User, Depends(admin)]

def ensure_product(db: Session, product_id: int) -> Product:
    product = db.get(Product, product_id)
    if not product: raise HTTPException(404, "Produkt nicht gefunden")
    return product
@contextmanager
def locked(db: Session, product_id: int):
    """Surrounds every change to a product, its stock or its shopping list. They happen one after the other per product.

    Everything read inside includes what earlier requests have saved. SQLite has no row locks.
    The lock ends with the block, also after an error or without a change: the session is closed much
    later, and until then other requests would wait for nothing.
    """
    try:
        if db.get_bind().dialect.name == "postgresql": db.execute(text(f"SET LOCAL lock_timeout = '{LOCK_SECONDS}s'"))
        product = db.get(Product, product_id, with_for_update=True, populate_existing=True)
        if not product: raise HTTPException(404, "Produkt nicht gefunden")
        yield product
    except OperationalError as error:
        if getattr(error.orig, "sqlstate", None) != "55P03": raise  # lock_not_available
        raise HTTPException(503, "Das Produkt wird gerade an anderer Stelle geändert. Bitte gleich noch einmal versuchen.")
    finally: db.rollback()  # Nothing is left to undo after a commit.
@contextmanager
def unique(db: Session, message: str):
    """Two requests at once can both pass the check before. Then the unique index stops the second one here."""
    try: yield
    except IntegrityError: db.rollback(); raise HTTPException(409, message)
def ensure_location(db: Session, location_id: int | None):
    if location_id is not None and not db.get(StorageLocation, location_id): raise HTTPException(422, "Den gewählten Lagerort gibt es nicht")
def stock_query(product_id: int):
    return select(func.coalesce(func.sum(case((Inventory.status == InventoryStatus.ACTIVE, Inventory.quantity), (Inventory.status == InventoryStatus.MISSING, -Inventory.quantity), else_=0)), 0)).where(Inventory.product_id == product_id)
def stock(db: Session, product_id: int) -> int: return int(db.scalar(stock_query(product_id)) or 0)
def product_out(db: Session, product: Product) -> ProductOut:
    """Build the public product representation with its derived stock."""
    data = {column.name: getattr(product, column.name) for column in Product.__table__.columns}
    data["stock"] = stock(db, product.id)
    return ProductOut(**data)
def update_shopping(db: Session, product: Product, actor_id: int | None):
    """Bring the list entry in line with the stock. Without an actor, a status set by a user stays."""
    db.flush()  # Sessions do not autoflush, the stock below would miss the current booking.
    amount = stock(db, product.id)
    item = db.get(ShoppingListItem, product.id)
    if product.active and amount < product.minimum_stock:
        if not item:
            item = ShoppingListItem(product_id=product.id, status=ShoppingStatus.ON_LIST); db.add(item)
        elif actor_id is not None and item.status not in (ShoppingStatus.PURCHASED, ShoppingStatus.STOCKED):
            item.status = ShoppingStatus.ON_LIST
        # An ideal stock below the minimum would ask for zero or negative quantities.
        item.quantity = max(product.ideal_stock or 0, product.minimum_stock) - amount
        if actor_id is not None: item.updated_by = actor_id
    elif item:
        # Also drops purchased entries, otherwise the product would never return to the list.
        db.delete(item)
def repair_shopping_list(db: Session):
    """Correct entries written by older versions. A broken entry must never keep the server from starting."""
    for product_id in db.scalars(select(Product.id)).all():
        try: update_shopping(db, db.get(Product, product_id), None); db.commit()
        except Exception as error:
            db.rollback(); logging.warning("Einkaufsliste: Produkt %s nicht berichtigt (%s)", product_id, type(error).__name__)
def duplicate(db: Session, operation_id: UUID | None):
    return bool(operation_id and db.scalar(select(Transaction.id).where(Transaction.client_operation_id == operation_id)))
def add_audit(db: Session, product_id: int, user_id: int, event: str, delta: int, operation_id: UUID | None, reason: str | None, inventory_id: int | None = None):
    db.add(Transaction(product_id=product_id, user_id=user_id, inventory_id=inventory_id, event=event, quantity_delta=delta, reason=reason, client_operation_id=operation_id))
def book(db: Session, product_id: int, user: User, operation_id: UUID | None, booking: Callable[[Product], dict]) -> dict:
    """Run a booking and update the shopping list. The same operation is booked once, however often and fast it is sent."""
    with locked(db, product_id) as p:
        try:
            if not duplicate(db, operation_id):
                result = booking(p); update_shopping(db, p, user.id); db.commit()
                return {**result, "stock": stock(db, product_id)}
        except IntegrityError:
            # The lock does not cover the same operation for another product, the unique index does.
            db.rollback()
            if not duplicate(db, operation_id): raise
        return {"status": "already_applied", "stock": stock(db, product_id)}
def expiration_level(expiration: date) -> str:
    days = (expiration - date.today()).days
    if days < 0: return "Abgelaufen"
    if days <= 3: return "Dringend"
    if days <= 7: return "Bald"
    return "Demnächst"
def ai_prompt(db: Session) -> str:
    rows = db.execute(select(Inventory, Product.name, Product.unit).join(Product).where(Inventory.status == InventoryStatus.ACTIVE).order_by(Inventory.expiration_date.is_(None), Inventory.expiration_date, Product.name)).all()
    expiring, remaining = [], []
    for entry, name, unit in rows:
        text = f"- {name}, {entry.quantity} {unit}"
        if entry.expiration_date:
            text += f", MHD {entry.expiration_date.strftime('%d.%m.%Y')} ({expiration_level(entry.expiration_date)})"
            if entry.expiration_date <= date.today() + timedelta(days=14): expiring.append(text)
            else: remaining.append(text)
        else: remaining.append(text)
    return "\n".join([
        "Erstelle 3 Rezeptvorschläge aus meinem Lebensmittelvorrat.", "", "Priorität: Verwende zuerst Lebensmittel, die bald ablaufen.",
        "", "Bald ablaufend:", *(expiring or ["- Keine Lebensmittel mit MHD innerhalb der nächsten 14 Tage."]),
        "", "Weitere vorhandene Lebensmittel:", *(remaining or ["- Keine weiteren aktiven Lebensmittel erfasst."]),
        "", "Bitte:", "- bevorzuge Lebensmittel mit kurzem MHD", "- verwende möglichst viele vorhandene Lebensmittel",
        "- vermeide unnötige Einkäufe", "- nenne fehlende Zutaten separat", "- gib Mengen und Zubereitung an", "- berücksichtige die MHD-Reihenfolge",
    ])

@app.on_event("startup")
def startup():
    if len(JWT_SECRET) < 32 or JWT_SECRET == DEFAULT_JWT_SECRET:
        raise RuntimeError("JWT_SECRET muss ein eigener geheimer Wert mit mindestens 32 Zeichen sein.")
    for folder in (DATA_DIR / "products", DATA_DIR / "expiration-images", DATA_DIR / "backups", DATA_DIR / "exports"): folder.mkdir(parents=True, exist_ok=True)
    wait_until_ready()
    Base.metadata.create_all(engine)
    username, password = os.getenv("INITIAL_ADMIN_USERNAME"), os.getenv("INITIAL_ADMIN_PASSWORD")
    with SessionLocal() as db:
        has_users = db.scalar(select(User.id).limit(1)) is not None
        if not has_users and (not username or len(password or "") < 12):
            raise RuntimeError("Für den ersten Start sind initial_admin_username und ein mindestens 12-stelliges initial_admin_password erforderlich.")
        if username and password and not db.scalar(select(User).where(User.username == username)):
            db.add(User(username=username, password_hash=hash_password(password), role=UserRole.ADMIN)); db.commit()
        repair_shopping_list(db)
    homeassistant.start(SessionLocal, DATA_DIR)

@app.on_event("shutdown")
def shutdown(): homeassistant.stop()

@app.get("/", tags=["system"])
def root(): return {"application": "FoodStock", "status": "ok", "version": API_VERSION}
@app.get("/health", tags=["system"], responses=problems({503: "Database not reachable"}))
def health():
    try:
        with engine.connect() as con: con.exec_driver_sql("SELECT 1")
        return {"status": "healthy", "database": "connected"}
    except Exception: raise HTTPException(503, "Datenbank nicht erreichbar")
@app.get("/database-configured", tags=["system"])
def database_configured():
    """Compatibility endpoint for the initial add-on installation check.

    Passwords are intentionally never returned.
    """
    return {"database": engine.url.database, "driver": engine.url.drivername, "host": engine.url.host, "port": engine.url.port}
@app.get("/dashboard", response_model=DashboardOut, tags=["dashboard"])
def dashboard(_: CurrentUser, db: DB):
    active_count = int(db.scalar(select(func.coalesce(func.sum(Inventory.quantity), 0)).where(Inventory.status == InventoryStatus.ACTIVE)) or 0)
    expiring_rows = list(db.scalars(select(Inventory).where(Inventory.status == InventoryStatus.ACTIVE, Inventory.expiration_date.is_not(None), Inventory.expiration_date <= date.today() + timedelta(days=14))))
    shopping_count = int(db.scalar(select(func.count()).select_from(ShoppingListItem).where(ShoppingListItem.status.in_((ShoppingStatus.NEEDED, ShoppingStatus.ON_LIST)))) or 0)
    return {"inventory_units": active_count, "expiring": {"expired": sum(i.expiration_date < date.today() for i in expiring_rows), "urgent": sum(date.today() <= i.expiration_date <= date.today() + timedelta(days=3) for i in expiring_rows), "soon": sum(date.today() + timedelta(days=4) <= i.expiration_date <= date.today() + timedelta(days=7) for i in expiring_rows), "upcoming": sum(date.today() + timedelta(days=8) <= i.expiration_date <= date.today() + timedelta(days=14) for i in expiring_rows)}, "shopping_items": shopping_count}
@app.get("/ai/prompt", response_model=PromptOut, tags=["recipes"])
def recipe_prompt(_: CurrentUser, db: DB):
    return {"prompt": ai_prompt(db)}

@app.post("/auth/token", response_model=Token, tags=["auth"], responses=problems({401: "Wrong user name or password", 429: "Too many attempts, `Retry-After` contains the seconds to wait"}))
def login(form: Annotated[OAuth2PasswordRequestForm, Depends()], request: Request, db: DB):
    who = (form.username[:80], request.client.host if request.client else "")
    if wait := count_attempt(who): raise HTTPException(429, f"Zu viele Anmeldeversuche. Bitte in {wait} Sekunden noch einmal versuchen.", headers={"Retry-After": str(wait)})
    user = db.scalar(select(User).where(User.username == form.username))
    correct = verify_password(form.password, user.password_hash if user else NOBODY)
    if not user or not user.active or not correct: raise HTTPException(401, "Benutzername oder Passwort ungültig", headers={"WWW-Authenticate": "Bearer"})
    with _attempts_lock: _attempts.pop(who, None)
    expires = datetime.now(timezone.utc) + timedelta(hours=JWT_EXPIRES_HOURS)
    return Token(access_token=jwt.encode({"sub": str(user.id), "role": user.role.value, "pwd": password_mark(user), "exp": expires}, JWT_SECRET, algorithm="HS256"))
@app.get("/auth/me", response_model=UserOut, tags=["auth"])
def me(user: CurrentUser): return user
@app.get("/users", response_model=list[UserOut], tags=["users"])
def users(_: Admin, db: DB): return list(db.scalars(select(User).order_by(User.username)))
@app.post("/users", response_model=UserOut, status_code=201, tags=["users"], responses=problems({409: "User name already exists"}))
def create_user(data: UserCreate, _: Admin, db: DB):
    if db.scalar(select(User).where(User.username == data.username)): raise HTTPException(409, "Benutzername existiert bereits")
    user = User(username=data.username, password_hash=hash_password(data.password), role=data.role); db.add(user)
    with unique(db, "Benutzername existiert bereits"): db.commit()
    db.refresh(user); return user
@app.patch("/users/{user_id}", response_model=UserOut, tags=["users"], responses=problems({404: "Unknown user"}))
def update_user(user_id: int, data: UserUpdate, actor: Admin, db: DB):
    """A new password ends all sessions of the user. Administrators cannot deactivate or demote themselves."""
    user = db.get(User, user_id)
    if not user: raise HTTPException(404, "Benutzer nicht gefunden")
    if user.id == actor.id and data.active is False: raise HTTPException(422, "Der eigene Benutzer kann nicht deaktiviert werden")
    if user.id == actor.id and data.role == UserRole.USER: raise HTTPException(422, "Die eigenen Administratorrechte können nicht entfernt werden")
    if data.password: user.password_hash = hash_password(data.password)
    if data.role is not None: user.role = data.role
    if data.active is not None: user.active = data.active
    db.commit(); db.refresh(user); return user

@app.get("/storage-locations", response_model=list[LocationOut], tags=["locations"])
def locations(_: CurrentUser, db: DB): return list(db.scalars(select(StorageLocation).where(StorageLocation.active).order_by(StorageLocation.name)))
@app.post("/storage-locations", response_model=LocationOut, status_code=201, tags=["locations"], responses=problems({409: "Name already exists"}))
def create_location(data: LocationIn, _: Admin, db: DB):
    """A removed location with the same name is restored."""
    ensure_location(db, data.parent_id)
    location = db.scalar(select(StorageLocation).where(StorageLocation.name == data.name))
    if location and location.active: raise HTTPException(409, "Lagerort existiert bereits")
    if location: location.active, location.parent_id = True, data.parent_id  # Removed earlier, names are unique.
    else: location = StorageLocation(**data.model_dump()); db.add(location)
    with unique(db, "Lagerort existiert bereits"): db.commit()
    db.refresh(location); return location
@app.patch("/storage-locations/{location_id}", response_model=LocationOut, tags=["locations"], responses=problems({404: "Unknown location", 409: "Name already exists"}))
def update_location(location_id: int, data: LocationUpdate, _: Admin, db: DB):
    """Only the values sent are changed. `active: false` removes the location."""
    location = db.get(StorageLocation, location_id)
    if not location: raise HTTPException(404, "Lagerort nicht gefunden")
    ensure_location(db, data.parent_id)
    other = db.scalar(select(StorageLocation).where(StorageLocation.name == data.name, StorageLocation.id != location_id)) if data.name else None
    if other: raise HTTPException(409, "Lagerort existiert bereits" if other.active else "Ein entfernter Lagerort heißt schon so. Lege ihn neu an, dann ist er wieder da.")
    for key, value in data.model_dump(exclude_unset=True).items(): setattr(location, key, value)
    with unique(db, "Lagerort existiert bereits"): db.commit()
    db.refresh(location); return location

@app.get("/products", response_model=list[ProductOut], tags=["products"])
def products(_: CurrentUser, db: DB, include_inactive: bool = Query(default=False)):
    statement = select(Product).order_by(Product.name)
    if not include_inactive: statement = statement.where(Product.active)
    return [product_out(db, p) for p in db.scalars(statement)]
@app.get("/products/{product_id}", response_model=ProductOut, tags=["products"], responses=problems(NO_PRODUCT))
def product(product_id: int, _: CurrentUser, db: DB):
    p = ensure_product(db, product_id); return product_out(db, p)
@app.post("/products", response_model=ProductOut, status_code=201, tags=["products"], responses=problems({409: "Barcode already exists"}))
def create_product(data: ProductIn, user: CurrentUser, db: DB):
    if data.barcode and db.scalar(select(Product).where(Product.barcode == data.barcode)): raise HTTPException(409, "Barcode existiert bereits")
    ensure_location(db, data.default_storage_location_id)
    p = Product(**data.model_dump()); db.add(p)
    with unique(db, "Barcode existiert bereits"): db.flush()
    update_shopping(db, p, user.id); db.commit(); db.refresh(p); return product_out(db, p)
@app.patch("/products/{product_id}", response_model=ProductOut, tags=["products"], responses=problems({**NO_PRODUCT, 409: "Barcode already exists", **BUSY}))
def patch_product(product_id: int, data: ProductUpdate, user: Admin, db: DB):
    """Only the values sent are changed, `name` is always required."""
    with locked(db, product_id) as p:
        if data.barcode and db.scalar(select(Product).where(Product.barcode == data.barcode, Product.id != product_id)): raise HTTPException(409, "Barcode existiert bereits")
        ensure_location(db, data.default_storage_location_id)
        for key, value in data.model_dump(exclude_unset=True).items(): setattr(p, key, value)
        with unique(db, "Barcode existiert bereits"): db.flush()
        # Changed target quantities must reach the shopping list without waiting for the next booking.
        update_shopping(db, p, user.id); db.commit(); db.refresh(p); return product_out(db, p)
@app.delete("/products/{product_id}", response_model=DeactivatedOut, tags=["products"], responses=problems({**NO_PRODUCT, **BUSY}))
def deactivate_product(product_id: int, user: Admin, db: DB):
    """Hide a product. Its history is kept, `PATCH` with `active: true` brings it back."""
    with locked(db, product_id) as p: p.active = False; update_shopping(db, p, user.id); db.commit()
    return {"status": "deactivated", "id": product_id}

def image_suffix(content_type: str | None, content: bytes) -> str | None:
    """Return the file suffix of an allowed image, otherwise None.

    The declared type is only a claim by the sender, so the file signature decides.
    """
    if (content_type or "").split(";")[0].strip().lower() not in IMAGE_TYPES.values(): return None
    if content.startswith(b"\xff\xd8\xff"): return ".jpg"
    if content.startswith(b"\x89PNG\r\n\x1a\n"): return ".png"
    if content[:4] == b"RIFF" and content[8:12] == b"WEBP": return ".webp"
    return None
def image_file(p: Product) -> Path | None:
    """Return the stored image, or None. A path from the database never leads out of the image folder."""
    folder = (DATA_DIR / "products").resolve(); file = (DATA_DIR / (p.image_path or "")).resolve()
    return file if file.parent == folder and file.suffix in IMAGE_TYPES and file.is_file() else None
def remove_image_files(product_id: int, keep: Path | None = None):
    for suffix in (*IMAGE_TYPES, ".tmp"):
        file = DATA_DIR / "products" / f"{product_id}{suffix}"
        if file != keep: file.unlink(missing_ok=True)
def store_image(db: Session, product_id: int, suffix: str, content: bytes) -> ProductOut:
    """Replace the product image. Only the new file remains, even if the type changed."""
    with locked(db, product_id) as p:
        target = DATA_DIR / "products" / f"{p.id}{suffix}"
        # Swapped in one step: whoever loads the old image right now does not get a mixture of both.
        temporary = target.with_suffix(".tmp"); temporary.write_bytes(content); temporary.replace(target)
        # The path often stays the same, updated_at tells clients about the new image anyway.
        p.image_path, p.updated_at = str(target.relative_to(DATA_DIR)), func.now(); db.commit()
    # The old file is needed until the new path is saved, and the lock keeps the files of a simultaneous upload safe.
    with locked(db, product_id) as p:
        remove_image_files(p.id, keep=DATA_DIR / p.image_path if p.image_path else None)
        return product_out(db, p)
async def uploaded_image(request: Request) -> tuple[str | None, bytes]:
    """Read the form field "file" and stop as soon as the request exceeds the limit.

    An UploadFile parameter would store the whole request first, even before the login is checked.
    FastAPI's max_body_size is no replacement: the add-on may run with a version that lacks it.
    """
    received = 0
    async def receive():
        nonlocal received
        message = await request.receive(); received += len(message.get("body", b""))
        if received > MAX_IMAGE_BYTES + 64 * 1024: raise HTTPException(413, "Bild ist größer als 10 MB")
        return message
    async with Request(request.scope, receive).form(max_files=1) as form:
        file = form.get("file")
        if file is None or isinstance(file, str): raise HTTPException(422, "Es wurde keine Bilddatei gesendet")
        content = await file.read(MAX_IMAGE_BYTES + 1)
        if len(content) > MAX_IMAGE_BYTES: raise HTTPException(413, "Bild ist größer als 10 MB")
        return file.content_type, content

@app.get("/products/{product_id}/image", response_class=Response, tags=["products"], responses={
    200: {"description": "Image file with an `ETag`", "content": {kind: {"schema": {"type": "string", "format": "binary"}} for kind in IMAGE_TYPES.values()}},
    304: {"description": "The copy of the client is still current"}, **problems({404: "Unknown product or no image"}),
})
def product_image(product_id: int, _: CurrentUser, db: DB, if_none_match: Annotated[str, Header(description="`ETag` of the copy the client already has")] = ""):
    file = image_file(ensure_product(db, product_id))
    # Read at once instead of streamed: the file can be replaced or deleted at any moment.
    try: content = file.read_bytes() if file else None
    except FileNotFoundError: content = None
    if content is None: raise HTTPException(404, "Das Produkt hat kein Bild")
    # "no-cache" allows storing the image, but it is revalidated and a replaced one shows up at once.
    headers = {"ETag": f'"{sha256(content).hexdigest()}"', "Cache-Control": "private, no-cache", "X-Content-Type-Options": "nosniff"}
    known = [tag.strip().removeprefix("W/") for tag in if_none_match.split(",")]
    if headers["ETag"] in known: return Response(status_code=304, headers=headers)
    return Response(content, media_type=IMAGE_TYPES[file.suffix], headers=headers)
@app.post("/products/{product_id}/image", response_model=ProductOut, tags=["products"], responses=problems({**NO_PRODUCT, 413: "Image is larger than 10 MB", 415: "Not a JPEG, PNG or WebP image", **BUSY}), openapi_extra={"requestBody": {"required": True, "content": {"multipart/form-data": {"schema": {"type": "object", "required": ["file"], "properties": {"file": {"type": "string", "format": "binary"}}}}}}})
async def upload_product_image(product_id: int, request: Request, _: Admin, db: DB):
    """Upload or replace the product image: JPEG, PNG or WebP with at most 10 MB."""
    await run_in_threadpool(barcode_of, db, product_id)  # Refuses an unknown product before the upload.
    content_type, content = await uploaded_image(request)
    suffix = image_suffix(content_type, content)
    if not suffix: raise HTTPException(415, "Nur JPEG, PNG und WebP sind erlaubt")
    return await run_in_threadpool(store_image, db, product_id, suffix, content)
@app.delete("/products/{product_id}/image", response_model=ProductOut, tags=["products"], responses=problems({**NO_PRODUCT, **BUSY}))
def delete_product_image(product_id: int, _: Admin, db: DB):
    """Deleting a missing image is not an error."""
    with locked(db, product_id) as p: remove_image_files(p.id); p.image_path = None; db.commit(); db.refresh(p); return product_out(db, p)

# The endpoints below wait for the network. All others are plain functions, which FastAPI runs in threads.
# These here share one event loop with the whole server: a database access that has to wait would stop
# everything, so each one goes through run_in_threadpool.

def barcode_of(db: Session, product_id: int) -> str | None:
    """Return the barcode of a product. Also returns the connection to the pool, because waiting for the network follows."""
    barcode = ensure_product(db, product_id).barcode; db.rollback(); return barcode
async def open_food_facts(barcode: str) -> dict | None:
    """Return a product suggestion, or None if Open Food Facts does not know the barcode.

    Raises httpx.HTTPError or ValueError if the service cannot be reached or answers nonsense.
    """
    async with httpx.AsyncClient(timeout=5) as client:
        response = await client.get(f"https://world.openfoodfacts.org/api/v2/product/{quote(barcode, safe='')}.json", params={"fields": "product_name,brands,categories,image_url"})
    data = response.json()
    if not isinstance(data, dict): raise ValueError("Unexpected answer")
    item = data.get("product") if data.get("status") == 1 else None
    if not item: return None
    if not isinstance(item, dict): raise ValueError("Unexpected answer")
    return {"barcode": barcode, "name": item.get("product_name"), "manufacturer": item.get("brands"), "category": item.get("categories"), "remote_image_url": item.get("image_url")}

@app.get("/scan/{barcode}", tags=["products"], responses={200: {"model": ScanOut}})
async def scan(barcode: Text, _: CurrentUser, db: DB):
    """Look up a barcode in the own products, then at Open Food Facts. Nothing is stored."""
    def own_product() -> ProductOut | None:
        p = db.scalar(select(Product).where(Product.barcode == barcode)); found = product_out(db, p) if p else None
        db.rollback(); return found
    local = await run_in_threadpool(own_product)
    if local: return {"found": True, "source": "local", "product": local}
    try: suggestion = await open_food_facts(barcode)
    except (httpx.HTTPError, ValueError): suggestion = None
    return {"found": False, "source": "openfoodfacts" if suggestion else None, "suggestion": suggestion}

@app.get("/products/{product_id}/external", tags=["products"], responses={200: {"model": ExternalOut}, **problems({**NO_PRODUCT, 502: "Open Food Facts is not reachable"})})
async def external_product_data(product_id: int, _: CurrentUser, db: DB):
    """Look up public data for a known product. Never changes the local product."""
    barcode = await run_in_threadpool(barcode_of, db, product_id)
    if not barcode: raise HTTPException(422, "Das Produkt hat keinen Barcode")
    try: suggestion = await open_food_facts(barcode)
    except (httpx.HTTPError, ValueError): raise HTTPException(502, "Open Food Facts ist gerade nicht erreichbar")
    return {"found": suggestion is not None, "source": "openfoodfacts" if suggestion else None, "suggestion": suggestion}

async def download_image(url: str) -> tuple[str, bytes] | None:
    """Load an image from Open Food Facts as (suffix, content), or None if it does not exist there.

    The address comes from outside, so every request may only go to openfoodfacts.org via https.
    """
    unusable = HTTPException(502, "Open Food Facts hat kein brauchbares Bild geliefert")
    try: address = httpx.URL(str(url))
    except httpx.InvalidURL: raise unusable
    # Redirects are followed by hand: each target is checked, and httpx would load their body without a limit.
    async with httpx.AsyncClient(timeout=5, follow_redirects=False) as client:
        for _ in range(4):
            allowed_host = address.host == "openfoodfacts.org" or address.host.endswith(".openfoodfacts.org")
            if address.scheme != "https" or address.port not in (None, 443) or not allowed_host: raise unusable
            # Only the unpacked file is accepted, a compressed one could exceed the limit in a single step.
            async with client.stream("GET", address, headers={"Accept-Encoding": "identity"}) as response:
                if response.next_request: address = response.next_request.url; continue
                if response.status_code == 404: return None
                response.raise_for_status()
                content = bytearray()
                async for chunk in response.aiter_raw():
                    content += chunk
                    if len(content) > MAX_IMAGE_BYTES: raise unusable
                suffix = image_suffix(response.headers.get("content-type"), content)
                if not suffix: raise unusable
                return suffix, bytes(content)
    raise unusable

@app.post("/products/{product_id}/image/external", response_model=ProductOut, tags=["products"], responses=problems({404: "Unknown product, or Open Food Facts has no image for it", 502: "Open Food Facts is not reachable or did not deliver a usable image", **BUSY}))
async def external_product_image(product_id: int, _: Admin, db: DB):
    """Replace the product image by the one Open Food Facts has for the barcode."""
    barcode = await run_in_threadpool(barcode_of, db, product_id)
    if not barcode: raise HTTPException(422, "Das Produkt hat keinen Barcode")
    try:
        # The httpx timeout only covers single steps, a slow server could stretch them endlessly.
        async with asyncio.timeout(EXTERNAL_IMAGE_SECONDS):
            suggestion = await open_food_facts(barcode)
            url = suggestion and suggestion["remote_image_url"]
            image = await download_image(url) if url else None
    except (httpx.HTTPError, ValueError, TimeoutError): raise HTTPException(502, "Open Food Facts ist gerade nicht erreichbar")
    if not image: raise HTTPException(404, "Open Food Facts hat kein Bild zu diesem Produkt")
    return await run_in_threadpool(store_image, db, product_id, *image)

def active_entries(db: Session, p: Product) -> list[Inventory]:
    """What is there, in the order in which it is to be used up."""
    return list(db.scalars(select(Inventory).where(Inventory.product_id == p.id, Inventory.status == InventoryStatus.ACTIVE).order_by(Inventory.expiration_date.is_(None), Inventory.expiration_date, Inventory.added_at, Inventory.id)))
def reduce(entry: Inventory, quantity: int):
    entry.quantity -= quantity
    if entry.quantity == 0: entry.status, entry.consumed_at = InventoryStatus.CONSUMED, datetime.now(timezone.utc)
def take(db: Session, p: Product, user: User, entries: list[Inventory], quantity: int, event: str, data: ConsumeIn | CorrectIn):
    """Take a quantity from the entries, one after the other. What they cannot supply becomes missing stock."""
    remaining = quantity
    for entry in entries:
        used = min(remaining, entry.quantity); reduce(entry, used); remaining -= used
        add_audit(db, p.id, user.id, event, -used, data.client_operation_id if remaining == 0 else None, data.reason, entry.id)
        if not remaining: return
    missing = Inventory(product_id=p.id, quantity=remaining, status=InventoryStatus.MISSING, added_by=user.id); db.add(missing); db.flush()
    add_audit(db, p.id, user.id, event, -remaining, data.client_operation_id, data.reason, missing.id)
def settle_missing(db: Session, p: Product) -> int:
    """Offset missing stock against what is there and return the quantity. The total stock stays the same.

    Until 1.0.3 both could exist at once, because corrections only added missing stock. The update itself
    changes nothing: such a product is put in order here, together with its next booking.
    """
    db.flush(); active, settled = active_entries(db, p), 0
    for missing in db.scalars(select(Inventory).where(Inventory.product_id == p.id, Inventory.status == InventoryStatus.MISSING).order_by(Inventory.id)).all():
        for entry in active:
            used = min(missing.quantity, entry.quantity)
            if used: reduce(entry, used); missing.quantity -= used; settled += used
        if missing.quantity == 0: missing.status = InventoryStatus.DELETED
    return settled
@app.post("/inventory", response_model=BookingOut, response_model_exclude_unset=True, status_code=201, tags=["inventory"], responses=problems({**NO_PRODUCT, **BUSY}))
def add_inventory(data: InventoryIn, user: CurrentUser, db: DB):
    """Store new packages. Without a location, the default location of the product is used."""
    def add(p: Product) -> dict:
        ensure_location(db, data.storage_location_id); location_id = data.storage_location_id or p.default_storage_location_id
        entry = Inventory(product_id=p.id, quantity=data.quantity, expiration_date=data.expiration_date, storage_location_id=location_id, added_by=user.id)
        db.add(entry); db.flush(); settled = settle_missing(db, p)
        add_audit(db, p.id, user.id, "added", data.quantity, data.client_operation_id, "eingelagert" + (f", {settled} mit Fehlmenge verrechnet" if settled else ""), entry.id)
        # Bought too little: what is still missing has to be bought again. book() removes the item if nothing is missing.
        if item := db.get(ShoppingListItem, p.id): item.status = ShoppingStatus.ON_LIST
        return {"status": "created", "inventory_id": entry.id}
    return book(db, data.product_id, user, data.client_operation_id, add)
def chosen_entry(db: Session, p: Product, active: list[Inventory], data: ConsumeIn) -> Inventory:
    """Return exactly the requested inventory entry if it can supply the whole quantity."""
    entry = db.get(Inventory, data.inventory_id)
    if not entry or entry.product_id != p.id: raise HTTPException(404, "Diese Packung gehört nicht zu diesem Produkt")
    if entry not in active: raise HTTPException(409, "Diese Packung ist nicht mehr im Bestand")
    if entry.quantity < data.quantity: raise HTTPException(409, f"In dieser Packung ist nicht genug: {entry.quantity} {p.unit} vorhanden, {data.quantity} angefordert")
    return entry
@app.post("/products/{product_id}/consume", response_model=BookingOut, response_model_exclude_unset=True, tags=["inventory"], responses=problems({404: "Unknown product, or `inventory_id` does not belong to it", 409: "The entry given by `inventory_id` is not active or holds too little, nothing is booked", **BUSY}))
def consume(product_id: int, data: ConsumeIn, user: CurrentUser, db: DB):
    """Take from the packages that expire first, or exactly from the one given by `inventory_id`."""
    def use(p: Product) -> dict:
        entries = active_entries(db, p)
        if data.inventory_id is not None: entries = [chosen_entry(db, p, entries, data)]
        take(db, p, user, entries, data.quantity, "consumed", data); settle_missing(db, p)
        return {"status": "consumed"}
    return book(db, product_id, user, data.client_operation_id, use)
@app.post("/products/{product_id}/correct", response_model=BookingOut, response_model_exclude_unset=True, tags=["inventory"], responses=problems({**NO_PRODUCT, **BUSY}))
def correct(product_id: int, data: CorrectIn, user: Admin, db: DB):
    """Downwards, packages that expire first are reduced first, like when consuming. Upwards, a new entry without expiration date is added."""
    if data.quantity_delta == 0: raise HTTPException(422, "Korrektur darf nicht 0 sein")
    def change(p: Product) -> dict:
        if data.quantity_delta < 0: take(db, p, user, active_entries(db, p), -data.quantity_delta, "corrected", data)
        else:
            entry = Inventory(product_id=p.id, quantity=data.quantity_delta, added_by=user.id); db.add(entry); db.flush()
            add_audit(db, p.id, user.id, "corrected", data.quantity_delta, data.client_operation_id, data.reason, entry.id)
        settle_missing(db, p)
        return {"status": "corrected"}
    return book(db, product_id, user, data.client_operation_id, change)

def inventory_rows(db: Session, *conditions) -> list[dict]:
    """Inventory entries with their product data, earliest expiration date first."""
    rows = db.execute(select(Inventory, Product.name, Product.manufacturer, Product.unit).join(Product).where(*conditions).order_by(Inventory.expiration_date.is_(None), Inventory.expiration_date, Inventory.added_at, Inventory.id)).all()
    return [{"id": i.id, "product_id": i.product_id, "product_name": name, "manufacturer": manufacturer, "unit": unit, "quantity": i.quantity, "expiration_date": i.expiration_date, "storage_location_id": i.storage_location_id, "status": i.status} for i, name, manufacturer, unit in rows]

@app.get("/inventory", response_model=list[InventoryOut], tags=["inventory"])
def inventory(_: CurrentUser, db: DB, status_filter: InventoryStatus = InventoryStatus.ACTIVE):
    return inventory_rows(db, Inventory.status == status_filter)
@app.get("/expiring", response_model=list[InventoryOut], tags=["inventory"])
def expiring(_: CurrentUser, db: DB, days: int = Query(default=14, ge=0, le=365)):
    return inventory_rows(db, Inventory.status == InventoryStatus.ACTIVE, Inventory.expiration_date.is_not(None), Inventory.expiration_date <= date.today() + timedelta(days=days))

@app.get("/shopping-list", response_model=list[ShoppingOut], tags=["shopping"])
def shopping_list(_: CurrentUser, db: DB):
    rows = db.execute(select(ShoppingListItem, Product.name, Product.manufacturer, Product.unit).join(Product).order_by(Product.name)).all()
    return [{"product_id": i.product_id, "name": name, "manufacturer": manufacturer, "unit": unit, "quantity": i.quantity, "status": i.status} for i, name, manufacturer, unit in rows]
@app.patch("/shopping-list/{product_id}", response_model=ShoppingStatusOut, tags=["shopping"], responses=problems({404: "Product is not on the list", **BUSY}))
def shopping_status(product_id: int, data: ShoppingUpdate, user: CurrentUser, db: DB):
    with locked(db, product_id):
        item = db.get(ShoppingListItem, product_id)
        if not item: raise HTTPException(404, "Einkaufslisteneintrag nicht gefunden")
        item.status, item.updated_by = data.status, user.id; db.commit(); return {"status": data.status}
@app.get("/transactions", response_model=list[TransactionRow], tags=["audit"])
def transactions(_: Admin, db: DB, limit: int = Query(default=100, ge=1, le=500)):
    return [dict(row) for row in db.execute(select(Transaction, Product.name, User.username).join(Product).join(User).order_by(Transaction.created_at.desc()).limit(limit)).mappings()]

def openapi() -> dict:
    """FastAPI's description of the API, completed by the answers it cannot know: missing login, missing rights, invalid input."""
    if app.openapi_schema: return app.openapi_schema
    spec = FastAPI.openapi(app)
    def problem(text: str) -> dict: return {"description": text, "content": {"application/json": {"schema": {"$ref": "#/components/schemas/Problem"}}}}
    for route in app.routes:
        if not isinstance(route, APIRoute): continue
        for method in route.methods:
            operation = spec["paths"][route.path][method.lower()]; responses = operation["responses"]
            if "security" in operation: responses["401"] = problem("Not logged in, or the session has ended")
            if Admin in route.endpoint.__annotations__.values(): responses["403"] = problem("Only for administrators")
            if "422" in responses: responses["422"] = problem("Invalid input")
            operation["responses"] = dict(sorted(responses.items()))
    for unused in ("HTTPValidationError", "ValidationError"): spec["components"]["schemas"].pop(unused, None)
    return spec
app.openapi = openapi
