"""Run from backend/foodstock: python -m unittest discover tests

Corrections and missing stock. Uses a temporary SQLite database.
"""
import os
import random
import tempfile
import unittest
from datetime import date, timedelta

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

from fastapi.testclient import TestClient  # noqa: E402

from app.database import SessionLocal  # noqa: E402
from app.main import app, startup  # noqa: E402
from app.models import Inventory, InventoryStatus, Transaction  # noqa: E402


def day(days): return (date.today() + timedelta(days=days)).isoformat()


class Corrections(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = "Bearer " + cls.http.post("/auth/token", data={"username": "tester", "password": "only-for-tests"}).json()["access_token"]

    @classmethod
    def tearDownClass(cls):
        cls._context.__exit__(None, None, None)

    def product(self, *packages, **fields):
        """A product with packages given as (quantity, days until expiration). Returns its ID and theirs."""
        pid = self.http.post("/products", json={"name": "Korrektur", **fields}).json()["id"]
        return pid, *[self.add(pid, *package)["inventory_id"] for package in packages]

    def book(self, path, **body):
        answer = self.http.post(path, json=body)
        self.assertLess(answer.status_code, 300, answer.text)
        return answer.json()

    def add(self, pid, quantity, days=None): return self.book("/inventory", product_id=pid, quantity=quantity, expiration_date=None if days is None else day(days))
    def correct(self, pid, delta): return self.book(f"/products/{pid}/correct", quantity_delta=delta, reason="gezählt")["stock"]
    def consume(self, pid, quantity, **fields): return self.book(f"/products/{pid}/consume", quantity=quantity, **fields)["stock"]
    def stock(self, pid): return self.http.get(f"/products/{pid}").json()["stock"]
    def entries(self, pid, status="active"): return {i["id"]: i["quantity"] for i in self.http.get("/inventory", params={"status_filter": status}).json() if i["product_id"] == pid}
    def missing(self, pid): return [quantity for _, quantity in sorted(self.entries(pid, "missing").items())]
    def history(self, pid):
        rows = sorted((t["Transaction"] for t in self.http.get("/transactions", params={"limit": 500}).json()), key=lambda t: t["id"])
        return [(t["event"], t["quantity_delta"], t["reason"]) for t in rows if t["product_id"] == pid]

    def test_a_correction_takes_packages_that_expire_first(self):
        pid, late, early = self.product((3, 50), (2, 5))
        self.assertEqual(self.correct(pid, -1), 4)
        self.assertEqual((self.entries(pid), self.missing(pid)), ({late: 3, early: 1}, []))
        self.assertEqual(self.correct(pid, -2), 2)
        self.assertEqual((self.entries(pid), self.missing(pid)), ({late: 2}, []))
        self.assertNotIn(pid, [i["product_id"] for i in self.http.get("/expiring").json()])
        self.assertEqual(self.history(pid), [("added", 3, "eingelagert"), ("added", 2, "eingelagert"), *[("corrected", -1, "gezählt")] * 3])
        # The example from the review: the last package is really the last one.
        self.assertEqual(self.consume(pid, 2), 0)
        self.assertEqual((self.entries(pid), self.missing(pid)), ({}, []))

    def test_only_the_rest_of_a_correction_is_missing(self):
        pid, _ = self.product((2, 5), minimum_stock=1)
        self.assertEqual(self.correct(pid, -5), -3)
        self.assertEqual((self.entries(pid), self.missing(pid)), ({}, [3]))
        self.assertEqual(next(i["quantity"] for i in self.http.get("/shopping-list").json() if i["product_id"] == pid), 4)

    def test_new_stock_settles_what_is_missing_first(self):
        pid, = self.product()
        self.consume(pid, 2); self.consume(pid, 1)
        self.assertEqual(self.missing(pid), [2, 1])
        first = self.add(pid, 1, 5)
        self.assertEqual((first["stock"], self.entries(pid), self.missing(pid)), (-2, {}, [1, 1]))
        self.assertEqual(self.entries(pid, "consumed"), {first["inventory_id"]: 0})
        second = self.add(pid, 5, 50)
        self.assertEqual((second["stock"], self.entries(pid), self.missing(pid)), (3, {second["inventory_id"]: 3}, []))
        self.assertEqual(self.history(pid)[-2:], [("added", 1, "eingelagert, 1 mit Fehlmenge verrechnet"), ("added", 5, "eingelagert, 2 mit Fehlmenge verrechnet")])

    def test_a_correction_upwards_settles_too(self):
        pid, = self.product()
        self.consume(pid, 2)
        self.assertEqual(self.correct(pid, 3), 1)
        self.assertEqual((list(self.entries(pid).values()), self.missing(pid)), ([1], []))
        self.assertEqual(self.history(pid)[-1], ("corrected", 3, "gezählt"))

    def leftover(self, quantity, *packages):
        """What version 1.0.3 left behind: packages together with missing stock."""
        pid, *ids = self.product(*packages)
        with SessionLocal() as db:
            db.add(Inventory(product_id=pid, quantity=quantity, status=InventoryStatus.MISSING, added_by=1)); db.commit()
        return pid, *ids

    def test_the_update_changes_nothing_by_itself(self):
        pid, early, late = self.leftover(2, (3, 5), (1, 50))
        # PostgreSQL may return entries with the same date in a different order each time.
        def shown(): return self.http.get("/dashboard").json(), *[sorted(self.http.get(path).json(), key=str) for path in ("/products", "/inventory", "/expiring", "/transactions")]
        before = shown()
        startup()
        self.assertEqual(shown(), before)
        self.assertEqual((self.stock(pid), self.entries(pid), self.missing(pid)), (2, {early: 3, late: 1}, [2]))

    def test_old_missing_stock_is_settled_with_the_next_booking(self):
        for booking, stock, left in (
            (lambda pid, *_: self.consume(pid, 1), 1, [0, 1]),
            (lambda pid, *_: self.consume(pid, 4), -2, [0, 0]),
            (lambda pid, *_: self.correct(pid, -1), 1, [0, 1]),
            (lambda pid, *_: self.correct(pid, 2), 4, [1, 1, 2]),
            (lambda pid, *_: self.add(pid, 1, 90)["stock"], 3, [1, 1, 1]),
            # A chosen package is taken from exactly, the old missing stock then comes from the others first.
            (lambda pid, early, late: self.consume(pid, 1, inventory_id=late), 1, [1, 0]),
            (lambda pid, early, late: self.consume(pid, 3, inventory_id=early), -1, [0, 0]),
        ):
            pid, early, late = self.leftover(2, (3, 5), (1, 50))
            with self.subTest(stock=stock, left=left):
                self.assertEqual(self.stock(pid), 2)
                self.assertEqual((booking(pid, early, late), self.stock(pid)), (stock, stock))
                self.assertEqual(sorted(self.entries(pid).values()), sorted(q for q in left if q))
                self.assertEqual(sum(self.missing(pid)), max(0, -stock))

    def test_any_order_of_bookings_adds_up(self):
        rng = random.Random(7)
        for _ in range(12):
            pid, total = self.product()[0], 0
            for _ in range(15):
                quantity, entries = rng.randint(1, 4), self.entries(pid)
                kind = rng.choice(("add", "consume", "choose", "up", "down"))
                if kind == "add": total += quantity; stock = self.add(pid, quantity, rng.choice((None, 3, 30)))["stock"]
                elif kind == "consume": total -= quantity; stock = self.consume(pid, quantity)
                elif kind == "choose" and entries:
                    chosen, there = rng.choice(list(entries.items())); total -= there; stock = self.consume(pid, there, inventory_id=chosen)
                    self.assertEqual(self.entries(pid), {i: q for i, q in entries.items() if i != chosen})
                elif kind == "up": total += quantity; stock = self.correct(pid, quantity)
                else: total -= quantity; stock = self.correct(pid, -quantity)
                self.assertEqual(stock, total)
                self.assertEqual((sum(self.entries(pid).values()), sum(self.missing(pid))), (max(0, total), max(0, -total)))
            with SessionLocal() as db: self.assertEqual(sum(t.quantity_delta for t in db.query(Transaction).filter_by(product_id=pid)), total)


if __name__ == "__main__":
    unittest.main()
