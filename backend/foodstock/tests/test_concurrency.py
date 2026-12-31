"""Requests at the same time. SQLite has no row locks, so most of these tests need PostgreSQL and are skipped without it.

With an empty PostgreSQL database, all tests of this folder run on it, because this file is loaded first:
FOODSTOCK_TEST_POSTGRES=postgresql+psycopg://user:password@host/empty_database python -m unittest discover tests
"""
import os
import tempfile
import unittest
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=os.getenv("FOODSTOCK_TEST_POSTGRES") or f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

from fastapi.testclient import TestClient  # noqa: E402

from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

ROUNDS = 15


@unittest.skipUnless(engine.dialect.name == "postgresql", "needs FOODSTOCK_TEST_POSTGRES")
class AtTheSameTime(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app, raise_server_exceptions=False)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = "Bearer " + cls.http.post("/auth/token", data={"username": "tester", "password": "only-for-tests"}).json()["access_token"]
        cls.workers = ThreadPoolExecutor(6)
        cls.numbers = iter(range(80000000, 80010000))

    @classmethod
    def tearDownClass(cls):
        cls.workers.shutdown(); cls._context.__exit__(None, None, None)

    def product(self, **fields): return self.http.post("/products", json={"name": "Gleichzeitig", **fields}).json()["id"]
    def add(self, product_id, quantity=1, **fields): return self.http.post("/inventory", json={"product_id": product_id, "quantity": quantity, **fields}).json()["inventory_id"]
    def stock(self, product_id): return self.http.get(f"/products/{product_id}").json()["stock"]
    def shopping(self, product_id): return next((i["quantity"] for i in self.http.get("/shopping-list").json() if i["product_id"] == product_id), None)

    def together(self, *requests):
        """Send all requests at once. Returns how often each status occurred."""
        answers = self.workers.map(lambda request: self.http.request(request[0], request[1], json=request[2]), requests)
        return Counter(f"{a.status_code} {a.json().get('status', '') if a.status_code < 300 else ''}".strip() for a in answers)

    def test_the_same_operation_is_booked_once(self):
        total = Counter()
        for _ in range(ROUNDS):
            p = self.product(minimum_stock=9); entry = self.add(p, 4)
            for path, body, expected in (
                ("/inventory", {"product_id": p, "quantity": 2}, 6),
                (f"/products/{p}/consume", {"quantity": 1}, 5),
                (f"/products/{p}/consume", {"quantity": 3, "inventory_id": entry}, 2),
                (f"/products/{p}/consume", {"quantity": 4}, -2),
                (f"/products/{p}/correct", {"quantity_delta": 3, "reason": "gezählt"}, 1),
                (f"/products/{p}/correct", {"quantity_delta": -2, "reason": "gezählt"}, -1),
            ):
                body["client_operation_id"] = str(uuid4())
                total += self.together(*[("POST", path, body)] * 4)
                self.assertEqual((self.stock(p), self.shopping(p)), (expected, 9 - expected), (path, body))
        self.assertEqual(total, {"201 created": ROUNDS, "201 already_applied": 3 * ROUNDS, "200 consumed": 3 * ROUNDS, "200 corrected": 2 * ROUNDS, "200 already_applied": 15 * ROUNDS})

    def test_one_operation_number_for_different_products_is_booked_once(self):
        total = Counter()
        for _ in range(ROUNDS):
            products = [self.product() for _ in range(4)]; operation = str(uuid4())
            total += self.together(*[("POST", "/inventory", {"product_id": p, "client_operation_id": operation}) for p in products])
            self.assertEqual(sum(self.stock(p) for p in products), 1)
        self.assertEqual(total, {"201 created": ROUNDS, "201 already_applied": 3 * ROUNDS})

    def test_different_bookings_of_one_product_add_up(self):
        total = Counter()
        for _ in range(ROUNDS):
            p = self.product(minimum_stock=22); entries = [self.add(p, 4) for _ in range(2)]
            total += self.together(
                ("POST", "/inventory", {"product_id": p, "quantity": 5}), ("POST", "/inventory", {"product_id": p, "quantity": 1}),
                *[("POST", f"/products/{p}/consume", {"quantity": 1, "inventory_id": entry}) for entry in entries],
                ("POST", f"/products/{p}/consume", {"quantity": 2}), ("POST", f"/products/{p}/correct", {"quantity_delta": -1, "reason": "gezählt"}),
            )
            self.assertEqual((self.stock(p), self.shopping(p)), (9, 13))
        self.assertEqual(total, {"201 created": 2 * ROUNDS, "200 consumed": 3 * ROUNDS, "200 corrected": ROUNDS})

    def test_first_bookings_of_an_empty_product(self):
        for _ in range(ROUNDS):
            p = self.product()
            self.http.patch(f"/products/{p}", json={"name": "x", "minimum_stock": 4})
            self.assertEqual(self.together(*[("POST", "/inventory", {"product_id": p})] * 4), {"201 created": 4})
            self.assertEqual((self.stock(p), self.shopping(p)), (4, None))
            self.assertEqual(self.together(*[("POST", f"/products/{p}/consume", {"quantity": 2})] * 4), {"200 consumed": 4})
            self.assertEqual((self.stock(p), self.shopping(p)), (-4, 8))

    def test_missing_stock_is_settled_once(self):
        for _ in range(ROUNDS):
            p = self.product(); self.http.post(f"/products/{p}/consume", json={"quantity": 5})
            self.together(*[("POST", "/inventory", {"product_id": p, "quantity": 2})] * 4, *[("POST", f"/products/{p}/correct", {"quantity_delta": -1, "reason": "gezählt"})] * 2)
            left = {status: sum(i["quantity"] for i in self.http.get("/inventory", params={"status_filter": status}).json() if i["product_id"] == p) for status in ("active", "missing")}
            self.assertEqual((self.stock(p), left), (1, {"active": 1, "missing": 0}))

    def test_an_exhausted_package_is_refused(self):
        for _ in range(ROUNDS):
            p = self.product(); entry = self.add(p, 3)
            self.assertEqual(self.together(*[("POST", f"/products/{p}/consume", {"quantity": 1, "inventory_id": entry})] * 5), {"200 consumed": 3, "409": 2})
            self.assertEqual(self.stock(p), 0)

    def test_bookings_while_product_and_list_are_changed(self):
        for _ in range(ROUNDS):
            p = self.product(minimum_stock=1)
            total = self.together(
                ("POST", "/inventory", {"product_id": p, "quantity": 2}), ("PATCH", f"/products/{p}", {"name": "x", "minimum_stock": 5}),
                ("PATCH", f"/shopping-list/{p}", {"status": "purchased"}), ("POST", f"/products/{p}/consume", {"quantity": 1}),
            )
            # The entry can be gone already when its status is changed.
            self.assertEqual({status for status in total if status.startswith("5")}, set(), total)
            self.assertEqual((self.stock(p), self.shopping(p)), (1, 4))

    def test_the_same_new_name_or_barcode_is_a_conflict(self):
        for _ in range(ROUNDS):
            number = str(next(self.numbers)); other = self.product()
            self.assertEqual(self.together(*[("POST", "/products", {"name": "x", "barcode": number})] * 3, ("PATCH", f"/products/{other}", {"name": "x", "barcode": number}))["409"], 3)
            self.assertEqual(self.together(*[("POST", "/storage-locations", {"name": number})] * 3), {"201": 1, "409": 2})
            self.assertEqual(self.together(*[("POST", "/users", {"username": f"u{number}", "password": "only-for-tests"})] * 3), {"201": 1, "409": 2})


if __name__ == "__main__":
    unittest.main()
