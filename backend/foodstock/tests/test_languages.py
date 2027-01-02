"""Run from backend/foodstock: python -m unittest discover tests

Compares the files in app/languages with each other, with the web interface and with the code, and asks a running
backend in every language. Uses a temporary SQLite database.
"""
import ast
import json
import os
import re
import tempfile
import time
import unittest
from datetime import date, timedelta
from html.parser import HTMLParser
from pathlib import Path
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

from app import main, texts as lookup  # noqa: E402
from app.database import engine  # noqa: E402

APP = Path(__file__).parent.parent / "app"
PAGE = (APP / "static" / "index.html").read_text(encoding="utf-8")


def once(pairs: list) -> dict:
    """JSON silently keeps only the last of two equal names."""
    names = [name for name, _ in pairs]
    if len(set(names)) < len(names): raise ValueError(f"twice: {[name for name in names if names.count(name) > 1]}")
    return dict(pairs)


LANGUAGES = {file.stem: json.loads(file.read_text(encoding="utf-8"), object_pairs_hook=once) for file in (APP / "languages").glob("*.json")}
GERMAN = LANGUAGES["de"]
SECTIONS = [name for name, texts in GERMAN.items() if isinstance(texts, dict) and name != "units"]


def gaps(text: str | list) -> set[str]: return set(re.findall(r"\{(.*?)\}", " ".join(text) if isinstance(text, list) else text))


class Page(HTMLParser):
    """Collects the visible text that is written directly into the page, and the names of all others."""
    def __init__(self):
        super().__init__(); self.texts, self.names, self.hidden = [], set(), False
        self.feed(PAGE)

    def handle_starttag(self, tag, attrs):
        if tag in ("script", "style", "title"): self.hidden = True
        self.names |= {value for name, value in attrs if name in ("data-t", "data-label")}
        self.texts += [value for name, value in attrs if name in ("placeholder", "title", "aria-label", "alt") and value]

    def handle_endtag(self, tag): self.hidden = self.hidden and tag not in ("script", "style", "title")
    def handle_data(self, data): self.texts += [] if self.hidden else re.findall(r"[^\W\d_]+", data)


class Languages(unittest.TestCase):
    def test_no_translation_is_missing(self):
        for language, texts in LANGUAGES.items():
            for section in SECTIONS:
                with self.subTest(language=language, section=section):
                    # How many forms a text has depends on the language, so only the plural is compared.
                    self.assertEqual(*({name for name in content[section] if not name.endswith("_one")} for content in (texts, GERMAN)))
                    self.assertEqual({name.removesuffix("_one") for name in texts[section]} - set(texts[section]), set(), "A singular without its plural")
                    self.assertTrue(all("".join(text).strip() for text in texts[section].values()))

    def test_every_language_has_its_own_flag(self):
        flags = [texts.get("flag", "") for texts in LANGUAGES.values()]  # A forgotten one would be the English one.
        self.assertEqual(len(set(flags)), len(LANGUAGES))
        for flag in flags: self.assertRegex(flag, "^[\U0001F1E6-\U0001F1FF]{2}$")

    def test_gaps_are_the_same_in_all_languages(self):
        for language, texts in LANGUAGES.items():
            for section in SECTIONS:
                for name, text in texts[section].items():
                    with self.subTest(language=language, text=f"{section}.{name}"):
                        wanted = gaps(GERMAN[section][name.removesuffix("_one")])  # "every day" needs no number.
                        self.assertIn(gaps(text), [wanted, wanted - {"count"}] if name.endswith("_one") else [wanted])

    def test_dates_are_unambiguous(self):
        usual = {"de": "02.01.2027", "en": "2 Jan 2027", "fr": "02/01/2027", "it": "02/01/2027", "es": "02/01/2027", "nl": "02-01-2027", "ja": "2027年1月2日", "ko": "2027년 1월 2일"}
        for language, texts in LANGUAGES.items():
            with self.subTest(language):
                parts = gaps(texts["date"])
                self.assertEqual([len(parts & part) for part in ({"d", "dd"}, {"m", "mm", "month"}, {"yyyy"})] + [len(parts)], [1, 1, 1, 3])
                if "month" in parts: self.assertEqual(len(set(texts["months"])), 12)
                written = lookup.day(language, date(2027, 1, 2)); self.assertEqual(written, usual.get(language, written))

    def test_the_web_interface_has_no_texts_of_its_own(self):
        page = Page(); script = PAGE[PAGE.index("</main><script>"):]
        self.assertEqual(set(page.texts), {"FoodStock", "Test"})  # Only on the branch "test".
        called = page.names | set(re.findall(r"\bt\('(\w+)'[,)]", script)); self.assertEqual(called - set(GERMAN["web"]), set(), "Without a text")
        # Some names are chosen or put together, like 'status_'+s. For these, it is enough that they appear at all.
        quoted = re.findall(r"'(\w+)'", script); used = called | {name for name in GERMAN["web"] if name in quoted or any(name.startswith(start) for start in quoted if start.endswith("_"))}
        self.assertEqual({name for name in GERMAN["web"] if not name.endswith("_one")} - used, set(), "Not used any more")
        code = re.sub(r"(?<![:'])//.*", "", script)  # Comments are German.
        self.assertEqual([part for part in re.findall(r"[\w„“–]*[äöüÄÖÜß„“]\w*", code)], ["Stück"], "Only the default unit, it is stored like this")


