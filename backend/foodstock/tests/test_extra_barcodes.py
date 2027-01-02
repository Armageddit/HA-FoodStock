"""Run from backend/foodstock: python -m unittest discover tests

Several barcodes for one product, and merging two products into one. Uses a temporary SQLite database.
"""
import os
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta, timezone
from itertools import count
from unittest.mock import AsyncMock, patch
from urllib.parse import quote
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
from sqlalchemy import event, func, inspect, select, text, update  # noqa: E402

from app.database import Base, SessionLocal, engine  # noqa: E402
from app.main import DATA_DIR, app, startup  # noqa: E402
from app.models import Inventory, InventoryStatus, Product, Transaction  # noqa: E402

PNG, JPEG = b"\x89PNG\r\n\x1a\n" + b"png" * 20, b"\xff\xd8\xff\xe0" + b"jpeg" * 20
TAKEN, SETTLED = "schon vor dem Zusammenführen entnommen", "Fehlmenge beim Zusammenführen verrechnet"


def day(days): return (date.today() + timedelta(days=days)).isoformat()


class Case(unittest.TestCase):
    _numbers = count(90000001)

    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = cls.login("tester")
        cls.http.post("/users", json={"username": "trinker", "password": "only-for-tests"})
        cls.member = {"Authorization": cls.login("trinker")}

    @classmethod
    def tearDownClass(cls): cls._context.__exit__(None, None, None)
    @classmethod
    def login(cls, name): return "Bearer " + cls.http.post("/auth/token", data={"username": name, "password": "only-for-tests"}).json()["access_token"]
    @classmethod
    def number(cls): return str(next(cls._numbers))

    def ask(self, method, path, body=None, status=200, **options):
        answer = self.http.request(method, path, json=body, **options); self.assertEqual(answer.status_code, status, answer.text); return answer.json()
    def refused(self, status, message, method, path, body=None, **options): self.assertEqual(self.ask(method, path, body, status, **options), {"detail": message})
    def product(self, name="Wasser", **fields): return self.ask("POST", "/products", {"name": name, **fields}, 201)["id"]
    def add(self, pid, barcode, size=1, status=201, **options): return self.ask("POST", f"/products/{pid}/barcodes", {"barcode": barcode, "package_size": size}, status, **options)
    def get(self, pid): return self.ask("GET", f"/products/{pid}")
    def further(self, pid): return [(b["barcode"], b["package_size"]) for b in self.get(pid)["extra_barcodes"]]


