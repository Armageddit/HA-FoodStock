"""Run from backend/foodstock: python -m unittest discover tests

Replaces Home Assistant and the clock, contacts nothing outside this process.
"""
import json
import os
import re
import tempfile
import unittest
from datetime import date, datetime, time, timedelta
from pathlib import Path
from threading import Condition, Event
from unittest.mock import patch

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

import httpx  # noqa: E402
import yaml  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import create_engine  # noqa: E402
from sqlalchemy.orm import sessionmaker  # noqa: E402
from sqlalchemy.pool import StaticPool  # noqa: E402

from app import homeassistant  # noqa: E402
from app.database import Base  # noqa: E402
from app.homeassistant import HomeAssistant, Settings  # noqa: E402
from app.main import app  # noqa: E402
from app.models import Inventory, InventoryStatus, MaintenanceTask, Product, ShoppingListItem, ShoppingStatus  # noqa: E402
from app.texts import LANGUAGES  # noqa: E402

TOKEN = "supervisor-token-for-tests"
ADDON = Path(__file__).parent.parent
PERSISTENT = "persistent_notification/create"
PHONE = "notify/mobile_app_handy"


class FakeHomeAssistant(httpx.BaseTransport):
    """Answers like the Supervisor proxy in front of the Home Assistant REST API."""
    def __init__(self):
        self.states, self.calls, self.requests = {}, [], 0
        self.services = {PERSISTENT, PHONE}
        self.failure: int | Exception | None = None  # HTTP status or connection problem for all requests
        self.service_failure: int | Exception | None = None  # the same, only for services
        self.refused: dict[str, int | Exception] = {}  # the same, only for single sensors
        self.changed = Condition()

    def handle_request(self, request):
        self.requests += 1
        prefix, path = str(request.url)[:len(homeassistant.API_URL)], str(request.url)[len(homeassistant.API_URL) + 1:]
        kind, _, name = path.partition("/")
        failure = self.failure or (self.service_failure if kind == "services" else self.refused.get(name))
        if isinstance(failure, Exception): raise failure
        if failure: return httpx.Response(failure)
        if prefix != homeassistant.API_URL or request.method != "POST": return httpx.Response(404)
        if request.headers.get("Authorization") != f"Bearer {TOKEN}": return httpx.Response(401)
        body = json.loads(request.content)
        with self.changed:
            self.changed.notify_all()
            if kind == "states":
                status = 200 if name in self.states else 201
                self.states[name] = body
                return httpx.Response(status, json=body)
            if kind == "services" and name in self.services:
                self.calls.append((name, body))
                return httpx.Response(200, json=[])
        return httpx.Response(400)

    def wait_for(self, condition):
        """Wait for the background thread. The timeout is only reached if the test fails."""
        with self.changed: return self.changed.wait_for(condition, timeout=10)

    def products(self, name): return self.states[f"sensor.foodstock_{name}"]["attributes"]["produkte"]
    def count(self, name): return self.states[f"sensor.foodstock_{name}"]["state"]


class Clock:
    def __init__(self): self.value = datetime(2027, 1, 5, 7, 59)
    def __call__(self): return self.value


class HomeAssistantTest(unittest.TestCase):
    def setUp(self):
        engine = create_engine("sqlite://", poolclass=StaticPool, connect_args={"check_same_thread": False})
        self.addCleanup(engine.dispose)
        Base.metadata.create_all(engine)
        self.sessions = sessionmaker(bind=engine, autoflush=False)
        folder = tempfile.TemporaryDirectory(); self.addCleanup(folder.cleanup)
        self.data_dir = Path(folder.name)
        self.ha, self.clock = FakeHomeAssistant(), Clock()

    def connect(self, **settings):
        """A new object is what a restart of the add-on looks like."""
        connection = HomeAssistant(self.sessions, self.data_dir, TOKEN, Settings(**settings), now=self.clock, transport=self.ha)
        self.addCleanup(connection.client.close)
        return connection

    def stock(self, name, days=None, quantity=1, brand=None, status=InventoryStatus.ACTIVE, unit="Stück"):
        expiration = None if days is None else self.clock().date() + timedelta(days=days)
        with self.sessions() as db:
            product = Product(name=name, manufacturer=brand, unit=unit); db.add(product); db.flush()
            db.add(Inventory(product_id=product.id, quantity=quantity, expiration_date=expiration, status=status, added_by=1)); db.commit()

    def task(self, name, days, active=True):
        with self.sessions() as db: db.add(MaintenanceTask(name=name, due_date=None if days is None else self.clock().date() + timedelta(days=days), active=active, created_by=1)); db.commit()

    def shopping(self, name, status=ShoppingStatus.ON_LIST, quantity=1):
        with self.sessions() as db:
            product = Product(name=name); db.add(product); db.flush()
            db.add(ShoppingListItem(product_id=product.id, quantity=quantity, status=status)); db.commit()