class Lookup(unittest.TestCase):
    def test_the_language_follows_the_header(self):
        for wanted, language in {
            "": "de", "en": "en", "EN-gb": "en", "en-US,en;q=0.9,de;q=0.5": "en", "de-AT, en;q=0.9": "de", "pt-BR,pt;q=0.9,en;q=0.8": "en", "de;q=0.2, en;q=0.7": "en",
            "en;q=0, de": "de", "en;q=0": "de", "pt": "de", "*": "de", "x" * 5000: "de", ",;q=,": "de", "en;q=abc": "en",
        }.items():
            with self.subTest(wanted[:40]): self.assertEqual(lookup.best_language(wanted), language)

    def test_a_gap_is_filled_in_english_and_then_in_german(self):
        german, english = {"a": {"x": "x de", "y": "y de", "z": "z de", "z_one": "z eins"}, "date": "{dd}.{mm}.{yyyy}"}, {"a": {"x": "x en", "y": "y en"}, "date": "{d} {month}", "months": ["Jan"]}
        own = lookup.completed(lookup.completed({"a": {"x": "x fr"}}, english), german)
        self.assertEqual(own, {"a": {"x": "x fr", "y": "y en", "z": "z de", "z_one": "z eins"}, "date": "{d} {month}", "months": ["Jan"]})
        self.assertNotIn("months", lookup.completed({"a": {}, "date": "{dd}/{mm}/{yyyy}"}, english), "Months without a use")
        self.assertEqual(lookup.completed({"a": {"z": "z ja"}}, german)["a"], {"x": "x de", "y": "y de", "z": "z ja"}, "A singular from another language")

    def test_a_huge_header_does_not_stop_the_server(self):
        started = time.perf_counter()
        for wanted in ("," * 5_000_000, "xx;q=0.5," * 500_000, "fr" + "," * 5_000_000): lookup.best_language(wanted)
        self.assertLess(time.perf_counter() - started, 0.5)
        self.assertEqual((lookup.best_language("fr" + "," * 5_000_000), lookup.best_language("," * 5_000_000 + "fr")), ("fr", "de"))

    def test_the_language_of_the_log_is_an_option(self):
        for option, text in {"en": "Database: ready", "de": "Datenbank: bereit", "": "Datenbank: bereit", "null": "Datenbank: bereit"}.items():
            with self.subTest(option), patch.dict(os.environ, {"FOODSTOCK_LANGUAGE": option}): self.assertEqual(lookup.log_text("database_ready"), text)


