"""Shows FoodStock in Home Assistant: four sensors, two more for maintenance, and one message a day.

Runs in its own thread with its own database sessions, so a slow or missing
Home Assistant never delays or breaks an API request.  The Supervisor hands the
add-on its access token in SUPERVISOR_TOKEN (config.yaml: homeassistant_api).
Without that token, as in local development, everything here stays off.
"""
import logging
import os
import re
from collections.abc import Callable
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from functools import partial
from pathlib import Path
from threading import Event, Thread

import httpx
from sqlalchemy import event, func, select
from sqlalchemy.orm import sessionmaker

from app.models import Inventory, InventoryStatus, MaintenanceTask, Product, ShoppingListItem, ShoppingStatus

API_URL = "http://supervisor/core/api"
REFRESH_SECONDS = 60  # States set through the API are gone after a restart of Home Assistant.
SETTLE_SECONDS = 2  # Several bookings in a row become one update.
# Home Assistant does not record attributes above 16 KiB. These two limits stay below that.
MAX_PRODUCTS = 50
MAX_TITLE = 70
MAX_MESSAGE_LINES = 10
NOT_DELIVERED = (401, 403, 502, 503)  # No permission, or Home Assistant is still starting.

log = logging.getLogger("uvicorn.error")  # The logger that uvicorn prints to the add-on log.


@dataclass(frozen=True)
class Settings:
    expiring_days: int = 7
    notification_enabled: bool = True
    notification_time: time = time(8, 0)
    notification_service: str = ""  # Empty: persistent notification in Home Assistant.
    name: str = "FoodStock"  # The test version has another one, otherwise both would write the same sensors.

    @classmethod
    def from_env(cls) -> "Settings":
        """Read the add-on options. Unusable values fall back to the default instead of stopping the backend."""
        days = os.getenv("EXPIRING_DAYS", "")
        clock = re.fullmatch(r"([01]?\d|2[0-3]):([0-5]\d)", os.getenv("NOTIFICATION_TIME", ""))
        service, name = os.getenv("NOTIFICATION_SERVICE", ""), os.getenv("FOODSTOCK_NAME", "")
        return cls(
            expiring_days=int(days) if days.isdecimal() else cls.expiring_days,
            notification_enabled=os.getenv("NOTIFICATION_ENABLED", "true") != "false",
            notification_time=time(int(clock[1]), int(clock[2])) if clock else cls.notification_time,
            notification_service=service if re.fullmatch(r"notify\.[a-z0-9_]+", service) else "",
            name=name if len(name) <= 40 and re.fullmatch(r"[A-Za-z][A-Za-z0-9]*( [A-Za-z0-9]+)*", name) else cls.name,
        )

    @property
    def prefix(self) -> str: return self.name.lower().replace(" ", "_")


def title(name: str, brand: str | None) -> str:
    """Brand in front of the name unless the name already contains it, like title() in static/index.html."""
    def words(text: str) -> list[str]: return [word for word in re.split(r"[\W_]+", text.lower()) if word]
    brand = (brand or "").split(",")[0].strip()
    wanted, parts = "".join(words(brand)), words(name)
    known = any("".join(parts[i:j]) == wanted for i in range(len(parts)) for j in range(i + 1, len(parts) + 1))
    return name if not wanted or known else f"{brand} {name}"


def shortened(name: str) -> str: text = " ".join(name.split()); return text if len(text) <= MAX_TITLE else text[:MAX_TITLE - 1] + "…"


def product_entry(name: str, brand: str | None, unit: str, quantity: int, expiration: date | None = None, today: date | None = None) -> dict:
    entry = {"name": shortened(title(name, brand)), "menge": int(quantity), "einheit": unit}
    if expiration: entry |= {"mhd": expiration.strftime("%d.%m.%Y"), "tage": (expiration - today).days}
    return entry


def sensor(label: str, icon: str, state: int, entries: list[dict], unit: str = "Artikel", key: str = "produkte") -> dict:
    return {"state": str(state), "attributes": {
        "friendly_name": label, "icon": icon, "unit_of_measurement": unit,
        key: entries[:MAX_PRODUCTS], "weitere": max(0, len(entries) - MAX_PRODUCTS),
    }}


