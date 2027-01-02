"""FoodStock's authenticated REST API.

It is intentionally a small, self-contained FastAPI service suited to a Home
Assistant add-on.  All changes go through transactional server-side commands,
which also makes offline replay idempotent.
"""
import asyncio
import json
import logging
import os
import shutil
from base64 import urlsafe_b64decode, urlsafe_b64encode
from binascii import Error as BinasciiError
from collections.abc import Callable
from contextlib import contextmanager
from datetime import date, datetime, timedelta, timezone
from hashlib import scrypt, sha256
from hmac import compare_digest, digest as hmac_digest
from pathlib import Path
from secrets import token_bytes
from threading import Condition
from time import monotonic
from typing import Annotated, Literal
from urllib.parse import quote
from uuid import NAMESPACE_URL, UUID, uuid5

import httpx
import jwt
from fastapi import Depends, FastAPI, Header, HTTPException, Query, Request, Response
from fastapi.concurrency import run_in_threadpool
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.routing import APIRoute
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from fastapi.staticfiles import StaticFiles
from pydantic import AfterValidator, BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import and_, delete, func, select, text, update
from sqlalchemy.exc import DataError, IntegrityError, OperationalError
from sqlalchemy.orm import Session
from starlette.exceptions import HTTPException as FrameworkError

from app import homeassistant
from app.database import Base, SessionLocal, add_new_columns, create_tables, engine, wait_until_ready
from app.models import (Inventory, InventoryStatus, MaintenanceEntry, MaintenanceTask, Product, ProductBarcode,
                        ShoppingListItem, ShoppingStatus, StorageLocation, Transaction, User, UserRole)
from app.rules import MAX_PACKAGE_SIZE, next_due, pieces
from app.texts import LANGUAGES, Amount, best_language, log_text, text as translated

API_VERSION = "1.0.9"
DATA_DIR = Path(os.getenv("FOODSTOCK_DATA_DIR", "/data/foodstock"))
JWT_SECRET = os.getenv("JWT_SECRET", "")
DEFAULT_JWT_SECRET = "CHANGE-ME-use-a-random-secret-with-at-least-32-characters"
JWT_EXPIRES_HOURS = int(os.getenv("JWT_EXPIRES_HOURS", "168"))
LOGIN_ATTEMPTS, LOGIN_PAUSE_SECONDS = 5, 60
LOCK_SECONDS = 4  # Far longer than any booking takes. PostgreSQL counts it for each step of waiting, and the app gives up after 10 seconds.
BARCODE_LOCK = 107  # Any number, the lock only exists within the database of FoodStock.
MAX_STOCK_TARGET = 100_000  # Below every barcode, which can end up in the wrong field when scanning.
MAX_IMAGE_BYTES = 10 * 1024 * 1024
EXTERNAL_IMAGE_SECONDS = 20
IMAGE_TYPES = {".jpg": "image/jpeg", ".png": "image/png", ".webp": "image/webp"}
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/token")

app = FastAPI(title="FoodStock API", version=API_VERSION, description="Private authenticated FoodStock API. Texts for the user follow the header `Accept-Language`, without it they are German")
WEB_TEXTS = "const LANGUAGES=" + json.dumps({language: {name: value for name, value in texts.items() if name in ("name", "flag", "date", "months", "units", "web")} for language, texts in LANGUAGES.items()}, ensure_ascii=False)
@app.get("/ui/texts.js", include_in_schema=False)  # Has to come before the folder in the next line.
def web_texts(): return Response(WEB_TEXTS, media_type="text/javascript", headers={"Cache-Control": "no-cache"})
app.mount("/ui", StaticFiles(directory=Path(__file__).parent / "static", html=True), name="ui")

def db_session():
    db = SessionLocal()
    try: yield db
    finally: db.close()
DB = Annotated[Session, Depends(db_session)]

class AnswerLanguage:
    """Notes the language of each request for the texts below and names it in the answer. The web interface has all languages in it."""
    def __init__(self, app): self.app = app
    async def __call__(self, scope, receive, send):
        if scope["type"] != "http": return await self.app(scope, receive, send)
        language = best_language(",".join(value.decode("latin-1") for name, value in scope["headers"] if name == b"accept-language"))
        scope.setdefault("state", {})["language"] = language
        async def named(message):
            if message["type"] == "http.response.start" and not scope["path"].startswith("/ui"): message["headers"] = [*message.get("headers", []), (b"content-language", language.encode()), (b"vary", b"Accept-Language")]
            await send(message)
        await self.app(scope, receive, named)
app.add_middleware(AnswerLanguage)

class Refused(HTTPException):
    """Used for all errors below. `code` is stable and meant for clients, its text is under "errors" in app/languages."""
    def __init__(self, status_code: int, code: str, headers: dict[str, str] | None = None, **values):
        super().__init__(status_code, code, headers); self.code, self.values = code, values
# What the framework refuses by itself. The app recognizes an older server by the text "Not Found", so it stays the same in every language.
FRAMEWORK_CODES = {400: "unreadable_request", 401: "not_logged_in", 404: "unknown_address", 405: "method_not_allowed"}
@app.exception_handler(FrameworkError)
async def refused(request: Request, error: FrameworkError):
    """Answer with the code and its text in the language of the request."""
    language = request.state.language
    if isinstance(error, Refused): return JSONResponse({"detail": translated(language, f"errors.{error.code}", **error.values), "code": error.code}, error.status_code, error.headers)
    code = FRAMEWORK_CODES.get(error.status_code, f"http_{error.status_code}")
    # Apps before 0.6.0 name no language. They get the same English text as ever.
    known = code in LANGUAGES[language]["errors"] and "accept-language" in request.headers
    return JSONResponse({"detail": translated(language, f"errors.{code}") if known else error.detail, "code": code}, error.status_code, error.headers)
@app.exception_handler(RequestValidationError)
async def invalid_input(request: Request, error: RequestValidationError):
    """Answer with one readable text like all other errors, instead of FastAPI's English list."""
    language = request.state.language; fields, problems = LANGUAGES[language]["fields"], LANGUAGES[language]["problems"]
    def field(e: dict) -> str: name = next(part for part in reversed(e["loc"]) if isinstance(part, str)); return fields.get(name, name)  # Numbers are positions in a list.
    def problem(e: dict) -> str: name = str(e["ctx"]["error"]) if e["type"] == "value_error" else e["type"]; return translated(language, f"problems.{name if name in problems else 'invalid'}", **{**e.get("ctx", {}), "field": field(e)})
    texts = [problem(e) for e in error.errors() if e["type"] != "json_invalid"]
    if not texts: return JSONResponse({"detail": translated(language, "errors.unreadable_request"), "code": "unreadable_request"}, 422)
    return JSONResponse({"detail": ", ".join(texts), "code": "invalid_input"}, 422)
@app.exception_handler(DataError)
async def unstorable_input(request: Request, error: DataError):
    """The database refuses a value that passed the checks below, for example a far too large number in the address."""
    logging.getLogger("uvicorn.error").warning(log_text("input_refused", error=type(error.orig).__name__))
    return JSONResponse({"detail": translated(request.state.language, "errors.unstorable_input"), "code": "unstorable_input"}, 422)

# In these checks, a ValueError contains the name of its text under "problems" in app/languages.
def storable(text: str) -> str:
    """PostgreSQL stores neither the character NUL nor one half of a pair of characters, which JSON can contain."""
    try: text.encode()
    except UnicodeEncodeError: text = "\0"
    if "\0" in text: raise ValueError("invalid_character")
    return text
Text = Annotated[str, AfterValidator(storable)]
def addressable(barcode: str) -> str:
    """Further barcodes are changed, removed and scanned as part of an address. There, a slash separates, and "." and ".." get lost."""
    if not barcode.isprintable(): raise ValueError("invalid_character")
    if "/" in barcode: raise ValueError("contains_slash")
    if barcode in (".", ".."): raise ValueError("invalid")
    return barcode
def not_reserved(operation_id: UUID) -> UUID:
    """Numbers from undo_id() are predictable. A client that used one could make a withdrawal look undone."""
    if operation_id.version == 5: raise ValueError("reserved_uuid")
    return operation_id
OperationId = Annotated[UUID, AfterValidator(not_reserved)]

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
    package_size: int = Field(default=1, ge=1, le=MAX_PACKAGE_SIZE, description="Pieces in one package, 10 for a carton of eggs. Clients suggest it as the quantity to store, all quantities stay in pieces")

    @field_validator("barcode")
    @classmethod
    def empty_is_none(cls, barcode: str | None) -> str | None:
        """Barcodes are unique, so only one product could have an empty one."""
        return barcode if barcode and barcode.strip() else None
