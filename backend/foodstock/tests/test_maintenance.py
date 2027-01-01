"""Run from backend/foodstock: python -m unittest discover tests

Maintenance tasks: dates, history, undoing and rights.
"""
import os
import tempfile
import unittest
from datetime import date, timedelta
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

from app.main import app  # noqa: E402
from app.rules import next_due  # noqa: E402


def day(days=0): return (date.today() + timedelta(days=days)).isoformat()


class NextDue(unittest.TestCase):
    def test_intervals(self):
        for done, count, unit, expected in [
            ("2027-01-01", 10, "day", "2027-01-11"), ("2027-01-01", 4, "week", "2027-01-29"), ("2027-12-31", 1, "day", "2028-01-01"),
            ("2027-01-15", 1, "month", "2027-02-15"), ("2027-01-31", 1, "month", "2027-02-28"), ("2028-01-31", 1, "month", "2028-02-29"), ("2027-08-31", 1, "month", "2027-09-30"),
            ("2027-11-30", 3, "month", "2028-02-29"), ("2027-12-15", 1, "month", "2028-01-15"), ("2027-12-15", 12, "month", "2028-12-15"), ("2027-01-15", 23, "month", "2028-12-15"),
            ("2028-02-29", 1, "year", "2029-02-28"), ("2028-02-29", 4, "year", "2032-02-29"), ("2027-06-30", 10, "year", "2037-06-30"), ("2027-01-01", 999, "year", "3026-01-01"),
        ]:
            with self.subTest(done=done, count=count, unit=unit): self.assertEqual(next_due(date.fromisoformat(done), count, unit).isoformat(), expected)


