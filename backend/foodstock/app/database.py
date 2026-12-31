import logging
import os
from time import monotonic, sleep

from sqlalchemy import create_engine
from sqlalchemy.exc import OperationalError
from sqlalchemy.orm import DeclarativeBase, sessionmaker

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    raise RuntimeError("DATABASE_URL ist nicht gesetzt.")
WAIT_SECONDS = 120  # After a restart of the whole machine, PostgreSQL can need longer than this add-on.
RETRY_SECONDS = 3
os.environ.setdefault("PGCONNECT_TIMEOUT", "10")  # psycopg would wait 130 seconds for a silent server.

engine = create_engine(DATABASE_URL, pool_pre_ping=True, pool_size=5, max_overflow=2)
SessionLocal = sessionmaker(bind=engine, autocommit=False, autoflush=False)
log = logging.getLogger("uvicorn.error")  # The logger that uvicorn prints to the add-on log.

class Base(DeclarativeBase):
    pass


def without_secrets(text: str) -> str:
    """The driver's message on one line, without user name and password."""
    text = " ".join(text.split())
    for secret in (engine.url.password, engine.url.username):
        if secret: text = text.replace(str(secret), "***")
    return text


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
