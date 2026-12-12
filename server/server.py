"""External iOS publishing service. Python 3.11+."""
import argparse
import hashlib
import hmac
import json
import os
import re
import shutil
import sqlite3
import tempfile
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

ROOT = Path(__file__).resolve().parent
LIMIT = 64 * 1024 * 1024
GAMES = {"ff", "ffmax"}
FEATURES = {"high", "neck", "chest", "magic"}


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, payload, mime="application/json", cache="no-store"):
        if mime == "application/json":
            payload = json.dumps(payload, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(payload)))
        self.send_header("Cache-Control", cache)
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Content-Security-Policy", "default-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'")
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        path = urlsplit(self.path).path
        assets = {"/": ("index.html", "text/html; charset=utf-8"),
                  "/panel.js": ("panel.js", "text/javascript; charset=utf-8"),
                  "/panel.css": ("panel.css", "text/css; charset=utf-8")}
        if path in assets:
            name, mime = assets[path]
            return self.respond(200, (ROOT / name).read_bytes(), mime)
        if path == "/api/catalog":
            with sqlite3.connect(self.server.database) as db:
                db.row_factory = sqlite3.Row
                records = [dict(row) for row in db.execute(
                    "SELECT game, version, feature, filename, sha256 FROM releases ORDER BY updated DESC, game, feature")]
            for record in records:
                record["id"] = record["game"] + "." + record["feature"]
                record["url"] = "/files/" + record["sha256"]
            return self.respond(200, {"releases": records})
        if re.fullmatch(r"/files/[0-9a-f]{64}", path):
            try:
                stream = (self.server.blobs / path.split("/")[-1]).open("rb")
            except FileNotFoundError:
                return self.respond(404, {"error": "missing"})
            with stream:
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Content-Disposition", "attachment")
                self.send_header("X-Content-Type-Options", "nosniff")
                self.send_header("Content-Length", str(os.fstat(stream.fileno()).st_size))
                self.send_header("Cache-Control", "public, max-age=31536000, immutable")
                self.end_headers()
                shutil.copyfileobj(stream, self.wfile)
            return
        self.respond(404, {"error": "missing"})

    def do_POST(self):
        route = urlsplit(self.path)
        if route.path != "/api/publish":
            return self.respond(404, {"error": "missing"})
        header = self.headers.get("Authorization", "").encode()
        if not hmac.compare_digest(header, self.server.secret):
            return self.respond(401, {"error": "auth"})
        try:
            params = parse_qs(route.query, strict_parsing=True, max_num_fields=4)
            game, version, feature, filename = (
                params[key][0] for key in ("game", "version", "feature", "filename"))
            valid_name = (filename.strip() == filename and filename not in (".", "..")
                          and 0 < len(filename.encode()) <= 255
                          and not re.search(r'[/\\:\x00-\x1f\x7f]', filename))
            if (game not in GAMES or feature not in FEATURES or not valid_name
                    or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._+-]{0,63}", version)):
                raise ValueError
        except (ValueError, KeyError):
            return self.respond(400, {"error": "fields"})
        if self.headers.get("Transfer-Encoding") or len(self.headers.get_all("Content-Length", [])) != 1:
            return self.respond(411, {"error": "size"})
        try:
            size = int(self.headers["Content-Length"])
        except ValueError:
            return self.respond(400, {"error": "size"})
        if not 0 < size <= LIMIT:
            return self.respond(413, {"error": "size"})
        temporary = None
        try:
            digest = hashlib.sha256()
            with tempfile.NamedTemporaryFile(dir=self.server.blobs, delete=False) as stream:
                temporary = Path(stream.name)
                remaining = size
                while remaining:
                    chunk = self.rfile.read(min(1024 * 1024, remaining))
                    if not chunk:
                        return self.respond(400, {"error": "incomplete"})
                    stream.write(chunk)
                    digest.update(chunk)
                    remaining -= len(chunk)
                stream.flush()
                os.fsync(stream.fileno())
            checksum = digest.hexdigest()
            os.replace(temporary, self.server.blobs / checksum)
            with sqlite3.connect(self.server.database, timeout=15) as db:
                db.execute("""INSERT INTO releases VALUES (?, ?, ?, ?, ?, strftime('%Y-%m-%dT%H:%M:%fZ','now'))
                    ON CONFLICT(game,version,feature) DO UPDATE SET filename=excluded.filename,
                    sha256=excluded.sha256, updated=excluded.updated""",
                           (game, version, feature, filename, checksum))
            return self.respond(201, {"id": game + "." + feature, "sha256": checksum})
        except (sqlite3.Error, OSError):
            self.log_error("Publication storage or connection failure")
            return self.respond(500, {"error": "storage"})
        finally:
            if temporary:
                temporary.unlink(missing_ok=True)

    def setup(self):
        super().setup()
        self.connection.settimeout(60)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", default=8765, type=int)
    parser.add_argument("--data", type=Path, default=ROOT / "data")
    args = parser.parse_args()
    token = os.getenv("EXTERNAL_IOS_ADMIN_TOKEN", "")
    if not re.fullmatch(r"[!-~]{24,256}", token):
        parser.error("Set EXTERNAL_IOS_ADMIN_TOKEN to 24–256 visible ASCII characters.")
    blobs = args.data / "blobs"
    blobs.mkdir(parents=True, exist_ok=True)
    database = args.data / "catalog.sqlite3"
    with sqlite3.connect(database) as db:
        db.execute("""CREATE TABLE IF NOT EXISTS releases (
            game TEXT, version TEXT, feature TEXT, filename TEXT, sha256 TEXT, updated TEXT,
            PRIMARY KEY (game, version, feature))""")
    with ThreadingHTTPServer((args.host, args.port), Handler) as server:
        server.database, server.blobs = database, blobs
        server.secret = ("Bearer " + token).encode()
        print(f"External iOS: http://{args.host}:{server.server_port}", flush=True)
        server.serve_forever()


if __name__ == "__main__":
    main()
