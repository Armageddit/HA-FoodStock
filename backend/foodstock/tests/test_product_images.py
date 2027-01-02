"""Run from backend/foodstock: python -m unittest discover tests

Uses a temporary SQLite database. Open Food Facts is replaced by a local function.
"""
import asyncio
import os
import tempfile
import unittest
from datetime import datetime, timezone
from functools import partial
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
from fastapi.testclient import TestClient  # noqa: E402

from app.database import SessionLocal  # noqa: E402
from app.main import DATA_DIR, MAX_IMAGE_BYTES, app  # noqa: E402
from app.models import Product  # noqa: E402

JPEG = b"\xff\xd8\xff\xe0" + b"jpeg" * 20
PNG = b"\x89PNG\r\n\x1a\n" + b"png" * 20
WEBP = b"RIFF\x24\x00\x00\x00WEBPVP8 " + b"webp" * 20
IMAGE_URL = "https://images.openfoodfacts.org/images/products/1/front.400.jpg"
UNREACHABLE = "Open Food Facts ist gerade nicht erreichbar"
UNUSABLE = "Open Food Facts hat kein brauchbares Bild geliefert"


def served(content, content_type=None):
    """An answer whose body is only loaded piece by piece, like from a real server."""
    async def single():
        yield content
    headers = {"Content-Type": content_type} if content_type else {}
    return httpx.Response(200, content=single() if isinstance(content, bytes) else content, headers=headers)