class ProductUpdate(ProductIn): active: bool = None  # Can be left out, but not emptied with null.
class BarcodeUpdate(BaseModel): package_size: int = Field(ge=1, le=MAX_PACKAGE_SIZE, description="Pieces in the package with this barcode")
class BarcodeIn(BaseModel):
    barcode: Annotated[Text, AfterValidator(addressable)] = Field(min_length=1, max_length=32, pattern=r"\S", description="Without a slash, line breaks and other control characters")
    package_size: int = Field(default=1, ge=1, le=MAX_PACKAGE_SIZE, description="Pieces in the package with this barcode")
class MergeIn(BaseModel): source_id: int = Field(description="The product that is merged into this one and then deleted")
class BarcodeOut(BaseModel): barcode: str; package_size: int
class ProductOut(BaseModel):
    """Has no limits on purpose: values stored by older versions must stay readable."""
    model_config = ConfigDict(from_attributes=True)
    barcode: str | None; name: str; manufacturer: str | None; category: str | None; unit: str
    default_storage_location_id: int | None; minimum_stock: int; ideal_stock: int | None; package_size: int
    id: int; image_path: str | None; active: bool; created_at: datetime; updated_at: datetime
    stock: int = 0
    surplus: int = Field(default=0, description="By how much the packages in `GET /inventory` exceed `stock`. Only possible with data from before 1.0.4, a correction resolves it")
    extra_barcodes: list[BarcodeOut] = Field(description="Further barcodes, for example the one on a six-pack, in the order in which they were added. `package_size` above belongs to `barcode`")
class InventoryIn(BaseModel):
    product_id: int; quantity: int = Field(default=1, ge=1, le=1000)
    expiration_date: date | None = None; storage_location_id: int | None = None
    save_expiration_image: bool = False; client_operation_id: OperationId | None = None
    settle_missing: bool = Field(default=False, description="What is missing was taken from this new package. Has no effect if nothing is missing or other packages are listed")
    package_size: int | None = Field(default=None, ge=1, le=MAX_PACKAGE_SIZE, description="Pieces in one package, remembered for the product or for its `barcode`. Changes no quantity, `quantity` is always in pieces")
    barcode: str | None = Field(default=None, description="The barcode that was scanned, `package_size` is remembered for it. If it does not belong to the product, no size is remembered")
class ConsumeIn(BaseModel):
    quantity: int = Field(default=1, ge=1, le=1000); reason: Text | None = Field(default="verbraucht", max_length=1000)
    inventory_id: int | None = None; client_operation_id: OperationId | None = None
class PackageIn(BaseModel): inventory_id: int; quantity: int = Field(ge=1)
class CorrectIn(BaseModel):
    quantity_delta: int = Field(ge=-1000, le=1000); reason: Text = Field(min_length=3, max_length=1000)
    packages: list[PackageIn] | None = Field(default=None, description="The packages that are gone. Required if it is not clear which ones")
    client_operation_id: OperationId | None = None

    @field_validator("packages")
    @classmethod
    def each_package_once(cls, packages: list[PackageIn] | None) -> list[PackageIn] | None:
        if packages and len({i.inventory_id for i in packages}) < len(packages): raise ValueError("package_twice")
        return packages
class ShoppingUpdate(BaseModel): status: ShoppingStatus
class BookingOut(BaseModel):
    """`already_applied` means that the same `client_operation_id` was booked before and nothing has changed now."""
    status: Literal["created", "consumed", "corrected", "undone", "already_applied"]
    inventory_id: int = Field(default=None, description="Only for `created`")
    stock: int
class InventoryOut(BaseModel):
    id: int; product_id: int; product_name: str; manufacturer: str | None; unit: str; quantity: int
    expiration_date: date | None; storage_location_id: int | None; status: InventoryStatus; added_at: datetime
class ShoppingOut(BaseModel): product_id: int; name: str; manufacturer: str | None; unit: str; quantity: int; status: ShoppingStatus
class ShoppingStatusOut(BaseModel): status: ShoppingStatus
class TransactionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int; product_id: int; inventory_id: int | None; user_id: int; event: str; quantity_delta: int
    reason: str | None; client_operation_id: UUID | None; created_at: datetime
class TransactionRow(BaseModel): Transaction: TransactionOut; name: str = Field(description="Product name"); username: str; expiration_date: date | None = Field(description="Expiration date of the package that was changed"); undone: bool | None = Field(description="Whether this withdrawal was undone. Null for everything that is not a withdrawal and cannot be undone")
class ExpiringCounts(BaseModel): expired: int; urgent: int; soon: int; upcoming: int
class MaintenanceCounts(BaseModel): due: int = Field(description="Due today or earlier"); soon: int = Field(description="Due within the next 7 days")
class DashboardOut(BaseModel): inventory_units: int; expiring: ExpiringCounts; shopping_items: int; maintenance: MaintenanceCounts
class PromptOut(BaseModel): prompt: str
class DeactivatedOut(BaseModel): status: Literal["deactivated"]; id: int
class Suggestion(BaseModel): barcode: str; name: str | None; manufacturer: str | None; category: str | None; remote_image_url: str | None; package_size: int | None = Field(default=None, description="Pieces in one package as Open Food Facts states them, a guess to be confirmed by the user")
class ExternalOut(BaseModel): found: bool; source: Literal["openfoodfacts"] | None; suggestion: Suggestion | None
class ScanOut(BaseModel):
    """A known product comes with `product`, an unknown one with `suggestion`, which is null if Open Food Facts does not know it either."""
    found: bool; source: Literal["local", "openfoodfacts"] | None; product: ProductOut = None; suggestion: Suggestion | None = None
    package_size: int | None = Field(default=None, description="Pieces in the package with exactly this barcode. Only for a known product")
    package_size_hint: int | None = Field(default=None, description="Pieces in one package according to the name of a known product. Only for its main barcode and while its `package_size` is 1")
IntervalUnit = Literal["day", "week", "month", "year"]
class TaskIn(BaseModel):
    """Without an interval, it is a single job."""
    name: Text = Field(min_length=1, max_length=120, pattern=r"\S"); note: Text | None = Field(default=None, max_length=1000)
    interval_count: int | None = Field(default=None, ge=1, le=999); interval_unit: IntervalUnit | None = None
    due_date: date
class TaskUpdate(BaseModel):
    # Name, due date and active can be left out, but not emptied with null.
    name: Text = Field(default=None, min_length=1, max_length=120, pattern=r"\S"); note: Text | None = Field(default=None, max_length=1000)
    interval_count: int | None = Field(default=None, ge=1, le=999); interval_unit: IntervalUnit | None = None
    due_date: date = None; active: bool = None
class TaskOut(BaseModel):
    id: int; name: str; note: str | None; interval_count: int | None; interval_unit: IntervalUnit | None
    due_date: date | None = Field(description="Null once a single job is done")
    last_done_on: date | None; last_done_by: str | None; active: bool
class DoneIn(BaseModel):
    done_on: date | None = Field(default=None, description="Today if left out"); client_operation_id: UUID | None = None
class DoneOut(BaseModel):
    """`already_applied` means that the same `client_operation_id` was entered before, or the entry was undone before. Nothing has changed now."""
    status: Literal["done", "undone", "already_applied"]; completion_id: int; task: TaskOut
class CompletionOut(BaseModel):
    id: int; done_on: date; username: str; recorded_at: datetime; undone: bool
    can_undo: bool = Field(description="Whether the current user can undo this entry: only the latest one, and only the own one unless administrator")
class Problem(BaseModel):
    detail: str = Field(description="Text that can be shown to the user, in the language of the answer")
    code: str = Field(description="Stable name of the error. `docs/05-api.md` lists all of them")

def problems(texts: dict[int, str]) -> dict:
    """Describe the errors of an endpoint for the API documentation. See openapi() for 401, 403 and 422."""
    return {status: {"model": Problem, "description": text} for status, text in texts.items()}
NO_PRODUCT = {404: "Unknown product"}
NO_TASK = {404: "Unknown or removed task"}
BUSY = {503: "Another change of this product takes too long, the request can be repeated"}
TASK_BUSY = {503: "Another change of this task takes too long, the request can be repeated"}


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

def same_name(db: Session, name: str) -> list[User]:
    """All users whose name differs at most in capital letters and surrounding spaces, phone keyboards like to add them.

    Compared here and not in the database, which treats umlauts differently depending on its settings. There are only a few users.
    """
    return [user for user in db.scalars(select(User).order_by(User.id)) if user.username.strip().lower() == name.strip().lower()]
def find_user(db: Session, name: str) -> User | None:
    """If several users have almost the same name, it has to be spelled exactly."""
    users = same_name(db, name)
    for spelling in (name, name.strip()):
        for user in users:
            if user.username == spelling: return user
    return users[0] if len(users) == 1 else None