class Code(unittest.TestCase):
    """Nobody notices a text without a translation in a German installation."""
    SOURCES = {file.name: file.read_text(encoding="utf-8") for file in APP.glob("*.py")}

    def test_only_what_is_stored_or_read_by_programs_is_german(self):
        stored = {
            "Stück", "verbraucht", "eingelagert", "Fehlmenge beim Einlagern ausgebucht", "schon vor dem Einlagern entnommen", "Fehlmenge mit der neuen Packung verrechnet", ", Fehlmenge ausgeglichen",
            "Zusammengeführt mit „", "schon vor dem Zusammenführen entnommen", "Fehlmenge beim Zusammenführen verrechnet", "Auslagerung rückgängig gemacht", "danach schon entnommen", "Fehlmenge mit der zurückgelegten Packung verrechnet",
        }
        home_assistant = {"produkte", "menge", "einheit", "tage", "weitere", "termin", "aufgaben", "_abgelaufen", "_bald_ablaufend", "_einkaufsliste", "_bestand", "_wartung_faellig", "_wartung_bald"}
        def words(texts: dict) -> set[str]: return {word for section in texts.values() for text in (section.values() if isinstance(section, dict) else [section]) for word in re.findall(r"[a-zäöüß]{4,}", str(text).lower())}
        german, found = words(GERMAN) - words(LANGUAGES["en"]) - {"administrators"}, set()
        for source in self.SOURCES.values():
            tree = ast.parse(source); comments = {id(node.value) for node in ast.walk(tree) if isinstance(node, ast.Expr)}
            texts = {node.value for node in ast.walk(tree) if isinstance(node, ast.Constant) and isinstance(node.value, str) and id(node) not in comments and "(?" not in node.value}
            found |= {text for text in texts if re.search("[äöüßÄÖÜ„]", text) or german & set(re.findall(r"[a-zäöüß]{4,}", text.lower()))}
        self.assertEqual(found, stored | home_assistant)

    def test_every_error_has_a_code_with_a_text(self):
        source = self.SOURCES["main.py"]
        self.assertNotRegex(source, r"raise (HTTPException|FrameworkError)\(", "Use Refused")
        calls = [(node.func.id, node.args) for node in ast.walk(ast.parse(source)) if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in ("Refused", "unique", "waiting") and len(node.args) > 1]
        def choices(node: ast.AST) -> list[ast.AST]: return [*choices(node.body), *choices(node.orelse)] if isinstance(node, ast.IfExp) else [node]
        codes = {choice.value for _, arguments in calls for choice in choices(arguments[1]) if isinstance(choice, ast.Constant)}
        codes |= {code for both in main.LOCKABLE.values() for code in both} | set(main.FRAMEWORK_CODES.values()) | set(re.findall(r'"errors\.(\w+)"', source))
        self.assertEqual(codes ^ set(GERMAN["errors"]), {"unknown_address", "method_not_allowed"}, "Only these two keep the English text of the framework")
        for section, used in (("log", r'log_text\("(\w+)"'), ("problems", r'ValueError\("(\w+)"\)')):
            names = {name for text in self.SOURCES.values() for name in re.findall(used, text)}
            self.assertEqual(names - set(GERMAN[section]), set())
            if section == "log": self.assertEqual(set(GERMAN[section]), names, "Not used any more")

    def test_the_documentation_lists_every_code(self):
        documentation = (APP.parent.parent.parent / "docs" / "05-api.md").read_text(encoding="utf-8")
        self.assertEqual(set(re.findall(r"^\| \d+ \| `(\w+)` \|", documentation, re.M)), set(GERMAN["errors"]) | {"unknown_address", "method_not_allowed", "invalid_input"})


