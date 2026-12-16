"""ユーザー設定の登録・権限チェック。テスト専用の空DBを使用する。"""

import secrets
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.android.db import AndroidInspectionDB
from app.android.router import create_android_router
from app.android.users import create_users_router


class UserSettingsTest(unittest.IsolatedAsyncioTestCase):
    url = "/api/android/users"

    def make_db(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        with patch.object(AndroidInspectionDB, "_seed_defaults"):
            return AndroidInspectionDB(Path(directory.name) / "users.sqlite3")

    def setUp(self):
        self.db = self.make_db()
        self.app = FastAPI()
        self.app.include_router(create_users_router(self.db), prefix="/api/android")
        self.account = dict(display_name="管理者A", email="A@example.com", password=secrets.token_urlsafe(16),
                            is_active=True)

    def client(self):
        return AsyncClient(transport=ASGITransport(app=self.app), base_url="http://127.0.0.1")

    async def test_manage(self):
        url = self.url
        async with self.client() as first, self.client() as second:
            self.assertEqual((await first.get(url + "/setup")).json(), {"initial": True})
            self.assertTrue((await first.get(url)).json()["initial"])
            denied = await first.post(url, json=self.account, headers={"Origin": "https://example.com"})
            self.assertEqual(denied.status_code, 403)
            self.assertEqual((await first.post(url, json={**self.account, "is_active": False})).status_code, 422)
            created = await first.post(url, json=self.account)
            self.assertEqual(created.status_code, 201, created.text)
            self.assertEqual((await second.get(url + "/setup")).json(), {"initial": False})
            first_url = url + "/" + str(created.json()["id"])
            self.assertEqual((await first.patch(first_url, json={"is_active": False})).status_code, 422)
            self.assertEqual((await second.get(url)).status_code, 401)
            other = {**self.account, "display_name": "管理者B", "email": "b@example.com"}
            self.assertEqual((await second.post(url, json=other)).status_code, 401)
            self.assertEqual((await first.post(url, json={**other, "role": "INSPECTOR"})).status_code, 422)
            duplicate = await first.post(url, json={**other, "email": "a@example.com"})
            self.assertEqual(duplicate.json()["detail"]["field"], "email")
            result = await first.post(url, json=other)
            self.assertEqual(result.status_code, 201, result.text)
            target = url + "/" + str(result.json()["id"])
            edit = dict(display_name="管理者C", email=other["email"], is_active=True)
            self.assertEqual((await first.patch(target, json=edit)).status_code, 200)
            login = dict(email=other["email"], password=other["password"])
            signed_in = await second.post(url + "/login", json=login)
            self.assertEqual(signed_in.status_code, 200)
            self.assertEqual(signed_in.json(), {"id": result.json()["id"], "display_name": "管理者C"})
            self.assertEqual((await first.patch(target, json={"is_active": False})).status_code, 200)
            self.assertEqual((await second.get(url)).status_code, 401)
            self.assertEqual((await second.post(url + "/login", json=login)).status_code, 401)
            self.assertEqual((await first.patch(target, json={"is_active": True})).status_code, 200)
            self.assertEqual((await second.get(url)).status_code, 401)
            self.assertEqual((await second.post(url + "/login", json=login)).status_code, 200)
            response = await second.get(url)
            self.assertNotIn("password", response.text)
            self.assertNotIn(login["password"], response.text)
            data = response.json()
            self.assertEqual(data["users"][1]["display_name"], "管理者C")
            self.assertTrue(data["users"][1]["last_login_at"])
            self.assertEqual([r["action_code"] for r in data["logs"]][:4],
                             ["LOGIN", "USER_RESUMED", "USER_STOPPED", "LOGIN"])
            await second.post(url + "/logout")
            self.assertEqual((await second.get(url)).status_code, 401)

    async def test_demo(self):
        with TemporaryDirectory() as folder:
            demo_db = AndroidInspectionDB(Path(folder) / "demo.sqlite3")
            self.app.include_router(create_android_router(db=demo_db, demo=True), prefix="/demo")
            api = "/demo/api/android"
            async with self.client() as client:
                self.assertEqual((await client.get(api + "/users")).status_code, 404)
                self.assertEqual((await client.get(api + "/home")).status_code, 200)
                self.assertFalse((await client.get(api + "/station/devices")).json()["adb_available"])
                result = await client.post(api + "/station/demo-device", json={})
                connection = result.json()["connections"][0]
                data = {"connection_id": connection["id"], "staff_id": 1}
                received = await client.post(api + "/receptions", json=data)
                self.assertEqual(received.status_code, 200, received.text)
                self.assertEqual((await client.get(api + "/home")).json()["counts"]["ongoing"], 1)
                self.assertEqual((await client.get(self.url + "/setup")).json(), {"initial": True})
