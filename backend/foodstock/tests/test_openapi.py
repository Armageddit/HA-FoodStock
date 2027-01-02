"""Run from backend/foodstock: python -m unittest discover tests

Compares openapi/openapi.yaml with the real API. After a change of the API, write the file anew:
python tests/test_openapi.py --write
"""
import os
import sys
import tempfile
import unittest
from difflib import unified_diff
from pathlib import Path

FOLDER = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(FOLDER))
_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
)

import yaml  # noqa: E402

from app.main import app  # noqa: E402

FILE = FOLDER.parent.parent / "openapi" / "openapi.yaml"
HEADER = "# Generated from the backend. Do not edit, run in backend/foodstock: python tests/test_openapi.py --write\n"


def current() -> str:
    spec = dict(app.openapi())
    servers = [{"url": "http://192.168.66.10:8000", "description": "FoodStock Home"}]
    return HEADER + yaml.safe_dump({"openapi": spec.pop("openapi"), "info": spec.pop("info"), "servers": servers, **spec}, sort_keys=False, allow_unicode=True, width=120)


class OpenApi(unittest.TestCase):
    def test_the_file_matches_the_api(self):
        difference = list(unified_diff(FILE.read_text(encoding="utf-8").splitlines(), current().splitlines(), "openapi.yaml", "backend", n=2, lineterm=""))
        if difference: self.fail("openapi/openapi.yaml is outdated. Run in backend/foodstock: python tests/test_openapi.py --write\n" + "\n".join(difference[:60]))

    def test_every_endpoint_names_its_errors(self):
        open_to_all = {"/", "/health", "/database-configured", "/auth/token"}
        for path, methods in app.openapi()["paths"].items():
            for method, operation in methods.items():
                with self.subTest(f"{method} {path}"):
                    self.assertEqual("401" in operation["responses"], path not in open_to_all or path == "/auth/token")
                    self.assertEqual("security" in operation, path not in open_to_all)
                    if "{" in path and path != "/scan/{barcode}": self.assertIn("404", operation["responses"])
        rights = {f"{method} {path}" for path, methods in app.openapi()["paths"].items() for method, operation in methods.items() if "403" in operation["responses"]}
        self.assertEqual(rights, {
            "get /users", "post /users", "patch /users/{user_id}", "post /storage-locations", "patch /storage-locations/{location_id}", "patch /products/{product_id}", "delete /products/{product_id}",
            "post /products/{product_id}/image", "delete /products/{product_id}/image", "post /products/{product_id}/image/external", "post /products/{product_id}/correct", "get /transactions", "post /transactions/{transaction_id}/undo",
            "patch /products/{product_id}/barcodes/{barcode}", "delete /products/{product_id}/barcodes/{barcode}", "post /products/{product_id}/merge",
            "post /maintenance", "patch /maintenance/{task_id}", "delete /maintenance/{task_id}", "post /maintenance/{task_id}/history/{completion_id}/undo",
        })


if __name__ == "__main__":
    if "--write" in sys.argv: FILE.write_text(current(), encoding="utf-8")
    else: unittest.main()
