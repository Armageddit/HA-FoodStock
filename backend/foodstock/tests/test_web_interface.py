"""Run from backend/foodstock: python -m unittest discover tests

Checks what the server delivers for the web interface. Uses a temporary SQLite database.
"""
import os
import re
import tempfile
import unittest
from pathlib import Path

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
)

from fastapi.testclient import TestClient  # noqa: E402

from app.main import API_VERSION, app  # noqa: E402

STATIC = Path(__file__).parent.parent / "app" / "static"


class WebInterface(unittest.TestCase):
    client = TestClient(app, follow_redirects=False)  # Without the start of the server, no database is needed.

    def test_only_a_browser_is_sent_on_to_the_web_interface(self):
        answer = self.client.get("/", headers={"Accept": "text/html,application/xhtml+xml,*/*;q=0.8"})
        # A relative address also works below the path that Home Assistant puts in front.
        self.assertEqual((answer.status_code, answer.headers["location"], answer.headers["vary"]), (307, "ui/", "Accept, Accept-Language"))
        for accept in ("*/*", "application/json"):  # The watchdog of Home Assistant and the app
            with self.subTest(accept): self.assertEqual(self.client.get("/", headers={"Accept": accept}).json()["version"], API_VERSION)

    def test_the_barcode_reader_comes_from_this_server(self):
        for file, kind in {"barcode.js": "javascript", "zxing/reader.js": "javascript", "zxing/zxing_reader.wasm": "application/wasm", "zxing/LICENSE.txt": "text/plain"}.items():
            with self.subTest(file):
                answer = self.client.get(f"/ui/{file}"); self.assertEqual(answer.status_code, 200); self.assertIn(kind, answer.headers["content-type"])
        page = "".join((STATIC / file).read_text(encoding="utf-8") for file in ("index.html", "barcode.js"))
        self.assertIn("locateFile", page, "Otherwise the reader loads its second file from the internet")
        self.assertEqual(re.findall(r"(?:https?:)?//[\w.-]+\.\w+", re.sub(r"(?<![:'\"])// .*", "", page)), [], "No address of another server")
        self.assertIn(b"zxing_reader.wasm", (STATIC / "zxing" / "reader.js").read_bytes(), "Both files belong together")


if __name__ == "__main__":
    unittest.main()