class ProductImages(unittest.TestCase):
    barcodes = iter(range(70000001, 70001000))

    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = cls.login("tester", "only-for-tests")
        cls.http.post("/users", json={"username": "mitbewohner", "password": "only-for-tests"})
        cls.member = {"Authorization": cls.login("mitbewohner", "only-for-tests")}

    @classmethod
    def tearDownClass(cls):
        cls._context.__exit__(None, None, None)

    @classmethod
    def login(cls, username, password):
        return "Bearer " + cls.http.post("/auth/token", data={"username": username, "password": password}).json()["access_token"]

    def product(self, **fields):
        response = self.http.post("/products", json={"name": "Bildprodukt", **fields})
        self.assertEqual(response.status_code, 201, response.text)
        return response.json()["id"]

    def upload(self, product_id, content, content_type, **options):
        return self.http.post(f"/products/{product_id}/image", files={"file": ("bild", content, content_type)}, **options)

    def image(self, product_id, **headers):
        return self.http.get(f"/products/{product_id}/image", headers=headers)

    def files(self, product_id):
        return sorted(f.name for f in (DATA_DIR / "products").glob(f"{product_id}.*"))

    def assert_error(self, response, status, message):
        self.assertEqual((response.status_code, response.json()), (status, {"detail": message}))

    def external(self, product_id, image, image_url=IMAGE_URL, item=None):
        """Request the external image, "image" answers every request except the product lookup."""
        self.requested = []

        async def answer(request):
            if request.url.path.startswith("/api/"):
                return httpx.Response(200, json={"status": 1, "product": {"product_name": "X", "image_url": image_url}} if item is None else item)
            self.requested.append(str(request.url))
            result = image(request) if callable(image) else image
            if isinstance(result, Exception): raise result
            return await result if asyncio.iscoroutine(result) else result

        with patch("app.main.httpx.AsyncClient", partial(httpx.AsyncClient, transport=httpx.MockTransport(answer))):
            return self.http.post(f"/products/{product_id}/image/external")

    def test_uploaded_image_can_be_loaded_and_cached(self):
        pid = self.product()
        self.assert_error(self.image(pid), 404, "Das Produkt hat kein Bild")
        self.assert_error(self.image(999999), 404, "Produkt nicht gefunden")
        for content, content_type, suffix in ((JPEG, "image/jpeg", "jpg"), (PNG, "image/png", "png"), (WEBP, "image/webp", "webp"), (JPEG, "image/jpeg", "jpg")):
            uploaded = self.upload(pid, content, content_type)
            self.assertEqual((uploaded.status_code, uploaded.json()["image_path"]), (200, f"products/{pid}.{suffix}"))
            self.assertEqual(self.files(pid), [f"{pid}.{suffix}"])
            loaded = self.image(pid)
            self.assertEqual((loaded.status_code, loaded.headers["content-type"], loaded.content), (200, content_type, content))
        etag = loaded.headers["etag"]
        for known in (etag, f'"other", W/{etag}'):
            cached = self.image(pid, **{"If-None-Match": known})
            self.assertEqual((cached.status_code, cached.content, cached.headers["etag"]), (304, b"", etag))
        self.upload(pid, JPEG + b"new", "image/jpeg")
        self.assertEqual(self.image(pid, **{"If-None-Match": etag}).content, JPEG + b"new")

    def test_an_old_file_that_cannot_be_deleted_does_not_spoil_the_upload(self):
        pid = self.product(); self.upload(pid, JPEG, "image/jpeg")
        with patch("app.main.remove_image_files", side_effect=PermissionError), self.assertLogs("uvicorn.error", "WARNING") as logs: uploaded = self.upload(pid, PNG, "image/png")
        self.assertEqual((uploaded.status_code, uploaded.json()["image_path"]), (200, f"products/{pid}.png"))
        self.assertEqual((self.image(pid).content, self.files(pid), len(logs.output)), (PNG, [f"{pid}.jpg", f"{pid}.png"], 1))
        self.upload(pid, PNG, "image/png")
        self.assertEqual(self.files(pid), [f"{pid}.png"])

    def test_replaced_image_changes_updated_at(self):
        pid = self.product()
        self.upload(pid, JPEG, "image/jpeg")
        with SessionLocal() as db:
            db.get(Product, pid).updated_at = datetime(2020, 1, 1, tzinfo=timezone.utc); db.commit()
        self.assertFalse(self.upload(pid, JPEG, "image/jpeg").json()["updated_at"].startswith("2020"))

    def test_only_members_load_and_only_admins_change_images(self):
        pid = self.product(barcode=str(next(self.barcodes)))
        self.upload(pid, PNG, "image/png")
        self.assertEqual(self.http.get(f"/products/{pid}/image", headers=self.member).status_code, 200)
        self.assertEqual(self.http.get(f"/products/{pid}/image", headers={"Authorization": ""}).status_code, 401)
        for headers, status in ((self.member, 403), ({"Authorization": ""}, 401)):
            self.assertEqual(self.upload(pid, JPEG, "image/jpeg", headers=headers).status_code, status)
            self.assertEqual(self.http.post(f"/products/{pid}/image/external", headers=headers).status_code, status)
            self.assertEqual(self.http.delete(f"/products/{pid}/image", headers=headers).status_code, status)
        self.assertEqual(self.image(pid).content, PNG)

    def test_upload_checks_the_real_content(self):
        pid = self.product()
        self.upload(pid, PNG, "image/png")
        for content, content_type in ((b"<html></html>", "image/png"), (b"", "image/jpeg"), (b"RIFF\x24\x00\x00\x00WAVEfmt ", "image/webp"), (PNG, "text/html"), (b"GIF89a", "image/gif")):
            self.assert_error(self.upload(pid, content, content_type), 415, "Nur JPEG, PNG und WebP sind erlaubt")
        self.assert_error(self.upload(pid, JPEG + b"x" * MAX_IMAGE_BYTES, "image/jpeg"), 413, "Bild ist größer als 10 MB")
        for body in ({"data": {"file": "text"}}, {"files": {"other": ("bild", PNG, "image/png")}}, {}):
            self.assert_error(self.http.post(f"/products/{pid}/image", **body), 422, "Es wurde keine Bilddatei gesendet")
        self.assertEqual(self.upload(999999, PNG, "image/png").status_code, 404)
        self.assertEqual((self.image(pid).content, self.files(pid)), (PNG, [f"{pid}.png"]))
        # Exactly 10 MB are allowed. The suffix follows the content, not the declared type.
        largest = PNG.ljust(MAX_IMAGE_BYTES, b"x")
        self.assertEqual(self.upload(pid, largest, "image/jpeg").json()["image_path"], f"products/{pid}.png")
        self.assertEqual(self.image(pid).content, largest)

    def test_upload_stops_while_loading(self):
        pid = self.product()

        def send_endless_upload(authorization):
            """Returns the status and how many MB the server accepted."""
            sent, answer = 0, {}

            async def receive():
                nonlocal sent
                self.assertLess(sent, 100, "server never stops reading")
                sent += 1
                start = b'--b\r\nContent-Disposition: form-data; name="file"; filename="x"\r\nContent-Type: image/jpeg\r\n\r\n' + JPEG if sent == 1 else b""
                return {"type": "http.request", "body": start.ljust(1024 * 1024, b"x"), "more_body": True}

            async def send(message): answer.update(message)

            headers = [(b"content-type", b"multipart/form-data; boundary=b"), (b"authorization", authorization.encode())]
            asyncio.run(app({"type": "http", "method": "POST", "path": f"/products/{pid}/image", "query_string": b"", "headers": headers}, receive, send))
            return answer["status"], sent

        self.assertEqual(send_endless_upload(self.http.headers["Authorization"]), (413, 11))
        self.assertEqual(send_endless_upload(self.member["Authorization"]), (403, 0))
        self.assertEqual(self.files(pid), [])

    def test_database_paths_never_lead_out_of_the_image_folder(self):
        pid = self.product()
        outside = DATA_DIR / "backups" / "secret.png"
        outside.write_bytes(PNG)
        (DATA_DIR / "products" / "notes.txt").write_text("secret")
        (DATA_DIR / "products" / "link.png").symlink_to(outside)
        for path in ("backups/secret.png", "products/../backups/secret.png", str(outside), "../../etc/passwd", "/etc/passwd", "products/link.png", "products/notes.txt", "products", "", "products/missing.png"):
            with SessionLocal() as db:
                db.get(Product, pid).image_path = path; db.commit()
            self.assert_error(self.image(pid), 404, "Das Produkt hat kein Bild")
        self.assertEqual(self.http.delete(f"/products/{pid}/image").status_code, 200)
        self.assertTrue(outside.exists())

    def test_delete_removes_the_image(self):
        pid, other = self.product(), self.product()
        self.upload(pid, PNG, "image/png"); self.upload(other, PNG, "image/png")
        for _ in range(2):  # Deleting a missing image is not an error.
            answer = self.http.delete(f"/products/{pid}/image")
            self.assertEqual((answer.status_code, answer.json()["id"], answer.json()["image_path"]), (200, pid, None))
        self.assertEqual((self.files(pid), self.image(pid).status_code), ([], 404))
        self.assertEqual(self.image(other).status_code, 200)
        self.assertEqual(self.http.delete("/products/999999/image").status_code, 404)

    def test_external_image_is_stored(self):
        pid = self.product(barcode=str(next(self.barcodes)))
        self.upload(pid, PNG, "image/png")
        answer = self.external(pid, served(JPEG, "image/jpeg"))
        self.assertEqual((answer.status_code, answer.json()["image_path"], answer.json()["name"]), (200, f"products/{pid}.jpg", "Bildprodukt"))
        self.assertEqual((self.requested, self.files(pid), self.image(pid).content), ([IMAGE_URL], [f"{pid}.jpg"], JPEG))

    def test_slow_image_server_gets_more_time(self):
        def image(request):
            self.assertEqual((request.extensions["timeout"]["connect"], request.extensions["timeout"]["read"]), (5, 15))
            return served(JPEG, "image/jpeg")
        self.assertEqual(self.external(self.product(barcode=str(next(self.barcodes))), image).status_code, 200)

    def test_external_image_reports_what_is_missing(self):
        self.assert_error(self.external(self.product(), None), 422, "Das Produkt hat keinen Barcode")
        self.assert_error(self.external(999999, None), 404, "Produkt nicht gefunden")
        pid = self.product(barcode=str(next(self.barcodes)))
        missing = "Open Food Facts hat kein Bild zu diesem Produkt"
        self.assert_error(self.external(pid, None, item={"status": 0}), 404, missing)
        self.assert_error(self.external(pid, None, image_url=None), 404, missing)
        self.assert_error(self.external(pid, httpx.Response(404)), 404, missing)
        self.assert_error(self.external(pid, httpx.Response(500)), 502, UNREACHABLE)
        self.assert_error(self.external(pid, httpx.ConnectError("offline")), 502, UNREACHABLE)
        with patch("app.main.EXTERNAL_IMAGE_SECONDS", 0.05):
            self.assert_error(self.external(pid, lambda _: asyncio.sleep(5)), 502, UNREACHABLE)
        with patch("app.main.httpx.AsyncClient", partial(httpx.AsyncClient, transport=httpx.MockTransport(lambda _: httpx.Response(429, text="busy")))):
            self.assert_error(self.http.post(f"/products/{pid}/image/external"), 502, UNREACHABLE)

    def test_external_image_comes_only_from_open_food_facts(self):
        pid = self.product(barcode=str(next(self.barcodes)))
        self.upload(pid, PNG, "image/png")
        good = served(JPEG, "image/jpeg")
        forbidden = (
            "http://images.openfoodfacts.org/a.jpg", "https://images.openfoodfacts.org:8443/a.jpg", "https://192.168.0.1/a.jpg",
            "https://evilopenfoodfacts.org/a.jpg", "https://openfoodfacts.org.example.com/a.jpg", "https://openfoodfacts.org@example.com/a.jpg",
            "file:///etc/passwd", "/a.jpg", "https://[broken/a.jpg", 5,
        )
        for url in forbidden:
            with self.subTest(url=url):
                self.assert_error(self.external(pid, good, image_url=url), 502, UNUSABLE)
                self.assertEqual(self.requested, [])
        for url in forbidden[:6]:
            with self.subTest(redirect=url):
                self.assert_error(self.external(pid, httpx.Response(302, headers={"Location": url})), 502, UNUSABLE)
                self.assertEqual(self.requested, [IMAGE_URL])
        self.assert_error(self.external(pid, httpx.Response(302, headers={"Location": IMAGE_URL})), 502, UNUSABLE)
        self.assertEqual(len(self.requested), 4)
        self.assertEqual(self.image(pid).content, PNG)
        moved = self.external(pid, lambda request: good if request.url.host == "static.openfoodfacts.org" else httpx.Response(301, headers={"Location": "https://static.openfoodfacts.org/a.jpg"}))
        self.assertEqual((moved.status_code, self.image(pid).content), (200, JPEG))

    def test_external_image_is_checked_and_limited_while_loading(self):
        pid = self.product(barcode=str(next(self.barcodes)))
        loaded = 0

        async def endless():
            nonlocal loaded
            yield JPEG
            while loaded < 100:
                loaded += 1
                yield b"x" * 1024 * 1024

        for response in (
            served(b"<svg/>", "image/svg+xml"),
            served(b"<html></html>", "image/jpeg"),
            served(JPEG, "text/html"),
            served(JPEG),
            served(endless(), "image/jpeg"),
        ):
            self.assert_error(self.external(pid, response), 502, UNUSABLE)
        self.assertEqual(loaded, 10)
        # The body of a redirect counts as well, it must not be loaded at all.
        loaded = 0
        self.assert_error(self.external(pid, httpx.Response(302, content=endless(), headers={"Location": "https://example.com/"})), 502, UNUSABLE)
        self.assertEqual((loaded, self.files(pid)), (0, []))


if __name__ == "__main__":
    unittest.main()