class Maintenance(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._context = TestClient(app)
        cls.http = cls._context.__enter__()
        cls.http.headers["Authorization"] = cls.login("tester")
        cls.http.post("/users", json={"username": "mitbewohner", "password": "only-for-tests"})
        cls.other = {"headers": {"Authorization": cls.login("mitbewohner")}}

    @classmethod
    def tearDownClass(cls): cls._context.__exit__(None, None, None)
    @classmethod
    def login(cls, name): return "Bearer " + cls.http.post("/auth/token", data={"username": name, "password": "only-for-tests"}).json()["access_token"]

    def setUp(self):
        for task in self.http.get("/maintenance").json(): self.http.delete(f"/maintenance/{task['id']}")
    def task(self, name="Filter wechseln", due=0, count=4, unit="week", **fields):
        answer = self.http.post("/maintenance", json={"name": name, "due_date": day(due), "interval_count": count, "interval_unit": unit, **fields})
        self.assertEqual(answer.status_code, 201, answer.text); return answer.json()["id"]
    def single(self, **fields): return self.task(count=None, unit=None, **fields)
    def done(self, task, days=None, status=200, who=None, **fields):
        answer = self.http.post(f"/maintenance/{task}/done", json={**({} if days is None else {"done_on": day(days)}), **fields}, **(who or {}))
        self.assertEqual(answer.status_code, status, answer.text); return answer.json()
    def undo(self, task, entry, status=200, who=None):
        answer = self.http.post(f"/maintenance/{task}/history/{entry}/undo", **(who or {})); self.assertEqual(answer.status_code, status, answer.text); return answer.json()
    def state(self, task): return next(t for t in self.http.get("/maintenance").json() if t["id"] == task)
    def history(self, task, who=None): return self.http.get(f"/maintenance/{task}/history", **(who or {})).json()
    def counts(self): return self.http.get("/dashboard").json()["maintenance"]

    def test_done_today_counts_from_today_and_not_from_the_due_date(self):
        task = self.task(due=-10, note="Liegt im Keller")
        answer = self.done(task)
        self.assertEqual((answer["status"], answer["task"]), ("done", {"id": task, "name": "Filter wechseln", "note": "Liegt im Keller", "interval_count": 4, "interval_unit": "week", "due_date": day(28), "last_done_on": day(), "last_done_by": "tester", "active": True}))
        self.assertEqual(self.state(task), answer["task"])
        entry, = self.history(task)
        self.assertEqual({k: v for k, v in entry.items() if k != "recorded_at"}, {"id": answer["completion_id"], "done_on": day(), "username": "tester", "undone": False, "can_undo": True})

    def test_done_earlier(self):
        task = self.task(due=-10)
        self.assertEqual(self.done(task, days=-3)["task"]["due_date"], day(25))
        for days in (-3, -4): self.assertEqual(self.done(task, days=days, status=409)["detail"], f"Die Aufgabe ist schon am {(date.today() - timedelta(days=3)).strftime('%d.%m.%Y')} als erledigt eingetragen")
        self.assertEqual(self.done(task, days=1, status=422)["detail"], "Datum darf nicht in der Zukunft liegen")
        self.assertEqual((len(self.history(task)), self.state(task)["due_date"]), (1, day(25)))
        self.assertEqual(self.done(task)["task"]["due_date"], day(28))

    def test_a_single_job_has_no_date_afterwards(self):
        task = self.single(due=3); entry = self.done(task)["completion_id"]
        self.assertEqual((self.state(task)["due_date"], self.state(task)["last_done_on"]), (None, day()))
        self.assertEqual(self.done(task, status=409)["detail"], "Diese Aufgabe ist schon erledigt")
        self.assertEqual(self.undo(task, entry)["task"]["due_date"], day(3))
        self.done(task)
        self.http.patch(f"/maintenance/{task}", json={"due_date": day(100)})  # Planned once more
        self.assertEqual(self.state(task)["due_date"], day(100))

    def test_the_same_operation_is_entered_once(self):
        task, number = self.task(), str(uuid4())
        first = self.done(task, client_operation_id=number); again = self.done(task, client_operation_id=number)
        self.assertEqual((first["status"], again["status"], again["completion_id"], len(self.history(task))), ("done", "already_applied", first["completion_id"], 1))
        other = self.task()
        self.assertEqual(self.done(other, client_operation_id=number, status=409)["detail"], "Diese Vorgangsnummer gehört zu einer anderen Aufgabe")
        self.assertEqual((self.state(other)["due_date"], self.history(other)), (day(), []))

    def test_undo_brings_back_the_earlier_date_and_keeps_the_history(self):
        task = self.task(due=-10); first = self.done(task, days=-5)["completion_id"]; second = self.done(task)["completion_id"]
        self.assertEqual(self.undo(task, first, 409)["detail"], "Nur der letzte Eintrag lässt sich zurücknehmen")
        answer = self.undo(task, second)
        self.assertEqual((answer["status"], answer["task"]["due_date"], answer["task"]["last_done_on"]), ("undone", day(23), day(-5)))
        self.assertEqual(self.undo(task, second)["status"], "already_applied")
        self.assertEqual([(e["id"], e["undone"], e["can_undo"]) for e in self.history(task)], [(second, True, False), (first, False, True)])
        self.undo(task, first)
        self.assertEqual((self.state(task)["due_date"], self.state(task)["last_done_on"], self.state(task)["last_done_by"]), (day(-10), None, None))
        self.assertEqual(self.done(task, days=-7)["task"]["due_date"], day(21))  # Earlier than the entries that were undone

    def test_undo_keeps_a_date_changed_by_hand(self):
        task = self.task(); entry = self.done(task)["completion_id"]
        self.http.patch(f"/maintenance/{task}", json={"due_date": day(60)})
        self.assertEqual(self.undo(task, entry)["task"]["due_date"], day(60))

    def test_everybody_enters_but_only_administrators_change_and_undo_others(self):
        task = self.task()
        for method, path, body in (("POST", "/maintenance", {"name": "x", "due_date": day()}), ("PATCH", f"/maintenance/{task}", {"name": "x"}), ("DELETE", f"/maintenance/{task}", None)):
            self.assertEqual(self.http.request(method, path, json=body, **self.other).status_code, 403, path)
        mine = self.done(task, days=-2)["completion_id"]
        self.assertEqual(self.history(task, self.other)[0]["can_undo"], False)
        self.assertEqual(self.undo(task, mine, 403, self.other)["detail"], "Einträge von anderen kann nur ein Administrator zurücknehmen")
        theirs = self.done(task, who=self.other)
        self.assertEqual(theirs["task"]["last_done_by"], "mitbewohner")
        self.assertEqual([e["can_undo"] for e in self.history(task, self.other)], [True, False])
        self.undo(task, theirs["completion_id"], who=self.other)
        theirs = self.done(task, who=self.other)["completion_id"]
        self.assertEqual([e["can_undo"] for e in self.history(task)], [True, False, False])
        self.undo(task, theirs); self.assertEqual(self.state(task)["last_done_by"], "tester")
        for path in ("/maintenance", f"/maintenance/{task}/history"): self.assertEqual(self.http.get(path, headers={"Authorization": ""}).status_code, 401)

    def test_changing(self):
        task = self.task(due=5); path = f"/maintenance/{task}"
        answer = self.http.patch(path, json={"name": "Neuer Name", "interval_count": 2, "interval_unit": "month"}).json()
        self.assertEqual((answer["name"], answer["interval_count"], answer["interval_unit"], answer["due_date"]), ("Neuer Name", 2, "month", day(5)))
        for body, detail in [
            ({"interval_count": None}, "Abstand und Zeitraum gehören zusammen: entweder beide angeben oder keins von beiden"), ({"interval_unit": None}, "Abstand und Zeitraum gehören zusammen: entweder beide angeben oder keins von beiden"),
            ({"interval_count": 0}, "Abstand muss mindestens 1 sein"), ({"interval_count": 1000}, "Abstand darf höchstens 999 sein"), ({"interval_unit": "hour"}, "Zeitraum ist ungültig"),
            ({"name": ""}, "Name braucht mindestens 1 Zeichen"), ({"name": None}, "Name ist ungültig"), ({"due_date": None}, "Nächster Termin ist ungültig"), ({"active": None}, "Aktiv ist ungültig"), ({"note": "x" * 1001}, "Hinweis darf höchstens 1000 Zeichen haben"), ({"name": "a\0b"}, "Name enthält ein ungültiges Zeichen"), ({"name": "  "}, "Name ist ungültig"),
        ]:
            with self.subTest(body):
                answer = self.http.patch(path, json=body)
                self.assertEqual((answer.status_code, answer.json()["detail"]), (422, detail))
        for field in ("name", "note"): self.assertEqual(self.http.patch(path, content=f'{{"{field}": "\\ud800"}}', headers={"Content-Type": "application/json"}).status_code, 422)  # Half a character
        self.assertEqual(self.http.patch(path, json={"note": "😀"}).json()["note"], "😀")
        self.assertEqual((self.state(task)["name"], self.state(task)["interval_count"], self.state(task)["interval_unit"]), ("Neuer Name", 2, "month"))
        self.assertEqual(self.http.patch(path, json={"interval_count": None, "interval_unit": None}).json()["interval_unit"], None)
        self.done(task)
        self.assertEqual(self.http.patch(path, json={"interval_count": 1, "interval_unit": "year"}).json()["detail"], "Nächster Termin fehlt")
        self.assertEqual(self.http.patch(path, json={"interval_count": 1, "interval_unit": "year", "due_date": day(9)}).json()["due_date"], day(9))

    def test_invalid_new_tasks(self):
        for body in ({"name": "x"}, {"due_date": day()}, {"name": "x", "due_date": "2027-02-30"}, {"name": "x", "due_date": day(), "interval_count": 3}, {"name": "x", "due_date": day(), "interval_unit": "week"}, {"name": "x" * 121, "due_date": day()}):
            with self.subTest(body): self.assertEqual(self.http.post("/maintenance", json=body).status_code, 422)
        self.assertEqual(self.http.get("/maintenance").json(), [])

    def test_removing_hides_a_task_with_its_history_until_it_is_brought_back(self):
        task = self.task(); entry = self.done(task)["completion_id"]
        self.assertEqual(self.http.delete(f"/maintenance/{task}").json(), {"status": "deactivated", "id": task})
        self.assertEqual((self.http.get("/maintenance").json(), self.counts()), ([], {"due": 0, "soon": 0}))
        self.done(task, status=404); self.undo(task, entry, 404); self.assertEqual(self.history(task)["detail"], "Aufgabe nicht gefunden")
        self.assertEqual(self.http.patch(f"/maintenance/{task}", json={"active": True}).json()["due_date"], day(28))
        self.assertEqual(len(self.history(task)), 1)

    def test_unknown_numbers(self):
        task, other = self.task(), self.task(); entry = self.done(task)["completion_id"]
        self.undo(other, entry, 404); self.undo(task, 999999, 404); self.done(999999, status=404)
        self.assertEqual([self.http.request(method, "/maintenance/999999", json={"name": "x"}).status_code for method in ("PATCH", "DELETE")], [404, 404])
        self.assertEqual(self.http.get("/maintenance/999999/history").status_code, 404)

    def test_order_and_numbers_on_the_start_page(self):
        expected = [("heute", 0), ("in sieben Tagen", 7), ("in acht Tagen", 8), ("später", 300), ("überfällig", -400)]
        for name, due in expected: self.task(name=name, due=due)
        self.done(self.single(name="einmalig, erledigt", due=-1))
        self.assertEqual([t["name"] for t in self.http.get("/maintenance").json()], ["überfällig", "heute", "in sieben Tagen", "in acht Tagen", "später", "einmalig, erledigt"])
        self.assertEqual(self.counts(), {"due": 2, "soon": 1})


if __name__ == "__main__":
    unittest.main()
