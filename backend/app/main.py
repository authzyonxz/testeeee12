"""External iOS — backend de publicação (FastAPI + SQLite).

Site/painel onde o dono publica e ativa as funções (SPEC v1.1, §5/§6).

Rodar localmente (a partir de backend/):
    python seed.py
    python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
Painel: http://127.0.0.1:8000/ · API docs: http://127.0.0.1:8000/api/docs
"""
from __future__ import annotations

import hashlib
import logging
import os
import re
import secrets
import sqlite3
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from fastapi import FastAPI, File, Form, Request, UploadFile
from fastapi.exceptions import RequestValidationError
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse, Response
from pydantic import BaseModel
from starlette.exceptions import HTTPException as StarletteHTTPException

logger = logging.getLogger("external-ios-backend")

# --------------------------------------------------------------------------- #
# Constantes / configuração
# --------------------------------------------------------------------------- #

BASE_DIR = Path(__file__).resolve().parent.parent  # backend/
DEFAULT_DATA_DIR = BASE_DIR / "data"

SESSION_COOKIE = "external_session"
SESSION_TTL = timedelta(hours=24)

GAMES: Dict[str, str] = {"ff": "Free Fire", "max": "Free Fire MAX"}

# IDs internos únicos (SPEC §2) — "code" é o ID completo, "code_short" o sufixo.
FUNCTION_DEFS: Dict[str, Dict[str, str]] = {
    "ff:hs_alto": {"game": "ff", "code": "hs_alto",
                   "name_pt": "HS Alto", "name_en": "High Headshot", "name_es": "HS Alto"},
    "ff:hs_pescoco": {"game": "ff", "code": "hs_pescoco",
                      "name_pt": "HS Pescoço + Antena", "name_en": "Neck HS + Antenna",
                      "name_es": "HS Cuello + Antena"},
    "ff:hs_peito": {"game": "ff", "code": "hs_peito",
                    "name_pt": "HS Peito", "name_en": "Chest HS", "name_es": "HS Pecho"},
    "max:hs_alto": {"game": "max", "code": "hs_alto",
                    "name_pt": "HS Alto", "name_en": "High Headshot", "name_es": "HS Alto"},
    "max:hs_pescoco": {"game": "max", "code": "hs_pescoco",
                       "name_pt": "HS Pescoço + Antena", "name_en": "Neck HS + Antenna",
                       "name_es": "HS Cuello + Antena"},
    "max:hs_peito": {"game": "max", "code": "hs_peito",
                     "name_pt": "HS Peito", "name_en": "Chest HS", "name_es": "HS Pecho"},
}

# Códigos de erro da SPEC v1.1 (§6) — usados na API e documentados no README.
SPEC_ERROR_CODES: Dict[str, str] = {
    "INVALID_KEY": "Chave de acesso inválida",
    "KEY_EXPIRED": "Chave expirada",
    "DEVICE_LIMIT": "Limite de dispositivos da chave",
    "GAME_NOT_FOUND": "Jogo não encontrado",
    "FUNCTION_NOT_FOUND": "Função não existe",
    "FUNCTION_INACTIVE": "Função não ativada pelo dono",
    "UP_TO_DATE": "Já está na versão publicada",
    "NETWORK": "Falha de rede",
    "CHECKSUM_MISMATCH": "Arquivo baixado corrompido",
    "FILE_NOT_FOUND_IN_CONTAINER": "Arquivo não encontrado no container do jogo",
    "BACKUP_FAILED": "Falha ao criar backup",
    "REPLACE_FAILED": "Falha ao substituir arquivo",
    "RESTORE_FAILED": "Falha ao restaurar original",
    "INCOMPATIBLE_IOS": "iOS fora da matriz suportada",
    "EXPLOIT_FAILED": "Falha ao obter acesso (kernel/bad_query/worse_query)",
    "ACCESS_GRANT_FAILED": "Falha no grant do container do jogo",
    "APP_GROUP_MISSING": "Sem App Group (necessário no iOS 26.7+/27)",
    "PERMISSION_DENIED": "Sem permissão de escrita",
}

