"""Run from backend/foodstock: python -m unittest discover tests

How many pieces a package has: read from texts, and remembered when storing.
"""
import os
import tempfile
import unittest
from time import monotonic
from unittest.mock import AsyncMock, patch
from uuid import uuid4

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

import httpx  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402
from app.rules import pieces  # noqa: E402


class Pieces(unittest.TestCase):
    def test_clear_numbers(self):
        for text, expected in {
            "10 Stück": 10, "10 Stk.": 10, "12 pcs": 12, "10 Bio-Eier": 10, "Eier 10er": 10, "Eier (10er), Bodenhaltung": 10, "6er-Pack": 6, "6er Kasten Bier": 6, "6 Flaschen": 6,
            "6 x 1,5 l": 6, "6x1.5L": 6, "4 × 125 g (500 g)": 4, "Cola 24 x 0,33l Dosen": 24, "4 x 6 x 0,33 l": 24, "2 x 10 Stück": 20, "2x10 Stück": 20, "1 x 10 Stück": 10, "1000 Stück": 1000,
            "10 St.": 10, "10 St": 10, "10 St., Größe M": 10, "6 x 10 St.": 60, "10er Eier": 10, "10 frische Eier": 10, "10 Bio Eier Größe M": 10, "10 Freilandeier": 10,
        }.items():
            with self.subTest(text): self.assertEqual(pieces(text), expected)

    def test_everything_else_is_no_suggestion(self):
        for text in ("500 g", "1,5 l", "10", "1 Stück", "1 x 500 g", "1001 Stück", "2026er Riesling", "80er Jahre Pizza", "3.5 x 2", "20 Beutel", "10 Stückchen", "12 Eier, 10 Stück", "Type 405", "10 x", "", None,
                     "Toastscheiben 10 x 10 cm", "Backpapier 38 x 42 cm", "Folie 20 x 30m", "3 Frischeier-Nudeln 500 g", "Nudeln 7-Eier", "Vitamin B12 x 60", "500 g Eier", "10 Stollen",
                     "Karton 30 x 20 x 10 cm", "2 x 10 x 5 cm", "500 Gramm Eier", "7 Tage Eier", "5 St. Galler Bratwurst"):
            with self.subTest(text): self.assertIsNone(pieces(text))

    def test_very_long_texts_take_no_time(self):
        for text in ("1x" * 50_000 + "Z", "a1" * 50_000, "1-" * 50_000, "9999x" * 50_000, "1 " * 50_000, "1" + "a" * 50_000, "1" + "-a" * 50_000):
            with self.subTest(text[:10]):
                start = monotonic(); pieces(text); self.assertLess(monotonic() - start, 0.5)

    def test_the_first_text_with_a_number_counts(self):
        self.assertEqual((pieces("500 g", "Eier 10 Stück"), pieces(None, "6 x 1 l"), pieces("4 x 125 g", "Joghurt 8 Stück")), (10, 6, 4))


class Storing(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = cls.login("tester")
        cls.http.post("/users", json={"username": "esser", "password": "only-for-tests"})
        cls.other = {"headers": {"Authorization": cls.login("esser")}}

    @classmethod
    def tearDownClass(cls): cls._context.__exit__(None, None, None)
    @classmethod
    def login(cls, name): return "Bearer " + cls.http.post("/auth/token", data={"username": name, "password": "only-for-tests"}).json()["access_token"]

    def product(self, **fields): return self.http.post("/products", json={"name": "Eier", **fields}).json()["id"]
    def store(self, product, status=201, who=None, **fields):
        answer = self.http.post("/inventory", json={"product_id": product, **fields}, **(who or {})); self.assertEqual(answer.status_code, status, answer.text); return answer.json()
    def state(self, product): p = self.http.get(f"/products/{product}").json(); return p["stock"], p["package_size"]

    def test_the_size_is_remembered_and_changes_no_quantity(self):
        eggs = self.product()
        self.store(eggs, quantity=10, package_size=10); self.assertEqual(self.state(eggs), (10, 10))
        self.store(eggs, quantity=7); self.assertEqual(self.state(eggs), (17, 10))
        self.store(eggs, who=self.other, quantity=12, package_size=6); self.assertEqual(self.state(eggs), (29, 6))
        self.store(eggs, quantity=1, package_size=1); self.assertEqual(self.state(eggs), (30, 1))

    def test_a_refused_or_repeated_booking_changes_nothing(self):
        eggs, number = self.product(), str(uuid4())
        for size in (0, 1001, "viele"): self.store(eggs, status=422, quantity=5, package_size=size)
        self.store(eggs, status=422, quantity=5, package_size=5, storage_location_id=999999)
        self.assertEqual(self.state(eggs), (0, 1))
        self.store(eggs, quantity=10, package_size=10, client_operation_id=number)
        self.assertEqual(self.store(eggs, quantity=10, package_size=4, client_operation_id=number)["status"], "already_applied")
        self.assertEqual(self.state(eggs), (10, 10))

    def test_with_missing_stock(self):
        eggs = self.product(); self.http.post(f"/products/{eggs}/consume", json={"quantity": 3})
        self.store(eggs, quantity=10, package_size=10, settle_missing=True); self.assertEqual(self.state(eggs), (7, 10))

    def test_hint_from_the_name_of_a_known_product(self):
        for number, name, size, expected in (("4000001", "Eier 10 Stück", 1, 10), ("4000002", "Eier 10 Stück", 6, None), ("4000003", "Milch", 1, None)):
            self.product(barcode=number, name=name, package_size=size)
            answer = self.http.get(f"/scan/{number}").json()
            self.assertEqual((answer["product"]["package_size"], answer["package_size_hint"]), (size, expected))

    def test_suggestion_from_open_food_facts(self):
        product = self.product(barcode="4000009")
        for data, expected in [({"quantity": "10 Stück"}, 10), ({"quantity": "500 g", "product_name": "Wasser 6 x 1,5 l"}, 6), ({"quantity": 10}, None), ({"quantity": None}, None), ({}, None)]:
            answer = httpx.Response(200, json={"status": 1, "product": {"product_name": "Artikel", **data}})
            with self.subTest(data), patch("app.main.httpx.AsyncClient.get", AsyncMock(return_value=answer)) as get:
                for path in ("/scan/4000008", f"/products/{product}/external"): self.assertEqual(self.http.get(path).json()["suggestion"]["package_size"], expected)
                self.assertIn("quantity", get.call_args.kwargs["params"]["fields"].split(","))


if __name__ == "__main__":
    unittest.main()