_failures: dict[tuple[str, str], list[float]] = {}
_checking: set[tuple[str, str]] = set()
_logins = Condition()
@contextmanager
def login_attempt(who: tuple[str, str]):
    """Surrounds the check of a password and refuses it after too many wrong ones.

    Counted per name and address, so nobody can lock out other people or other devices. Attempts for the
    same name and address are checked one after the other: so only wrong passwords count, and sending
    many at once does not help either.
    """
    def refuse(seconds: int): raise Refused(429, "too_many_attempts", headers={"Retry-After": str(seconds)}, count=seconds)
    with _logins:
        if not _logins.wait_for(lambda: who not in _checking, LOCK_SECONDS): refuse(LOCK_SECONDS)
        now = monotonic()
        for key, times in list(_failures.items()):
            if times[-1] <= now - LOGIN_PAUSE_SECONDS: del _failures[key]
        times = [t for t in _failures.get(who, []) if t > now - LOGIN_PAUSE_SECONDS]
        if len(times) >= LOGIN_ATTEMPTS: refuse(int(times[0] + LOGIN_PAUSE_SECONDS - now) + 1)
        _checking.add(who)
    try: yield; times = []
    except HTTPException: times.append(now); raise
    finally:
        with _logins:
            if times: _failures[who] = times
            else: _failures.pop(who, None)
            _checking.remove(who); _logins.notify_all()

def current_user(token: Annotated[str, Depends(oauth2_scheme)], db: DB) -> User:
    try:
        payload = jwt.decode(token, JWT_SECRET, algorithms=["HS256"])
        user_id = int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        raise Refused(401, "token_invalid", headers={"WWW-Authenticate": "Bearer"})
    user = db.get(User, user_id)
    if not user or not user.active: raise Refused(401, "user_inactive")
    if not token_matches(user, payload.get("pwd")): raise Refused(401, "password_changed", headers={"WWW-Authenticate": "Bearer"})
    return user
CurrentUser = Annotated[User, Depends(current_user)]
def admin(user: CurrentUser) -> User:
    if user.role != UserRole.ADMIN: raise Refused(403, "admin_required")
    return user
Admin = Annotated[User, Depends(admin)]

def ensure_product(db: Session, product_id: int) -> Product:
    product = db.get(Product, product_id)
    if not product: raise Refused(404, "product_not_found")
    return product
LOCKABLE = {Product: ("product_not_found", "product_busy"), MaintenanceTask: ("task_not_found", "task_busy")}
@contextmanager
def waiting(db: Session, busy: str):
    """Surrounds changes that need a lock, and gives up if it takes too long to get it.

    Locks end with the block, also after an error or without a change: the session is closed much
    later, and until then other requests would wait for nothing.
    """
    try:
        if db.get_bind().dialect.name == "postgresql": db.execute(text(f"SET LOCAL lock_timeout = '{LOCK_SECONDS}s'"))
        yield
    except OperationalError as error:
        if getattr(error.orig, "sqlstate", None) != "55P03": raise  # lock_not_available
        raise Refused(503, busy)
    finally: db.rollback()  # Nothing is left to undo after a commit.
@contextmanager
def locked(db: Session, row_id: int, kind: type[Base] = Product):
    """Surrounds every change to a product, its stock or its shopping list. They happen one after the other per product.
    The same goes for a maintenance task and its history.

    Everything read inside includes what earlier requests have saved. SQLite has no row locks.
    After a commit, the product can be gone at any moment, because someone merges it into another one.
    """
    with waiting(db, LOCKABLE[kind][1]):
        row = db.get(kind, row_id, with_for_update=True, populate_existing=True)
        if not row: raise Refused(404, LOCKABLE[kind][0])
        yield row
def lock_barcodes(db: Session):
    """Call this before checking and assigning a barcode. Others who want to do the same wait until this transaction ends.

    A barcode is either in products or in product_barcodes, and no index covers both tables. Always lock
    the product first and then the barcodes, otherwise two requests could wait for each other.
    """
    if db.get_bind().dialect.name == "postgresql": db.execute(text(f"SELECT pg_advisory_xact_lock({BARCODE_LOCK})"))
def find_barcode(db: Session, barcode: str) -> tuple[Product, ProductBarcode | None] | None:
    """Return the product with this barcode, also a removed one. The second value is None for its main barcode."""
    if product := db.scalar(select(Product).where(Product.barcode == barcode)): return product, None
    row = db.execute(select(Product, ProductBarcode).join(ProductBarcode).where(ProductBarcode.barcode == barcode)).first()
    return (row[0], row[1]) if row else None
@contextmanager
def unique(db: Session, code: str):
    """Two requests at once can both pass the check before. Then the unique index stops the second one here."""
    try: yield
    except IntegrityError: db.rollback(); raise Refused(409, code)
def ensure_location(db: Session, location_id: int | None):
    if location_id is not None and not db.get(StorageLocation, location_id): raise Refused(422, "unknown_location")
def all_amounts(db: Session, product_ids: list[int]) -> dict[int, tuple[int, int]]:
    """Return the quantity in packages and the missing quantity of each product."""
    rows = db.execute(select(Inventory.product_id, Inventory.status, func.sum(Inventory.quantity)).where(Inventory.product_id.in_(product_ids)).group_by(Inventory.product_id, Inventory.status))
    sums = {(product_id, status): int(quantity) for product_id, status, quantity in rows}
    return {i: (sums.get((i, InventoryStatus.ACTIVE), 0), sums.get((i, InventoryStatus.MISSING), 0)) for i in product_ids}
def amounts(db: Session, product_id: int) -> tuple[int, int]: return all_amounts(db, [product_id])[product_id]
def stock(db: Session, product_id: int) -> int: listed, missing = amounts(db, product_id); return listed - missing
def products_out(db: Session, products: list[Product]) -> list[ProductOut]:
    """Build the public representation with derived stock and further barcodes. Two queries, however many products there are."""
    ids = [p.id for p in products]; sums, further = all_amounts(db, ids), {i: [] for i in ids}
    for product_id, barcode, size in db.execute(select(ProductBarcode.product_id, ProductBarcode.barcode, ProductBarcode.package_size).where(ProductBarcode.product_id.in_(ids)).order_by(ProductBarcode.id)): further[product_id].append({"barcode": barcode, "package_size": size})
    def out(p: Product) -> ProductOut:
        data = {column.name: getattr(p, column.name) for column in Product.__table__.columns}; listed, missing = sums[p.id]
        return ProductOut(**data, stock=listed - missing, surplus=listed - max(0, listed - missing), extra_barcodes=further[p.id])
    return [out(p) for p in products]
def product_out(db: Session, product: Product) -> ProductOut: return products_out(db, [product])[0]
def saved(db: Session, product: Product) -> ProductOut:
    """Commit and return the product. It is read before, because afterwards somebody else can merge it into another one."""
    db.flush(); db.refresh(product); result = product_out(db, product); db.commit(); return result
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
            db.rollback(); logging.warning(log_text("shopping_not_repaired", product=product_id, error=type(error).__name__))
def repair_barcodes(db: Session):
    """Until 1.0.6, nobody knew about further barcodes. After a downgrade, one of them can have become the main one of a product: this later choice counts."""
    removed = db.execute(delete(ProductBarcode).where(ProductBarcode.barcode.in_(select(Product.barcode).where(Product.barcode.is_not(None))))).rowcount; db.commit()
    if removed: logging.warning(log_text("barcodes_removed", count=removed))
def duplicate(db: Session, operation_id: UUID | None):
    return bool(operation_id and db.scalar(select(Transaction.id).where(Transaction.client_operation_id == operation_id)))
def add_audit(db: Session, product_id: int, user_id: int, event: str, delta: int, operation_id: UUID | None, reason: str | None, inventory_id: int | None = None):
    db.add(Transaction(product_id=product_id, user_id=user_id, inventory_id=inventory_id, event=event, quantity_delta=delta, reason=reason, client_operation_id=operation_id))
def undo_id(transaction_id: int) -> UUID:
    """The operation number of the booking that undoes a line of history. It is unique, so each line is undone only once."""
    return uuid5(NAMESPACE_URL, f"foodstock/transactions/{transaction_id}/undo")