@dataclass(frozen=True)
class News:
    """What the daily message reports."""
    expired: list[dict]
    soon: list[dict]
    tasks_due: list[dict]
    tasks_soon: list[dict]

    def __bool__(self) -> bool: return any((self.expired, self.soon, self.tasks_due, self.tasks_soon))


def message_text(news: News, markdown: bool, sender: str = "FoodStock") -> tuple[str, str]:
    """Return title and text of the daily message."""
    def line(entry: dict) -> str:
        name = entry["name"]
        # Names can come from Open Food Facts and must not add links or images to Home Assistant.
        if markdown: name = re.sub(r"([\\`*_\[\]<>!~&|])", r"\\\1", name)
        when = {0: " (heute)", 1: " (morgen)"}.get(entry["tage"], "")
        if "termin" in entry: return f"- {name}, {'seit' if entry['tage'] < 0 else 'am'} {entry['termin']}{when}"
        return f"- {name}, {entry['menge']} {entry['einheit']}, MHD {entry['mhd']}{when}"
    def jobs(entries: list[dict]) -> str: return f"{len(entries)} {'Wartung' if len(entries) == 1 else 'Wartungen'}"
    counts, sections = [], []
    if news.expired:
        counts.append(f"{len(news.expired)} abgelaufen")
        sections.append(("Abgelaufen:", news.expired))
    if news.soon:
        counts.append(f"{len(news.soon)} {'läuft' if len(news.soon) == 1 else 'laufen'} bald ab")
        sections.append(("Läuft bald ab:", news.soon))
    if news.tasks_due:
        counts.append(f"{jobs(news.tasks_due)} fällig")
        sections.append(("Wartung fällig:", news.tasks_due))
    if news.tasks_soon:
        counts.append(f"{jobs(news.tasks_soon)} bald fällig")
        sections.append(("Wartung bald fällig:", news.tasks_soon))
    blocks = []
    for heading, entries in sections:
        lines = [heading, *(line(entry) for entry in entries[:MAX_MESSAGE_LINES])]
        if len(entries) > MAX_MESSAGE_LINES: lines.append(f"- und {len(entries) - MAX_MESSAGE_LINES} weitere")
        blocks.append("\n".join(lines))
    return f"{sender}: " + ", ".join(counts), "\n\n".join(blocks)


def describe(error: Exception) -> str:
    """Log text for a failure. Never includes str(error), which can quote the header with the token."""
    if isinstance(error, httpx.HTTPStatusError):
        status = error.response.status_code
        if status in (401, 403): return f"Zugriff verweigert (HTTP {status}), fehlt homeassistant_api in der Add-on-Konfiguration?"
        if status not in NOT_DELIVERED: return f"Anfrage abgelehnt (HTTP {status})"
    if isinstance(error, httpx.HTTPError): return "nicht erreichbar, neuer Versuch jede Minute"
    return f"unerwarteter Fehler ({type(error).__name__})"


def no_connection(error: Exception) -> bool:
    """Tell whether a request certainly had no effect, and others will not have one either. After a timeout nobody knows."""
    return isinstance(error, (httpx.ConnectError, httpx.ConnectTimeout)) or (isinstance(error, httpx.HTTPStatusError) and error.response.status_code in NOT_DELIVERED)


