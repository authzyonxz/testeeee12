import sys, tempfile, sqlite3
from pathlib import Path
sys.path.insert(0, '.')
from fastapi.testclient import TestClient
from fastapi.exceptions import RequestValidationError
from app.main import create_app, hash_password, now_iso

tmp = tempfile.TemporaryDirectory()
dd = Path(tmp.name)
app = create_app(db_path=dd / 't.db', data_dir=dd)
app.exception_handlers.pop(RequestValidationError, None)
c = TestClient(app, raise_server_exceptions=False)
conn = sqlite3.connect(str(dd / 't.db'))
conn.execute("INSERT INTO admins (username, password_hash, password_salt, created_at) VALUES (?,?,?,?)",
             ('admin', hash_password('External@123456', 'testsalt'), 'testsalt', now_iso()))
conn.commit()
conn.close()
r = c.post('/api/admin/login', json={'username': 'admin', 'password': 'External@123456'})
print('login:', r.status_code, r.text[:400])