class Barcodes(Case):
    def test_further_barcodes_are_listed_in_the_order_of_adding(self):
        main, six, crate = "9" + self.number(), "5" + self.number(), "1" + self.number()
        pid, other = self.product(barcode=main, package_size=2), self.product()
        self.assertEqual(self.further(pid), [])
        answer = self.add(pid, six, 6); self.assertEqual((answer["id"], answer["barcode"], answer["package_size"], answer["extra_barcodes"]), (pid, main, 2, [{"barcode": six, "package_size": 6}]))
        self.assertEqual(self.ask("POST", f"/products/{pid}/barcodes", {"barcode": crate}, 201, headers=self.member)["extra_barcodes"][1], {"barcode": crate, "package_size": 1})
        listed = {p["id"]: p for p in self.ask("GET", "/products")}
        self.assertEqual((listed[pid], listed[other]["extra_barcodes"]), (self.get(pid), []))
        self.assertEqual(self.further(pid), [(six, 6), (crate, 1)])

    def test_adding_twice_changes_nothing(self):
        main, six = self.number(), self.number(); pid = self.product(barcode=main); self.add(pid, six, 6)
        for barcode in (six, main): self.assertEqual(self.add(pid, barcode, 12, 200), self.get(pid))
        self.assertEqual((self.get(pid)["package_size"], self.further(pid)), (1, [(six, 6)]))

    def test_a_barcode_belongs_to_one_product(self):
        main, six, gone = self.number(), self.number(), self.number()
        pid, other, removed = self.product("Wasser", barcode=main), self.product("Saft"), self.product("Alt"); self.add(pid, six, 6); self.add(removed, gone)
        self.ask("DELETE", f"/products/{removed}")
        for barcode, name in ((main, "Wasser"), (six, "Wasser"), (gone, "Alt")): self.refused(409, f"Der Barcode gehört schon zu „{name}“", "POST", f"/products/{other}/barcodes", {"barcode": barcode})
        for barcode in (main, six, gone):
            self.refused(409, "Barcode existiert bereits", "POST", "/products", {"name": "Neu", "barcode": barcode})
            self.refused(409, "Barcode existiert bereits", "PATCH", f"/products/{other}", {"name": "Saft", "barcode": barcode})
        self.refused(409, "Der Barcode ist schon ein weiterer Barcode dieses Produkts", "PATCH", f"/products/{pid}", {"name": "Wasser", "barcode": six})
        self.assertEqual((self.get(pid)["barcode"], self.get(other)["barcode"], self.further(other)), (main, None, []))
        self.ask("DELETE", f"/products/{pid}/barcodes/{six}"); self.assertEqual(self.ask("PATCH", f"/products/{other}", {"name": "Saft", "barcode": six})["barcode"], six)
        self.add(pid, six, status=409)

    def test_the_main_barcode_can_be_missing(self):
        main, six = self.number(), self.number(); pid = self.product(barcode=main); self.add(pid, six, 6)
        answer = self.ask("PATCH", f"/products/{pid}", {"name": "Wasser", "barcode": None}); self.assertEqual((answer["barcode"], answer["extra_barcodes"]), (None, [{"barcode": six, "package_size": 6}]))
        self.assertEqual(self.ask("GET", f"/scan/{six}")["product"]["id"], pid)
        self.assertEqual(self.add(pid, main)["barcode"], None)

    def test_size_and_removal_are_for_administrators(self):
        main, six = self.number(), "a b?" + self.number(); pid, other = self.product(barcode=main), self.product(); self.add(pid, six, 6); path = f"/products/{pid}/barcodes/{quote(six)}"
        for method, body in (("PATCH", {"package_size": 8}), ("DELETE", None)):
            self.ask(method, path, body, 403, headers=self.member)
            for wrong in (f"/products/{pid}/barcodes/{main}", f"/products/{other}/barcodes/{quote(six)}", f"/products/{pid}/barcodes/{self.number()}"): self.refused(404, "Diesen weiteren Barcode hat das Produkt nicht", method, wrong, body)
            self.refused(404, "Produkt nicht gefunden", method, f"/products/999999/barcodes/{quote(six)}", body)
        self.assertEqual(self.ask("PATCH", path, {"package_size": 8})["extra_barcodes"], [{"barcode": six, "package_size": 8}])
        self.assertEqual(self.get(pid)["package_size"], 1)
        self.assertEqual(self.ask("DELETE", path)["extra_barcodes"], []); self.assertEqual(self.get(pid)["barcode"], main)

    def test_invalid_input(self):
        pid = self.product(); path = f"/products/{pid}/barcodes"
        for body, message in (({}, "Barcode fehlt"), ({"barcode": ""}, "Barcode braucht mindestens 1 Zeichen"), ({"barcode": "  "}, "Barcode ist ungültig"), ({"barcode": "1" * 33}, "Barcode darf höchstens 32 Zeichen haben"), *(({"barcode": barcode}, "Barcode enthält ein ungültiges Zeichen") for barcode in ("1\0", "1\n2", "\r1", "1\t", "01\x1d2", "1\u2028")), ({"barcode": "1/2"}, "Barcode darf keinen Schrägstrich enthalten"), ({"barcode": "."}, "Barcode ist ungültig"), ({"barcode": ".."}, "Barcode ist ungültig"),
                              ({"barcode": "1", "package_size": 0}, "Stück pro Packung muss mindestens 1 sein"), ({"barcode": "1", "package_size": 1001}, "Stück pro Packung darf höchstens 1000 sein")):
            with self.subTest(body): self.refused(422, message, "POST", path, body)
        self.refused(404, "Produkt nicht gefunden", "POST", "/products/999999/barcodes", {"barcode": self.number()})
        self.assertEqual(self.further(pid), [])
        self.assertEqual(self.add(pid, "..1 ä")["extra_barcodes"][0]["barcode"], "..1 ä")

    def test_scanning(self):
        main, six = self.number(), self.number(); pid = self.product("Wasser 6 x 1,5 l", barcode=main); self.add(pid, six, 24)
        def scan(barcode): answer = self.ask("GET", f"/scan/{barcode}"); self.assertEqual((answer["found"], answer["source"], answer["product"]), (True, "local", self.get(pid))); return answer["package_size"], answer["package_size_hint"]
        self.assertEqual((scan(main), scan(six)), ((1, 6), (24, None)))
        self.ask("PATCH", f"/products/{pid}", {"name": "Wasser 6 x 1,5 l", "package_size": 3}); self.ask("PATCH", f"/products/{pid}/barcodes/{six}", {"package_size": 1})
        self.assertEqual((scan(main), scan(six)), ((3, None), (1, None)))

    def test_storing_remembers_the_size_for_the_scanned_barcode(self):
        main, six, foreign = self.number(), self.number(), self.number(); pid, other = self.product(barcode=main), self.product(barcode=foreign); self.add(pid, six)
        sizes, amount = lambda: (self.get(pid)["package_size"], self.further(pid)[0][1]), 0
        for barcode, size, expected in ((six, 6, (1, 6)), (main, 2, (2, 6)), (None, 3, (3, 6)), ("", 4, (4, 6)), (foreign, 9, (4, 6)), ("1" * 500, 9, (4, 6)), ("\0", 9, (4, 6)), (six, None, (4, 6))):
            with self.subTest(barcode):
                self.ask("POST", "/inventory", {"product_id": pid, "quantity": 7, "barcode": barcode, **({"package_size": size} if size else {})}, 201, headers=self.member); amount += 7
                self.assertEqual((sizes(), self.get(pid)["stock"]), (expected, amount))
        self.assertEqual(self.get(other)["package_size"], 1)
        nobarcode = self.product(); self.ask("POST", "/inventory", {"product_id": nobarcode, "barcode": six, "package_size": 5}, 201); self.assertEqual((self.get(nobarcode)["package_size"], sizes()), (1, (4, 6)))

    def test_open_food_facts_is_asked_for_the_main_barcode_first(self):
        main, six, crate = (self.number() for _ in range(3)); pid = self.product(barcode=main); self.add(pid, six, 6); self.add(pid, crate, 24)
        with patch("app.main.open_food_facts", AsyncMock(return_value=None)) as asked:
            self.ask("GET", f"/products/{pid}/external"); self.ask("PATCH", f"/products/{pid}", {"name": "Wasser", "barcode": None})
            self.ask("GET", f"/products/{pid}/external"); self.ask("POST", f"/products/{pid}/image/external", status=404)
        self.assertEqual([call.args[0] for call in asked.call_args_list], [main, six, six])

    def test_the_list_takes_no_query_for_each_product(self):
        def queries():
            seen = []
            def note(*args): seen.append(args[2])
            event.listen(engine, "before_cursor_execute", note)
            try: self.ask("GET", "/products", headers=self.member)
            finally: event.remove(engine, "before_cursor_execute", note)
            return len(seen)
        before = queries()
        for _ in range(20): self.add(self.product(), self.number(), 6)
        self.assertEqual((queries(), before), (4, 4))  # User, products, stock and barcodes.

    def test_start_with_the_database_of_an_older_version(self):
        main, six, both = self.number(), self.number(), self.number(); pid = self.product(barcode=main, minimum_stock=2)
        with engine.begin() as db: db.execute(text("DROP TABLE product_barcodes"))
        startup(); self.assertEqual(self.add(pid, six, 6)["barcode"], main); self.add(pid, both, 12)
        # Back to 1.0.6, which does not know the table: there, the barcode can be given to a new product.
        with engine.begin() as db: db.execute(text("INSERT INTO products (barcode, name, unit, minimum_stock, active) VALUES (:barcode, 'Neu in 1.0.6', 'Stück', 0, true)"), {"barcode": both})
        with self.assertLogs(level="WARNING") as logs: startup()
        self.assertEqual(len(logs.output), 1)
        self.assertEqual((self.further(pid), self.ask("GET", f"/scan/{both}")["product"]["name"]), ([(six, 6)], "Neu in 1.0.6"))
        with self.assertNoLogs(level="WARNING"): startup()


