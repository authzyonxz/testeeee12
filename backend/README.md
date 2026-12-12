# External iOS — Backend (painel + API)

Backend de publicação do **External iOS** (SPEC v1.1, `docs/SPEC.md` §5/§6): site/painel onde o
dono publica e ativa as funções, e API consumida pelo app iOS.

- FastAPI + SQLite (modo **WAL**), migração idempotente no startup.
- Painel admin em uma página (login por cookie de sessão): upload por jogo/função,
  toggle ativar/desativar, lista com versão/status/última atualização.
- Todos os erros no formato da SPEC: `{"error": {"code": "...", "message": "..."}}`.

## Estrutura

```
backend/
├── app/
│   ├── __init__.py
│   ├── main.py      # FastAPI: tabelas, migração, endpoints, painel
│   └── admin.html   # painel admin (uma página + login, dark #0B0D12/#151923/#7C5CFF)
├── tests/
│   └── test_api.py  # testes de API (unittest + TestClient)
├── seed.py          # cria admin admin/External@123456 + access key de teste ativa
├── requirements.txt
└── README.md
```

Dados em runtime (criados automaticamente):

- `data/external.db` — SQLite (WAL)
- `data/packages/<funcao>/v<versao>__<arquivo>` — arquivos publicados

## Como rodar local

Python do DSH (não crie venv — fastapi/uvicorn/httpx/python-multipart já estão instalados):

```
C:\Users\Administrador\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe
```

A partir de `projeto-external-ios/backend/`:

```powershell
# 1) seed: cria admin + access key de teste (imprime a chave)
& "C:\Users\Administrador\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe" seed.py

# 2) subir o servidor
& "C:\Users\Administrador\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe" -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

- Painel admin: http://127.0.0.1:8000/ — login `admin` / `External@123456`
- OpenAPI/docs: http://127.0.0.1:8000/api/docs
- Health: http://127.0.0.1:8000/api/health

### Testes

```powershell
cd projeto-external-ios\backend
& "C:\Users\Administrador\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe" tests\test_api.py
```

Os testes usam banco e diretório temporários por caso (não tocam em `data/`).

## Variáveis de ambiente

| Variável | Padrão | Uso |
|---|---|---|
| `EXTERNAL_DB_PATH` | `backend/data/external.db` | caminho do SQLite |
| `EXTERNAL_DATA_DIR` | `backend/data` | diretório de dados (pacotes em `<dir>/packages/`) |
| `EXTERNAL_SEED_KEY` | gerada aleatória | valor da access key criada pelo seed |

## API (SPEC §5)

Todas as rotas erram com `{"error":{"code","message"}}` (JSON).

| Método | Rota | Descrição |
|---|---|---|
| POST | `/api/admin/login` | JSON `{username, password}` → cookie de sessão (24 h) |
| POST | `/api/admin/functions/publish` | multipart: `game`, `code`, `target_filename`, `version`, `file` — cria/atualiza pacote e deixa a função **INATIVA** até ativação |
| POST | `/api/admin/functions/{id}/activate` | ativa (passa a servir a versão atual) |
| POST | `/api/admin/functions/{id}/deactivate` | desativa |
| GET | `/api/admin/functions` | lista das 6 funções com versão/status (painel) |
| POST | `/api/device/register` | JSON `{device_id, ios_version, ios_build, key}` — valida a access key |
| GET | `/api/catalog?game=ff&device_id=…` | funções **ATIVAS** do jogo (id, nomes, versão, sha256, target_filename) |
| GET | `/api/package/{id}?device_id=…` | download do arquivo ativo; headers `X-Target-Filename`, `X-SHA256` (+ `X-Function-Id`, `X-Version`) |
| GET | `/api/health` | saúde do serviço |
| GET | `/` e `/admin` | painel admin (HTML) |

Extras do painel (fora da SPEC, sem conflito): `GET /api/admin/session`, `POST /api/admin/logout`.

### Regras

- **IDs fixos** (SPEC §2): `ff:hs_alto`, `ff:hs_pescoco`, `ff:hs_peito`, `max:hs_alto`,
  `max:hs_pescoco`, `max:hs_peito`. `code` aceita o ID completo ou o sufixo (`hs_alto`),
  sempre validado contra os 6 IDs e contra o `game` informado.
- **Publicar → inativo.** O pacote sobe, `current_version`/`sha256`/`target_filename` são
  atualizados e a função fica `active=0` até o toggle no painel (SPEC: "upload → fica inativo
  até o admin ativar").
- `version` vazia = auto (`current + 1`, primeira = 1); publicar versão ≤ atual → `UP_TO_DATE`.
- `target_filename` deve ser ASCII e sem path absoluto/`..` (vai nos headers do download).
- **Download** exige função ativa **e** `device_id` registrado (key do dispositivo ainda
  ativa/não expirada).
- **Registro**: re-registrar o mesmo `device_id` na mesma chave atualiza dados e não conta
  contra o limite; `device_limit` conta `device_id` distintos por chave.

## Códigos de erro (SPEC v1.1 §6)

`INVALID_KEY` · `KEY_EXPIRED` · `DEVICE_LIMIT` · `GAME_NOT_FOUND` · `FUNCTION_NOT_FOUND` ·
`FUNCTION_INACTIVE` · `UP_TO_DATE` · `NETWORK` · `CHECKSUM_MISMATCH` ·
`FILE_NOT_FOUND_IN_CONTAINER` · `BACKUP_FAILED` · `REPLACE_FAILED` · `RESTORE_FAILED` ·
`INCOMPATIBLE_IOS` · `EXPLOIT_FAILED` · `ACCESS_GRANT_FAILED` · `APP_GROUP_MISSING` ·
`PERMISSION_DENIED`.

Mapeamento de HTTP status usado pelo backend:

| HTTP | Código SPEC |
|---|---|
| 400 | `INVALID_KEY`, `PERMISSION_DENIED`, `FUNCTION_NOT_FOUND` (payload/campos inválidos) |
| 401 | `INVALID_KEY`, `PERMISSION_DENIED` (login/sessão) |
| 403 | `KEY_EXPIRED`, `DEVICE_LIMIT`, `FUNCTION_INACTIVE`, `PERMISSION_DENIED` |
| 404 | `GAME_NOT_FOUND`, `FUNCTION_NOT_FOUND` |
| 405 | `PERMISSION_DENIED` |
| 409 | `UP_TO_DATE` |
| 422 | `PERMISSION_DENIED` (JSON malformado) |
| 500 | `NETWORK` |

Para casos de validação sem código específico na SPEC, usamos o código mais próximo com
mensagem clara (ex.: versão ≤ atual → `UP_TO_DATE`; rota inexistente → `FUNCTION_NOT_FOUND`).

## Deploy

- **1 worker** (SQLite; WAL já atenua contenção). Com uvicorn:
  `uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 1`.
- Atrás de reverse proxy (nginx) com TLS; o painel usa cookie `HttpOnly; SameSite=Lax`
  (adicione `Secure` atrás de HTTPS).
- Exemplo systemd (ajuste caminhos):

```ini
[Unit]
Description=External iOS backend
After=network.target

[Service]
WorkingDirectory=/opt/external-ios/backend
Environment=EXTERNAL_DB_PATH=/var/lib/external-ios/external.db
Environment=EXTERNAL_DATA_DIR=/var/lib/external-ios
ExecStart=/usr/bin/python3 -m uvicorn app.main:app --host 127.0.0.1 --port 8000
Restart=always

[Install]
WantedBy=multi-user.target
```

- Backup: copie `external.db` (com WAL: faça `sqlite3 external.db ".backup backup.db"` ou
  pare o serviço) e o diretório `packages/`.
- Segurança: troque a senha do admin e a access key de seed em produção; mantenha
  `EXTERNAL_DB_PATH` fora da raiz web.

© External iOS — All rights reserved · ruanwq
