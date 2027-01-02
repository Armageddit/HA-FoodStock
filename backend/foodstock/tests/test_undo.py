"""Run from backend/foodstock: python -m unittest discover tests

Undoing withdrawals. Uses a temporary SQLite database.
"""
import os
import tempfile
import unittest
from datetime import date, datetime, timedelta, timezone
from itertools import count

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import update  # noqa: E402

from app.database import SessionLocal, engine  # noqa: E402
from app.main import app, undo_id  # noqa: E402
from app.models import Transaction  # noqa: E402

UNDONE, LATER, SETTLED = "Auslagerung rückgängig gemacht", "danach schon entnommen", "Fehlmenge mit der zurückgelegten Packung verrechnet"


def day(days): return (date.today() + timedelta(days=days)).isoformat()


class Undo(unittest.TestCase):
    _seconds = count()

    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = "Bearer " + cls.http.post("/auth/token", data={"username": "tester", "password": "only-for-tests"}).json()["access_token"]

    @classmethod
    def tearDownClass(cls):
        cls._context.__exit__(None, None, None)

    def book(self, path, **body):
        answer = self.http.post(path, json=body)
        self.assertLess(answer.status_code, 300, answer.text)
        # PostgreSQL gives each booking its own time. SQLite only counts seconds, so this is done here.
        if engine.dialect.name == "postgresql": return answer.json()
        newest = [t["Transaction"] for t in self.http.get("/transactions", params={"limit": 500}).json()]
        fresh = [t["id"] for t in newest if t["id"] > self.__dict__.get("last", 0)]
        if fresh:
            with SessionLocal() as db:
                db.execute(update(Transaction).where(Transaction.id.in_(fresh)).values(created_at=datetime(2100, 1, 1) + timedelta(seconds=next(self._seconds)))); db.commit()
            self.last = max(fresh)
        return answer.json()

    def setUp(self): self.last = max((t["Transaction"]["id"] for t in self.http.get("/transactions", params={"limit": 500}).json()), default=0)
    def product(self, *packages, **fields):
        pid = self.http.post("/products", json={"name": "Zurück", **fields}).json()["id"]
        return pid, *[self.add(pid, *package) for package in packages]
    def add(self, pid, quantity, days=None, **fields): return self.book("/inventory", product_id=pid, quantity=quantity, expiration_date=None if days is None else day(days), **fields)["inventory_id"]
    def consume(self, pid, quantity, **fields): return self.book(f"/products/{pid}/consume", quantity=quantity, **fields)["stock"]
    def rows(self, pid): return [t for t in self.http.get("/transactions", params={"limit": 500}).json() if t["Transaction"]["product_id"] == pid]
    def taken(self, pid): return [t["Transaction"]["id"] for t in self.rows(pid) if t["Transaction"]["event"] == "consumed"]
    def undo(self, line): answer = self.book(f"/transactions/{line}/undo"); return answer["status"], answer["stock"]
    def entries(self, pid, status="active"): return {i["id"]: i["quantity"] for i in self.http.get("/inventory", params={"status_filter": status}).json() if i["product_id"] == pid}
    def changes(self, pid, number): return sorted((t["Transaction"]["inventory_id"], t["Transaction"]["quantity_delta"], t["Transaction"]["reason"]) for t in self.rows(pid)[:number])
    def state(self, pid): p = self.http.get(f"/products/{pid}").json(); return p["stock"], p["surplus"], self.entries(pid), self.entries(pid, "missing"), len(self.rows(pid))

    def test_an_empty_package_comes_back_with_its_date_and_location(self):
        place = self.http.post("/storage-locations", json={"name": "Keller zum Zurücklegen"}).json()["id"]
        pid = self.product()[0]; package = self.add(pid, 2, 30, storage_location_id=place)
        before = [i for i in self.http.get("/inventory").json() if i["id"] == package]
        self.assertEqual(self.consume(pid, 2), 0)
        self.assertEqual(self.undo(self.taken(pid)[0]), ("undone", 2))
        self.assertEqual([i for i in self.http.get("/inventory").json() if i["id"] == package], before)
        self.assertEqual(self.entries(pid, "consumed"), {})
        self.assertEqual(self.changes(pid, 1), [(package, 2, UNDONE)])

    def test_with_the_time_as_the_database_stores_it(self):
        pid, package = self.product((5, 30))
        self.http.post(f"/products/{pid}/consume", json={"quantity": 2})
        for status in ("undone", "already_applied"):
            self.assertEqual(self.http.post(f"/transactions/{self.taken(pid)[0]}/undo").json(), {"status": status, "stock": 5})
        self.assertEqual(self.entries(pid), {package: 5})

    def test_only_the_chosen_withdrawal_is_undone(self):
        pid, package = self.product((5, 30))
        self.consume(pid, 1); self.consume(pid, 3)
        second, first = self.taken(pid)
        self.assertEqual(self.undo(first), ("undone", 2))
        self.assertEqual({t["Transaction"]["id"]: t["undone"] for t in self.rows(pid) if t["undone"] is not None}, {first: True, second: False})
        self.assertEqual(self.entries(pid), {package: 2})

    def test_a_withdrawal_from_several_packages_is_undone_as_a_whole(self):
        for chosen in range(3):
            with self.subTest(chosen):
                pid, late, early = self.product((2, 50), (1, 5))
                self.assertEqual(self.consume(pid, 5), -2)
                lines = self.taken(pid); self.assertEqual(len(lines), 3)
                self.assertEqual(self.undo(lines[chosen]), ("undone", 3))
                self.assertEqual((self.entries(pid), self.entries(pid, "missing")), ({late: 2, early: 1}, {}))
                self.assertEqual([t["undone"] for t in self.rows(pid) if t["Transaction"]["event"] == "consumed"], [True] * 3)
                before = self.state(pid)
                for line in lines: self.assertEqual(self.undo(line), ("already_applied", 3))
                self.assertEqual(self.state(pid), before)

    def test_what_was_taken_afterwards_is_subtracted(self):
        pid, late, early = self.product((2, 50), (1, 5))
        self.consume(pid, 3); self.assertEqual(self.consume(pid, 2), -2)
        missing, = self.entries(pid, "missing")
        self.assertEqual(self.undo(self.taken(pid)[-1]), ("undone", 1))
        self.assertEqual(self.state(pid)[:4], (1, 0, {late: 1}, {}))
        self.assertEqual(self.changes(pid, 5), sorted([(early, 1, UNDONE), (late, 2, UNDONE), (early, -1, LATER), (late, -1, LATER), (missing, 2, SETTLED)]))

    def test_settled_missing_stock_cannot_be_undone(self):
        for settle in (True, False):
            with self.subTest(settle_missing=settle):
                pid = self.product()[0]; self.consume(pid, 2); self.add(pid, 5, 9, settle_missing=settle)
                before = self.state(pid); answer = self.http.post(f"/transactions/{self.taken(pid)[0]}/undo")
                self.assertEqual((answer.status_code, answer.json()["detail"]), (409, "Die Fehlmenge aus dieser Auslagerung ist inzwischen ausgeglichen. Bitte stattdessen den Bestand korrigieren"))
                self.assertEqual(self.state(pid), before)

    def test_nobody_else_can_mark_a_withdrawal_as_undone(self):
        pid, package = self.product((4, 30), (1, 40))[:2]; self.consume(pid, 5); lines = self.taken(pid); before = self.state(pid)
        for line in (*lines, max(lines) + 1):
            number = str(undo_id(line))
            for path, body in (("/inventory", {"product_id": pid}), (f"/products/{pid}/consume", {}), (f"/products/{pid}/correct", {"quantity_delta": 1, "reason": "gezählt"})):
                answer = self.http.post(path, json={**body, "client_operation_id": number})
                self.assertEqual((answer.status_code, answer.json()["detail"]), (422, "Vorgangsnummer darf keine UUID der Version 5 sein"))
        self.assertEqual(self.state(pid), before)
        self.assertEqual(self.undo(lines[0]), ("undone", 5))

    def test_the_time_of_storing_stays(self):
        pid = self.product((4, 30), (1, 40))[0]
        def added(): return {i["id"]: i["added_at"] for i in self.http.get("/inventory").json() if i["product_id"] == pid}
        before = added(); self.consume(pid, 5); self.assertEqual(added(), {}); self.undo(self.taken(pid)[0])
        self.assertEqual((added(), len(before)), (before, 2))
        for time in before.values():
            time = datetime.fromisoformat(time); time = time if time.tzinfo else time.replace(tzinfo=timezone.utc)  # SQLite has no time zone.
            self.assertLess(abs(datetime.now(timezone.utc) - time), timedelta(minutes=1))

    def test_the_shopping_list_follows(self):
        pid, _ = self.product((2, 30), minimum_stock=2)
        def listed(): return [i["quantity"] for i in self.http.get("/shopping-list").json() if i["product_id"] == pid]
        self.consume(pid, 1); self.assertEqual(listed(), [1])
        self.undo(self.taken(pid)[0]); self.assertEqual(listed(), [])

    def test_only_withdrawals_and_only_for_administrators(self):
        pid, _ = self.product((2, 30)); self.consume(pid, 1); line = self.taken(pid)[0]; added = self.rows(pid)[-1]
        self.assertEqual((added["Transaction"]["event"], added["undone"]), ("added", None))
        before = self.state(pid)
        self.assertEqual(self.http.post(f"/transactions/{added['Transaction']['id']}/undo").status_code, 409)
        self.assertEqual(self.http.post("/transactions/999999/undo").status_code, 404)
        self.http.post("/users", json={"username": "gast", "password": "only-for-tests"})
        guest = self.http.post("/auth/token", data={"username": "gast", "password": "only-for-tests"}).json()["access_token"]
        self.assertEqual(self.http.post(f"/transactions/{line}/undo", headers={"Authorization": "Bearer " + guest}).status_code, 403)
        self.assertEqual(self.state(pid), before)


if __name__ == "__main__":
    unittest.main()
