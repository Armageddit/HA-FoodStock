"""Run from backend/foodstock: python -m unittest discover tests

Runs run.sh with the add-on options from a dictionary. Only the server start is replaced.
"""
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from sqlalchemy.engine import make_url

SCRIPT = Path(__file__).parent.parent / "run.sh"
# bashio::config reads the options from the environment, python3 prints the address instead of starting the server.
BASHIO = '''
bashio::config() { printenv "option_$1"; }
export -f bashio::config
'''
PYTHON = '''#!/bin/bash
if [ "$1" = -m ]; then printf '%s' "$DATABASE_URL" > "$URL_FILE"; else exec "$REAL_PYTHON" "$@"; fi
'''


class RunScript(unittest.TestCase):
    def start(self, user, password):
        """Returns the database address and everything the add-on log would show."""
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "bashio.sh").write_text(BASHIO)
            (Path(folder) / "python3").write_text(PYTHON); (Path(folder) / "python3").chmod(0o755)
            options = {"database_host": "db", "database_port": "5432", "database_name": "foodstock", "database_user": user, "database_password": password}
            env = {
                "PATH": f"{folder}:{os.environ['PATH']}", "BASH_ENV": f"{folder}/bashio.sh", "URL_FILE": f"{folder}/url", "REAL_PYTHON": sys.executable, "LANG": "C.UTF-8",
                **{f"option_{name}": value for name, value in options.items()},
                **{f"option_{name}": "x" for name in ("jwt_secret", "initial_admin_username", "initial_admin_password", "reset_admin_password", "jwt_expires_hours", "expiring_days", "notification_enabled", "notification_time", "notification_service", "language")},
            }
            done = subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True, timeout=30)
            self.assertEqual(done.returncode, 0, done.stderr)
            return make_url((Path(folder) / "url").read_text()), done.stdout + done.stderr

    def test_special_characters_reach_the_database_and_never_the_log(self):
        for secret in ("p@ss@db:1/x?y#z", "a b+c&d=e", "süß€", "100%sicher", "%", "$HOME`id`\"'\\", "plain-Passw0rd"):
            with self.subTest(secret):
                url, log = self.start(secret, secret)
                self.assertEqual((url.username, url.password, url.host, url.port, url.database), (secret, secret, "db", 5432, "foodstock"))
                self.assertIn("Database host: db", log)
                if len(secret) > 1: self.assertNotIn(secret, log)

    def test_passwords_of_existing_installations_keep_their_meaning(self):
        # Without "@" the old address was valid. An encoded password was the only way to use an "@".
        for secret in ("p%40ss", "50%25off", "50%off", "%zz%4", "a%2Fb", "a/b:c?d#e", "%E4", "a+b", "ä%C3%A4"):
            with self.subTest(secret):
                before = make_url(f"postgresql+psycopg://foodstock_app:{secret}@db:5432/foodstock")
                self.assertEqual(self.start("foodstock_app", secret)[0], before)
        self.assertEqual(self.start("foodstock_app", "p%40ss")[0].password, "p@ss")


if __name__ == "__main__":
    unittest.main()