def book(db: Session, product_id: int, user: User, operation_id: UUID | None, booking: Callable[[Product], dict]) -> dict:
    """Run a booking and update the shopping list. The same operation is booked once, however often and fast it is sent."""
    try:
        with locked(db, product_id) as p:
            try:
                if not duplicate(db, operation_id):
                    result = booking(p); update_shopping(db, p, user.id); amount = stock(db, product_id); db.commit()
                    return {**result, "stock": amount}
            except IntegrityError:
                # The lock does not cover the same operation for another product, the unique index does.
                db.rollback()
                if not duplicate(db, operation_id): raise
            return {"status": "already_applied", "stock": stock(db, product_id)}
    except HTTPException as error:
        # Sent again after the product was merged into another one: the booking is there now. A 404 would ask for a second one.
        moved = operation_id and error.status_code == 404 and db.scalar(select(Transaction.product_id).where(Transaction.client_operation_id == operation_id))
        if not moved: raise
        return {"status": "already_applied", "stock": stock(db, moved)}
def expiration_level(expiration: date) -> str:
    days = (expiration - date.today()).days
    if days < 0: return "expired"
    if days <= 3: return "urgent"
    if days <= 7: return "soon"
    return "later"
def ai_prompt(db: Session, language: str) -> str:
    rows = db.execute(select(Inventory, Product.name, Product.unit).join(Product).where(Inventory.status == InventoryStatus.ACTIVE).order_by(Inventory.expiration_date.is_(None), Inventory.expiration_date, Product.name)).all()
    expiring, remaining = [], []
    for entry, name, unit in rows:
        line = f"item_{expiration_level(entry.expiration_date)}" if entry.expiration_date else "item"
        line = translated(language, f"prompt.{line}", name=name, amount=Amount(entry.quantity, unit), date=entry.expiration_date)
        if entry.expiration_date and entry.expiration_date <= date.today() + timedelta(days=14): expiring.append(line)
        else: remaining.append(line)
    return translated(language, "prompt.text", expiring="\n".join(expiring) or translated(language, "prompt.no_expiring"), remaining="\n".join(remaining) or translated(language, "prompt.no_remaining"))

@app.on_event("startup")
def startup():
    if len(JWT_SECRET) < 32 or JWT_SECRET == DEFAULT_JWT_SECRET:
        raise RuntimeError(log_text("jwt_secret_unusable"))
    for folder in (DATA_DIR / "products", DATA_DIR / "expiration-images", DATA_DIR / "backups", DATA_DIR / "exports"): folder.mkdir(parents=True, exist_ok=True)
    wait_until_ready()
    create_tables(); add_new_columns()
    username, password = os.getenv("INITIAL_ADMIN_USERNAME", "").strip(), os.getenv("INITIAL_ADMIN_PASSWORD")
    reset = os.getenv("RESET_ADMIN_PASSWORD") == "true"
    with SessionLocal() as db:
        has_users = db.scalar(select(User.id).limit(1)) is not None
        if not has_users and (not username or len(password or "") < 12):
            raise RuntimeError(log_text("first_start_needs_admin"))
        if username and password:
            user = find_user(db, username)
            if not user: db.add(User(username=username, password_hash=hash_password(password), role=UserRole.ADMIN))
            elif reset:
                if len(password) < 12: raise RuntimeError(log_text("admin_password_too_short"))
                if not verify_password(password, user.password_hash): user.password_hash = hash_password(password)  # Only then, it ends all sessions.
                user.role, user.active = UserRole.ADMIN, True
            db.commit()
        repair_shopping_list(db); repair_barcodes(db)
    homeassistant.start(SessionLocal, DATA_DIR)

@app.on_event("shutdown")
def shutdown(): homeassistant.stop()

@app.get("/", tags=["system"])
def root(request: Request):
    """Say which version is running. A browser is sent on to the web interface, so that its address is easier to type."""
    if "text/html" in request.headers.get("accept", ""): return RedirectResponse("ui/", headers={"Vary": "Accept"})
    return {"application": "FoodStock", "status": "ok", "version": API_VERSION}
@app.get("/health", tags=["system"], responses=problems({503: "Database not reachable"}))
def health():
    try:
        with engine.connect() as con: con.exec_driver_sql("SELECT 1")
        return {"status": "healthy", "database": "connected"}
    except Exception: raise Refused(503, "database_unreachable")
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
    tasks_until = lambda days: int(db.scalar(select(func.count()).select_from(MaintenanceTask).where(MaintenanceTask.active, MaintenanceTask.due_date <= date.today() + timedelta(days=days))) or 0)
    due = tasks_until(0)
    shopping_count = int(db.scalar(select(func.count()).select_from(ShoppingListItem).where(ShoppingListItem.status.in_((ShoppingStatus.NEEDED, ShoppingStatus.ON_LIST)))) or 0)
    return {"inventory_units": active_count, "expiring": {"expired": sum(i.expiration_date < date.today() for i in expiring_rows), "urgent": sum(date.today() <= i.expiration_date <= date.today() + timedelta(days=3) for i in expiring_rows), "soon": sum(date.today() + timedelta(days=4) <= i.expiration_date <= date.today() + timedelta(days=7) for i in expiring_rows), "upcoming": sum(date.today() + timedelta(days=8) <= i.expiration_date <= date.today() + timedelta(days=14) for i in expiring_rows)}, "shopping_items": shopping_count, "maintenance": {"due": due, "soon": tasks_until(7) - due}}
@app.get("/ai/prompt", response_model=PromptOut, tags=["recipes"])
def recipe_prompt(request: Request, _: CurrentUser, db: DB):
    """A text in the language of the answer. Product names stay as they were entered."""
    return {"prompt": ai_prompt(db, request.state.language)}

@app.post("/auth/token", response_model=Token, tags=["auth"], responses=problems({401: "Wrong user name or password", 429: "Too many attempts, `Retry-After` contains the seconds to wait"}))
def login(form: Annotated[OAuth2PasswordRequestForm, Depends()], request: Request, db: DB):
    user = find_user(db, form.username)
    who = (user.username if user else form.username.strip().lower()[:80], request.client.host if request.client else "")
    db.rollback()  # Returns the connection, the next line may have to wait.
    with login_attempt(who):
        user = find_user(db, form.username)
        correct = verify_password(form.password, user.password_hash if user else NOBODY)
        if not user or not user.active or not correct: raise Refused(401, "login_failed", headers={"WWW-Authenticate": "Bearer"})
    expires = datetime.now(timezone.utc) + timedelta(hours=JWT_EXPIRES_HOURS)
    token = jwt.encode({"sub": str(user.id), "role": user.role.value, "pwd": password_mark(user), "exp": expires}, JWT_SECRET, algorithm="HS256")
    db.rollback()  # As above, sending the answer may have to wait too.
    return Token(access_token=token)
@app.get("/auth/me", response_model=UserOut, tags=["auth"])
def me(user: CurrentUser): return user
@app.get("/users", response_model=list[UserOut], tags=["users"])
def users(_: Admin, db: DB): return list(db.scalars(select(User).order_by(User.username)))
@app.post("/users", response_model=UserOut, status_code=201, tags=["users"], responses=problems({409: "User name already exists"}))
def create_user(data: UserCreate, _: Admin, db: DB):
    if same_name(db, data.username): raise Refused(409, "username_taken")
    user = User(username=data.username, password_hash=hash_password(data.password), role=data.role); db.add(user)
    with unique(db, "username_taken"): db.commit()
    db.refresh(user); return user
@app.patch("/users/{user_id}", response_model=UserOut, tags=["users"], responses=problems({404: "Unknown user"}))
def update_user(user_id: int, data: UserUpdate, actor: Admin, db: DB):
    """A new password ends all sessions of the user. Administrators cannot deactivate or demote themselves."""
    user = db.get(User, user_id)
    if not user: raise Refused(404, "user_not_found")
    if user.id == actor.id and data.active is False: raise Refused(422, "cannot_deactivate_self")
    if user.id == actor.id and data.role == UserRole.USER: raise Refused(422, "cannot_demote_self")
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
    if location and location.active: raise Refused(409, "location_taken")
    if location: location.active, location.parent_id = True, data.parent_id  # Removed earlier, names are unique.
    else: location = StorageLocation(**data.model_dump()); db.add(location)
    with unique(db, "location_taken"): db.commit()
    db.refresh(location); return location
@app.patch("/storage-locations/{location_id}", response_model=LocationOut, tags=["locations"], responses=problems({404: "Unknown location", 409: "Name already exists"}))
def update_location(location_id: int, data: LocationUpdate, _: Admin, db: DB):
    """Only the values sent are changed. `active: false` removes the location."""
    location = db.get(StorageLocation, location_id)
    if not location: raise Refused(404, "location_not_found")
    ensure_location(db, data.parent_id)
    other = db.scalar(select(StorageLocation).where(StorageLocation.name == data.name, StorageLocation.id != location_id)) if data.name else None
    if other: raise Refused(409, "location_taken" if other.active else "removed_location_taken")
    for key, value in data.model_dump(exclude_unset=True).items(): setattr(location, key, value)
    with unique(db, "location_taken"): db.commit()
    db.refresh(location); return location