class HomeAssistant:
    def __init__(self, sessions: sessionmaker, data_dir: Path, token: str, settings: Settings,
                 now: Callable[[], datetime] = datetime.now, transport: httpx.BaseTransport | None = None):
        self.sessions, self.settings = sessions, settings
        self.now = now  # Local time: the Supervisor sets TZ to the time zone of Home Assistant.
        # trust_env=False: proxy variables must never send the token anywhere else.
        self.client = httpx.Client(headers={"Authorization": f"Bearer {token}"}, timeout=httpx.Timeout(30, connect=5), trust_env=False, transport=transport)
        self.state_file = data_dir / "homeassistant-last-message.txt"
        self.last_message = self._read_last_message()
        self._problem: str | None = ""  # Neither working nor failing yet.
        self._wake, self._stopped = Event(), Event()

    # Thread

    def changed(self, *_):
        """Something was saved. Only sets a flag, so it is safe to call within a request."""
        self._wake.set()

    def stop(self):
        self._stopped.set(); self._wake.set()

    def run(self):
        with self.client:
            while not self._stopped.is_set():
                self.update()
                if self._wake.wait(REFRESH_SECONDS): self._stopped.wait(SETTLE_SECONDS)
                self._wake.clear()

    def update(self):
        """Bring Home Assistant up to date. Logs a problem once, not every minute.

        One refused sensor stops neither the other ones nor the message. If all of them fail, the message waits
        for the next round: it is sent only once a day, and Home Assistant would probably not take it now either.
        """
        problems = []
        try: steps = [(f"{name}: ", partial(self._post, f"/states/{name}", state)) for name, state in self.sensors().items()]
        except Exception as error: steps = []; problems.append(describe(error))
        for name, step in (*steps, ("", self.send_daily_message)):
            if steps and len(problems) == len(steps): break
            try: step()
            except Exception as error:
                if no_connection(error): problems = [describe(error)]; break
                problems.append(name + describe(error))
        problem = "; ".join(problems) or None
        if problem == self._problem: return
        self._problem = problem
        if problem: log.warning("Home Assistant: %s", problem)
        else: log.info("Home Assistant: verbunden, Sensoren sind aktuell")

    # Sensors

    def expiring(self) -> tuple[list[dict], list[dict]]:
        """Return the expired and the soon expiring entries, counted like in /dashboard and /expiring."""
        today = self.now().date()
        with self.sessions() as db:
            rows = db.execute(select(Product.name, Product.manufacturer, Product.unit, Inventory.quantity, Inventory.expiration_date).join_from(Inventory, Product).where(Inventory.status == InventoryStatus.ACTIVE, Inventory.expiration_date <= today + timedelta(days=self.settings.expiring_days)).order_by(Inventory.expiration_date, Product.name)).all()
        entries = [product_entry(*row, today) for row in rows]
        return [e for e in entries if e["tage"] < 0], [e for e in entries if e["tage"] >= 0]

    def maintenance(self) -> tuple[list[dict], list[dict]] | None:
        """Return the jobs that are due and those that will be soon. None if nobody uses maintenance tasks."""
        today = self.now().date()
        with self.sessions() as db:
            if db.scalar(select(MaintenanceTask.id).limit(1)) is None: return None
            rows = db.execute(select(MaintenanceTask.name, MaintenanceTask.due_date).where(MaintenanceTask.active, MaintenanceTask.due_date <= today + timedelta(days=self.settings.expiring_days)).order_by(MaintenanceTask.due_date, MaintenanceTask.name)).all()
        entries = [{"name": shortened(name), "termin": due.strftime("%d.%m.%Y"), "tage": (due - today).days} for name, due in rows]
        return [e for e in entries if e["tage"] <= 0], [e for e in entries if e["tage"] > 0]

    def sensors(self) -> dict[str, dict]:
        expired, soon = self.expiring(); tasks, name, prefix = self.maintenance(), self.settings.name, f"sensor.{self.settings.prefix}"
        with self.sessions() as db:
            shopping = db.execute(select(Product.name, Product.manufacturer, Product.unit, ShoppingListItem.quantity).join_from(ShoppingListItem, Product).where(ShoppingListItem.status.in_((ShoppingStatus.NEEDED, ShoppingStatus.ON_LIST))).order_by(Product.name)).all()
            stock = db.execute(select(Product.name, Product.manufacturer, Product.unit, func.sum(Inventory.quantity)).join_from(Inventory, Product).where(Inventory.status == InventoryStatus.ACTIVE).group_by(Product.id, Product.name, Product.manufacturer, Product.unit).order_by(Product.name)).all()
        shopping, stock = [product_entry(*row) for row in shopping], [product_entry(*row) for row in stock]
        states = {
            f"{prefix}_abgelaufen": sensor(f"{name} Abgelaufen", "mdi:food-off", len(expired), expired),
            f"{prefix}_bald_ablaufend": sensor(f"{name} Bald ablaufend", "mdi:clock-alert-outline", len(soon), soon),
            f"{prefix}_einkaufsliste": sensor(f"{name} Einkaufsliste", "mdi:cart-outline", len(shopping), shopping),
            f"{prefix}_bestand": sensor(f"{name} Bestand", "mdi:fridge-outline", sum(e["menge"] for e in stock), stock),
        }
        if tasks is not None: states |= {
            f"{prefix}_wartung_faellig": sensor(f"{name} Wartung fällig", "mdi:wrench-clock", len(tasks[0]), tasks[0], "Aufgaben", "aufgaben"),
            f"{prefix}_wartung_bald": sensor(f"{name} Wartung bald fällig", "mdi:wrench-outline", len(tasks[1]), tasks[1], "Aufgaben", "aufgaben"),
        }
        return states

    # Daily message

    def send_daily_message(self):
        """Send at most one message a day, from the configured time on, also after a restart."""
        now = self.now()
        if not self.settings.notification_enabled or now.time() < self.settings.notification_time or self.last_message == now.date(): return
        news = News(*self.expiring(), *(self.maintenance() or ([], [])))
        previous = self.last_message
        # Noted before sending: if the add-on stops in between, no message is better than two.
        self._note_last_message(now.date())
        if not news: return
        try: self._send_message(news)
        except httpx.HTTPError as error:
            if no_connection(error): self._note_last_message(previous)  # Tried again in a minute.
            else: log.warning("Home Assistant: Tagesmeldung nicht bestätigt, sie wird heute nicht wiederholt")
            raise

    def _send_message(self, news: News):
        service, hint = self.settings.notification_service, ""
        if service:
            heading, text = message_text(news, False, self.settings.name)
            try:
                self._post(f"/services/{service.replace('.', '/')}", {"title": heading, "message": text})
                log.info("Home Assistant: Tagesmeldung über %s gesendet", service)
                return
            except httpx.HTTPStatusError as error:
                if error.response.status_code in NOT_DELIVERED: raise
                log.warning("Home Assistant: %s hat die Tagesmeldung abgelehnt (HTTP %s), sie erscheint in Home Assistant", service, error.response.status_code)
                hint = f"\n\nDer eingestellte Dienst `{service}` hat die Meldung nicht angenommen. Bitte die Add-on-Konfiguration prüfen."
        heading, text = message_text(news, True, self.settings.name)
        self._post("/services/persistent_notification/create", {"title": heading, "message": text + hint, "notification_id": f"{self.settings.prefix}_ablauf"})
        log.info("Home Assistant: Tagesmeldung als Benachrichtigung angelegt")

    def _read_last_message(self) -> date | None:
        try: return date.fromisoformat(self.state_file.read_text(encoding="utf-8").strip())
        except (OSError, ValueError): return None

    def _note_last_message(self, day: date | None):
        self.last_message = day
        try:
            temporary = self.state_file.with_suffix(".tmp")
            temporary.write_text(day.isoformat() if day else "", encoding="utf-8")
            temporary.replace(self.state_file)
        except OSError: log.warning("Home Assistant: %s ist nicht beschreibbar, nach einem Neustart kann die Tagesmeldung doppelt kommen", self.state_file)

    def _post(self, path: str, body: dict):
        self.client.post(API_URL + path, json=body).raise_for_status()


_running: tuple[HomeAssistant, sessionmaker] | None = None


def start(sessions: sessionmaker, data_dir: Path):
    """Start the connection if the add-on has access to Home Assistant."""
    global _running
    token = os.getenv("SUPERVISOR_TOKEN")
    if not token:
        log.info("Home Assistant: kein SUPERVISOR_TOKEN, Sensoren und Tagesmeldung sind aus")
        return
    settings = Settings.from_env()
    connection = HomeAssistant(sessions, data_dir, token, settings)
    if settings.notification_enabled: log.info("Home Assistant: Tagesmeldung ab %s Uhr, jetzt ist es %s Uhr", settings.notification_time.strftime("%H:%M"), connection.now().strftime("%H:%M"))
    event.listen(sessions, "after_commit", connection.changed)
    Thread(target=connection.run, name="homeassistant", daemon=True).start()
    _running = connection, sessions


def stop():
    global _running
    if not _running: return
    connection, sessions = _running
    event.remove(sessions, "after_commit", connection.changed)
    connection.stop()
    _running = None
