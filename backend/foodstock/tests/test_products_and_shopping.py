"""Run from backend/foodstock: python -m unittest discover tests

Uses a temporary SQLite database and never contacts Open Food Facts.
"""
import os
import tempfile
import unittest
from datetime import date
from unittest.mock import AsyncMock, patch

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

NUTELLA = {"barcode": "3017620422003", "name": "Nutella", "manufacturer": "Ferrero", "category": "Spreads", "remote_image_url": None}


class ProductsAndShopping(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        token = cls.http.post("/auth/token", data={"username": "tester", "password": "only-for-tests"}).json()["access_token"]
        cls.http.headers["Authorization"] = f"Bearer {token}"

    @classmethod
    def tearDownClass(cls):
        cls._context.__exit__(None, None, None)

    def product(self, name, **fields):
        response = self.http.post("/products", json={"name": name, **fields})
        self.assertEqual(response.status_code, 201, response.text)
        return response.json()["id"]

    def patch(self, product_id, **fields):
        return self.http.patch(f"/products/{product_id}", json=fields)

    def shopping(self, product_id):
        return next(((i["quantity"], i["status"]) for i in self.http.get("/shopping-list").json() if i["product_id"] == product_id), None)

    def add(self, product_id, quantity):
        self.assertEqual(self.http.post("/inventory", json={"product_id": product_id, "quantity": quantity}).status_code, 201)

    def consume(self, product_id, quantity):
        self.assertEqual(self.http.post(f"/products/{product_id}/consume", json={"quantity": quantity, "reason": "test"}).status_code, 200)

    def test_minimum_stock_reaches_shopping_list_immediately(self):
        created = self.product("Milch", minimum_stock=2)
        self.assertEqual(self.shopping(created), (2, "on_list"))
        changed = self.product("Reis")
        self.assertIsNone(self.shopping(changed))
        self.assertEqual(self.patch(changed, name="Reis", minimum_stock=1, ideal_stock=4).status_code, 200)
        self.assertEqual(self.shopping(changed), (4, "on_list"))
        self.patch(changed, name="Reis", minimum_stock=0, ideal_stock=None)
        self.assertIsNone(self.shopping(changed))

    def test_lists_contain_the_brand(self):
        pid = self.product("Cold Tea", manufacturer="Messmer", minimum_stock=5)
        self.assertEqual(self.http.post("/inventory", json={"product_id": pid, "quantity": 1, "expiration_date": date.today().isoformat()}).status_code, 201)
        for path in ("/inventory", "/expiring"):
            entry = next(i for i in self.http.get(path).json() if i["product_id"] == pid)
            self.assertEqual((entry["product_name"], entry["manufacturer"], entry["unit"], entry["quantity"]), ("Cold Tea", "Messmer", "Stück", 1))
        item = next(i for i in self.http.get("/shopping-list").json() if i["product_id"] == pid)
        self.assertEqual((item["name"], item["manufacturer"], item["quantity"]), ("Cold Tea", "Messmer", 4))

    def test_purchased_item_returns_after_the_next_shortage(self):
        pid = self.product("Nudeln", minimum_stock=2)
        self.http.patch(f"/shopping-list/{pid}", json={"status": "purchased"})
        self.add(pid, 2)
        self.assertIsNone(self.shopping(pid))
        self.consume(pid, 1)
        self.assertEqual(self.shopping(pid), (1, "on_list"))

    def test_patch_rejects_a_barcode_of_another_product(self):
        self.product("A", barcode="11111111")
        other = self.product("B", barcode="22222222")
        self.assertEqual(self.patch(other, name="B", barcode="11111111").status_code, 409)
        self.assertEqual(self.patch(other, name="B neu", barcode="22222222").status_code, 200)

    def test_external_data_never_changes_the_product(self):
        pid = self.product("Meine Creme", barcode="3017620422003")
        with patch("app.main.open_food_facts", AsyncMock(return_value=NUTELLA)):
            answer = self.http.get(f"/products/{pid}/external").json()
        self.assertEqual((answer["found"], answer["suggestion"]["name"]), (True, "Nutella"))
        self.assertEqual(self.http.get(f"/products/{pid}").json()["name"], "Meine Creme")
        with patch("app.main.open_food_facts", AsyncMock(return_value=None)):
            self.assertEqual(self.http.get(f"/products/{pid}/external").json(), {"found": False, "source": None, "suggestion": None})
        with patch("app.main.open_food_facts", AsyncMock(side_effect=httpx.ConnectError("offline"))):
            self.assertEqual(self.http.get(f"/products/{pid}/external").status_code, 502)
        self.assertEqual(self.http.get(f"/products/{self.product('Ohne Code')}/external").status_code, 422)

    def test_scan_keeps_its_answer_format(self):
        with patch("app.main.open_food_facts", AsyncMock(return_value=NUTELLA)):
            self.assertEqual(self.http.get("/scan/999").json(), {"found": False, "source": "openfoodfacts", "suggestion": NUTELLA})
        with patch("app.main.open_food_facts", AsyncMock(side_effect=httpx.ConnectError("offline"))):
            self.assertEqual(self.http.get("/scan/999").json(), {"found": False, "source": None, "suggestion": None})


if __name__ == "__main__":
    unittest.main()