SCHEMA = """
CREATE TABLE IF NOT EXISTS admins (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    username      TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    password_salt TEXT NOT NULL,
    created_at    TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS functions (
    id              TEXT PRIMARY KEY,             -- ex.: 'ff:hs_alto'
    game            TEXT NOT NULL,                -- 'ff' | 'max'
    code            TEXT NOT NULL,                -- sufixo curto, ex.: 'hs_alto'
    name_pt         TEXT NOT NULL,
    name_en         TEXT NOT NULL,
    name_es         TEXT NOT NULL,
    active          INTEGER NOT NULL DEFAULT 0,
    current_version INTEGER,
    target_filename TEXT,
    sha256          TEXT,
    updated_at      TEXT
);

CREATE TABLE IF NOT EXISTS packages (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    function_id TEXT NOT NULL,
    version     INTEGER NOT NULL,
    filename    TEXT NOT NULL,
    sha256      TEXT NOT NULL,
    file_path   TEXT NOT NULL,
    created_at  TEXT NOT NULL,
    UNIQUE(function_id, version)
);

CREATE TABLE IF NOT EXISTS access_keys (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    key          TEXT NOT NULL,                   -- valor legível (painel/seed)
    key_hash     TEXT NOT NULL UNIQUE,            -- sha256 do key (lookup)
    active       INTEGER NOT NULL DEFAULT 1,
    expires_at   TEXT,                            -- ISO 8601 UTC; NULL = nunca expira
    device_limit INTEGER NOT NULL DEFAULT 1,
    created_at   TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS devices (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    device_id    TEXT NOT NULL,
    key_id       INTEGER NOT NULL,
    ios_version  TEXT,
    ios_build    TEXT,
    last_seen_at TEXT NOT NULL,
    UNIQUE(device_id, key_id)
);

CREATE TABLE IF NOT EXISTS sessions (
    token      TEXT PRIMARY KEY,
    admin_id   INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    expires_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_functions_game ON functions(game);
CREATE INDEX IF NOT EXISTS idx_packages_function ON packages(function_id);
CREATE INDEX IF NOT EXISTS idx_devices_key ON devices(key_id);
"""

ADMIN_HTML_PATH = Path(__file__).resolve().parent / "admin.html"
ADMIN_HTML = ADMIN_HTML_PATH.read_text(encoding="utf-8")


# --------------------------------------------------------------------------- #
# Helpers
# --------------------------------------------------------------------------- #

def _env_path(name: str, default: Path) -> Path:
    value = os.environ.get(name)
    return Path(value) if value else default


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def now_iso() -> str:
    return utcnow().isoformat(timespec="seconds").replace("+00:00", "Z")


def parse_iso(value: Optional[str]) -> Optional[datetime]:
    """Converte ISO 8601 para datetime aware UTC (None se inválido/ausente)."""
    if not value:
        return None
    try:
        dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt


def sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def hash_key(key: str) -> str:
    return sha256_hex(key.encode("utf-8"))


def hash_password(password: str, salt: str) -> str:
    return sha256_hex(f"{salt}:{password}".encode("utf-8"))


def api_error(code: str, message: str, status: int = 400) -> JSONResponse:
    """Formato de erro da SPEC: {"error": {"code": "...", "message": "..."}}."""
    return JSONResponse(status_code=status,
                        content={"error": {"code": code, "message": message}})


def migrate(db_path: Path) -> None:
    """Migração idempotente (CREATE IF NOT EXISTS + WAL)."""
    db_path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(db_path))
    try:
        conn.execute("PRAGMA journal_mode=WAL")
        conn.execute("PRAGMA busy_timeout=5000")
        conn.executescript(SCHEMA)
        conn.commit()
    finally:
        conn.close()


