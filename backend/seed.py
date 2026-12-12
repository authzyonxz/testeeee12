"""Seed do backend External iOS.

Cria (idempotente):
  - admin:            admin / External@123456
  - access key teste: ativa, sem expiração, limite 5 dispositivos

Uso (a partir de backend/):
    python seed.py
    # ou, para escolher a chave de teste:
    EXTERNAL_SEED_KEY=MINHA-CHAVE python seed.py
"""
import os
import secrets
import sqlite3
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from app.main import (DEFAULT_DATA_DIR, _env_path, hash_key, hash_password,
                      migrate, now_iso)

ADMIN_USERNAME = "admin"
ADMIN_PASSWORD = "External@123456"
DEFAULT_DEVICE_LIMIT = 5  # dispositivos por chave de teste


def main() -> None:
    db_path = _env_path("EXTERNAL_DB_PATH", DEFAULT_DATA_DIR / "external.db")
    migrate(db_path)

    conn = sqlite3.connect(str(db_path))
    conn.row_factory = sqlite3.Row
    try:
        # --- admin (upsert; garante a senha conhecida) ---------------------
        salt = os.environ.get("EXTERNAL_SEED_SALT") or secrets.token_hex(16)
        row = conn.execute("SELECT * FROM admins WHERE username = ?",
                           (ADMIN_USERNAME,)).fetchone()
        if row is None:
            conn.execute(
                "INSERT INTO admins (username, password_hash, password_salt, created_at) "
                "VALUES (?, ?, ?, ?)",
                (ADMIN_USERNAME, hash_password(ADMIN_PASSWORD, salt), salt, now_iso()))
            print(f"[seed] admin criado: {ADMIN_USERNAME}")
        else:
            conn.execute(
                "UPDATE admins SET password_hash = ?, password_salt = ? WHERE id = ?",
                (hash_password(ADMIN_PASSWORD, salt), salt, row["id"]))
            print(f"[seed] admin atualizado: {ADMIN_USERNAME}")

        # --- access key de teste (ativa) ------------------------------------
        key = os.environ.get("EXTERNAL_SEED_KEY") or \
            f"EXT-{secrets.token_hex(8).upper()}"
        existing = conn.execute("SELECT * FROM access_keys WHERE key_hash = ?",
                                (hash_key(key),)).fetchone()
        if existing is None:
            conn.execute(
                "INSERT INTO access_keys (key, key_hash, active, expires_at, "
                "device_limit, created_at) VALUES (?, ?, 1, NULL, ?, ?)",
                (key, hash_key(key), DEFAULT_DEVICE_LIMIT, now_iso()))
            print("[seed] access key de teste criada (ativa, sem expiração, "
                  f"limite {DEFAULT_DEVICE_LIMIT} dispositivos)")
        else:
            conn.execute(
                "UPDATE access_keys SET active = 1, expires_at = NULL, "
                "device_limit = ? WHERE id = ?",
                (DEFAULT_DEVICE_LIMIT, existing["id"]))
            print("[seed] access key de teste já existia; reativada")

        conn.commit()
        n_keys = conn.execute(
            "SELECT COUNT(*) AS n FROM access_keys WHERE active = 1").fetchone()["n"]
    finally:
        conn.close()

    print("=" * 62)
    print("Painel admin : http://127.0.0.1:8000/")
    print(f"Admin        : {ADMIN_USERNAME} / {ADMIN_PASSWORD}")
    print(f"Access key   : {key}")
    print(f"Chaves ativas: {n_keys}")
    print("=" * 62)


if __name__ == "__main__":
    main()