@app.get("/products", response_model=list[ProductOut], tags=["products"])
def products(_: CurrentUser, db: DB, include_inactive: bool = Query(default=False)):
    statement = select(Product).order_by(Product.name)
    if not include_inactive: statement = statement.where(Product.active)
    return products_out(db, list(db.scalars(statement)))
@app.get("/products/{product_id}", response_model=ProductOut, tags=["products"], responses=problems(NO_PRODUCT))
def product(product_id: int, _: CurrentUser, db: DB):
    p = ensure_product(db, product_id); return product_out(db, p)
@app.post("/products", response_model=ProductOut, status_code=201, tags=["products"], responses=problems({409: "Barcode already exists, also as a further barcode", 503: "Another change of barcodes takes too long, the request can be repeated"}))
def create_product(data: ProductIn, user: CurrentUser, db: DB):
    with waiting(db, "other_product_busy"):
        if data.barcode:
            lock_barcodes(db)
            if find_barcode(db, data.barcode): raise Refused(409, "barcode_taken")
        ensure_location(db, data.default_storage_location_id)
        p = Product(**data.model_dump()); db.add(p)
        with unique(db, "barcode_taken"): db.flush()
        update_shopping(db, p, user.id); return saved(db, p)
@app.patch("/products/{product_id}", response_model=ProductOut, tags=["products"], responses=problems({**NO_PRODUCT, 409: "Barcode already exists, also as a further barcode", **BUSY}))
def patch_product(product_id: int, data: ProductUpdate, user: Admin, db: DB):
    """Only the values sent are changed, `name` is always required."""
    with locked(db, product_id) as p:
        if data.barcode and data.barcode != p.barcode:
            lock_barcodes(db); known = find_barcode(db, data.barcode)
            if known: raise Refused(409, "barcode_taken" if known[0].id != p.id else "barcode_already_further")
        ensure_location(db, data.default_storage_location_id)
        for key, value in data.model_dump(exclude_unset=True).items(): setattr(p, key, value)
        with unique(db, "barcode_taken"): db.flush()
        # Changed target quantities must reach the shopping list without waiting for the next booking.
        update_shopping(db, p, user.id); return saved(db, p)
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
        p.image_path, p.updated_at = str(target.relative_to(DATA_DIR)), func.now(); stored = saved(db, p)
    # The old file is needed until the new path is saved, and the lock keeps the files of a simultaneous upload safe.
    try:
        with locked(db, product_id) as p: remove_image_files(p.id, keep=DATA_DIR / p.image_path if p.image_path else None)
    except Exception as error:  # The new image is stored already, that is what counts for the answer.
        logging.getLogger("uvicorn.error").warning(log_text("old_image_kept", product=product_id, error=type(error).__name__))
    return stored
async def uploaded_image(request: Request) -> tuple[str | None, bytes]:
    """Read the form field "file" and stop as soon as the request exceeds the limit.

    An UploadFile parameter would store the whole request first, even before the login is checked.
    FastAPI's max_body_size is no replacement: the add-on may run with a version that lacks it.
    """
    received = 0
    async def receive():
        nonlocal received
        message = await request.receive(); received += len(message.get("body", b""))
        if received > MAX_IMAGE_BYTES + 64 * 1024: raise Refused(413, "image_too_large")
        return message
    async with Request(request.scope, receive).form(max_files=1) as form:
        file = form.get("file")
        if file is None or isinstance(file, str): raise Refused(422, "image_missing")
        content = await file.read(MAX_IMAGE_BYTES + 1)
        if len(content) > MAX_IMAGE_BYTES: raise Refused(413, "image_too_large")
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
    if content is None: raise Refused(404, "image_not_found")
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
    if not suffix: raise Refused(415, "image_type_not_allowed")
    return await run_in_threadpool(store_image, db, product_id, suffix, content)
@app.delete("/products/{product_id}/image", response_model=ProductOut, tags=["products"], responses=problems({**NO_PRODUCT, **BUSY}))
def delete_product_image(product_id: int, _: Admin, db: DB):
    """Deleting a missing image is not an error."""
    with locked(db, product_id) as p: remove_image_files(p.id); p.image_path = None; return saved(db, p)

# The endpoints below wait for the network. All others are plain functions, which FastAPI runs in threads.
# These here share one event loop with the whole server: a database access that has to wait would stop
# everything, so each one goes through run_in_threadpool.

def barcode_of(db: Session, product_id: int) -> str | None:
    """Return the main barcode of a product, or else its first further one. Also returns the connection to the pool, because waiting for the network follows."""
    barcode = ensure_product(db, product_id).barcode or db.scalar(select(ProductBarcode.barcode).where(ProductBarcode.product_id == product_id).order_by(ProductBarcode.id).limit(1)); db.rollback(); return barcode
async def open_food_facts(barcode: str) -> dict | None:
    """Return a product suggestion, or None if Open Food Facts does not know the barcode.

    Raises httpx.HTTPError or ValueError if the service cannot be reached or answers nonsense.
    """
    async with httpx.AsyncClient(timeout=5) as client:
        response = await client.get(f"https://world.openfoodfacts.org/api/v2/product/{quote(barcode, safe='')}.json", params={"fields": "product_name,brands,categories,image_url,quantity"})
    data = response.json()
    if not isinstance(data, dict): raise ValueError("Unexpected answer")
    item = data.get("product") if data.get("status") == 1 else None
    if not item: return None
    if not isinstance(item, dict): raise ValueError("Unexpected answer")
    return {"barcode": barcode, "name": item.get("product_name"), "manufacturer": item.get("brands"), "category": item.get("categories"), "remote_image_url": item.get("image_url"), "package_size": pieces(*(text for key in ("quantity", "product_name") if isinstance(text := item.get(key), str)))}

@app.get("/scan/{barcode}", tags=["products"], responses={200: {"model": ScanOut}})
async def scan(barcode: Text, _: CurrentUser, db: DB):
    """Look up a barcode in the own products, then at Open Food Facts. Nothing is stored."""
    def own_product() -> dict | None:
        known = find_barcode(db, barcode); found = None
        if known:
            p, further = known  # The name belongs to the main barcode, it says nothing about other packages.
            found = {"product": product_out(db, p), "package_size": (further or p).package_size, "package_size_hint": pieces(p.name) if not further and p.package_size == 1 else None}
        db.rollback(); return found
    local = await run_in_threadpool(own_product)
    if local: return {"found": True, "source": "local", **local}
    try: suggestion = await open_food_facts(barcode)
    except (httpx.HTTPError, ValueError): suggestion = None
    return {"found": False, "source": "openfoodfacts" if suggestion else None, "suggestion": suggestion, "package_size": None}

@app.get("/products/{product_id}/external", tags=["products"], responses={200: {"model": ExternalOut}, **problems({**NO_PRODUCT, 502: "Open Food Facts is not reachable"})})
async def external_product_data(product_id: int, _: CurrentUser, db: DB):
    """Look up public data for a known product by its main barcode, or else by its first further one. Never changes the local product."""
    barcode = await run_in_threadpool(barcode_of, db, product_id)
    if not barcode: raise Refused(422, "product_without_barcode")
    try: suggestion = await open_food_facts(barcode)
    except (httpx.HTTPError, ValueError): raise Refused(502, "open_food_facts_unreachable")
    return {"found": suggestion is not None, "source": "openfoodfacts" if suggestion else None, "suggestion": suggestion}

async def download_image(url: str) -> tuple[str, bytes] | None:
    """Load an image from Open Food Facts as (suffix, content), or None if it does not exist there.

    The address comes from outside, so every request may only go to openfoodfacts.org via https.
    """
    unusable = Refused(502, "external_image_unusable")
    try: address = httpx.URL(str(url))
    except httpx.InvalidURL: raise unusable
    # Redirects are followed by hand: each target is checked, and httpx would load their body without a limit.
    # Their image server often stalls for seconds. EXTERNAL_IMAGE_SECONDS still limits the whole download.
    async with httpx.AsyncClient(timeout=httpx.Timeout(15, connect=5), follow_redirects=False) as client:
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
    if not barcode: raise Refused(422, "product_without_barcode")
    try:
        # The httpx timeout only covers single steps, a slow server could stretch them endlessly.
        async with asyncio.timeout(EXTERNAL_IMAGE_SECONDS):
            suggestion = await open_food_facts(barcode)
            url = suggestion and suggestion["remote_image_url"]
            image = await download_image(url) if url else None
    except (httpx.HTTPError, ValueError, TimeoutError): raise Refused(502, "open_food_facts_unreachable")
    if not image: raise Refused(404, "external_image_not_found")
    return await run_in_threadpool(store_image, db, product_id, *image)