def open_db(request: Request) -> sqlite3.Connection:
    conn = sqlite3.connect(str(request.app.state.db_path), timeout=15)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA busy_timeout=5000")
    conn.execute("PRAGMA foreign_keys=ON")
    return conn


def row_dict(row: Optional[sqlite3.Row]) -> Optional[Dict[str, Any]]:
    return dict(row) if row is not None else None


def current_admin(request: Request) -> Optional[Dict[str, Any]]:
    """Resolve o admin logado a partir do cookie de sessão (None se inválido)."""
    token = request.cookies.get(SESSION_COOKIE)
    if not token:
        return None
    conn = open_db(request)
    try:
        row = conn.execute(
            "SELECT s.token, s.expires_at, a.id AS admin_id, a.username "
            "FROM sessions s JOIN admins a ON a.id = s.admin_id WHERE s.token = ?",
            (token,)).fetchone()
        if row is None:
            return None
        exp = parse_iso(row["expires_at"])
        if exp is None or exp <= utcnow():
            return None
        return {"token": row["token"], "admin_id": row["admin_id"],
                "username": row["username"]}
    finally:
        conn.close()


def require_admin(request: Request):
    """Retorna (admin, None) ou (None, JSONResponse de erro)."""
    admin = current_admin(request)
    if admin is None:
        return None, api_error("PERMISSION_DENIED",
                               "Faça login no painel para continuar.", 401)
    return admin, None


# --------------------------------------------------------------------------- #
# Payloads (nível de módulo — obrigatório com `from __future__ import annotations`)
# --------------------------------------------------------------------------- #

class LoginPayload(BaseModel):
    username: Optional[str] = None
    password: Optional[str] = None


class RegisterPayload(BaseModel):
    device_id: Optional[str] = None
    ios_version: Optional[str] = None
    ios_build: Optional[str] = None
    key: Optional[str] = None


# --------------------------------------------------------------------------- #
# App factory
# --------------------------------------------------------------------------- #

