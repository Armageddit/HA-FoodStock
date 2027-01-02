"""Run from backend/foodstock: python -m unittest discover tests

Uses a temporary SQLite database.
"""
import os
import tempfile
import unittest
from base64 import urlsafe_b64encode
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from hashlib import scrypt
from unittest.mock import patch

_tmp = tempfile.TemporaryDirectory()
os.environ.update(
    DATABASE_URL=f"sqlite:///{_tmp.name}/test.db",
    FOODSTOCK_DATA_DIR=_tmp.name,
    JWT_SECRET="only-for-tests-" + "x" * 32,
    INITIAL_ADMIN_USERNAME="tester",
    INITIAL_ADMIN_PASSWORD="only-for-tests",
)

import jwt  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app import main  # noqa: E402
from app.database import SessionLocal, engine  # noqa: E402
from app.models import User  # noqa: E402

PASSWORD = "only-for-tests"
WRONG = "Benutzername oder Passwort ungültig"


class Login(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(main.app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = "Bearer " + cls.http.post("/auth/token", data={"username": "tester", "password": PASSWORD}).json()["access_token"]
        cls.numbers = iter(range(1000))

    @classmethod
    def tearDownClass(cls):
        cls._context.__exit__(None, None, None)

    def setUp(self):
        main._failures.clear()
        self.clock = 1000.0
        clock = patch("app.main.monotonic", lambda: self.clock)
        clock.start(); self.addCleanup(clock.stop)

    def user(self, **fields):
        name = f"person{next(self.numbers)}"
        response = self.http.post("/users", json={"username": name, "password": PASSWORD, **fields})
        self.assertEqual(response.status_code, 201, response.text)
        return response.json()["id"], name

    def login(self, name, password=PASSWORD, http=None):
        return (http or self.http).post("/auth/token", data={"username": name, "password": password})

    def token(self, name, password=PASSWORD): return self.login(name, password).json()["access_token"]
    def status(self, token): return self.http.get("/auth/me", headers={"Authorization": f"Bearer {token}"}).status_code
    def change(self, user_id, **fields): return self.http.patch(f"/users/{user_id}", json=fields)

    def test_many_wrong_passwords_are_slowed_down(self):
        _, name = self.user()
        for _ in range(5):
            answer = self.login(name, "wrong")
            self.assertEqual((answer.status_code, answer.json()["detail"]), (401, WRONG))
            self.clock += 5
        # Blocked now, even the right password is not checked any more.
        with patch("app.main.verify_password") as verify: answer = self.login(name)
        self.assertEqual((answer.status_code, answer.json()["detail"]), (429, "Zu viele Anmeldeversuche. Bitte in 36 Sekunden noch einmal versuchen."))
        self.assertEqual(answer.headers["Retry-After"], "36")
        verify.assert_not_called()
        # Asking again does not prolong the pause.
        self.clock += 36
        self.assertEqual(self.login(name).status_code, 200)
        self.assertEqual(main._failures, {})

    def test_the_brake_never_locks_out_others(self):
        (_, attacked), (_, other) = self.user(), self.user()
        for _ in range(6): answer = self.login(attacked, "wrong")
        self.assertEqual(answer.status_code, 429)
        self.assertEqual(self.login(other).status_code, 200)
        other_device = TestClient(main.app, client=("192.0.2.7", 50000))
        self.assertEqual(self.login(attacked, http=other_device).status_code, 200)
        self.assertEqual(self.login(attacked).status_code, 429)

    def test_successful_logins_do_not_count(self):
        _, name = self.user()
        for _ in range(20):
            self.assertEqual(self.login(name, "wrong").status_code, 401)
            self.assertEqual(self.login(name).status_code, 200)

    def test_simultaneous_logins_count_only_if_they_are_wrong(self):
        _, name = self.user()
        with ThreadPoolExecutor(12) as workers, patch("app.main.LOCK_SECONDS", 60):  # On a busy machine, the last one waits for more than 4 seconds.
            def together(*passwords): return Counter(a.status_code for a in workers.map(lambda password: self.login(name, password), passwords))
            self.assertEqual(together(*[PASSWORD] * 12), {200: 12})
            for _ in range(4): self.login(name, "wrong")
            self.assertEqual(together(*[PASSWORD] * 12), {200: 12})
            # Sent all at once, still only five wrong ones are checked.
            with patch("app.main.verify_password", wraps=main.verify_password) as verify: self.assertEqual(together(*["wrong"] * 12), {401: 5, 429: 7})
            self.assertEqual(verify.call_count, 5)
        self.assertEqual(main._checking, set())

    def test_a_failure_of_the_server_does_not_block_the_next_login(self):
        _, name = self.user(); http = TestClient(main.app, raise_server_exceptions=False)
        self.login(name, "wrong")
        with patch("app.main.verify_password", side_effect=RuntimeError): self.assertEqual(self.login(name, http=http).status_code, 500)
        self.assertEqual((main._checking, [len(times) for times in main._failures.values()]), (set(), [1]))
        self.assertEqual(self.login(name).status_code, 200)

    def test_old_attempts_are_forgotten(self):
        for number in range(8): self.login(f"unknown{number}", "wrong")
        self.assertEqual(len(main._failures), 8)
        self.clock += main.LOGIN_PAUSE_SECONDS
        self.login("another", "wrong")
        self.assertEqual(len(main._failures), 1)

    def test_unknown_and_inactive_users_take_as_long_as_a_wrong_password(self):
        user_id, name = self.user()
        self.change(user_id, active=False)
        for who in ("does-not-exist", name):
            with patch("app.main.scrypt", wraps=scrypt) as work:
                answer = self.login(who)
            self.assertEqual((answer.status_code, answer.json()["detail"]), (401, WRONG))
            self.assertEqual(work.call_count, 1)
            self.assertEqual({k: v for k, v in work.call_args.kwargs.items() if k != "salt"}, {"n": 2**14, "r": 8, "p": 1, "dklen": 32})

    def test_a_new_password_ends_all_sessions(self):
        user_id, name = self.user()
        first, second = self.token(name), self.token(name)
        self.assertEqual((self.status(first), self.status(second)), (200, 200))
        self.assertEqual(self.change(user_id, role="admin").status_code, 200)
        self.assertEqual(self.status(first), 200)
        self.assertEqual(self.change(user_id, password="another-password").status_code, 200)
        answer = self.http.get("/auth/me", headers={"Authorization": f"Bearer {first}"})
        self.assertEqual((answer.status_code, answer.json()["detail"]), (401, "Das Passwort wurde geändert, bitte neu anmelden"))
        self.assertEqual(self.status(second), 401)
        self.assertEqual(self.status(self.token(name, "another-password")), 200)

    def test_sessions_from_before_the_update_stay_valid_until_the_password_changes(self):
        user_id, name = self.user()
        salt = bytes(range(16))  # As stored by 1.0.3.
        old_hash = "scrypt$16384$8$1$%s$%s" % (urlsafe_b64encode(salt).decode(), urlsafe_b64encode(scrypt(PASSWORD.encode(), salt=salt, n=2**14, r=8, p=1, dklen=32)).decode())
        with SessionLocal() as db:
            db.get(User, user_id).password_hash = old_hash; db.commit()
        old_token = jwt.encode({"sub": str(user_id), "role": "user", "exp": datetime.now(timezone.utc) + timedelta(hours=1)}, main.JWT_SECRET, algorithm="HS256")
        self.assertEqual(self.status(old_token), 200)
        new_token = self.token(name)
        self.assertEqual((self.status(new_token), self.status(old_token)), (200, 200))
        self.change(user_id, password=PASSWORD)
        self.assertEqual((self.status(new_token), self.status(old_token)), (401, 401))
        self.assertEqual(self.status(self.token(name)), 200)

    def test_odd_marks_and_hashes_are_refused(self):
        user_id, _ = self.user()
        for mark in ("", "0" * 16, 5, ["x"], "ä", True):
            token = jwt.encode({"sub": str(user_id), "pwd": mark, "exp": datetime.now(timezone.utc) + timedelta(hours=1)}, main.JWT_SECRET, algorithm="HS256")
            self.assertEqual(self.status(token), 401, mark)
        with SessionLocal() as db:
            db.get(User, user_id).password_hash = "$2b$12$bcrypt"; db.commit()
        token = jwt.encode({"sub": str(user_id), "exp": datetime.now(timezone.utc) + timedelta(hours=1)}, main.JWT_SECRET, algorithm="HS256")
        self.assertEqual(self.status(token), 401)

    def test_admins_keep_their_own_rights(self):
        user_id, name = self.user(role="admin")
        mine = {"Authorization": f"Bearer {self.token(name)}"}
        for fields, message in (({"role": "user"}, "Die eigenen Administratorrechte können nicht entfernt werden"), ({"active": False}, "Der eigene Benutzer kann nicht deaktiviert werden")):
            answer = self.http.patch(f"/users/{user_id}", json={**fields, "password": "another-password"}, headers=mine)
            self.assertEqual((answer.status_code, answer.json()["detail"]), (422, message))
        self.assertEqual(self.http.patch(f"/users/{user_id}", json={"role": "admin"}, headers=mine).json()["role"], "admin")
        self.assertEqual(self.http.get("/users", headers=mine).status_code, 200)
        self.assertEqual(self.change(user_id, role="user").json()["role"], "user")  # Another administrator may do it.

    def start(self, name, password, reset="false"):
        """Start the add-on again with this administrator in its configuration."""
        with patch.dict(os.environ, INITIAL_ADMIN_USERNAME=name, INITIAL_ADMIN_PASSWORD=password, RESET_ADMIN_PASSWORD=reset), patch("app.main.homeassistant.start"): main.startup()

    def names(self, name): return [u["username"] for u in self.http.get("/users").json() if u["username"].strip().lower() == name.lower()]

    def test_capital_letters_and_spaces_around_the_name_do_not_matter(self):
        _, name = self.user()
        for typed in (name, name.capitalize(), name.upper(), f"{name} ", f" {name}"): self.assertEqual(self.login(typed).status_code, 200, typed)
        for typed in (name[:-1], f"{name}x", f"{name[:3]} {name[3:]}", "%", "_" * len(name), ""): self.assertNotEqual(self.login(typed).status_code, 200, typed)
        # Another spelling is not another chance to guess the password.
        for typed in (name, name.upper(), f"{name} ", name.capitalize(), f" {name}"): self.assertEqual(self.login(typed, "wrong").status_code, 401)
        self.assertEqual(self.login(name.title()).status_code, 429)

    def stored(self, *users):
        """Users that older versions could have stored."""
        with SessionLocal() as db:
            for name, password in users: db.add(User(username=name, password_hash=main.hash_password(password)))
            db.commit()

    def test_names_that_differ_only_in_capital_letters_stay_different_users(self):
        self.stored(("Twin", "first-password"), ("twin", "second-password"))
        self.assertEqual([self.login(*who).status_code for who in (("Twin", "first-password"), ("twin", "second-password"), ("twin ", "second-password"), ("Twin", "second-password"), ("TWIN", "first-password"))], [200, 200, 200, 401, 401])
        main._failures.clear()
        # The own login does not give more chances to guess the password of the other one.
        answers = []
        for _ in range(4): answers += [self.login("Twin", "wrong").status_code for _ in range(3)]; self.assertEqual(self.login("twin", "second-password").status_code, 200)
        self.assertEqual(Counter(answers), {401: 5, 429: 7})

    def test_a_waiting_login_occupies_no_connection(self):
        """Otherwise many logins at once would use up all connections and wait for each other."""
        _, name = self.user(); used = []
        def spy(original): return lambda *args, **fields: (used.append(engine.pool.checkedout()), original(*args, **fields))[1]
        with patch("app.main.login_attempt", spy(main.login_attempt)), patch("app.main.Token", spy(main.Token)): self.assertEqual(self.login(name).status_code, 200)
        self.assertEqual(used, [0, 0])

    def test_new_users_need_a_clearly_different_name(self):
        _, name = self.user()
        for other in (name, name.upper()):
            answer = self.http.post("/users", json={"username": other, "password": PASSWORD})
            self.assertEqual((answer.status_code, answer.json()["detail"]), (409, "Benutzername existiert bereits"))

    def test_umlauts_and_unusual_spaces_work_with_every_database(self):
        names = ("Österreich", "İpek", "ΑΣ", "Weiß", "Tab\t", "Fest\u00a0")
        self.stored(*((name, PASSWORD) for name in names))
        for name in names:
            for typed in (name, name.strip(), f" {name.strip()} "): self.assertEqual(self.login(typed).status_code, 200, repr(typed))
            self.start(name, PASSWORD); self.start(name.strip(), PASSWORD, "true")
            self.assertEqual(len([u for u in self.http.get("/users").json() if u["username"].strip() == name.strip()]), 1, repr(name))
        for typed in ("österreich", "ÖSTERREICH", "ας"): self.assertEqual(self.login(typed).status_code, 200, typed)
        self.assertEqual(self.login("Weiss").status_code, 401)  # Another name, not another spelling.

    def test_an_administrator_from_the_configuration_can_log_in_however_the_name_was_typed(self):
        self.start(" Konfig ", PASSWORD)
        self.assertEqual(self.names("konfig"), ["Konfig"])
        for typed in ("Konfig", "konfig", "konfig "): self.assertEqual(self.login(typed).status_code, 200, typed)
        self.start("konfig", PASSWORD)
        self.assertEqual(self.names("konfig"), ["Konfig"])
        # Until 1.0.5 the spaces were stored too.
        self.stored(("Alt ", PASSWORD))
        for typed in ("Alt ", "Alt", "alt"): self.assertEqual(self.login(typed).status_code, 200, typed)

    def test_the_password_in_the_configuration_replaces_the_old_one_only_if_asked(self):
        user_id, name = self.user()
        session = self.token(name)
        for reset in ("false", "null", ""): self.start(name, "forgotten-password", reset)
        self.assertEqual((self.login(name).status_code, self.login(name, "forgotten-password").status_code), (200, 401))
        self.start(name, "", "true")  # Nothing to set.
        self.start(name, PASSWORD, "true")  # Already the password, nobody has to log in again.
        self.assertEqual(self.status(session), 200)
        self.change(user_id, active=False)
        self.start(name.upper(), "forgotten-password", "true")
        self.assertEqual((self.status(session), self.login(name).status_code), (401, 401))
        token = self.token(name, "forgotten-password")
        self.assertEqual(self.http.get("/users", headers={"Authorization": f"Bearer {token}"}).status_code, 200)
        self.assertEqual(self.names(name), [name])
        with self.assertRaisesRegex(RuntimeError, "mindestens 12 Zeichen"): self.start(name, "too-short", "true")
        self.assertEqual(self.login(name, "forgotten-password").status_code, 200)


if __name__ == "__main__":
    unittest.main()
