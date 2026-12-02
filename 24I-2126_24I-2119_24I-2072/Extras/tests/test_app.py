from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "09_Frontend"))

from actions import ACTIONS, prepare_action
from app import app
from pages import MENU


class AppTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()

    def test_public_shell_and_assets(self):
        for path in ("/", "/static/app.js", "/static/app.css", "/static/showroom.webp", "/static/favicon.ico"):
            with self.subTest(path=path), self.client.get(path) as response:
                self.assertEqual(response.status_code, 200)
        self.assertEqual(self.client.get("/api/health").json["application"], "aurel-showroom")

    def test_guest_page_and_action_authorization(self):
        for slug, _, _ in MENU:
            self.assertEqual(self.client.get(f"/api/page/{slug}").status_code, 401)
        for action in ACTIONS:
            self.assertEqual(self.client.post(f"/api/action/{action}", json={}).status_code, 401)

    def test_login_validation(self):
        token = self.client.get("/api/session").json["csrf"]
        self.assertEqual(self.client.post("/api/login", json={}).status_code, 403)
        self.assertEqual(self.client.post("/api/login", json={}, headers={"X-CSRF-Token": "é"}).status_code, 403)
        for data in ({}, {"username": [], "password": "abc"}, {"username": "staff", "password": 42}):
            self.assertEqual(self.client.post("/api/login", json=data, headers={"X-CSRF-Token": token}).status_code, 400)

    def test_expired_session_denied(self):
        with self.client.session_transaction() as state:
            state["actor"] = 42
        with patch("app.fetch_user", return_value=None):
            self.assertEqual(self.client.get("/api/page/dashboard").status_code, 401)

    def test_bad_payment_data(self):
        base = {"amount": "5.00", "method": "Cash", "reference": "test"}
        for data in (base, dict(base, booking=1, job=2), dict(base, booking=True),
                     dict(base, job=2, amount="NaN"), dict(base, booking=1, method="Lease"),
                     dict(base, job=2, reference={})):
            with self.subTest(data=data), self.assertRaises(ValueError):
                prepare_action(ACTIONS["record-payment"], data)
        self.assertEqual(prepare_action(ACTIONS["record-payment"], dict(base, booking=1))[:2], (1, None))

    def test_logout_clears_session_on_database_failure(self):
        import pyodbc
        with self.client.session_transaction() as state:
            state.update(actor=42, csrf="logout")
        with patch("app.connect", side_effect=pyodbc.Error("08001", "simulated connection failure")):
            with self.assertLogs("app", level="ERROR"):
                response = self.client.post("/api/logout", headers={"X-CSRF-Token": "logout"})
        self.assertEqual(response.status_code, 503)
        self.assertNotIn("simulated", response.json["error"])
        self.assertIsNone(self.client.get("/api/session").json["user"])


if __name__ == "__main__":
    unittest.main()