class Answers(unittest.TestCase):
    """The same requests in every language, and without one as older apps send them."""
    PASSWORD = "only-for-tests"

    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(main.app); cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = "Bearer " + cls.http.post("/auth/token", data={"username": "tester", "password": cls.PASSWORD}).json()["access_token"]

    @classmethod
    def tearDownClass(cls): cls._context.__exit__(None, None, None); engine.dispose()

    def ask(self, method, path, language=None, headers=None, **options):
        answer = self.http.request(method, path, headers={**(headers or {}), **({"Accept-Language": language} if language else {})}, **options)
        self.assertEqual(answer.headers["content-language"], language or "de"); self.assertIn("Accept-Language", answer.headers["vary"])
        return answer

    def test_the_answer_has_the_language_of_the_request(self):
        for language in (None, *LANGUAGES):
            with self.subTest(language):
                answer = self.ask("GET", "/products/999999", language)
                self.assertEqual((answer.status_code, answer.json()), (404, {"detail": LANGUAGES[language or "de"]["errors"]["product_not_found"], "code": "product_not_found"}))

    def test_what_the_framework_refuses_has_a_code_too(self):
        for path, method, status, text, code in (("/nowhere", "GET", 404, "Not Found", "unknown_address"), ("/products", "DELETE", 405, "Method Not Allowed", "method_not_allowed")):
            for language in (None, *LANGUAGES):
                with self.subTest(path, language=language):  # The app recognizes an older server by this text.
                    answer = self.ask(method, path, language); self.assertEqual((answer.status_code, answer.json()), (status, {"detail": text, "code": code}))
        for language in (None, *LANGUAGES):
            with self.subTest("not logged in", language=language):
                answer = self.ask("GET", "/products", language, auth=lambda request: request.headers.pop("Authorization") and request)
                text = LANGUAGES[language]["errors"]["not_logged_in"] if language else "Not authenticated"
                self.assertEqual((answer.status_code, answer.json(), answer.headers["www-authenticate"]), (401, {"detail": text, "code": "not_logged_in"}, "Bearer"))

    def test_a_refused_login_never_tells_whether_the_user_exists(self):
        self.http.post("/users", json={"username": "locked-out", "password": self.PASSWORD}); user = next(u["id"] for u in self.http.get("/users").json() if u["username"] == "locked-out")
        self.http.patch(f"/users/{user}", json={"active": False}); self.addCleanup(main._failures.clear)
        for language in (None, *LANGUAGES):
            with self.subTest(language):
                main._failures.clear()  # Otherwise the sixth language would have to wait a minute.
                answers = [self.ask("POST", "/auth/token", language, data=data) for data in ({"username": "tester", "password": "wrong"}, {"username": f"nobody-{language}", "password": "wrong"}, {"username": "locked-out", "password": "wrong"})]
                expected = {"detail": LANGUAGES[language or "de"]["errors"]["login_failed"], "code": "login_failed"}
                self.assertEqual([(answer.status_code, answer.json(), answer.headers["content-length"]) for answer in answers], [(401, expected, answers[0].headers["content-length"])] * 3)

    def test_invalid_input_is_explained(self):
        for language, text in {None: "Name fehlt, Sollbestand darf höchstens 100000 sein", "en": "Name is missing, Minimum stock must be at most 100000"}.items():
            with self.subTest(language):
                answer = self.ask("POST", "/products", language, json={"minimum_stock": 100001}); self.assertEqual((answer.status_code, answer.json()), (422, {"detail": text, "code": "invalid_input"}))
        for language in LANGUAGES:
            with self.subTest(language):
                answer = self.ask("POST", "/products", language, {"Content-Type": "application/json"}, content="{"); self.assertEqual((answer.status_code, answer.json()), (422, {"detail": LANGUAGES[language]["errors"]["unreadable_request"], "code": "unreadable_request"}))

    def test_quantities_and_dates_are_written_as_usual(self):
        product = self.http.post("/products", json={"name": "Tea"}).json(); self.assertEqual(product["unit"], "Stück")
        today = date.today(); self.http.post("/inventory", json={"product_id": product["id"], "quantity": 1, "expiration_date": str(today + timedelta(days=1))})
        package = next(row["id"] for row in self.http.get("/inventory").json() if row["product_id"] == product["id"])
        for language, text in {None: "In dieser Packung ist nicht genug: 1 Stück vorhanden, 2 angefordert", "en": "There is not enough in this package: 1 pc available, 2 requested"}.items():
            with self.subTest(language): self.assertEqual(self.ask("POST", f"/products/{product['id']}/consume", language, json={"quantity": 2, "inventory_id": package}).json(), {"detail": text, "code": "package_too_small"})
        prompts = {language: self.ask("GET", "/ai/prompt", language).json()["prompt"] for language in (None, *LANGUAGES)}
        self.assertEqual(prompts[None], prompts["de"]); self.assertEqual(len(set(prompts.values())), len(LANGUAGES))
        self.assertIn(f"- Tea, 1 Stück, MHD {today + timedelta(days=1):%d.%m.%Y} (Dringend)\n", prompts["de"])
        self.assertIn(f"- Tea, 1 pc, best before {lookup.day('en', today + timedelta(days=1))} (urgent)\n", prompts["en"])
        self.assertEqual([self.ask("GET", "/inventory", language).json() for language in LANGUAGES], [self.http.get("/inventory").json()] * len(LANGUAGES), "Data is never translated")

    def test_the_web_interface_gets_all_languages(self):
        answer = self.http.get("/ui/texts.js"); self.assertEqual(answer.headers["content-type"].split(";")[0], "text/javascript")
        given = json.loads(answer.text.removeprefix("const LANGUAGES="))
        self.assertEqual({language: (texts["name"], texts["flag"], texts["web"]) for language, texts in given.items()}, {language: (texts["name"], texts["flag"], {**texts["web"]}) for language, texts in LANGUAGES.items()})
        self.assertFalse({name for texts in given.values() for name in texts} - {"name", "flag", "date", "months", "units", "web"}, "The log is nobody's business")


if __name__ == "__main__":
    unittest.main()