class Sensors(HomeAssistantTest):
    def test_states_and_products(self):
        self.stock("Joghurt", days=-1, quantity=4)
        self.stock("Cold Tea", days=0, brand="Messmer, Teekanne")
        self.stock("Käse", days=7)
        self.stock("Reis", days=8)
        self.stock("Salz", quantity=2)
        self.stock("Weg", days=-3, status=InventoryStatus.CONSUMED)
        self.stock("Fehlt", status=InventoryStatus.MISSING)
        self.shopping("Milch", quantity=3)
        self.shopping("Brot", status=ShoppingStatus.NEEDED)
        self.shopping("Schon gekauft", status=ShoppingStatus.PURCHASED)
        self.connect().update()
        self.assertEqual({name: state["state"] for name, state in self.ha.states.items()}, {
            "sensor.foodstock_abgelaufen": "1", "sensor.foodstock_bald_ablaufend": "2",
            "sensor.foodstock_einkaufsliste": "2", "sensor.foodstock_bestand": "9"})
        self.assertEqual(self.ha.products("abgelaufen"), [{"name": "Joghurt", "menge": 4, "einheit": "Stück", "mhd": "04.01.2027", "tage": -1}])
        self.assertEqual([(p["name"], p["mhd"], p["tage"]) for p in self.ha.products("bald_ablaufend")], [("Messmer Cold Tea", "05.01.2027", 0), ("Käse", "12.01.2027", 7)])
        self.assertEqual(self.ha.products("einkaufsliste"), [{"name": "Brot", "menge": 1, "einheit": "Stück"}, {"name": "Milch", "menge": 3, "einheit": "Stück"}])
        self.assertEqual([p["name"] for p in self.ha.products("bestand")], ["Messmer Cold Tea", "Joghurt", "Käse", "Reis", "Salz"])
        self.assertEqual(self.ha.states["sensor.foodstock_bestand"]["attributes"]["friendly_name"], "FoodStock Bestand")

    def test_number_of_days_is_adjustable(self):
        self.stock("Reis", days=8)
        self.connect(expiring_days=8).update()
        self.assertEqual(self.ha.count("bald_ablaufend"), "1")

    def test_empty_stock_reports_zero(self):
        self.connect().update()
        self.assertEqual({state["state"] for state in self.ha.states.values()}, {"0"})
        self.assertEqual(self.ha.products("abgelaufen"), [])

    def test_product_expires_at_midnight_without_any_booking(self):
        self.stock("Joghurt", days=0)
        connection = self.connect(); connection.update()
        self.assertEqual((self.ha.count("abgelaufen"), self.ha.count("bald_ablaufend")), ("0", "1"))
        self.clock.value += timedelta(days=1); connection.update()
        self.assertEqual((self.ha.count("abgelaufen"), self.ha.count("bald_ablaufend")), ("1", "0"))

    def test_states_return_after_a_restart_of_home_assistant(self):
        connection = self.connect(); connection.update()
        self.ha.states.clear(); connection.update()
        self.assertEqual(len(self.ha.states), 4)

    def test_maintenance_has_its_own_sensors_once_there_is_a_task(self):
        connection = self.connect(); connection.update(); self.assertEqual(len(self.ha.states), 4)
        for name, days in (("Wasserfilter\nwechseln", -2), ("Feuerlöscher prüfen", 0), ("Rauchmelder", 1), ("Heizung", 7), ("Später", 8), ("Einmalig, erledigt", None)): self.task(name, days)
        self.task("Entfernt", -5, active=False); connection.update()
        due, soon = (self.ha.states[f"sensor.foodstock_wartung_{name}"] for name in ("faellig", "bald"))
        self.assertEqual(due, {"state": "2", "attributes": {"friendly_name": "FoodStock Wartung fällig", "icon": "mdi:wrench-clock", "unit_of_measurement": "Aufgaben", "weitere": 0,
            "aufgaben": [{"name": "Wasserfilter wechseln", "termin": "03.01.2027", "tage": -2}, {"name": "Feuerlöscher prüfen", "termin": "05.01.2027", "tage": 0}]}})
        self.assertEqual((soon["state"], [t["name"] for t in soon["attributes"]["aufgaben"]]), ("2", ["Rauchmelder", "Heizung"]))
        self.assertEqual(self.ha.count("abgelaufen"), "0")
        with self.sessions() as db: db.query(MaintenanceTask).update({"active": False}); db.commit()
        connection.update(); self.assertEqual((self.ha.count("wartung_faellig"), self.ha.count("wartung_bald")), ("0", "0"))

    def test_a_second_version_has_its_own_sensors_and_message(self):
        self.stock("Joghurt", days=-1); self.task("Filter", -1); self.clock.value = datetime(2027, 1, 5, 8, 0)
        self.connect(name="FoodStock Test").update()
        self.assertEqual(sorted(self.ha.states), [f"sensor.foodstock_test_{name}" for name in ("abgelaufen", "bald_ablaufend", "bestand", "einkaufsliste", "wartung_bald", "wartung_faellig")])
        self.assertEqual({s["attributes"]["friendly_name"].startswith("FoodStock Test ") for s in self.ha.states.values()}, {True})
        (_, body), = self.ha.calls
        self.assertEqual((body["notification_id"], body["title"]), ("foodstock_test_ablauf", "FoodStock Test: 1 abgelaufen, 1 Wartung fällig"))

    def test_another_language_changes_only_what_people_read(self):
        """Otherwise Home Assistant would get a second set of sensors, and automations and templates would stop working."""
        self.stock("Joghurt", days=-1, quantity=4); self.stock("Käse", days=2); self.task("Filter", -1); self.shopping("Milch")
        def states(language):
            self.ha.states.clear(); self.connect(language=language).update(); return json.loads(json.dumps(self.ha.states))
        german, labels = states("de"), {}
        for language in LANGUAGES:
            with self.subTest(language):
                other = states(language); labels[language] = [[state["attributes"].pop(name) for name in ("friendly_name", "unit_of_measurement")] for state in other.values()]
                self.assertEqual(other, {name: {**state, "attributes": {key: value for key, value in state["attributes"].items() if key not in ("friendly_name", "unit_of_measurement")}} for name, state in german.items()})
        self.assertEqual(labels["en"], [["FoodStock Expired", "items"], ["FoodStock Expiring soon", "items"], ["FoodStock Shopping list", "items"], ["FoodStock Stock", "items"], ["FoodStock Maintenance due", "tasks"], ["FoodStock Maintenance due soon", "tasks"]])

    def test_attributes_stay_below_the_recorder_limit(self):
        for number in range(60): self.stock(f"{number:02} " + "ü" * 200, days=1, quantity=1000, unit="ß" * 50)
        self.connect().update()
        state = self.ha.states["sensor.foodstock_bald_ablaufend"]
        self.assertEqual((state["state"], len(state["attributes"]["produkte"]), state["attributes"]["weitere"]), ("60", 50, 10))
        self.assertLess(len(json.dumps(state["attributes"], ensure_ascii=False, separators=(",", ":")).encode()), 16384)
        for number in range(60): self.task(f"{number:02} " + "ü" * 117, -1000)
        self.connect().update(); state = self.ha.states["sensor.foodstock_wartung_faellig"]
        self.assertEqual((state["state"], len(state["attributes"]["aufgaben"]), state["attributes"]["weitere"]), ("60", 50, 10))
        self.assertLess(len(json.dumps(state["attributes"], ensure_ascii=False, separators=(",", ":")).encode()), 16384)

    def test_title_matches_the_web_interface(self):
        for name, brand, expected in [
            ("Cold Tea Apfel", "Meßmer", "Meßmer Cold Tea Apfel"), ("Meßmer Cold Tea Apfel", "Meßmer", "Meßmer Cold Tea Apfel"),
            ("DM Bio Doppelkeks", "dmBio", "DM Bio Doppelkeks"), ("Jalapeños", "Ja!", "Ja! Jalapeños"), ("JA! CREAMY CHEESE", "ja!", "JA! CREAMY CHEESE"),
            ("Bananen Chips", "K-Bio Organic, Kaufland", "K-Bio Organic Bananen Chips"), ("Reis", None, "Reis"), ("Reis", "", "Reis"), ("Reis", "!", "Reis"),
        ]:
            with self.subTest(name=name, brand=brand): self.assertEqual(homeassistant.title(name, brand), expected)