def active_entries(db: Session, p: Product) -> list[Inventory]:
    """What is there, in the order in which it is to be used up."""
    return list(db.scalars(select(Inventory).where(Inventory.product_id == p.id, Inventory.status == InventoryStatus.ACTIVE).order_by(Inventory.expiration_date.is_(None), Inventory.expiration_date, Inventory.added_at, Inventory.id)))
def earliest(entries: list[Inventory], quantity: int) -> list[tuple[Inventory, int]]:
    """Spread a quantity over the entries in their order. Stops when they are used up."""
    parts = []
    for entry in entries:
        if used := min(quantity, entry.quantity): parts.append((entry, used)); quantity -= used
    return parts
def take(db: Session, p: Product, user: User, parts: list[tuple[Inventory, int]], short: int) -> list[tuple[int, int]]:
    """Take quantities out of packages. What is needed but not there becomes missing stock. Returns the changes by entry."""
    changes = []
    for entry, quantity in parts:
        entry.quantity -= quantity; changes.append((entry.id, -quantity))
        if entry.quantity == 0: entry.status, entry.consumed_at = InventoryStatus.CONSUMED, datetime.now(timezone.utc)
    if short:
        missing = Inventory(product_id=p.id, quantity=short, status=InventoryStatus.MISSING, added_by=user.id); db.add(missing); db.flush()
        changes.append((missing.id, -short))
    return changes
def settle_missing(db: Session, p: Product, quantity: int) -> list[tuple[int, int]]:
    """Reduce missing stock by up to this quantity. Returns the changes by entry."""
    entries = list(db.scalars(select(Inventory).where(Inventory.product_id == p.id, Inventory.status == InventoryStatus.MISSING).order_by(Inventory.id)))
    parts = earliest(entries, quantity)
    for entry, used in parts:
        entry.quantity -= used
        if entry.quantity == 0: entry.status = InventoryStatus.DELETED
    return [(entry.id, used) for entry, used in parts]
def chosen_entry(db: Session, p: Product, active: list[Inventory], inventory_id: int, quantity: int) -> Inventory:
    """Return exactly the requested inventory entry if it can supply the whole quantity."""
    entry = db.get(Inventory, inventory_id)
    if not entry or entry.product_id != p.id: raise Refused(404, "package_of_other_product")
    if entry not in active: raise Refused(409, "package_gone")
    if entry.quantity < quantity: raise Refused(409, "package_too_small", available=Amount(entry.quantity, p.unit), requested=quantity)
    return entry
def record(db: Session, p: Product, user: User, event: str, changes: list[tuple[int, int]], reason: str | None, operation_id: UUID | None):
    """Write one line of history for each entry. The operation number is unique, so only the first one gets it."""
    for inventory_id, delta in changes: add_audit(db, p.id, user.id, event, delta, operation_id, reason, inventory_id); operation_id = None

@app.post("/inventory", response_model=BookingOut, response_model_exclude_unset=True, status_code=201, tags=["inventory"], responses=problems({**NO_PRODUCT, **BUSY}))
def add_inventory(data: InventoryIn, user: CurrentUser, db: DB):
    """Store new packages. Without a location, the default location of the product is used.

    If only missing stock is open, more was taken than was booked. With `settle_missing` it was taken from the
    new packages, which are reduced by it. Otherwise it came from packages that were never booked: the new
    entry holds the whole quantity and the missing stock is written off.

    Every user can set `package_size` here, because it is only the suggestion for next time. It belongs to
    the given `barcode`. Whatever this contains, it never keeps the packages from being stored.
    """
    def add(p: Product) -> dict:
        if data.package_size is not None:
            main = not (data.barcode or "").strip() or data.barcode == p.barcode
            package = p if main else next((b for b in db.scalars(select(ProductBarcode).where(ProductBarcode.product_id == p.id)) if b.barcode == data.barcode), None)
            if package: package.package_size = data.package_size
        ensure_location(db, data.storage_location_id); location_id = data.storage_location_id or p.default_storage_location_id
        listed, missing = amounts(db, p.id)
        # Next to packages, missing stock comes from before 1.0.4. Only a correction can tell what is really there.
        if not listed and not data.settle_missing: record(db, p, user, "corrected", settle_missing(db, p, missing), "Fehlmenge beim Einlagern ausgebucht", None)
        entry = Inventory(product_id=p.id, quantity=data.quantity, expiration_date=data.expiration_date, storage_location_id=location_id, added_by=user.id)
        db.add(entry); db.flush(); record(db, p, user, "added", [(entry.id, data.quantity)], "eingelagert", data.client_operation_id)
        if not listed and missing and data.settle_missing:
            settled = settle_missing(db, p, data.quantity); used = sum(quantity for _, quantity in settled)
            record(db, p, user, "corrected", take(db, p, user, [(entry, used)], 0), "schon vor dem Einlagern entnommen", None)
            record(db, p, user, "corrected", settled, "Fehlmenge mit der neuen Packung verrechnet", None)
        # Bought too little: what is still missing has to be bought again. book() removes the item if nothing is missing.
        if item := db.get(ShoppingListItem, p.id): item.status = ShoppingStatus.ON_LIST
        return {"status": "created", "inventory_id": entry.id}
    return book(db, data.product_id, user, data.client_operation_id, add)
@app.post("/products/{product_id}/consume", response_model=BookingOut, response_model_exclude_unset=True, tags=["inventory"], responses=problems({404: "Unknown product, or `inventory_id` does not belong to it", 409: "The entry given by `inventory_id` is not active or holds too little, nothing is booked", **BUSY}))
def consume(product_id: int, data: ConsumeIn, user: CurrentUser, db: DB):
    """Take from the packages that expire first, or exactly from the one given by `inventory_id`."""
    def use(p: Product) -> dict:
        entries = active_entries(db, p)
        if data.inventory_id is not None: entries = [chosen_entry(db, p, entries, data.inventory_id, data.quantity)]
        parts = earliest(entries, data.quantity)
        record(db, p, user, "consumed", take(db, p, user, parts, data.quantity - sum(used for _, used in parts)), data.reason, data.client_operation_id)
        return {"status": "consumed"}
    return book(db, product_id, user, data.client_operation_id, use)
@app.post("/products/{product_id}/correct", response_model=BookingOut, response_model_exclude_unset=True, tags=["inventory"], responses=problems({404: "Unknown product, or one of the `packages` does not belong to it", 409: "One of the `packages` is not active or holds too little, nothing is booked", **BUSY}))
def correct(product_id: int, data: CorrectIn, user: Admin, db: DB):
    """Change the total stock. Afterwards, the packages on the list match it again.

    `packages` names the packages that are gone. Their quantities add up to what is on the list too much:
    the sum of all packages minus the new stock. The server never chooses between packages. `packages` can
    be left out if none or all of them are gone, or if there is only one entry. What exceeds all packages
    becomes missing stock. Upwards, a new entry without expiration date is added.

    `quantity_delta` may only be 0 to choose packages for a product with a `surplus`.
    """
    def change(p: Product) -> dict:
        entries = active_entries(db, p); listed, missing = amounts(db, p.id)
        gone = max(0, listed - max(0, listed - missing + data.quantity_delta))
        if not gone and not data.quantity_delta: raise Refused(422, "correction_is_zero")
        if data.packages:
            parts = [(chosen_entry(db, p, entries, i.inventory_id, i.quantity), i.quantity) for i in data.packages]; chosen = sum(i.quantity for i in data.packages)
            if chosen != gone: raise Refused(422, "packages_do_not_add_up", chosen=Amount(chosen, p.unit), needed=Amount(gone, p.unit))
        elif len(entries) > 1 and 0 < gone < listed: raise Refused(422, "packages_required", needed=Amount(gone, p.unit))
        else: parts = earliest(entries, gone)
        rest = data.quantity_delta + gone  # Below 0: more is gone than was on the list. Above 0: more is there than was known.
        changes = take(db, p, user, parts, max(0, -rest))
        settled = settle_missing(db, p, max(0, rest)); new = max(0, rest) - sum(used for _, used in settled)
        if new: entry = Inventory(product_id=p.id, quantity=new, added_by=user.id); db.add(entry); db.flush(); changes.append((entry.id, new))
        record(db, p, user, "corrected", changes, data.reason, data.client_operation_id)
        record(db, p, user, "corrected", settled, f"{data.reason}, Fehlmenge ausgeglichen", None if changes else data.client_operation_id)
        return {"status": "corrected"}
    return book(db, product_id, user, data.client_operation_id, change)

@contextmanager
def locked_barcode(db: Session, product_id: int, barcode: str):
    with locked(db, product_id) as p:
        entry = db.scalar(select(ProductBarcode).where(ProductBarcode.product_id == p.id, ProductBarcode.barcode == barcode))
        if not entry: raise Refused(404, "further_barcode_not_found")
        yield p, entry
