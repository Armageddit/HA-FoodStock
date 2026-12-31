"""Run from backend/foodstock: python -m unittest discover tests

Corrections and missing stock. Uses a temporary SQLite database.
"""
import os
import random
import tempfile
import unittest
from datetime import date, timedelta
from uuid import uuid4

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
from app.models import Inventory, InventoryStatus  # noqa: E402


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
    def correct(self, pid, delta, packages=None):
        """Packages are given as {ID: quantity}."""
        body = {"packages": [{"inventory_id": i, "quantity": q} for i, q in packages.items()]} if packages is not None else {}
        return self.book(f"/products/{pid}/correct", quantity_delta=delta, reason="gezählt", **body)["stock"]
    def consume(self, pid, quantity, **fields): return self.book(f"/products/{pid}/consume", quantity=quantity, **fields)["stock"]
    def stock(self, pid): p = self.http.get(f"/products/{pid}").json(); return p["stock"], p["surplus"]
    def entries(self, pid, status="active"): return {i["id"]: i["quantity"] for i in self.http.get("/inventory", params={"status_filter": status}).json() if i["product_id"] == pid}
    def missing(self, pid): return [quantity for _, quantity in sorted(self.entries(pid, "missing").items())]
    def history(self, pid):
        """Event, package or None for missing stock, change and reason, oldest first."""
        return [(t["Transaction"]["event"], t["Transaction"]["inventory_id"], t["Transaction"]["quantity_delta"], t["Transaction"]["reason"]) for t in reversed(self.http.get("/transactions", params={"limit": 500}).json()) if t["Transaction"]["product_id"] == pid]

    def assert_refused(self, pid, status, message, **body):
        """Refused, and nothing has changed."""
        before = self.stock(pid), self.entries(pid), self.missing(pid), self.history(pid)
        answer = self.http.post(f"/products/{pid}/correct", json={"reason": "gezählt", **body})
        self.assertEqual((answer.status_code, answer.json()), (status, {"detail": message}))
        self.assertEqual((self.stock(pid), self.entries(pid), self.missing(pid), self.history(pid)), before)

    # Corrections downwards

    def test_the_named_packages_are_gone(self):
        pid, late, early = self.product((3, 50), (2, 5))
        self.assertEqual(self.correct(pid, -2, {late: 2}), 3)
        self.assertEqual((self.entries(pid), self.missing(pid), self.stock(pid)), ({late: 1, early: 2}, [], (3, 0)))
        self.assertEqual(self.correct(pid, -2, {early: 1, late: 1}), 1)
        self.assertEqual((self.entries(pid), self.entries(pid, "consumed")), ({early: 1}, {late: 0}))
        self.assertEqual(self.history(pid), [("added", late, 3, "eingelagert"), ("added", early, 2, "eingelagert"), ("corrected", late, -2, "gezählt"), ("corrected", early, -1, "gezählt"), ("corrected", late, -1, "gezählt")])

    def test_the_history_shows_the_date_of_the_package(self):
        pid, late, early = self.product((3, 50), (2, 5))
        self.correct(pid, -1, {late: 1}); self.consume(pid, 5)
        rows = [(t["Transaction"]["quantity_delta"], t["expiration_date"]) for t in self.http.get("/transactions").json() if t["Transaction"]["product_id"] == pid]
        self.assertEqual(rows, [(-1, None), (-2, day(50)), (-2, day(5)), (-1, day(50)), (2, day(5)), (3, day(50))])

    def test_the_server_asks_instead_of_choosing(self):
        pid, late, early = self.product((3, 50), (2, 5))
        for body in ({}, {"packages": None}, {"packages": []}):
            self.assert_refused(pid, 422, "Bitte auswählen, welche Packungen es nicht mehr gibt: zusammen 2 Stück", quantity_delta=-2, **body)
        # Two entries with the same date are different packages as well, for example at different places.
        twins, *_ = self.product((1, 5), (1, 5))
        self.assert_refused(twins, 422, "Bitte auswählen, welche Packungen es nicht mehr gibt: zusammen 1 Stück", quantity_delta=-1)

    def test_clear_cases_need_no_choice(self):
        single, package = self.product((5, 5))
        self.assertEqual((self.correct(single, -2), self.entries(single)), (3, {package: 3}))
        everything, *_ = self.product((3, 50), (2, 5))
        self.assertEqual((self.correct(everything, -5), self.entries(everything), self.missing(everything)), (0, {}, []))
        nothing, = self.product()
        self.assertEqual((self.correct(nothing, -2), self.missing(nothing)), (-2, [2]))

    def test_only_what_exceeds_the_packages_is_missing(self):
        pid, first, second = self.product((2, 5), (1, 50), minimum_stock=1)
        self.assertEqual(self.correct(pid, -5, {first: 2, second: 1}), -2)
        self.assertEqual((self.entries(pid), self.missing(pid)), ({}, [2]))
        self.assertEqual(next(i["quantity"] for i in self.http.get("/shopping-list").json() if i["product_id"] == pid), 3)
        self.assertEqual([delta for _, _, delta, _ in self.history(pid)], [2, 1, -2, -1, -2])

    def test_unsuitable_packages_are_refused(self):
        pid, late, early, used = self.product((3, 50), (2, 5), (1, 1)); self.consume(pid, 1)
        _, foreign = self.product((4, 5))
        def packages(*parts): return [{"inventory_id": i, "quantity": q} for i, q in parts]
        for delta, chosen, status, message in (
            (-1, packages((foreign, 1)), 404, "Diese Packung gehört nicht zu diesem Produkt"),
            (-2, packages((early, 1), (999999, 1)), 404, "Diese Packung gehört nicht zu diesem Produkt"),
            (-1, packages((used, 1)), 409, "Diese Packung ist nicht mehr im Bestand"),
            (-3, packages((early, 3)), 409, "In dieser Packung ist nicht genug: 2 Stück vorhanden, 3 angefordert"),
            (-3, packages((early, 1), (late, 1)), 422, "Die gewählten Packungen ergeben zusammen 2 Stück, es müssen 3 Stück sein"),
            (-1, packages((early, 1), (late, 1)), 422, "Die gewählten Packungen ergeben zusammen 2 Stück, es müssen 1 Stück sein"),
            (2, packages((early, 1)), 422, "Die gewählten Packungen ergeben zusammen 1 Stück, es müssen 0 Stück sein"),
            (0, packages((early, 1)), 422, "Korrektur darf nicht 0 sein"),
            (-2, packages((early, 1), (early, 1)), 422, "Packungsauswahl enthält eine Packung doppelt"),
            (-1, packages((early, 0), (late, 1)), 422, "Menge muss mindestens 1 sein"),
            (-1, [{"quantity": 1}], 422, "Packung fehlt"), (-1, [7], 422, "Packungsauswahl ist ungültig"), (-1, 7, 422, "Packungsauswahl ist ungültig"),
        ):
            with self.subTest(message, delta=delta): self.assert_refused(pid, status, message, quantity_delta=delta, packages=chosen)

    def test_a_repeated_correction_is_booked_once(self):
        pid, late, early = self.product((3, 50), (2, 5)); body = {"quantity_delta": -3, "reason": "gezählt", "packages": [{"inventory_id": early, "quantity": 2}, {"inventory_id": late, "quantity": 1}], "client_operation_id": str(uuid4())}
        self.assertEqual(self.book(f"/products/{pid}/correct", **body), {"status": "corrected", "stock": 2})
        # The packages would not be sufficient a second time, but the correction is known already.
        self.assertEqual(self.book(f"/products/{pid}/correct", **body), {"status": "already_applied", "stock": 2})
        self.assertEqual(self.entries(pid), {late: 2})
        # Without any package, only missing stock changes.
        pid, = self.product(); self.consume(pid, 3); body = {"quantity_delta": 1, "reason": "gezählt", "client_operation_id": str(uuid4())}
        self.assertEqual([self.book(f"/products/{pid}/correct", **body) for _ in range(2)], [{"status": "corrected", "stock": -2}, {"status": "already_applied", "stock": -2}])

    # Missing stock

    def test_a_new_package_is_always_listed_completely(self):
        pid, = self.product(minimum_stock=2)
        self.consume(pid, 2); self.consume(pid, 1)
        self.assertEqual((self.missing(pid), self.stock(pid)), ([2, 1], (-3, 0)))
        first = self.add(pid, 1, 5)
        self.assertEqual((first["stock"], self.stock(pid), self.entries(pid), self.missing(pid)), (1, (1, 0), {first["inventory_id"]: 1}, []))
        self.assertIn(pid, [i["product_id"] for i in self.http.get("/expiring").json()])
        self.assertEqual([(event, delta, reason) for event, _, delta, reason in self.history(pid)[2:]], [("corrected", 2, "Fehlmenge beim Einlagern ausgebucht"), ("corrected", 1, "Fehlmenge beim Einlagern ausgebucht"), ("added", 1, "eingelagert")])
        self.assertEqual(self.add(pid, 5, 50)["stock"], 6)

    def test_missing_stock_can_be_taken_from_the_new_package(self):
        for missing, quantity, stock, left, shopping in ((2, 6, 4, 4, None), (8, 6, -2, None, 6), (6, 6, 0, None, 4), (1, 2, 1, 1, 3)):
            with self.subTest(missing=missing, quantity=quantity):
                pid, = self.product(minimum_stock=4)
                for _ in range(missing): self.consume(pid, 1)
                self.http.patch(f"/shopping-list/{pid}", json={"status": "purchased"})
                body = {"product_id": pid, "quantity": quantity, "expiration_date": day(5), "settle_missing": True, "client_operation_id": str(uuid4())}
                new = self.book("/inventory", **body)
                self.assertEqual((new["status"], new["stock"], self.stock(pid)), ("created", stock, (stock, 0)))
                self.assertEqual(self.book("/inventory", **body), {"status": "already_applied", "stock": stock})
                package = new["inventory_id"]; used = min(missing, quantity)
                self.assertEqual((self.entries(pid), sum(self.missing(pid))), ({package: left} if left else {}, max(0, -stock)))
                self.assertEqual(self.entries(pid, "consumed"), {} if left else {package: 0})
                self.assertEqual(next(((i["quantity"], i["status"]) for i in self.http.get("/shopping-list").json() if i["product_id"] == pid), None), shopping and (shopping, "on_list"))
                history = self.history(pid)[missing:]
                self.assertEqual(history[:2], [("added", package, quantity, "eingelagert"), ("corrected", package, -used, "schon vor dem Einlagern entnommen")])
                self.assertEqual({(event, delta, reason) for event, _, delta, reason in history[2:]}, {("corrected", 1, "Fehlmenge mit der neuen Packung verrechnet")})
                self.assertEqual((len(history), sum(delta for _, _, delta, _ in self.history(pid))), (2 + used, stock))
                dates = [t["expiration_date"] for t in self.http.get("/transactions").json() if t["Transaction"]["inventory_id"] == package]
                self.assertEqual(dates, [day(5)] * 2)

    def test_settling_has_no_effect_without_missing_stock_or_next_to_packages(self):
        pid, = self.product()
        first = self.book("/inventory", product_id=pid, quantity=3, settle_missing=True)
        second = self.book("/inventory", product_id=pid, quantity=2, settle_missing=True)
        self.assertEqual((second["stock"], self.entries(pid), len(self.history(pid))), (5, {first["inventory_id"]: 3, second["inventory_id"]: 2}, 2))
        for missing, before in ((2, (2, 2)), (9, (-5, 4))):
            pid, early, late = self.leftover(missing, (3, 5), (1, 50))
            self.assertEqual(self.stock(pid), before)
            new = self.book("/inventory", product_id=pid, quantity=6, settle_missing=True)
            self.assertEqual((new["stock"], self.entries(pid), self.missing(pid)), (before[0] + 6, {early: 3, late: 1, new["inventory_id"]: 6}, [missing]))

    def test_a_correction_upwards_settles_missing_stock(self):
        pid, = self.product()
        self.consume(pid, 2)
        self.assertEqual((self.correct(pid, 1), self.missing(pid), self.entries(pid)), (-1, [1], {}))
        self.assertEqual((self.correct(pid, 3), self.missing(pid), list(self.entries(pid).values())), (2, [], [2]))
        self.assertEqual([(delta, reason) for _, _, delta, reason in self.history(pid)[1:]], [(1, "gezählt, Fehlmenge ausgeglichen"), (2, "gezählt"), (1, "gezählt, Fehlmenge ausgeglichen")])

    # Data from before 1.0.4

    def leftover(self, quantity, *packages):
        """What version 1.0.3 left behind: packages together with missing stock."""
        pid, *ids = self.product(*packages)
        with SessionLocal() as db:
            db.add(Inventory(product_id=pid, quantity=quantity, status=InventoryStatus.MISSING, added_by=1)); db.commit()
        return pid, *ids

    def test_the_update_changes_nothing_by_itself(self):
        pid, early, late = self.leftover(2, (3, 5), (1, 50))
        # PostgreSQL may return products with the same name in a different order each time.
        def shown(): return self.http.get("/dashboard").json(), *[sorted(self.http.get(path).json(), key=str) for path in ("/products", "/inventory", "/expiring", "/transactions")]
        before = shown()
        startup()
        self.assertEqual(shown(), before)
        self.assertEqual((self.stock(pid), self.entries(pid), self.missing(pid)), ((2, 2), {early: 3, late: 1}, [2]))

    def test_other_bookings_leave_old_missing_stock_alone(self):
        for booking, stock, left, missing in (
            (lambda pid, *_: self.consume(pid, 1), (1, 2), {"early": 2, "late": 1}, [2]),
            (lambda pid, *_: self.consume(pid, 4), (-2, 0), {}, [2]),
            (lambda pid, *_: self.consume(pid, 5), (-3, 0), {}, [2, 1]),
            (lambda pid, early, late: self.consume(pid, 1, inventory_id=late), (1, 2), {"early": 3}, [2]),
            (lambda pid, early, late: self.consume(pid, 3, inventory_id=early), (-1, 1), {"late": 1}, [2]),
            (lambda pid, *_: self.add(pid, 1, 90)["stock"], (3, 2), {"early": 3, "late": 1, "new": 1}, [2]),
        ):
            pid, early, late = self.leftover(2, (3, 5), (1, 50))
            with self.subTest(stock=stock, left=left):
                self.assertEqual((booking(pid, early, late), self.stock(pid)), (stock[0], stock))
                self.assertEqual({{early: "early", late: "late"}.get(i, "new"): q for i, q in self.entries(pid).items()}, left)
                self.assertEqual(self.missing(pid), missing)
                self.assertEqual(sum(delta for _, _, delta, _ in self.history(pid)) - 2, stock[0])

    def test_a_correction_resolves_old_missing_stock(self):
        for counted, chosen, left in (
            (2, {"early": 2}, {"early": 1, "late": 1}), (2, {"early": 1, "late": 1}, {"early": 2}),  # The total was right.
            (1, {"early": 3}, {"late": 1}), (0, None, {}), (3, {"late": 1}, {"early": 3}), (4, None, {"early": 3, "late": 1}), (6, None, {"early": 3, "late": 1, "new": 2}),
        ):
            pid, early, late = self.leftover(2, (3, 5), (1, 50)); ids = {"early": early, "late": late}
            with self.subTest(counted=counted, chosen=chosen):
                if chosen: self.assert_refused(pid, 422, f"Bitte auswählen, welche Packungen es nicht mehr gibt: zusammen {4 - counted} Stück", quantity_delta=counted - 2)
                self.assertEqual(self.correct(pid, counted - 2, chosen and {ids[name]: q for name, q in chosen.items()}), counted)
                self.assertEqual((self.stock(pid), {{early: "early", late: "late"}.get(i, "new"): q for i, q in self.entries(pid).items()}, self.missing(pid)), ((counted, 0), left, []))
                self.assertEqual(sum(delta for _, _, delta, _ in self.history(pid)) - 2, counted)

    def test_the_history_explains_a_correction_without_a_new_total(self):
        pid, early, late = self.leftover(2, (3, 5), (1, 50))
        self.assertEqual(self.correct(pid, 0, {early: 2}), 2)
        self.assertEqual([(delta, reason) for _, _, delta, reason in self.history(pid)[2:]], [(-2, "gezählt"), (2, "gezählt, Fehlmenge ausgeglichen")])
        self.assert_refused(pid, 422, "Korrektur darf nicht 0 sein", quantity_delta=0)

    # Everything together

    def test_any_order_of_bookings_adds_up(self):
        rng = random.Random(7)
        for _ in range(12):
            pid, total = self.product()[0], 0
            for _ in range(15):
                quantity, entries = rng.randint(1, 4), self.entries(pid)
                kind = rng.choice(("add", "consume", "choose", "up", "down")); expected = None
                if kind == "add":
                    new = self.add(pid, quantity, rng.choice((None, 3, 30))); total = max(0, total) + quantity; stock = new["stock"]; expected = entries | {new["inventory_id"]: quantity}
                elif kind == "consume": total -= quantity; stock = self.consume(pid, quantity)
                elif kind == "choose" and entries:
                    chosen, there = rng.choice(list(entries.items())); total -= there; stock = self.consume(pid, there, inventory_id=chosen); expected = {i: q for i, q in entries.items() if i != chosen}
                elif kind == "up": total += quantity; stock = self.correct(pid, quantity)
                else:
                    # Name the packages in any order, like a user would.
                    chosen, left = {}, min(quantity, sum(entries.values()))
                    for i in rng.sample(list(entries), len(entries)):
                        if left: chosen[i] = min(left, entries[i]); left -= chosen[i]
                    total -= quantity; stock = self.correct(pid, -quantity, chosen); expected = {i: q - chosen.get(i, 0) for i, q in entries.items() if q > chosen.get(i, 0)}
                self.assertEqual((stock, self.stock(pid)), (total, (total, 0)))
                self.assertEqual((sum(self.entries(pid).values()), sum(self.missing(pid))), (max(0, total), max(0, -total)))
                if expected is not None: self.assertEqual(self.entries(pid), expected)
            self.assertEqual(sum(delta for _, _, delta, _ in self.history(pid)), total)


if __name__ == "__main__":
    unittest.main()
