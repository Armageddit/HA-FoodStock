"""Run from backend/foodstock: python -m unittest discover tests

Replaces the database connection and the clock. The messages are those of PostgreSQL 16 and psycopg 3.
"""
import os
import tempfile
import unittest
from unittest.mock import MagicMock, Mock, patch

_tmp = tempfile.TemporaryDirectory()
os.environ["DATABASE_URL"] = f"sqlite:///{_tmp.name}/test.db"

from sqlalchemy.engine import make_url  # noqa: E402
from sqlalchemy.exc import DBAPIError, OperationalError  # noqa: E402

from app import database  # noqa: E402

SERVER = 'connection failed: connection to server at "172.30.33.3", port 5432 failed: '
STARTING = SERVER + "FATAL:  the database system is starting up"
REFUSED = SERVER + "Connection refused\n\tIs the server running on that host and accepting TCP/IP connections?"
UNKNOWN_HOST = "failed to resolve host '77b2833f-timescaledb': [Errno -2] Name or service not known"


class Waiting(unittest.TestCase):
    def wait(self, *problems):
        """Fail with each problem in turn, then connect. Repeats the last one if it is followed by "...". Returns the seconds waited."""
        self.clock, self.attempts = 0.0, 0
        def connect():
            self.attempts += 1
            endless = problems[-1:] == ("...",)
            texts = problems[:-1] if endless else problems
            if self.attempts <= len(texts) or endless: raise OperationalError("", {}, Exception(texts[min(self.attempts, len(texts)) - 1]))
            return Mock()
        def sleep(seconds): self.clock += seconds
        engine = Mock(connect=connect, url=make_url("postgresql+psycopg://geheimnutzer:geheimwort@db/foodstock"))
        with patch.multiple(database, engine=engine, sleep=sleep, monotonic=lambda: self.clock):
            database.wait_until_ready()
        return self.clock

    def test_waits_with_one_log_line_until_the_database_is_ready(self):
        with self.assertNoLogs("uvicorn.error"): self.assertEqual(self.wait(), 0)
        with self.assertLogs("uvicorn.error") as logs:
            self.assertEqual(self.wait(UNKNOWN_HOST, REFUSED, REFUSED, STARTING), 4 * database.RETRY_SECONDS)
        self.assertEqual([line.split(": ", 1)[0].split(":")[0] for line in logs.output], ["WARNING", "INFO"])

    def test_gives_up_after_two_minutes_with_the_reason(self):
        with self.assertLogs("uvicorn.error") as logs, self.assertRaisesRegex(RuntimeError, "seit 120 Sekunden nicht erreichbar.*Connection refused"):
            self.wait(REFUSED, "...")
        self.assertEqual((self.clock, len(logs.output)), (120, 1))

    def test_wrong_settings_are_reported_at_once(self):
        for problem, message in (
            (SERVER + 'FATAL:  password authentication failed for user "geheimnutzer"', "lehnt die Anmeldung ab"),
            (SERVER + 'FATAL:  Passwort-Authentifizierung für Benutzer »geheimnutzer« fehlgeschlagen', "lehnt die Anmeldung ab"),
            (SERVER + "fe_sendauth: no password supplied", "lehnt die Anmeldung ab"),
            (SERVER + 'FATAL:  role "geheimnutzer" does not exist', "lehnt die Anmeldung ab"),
            (SERVER + 'FATAL:  no pg_hba.conf entry for host "172.30.33.4", user "geheimnutzer", database "foodstock", no encryption', "lehnt die Anmeldung ab"),
            (SERVER + 'FATAL:  database "foodstock" does not exist', "Die Datenbank foodstock gibt es"),
        ):
            with self.subTest(problem), self.assertNoLogs("uvicorn.error"), self.assertRaisesRegex(RuntimeError, message) as raised:
                self.wait(problem, "...")
            self.assertEqual((self.clock, self.attempts), (0, 1))
            self.assertNotIn("geheim", str(raised.exception))

    def test_messages_never_contain_user_or_password(self):
        with self.assertLogs("uvicorn.error") as logs, self.assertRaises(RuntimeError) as raised:
            self.wait("odd problem with geheimnutzer and geheimwort", "...")
        self.assertIn("odd problem with *** and ***", str(raised.exception))
        self.assertNotIn("geheim", " ".join(logs.output) + str(raised.exception))
        self.assertIsNone(raised.exception.__context__)  # The server prints the whole chain.


class NewTables(unittest.TestCase):
    def test_problems_are_explained(self):
        class Problem(Exception): sqlstate = "42501"
        class Blocked(Exception): sqlstate = "55P03"
        for problem, kind, message in ((Blocked("geheimnutzer"), RuntimeError, "nichts geändert. Ein anderes Programm blockiert eine Tabelle.*pgAdmin"), (Problem("geheimnutzer"), RuntimeError, "in der Datenbank foodstock keine Tabellen anlegen.*pgAdmin.*Owner"), (Exception("disk full"), DBAPIError, "disk full")):
            engine = MagicMock(url=make_url("postgresql+psycopg://geheimnutzer:geheimwort@db/foodstock")); engine.begin.return_value.__exit__.return_value = False
            with self.subTest(message), patch.object(database, "engine", engine), patch.object(database.Base.metadata, "create_all", side_effect=DBAPIError("CREATE TABLE", {}, problem)), self.assertRaisesRegex(kind, message) as raised: database.create_tables()
            self.assertNotIn("geheim", str(raised.exception))


class NewColumns(unittest.TestCase):
    def add(self, sqlstate):
        class Problem(Exception): pass
        problem = Problem("geheimnutzer"); problem.sqlstate = sqlstate
        db = Mock(); db.execute.side_effect = DBAPIError("ALTER TABLE", {}, problem)
        engine = MagicMock(); engine.begin.return_value.__enter__.return_value = db; engine.begin.return_value.__exit__.return_value = False
        with patch.multiple(database, engine=engine, inspect=lambda _: Mock(get_columns=lambda _: [{"name": "id"}])), self.assertNoLogs("uvicorn.error"):
            database.add_new_columns()

    def test_problems_are_explained_and_end_the_start(self):
        for sqlstate, message in (("55P03", "blockiert die Tabelle products.*pgAdmin"), ("42501", "muss dem Datenbankbenutzer .* gehören")):
            with self.subTest(sqlstate), self.assertRaisesRegex(RuntimeError, "nichts geändert. .*" + message) as raised: self.add(sqlstate)
            self.assertIsNone(raised.exception.__context__)
        with self.assertRaises(DBAPIError): self.add("53100")  # disk_full

    def test_another_start_was_faster(self): self.add("42701")


if __name__ == "__main__":
    unittest.main()