class DailyMessage(HomeAssistantTest):
    def at(self, *clock, days=0): self.clock.value = datetime(2027, 1, 5, *clock) + timedelta(days=days)

    def test_once_a_day_from_the_configured_time_on(self):
        self.stock("Joghurt", days=-1)
        connection = self.connect(); connection.update()
        self.assertEqual(self.ha.calls, [])
        self.at(8, 0); connection.update()
        self.assertEqual([name for name, _ in self.ha.calls], [PERSISTENT])
        self.at(8, 1); connection.update()
        self.at(23, 59); connection.update()
        self.at(7, 59, days=1); connection.update()
        self.assertEqual(len(self.ha.calls), 1)
        self.at(8, 0, days=1); connection.update()
        self.assertEqual(len(self.ha.calls), 2)

    def test_restart_does_not_repeat_the_message(self):
        self.stock("Joghurt", days=-1)
        self.at(9, 0); self.connect().update()
        self.at(9, 5); self.connect().update()
        self.assertEqual(len(self.ha.calls), 1)

    def test_late_start_catches_up_on_the_same_day(self):
        self.stock("Joghurt", days=-1)
        self.at(21, 30); self.connect().update()
        self.assertEqual(len(self.ha.calls), 1)

    def test_content(self):
        self.stock("Joghurt", days=-1, quantity=4)
        self.stock("Cold Tea", days=0, brand="Messmer")
        self.stock("Käse", days=1)
        self.stock("Wurst", days=5)
        self.stock("Reis", days=30)
        self.at(8, 0); self.connect().update()
        self.assertEqual(self.ha.calls, [(PERSISTENT, {
            "notification_id": "foodstock_ablauf", "title": "FoodStock: 1 abgelaufen, 3 laufen bald ab",
            "message": "Abgelaufen:\n- Joghurt, 4 Stück, MHD 04.01.2027\n\nLäuft bald ab:\n- Messmer Cold Tea, 1 Stück, MHD 05.01.2027 (heute)\n- Käse, 1 Stück, MHD 06.01.2027 (morgen)\n- Wurst, 1 Stück, MHD 10.01.2027"})])

    def test_maintenance_in_the_message(self):
        for name, days in (("Filter *neu*", -2), ("Feuerlöscher", 0), ("Rauchmelder", 1), ("Heizung", 7), ("Später", 8)): self.task(name, days)
        self.at(8, 0); self.connect().update()
        self.assertEqual(self.ha.calls, [(PERSISTENT, {
            "notification_id": "foodstock_ablauf", "title": "FoodStock: 2 Wartungen fällig, 2 Wartungen bald fällig",
            "message": "Wartung fällig:\n- Filter \\*neu\\*, seit 03.01.2027\n- Feuerlöscher, am 05.01.2027 (heute)\n\nWartung bald fällig:\n- Rauchmelder, am 06.01.2027 (morgen)\n- Heizung, am 12.01.2027"})])

    def test_food_and_maintenance_share_one_message(self):
        self.stock("Joghurt", days=-1); self.task("Filter", 3); self.at(8, 0); self.connect(notification_service="notify.mobile_app_handy").update()
        self.assertEqual(self.ha.calls, [(PHONE, {"title": "FoodStock: 1 abgelaufen, 1 Wartung bald fällig", "message": "Abgelaufen:\n- Joghurt, 1 Stück, MHD 04.01.2027\n\nWartung bald fällig:\n- Filter, am 08.01.2027"})])

    def test_content_in_english(self):
        self.stock("Yoghurt", days=-1, quantity=4); self.stock("Cheese *new*", days=1); self.task("Filter", -2); self.task("Heating", 7)
        self.at(8, 0); self.connect(language="en").update()
        self.assertEqual(self.ha.calls, [(PERSISTENT, {
            "notification_id": "foodstock_ablauf", "title": "FoodStock: 1 expired, 1 expiring soon, 1 maintenance task due, 1 maintenance task due soon",
            "message": "Expired:\n- Yoghurt, 4 pcs, best before 4 Jan 2027\n\nExpiring soon:\n- Cheese \\*new\\*, 1 pc, best before 6 Jan 2027 (tomorrow)\n\nMaintenance due:\n- Filter, due since 3 Jan 2027\n\nMaintenance due soon:\n- Heating, due on 12 Jan 2027"})])
        self.ha.calls.clear(); self.clock.value += timedelta(days=1); self.connect(language="en", notification_service="notify.unknown").update()
        self.assertTrue(self.ha.calls[0][1]["message"].endswith("The configured service `notify.unknown` did not accept the message. Please check the add-on configuration."))

    def test_long_lists_are_shortened(self):
        for number in range(13): self.stock(f"Dose {number:02}", days=2)
        self.at(8, 0); self.connect().update()
        body = self.ha.calls[0][1]
        self.assertEqual(body["title"], "FoodStock: 13 laufen bald ab")
        self.assertEqual(body["message"].splitlines()[-1], "- und 3 weitere")
        self.assertEqual(body["message"].count("Dose"), 10)

    def test_names_cannot_add_links_or_images(self):
        self.stock("![x](http://example.org/a.png) <b>Käse</b>", days=1)
        self.at(8, 0); self.connect().update()
        self.assertIn(r"- \!\[x\](http://example.org/a.png) \<b\>Käse\</b\>, 1", self.ha.calls[0][1]["message"])

    def test_nothing_to_report_stays_silent_for_the_day(self):
        self.stock("Reis", days=30)
        connection = self.connect(); self.at(8, 0); connection.update()
        self.stock("Hackfleisch", days=1); self.at(15, 0); connection.update()
        self.assertEqual(self.ha.calls, [])
        self.at(8, 0, days=1); connection.update()
        self.assertEqual(len(self.ha.calls), 1)

    def test_can_be_switched_off(self):
        self.stock("Joghurt", days=-1)
        self.at(8, 0); self.connect(notification_enabled=False).update()
        self.assertEqual((self.ha.calls, len(self.ha.states)), ([], 4))

    def test_own_service_replaces_the_persistent_notification(self):
        self.stock("Milch_1,5", days=1)
        self.at(8, 0); self.connect(notification_service="notify.mobile_app_handy").update()
        self.assertEqual(self.ha.calls, [(PHONE, {"title": "FoodStock: 1 läuft bald ab", "message": "Läuft bald ab:\n- Milch_1,5, 1 Stück, MHD 06.01.2027 (morgen)"})])

    def test_unknown_service_falls_back_to_the_persistent_notification(self):
        self.stock("Joghurt", days=-1)
        self.at(8, 0); connection = self.connect(notification_service="notify.vertippt")
        with self.assertLogs("uvicorn.error", "WARNING") as logs: connection.update()
        connection.update()
        self.assertEqual([name for name, _ in self.ha.calls], [PERSISTENT])
        self.assertIn("notify.vertippt", self.ha.calls[0][1]["message"])
        self.assertEqual(len(logs.output), 1)

    def test_message_is_repeated_only_if_it_was_certainly_not_delivered(self):
        self.stock("Joghurt", days=-1)
        failures = [(502, 1), (503, 1), (401, 1), (httpx.ConnectError("offline"), 1), (httpx.ConnectTimeout("offline"), 1), (httpx.ReadTimeout("slow"), 0), (httpx.RemoteProtocolError("cut"), 0)]
        cases = [(failure, expected, service, restart) for failure, expected in failures for service in ("", "notify.mobile_app_handy") for restart in (False, True)]
        for day, (failure, expected, service, restart) in enumerate(cases):
            with self.subTest(failure=failure, service=service, restart=restart):
                self.at(8, 0, days=day); self.ha.calls.clear(); self.ha.service_failure = failure
                connection = self.connect(notification_service=service)
                with self.assertLogs("uvicorn.error", "WARNING") as logs: connection.update()
                self.assertEqual(self.ha.calls, [])
                self.assertEqual("wird heute nicht wiederholt" in "".join(logs.output), not expected)
                self.assertNotIn("abgelehnt", "".join(logs.output))
                self.ha.service_failure = None
                if restart: connection = self.connect(notification_service=service)
                self.at(8, 1, days=day); connection.update(); connection.update()
                self.assertEqual(len(self.ha.calls), expected)

    def test_missed_message_is_not_sent_before_the_time_on_the_next_day(self):
        self.stock("Joghurt", days=-1)
        connection = self.connect(); self.ha.failure = 502
        self.at(8, 0)
        with self.assertLogs("uvicorn.error", "WARNING"): connection.update()
        self.ha.failure = None
        self.at(0, 5, days=1); connection.update()
        self.assertEqual(self.ha.calls, [])

    def test_unreadable_or_unwritable_note_does_not_stop_the_message(self):
        self.stock("Joghurt", days=-1)
        connection = self.connect()
        connection.state_file.write_text("kaputt"); self.at(8, 0)
        self.connect().update()
        self.assertEqual(len(self.ha.calls), 1)
        connection = self.connect(); connection.last_message = None; connection.state_file = self.data_dir / "gibt-es-nicht" / "x.txt"
        with self.assertLogs("uvicorn.error", "WARNING") as logs: connection.update(); connection.update()
        self.assertEqual((len(self.ha.calls), len(logs.output)), (2, 1))


