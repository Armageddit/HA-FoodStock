"""Requests at the same time. SQLite has no row locks, so most of these tests need PostgreSQL and are skipped without it.

With an empty PostgreSQL database, all tests of this folder run on it, because this file is loaded first:
FOODSTOCK_TEST_POSTGRES=postgresql+psycopg://user:password@host/empty_database python -m unittest discover tests
"""
import os
import tempfile
import unittest
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from datetime import date, timedelta
from unittest.mock import AsyncMock, patch
from uuid import uuid4

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=os.getenv("FOODSTOCK_TEST_POSTGRES") or f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

from fastapi import HTTPException  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import NullPool, create_engine, inspect, text  # noqa: E402

from app.database import SessionLocal, create_tables, engine  # noqa: E402
from app.main import BARCODE_LOCK, DATA_DIR, app, book, products_out, saved  # noqa: E402
from app.models import User  # noqa: E402

ROUNDS = 15
IMAGES = [{"file": ("x", start + bytes(1000), kind)} for start, kind in ((b"\x89PNG\r\n\x1a\n", "image/png"), (b"\xff\xd8\xff", "image/jpeg"))]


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

    def send(self, method, path, body, files=None): return self.http.request(method, path, json=body, files=files)

    def together(self, *requests):
        """Send all requests at once. Returns how often each status occurred. Fails instead of waiting forever."""
        try: answers = list(self.workers.map(lambda request: self.send(*request), requests, timeout=30))
        except TimeoutError: self.stands_still()
        return Counter(f"{a.status_code} {a.json().get('status', '') if a.status_code < 300 else ''}".strip() for a in answers)

    def stands_still(self):
        """End the connections of the server, otherwise the test would never finish."""
        with self.other_connection() as db: db.execute(text("select pg_terminate_backend(pid) from pg_stat_activity where datname = current_database() and pid <> pg_backend_pid()"))
        self.fail("The server stands still")

    @contextmanager
    def other_connection(self):
        """A connection next to those of the server, for example to hold a lock."""
        other = create_engine(engine.url, poolclass=NullPool)
        with other.connect() as db: yield db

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

    def test_a_withdrawal_is_undone_once(self):
        """Also if different lines of it are sent, and while something else is taken."""
        total = Counter()
        for _ in range(ROUNDS):
            p = self.product(minimum_stock=9); packages = [self.add(p, 2) for _ in range(3)]
            self.send("POST", f"/products/{p}/consume", {"quantity": 5})
            lines = [t["Transaction"]["id"] for t in self.http.get("/transactions").json() if t["Transaction"]["product_id"] == p and t["Transaction"]["event"] == "consumed"]
            self.assertEqual(len(lines), 3)
            total += self.together(*[("POST", f"/transactions/{line}/undo", None) for line in lines + lines[:2]], ("POST", f"/products/{p}/consume", {"quantity": 1}))
            self.assertEqual((self.stock(p), self.shopping(p)), (5, 4))
            self.assertEqual(sum(i["quantity"] for i in self.http.get("/inventory").json() if i["id"] in packages), 5)
        self.assertEqual(total, {"200 undone": ROUNDS, "200 already_applied": 4 * ROUNDS, "200 consumed": ROUNDS})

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
                ("POST", f"/products/{p}/consume", {"quantity": 2}), ("POST", f"/products/{p}/correct", {"quantity_delta": -1, "reason": "gezählt", "packages": [{"inventory_id": entries[1], "quantity": 1}]}),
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

    def entries(self, product_id, status="active"): return {i["id"]: i["quantity"] for i in self.http.get("/inventory", params={"status_filter": status}).json() if i["product_id"] == product_id}

    def test_missing_stock_is_written_off_once(self):
        for _ in range(ROUNDS):
            p = self.product(); self.http.post(f"/products/{p}/consume", json={"quantity": 5})
            self.assertEqual(self.together(*[("POST", "/inventory", {"product_id": p, "quantity": 2})] * 4), {"201 created": 4})
            self.assertEqual((self.stock(p), list(self.entries(p).values()), self.entries(p, "missing")), (8, [2] * 4, {}))

    def test_missing_stock_is_taken_from_a_new_package_once(self):
        for _ in range(ROUNDS):
            p = self.product(minimum_stock=9); self.http.post(f"/products/{p}/consume", json={"quantity": 2})
            new = {"product_id": p, "quantity": 6, "settle_missing": True, "client_operation_id": str(uuid4())}
            # Consumption before or after: both are taken from the new package.
            self.assertEqual(self.together(*[("POST", "/inventory", new)] * 3, *[("POST", f"/products/{p}/consume", {"quantity": 1})] * 3), {"201 created": 1, "201 already_applied": 2, "200 consumed": 3})
            self.assertEqual((self.stock(p), list(self.entries(p).values()), self.entries(p, "missing"), self.shopping(p)), (1, [1], {}, 8))

    def test_two_new_packages_settle_missing_stock_once(self):
        for _ in range(ROUNDS):
            p = self.product(); self.http.post(f"/products/{p}/consume", json={"quantity": 2})
            self.assertEqual(self.together(*[("POST", "/inventory", {"product_id": p, "quantity": 6, "settle_missing": True})] * 3), {"201 created": 3})
            self.assertEqual((self.stock(p), sorted(self.entries(p).values()), self.entries(p, "missing")), (16, [4, 6, 6], {}))

    def test_two_corrections_of_the_same_packages(self):
        for _ in range(ROUNDS):
            p = self.product(); first, second = self.add(p, 2), self.add(p, 3)
            self.assertEqual(self.together(*[("POST", f"/products/{p}/correct", {"quantity_delta": -3, "reason": "gezählt", "packages": [{"inventory_id": first, "quantity": 2}, {"inventory_id": second, "quantity": 1}]})] * 3), {"200 corrected": 1, "409": 2})
            self.assertEqual((self.stock(p), self.entries(p), self.entries(p, "missing")), (2, {second: 2}, {}))

    def test_an_exhausted_package_is_refused(self):
        for _ in range(ROUNDS):
            p = self.product(); entry = self.add(p, 3)
            self.assertEqual(self.together(*[("POST", f"/products/{p}/consume", {"quantity": 1, "inventory_id": entry})] * 5), {"200 consumed": 3, "409": 2})
            self.assertEqual(self.stock(p), 0)

    def test_bookings_while_product_and_list_are_changed(self):
        for _ in range(ROUNDS):
            p = self.product(minimum_stock=2); self.add(p)
            total = self.together(
                ("POST", "/inventory", {"product_id": p, "quantity": 2}), ("PATCH", f"/products/{p}", {"name": "x", "minimum_stock": 5}),
                ("PATCH", f"/shopping-list/{p}", {"status": "purchased"}), ("POST", f"/products/{p}/consume", {"quantity": 1}),
            )
            # The entry can be gone already when its status is changed.
            self.assertEqual({status for status in total if status.startswith("5")}, set(), total)
            self.assertEqual((self.stock(p), self.shopping(p)), (2, 3))

    def test_images_while_bookings_are_repeated_or_refused(self):
        image = IMAGES[0]
        for _ in range(ROUNDS):
            p = self.product(); booked = {"product_id": p, "client_operation_id": str(uuid4())}
            self.http.post("/inventory", json=booked)
            total = self.together(
                *[("POST", f"/products/{p}/image", None, image)] * 2, ("DELETE", f"/products/{p}/image", None),
                *[("POST", "/inventory", booked)] * 2, ("POST", f"/products/{p}/consume", {"inventory_id": 999999}),
            )
            self.assertEqual(total, {"200": 3, "201 already_applied": 2, "404": 1})

    def test_simultaneous_images_leave_exactly_one(self):
        for _ in range(ROUNDS):
            p = self.product()
            self.assertEqual(self.together(*[("POST", f"/products/{p}/image", None, image) for image in IMAGES * 2]), {"200": 4})
            stored = self.http.get(f"/products/{p}").json()["image_path"]
            self.assertEqual([f"products/{file.name}" for file in (DATA_DIR / "products").glob(f"{p}.*")], [stored])
            self.assertEqual(self.http.get(f"/products/{p}/image").status_code, 200)

    def test_maintenance_is_entered_and_undone_once(self):
        today = date.today()
        for _ in range(ROUNDS):
            task, other = (self.http.post("/maintenance", json={"name": "Filter", "interval_count": 1, "interval_unit": "week", "due_date": "2027-01-01"}).json()["id"] for _ in range(2))
            number = {"client_operation_id": str(uuid4())}; done = f"/maintenance/{task}/done"
            self.assertEqual(self.together(*[("POST", done, number)] * 3, *[("POST", f"/maintenance/{other}/done", {})] * 3), {"200 done": 2, "200 already_applied": 2, "409": 2})
            entry, = self.http.get(f"/maintenance/{task}/history").json()
            total = self.together(*[("POST", f"/maintenance/{task}/history/{entry['id']}/undo", None)] * 3, ("PATCH", f"/maintenance/{task}", {"name": "Neu"}))
            self.assertEqual(total, {"200 undone": 1, "200 already_applied": 2, "200": 1})
            due = {t["id"]: (t["name"], t["due_date"]) for t in self.http.get("/maintenance").json()}
            self.assertEqual((due[task], due[other]), (("Neu", "2027-01-01"), ("Filter", (today + timedelta(days=7)).isoformat())))
            for i in (task, other): self.http.delete(f"/maintenance/{i}")

    def test_one_operation_number_for_different_tasks_is_entered_once(self):
        for _ in range(ROUNDS):
            tasks = [self.http.post("/maintenance", json={"name": "Filter", "due_date": "2027-01-01"}).json()["id"] for _ in range(4)]; number = {"client_operation_id": str(uuid4())}
            self.assertEqual(self.together(*[("POST", f"/maintenance/{task}/done", number) for task in tasks]), {"200 done": 1, "409": 3})
            self.assertEqual(sorted(len(self.http.get(f"/maintenance/{task}/history").json()) for task in tasks), [0, 0, 0, 1])
            for task in tasks: self.http.delete(f"/maintenance/{task}")

    def test_nothing_waits_for_a_task_without_an_end(self):
        task = self.http.post("/maintenance", json={"name": "Filter", "due_date": "2027-01-01"}).json()["id"]; path = f"/maintenance/{task}"
        with patch("app.main.LOCK_SECONDS", 1), self.other_connection() as db:
            db.execute(text(f"select 1 from maintenance_tasks where id = {task} for update"))
            for request in (("POST", f"{path}/done", {}), ("POST", f"{path}/history/1/undo", None), ("PATCH", path, {"name": "x"}), ("DELETE", path, None)):
                with self.subTest(request[:2]):
                    answer = self.workers.submit(self.send, *request).result(timeout=20)
                    self.assertEqual((answer.status_code, answer.json()), (503, {"detail": "Die Aufgabe wird gerade an anderer Stelle geändert. Bitte gleich noch einmal versuchen.", "code": "task_busy"}))
        self.assertEqual(self.http.post(f"{path}/done", json={}).status_code, 200); self.http.delete(path)

    def test_a_new_table_does_not_wait_without_an_end(self):
        """Another program changes a product and forgets to save, while the first start after an update creates product_barcodes."""
        p = self.product()
        with engine.begin() as db: db.execute(text("drop table product_barcodes"))
        try:
            with patch("app.database.START_LOCK_SECONDS", 1), self.other_connection() as db:
                db.execute(text(f"update products set name = 'offen' where id = {p}"))
                waiting = self.workers.submit(create_tables)
                try: self.assertRaisesRegex(RuntimeError, "nichts geändert. Ein anderes Programm blockiert eine Tabelle.*pgAdmin", waiting.result, timeout=20)
                except TimeoutError: self.stands_still()
            self.assertFalse(inspect(engine).has_table("product_barcodes"))
        finally: create_tables()
        self.assertEqual(self.http.post(f"/products/{p}/barcodes", json={"barcode": str(next(self.numbers))}).status_code, 201)

    def test_a_waiting_request_never_stops_the_server(self):
        p = self.product(barcode=str(next(self.numbers)))
        scan, data = ("GET", "/scan/1", None), ("GET", f"/products/{p}/external", None)
        upload, download = ("POST", f"/products/{p}/image", None, IMAGES[0]), ("POST", f"/products/{p}/image/external", None)
        # The first lock stops even reading, the second one only the change after the network was used.
        table, row = "lock table products", f"select 1 from products where id = {p} for update"
        for lock, request in ((table, scan), (table, data), (table, upload), (table, download), (row, upload), (row, download)):
            with self.subTest(request[1], lock=lock), patch("app.main.open_food_facts", AsyncMock(return_value={"remote_image_url": "x"})), patch("app.main.download_image", AsyncMock(return_value=(".png", b"x"))):
                with self.other_connection() as db:
                    db.execute(text(lock))
                    waiting = self.workers.submit(self.send, *request)
                    self.assertRaises(TimeoutError, waiting.result, timeout=0.5)
                    try: self.assertEqual(self.workers.submit(self.send, "GET", "/", None).result(timeout=5).status_code, 200)
                    except TimeoutError: self.stands_still()
                self.assertLess(waiting.result(timeout=10).status_code, 500)

    def test_the_lock_ends_before_the_session_is_closed(self):
        p = self.product(); operation = uuid4(); self.add(p, client_operation_id=str(operation))
        def refuse(_): raise HTTPException(409)
        with SessionLocal() as session:
            user = session.get(User, 1)
            for number, booking, answer in ((operation, None, {"status": "already_applied", "stock": 1}), (None, refuse, None), (None, lambda _: {}, {"stock": 1})):
                with self.subTest(answer):
                    if answer: self.assertEqual(book(session, p, user, number, booking), answer)
                    else: self.assertRaises(HTTPException, book, session, p, user, number, booking)
                    with self.other_connection() as db: db.execute(text(f"select 1 from products where id = {p} for update nowait"))

    def test_nothing_waits_for_a_product_without_an_end(self):
        p = self.product(minimum_stock=1); busy = {"detail": "Das Produkt wird gerade an anderer Stelle geändert. Bitte gleich noch einmal versuchen.", "code": "product_busy"}
        with patch("app.main.LOCK_SECONDS", 1), self.other_connection() as db:
            db.execute(text(f"select 1 from products where id = {p} for update"))
            for request in (
                ("POST", "/inventory", {"product_id": p}), ("POST", f"/products/{p}/consume", {}), ("POST", f"/products/{p}/correct", {"quantity_delta": 1, "reason": "gezählt"}), ("PATCH", f"/products/{p}", {"name": "x"}), ("DELETE", f"/products/{p}", None),
                ("PATCH", f"/shopping-list/{p}", {"status": "purchased"}), ("POST", f"/products/{p}/image", None, IMAGES[0]), ("DELETE", f"/products/{p}/image", None),
            ):
                with self.subTest(request[:2]):
                    answer = self.workers.submit(self.send, *request).result(timeout=20)
                    self.assertEqual((answer.status_code, answer.json()), (503, busy))
        self.assertEqual((self.stock(p), self.shopping(p)), (0, 1))
        self.add(p); self.assertEqual(self.stock(p), 1)

    def test_a_stored_image_does_not_fail_because_of_the_old_file(self):
        p = self.product(); self.send("POST", f"/products/{p}/image", None, IMAGES[0])
        with self.other_connection() as db, patch("app.main.LOCK_SECONDS", 1):
            def out(*args):
                """Runs after the image is saved, right before the old file is removed: now somebody else has the lock."""
                stored = saved(*args); db.execute(text(f"select 1 from products where id = {p} for update")); return stored
            with patch("app.main.saved", out), self.assertLogs("uvicorn.error", "WARNING"): answer = self.workers.submit(self.send, "POST", f"/products/{p}/image", None, IMAGES[1]).result(timeout=20)
        self.assertEqual((answer.status_code, answer.json()["image_path"]), (200, f"products/{p}.jpg"))
        self.assertEqual(self.http.get(f"/products/{p}/image").headers["content-type"], "image/jpeg")

    def test_the_same_new_name_or_barcode_is_a_conflict(self):
        for _ in range(ROUNDS):
            number = str(next(self.numbers)); other = self.product()
            self.assertEqual(self.together(*[("POST", "/products", {"name": "x", "barcode": number})] * 3, ("PATCH", f"/products/{other}", {"name": "x", "barcode": number}))["409"], 3)
            self.assertEqual(self.together(*[("POST", "/storage-locations", {"name": number})] * 3), {"201": 1, "409": 2})
            self.assertEqual(self.together(*[("POST", "/users", {"username": f"u{number}", "password": "only-for-tests"})] * 3), {"201": 1, "409": 2})

    def test_a_barcode_is_given_to_one_product(self):
        """As the main one or as a further one, whoever is first."""
        for _ in range(ROUNDS):
            number = str(next(self.numbers)); products = [self.product() for _ in range(5)]
            total = self.together(
                *[("POST", f"/products/{p}/barcodes", {"barcode": number, "package_size": 6}) for p in products[:3]],
                ("POST", "/products", {"name": "x", "barcode": number}), *[("PATCH", f"/products/{p}", {"name": "x", "barcode": number}) for p in products[3:]],
            )
            self.assertEqual((total["201"] + total["200"], total["409"]), (1, 5), total)
            owners = [p["id"] for p in self.http.get("/products").json() if number in (p["barcode"], *(b["barcode"] for b in p["extra_barcodes"]))]
            self.assertEqual(owners, [self.http.get(f"/scan/{number}").json()["product"]["id"]])

    def test_the_same_barcode_is_added_once(self):
        for _ in range(ROUNDS):
            number = str(next(self.numbers)); p = self.product()
            self.assertEqual(self.together(*[("POST", f"/products/{p}/barcodes", {"barcode": number})] * 4), {"201": 1, "200": 3})

    def test_bookings_while_their_product_is_merged(self):
        """Each of them is either booked and moved along, or refused. The same goes for repetitions."""
        refused = 0
        for turn in range(ROUNDS):
            pair = [self.product(minimum_stock=90) for _ in range(2)]; target, source = pair if turn % 2 else pair[::-1]
            packages = [self.add(p, 10) for p in pair]; number = str(next(self.numbers)); self.http.patch(f"/products/{source}", json={"name": "x", "barcode": number})
            bookings = [
                ("POST", "/inventory", {"product_id": source, "quantity": 5, "barcode": number, "package_size": 5}), ("POST", f"/products/{source}/consume", {"quantity": 2}), ("POST", f"/products/{source}/consume", {"quantity": 1, "inventory_id": packages[pair.index(source)]}),
                ("POST", f"/products/{source}/correct", {"quantity_delta": 3, "reason": "gezählt"}), ("POST", f"/products/{target}/consume", {"quantity": 4}),
            ]
            for _, _, body in bookings: body["client_operation_id"] = str(uuid4())
            merge = ("POST", f"/products/{target}/merge", {"source_id": source}); order = bookings[:]; order.insert(turn % 3, merge)
            answers = [a.status_code for a in self.workers.map(lambda request: self.send(*request), order, timeout=30)]; self.assertEqual(answers.pop(turn % 3), 200)
            self.assertLessEqual(set(answers), {200, 201, 404}); self.assertEqual(answers[-1], 200); refused += answers.count(404)
            stock = 20 + sum(change for change, status in zip((5, -2, -1, 3, -4), answers) if status != 404)
            self.assertEqual((self.stock(target), sum(self.entries(target).values()), self.shopping(target), self.shopping(source)), (stock, stock, 90 - stock, None))
            self.assertEqual([self.send(*request).status_code for request in bookings], answers); self.assertEqual(self.stock(target), stock)
            self.assertEqual(self.http.get(f"/scan/{number}").json()["package_size"], 5 if answers[0] == 201 else 1)
        self.assertGreater(refused, 0)

    def test_merging_in_all_directions(self):
        for _ in range(ROUNDS):
            a, b, c = products = [self.product(barcode=str(next(self.numbers))) for _ in range(3)]
            for p in products: self.add(p, 2)
            total = self.together(*[("POST", f"/products/{target}/merge", {"source_id": source}) for target, source in ((a, b), (b, a), (b, c), (c, b), (c, a), (a, c))])
            self.assertEqual(total, {"200": 2, "404": 4})
            left, = [p for p in self.http.get("/products").json() if p["id"] in products]; self.assertEqual((left["stock"], len(left["extra_barcodes"])), (6, 2))

    def test_undoing_and_changing_while_merging(self):
        for turn in range(ROUNDS):
            number = str(next(self.numbers)); pair = [self.product() for _ in range(2)]; target, source = pair if turn % 2 else pair[::-1]; self.http.patch(f"/products/{source}", json={"name": "x", "barcode": number})
            self.add(source, 2); self.add(source, 3); self.http.post(f"/products/{source}/consume", json={"quantity": 4}); self.send("POST", f"/products/{source}/image", None, IMAGES[0])
            line = next(t["Transaction"]["id"] for t in self.http.get("/transactions").json() if t["Transaction"]["product_id"] == source and t["Transaction"]["event"] == "consumed")
            requests = [("POST", f"/transactions/{line}/undo", None), ("POST", f"/products/{target}/merge", {"source_id": source}), ("POST", f"/products/{source}/image", None, IMAGES[1]), ("PATCH", f"/products/{source}", {"name": "y", "minimum_stock": 1}), ("DELETE", f"/products/{source}", None), ("POST", "/products", {"name": "z", "barcode": number})]
            total = self.together(*requests)
            self.assertLessEqual(set(total), {"200", "200 undone", "200 deactivated", "404", "409"}, total); self.assertEqual(total["409"], 1)
            self.assertIn(self.send("POST", f"/transactions/{line}/undo", None).json()["status"], ("undone", "already_applied")); self.assertEqual(self.stock(target), 5)
            self.assertEqual(self.http.get(f"/products/{target}/image").status_code, 200); self.assertEqual(list((DATA_DIR / "products").glob(f"{source}.*")), [])

    def test_the_answer_is_read_before_others_can_merge_the_product(self):
        p, other, number = self.product(), self.product(), str(next(self.numbers))
        with self.other_connection() as db:
            def out(*args):
                self.assertIsNone(db.execute(text(f"select 1 from products where id = {p} for update skip locked")).first()); db.rollback(); return products_out(*args)
            with patch("app.main.products_out", out):
                for request in (("PATCH", f"/products/{p}", {"name": "x"}), ("POST", f"/products/{p}/barcodes", {"barcode": number}), ("PATCH", f"/products/{p}/barcodes/{number}", {"package_size": 6}), ("DELETE", f"/products/{p}/barcodes/{number}", None), ("POST", f"/products/{p}/image", None, IMAGES[0]), ("DELETE", f"/products/{p}/image", None), ("POST", f"/products/{p}/merge", {"source_id": other})):
                    with self.subTest(request[:2]): self.assertLess(self.workers.submit(self.send, *request).result(timeout=20).status_code, 300)

    def test_nothing_waits_for_the_barcodes_without_an_end(self):
        p, other, number = self.product(), self.product(), str(next(self.numbers))
        with patch("app.main.LOCK_SECONDS", 1), self.other_connection() as db:
            db.execute(text(f"select pg_advisory_xact_lock({BARCODE_LOCK})"))
            for request, what in ((("POST", "/products", {"name": "x", "barcode": number}), "Ein anderes Produkt"), (("PATCH", f"/products/{p}", {"name": "x", "barcode": number}), "Das Produkt"), (("POST", f"/products/{p}/barcodes", {"barcode": number}), "Das Produkt"), (("POST", f"/products/{p}/merge", {"source_id": other}), "Das Produkt")):
                with self.subTest(request[:2]):
                    answer = self.workers.submit(self.send, *request).result(timeout=20)
                    self.assertEqual((answer.status_code, answer.json()), (503, {"detail": f"{what} wird gerade an anderer Stelle geändert. Bitte gleich noch einmal versuchen.", "code": "product_busy" if what == "Das Produkt" else "other_product_busy"}))
            # Whoever assigns no barcode does not wait at all.
            for request in (("POST", "/products", {"name": "x"}), ("PATCH", f"/products/{p}", {"name": "x"}), ("POST", "/inventory", {"product_id": p, "barcode": number, "package_size": 2})): self.assertLess(self.workers.submit(self.send, *request).result(timeout=20).status_code, 300)
        self.assertEqual(self.http.post("/products", json={"name": "x", "barcode": number}).status_code, 201)


if __name__ == "__main__":
    unittest.main()