@app.post("/products/{product_id}/barcodes", response_model=ProductOut, status_code=201, tags=["products"], responses={200: {"model": ProductOut, "description": "The barcode belonged to this product before, nothing has changed"}, **problems({**NO_PRODUCT, 409: "Barcode belongs to another product, which can be a removed one", **BUSY})})
def add_barcode(product_id: int, data: BarcodeIn, response: Response, _: CurrentUser, db: DB):
    """Add a further barcode to a product, for example the one on a six-pack. The main barcode stays."""
    with locked(db, product_id) as p:
        lock_barcodes(db)
        if known := find_barcode(db, data.barcode):
            if known[0].id != p.id: raise Refused(409, "barcode_of_other_product", product=known[0].name)
            response.status_code = 200; return product_out(db, p)
        db.add(ProductBarcode(product_id=p.id, **data.model_dump()))
        with unique(db, "barcode_taken"): return saved(db, p)
# ":path" also accepts a slash, which the main barcode of a merged product may contain.
@app.patch("/products/{product_id}/barcodes/{barcode:path}", response_model=ProductOut, tags=["products"], responses=problems({404: "Unknown product, or it does not have this further barcode", **BUSY}))
def update_barcode(product_id: int, barcode: Text, data: BarcodeUpdate, _: Admin, db: DB):
    with locked_barcode(db, product_id, barcode) as (p, entry): entry.package_size = data.package_size; return saved(db, p)
@app.delete("/products/{product_id}/barcodes/{barcode:path}", response_model=ProductOut, tags=["products"], responses=problems({404: "Unknown product, or it does not have this further barcode", **BUSY}))
def remove_barcode(product_id: int, barcode: Text, _: Admin, db: DB):
    with locked_barcode(db, product_id, barcode) as (p, entry): db.delete(entry); return saved(db, p)
@app.post("/products/{product_id}/merge", response_model=ProductOut, tags=["products"], responses=problems({404: "One of the products is unknown, for example because it was merged before", 409: "This product was removed. Nothing is changed", **BUSY}))
def merge_products(product_id: int, data: MergeIn, user: Admin, db: DB):
    """Merge another product into this one and delete the other one. This cannot be undone.

    Packages, history and barcodes move here, all of them with their quantities and dates. This product keeps
    its own data, and gets the image of the other one if it has none. `stock` is the sum of both. If one
    product has missing stock and the other one has packages, the missing pieces were taken from these:
    they are subtracted from the packages that expire first, and the history gets lines `corrected` for it.
    """
    if data.source_id == product_id: raise Refused(422, "merge_with_itself")
    # Always in this order, otherwise two requests could wait for each other.
    with locked(db, min(product_id, data.source_id)) as first, locked(db, max(product_id, data.source_id)) as second:
        p, source = (first, second) if first.id == product_id else (second, first)
        if not p.active: raise Refused(409, "product_removed", product=p.name)
        lock_barcodes(db)
        # Both at once in the same product comes from before 1.0.4. Only a correction can tell what is really there.
        unclear = any(listed and missing for listed, missing in all_amounts(db, [p.id, source.id]).values())
        for table in (Inventory, Transaction, ProductBarcode): db.execute(update(table).where(table.product_id == source.id).values(product_id=p.id))
        if source.barcode: db.add(ProductBarcode(product_id=p.id, barcode=source.barcode, package_size=source.package_size))
        add_audit(db, p.id, user.id, "merged", 0, None, f"Zusammengeführt mit „{source.name}“")
        listed, missing = amounts(db, p.id)
        if listed and missing and not unclear:
            parts = earliest(active_entries(db, p), missing); used = sum(quantity for _, quantity in parts)
            record(db, p, user, "corrected", take(db, p, user, parts, 0), "schon vor dem Zusammenführen entnommen", None)
            record(db, p, user, "corrected", settle_missing(db, p, used), "Fehlmenge beim Zusammenführen verrechnet", None)
        update_shopping(db, p, user.id); p.updated_at = func.now()
        if (image := image_file(source)) and not image_file(p):
            # A copy, so nothing is lost if saving fails. Then it stays unused until the next image replaces it.
            target = DATA_DIR / "products" / f"{p.id}{image.suffix}"; shutil.copyfile(image, target); p.image_path = str(target.relative_to(DATA_DIR))
        db.execute(delete(ShoppingListItem).where(ShoppingListItem.product_id == source.id)); db.execute(delete(Product).where(Product.id == source.id))
        merged = saved(db, p)
    try: remove_image_files(data.source_id)
    except OSError as error: logging.getLogger("uvicorn.error").warning(log_text("merged_image_kept", product=data.source_id, error=type(error).__name__))
    return merged

def inventory_rows(db: Session, *conditions) -> list[dict]:
    """Inventory entries with their product data, earliest expiration date first."""
    rows = db.execute(select(Inventory, Product.name, Product.manufacturer, Product.unit).join(Product).where(*conditions).order_by(Inventory.expiration_date.is_(None), Inventory.expiration_date, Inventory.added_at, Inventory.id)).all()
    return [{"id": i.id, "product_id": i.product_id, "product_name": name, "manufacturer": manufacturer, "unit": unit, "quantity": i.quantity, "expiration_date": i.expiration_date, "storage_location_id": i.storage_location_id, "status": i.status, "added_at": i.added_at} for i, name, manufacturer, unit in rows]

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
        if not item: raise Refused(404, "shopping_item_not_found")
        item.status, item.updated_by = data.status, user.id; db.commit(); return {"status": data.status}
@app.get("/transactions", response_model=list[TransactionRow], tags=["audit"])
def transactions(_: Admin, db: DB, limit: int = Query(default=100, ge=1, le=500)):
    rows = db.execute(select(Transaction, Product.name, User.username, Inventory.expiration_date).join(Product, Transaction.product_id == Product.id).join(User, Transaction.user_id == User.id).outerjoin(Inventory, Transaction.inventory_id == Inventory.id).order_by(Transaction.created_at.desc(), Transaction.id.desc()).limit(limit)).mappings().all()
    undo = {row["Transaction"].id: undo_id(row["Transaction"].id) for row in rows if row["Transaction"].event == "consumed"}
    done = set(db.scalars(select(Transaction.client_operation_id).where(Transaction.client_operation_id.in_(undo.values()))))
    return [{**row, "undone": undo[row["Transaction"].id] in done if row["Transaction"].id in undo else None} for row in rows]
@app.post("/transactions/{transaction_id}/undo", response_model=BookingOut, response_model_exclude_unset=True, tags=["audit"], responses=problems({404: "Unknown transaction", 409: "Not a withdrawal, or its missing stock was settled in the meantime. Nothing is booked", **BUSY}))
def undo_withdrawal(transaction_id: int, user: Admin, db: DB):
    """Put back what was taken by mistake, into the same packages with their date and location.

    One withdrawal can have several lines of history, one for each package. They are undone together,
    whichever of them is given. The history keeps them and gets a line `corrected` for each.
    """
    chosen = db.get(Transaction, transaction_id)
    if not chosen: raise Refused(404, "transaction_not_found")
    if chosen.event != "consumed": raise Refused(409, "not_a_withdrawal")
    # All lines of a booking are written in one database transaction and have its start as their time.
    # The database compares it with itself, because SQLite stores it in another format than Python sends.
    # The same goes for the product: merging it into another one can change it at any moment.
    time, product = (select(column).where(Transaction.id == chosen.id).scalar_subquery() for column in (Transaction.created_at, Transaction.product_id))
    lines = list(db.scalars(select(Transaction).where(Transaction.product_id == product, Transaction.user_id == chosen.user_id, Transaction.event == "consumed", Transaction.created_at == time).order_by(Transaction.id).execution_options(populate_existing=True)))
    taken = [(line.id, line.inventory_id, -line.quantity_delta) for line in lines]
    def put_back(p: Product) -> dict:
        listed, _ = amounts(db, p.id); restored = []
        for line_id, inventory_id, quantity in taken:
            entry = db.get(Inventory, inventory_id, populate_existing=True)
            if entry.status in (InventoryStatus.MISSING, InventoryStatus.DELETED):
                if entry.quantity < quantity: raise Refused(409, "missing_stock_settled")
                entry.quantity -= quantity
                if entry.quantity == 0: entry.status = InventoryStatus.DELETED
            else:
                entry.quantity += quantity; entry.status, entry.consumed_at = InventoryStatus.ACTIVE, None; restored.append((entry, quantity))
            add_audit(db, p.id, user.id, "corrected", quantity, undo_id(line_id), "Auslagerung rückgängig gemacht", inventory_id); db.flush()
        _, missing = amounts(db, p.id)
        # Taken after this withdrawal, when nothing was listed any more: it came from the packages that are back now.
        if restored and missing and not listed:
            parts = earliest([entry for entry, _ in restored], missing); used = sum(quantity for _, quantity in parts)
            record(db, p, user, "corrected", take(db, p, user, parts, 0), "danach schon entnommen", None)
            record(db, p, user, "corrected", settle_missing(db, p, used), "Fehlmenge mit der zurückgelegten Packung verrechnet", None)
        return {"status": "undone"}
    return book(db, lines[0].product_id, user, undo_id(taken[0][0]), put_back)