def create_app(db_path: Optional[Path] = None, data_dir: Optional[Path] = None) -> FastAPI:
    db_path = Path(db_path) if db_path else _env_path("EXTERNAL_DB_PATH",
                                                      DEFAULT_DATA_DIR / "external.db")
    data_dir = Path(data_dir) if data_dir else _env_path("EXTERNAL_DATA_DIR",
                                                         DEFAULT_DATA_DIR)
    packages_dir = data_dir / "packages"
    packages_dir.mkdir(parents=True, exist_ok=True)
    migrate(db_path)  # idempotente; chamado no startup de cada instância

    app = FastAPI(title="External iOS — Backend", version="1.0.0",
                  docs_url="/api/docs", openapi_url="/api/openapi.json")
    app.state.db_path = db_path
    app.state.packages_dir = packages_dir

    # ------------------------------------------------------------- painel --
    @app.get("/", include_in_schema=False)
    @app.get("/admin", include_in_schema=False)
    def panel() -> HTMLResponse:
        return HTMLResponse(ADMIN_HTML)

    # ------------------------------------------------------------ sessão ----
    @app.post("/api/admin/login")
    def admin_login(payload: LoginPayload, request: Request, response: Response):
        username = (payload.username or "").strip()
        password = payload.password or ""
        if not username or not password:
            return api_error("PERMISSION_DENIED", "Usuário e senha são obrigatórios.", 400)
        conn = open_db(request)
        try:
            row = conn.execute("SELECT * FROM admins WHERE username = ?",
                               (username,)).fetchone()
        finally:
            conn.close()
        if row is None or not secrets.compare_digest(
                row["password_hash"], hash_password(password, row["password_salt"])):
            return api_error("PERMISSION_DENIED", "Usuário ou senha incorretos.", 401)
        token = secrets.token_urlsafe(32)
        expires = utcnow() + SESSION_TTL
        conn = open_db(request)
        try:
            conn.execute("DELETE FROM sessions WHERE expires_at <= ?", (now_iso(),))
            conn.execute("INSERT INTO sessions (token, admin_id, created_at, expires_at) "
                         "VALUES (?, ?, ?, ?)",
                         (token, row["id"], now_iso(),
                          expires.isoformat(timespec="seconds").replace("+00:00", "Z")))
            conn.commit()
        finally:
            conn.close()
        response.set_cookie(SESSION_COOKIE, token, httponly=True, samesite="lax",
                            max_age=int(SESSION_TTL.total_seconds()), path="/")
        return {"ok": True, "username": row["username"]}

    @app.get("/api/admin/session")
    def admin_session(request: Request):
        admin = current_admin(request)
        return {"authenticated": admin is not None,
                "username": admin["username"] if admin else None}

    @app.post("/api/admin/logout")
    def admin_logout(request: Request, response: Response):
        token = request.cookies.get(SESSION_COOKIE)
        if token:
            conn = open_db(request)
            try:
                conn.execute("DELETE FROM sessions WHERE token = ?", (token,))
                conn.commit()
            finally:
                conn.close()
        response.delete_cookie(SESSION_COOKIE, path="/")
        return {"ok": True}

    # --------------------------------------------------------- publicação --
    @app.post("/api/admin/functions/publish")
    async def admin_publish(request: Request,
                            game: str = Form(...),
                            code: str = Form(...),
                            target_filename: str = Form(...),
                            version: str = Form(""),
                            file: UploadFile = File(...)):
        admin, err = require_admin(request)
        if err:
            return err

        game = (game or "").strip().lower()
        if game not in GAMES:
            return api_error("GAME_NOT_FOUND",
                             f"Jogo inválido: '{game}'. Use 'ff' ou 'max'.", 404)

        # 'code' aceita o ID completo ('ff:hs_alto') ou o sufixo ('hs_alto');
        # a validação é sempre contra os 6 IDs fixos da SPEC (§2).
        code = (code or "").strip().lower()
        function_id = code if ":" in code else f"{game}:{code}"
        meta = FUNCTION_DEFS.get(function_id)
        if meta is None or meta["game"] != game:
            return api_error("FUNCTION_NOT_FOUND",
                             f"Função '{function_id}' não existe para o jogo '{game}'.", 404)

        target_filename = (target_filename or "").strip()
        if not target_filename:
            return api_error("FUNCTION_NOT_FOUND", "target_filename é obrigatório.", 400)
        if (target_filename.startswith(("/", "\\"))
                or ".." in Path(target_filename).parts
                or "\r" in target_filename or "\n" in target_filename):
            return api_error("PERMISSION_DENIED",
                             "target_filename inválido (caminho não permitido).", 400)
        if not target_filename.isascii():
            return api_error("FUNCTION_NOT_FOUND",
                             "target_filename deve conter apenas caracteres ASCII.", 400)

        data = await file.read()
        if not data:
            return api_error("FUNCTION_NOT_FOUND", "Arquivo ausente ou vazio.", 400)

        conn = open_db(request)
        try:
            current = conn.execute(
                "SELECT current_version FROM functions WHERE id = ?",
                (function_id,)).fetchone()
            current_version = current["current_version"] if current else None
        finally:
            conn.close()

        if version.strip():
            try:
                version_int = int(version)
            except ValueError:
                version_int = None
            if version_int is None or version_int < 1:
                return api_error("UP_TO_DATE",
                                 "Versão inválida; use um inteiro positivo.", 409)
            if current_version is not None and version_int <= current_version:
                return api_error(
                    "UP_TO_DATE",
                    f"Já existe a versão {current_version}; "
                    f"publique uma versão maior que {current_version}.", 409)
        else:
            version_int = (current_version or 0) + 1

        file_hash = sha256_hex(data)
        uploaded_name = (file.filename or "").replace("\\", "/").rsplit("/", 1)[-1]
        safe_name = re.sub(r"[^A-Za-z0-9._-]", "_", uploaded_name) or "package.bin"

        stored_dir = packages_dir / function_id.replace(":", "_")
        stored_dir.mkdir(parents=True, exist_ok=True)
        stored_name = f"v{version_int}__{safe_name}"
        stored_path = stored_dir / stored_name
        stored_path.write_bytes(data)
        rel_path = str(stored_path.relative_to(packages_dir.parent))

        ts = now_iso()
        conn = open_db(request)
        try:
            conn.execute("""
                INSERT INTO functions
                    (id, game, code, name_pt, name_en, name_es, active,
                     current_version, target_filename, sha256, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    game = excluded.game,
                    code = excluded.code,
                    name_pt = excluded.name_pt,
                    name_en = excluded.name_en,
                    name_es = excluded.name_es,
                    active = 0,
                    current_version = excluded.current_version,
                    target_filename = excluded.target_filename,
                    sha256 = excluded.sha256,
                    updated_at = excluded.updated_at
            """, (function_id, meta["game"], meta["code"], meta["name_pt"],
                  meta["name_en"], meta["name_es"], version_int,
                  target_filename, file_hash, ts))
            conn.execute("""
                INSERT INTO packages (function_id, version, filename, sha256,
                                      file_path, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(function_id, version) DO UPDATE SET
                    filename = excluded.filename,
                    sha256 = excluded.sha256,
                    file_path = excluded.file_path,
                    created_at = excluded.created_at
            """, (function_id, version_int, safe_name, file_hash, rel_path, ts))
            conn.commit()
        finally:
            conn.close()

        logger.info("publish ok: %s v%s (%s) por %s", function_id, version_int,
                    file_hash[:12], admin["username"])
        return {
            "ok": True,
            "active": False,
            "message": "Publicado com sucesso. A função fica INATIVA até ser "
                       "ativada no painel.",
            "function": {"id": function_id, "game": meta["game"],
                         "code": meta["code"], "name_pt": meta["name_pt"],
                         "name_en": meta["name_en"], "name_es": meta["name_es"],
                         "active": False, "current_version": version_int,
                         "target_filename": target_filename, "sha256": file_hash},
            "package": {"function_id": function_id, "version": version_int,
                        "filename": safe_name, "sha256": file_hash},
        }

    def _set_active(request: Request, function_id: str, active: bool):
        admin, err = require_admin(request)
        if err:
            return err
        if function_id not in FUNCTION_DEFS:
            return api_error("FUNCTION_NOT_FOUND",
                             f"Função '{function_id}' não existe.", 404)
        conn = open_db(request)
        try:
            row = conn.execute("SELECT * FROM functions WHERE id = ?",
                               (function_id,)).fetchone()
            if row is None:
                return api_error("FUNCTION_NOT_FOUND",
                                 f"Função '{function_id}' ainda não foi publicada.", 404)
            if active and row["current_version"] is None:
                return api_error("FUNCTION_INACTIVE",
                                 "Publique um arquivo antes de ativar a função.", 409)
            conn.execute("UPDATE functions SET active = ?, updated_at = ? WHERE id = ?",
                         (1 if active else 0, now_iso(), function_id))
            conn.commit()
            row = conn.execute("SELECT * FROM functions WHERE id = ?",
                               (function_id,)).fetchone()
        finally:
            conn.close()
        return {"ok": True, "function": row_dict(row)}

    @app.post("/api/admin/functions/{function_id}/activate")
    def admin_activate(function_id: str, request: Request):
        return _set_active(request, function_id, True)

    @app.post("/api/admin/functions/{function_id}/deactivate")
    def admin_deactivate(function_id: str, request: Request):
        return _set_active(request, function_id, False)

    @app.get("/api/admin/functions")
    def admin_functions(request: Request):
        admin, err = require_admin(request)
        if err:
            return err
        conn = open_db(request)
        try:
            rows = conn.execute("SELECT * FROM functions ORDER BY id").fetchall()
        finally:
            conn.close()
        by_id = {r["id"]: r for r in rows}
        functions: List[Dict[str, Any]] = []
        for fid, meta in FUNCTION_DEFS.items():
            r = by_id.get(fid)
            functions.append({
                "id": fid, "game": meta["game"], "code": meta["code"],
                "name_pt": meta["name_pt"], "name_en": meta["name_en"],
                "name_es": meta["name_es"],
                "published": r is not None,
                "active": bool(r["active"]) if r is not None else False,
                "current_version": r["current_version"] if r is not None else None,
                "target_filename": r["target_filename"] if r is not None else None,
                "sha256": r["sha256"] if r is not None else None,
                "updated_at": r["updated_at"] if r is not None else None,
            })
        return {"functions": functions}

    # ------------------------------------------------------ dispositivo -----
    @app.post("/api/device/register")
    def device_register(payload: RegisterPayload, request: Request):
        device_id = (payload.device_id or "").strip()
        key = (payload.key or "").strip()
        if not device_id or not key:
            return api_error("INVALID_KEY",
                             "device_id e key são obrigatórios.", 400)
        conn = open_db(request)
        try:
            krow = conn.execute("SELECT * FROM access_keys WHERE key_hash = ?",
                                (hash_key(key),)).fetchone()
            if krow is None:
                return api_error("INVALID_KEY", "Chave de acesso inválida.", 401)
            if not krow["active"]:
                return api_error("INVALID_KEY", "Chave de acesso desativada.", 401)
            exp = parse_iso(krow["expires_at"])
            if exp is not None and exp <= utcnow():
                return api_error("KEY_EXPIRED", "Chave de acesso expirada.", 403)
            used = conn.execute(
                "SELECT COUNT(DISTINCT device_id) AS n FROM devices "
                "WHERE key_id = ? AND device_id != ?",
                (krow["id"], device_id)).fetchone()["n"]
            if used >= krow["device_limit"]:
                return api_error("DEVICE_LIMIT",
                                 "Limite de dispositivos da chave atingido.", 403)
            conn.execute("""
                INSERT INTO devices (device_id, key_id, ios_version, ios_build,
                                     last_seen_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(device_id, key_id) DO UPDATE SET
                    ios_version = excluded.ios_version,
                    ios_build = excluded.ios_build,
                    last_seen_at = excluded.last_seen_at
            """, (device_id, krow["id"], payload.ios_version, payload.ios_build,
                  now_iso()))
            conn.commit()
        finally:
            conn.close()
        return {"ok": True, "device_id": device_id, "key_id": krow["id"],
                "expires_at": krow["expires_at"],
                "device_limit": krow["device_limit"]}

    # --------------------------------------------------------- catálogo -----
    @app.get("/api/catalog")
    def catalog(request: Request, game: str = "", device_id: str = ""):
        game = (game or "").strip().lower()
        if game not in GAMES:
            return api_error("GAME_NOT_FOUND", f"Jogo '{game}' não encontrado.", 404)
        conn = open_db(request)
        try:
            if device_id:
                conn.execute("UPDATE devices SET last_seen_at = ? WHERE device_id = ?",
                             (now_iso(), device_id))
                conn.commit()
            rows = conn.execute(
                "SELECT * FROM functions WHERE game = ? AND active = 1 ORDER BY id",
                (game,)).fetchall()
        finally:
            conn.close()
        functions = [{
            "id": r["id"], "game": r["game"], "code": r["code"],
            "name_pt": r["name_pt"], "name_en": r["name_en"],
            "name_es": r["name_es"],
            "version": r["current_version"], "sha256": r["sha256"],
            "target_filename": r["target_filename"],
        } for r in rows]
        return {"game": game, "game_name": GAMES[game], "functions": functions}

    # ---------------------------------------------------------- download ----
    @app.get("/api/package/{function_id}")
    def package_download(request: Request, function_id: str, device_id: str = ""):
        if function_id not in FUNCTION_DEFS:
            return api_error("FUNCTION_NOT_FOUND",
                             f"Função '{function_id}' não existe.", 404)
        device_id = (device_id or "").strip()
        if not device_id:
            return api_error("PERMISSION_DENIED", "device_id é obrigatório.", 403)
        conn = open_db(request)
        try:
            fn = conn.execute("SELECT * FROM functions WHERE id = ?",
                              (function_id,)).fetchone()
            if fn is None or fn["current_version"] is None:
                return api_error("FUNCTION_NOT_FOUND",
                                 f"Função '{function_id}' não foi publicada.", 404)
            if not fn["active"]:
                return api_error("FUNCTION_INACTIVE",
                                 f"Função '{function_id}' não está ativada pelo dono.", 403)
            dev = conn.execute(
                "SELECT d.*, k.active AS k_active, k.expires_at AS k_expires "
                "FROM devices d JOIN access_keys k ON k.id = d.key_id "
                "WHERE d.device_id = ?", (device_id,)).fetchone()
            if dev is None:
                return api_error("PERMISSION_DENIED",
                                 "Dispositivo não registrado.", 403)
            if not dev["k_active"]:
                return api_error("INVALID_KEY",
                                 "Chave de acesso do dispositivo desativada.", 401)
            exp = parse_iso(dev["k_expires"])
            if exp is not None and exp <= utcnow():
                return api_error("KEY_EXPIRED",
                                 "Chave de acesso do dispositivo expirada.", 403)
            pkg = conn.execute(
                "SELECT * FROM packages WHERE function_id = ? AND version = ?",
                (function_id, fn["current_version"])).fetchone()
            if pkg is None:
                return api_error("FUNCTION_NOT_FOUND",
                                 "Arquivo do pacote não encontrado no servidor.", 404)
            conn.execute("UPDATE devices SET last_seen_at = ? WHERE device_id = ?",
                         (now_iso(), device_id))
            conn.commit()
        finally:
            conn.close()

        stored = packages_dir.parent / pkg["file_path"]
        if not stored.is_file():
            return api_error("FUNCTION_NOT_FOUND",
                             "Arquivo do pacote ausente no servidor.", 404)
        return FileResponse(
            str(stored),
            media_type="application/octet-stream",
            filename=Path(pkg["filename"]).name,
            headers={
                "X-Target-Filename": fn["target_filename"],
                "X-SHA256": pkg["sha256"],
                "X-Function-Id": function_id,
                "X-Version": str(pkg["version"]),
            })

    # ------------------------------------------------------------ saúde -----
    @app.get("/api/health")
    def health(request: Request):
        db_status = "ok"
        try:
            conn = open_db(request)
            try:
                conn.execute("SELECT 1").fetchone()
            finally:
                conn.close()
        except Exception:  # noqa: BLE001
            db_status = "error"
        return {"status": "ok" if db_status == "ok" else "degraded",
                "service": "external-ios-backend", "version": "1.0.0",
                "time": now_iso(), "database": db_status,
                "games": list(GAMES.keys())}

    # --------------------------------------------- erros sempre JSON --------
    @app.exception_handler(StarletteHTTPException)
    async def http_exception_handler(request: Request, exc: StarletteHTTPException):
        if exc.status_code == 404:
            return api_error("FUNCTION_NOT_FOUND", "Recurso não encontrado.", 404)
        if exc.status_code == 405:
            return api_error("PERMISSION_DENIED", "Método não permitido.", 405)
        return api_error("PERMISSION_DENIED", str(exc.detail), exc.status_code)

    @app.exception_handler(RequestValidationError)
    async def validation_exception_handler(request: Request,
                                           exc: RequestValidationError):
        return api_error("PERMISSION_DENIED", "Requisição inválida.", 422)

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception):
        logger.exception("erro interno: %s", exc)
        return api_error("NETWORK", "Erro interno do servidor.", 500)

    return app


# Instância padrão para `uvicorn app.main:app`.
app = create_app()
