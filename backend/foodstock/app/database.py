import logging
import os
from time import monotonic, sleep

from sqlalchemy import Connection, create_engine, inspect, text
from sqlalchemy.exc import DBAPIError, OperationalError
from sqlalchemy.orm import DeclarativeBase, sessionmaker

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    raise RuntimeError("DATABASE_URL ist nicht gesetzt.")
WAIT_SECONDS = 120  # After a restart of the whole machine, PostgreSQL can need longer than this add-on.
RETRY_SECONDS = 3
START_LOCK_SECONDS = 30
os.environ.setdefault("PGCONNECT_TIMEOUT", "10")  # psycopg would wait 130 seconds for a silent server.

engine = create_engine(DATABASE_URL, pool_pre_ping=True, pool_size=5, max_overflow=2)
SessionLocal = sessionmaker(bind=engine, autocommit=False, autoflush=False)
log = logging.getLogger("uvicorn.error")  # The logger that uvicorn prints to the add-on log.

class Base(DeclarativeBase):
    pass


def without_secrets(message: str) -> str:
    """The driver's message on one line, without user name and password."""
    message = " ".join(message.split())
    for secret in (engine.url.password, engine.url.username):
        if secret: message = message.replace(str(secret), "***")
    return message


def wait_until_ready():
    """Return as soon as the database accepts connections. Raises RuntimeError if waiting is pointless or took too long."""
    deadline, waiting = monotonic() + WAIT_SECONDS, False
    while True:
        try:
            engine.connect().close()
            if waiting: log.info("Datenbank: bereit")
            return
        except OperationalError as error: problem = str(error.orig)
        # The driver gives no error code for a failed connection, only the text of the server.
        if "passwor" in problem.lower() or "pg_hba.conf" in problem or "role " in problem:
            raise RuntimeError("Die Datenbank lehnt die Anmeldung ab. Bitte database_user und database_password in der Add-on-Konfiguration prüfen. Enthält das Passwort ein %, hilft die README weiter.")
        if "database " in problem and "does not exist" in problem:
            raise RuntimeError(f"Die Datenbank {engine.url.database} gibt es auf dem Server nicht. Bitte database_name in der Add-on-Konfiguration prüfen.")
        if monotonic() >= deadline:
            raise RuntimeError(f"Die Datenbank ist seit {WAIT_SECONDS} Sekunden nicht erreichbar. Läuft das PostgreSQL-Add-on, und stimmen database_host und database_port? Letzte Meldung: {without_secrets(problem)}")
        if not waiting: log.warning("Datenbank: noch nicht bereit, neuer Versuch alle %s Sekunden, höchstens %s Sekunden lang", RETRY_SECONDS, WAIT_SECONDS)
        waiting = True
        sleep(RETRY_SECONDS)


def limit_waiting(db: Connection):
    """Without a limit, a forgotten transaction in another program would block the start without any message."""
    if db.dialect.name == "postgresql": db.execute(text(f"SET LOCAL lock_timeout = '{START_LOCK_SECONDS}s'"))


def create_tables():
    """Create the tables that are missing. In a new database, the user often lacks the right to do so.

    A new table that refers to an existing one has to wait until nobody is changing that one.
    """
    try:
        with engine.begin() as db: limit_waiting(db); Base.metadata.create_all(db)
        return
    except DBAPIError as error:
        match getattr(error.orig, "sqlstate", None):
            case "55P03": problem = "Das Update der Datenbank ist nicht möglich, es wurde nichts geändert. Ein anderes Programm blockiert eine Tabelle. Bitte Programme wie pgAdmin schließen und das Add-on neu starten."
            case "42501": problem = f"Der Benutzer aus database_user darf in der Datenbank {engine.url.database} keine Tabellen anlegen. Ihm müssen die Datenbank und alle Tabellen darin gehören. Bitte ihn in pgAdmin unter Properties als Owner eintragen und das Add-on neu starten."
            case _: raise
    raise RuntimeError(problem)


def add_new_columns():
    """Add what create_all() leaves out, because it only creates whole tables.

    The default fills existing rows. It also keeps the table usable for an older version after a downgrade.
    """
    try:
        with engine.begin() as db:
            if "package_size" in {column["name"] for column in inspect(db).get_columns("products")}: return
            limit_waiting(db); db.execute(text("ALTER TABLE products ADD COLUMN package_size INTEGER NOT NULL DEFAULT 1"))
        log.info("Datenbank: Spalte package_size in products ergänzt"); return
    except DBAPIError as error:
        match getattr(error.orig, "sqlstate", None):
            case "42701": return  # duplicate_column: another start was faster.
            case "55P03": problem = "Ein anderes Programm blockiert die Tabelle products. Bitte Programme wie pgAdmin schließen und das Add-on neu starten."
            case "42501": problem = "Die Tabelle products muss dem Datenbankbenutzer aus der Add-on-Konfiguration gehören (ALTER TABLE products OWNER TO …)."
            case _: raise
    raise RuntimeError(f"Das Update der Datenbank ist nicht möglich, es wurde nichts geändert. {problem}")
