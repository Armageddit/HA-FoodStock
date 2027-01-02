"""Every text a user can see, one file per language in the folder languages.

Another language only needs another file, named after the first part of its tag. What a file lacks
appears in English, and what that lacks too in German. German is also the default.
"""
import json
import os
import re
from datetime import date
from pathlib import Path
from typing import NamedTuple

DEFAULT, SECOND = "de", "en"


class Amount(NamedTuple):
    """A quantity with its unit. Only the default unit is translated, and only within sentences: it is stored and delivered as it is."""
    number: int
    unit: str


def read(file: Path) -> dict:
    """Read a language. Texts with several lines are written as a list."""
    content = json.loads(file.read_text(encoding="utf-8"))
    return {section: {name: "\n".join(text) if isinstance(text, list) else text for name, text in texts.items()} if isinstance(texts, dict) else texts for section, texts in content.items()}
def completed(own: dict, other: dict) -> dict:
    """Fill the gaps of a language with another one. Singular and plural stay together, they never come from two languages."""
    def section(name: str) -> dict: texts = own.get(name, {}); return {key: text for key, text in other[name].items() if key.removesuffix("_one") not in texts} | texts
    # A date and its months belong together too.
    return {name: value for name, value in other.items() if name != "months" or "date" not in own} | own | {name: section(name) for name, texts in other.items() if isinstance(texts, dict)}


_files = {file.stem: read(file) for file in sorted((Path(__file__).parent / "languages").glob("*.json"))}
LANGUAGES = {language: own if language == DEFAULT else completed(completed(own, _files[SECOND]), _files[DEFAULT]) for language, own in _files.items()}


def best_language(wanted: str) -> str:
    """Choose by the header Accept-Language, for example "en-US,en;q=0.9,de;q=0.5". German if it names none of ours."""
    def weight(entry: str) -> float: found = re.search(r";\s*q\s*=\s*([01](?:\.[0-9]*)?)\s*$", entry); return float(found[1]) if found else 1
    # Anyone can send this header, and sorting one of several megabytes would stop the whole server for seconds.
    entries = sorted(wanted[:500].split(","), key=weight, reverse=True)  # Entries with the same weight keep their order.
    return next((language for entry in entries if weight(entry) and (language := re.split(r"[-_;\s]", entry.strip().lower())[0]) in LANGUAGES), DEFAULT)
def own_language() -> str:
    """The language for everything that no request asks for: an option of the add-on."""
    language = os.getenv("FOODSTOCK_LANGUAGE", ""); return language if language in LANGUAGES else DEFAULT


def day(language: str, value: date) -> str:
    """Write a date as usual in the language. English has the name of the month, because 01/02 could be both there."""
    texts = LANGUAGES[language]
    return texts["date"].format(d=value.day, dd=f"{value.day:02}", m=value.month, mm=f"{value.month:02}", yyyy=f"{value.year:04}", month=texts["months"][value.month - 1] if "months" in texts else "")
def amount(language: str, value: Amount) -> str:
    units = LANGUAGES[language]["units"]; plural = units.get(value.unit, value.unit)
    return f"{value.number} {units.get(f'{value.unit}_one', plural) if value.number == 1 else plural}"
def shown(language: str, value: object) -> object:
    if isinstance(value, Amount): return amount(language, value)
    return day(language, value) if isinstance(value, date) else value


def text(language: str, name: str, /, **values) -> str:
    """Return a text like "errors.barcode_taken". With `count=1`, its singular "…_one" is used if there is one."""
    section, key = name.split("."); texts = LANGUAGES[language][section]
    if values.get("count") == 1 and f"{key}_one" in texts: key = f"{key}_one"
    return texts[key].format(**{gap: shown(language, value) for gap, value in values.items()})
def log_text(name: str, /, **values) -> str: return text(own_language(), f"log.{name}", **values)