class Merging(Case):
    def book(self, path, **body):
        with SessionLocal() as db: last = db.scalar(select(func.max(Transaction.id))) or 0
        answer = self.http.post(path, json=body); self.assertLess(answer.status_code, 300, answer.text)
        # PostgreSQL gives each booking its own time. SQLite only counts seconds, so this is done here.
        if engine.dialect.name != "postgresql":
            with SessionLocal() as db: db.execute(update(Transaction).where(Transaction.id > last).values(created_at=datetime.now(timezone.utc).replace(tzinfo=None))); db.commit()
        return answer.json()
    def rows(self, *products): return [{**t["Transaction"], "undone": t["undone"], "expires": t["expiration_date"]} for t in self.ask("GET", "/transactions?limit=500") if t["Transaction"]["product_id"] in products]
    def store(self, pid, quantity, days=None, **fields): return self.book("/inventory", product_id=pid, quantity=quantity, expiration_date=None if days is None else day(days), **fields)["inventory_id"]
    def consume(self, pid, quantity): return self.book(f"/products/{pid}/consume", quantity=quantity)["stock"]
    def merge(self, pid, source): return self.book(f"/products/{pid}/merge", source_id=source)
    def entries(self, pid, status="active"): return {i["id"]: i["quantity"] for i in self.ask("GET", f"/inventory?status_filter={status}") if i["product_id"] == pid}
    def state(self, pid): p = self.get(pid); return p["stock"], p["surplus"], self.entries(pid), self.entries(pid, "missing")
    def shopping(self, pid): return next(((i["quantity"], i["status"]) for i in self.ask("GET", "/shopping-list") if i["product_id"] == pid), None)
    def files(self, *products): return sorted(f.name for pid in products for f in (DATA_DIR / "products").glob(f"{pid}.*"))
    def upload(self, pid, content, kind): self.assertEqual(self.http.post(f"/products/{pid}/image", files={"file": ("x", content, kind)}).status_code, 200)
    def everything(self, *products): return [(self.get(p), self.state(p), self.shopping(p), self.rows(p)) for p in products], self.files(*products)

    def test_stock_history_and_barcodes_move(self):
        bottle, six, more, crate = (self.number() for _ in range(4)); place = self.ask("POST", "/storage-locations", {"name": "Getränkekeller"}, 201)["id"]
        pid = self.product("Flasche", manufacturer="Quelle", barcode=bottle, minimum_stock=5, ideal_stock=30); source = self.product("Sechserpack", barcode=six, package_size=6, minimum_stock=50, category="Kiste", default_storage_location_id=place)
        self.add(pid, more, 2); self.add(source, crate, 24)
        mine, theirs, old = self.store(pid, 3, 20), self.store(source, 12, 10), self.store(source, 6, 5); self.consume(source, 7)
        before, history = self.ask("GET", "/inventory"), self.rows(pid, source); self.assertEqual((self.shopping(pid), self.shopping(source)), ((27, "on_list"), (39, "on_list")))
        target = self.get(pid); answer = self.merge(pid, source)
        self.assertEqual(answer, self.get(pid))
        self.assertEqual({**answer, "stock": 3, "extra_barcodes": [], "updated_at": ""}, {**target, "extra_barcodes": [], "updated_at": ""})
        self.assertEqual((self.state(pid), self.further(pid)), ((14, 0, {mine: 3, theirs: 11}, {}), [(more, 2), (crate, 24), (six, 6)]))
        # Nothing but the product changed in the packages and in the history, which got one line more.
        def moved(lines): return [{k: v for k, v in line.items() if k not in ("product_id", "product_name", "manufacturer", "unit")} for line in lines]
        self.assertEqual(moved(self.ask("GET", "/inventory")), moved(before)); self.assertEqual(self.entries(pid, "consumed"), {old: 0})
        line, *others = self.rows(pid); self.assertEqual((moved(others), self.rows(source), len(others)), (moved(history), [], 5))
        self.assertEqual((line["event"], line["quantity_delta"], line["reason"], line["inventory_id"], line["undone"], line["product_id"]), ("merged", 0, "Zusammengeführt mit „Sechserpack“", None, None, pid))
        self.assertEqual((self.shopping(pid), self.shopping(source)), (None, None))
        for barcode, size in ((bottle, 1), (six, 6), (crate, 24)): answer = self.ask("GET", f"/scan/{barcode}"); self.assertEqual((answer["product"]["id"], answer["package_size"]), (pid, size))
        for method, path, body in (("GET", "", None), ("PATCH", "", {"name": "x"}), ("POST", "/consume", {}), ("POST", "/barcodes", {"barcode": self.number()}), ("GET", "/image", None)): self.refused(404, "Produkt nicht gefunden", method, f"/products/{source}{path}", body)
        self.refused(404, "Produkt nicht gefunden", "POST", "/inventory", {"product_id": source})
        self.assertNotIn(source, [p["id"] for p in self.ask("GET", "/products?include_inactive=true")])

    def test_no_main_barcode_stays_so_and_the_list_follows(self):
        six = self.number(); pid, source = self.product(minimum_stock=10), self.product(barcode=six, package_size=6); self.store(source, 6)
        self.ask("PATCH", f"/shopping-list/{pid}", {"status": "purchased"}); self.merge(pid, source)
        self.assertEqual((self.get(pid)["barcode"], self.further(pid), self.shopping(pid)), (None, [(six, 6)], (4, "purchased")))
        plain = self.product(); self.merge(pid, plain); self.assertEqual(self.further(pid), [(six, 6)])

    def test_main_barcodes_from_before_keep_their_characters(self):
        """They are not checked like further ones, neither on their own nor when they become one."""
        pid, slash = self.product(), "a/b " + self.number()
        for barcode in (slash, "1\n" + self.number(), ".", ".."): source = self.product(barcode=barcode); self.ask("PATCH", f"/products/{source}", {"name": "Alt", "barcode": barcode}); self.merge(pid, source)
        self.assertEqual([barcode for barcode, _ in self.further(pid)][::2], [slash, "."]); self.assertEqual(len(self.further(pid)), 4)
        path = f"/products/{pid}/barcodes/{quote(slash, safe='')}"; self.assertIn({"barcode": slash, "package_size": 8}, self.ask("PATCH", path, {"package_size": 8})["extra_barcodes"])
        self.assertEqual(len(self.ask("DELETE", path)["extra_barcodes"]), 3)

    def test_merging_changes_updated_at_also_without_an_image(self):
        """Clients see by it that the product is not the same any more. A booking does not change it."""
        pid, source, picture = self.product(), self.product(), self.product(); self.upload(pid, PNG, "image/png"); self.upload(picture, JPEG, "image/jpeg"); self.store(source, 2)
        for other in (source, picture):
            with SessionLocal() as db: db.get(Product, pid).updated_at = datetime(2020, 1, 1, tzinfo=timezone.utc); db.commit()
            self.store(pid, 1); before = self.get(pid); self.assertTrue(before["updated_at"].startswith("2020"))
            answer = self.merge(pid, other); self.assertEqual((answer["updated_at"][:4], answer["created_at"], answer["image_path"]), (str(datetime.now(timezone.utc).year), before["created_at"], before["image_path"])); self.assertEqual(answer, self.get(pid))

    def test_withdrawals_of_the_source_can_still_be_undone(self):
        pid, source = self.product(), self.product(); mine = self.store(pid, 4, 30); first, second = self.store(source, 2, 3), self.store(source, 5, 9); self.consume(source, 6); self.consume(pid, 1); self.merge(pid, source)
        self.assertEqual(self.state(pid), (4, 0, {second: 1, mine: 3}, {}))
        lines = [t["id"] for t in self.rows(pid) if t["event"] == "consumed" and t["inventory_id"] in (first, second)]; self.assertEqual(len(lines), 2)
        self.assertEqual(self.book(f"/transactions/{lines[0]}/undo"), {"status": "undone", "stock": 10}); self.assertEqual(self.book(f"/transactions/{lines[1]}/undo"), {"status": "already_applied", "stock": 10})
        self.assertEqual(self.entries(pid), {first: 2, second: 5, mine: 3})

    def test_undoing_at_the_moment_of_merging(self):
        """The product changes after the withdrawal was read, and before its other lines are."""
        pid, source = self.product(), self.product(); package = self.store(source, 2); self.consume(source, 2); line, *_ = self.rows(source); merged = []
        def merge_first(connection, cursor, statement, *_):
            if merged or "created_at = (SELECT" not in statement: return
            merged.append(None); answer = ThreadPoolExecutor(1).submit(self.http.post, f"/products/{pid}/merge", json={"source_id": source}).result(timeout=20); merged[0] = answer.status_code
        event.listen(engine, "before_cursor_execute", merge_first)
        try: answer = self.ask("POST", f"/transactions/{line['id']}/undo")
        finally: event.remove(engine, "before_cursor_execute", merge_first)
        self.assertEqual((merged, answer, self.entries(pid)), ([200], {"status": "undone", "stock": 2}, {package: 2}))

    def test_missing_stock_of_both_adds_up(self):
        pid, source = self.product(minimum_stock=1), self.product(); self.consume(pid, 2); self.store(source, 3); self.consume(source, 7)
        self.merge(pid, source); stock, surplus, active, missing = self.state(pid)
        self.assertEqual((stock, surplus, active, sorted(missing.values()), self.shopping(pid)), (-6, 0, {}, [2, 4], (7, "on_list")))
        self.assertEqual(self.book(f"/transactions/{[t for t in self.rows(pid) if t['event'] == 'consumed'][0]['id']}/undo")["stock"], 1)

    def test_missing_stock_is_taken_from_the_packages_of_the_other_one(self):
        for swapped in (False, True):
            with self.subTest(swapped):
                bottle, six = self.product(), self.product(); late, early = self.store(six, 6, 50), self.store(six, 2, 5); self.consume(bottle, 3); missing, = self.entries(bottle, "missing")
                pid, source = (six, bottle) if swapped else (bottle, six); self.merge(pid, source)
                self.assertEqual(self.state(pid), (5, 0, {late: 5}, {}))
                lines = [(t["event"], t["inventory_id"], t["quantity_delta"], t["reason"]) for t in self.rows(pid)[:4]]
                self.assertEqual(lines, [("corrected", missing, 3, SETTLED), ("corrected", late, -1, TAKEN), ("corrected", early, -2, TAKEN), ("merged", None, 0, "Zusammengeführt mit „Wasser“")])
        pid, source = self.product(), self.product(); self.store(pid, 2); self.consume(source, 5); self.merge(pid, source); self.assertEqual((self.state(pid)[:3], list(self.state(pid)[3].values())), ((-3, 0, {}), [3]))

    def test_an_unclear_stock_from_an_older_version_is_left_to_a_correction(self):
        pid, source = self.product(), self.product(); mine, theirs = self.store(pid, 4), self.store(source, 5)
        with SessionLocal() as db: db.add(Inventory(product_id=source, quantity=2, status=InventoryStatus.MISSING, added_by=1)); db.commit()
        self.merge(pid, source); stock, surplus, active, missing = self.state(pid)
        self.assertEqual((stock, surplus, active, list(missing.values())), (7, 2, {mine: 4, theirs: 5}, [2]))

    def test_images(self):
        pid, source, last = self.product(), self.product(), self.product(); self.upload(source, PNG, "image/png"); self.upload(last, JPEG, "image/jpeg")
        with SessionLocal() as db: db.get(Product, pid).image_path, db.get(Product, pid).updated_at = "products/lost.png", datetime(2020, 1, 1); db.commit()
        for other in (source, last):  # Only the first image is taken over, afterwards there is one.
            answer = self.merge(pid, other); self.assertEqual((answer["image_path"], self.http.get(f"/products/{pid}/image").content, self.files(pid, source, other)), (f"products/{pid}.png", PNG, [f"{pid}.png"])); self.assertFalse(answer["updated_at"].startswith("2020"))

    def test_an_image_that_cannot_be_deleted_spoils_nothing(self):
        pid, source = self.product(), self.product(); self.upload(source, PNG, "image/png")
        with patch("app.main.remove_image_files", side_effect=PermissionError), self.assertLogs("uvicorn.error", "WARNING"): self.merge(pid, source)
        self.assertEqual(self.http.get(f"/products/{pid}/image").content, PNG); self.ask("GET", f"/products/{source}", status=404)

    def test_all_or_nothing(self):
        pid, source = self.product(minimum_stock=9), self.product(barcode=self.number(), minimum_stock=3); self.store(source, 2); self.consume(pid, 1); self.upload(source, PNG, "image/png"); before = self.everything(pid, source)[0]
        for place in ("shutil.copyfile", "saved"):
            with self.subTest(place), patch(f"app.main.{place}", side_effect=OSError("disk full")), self.assertRaises(OSError): self.merge(pid, source)
            self.assertEqual(self.everything(pid, source)[0], before); self.assertEqual(self.http.get(f"/products/{source}/image").content, PNG)
        self.assertEqual(self.http.get(f"/products/{pid}/image").status_code, 404)
        self.merge(pid, source); self.assertEqual(self.state(pid)[0], 1)

    def test_what_is_refused(self):
        pid, source, removed = self.product(), self.product(), self.product("Weg", barcode=self.number()); self.store(source, 2); self.ask("DELETE", f"/products/{removed}"); before = self.everything(pid, source, removed); path = f"/products/{pid}/merge"
        self.ask("POST", path, {"source_id": source}, 403, headers=self.member)
        self.refused(422, "Ein Produkt lässt sich nicht mit sich selbst zusammenführen", "POST", path, {"source_id": pid})
        self.refused(422, "Zweites Produkt fehlt", "POST", path, {})
        self.refused(404, "Produkt nicht gefunden", "POST", path, {"source_id": 999999}); self.refused(404, "Produkt nicht gefunden", "POST", "/products/999999/merge", {"source_id": source})
        self.refused(409, "„Weg“ wurde entfernt. Bitte ein anderes Produkt behalten", "POST", f"/products/{removed}/merge", {"source_id": source})
        self.assertEqual(self.everything(pid, source, removed), before)
        self.merge(pid, removed); self.assertEqual(len(self.further(pid)), 1)  # Tidying up a product that was removed earlier.

    def test_a_booking_sent_again_after_merging_is_not_booked_twice(self):
        pid, source = self.product(), self.product(); self.store(pid, 1); new, taken = {"product_id": source, "quantity": 5, "client_operation_id": str(uuid4())}, {"quantity": 2, "client_operation_id": str(uuid4())}
        self.book("/inventory", **new); self.book(f"/products/{source}/consume", **taken); self.merge(pid, source)
        self.assertEqual(self.ask("POST", "/inventory", new, 201), {"status": "already_applied", "stock": 4}); self.assertEqual(self.ask("POST", f"/products/{source}/consume", taken), {"status": "already_applied", "stock": 4})
        self.refused(404, "Produkt nicht gefunden", "POST", "/inventory", {**new, "client_operation_id": str(uuid4())}); self.assertEqual(self.get(pid)["stock"], 4)

    def test_every_table_that_belongs_to_a_product_is_moved(self):
        """A new one would otherwise keep products from being merged, or lose its rows."""
        self.assertEqual({table.name for table in Base.metadata.tables.values() if any(key.column.table.name == "products" for key in table.foreign_keys)}, {"inventory", "transactions", "product_barcodes", "shopping_list"})
        self.assertEqual({table for table in inspect(engine).get_table_names() if any(key["referred_table"] == "products" for key in inspect(engine).get_foreign_keys(table))}, {"inventory", "transactions", "product_barcodes", "shopping_list"})


if __name__ == "__main__":
    unittest.main()