def task_rows(db: Session, *conditions) -> list[dict]:
    """Tasks with their latest entry that was not undone, earliest date first."""
    latest = select(func.max(MaintenanceEntry.id)).where(MaintenanceEntry.undone_at.is_(None)).group_by(MaintenanceEntry.task_id)
    rows = db.execute(select(MaintenanceTask, MaintenanceEntry.done_on, User.username).outerjoin(MaintenanceEntry, and_(MaintenanceEntry.task_id == MaintenanceTask.id, MaintenanceEntry.id.in_(latest))).outerjoin(User, MaintenanceEntry.user_id == User.id).where(*conditions).order_by(MaintenanceTask.due_date.is_(None), MaintenanceTask.due_date, MaintenanceTask.name, MaintenanceTask.id)).all()
    return [{**{name: getattr(t, name) for name in ("id", "name", "note", "interval_count", "interval_unit", "due_date", "active")}, "last_done_on": done_on, "last_done_by": username} for t, done_on, username in rows]
def task_out(db: Session, task_id: int) -> dict: return task_rows(db, MaintenanceTask.id == task_id)[0]
def check_task(task: MaintenanceTask):
    if (task.interval_count is None) != (task.interval_unit is None): raise Refused(422, "interval_incomplete")
    if task.interval_count and not task.due_date: raise Refused(422, "due_date_missing")
@contextmanager
def locked_task(db: Session, task_id: int):
    with locked(db, task_id, MaintenanceTask) as task:
        if not task.active: raise Refused(404, "task_not_found")
        yield task
def latest_entry(db: Session, task_id: int) -> MaintenanceEntry | None:
    return db.scalar(select(MaintenanceEntry).where(MaintenanceEntry.task_id == task_id, MaintenanceEntry.undone_at.is_(None)).order_by(MaintenanceEntry.id.desc()).limit(1))

@app.get("/maintenance", response_model=list[TaskOut], tags=["maintenance"])
def maintenance_tasks(_: CurrentUser, db: DB): return task_rows(db, MaintenanceTask.active)
@app.post("/maintenance", response_model=TaskOut, status_code=201, tags=["maintenance"])
def create_task(data: TaskIn, user: Admin, db: DB):
    task = MaintenanceTask(**data.model_dump(), created_by=user.id); check_task(task)
    db.add(task); db.commit(); return task_out(db, task.id)
@app.patch("/maintenance/{task_id}", response_model=TaskOut, tags=["maintenance"], responses=problems({404: "Unknown task", **TASK_BUSY}))
def update_task(task_id: int, data: TaskUpdate, _: Admin, db: DB):
    """Only the values sent are changed. `active: true` brings a removed task back. A new interval does not move the due date."""
    with locked(db, task_id, MaintenanceTask) as task:
        for key, value in data.model_dump(exclude_unset=True).items(): setattr(task, key, value)
        check_task(task); db.commit(); return task_out(db, task_id)
@app.delete("/maintenance/{task_id}", response_model=DeactivatedOut, tags=["maintenance"], responses=problems({404: "Unknown task", **TASK_BUSY}))
def deactivate_task(task_id: int, _: Admin, db: DB):
    """Hide a task. Its history is kept, `PATCH` with `active: true` brings it back."""
    with locked(db, task_id, MaintenanceTask) as task: task.active = False; db.commit()
    return {"status": "deactivated", "id": task_id}
@app.post("/maintenance/{task_id}/done", response_model=DoneOut, tags=["maintenance"], responses=problems({**NO_TASK, 409: "A single job that is done already, or `done_on` is not after the latest entry. Nothing is entered", **TASK_BUSY}))
def complete_task(task_id: int, data: DoneIn, user: CurrentUser, db: DB):
    """Enter that a job was done. The next date is counted from `done_on`, not from the day on which it was due."""
    with locked_task(db, task_id) as task:
        known = data.client_operation_id and db.scalar(select(MaintenanceEntry).where(MaintenanceEntry.task_id == task_id, MaintenanceEntry.client_operation_id == data.client_operation_id))
        if known: return {"status": "already_applied", "completion_id": known.id, "task": task_out(db, task_id)}
        done_on, last = data.done_on or date.today(), latest_entry(db, task_id)
        if done_on > date.today(): raise Refused(422, "date_in_future")
        if not task.due_date: raise Refused(409, "task_already_done")
        if last and done_on <= last.done_on: raise Refused(409, "task_done_since", date=last.done_on)
        due = next_due(done_on, task.interval_count, task.interval_unit) if task.interval_count else None
        entry = MaintenanceEntry(task_id=task_id, user_id=user.id, done_on=done_on, due_before=task.due_date, due_after=due, client_operation_id=data.client_operation_id)
        task.due_date = due; db.add(entry)
        with unique(db, "operation_of_other_task"): db.commit()
        return {"status": "done", "completion_id": entry.id, "task": task_out(db, task_id)}
@app.get("/maintenance/{task_id}/history", response_model=list[CompletionOut], tags=["maintenance"], responses=problems(NO_TASK))
def task_history(task_id: int, user: CurrentUser, db: DB, limit: int = Query(default=100, ge=1, le=500)):
    """When a job was done and by whom, latest entry first."""
    task = db.get(MaintenanceTask, task_id)
    if not task or not task.active: raise Refused(404, "task_not_found")
    last = latest_entry(db, task_id)
    rows = db.execute(select(MaintenanceEntry, User.username).join(User, MaintenanceEntry.user_id == User.id).where(MaintenanceEntry.task_id == task_id).order_by(MaintenanceEntry.id.desc()).limit(limit)).all()
    return [{"id": e.id, "done_on": e.done_on, "username": username, "recorded_at": e.created_at, "undone": e.undone_at is not None, "can_undo": e is last and (e.user_id == user.id or user.role == UserRole.ADMIN)} for e, username in rows]
@app.post("/maintenance/{task_id}/history/{completion_id}/undo", response_model=DoneOut, tags=["maintenance"], responses=problems({403: "The entry of someone else, only administrators can undo it", 404: "Unknown or removed task, or unknown entry", 409: "Not the latest entry", **TASK_BUSY}))
def undo_task(task_id: int, completion_id: int, user: CurrentUser, db: DB):
    """Take back an entry made by mistake. The earlier due date returns, unless the date was changed by hand in the meantime. The history keeps the entry."""
    with locked_task(db, task_id) as task:
        entry = db.get(MaintenanceEntry, completion_id)
        if not entry or entry.task_id != task_id: raise Refused(404, "completion_not_found")
        if entry.user_id != user.id and user.role != UserRole.ADMIN: raise Refused(403, "completion_of_other_user")
        if entry.undone_at: return {"status": "already_applied", "completion_id": entry.id, "task": task_out(db, task_id)}
        if entry is not latest_entry(db, task_id): raise Refused(409, "not_latest_completion")
        if task.due_date == entry.due_after: task.due_date = entry.due_before
        entry.undone_by, entry.undone_at = user.id, datetime.now(timezone.utc); db.commit()
        return {"status": "undone", "completion_id": entry.id, "task": task_out(db, task_id)}

def openapi() -> dict:
    """FastAPI's description of the API, completed by the answers it cannot know: missing login, missing rights, invalid input."""
    if app.openapi_schema: return app.openapi_schema
    spec = FastAPI.openapi(app)
    def problem(text: str) -> dict: return {"description": text, "content": {"application/json": {"schema": {"$ref": "#/components/schemas/Problem"}}}}
    for route in app.routes:
        if not isinstance(route, APIRoute) or not route.include_in_schema: continue
        for method in route.methods:
            operation = spec["paths"][route.path_format][method.lower()]; responses = operation["responses"]
            if "security" in operation: responses["401"] = problem("Not logged in, or the session has ended")
            if Admin in route.endpoint.__annotations__.values(): responses["403"] = problem("Only for administrators")
            if "422" in responses: responses["422"] = problem("Invalid input")
            operation["responses"] = dict(sorted(responses.items()))
    for unused in ("HTTPValidationError", "ValidationError"): spec["components"]["schemas"].pop(unused, None)
    return spec
app.openapi = openapi
