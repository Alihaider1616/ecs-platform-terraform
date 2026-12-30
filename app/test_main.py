import unittest
from unittest.mock import MagicMock, patch

import main


class AppTest(unittest.TestCase):
    def setUp(self):
        self.client = main.app.test_client()

    def test_health_does_not_use_database(self):
        with patch.object(main, "connect", side_effect=RuntimeError):
            self.assertEqual(self.client.get("/healthz").status_code, 200)

    def test_rejects_bad_notes(self):
        for payload in ({}, [], {"body": ""}, {"body": 5}, {"body": "x" * 501}):
            self.assertEqual(self.client.post("/notes", json=payload).status_code, 400)

    def test_adds_note(self):
        with patch.object(main, "connect") as connect:
            db = MagicMock()
            connect.return_value.__enter__.return_value = db
            db.execute.return_value.fetchone.return_value = (7,)
            response = self.client.post("/notes", json={"body": "hello"})
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.get_json(), {"id": 7, "body": "hello"})


if __name__ == "__main__":
    unittest.main()