class Failures(HomeAssistantTest):
    def test_outage_is_logged_once_and_ends_with_one_line(self):
        connection = self.connect()
        with self.assertLogs("uvicorn.error", "INFO") as logs:
            self.ha.failure = httpx.ConnectError("offline")
            for _ in range(50): connection.update()
            self.ha.failure = 502
            for _ in range(50): connection.update()
            self.ha.failure = None
            for _ in range(50): connection.update()
        self.assertEqual([record.levelname for record in logs.records], ["WARNING", "INFO"])
        self.assertEqual(len(self.ha.states), 4)

    def test_a_refused_sensor_stops_neither_the_others_nor_the_message(self):
        self.stock("Joghurt", days=-1); self.clock.value = datetime(2027, 1, 5, 8, 0)
        for number, failure in enumerate((400, 413, 500, httpx.ReadTimeout("slow"))):
            with self.subTest(failure=failure):
                self.ha.states.clear(); self.ha.calls.clear(); self.ha.refused = {"sensor.foodstock_abgelaufen": failure, "sensor.foodstock_bestand": failure}
                self.clock.value += timedelta(days=1); connection = self.connect()
                with self.assertLogs("uvicorn.error", "INFO") as logs:
                    for _ in range(3): connection.update()
                    self.ha.refused = {}; connection.update()
                self.assertEqual([record.levelname for record in logs.records if "Tagesmeldung" not in record.getMessage()], ["WARNING", "INFO"])
                self.assertEqual((len(self.ha.states), [name for name, _ in self.ha.calls]), (4, [PERSISTENT]))
                if number == 0: self.assertIn("sensor.foodstock_abgelaufen: Anfrage abgelehnt (HTTP 400); sensor.foodstock_bestand: Anfrage abgelehnt (HTTP 400)", "".join(logs.output))

    def test_the_message_waits_while_everything_is_refused(self):
        self.stock("Joghurt", days=-1)
        for failure in (400, 500, httpx.ReadTimeout("slow")):
            with self.subTest(failure=failure):
                self.clock.value += timedelta(days=1); self.clock.value = self.clock.value.replace(hour=8, minute=0)
                connection = self.connect(); self.ha.calls.clear(); self.ha.failure = failure
                with self.assertLogs("uvicorn.error", "WARNING") as logs:
                    for _ in range(3): connection.update()
                self.assertEqual((self.ha.calls, len(logs.output)), ([], 1))
                self.ha.failure = None; self.clock.value += timedelta(hours=2)
                connection.update(); connection.update()
                self.assertEqual([name for name, _ in self.ha.calls], [PERSISTENT])

    def test_a_failing_sensor_query_does_not_stop_the_message(self):
        self.stock("Joghurt", days=-1); self.clock.value = datetime(2027, 1, 5, 8, 0); connection = self.connect()
        with patch.object(connection, "sensors", side_effect=RuntimeError("database")), self.assertLogs("uvicorn.error", "WARNING"): connection.update()
        self.assertEqual([name for name, _ in self.ha.calls], [PERSISTENT])

    def test_without_a_connection_nothing_else_is_tried(self):
        self.stock("Joghurt", days=-1); self.clock.value = datetime(2027, 1, 5, 8, 0); connection = self.connect()
        for failure in (httpx.ConnectError("offline"), httpx.ConnectTimeout("offline"), 401, 502):
            self.ha.failure, self.ha.requests = failure, 0
            connection.update()
            self.assertEqual(self.ha.requests, 1, failure)

    def test_token_never_reaches_the_log(self):
        self.stock("Joghurt", days=-1); self.clock.value = datetime(2027, 1, 5, 8, 0)
        with self.assertLogs(level="DEBUG") as logs:
            for failure in (401, 400, 500, 502, httpx.ConnectError(f"Bearer {TOKEN}"), httpx.LocalProtocolError(f"Illegal header value b'Bearer {TOKEN}'"), RuntimeError(TOKEN), None):
                self.ha.failure = failure; self.connect(notification_service="notify.vertippt").update()
        self.assertGreaterEqual(len(logs.output), 8)
        self.assertNotIn(TOKEN, "\n".join(logs.output))

    def test_database_problem_does_not_end_the_updates(self):
        connection = self.connect()
        with patch.object(connection, "sessions", side_effect=RuntimeError("database")), self.assertLogs("uvicorn.error", "WARNING"): connection.update()
        connection.update()
        self.assertEqual(len(self.ha.states), 4)


