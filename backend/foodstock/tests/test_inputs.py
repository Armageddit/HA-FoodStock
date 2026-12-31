"""Run from backend/foodstock: python -m unittest discover tests

Uses a temporary SQLite database. It stores values that PostgreSQL refuses, the checks must not depend on it.
"""
import os
import tempfile
import unittest
from unittest.mock import patch

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy.exc import DataError  # noqa: E402

from app.database import SessionLocal  # noqa: E402
from app.main import app  # noqa: E402
from app.models import Product  # noqa: E402

NO_LOCATION = "Den gewählten Lagerort gibt es nicht"
NUL = "enthält ein ungültiges Zeichen"
JSON = {"Content-Type": "application/json"}


class Inputs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = "Bearer " + cls.http.post("/auth/token", data={"username": "tester", "password": "only-for-tests"}).json()["access_token"]
        cls.location = cls.http.post("/storage-locations", json={"name": "Eingabenregal"}).json()["id"]

    @classmethod
    def tearDownClass(cls):
        cls._context.__exit__(None, None, None)

    def product(self, **fields):
        response = self.http.post("/products", json={"name": "Eingabe", **fields})
        self.assertEqual(response.status_code, 201, response.text)
        return response.json()

    def assert_refused(self, method, path, message, **request):
        with self.subTest(f"{method} {path} {request}"):
            answer = self.http.request(method, path, **request)
            self.assertEqual((answer.status_code, answer.json()), (422, {"detail": message}))

    def test_unknown_locations_are_refused(self):
        pid = self.product(default_storage_location_id=self.location)["id"]
        self.assert_refused("POST", "/products", NO_LOCATION, json={"name": "x", "default_storage_location_id": 9999})
        self.assert_refused("PATCH", f"/products/{pid}", NO_LOCATION, json={"name": "x", "default_storage_location_id": 9999})
        self.assert_refused("POST", "/inventory", NO_LOCATION, json={"product_id": pid, "storage_location_id": 9999})
        self.assert_refused("POST", "/storage-locations", NO_LOCATION, json={"name": "x", "parent_id": 9999})
        self.assert_refused("PATCH", f"/storage-locations/{self.location}", NO_LOCATION, json={"parent_id": 9999})
        self.assertEqual(self.http.get(f"/products/{pid}").json()["name"], "Eingabe")
        # A removed location must not prevent changing the products that still use it.
        self.http.patch(f"/storage-locations/{self.location}", json={"active": False})
        self.addCleanup(self.http.patch, f"/storage-locations/{self.location}", json={"active": True})
        self.assertEqual(self.http.patch(f"/products/{pid}", json={"name": "Neu", "default_storage_location_id": self.location}).status_code, 200)

    def test_stock_targets_have_an_upper_limit(self):
        self.assertEqual(self.product(minimum_stock=100_000, ideal_stock=100_000)["ideal_stock"], 100_000)
        self.assert_refused("POST", "/products", "Sollbestand darf höchstens 100000 sein", json={"name": "x", "minimum_stock": 40084004})
        self.assert_refused("POST", "/products", "Idealbestand darf höchstens 100000 sein", json={"name": "x", "ideal_stock": 4008400401621})

    def test_values_of_older_versions_stay_readable(self):
        pid = self.product()["id"]
        with SessionLocal() as db:
            old = db.get(Product, pid); old.minimum_stock, old.ideal_stock, old.barcode = 2_000_000_000, 2_100_000_000, ""; db.commit()
        for answer in (self.http.get(f"/products/{pid}").json(), next(p for p in self.http.get("/products").json() if p["id"] == pid)):
            self.assertEqual((answer["minimum_stock"], answer["ideal_stock"], answer["barcode"]), (2_000_000_000, 2_100_000_000, ""))
        changed = self.http.patch(f"/products/{pid}", json={"name": "Neu", "barcode": "", "minimum_stock": 2, "ideal_stock": None}).json()
        self.assertEqual((changed["minimum_stock"], changed["ideal_stock"], changed["barcode"]), (2, None, None))

    def test_an_empty_barcode_means_none(self):
        for barcode in ("", "", "  ", None): self.assertIsNone(self.product(barcode=barcode)["barcode"])
        pid = self.product(barcode="\x1d0104008400401621")["id"]  # Control characters of real codes are kept.
        self.assertEqual(self.http.get(f"/products/{pid}").json()["barcode"], "\x1d0104008400401621")
        self.assertIsNone(self.http.patch(f"/products/{pid}", json={"name": "x", "barcode": ""}).json()["barcode"])

    def test_required_values_cannot_be_emptied_with_null(self):
        pid = self.product()["id"]
        self.assert_refused("PATCH", f"/products/{pid}", "Aktiv ist ungültig", json={"name": "x", "active": None})
        self.assert_refused("PATCH", f"/storage-locations/{self.location}", "Aktiv ist ungültig", json={"active": None})
        self.assert_refused("PATCH", f"/storage-locations/{self.location}", "Name ist ungültig", json={"name": None})
        self.assertEqual(self.http.patch(f"/storage-locations/{self.location}", json={"parent_id": None}).status_code, 200)

    def test_nul_characters_are_refused(self):
        pid = self.product()["id"]
        for field, name in (("name", "Name"), ("barcode", "Barcode"), ("manufacturer", "Marke"), ("category", "Kategorie"), ("unit", "Einheit")):
            self.assert_refused("POST", "/products", f"{name} {NUL}", json={"name": "x", field: "a\0b"})
            self.assert_refused("PATCH", f"/products/{pid}", f"{name} {NUL}", json={"name": "x", field: "a\0b"})
        self.assert_refused("POST", "/storage-locations", f"Name {NUL}", json={"name": "a\0b"})
        self.assert_refused("PATCH", f"/storage-locations/{self.location}", f"Name {NUL}", json={"name": "a\0b"})
        self.assert_refused("POST", f"/products/{pid}/consume", f"Grund {NUL}", json={"reason": "a\0b"})
        self.assert_refused("POST", f"/products/{pid}/correct", f"Grund {NUL}", json={"quantity_delta": 1, "reason": "a\0b"})
        self.assert_refused("GET", "/scan/1%002", f"Barcode {NUL}")

    def test_problems_are_answered_with_one_readable_text(self):
        self.assert_refused("POST", "/users", "Benutzername ist ungültig, Passwort braucht mindestens 12 Zeichen", json={"username": "a b", "password": "kurz"})
        self.assert_refused("POST", "/inventory", "Produkt fehlt, Menge muss mindestens 1 sein, MHD ist ungültig", json={"quantity": 0, "expiration_date": "31.02.2027"})
        self.assert_refused("POST", "/products", "Name darf höchstens 255 Zeichen haben", json={"name": "x" * 256})
        self.assert_refused("POST", "/products", "Die Anfrage ist nicht lesbar", content=b"{", headers=JSON)
        self.assert_refused("POST", "/products", "Name ist ungültig", content=b'{"name": "\\ud800"}', headers=JSON)
        self.assert_refused("POST", "/products", "Anfrage fehlt")
        self.assert_refused("GET", "/products/abc", "Produkt ist ungültig")

    def test_what_only_the_database_refuses_is_no_server_error(self):
        problem = DataError("SELECT secret", {}, ValueError("secret"))
        with patch("app.main.ensure_product", side_effect=problem), self.assertLogs("uvicorn.error") as logs:
            self.assert_refused("GET", "/products/99999999999", "Die Eingabe enthält ein Zeichen oder eine Zahl, die sich nicht speichern lässt")
        self.assertNotIn("secret", "".join(logs.output))


if __name__ == "__main__":
    unittest.main()
