"""Small calculations without database or network."""
import re
from calendar import monthrange
from datetime import date, timedelta

MAX_PACKAGE_SIZE = 1000
MAX_TEXT = 300  # Texts come from Open Food Facts, where everybody can write. The patterns need much longer for very long ones.
# "6 x 1,5 l", also nested as in "4 x 6 x 0,33 l". A number has to follow, "10 x" alone says nothing, and "10 x 15 cm" is a format.
_TIMES = re.compile(r"(?<![\w.,])((?:[0-9]{1,4}\s*[x×*]\s*)++)(?=[0-9])(?![0-9.,]+\s*[cm]?m\b)", re.IGNORECASE)
# "10 Stück", "10 frische Eier", "6er Pack", "Eier 10er". Bags or capsules are left out: nobody takes them out of stock one by one.
_COUNTED = re.compile(r"(?<![\w.,])([0-9]{1,4})(?:"
                      r"\s*(?:stücke?|stueck|stck|stk|pcs|pieces?|eggs|œufs|oeufs|flaschen|dosen|(?:[a-zäöüß][\w-]*-|[a-zäöüß]{3,}|(?:bio|frische|braune|weiße|bunte|kleine|große|(?:hart)?gekochte)\s)?eier)(?![\w-])"
                      r"|\s*st\.?(?=\s*(?:$|[,;)]))"
                      r"|\s*er(?:[\s-]*(?:pack|packung|karton|kiste|kasten|träger|tray|eier)(?!\w)|(?=\s*(?:$|[,;)]))))", re.IGNORECASE)


def next_due(done: date, count: int, unit: str) -> date:
    """Return the day on which a job is due again. At the end of a month it never slips into the next one."""
    if unit in ("day", "week"): return done + timedelta(days=count * (7 if unit == "week" else 1))
    years, month = divmod(done.month - 1 + count * (12 if unit == "year" else 1), 12)
    return date(done.year + years, month + 1, min(done.day, monthrange(done.year + years, month + 1)[1]))


def pieces(*texts: str | None) -> int | None:
    """Read the number of pieces in a package from texts like "6 x 1,5 l" or "10 Stück". None if there is no clear number above 1."""
    for text in texts:
        text, found = (text or "")[:MAX_TEXT], set()
        for match in _TIMES.finditer(text):
            product = 1
            for number in re.findall(r"[0-9]+", match[1]): product *= int(number)
            counted = _COUNTED.match(text[match.end():])  # "2 x 10 Stück" are 20.
            if counted: product *= int(counted[1]); text = text[:match.end()] + " " * counted.end() + text[match.end() + counted.end():]
            found.add(product)
        found |= {int(match[1]) for match in _COUNTED.finditer(text)}
        found = {number for number in found if 1 < number <= MAX_PACKAGE_SIZE}
        if len(found) == 1: return found.pop()
    return None