class Configuration(unittest.TestCase):
    def settings(self, **env):
        with patch.dict(os.environ, env, clear=True): return Settings.from_env()

    def test_options_are_read(self):
        self.assertEqual(self.settings(EXPIRING_DAYS="3", NOTIFICATION_ENABLED="false", NOTIFICATION_TIME="18:30", NOTIFICATION_SERVICE="notify.mobile_app_handy"), Settings(3, False, time(18, 30), "notify.mobile_app_handy"))
        self.assertEqual(self.settings(NOTIFICATION_TIME="7:05").notification_time, time(7, 5))
        self.assertEqual((self.settings(FOODSTOCK_NAME="FoodStock Test").name, self.settings(FOODSTOCK_NAME="FoodStock Test").prefix, self.settings().prefix), ("FoodStock Test", "foodstock_test", "foodstock"))

    def test_missing_or_unusable_options_fall_back_to_the_defaults(self):
        self.assertEqual(self.settings(), Settings())
        self.assertEqual(self.settings(EXPIRING_DAYS="null", NOTIFICATION_ENABLED="null", NOTIFICATION_TIME="null", NOTIFICATION_SERVICE="null"), Settings())
        for name in ("", "null/../x", "1", "x" * 41, "Name ", "Zwei  Leerzeichen", "Näme"): self.assertEqual(self.settings(FOODSTOCK_NAME=name), Settings())
        self.assertEqual([self.settings(FOODSTOCK_LANGUAGE=language).language for language in ("en", "de", "", "null", "xx")], ["en", "de", "de", "de", "de"])
        self.assertEqual(self.settings(EXPIRING_DAYS="-1", NOTIFICATION_TIME="25:00", NOTIFICATION_SERVICE="notify.x/../../config"), Settings())

    def test_addon_files_fit_together(self):
        """An option without a default would keep existing installations from starting."""
        config = yaml.safe_load((ADDON / "config.yaml").read_text(encoding="utf-8"))
        labels = {file.stem: yaml.safe_load(file.read_text(encoding="utf-8"))["configuration"] for file in (ADDON / "translations").glob("*.yaml")}
        script = (ADDON / "run.sh").read_text(encoding="utf-8")
        # Only on the branch "test": nothing here may touch the normal add-on beside it.
        self.assertIs(config["homeassistant_api"], True)
        self.assertEqual(self.settings(**config["environment"]).prefix, "foodstock_test")
        self.assertEqual((config["name"], config["slug"], config["ports"]), ("FoodStock Test", "foodstock_test", {"8000/tcp": 8003}))
        database = re.fullmatch(r"match\((.*)\)", config["schema"]["database_name"])[1]
        self.assertRegex(config["options"]["database_name"], database)
        for real in ("foodstock", "foodstock_test2", "foodstock test", ""): self.assertNotRegex(real, database)
        self.assertEqual(set(config["options"]), set(config["schema"]))
        new = {"expiring_days": "7", "notification_enabled": "true", "notification_time": "08:00", "notification_service": ""}
        self.assertEqual({key: json.dumps(config["options"][key]).strip('"') for key in new}, new)
        self.assertEqual(config["schema"]["language"], f"list({'|'.join(sorted(file.stem for file in (ADDON / 'app' / 'languages').glob('*.json')))})")
        self.assertEqual(config["options"]["language"], "de")
        self.assertIn("export FOODSTOCK_LANGUAGE=\"$(bashio::config 'language')\"", script)
        self.assertEqual(f"list({'|'.join(sorted(labels))})", config["schema"]["language"])
        for language, fields in labels.items():
            with self.subTest(language):
                self.assertEqual(list(fields), list(config["schema"]), "Jedes Feld braucht eine Beschriftung")
                self.assertTrue(all(field["name"] and field["description"] for field in fields.values()))
        for key in (*new, "initial_admin_username", "initial_admin_password", "reset_admin_password"): self.assertIn(f"export {key.upper()}=\"$(bashio::config '{key}')\"", script)
        self.assertEqual(self.settings(**{key.upper(): value for key, value in new.items()}), Settings())
        for key, good, bad in [("notification_time", ["08:00", "8:00", "23:59"], ["24:00", "8", "08:00 Uhr"]), ("notification_service", ["", "notify.mobile_app_handy"], ["mobile_app_handy", "notify.", "notify.a/b"])]:
            pattern = re.fullmatch(r"match\((.*)\)", config["schema"][key])[1]
            for value in good: self.assertRegex(value, pattern)
            for value in bad: self.assertNotRegex(value, pattern)


