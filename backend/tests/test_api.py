"""Testes de API do backend External iOS (SPEC v1.1).

Executar com o python do DSH (fastapi/uvicorn/httpx já instalados):
    python tests/test_api.py
    # ou, a partir de backend/:
    C:\\...\\dsh-primary-runtime\\dependencies\\python\\python.exe tests\\test_api.py

Cada caso roda contra banco SQLite e diretório de pacotes TEMPORÁRIOS.
"""
import hashlib
import sqlite3
import sys
import tempfile
import unittest
from datetime import timedelta
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND_DIR))

from fastapi.testclient import TestClient  # noqa: E402

from app.main import (FUNCTION_DEFS, GAMES, SPEC_ERROR_CODES, create_app,  # noqa: E402
                      hash_key, hash_password, now_iso, utcnow)

ADMIN_USER = "admin"
ADMIN_PASS = "External@123456"
TEST_KEY = "EXT-TEST-ACTIVE-KEY-0001"
PAYLOAD = b"EXTERNAL-IOS-PACKAGE-PAYLOAD-V1\x00\xff"


class BaseBackendTest(unittest.TestCase):
    """Cria app + banco + dados de seed isolados por teste."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="external-ios-test-")
        self.data_dir = Path(self.tmp.name)
        self.db_path = self.data_dir / "test.db"
        self.app = create_app(db_path=self.db_path, data_dir=self.data_dir)
        self.client = TestClient(self.app)
        conn = sqlite3.connect(str(self.db_path))
        try:
            conn.execute(
                "INSERT INTO admins (username, password_hash, password_salt, created_at) "
                "VALUES (?, ?, ?, ?)",
                (ADMIN_USER, hash_password(ADMIN_PASS, "testsalt"), "testsalt", now_iso()))
            conn.execute(
                "INSERT INTO access_keys (key, key_hash, active, expires_at, "
                "device_limit, created_at) VALUES (?, ?, 1, NULL, ?, ?)",
                (TEST_KEY, hash_key(TEST_KEY), 5, now_iso()))
            conn.commit()
        finally:
            conn.close()

    def tearDown(self):
        self.client.close()
        self.tmp.cleanup()

    # ------------------------------------------------------------------ util
    def login(self):
        return self.client.post("/api/admin/login",
                                json={"username": ADMIN_USER, "password": ADMIN_PASS})

    def publish(self, game="ff", code="ff:hs_alto", target="assets/script.hs",
                version="1", content=PAYLOAD, filename="script.hs"):
        data = {"game": game, "code": code, "target_filename": target}
        if version:
            data["version"] = version
        return self.client.post(
            "/api/admin/functions/publish", data=data,
            files={"file": (filename, content, "application/octet-stream")})

    def register(self, device_id="dev-A", key=TEST_KEY,
                 ios_version="18.7.1", ios_build="22G120"):
        return self.client.post("/api/device/register",
                                json={"device_id": device_id, "key": key,
                                      "ios_version": ios_version,
                                      "ios_build": ios_build})

    def assert_api_error(self, resp, code, status=None):
        self.assertEqual(
            resp.headers.get("content-type", "").split(";")[0], "application/json",
            f"esperava JSON, veio: {resp.text[:200]}")
        body = resp.json()
        self.assertIn("error", body, f"falta 'error' em: {body}")
        err = body["error"]
        self.assertIn("code", err)
        self.assertIn("message", err)
        self.assertIn(err["code"], SPEC_ERROR_CODES,
                      f"código '{err['code']}' não é da SPEC §6")
        self.assertEqual(err["code"], code, f"erro completo: {err}")
        if status is not None:
            self.assertEqual(resp.status_code, status)
        return body

    def db_row(self, sql, params=()):
        conn = sqlite3.connect(str(self.db_path))
        conn.row_factory = sqlite3.Row
        try:
            return conn.execute(sql, params).fetchone()
        finally:
            conn.close()


# ------------------------------------------------------------------------------
# Saúde / painel
# ------------------------------------------------------------------------------

class TestHealthAndPanel(BaseBackendTest):
    def test_health(self):
        resp = self.client.get("/api/health")
        self.assertEqual(resp.status_code, 200)
        body = resp.json()
        self.assertEqual(body["status"], "ok")
        self.assertEqual(body["database"], "ok")
        self.assertEqual(body["games"], list(GAMES.keys()))

    def test_panel_page(self):
        resp = self.client.get("/")
        self.assertEqual(resp.status_code, 200)
        self.assertIn("text/html", resp.headers["content-type"])
        self.assertIn("External iOS", resp.text)
        self.assertIn("login-form", resp.text)
        self.assertIn("functions-table", resp.text)
        # /admin serve a mesma página
        self.assertEqual(self.client.get("/admin").text, resp.text)


# ------------------------------------------------------------------------------
# Login / sessão admin
# ------------------------------------------------------------------------------

class TestAdminLogin(BaseBackendTest):
    def test_login_wrong_password(self):
        resp = self.client.post("/api/admin/login",
                                json={"username": ADMIN_USER, "password": "errada"})
        self.assert_api_error(resp, "PERMISSION_DENIED", status=401)

    def test_login_unknown_user(self):
        resp = self.client.post("/api/admin/login",
                                json={"username": "ninguem", "password": "x"})
        self.assert_api_error(resp, "PERMISSION_DENIED", status=401)

    def test_login_ok_sets_cookie(self):
        resp = self.login()
        self.assertEqual(resp.status_code, 200)
        self.assertTrue(resp.json()["ok"])
        self.assertEqual(resp.json()["username"], ADMIN_USER)
        self.assertIn("external_session", resp.headers.get("set-cookie", ""))

    def test_admin_endpoints_require_auth(self):
        resp = self.client.get("/api/admin/functions")
        self.assert_api_error(resp, "PERMISSION_DENIED", status=401)
        resp = self.client.post("/api/admin/functions/ff:hs_alto/activate")
        self.assert_api_error(resp, "PERMISSION_DENIED", status=401)
        resp = self.client.post("/api/admin/logout")
        self.assertEqual(resp.status_code, 200)  # logout é idempotente

    def test_session_and_logout(self):
        self.login()
        sess = self.client.get("/api/admin/session").json()
        self.assertTrue(sess["authenticated"])
        self.assertEqual(sess["username"], ADMIN_USER)
        self.client.post("/api/admin/logout")
        sess = self.client.get("/api/admin/session").json()
        self.assertFalse(sess["authenticated"])


# ------------------------------------------------------------------------------
# Publicação
# ------------------------------------------------------------------------------

class TestPublish(BaseBackendTest):
    def test_publish_creates_inactive_function(self):
        self.login()
        resp = self.publish(content=PAYLOAD)
        self.assertEqual(resp.status_code, 200, resp.text)
        body = resp.json()
        self.assertTrue(body["ok"])
        self.assertFalse(body["active"])
        self.assertEqual(body["function"]["id"], "ff:hs_alto")
        self.assertEqual(body["function"]["current_version"], 1)
        self.assertEqual(body["function"]["target_filename"], "assets/script.hs")
        self.assertEqual(body["function"]["sha256"],
                         hashlib.sha256(PAYLOAD).hexdigest())

        row = self.db_row("SELECT * FROM functions WHERE id='ff:hs_alto'")
        self.assertIsNotNone(row)
        self.assertEqual(row["active"], 0)
        self.assertEqual(row["game"], "ff")
        self.assertEqual(row["current_version"], 1)
        self.assertEqual(row["sha256"], hashlib.sha256(PAYLOAD).hexdigest())
        self.assertEqual(row["name_pt"], "HS Alto")

        pkg = self.db_row("SELECT * FROM packages WHERE function_id='ff:hs_alto' AND version=1")
        self.assertIsNotNone(pkg)
        stored = self.data_dir / pkg["file_path"]
        self.assertTrue(stored.is_file())
        self.assertEqual(stored.read_bytes(), PAYLOAD)

    def test_publish_auto_version_increments(self):
        self.login()
        self.publish(version="")            # auto -> 1
        resp = self.publish(version="")     # auto -> 2
        self.assertEqual(resp.status_code, 200, resp.text)
        self.assertEqual(resp.json()["function"]["current_version"], 2)
        row = self.db_row("SELECT current_version FROM functions WHERE id='ff:hs_alto'")
        self.assertEqual(row["current_version"], 2)
        self.assertIsNotNone(
            self.db_row("SELECT 1 FROM packages WHERE function_id='ff:hs_alto' AND version=2"))

    def test_publish_accepts_short_code(self):
        self.login()
        resp = self.publish(code="hs_peito", target="assets/chest.hs")
        self.assertEqual(resp.status_code, 200, resp.text)
        self.assertEqual(resp.json()["function"]["id"], "ff:hs_peito")

    def test_publish_invalid_game(self):
        self.login()
        resp = self.publish(game="pubg")
        self.assert_api_error(resp, "GAME_NOT_FOUND", status=404)

    def test_publish_invalid_code(self):
        self.login()
        resp = self.publish(code="ff:nada_existe")
        self.assert_api_error(resp, "FUNCTION_NOT_FOUND", status=404)

    def test_publish_code_game_mismatch(self):
        self.login()
        resp = self.publish(game="ff", code="max:hs_alto")
        self.assert_api_error(resp, "FUNCTION_NOT_FOUND", status=404)

    def test_publish_invalid_version(self):
        self.login()
        resp = self.publish(version="abc")
        self.assert_api_error(resp, "UP_TO_DATE", status=409)
        resp = self.publish(version="0")
        self.assert_api_error(resp, "UP_TO_DATE", status=409)

    def test_publish_version_not_greater_than_current(self):
        self.login()
        self.publish(version="1")
        resp = self.publish(version="1")
        self.assert_api_error(resp, "UP_TO_DATE", status=409)
        resp = self.publish(version="0")
        self.assert_api_error(resp, "UP_TO_DATE", status=409)

    def test_publish_bad_target_filename(self):
        self.login()
        resp = self.publish(target="/etc/passwd")
        self.assert_api_error(resp, "PERMISSION_DENIED", status=400)
        resp = self.publish(target="a/../../b")
        self.assert_api_error(resp, "PERMISSION_DENIED", status=400)

    def test_admin_functions_list(self):
        self.login()
        resp = self.client.get("/api/admin/functions")
        self.assertEqual(resp.status_code, 200)
        funcs = resp.json()["functions"]
        self.assertEqual(len(funcs), 6)
        self.assertEqual({f["id"] for f in funcs}, set(FUNCTION_DEFS.keys()))
        all_new = [f for f in funcs if not f["published"]]
        self.assertEqual(len(all_new), 6)

        self.publish()
        resp = self.client.get("/api/admin/functions")
        funcs = {f["id"]: f for f in resp.json()["functions"]}
        f = funcs["ff:hs_alto"]
        self.assertTrue(f["published"])
        self.assertFalse(f["active"])
        self.assertEqual(f["current_version"], 1)
        self.assertEqual(f["sha256"], hashlib.sha256(PAYLOAD).hexdigest())


# ------------------------------------------------------------------------------
# Ativar/desativar + catálogo
# ------------------------------------------------------------------------------

class TestActivateCatalog(BaseBackendTest):
    def test_activate_deactivate_and_catalog(self):
        self.login()
        self.publish()
        # catálogo vazio enquanto inativa
        resp = self.client.get("/api/catalog?game=ff")
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(resp.json()["functions"], [])
        # não publicada -> erro ao ativar
        resp = self.client.post("/api/admin/functions/ff:hs_peito/activate")
        self.assert_api_error(resp, "FUNCTION_NOT_FOUND", status=404)

        resp = self.client.post("/api/admin/functions/ff:hs_alto/activate")
        self.assertEqual(resp.status_code, 200, resp.text)
        self.assertTrue(resp.json()["function"]["active"])

        resp = self.client.get("/api/catalog?game=ff")
        funcs = resp.json()["functions"]
        self.assertEqual(len(funcs), 1)
        f = funcs[0]
        self.assertEqual(f["id"], "ff:hs_alto")
        self.assertEqual(f["name_pt"], "HS Alto")
        self.assertEqual(f["name_en"], "High Headshot")
        self.assertEqual(f["version"], 1)
        self.assertEqual(f["sha256"], hashlib.sha256(PAYLOAD).hexdigest())
        self.assertEqual(f["target_filename"], "assets/script.hs")
        # outro jogo não vê a função
        resp = self.client.get("/api/catalog?game=max")
        self.assertEqual(resp.json()["functions"], [])

        resp = self.client.post("/api/admin/functions/ff:hs_alto/deactivate")
        self.assertEqual(resp.status_code, 200)
        self.assertFalse(resp.json()["function"]["active"])
        self.assertEqual(self.client.get("/api/catalog?game=ff").json()["functions"], [])

    def test_catalog_invalid_game(self):
        resp = self.client.get("/api/catalog?game=pubg")
        self.assert_api_error(resp, "GAME_NOT_FOUND", status=404)

    def test_catalog_accepts_device_id_without_registration(self):
        self.login()
        self.publish()
        self.client.post("/api/admin/functions/ff:hs_alto/activate")
        resp = self.client.get("/api/catalog?game=ff&device_id=dev-zzz")
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(len(resp.json()["functions"]), 1)


# ------------------------------------------------------------------------------
# Download de pacote
# ------------------------------------------------------------------------------

class TestPackageDownload(BaseBackendTest):
    def _prepare_active(self):
        self.login()
        self.publish()
        self.client.post("/api/admin/functions/ff:hs_alto/activate")
        self.register()

    def test_download_with_headers(self):
        self._prepare_active()
        resp = self.client.get("/api/package/ff:hs_alto?device_id=dev-A")
        self.assertEqual(resp.status_code, 200, resp.text)
        self.assertEqual(resp.content, PAYLOAD)
        self.assertEqual(resp.headers["x-target-filename"], "assets/script.hs")
        self.assertEqual(resp.headers["x-sha256"], hashlib.sha256(PAYLOAD).hexdigest())
        self.assertEqual(resp.headers["x-function-id"], "ff:hs_alto")
        self.assertEqual(resp.headers["x-version"], "1")
        self.assertIn("application/octet-stream", resp.headers["content-type"])
        self.assertIn("attachment", resp.headers["content-disposition"])
        self.assertIn("script.hs", resp.headers["content-disposition"])

    def test_download_inactive(self):
        self.login()
        self.publish()
        self.register()
        resp = self.client.get("/api/package/ff:hs_alto?device_id=dev-A")
        self.assert_api_error(resp, "FUNCTION_INACTIVE", status=403)

    def test_download_requires_registered_device(self):
        self.login()
        self.publish()
        self.client.post("/api/admin/functions/ff:hs_alto/activate")
        resp = self.client.get("/api/package/ff:hs_alto")  # sem device_id
        self.assert_api_error(resp, "PERMISSION_DENIED", status=403)
        resp = self.client.get("/api/package/ff:hs_alto?device_id=desconhecido")
        self.assert_api_error(resp, "PERMISSION_DENIED", status=403)

    def test_download_unknown_function(self):
        self.register()
        resp = self.client.get("/api/package/ff:inexistente?device_id=dev-A")
        self.assert_api_error(resp, "FUNCTION_NOT_FOUND", status=404)

    def test_download_not_published(self):
        self.register()
        resp = self.client.get("/api/package/ff:hs_peito?device_id=dev-A")
        self.assert_api_error(resp, "FUNCTION_NOT_FOUND", status=404)


# ------------------------------------------------------------------------------
# Registro de dispositivo (access keys)
# ------------------------------------------------------------------------------

class TestDeviceRegister(BaseBackendTest):
    def test_register_ok(self):
        resp = self.register()
        self.assertEqual(resp.status_code, 200, resp.text)
        body = resp.json()
        self.assertTrue(body["ok"])
        self.assertEqual(body["device_id"], "dev-A")
        self.assertIsNone(body["expires_at"])
        self.assertEqual(body["device_limit"], 5)
        row = self.db_row("SELECT * FROM devices WHERE device_id='dev-A'")
        self.assertIsNotNone(row)
        self.assertEqual(row["ios_version"], "18.7.1")
        # re-registro atualiza sem erro
        resp = self.register(ios_version="26.0")
        self.assertEqual(resp.status_code, 200)

    def test_register_invalid_key(self):
        resp = self.register(key="CHAVE-ERRADA")
        self.assert_api_error(resp, "INVALID_KEY", status=401)

    def test_register_inactive_key(self):
        conn = sqlite3.connect(str(self.db_path))
        try:
            conn.execute("UPDATE access_keys SET active=0 WHERE key_hash=?",
                         (hash_key(TEST_KEY),))
            conn.commit()
        finally:
            conn.close()
        resp = self.register()
        self.assert_api_error(resp, "INVALID_KEY", status=401)

    def test_register_expired_key(self):
        past = (utcnow() - timedelta(days=1)).isoformat(
            timespec="seconds").replace("+00:00", "Z")
        conn = sqlite3.connect(str(self.db_path))
        try:
            conn.execute("UPDATE access_keys SET expires_at=? WHERE key_hash=?",
                         (past, hash_key(TEST_KEY)))
            conn.commit()
        finally:
            conn.close()
        resp = self.register()
        self.assert_api_error(resp, "KEY_EXPIRED", status=403)

    def test_register_device_limit(self):
        conn = sqlite3.connect(str(self.db_path))
        try:
            conn.execute("UPDATE access_keys SET device_limit=1 WHERE key_hash=?",
                         (hash_key(TEST_KEY),))
            conn.commit()
        finally:
            conn.close()
        self.assertEqual(self.register(device_id="dev-A").status_code, 200)
        resp = self.register(device_id="dev-B")
        self.assert_api_error(resp, "DEVICE_LIMIT", status=403)
        # mesmo device_id re-registrando não estoura o limite
        self.assertEqual(self.register(device_id="dev-A").status_code, 200)

    def test_register_missing_fields(self):
        resp = self.client.post("/api/device/register", json={"device_id": "dev-A"})
        self.assert_api_error(resp, "INVALID_KEY", status=400)
        resp = self.client.post("/api/device/register", json={"key": TEST_KEY})
        self.assert_api_error(resp, "INVALID_KEY", status=400)


# ------------------------------------------------------------------------------
# Formato de erro JSON + códigos da SPEC
# ------------------------------------------------------------------------------

class TestErrorFormat(BaseBackendTest):
    def test_unknown_route_is_json_error(self):
        resp = self.client.get("/api/nao-existe")
        self.assert_api_error(resp, "FUNCTION_NOT_FOUND", status=404)

    def test_wrong_method_is_json_error(self):
        resp = self.client.get("/api/admin/login")
        self.assert_api_error(resp, "PERMISSION_DENIED", status=405)

    def test_malformed_json_is_json_error(self):
        resp = self.client.post("/api/device/register",
                                content="isso não é json",
                                headers={"Content-Type": "application/json"})
        self.assert_api_error(resp, "PERMISSION_DENIED", status=422)

    def test_spec_error_codes_v11(self):
        # SPEC v1.1: removidos HELPER_MISSING/NOT_JAILBROKEN; novos:
        for code in ("EXPLOIT_FAILED", "ACCESS_GRANT_FAILED", "APP_GROUP_MISSING",
                     "INCOMPATIBLE_IOS", "PERMISSION_DENIED"):
            self.assertIn(code, SPEC_ERROR_CODES)
        self.assertNotIn("HELPER_MISSING", SPEC_ERROR_CODES)
        self.assertNotIn("NOT_JAILBROKEN", SPEC_ERROR_CODES)
        self.assertEqual(len(SPEC_ERROR_CODES), 18)


if __name__ == "__main__":
    unittest.main(verbosity=2)