class RunningBackend(unittest.TestCase):
    """The real application with its background thread."""
    def start(self, ha, **env):
        real = httpx.Client
        for patcher in (patch.dict(os.environ, env), patch.object(homeassistant, "SETTLE_SECONDS", 0),
                        patch.object(homeassistant.httpx, "Client", lambda **options: real(**options | {"transport": ha}))):
            patcher.start(); self.addCleanup(patcher.stop)
        client = TestClient(app); client.__enter__(); self.addCleanup(client.__exit__, None, None, None)
        token = client.post("/auth/token", data={"username": "tester", "password": "only-for-tests"}).json()["access_token"]
        client.headers["Authorization"] = f"Bearer {token}"
        return client

    def book(self, client, name):
        product = client.post("/products", json={"name": name, "minimum_stock": 2}).json()["id"]
        self.assertEqual(client.post("/inventory", json={"product_id": product, "expiration_date": date.today().isoformat()}).status_code, 201)
        return product

    def test_booking_reaches_home_assistant(self):
        ha = FakeHomeAssistant(); client = self.start(ha, SUPERVISOR_TOKEN=TOKEN)
        self.assertTrue(ha.wait_for(lambda: len(ha.states) >= 4))  # Other tests may have left maintenance tasks.
        product = self.book(client, "Frischer Fisch")
        for sensor in ("bald_ablaufend", "einkaufsliste", "bestand"):
            self.assertTrue(ha.wait_for(lambda: "Frischer Fisch" in [p["name"] for p in ha.products(sensor)]), sensor)
        self.assertEqual(client.post("/maintenance", json={"name": "Filter", "due_date": date.today().isoformat()}).status_code, 201)
        self.assertTrue(ha.wait_for(lambda: "Filter" in [t["name"] for t in ha.states.get("sensor.foodstock_wartung_faellig", {"attributes": {"aufgaben": []}})["attributes"]["aufgaben"]]))
        self.assertEqual(client.post(f"/products/{product}/consume", json={}).status_code, 200)
        self.assertTrue(ha.wait_for(lambda: "Frischer Fisch" not in [p["name"] for p in ha.products("bestand")]))

    def test_hanging_home_assistant_does_not_block_requests(self):
        ha, asked, answer = FakeHomeAssistant(), Event(), Event()
        original = ha.handle_request
        def hang(request): asked.set(); answer.wait(10); return original(request)
        ha.handle_request = hang; self.addCleanup(answer.set)
        client = self.start(ha, SUPERVISOR_TOKEN=TOKEN)
        self.assertTrue(asked.wait(10))
        self.book(client, "Ananas")  # First in the list: the sensor names 50 products, and other tests may have left more.
        self.assertEqual(client.get("/dashboard").status_code, 200)
        self.assertFalse(answer.is_set())
        self.assertEqual(ha.states, {})
        answer.set()
        self.assertTrue(ha.wait_for(lambda: "Ananas" in [p["name"] for p in (ha.products("bestand") if len(ha.states) >= 4 else [])]))

    def test_without_token_nothing_is_sent(self):
        ha = FakeHomeAssistant(); client = self.start(ha, SUPERVISOR_TOKEN="")
        self.book(client, "Lokal")
        self.assertIsNone(homeassistant._running)
        self.assertEqual(ha.requests, 0)


if __name__ == "__main__":
    unittest.main()
