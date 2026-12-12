# CONTRACT BASELINE — External iOS (extraído da SPEC v1.1)

Referência de contrato usada pelo QA para validar app/backend. Fonte: `docs/SPEC.md` (v1.1).

## Jogos e bundle IDs

| game | Bundle ID | Funções (IDs) |
|---|---|---|
| `ff` | `com.dts.freefireth` | `ff:hs_alto`, `ff:hs_pescoco`, `ff:hs_peito` |
| `max` | `com.dts.freefiremax` | `max:hs_alto`, `max:hs_pescoco`, `max:hs_peito` |

Bundle ID do app: `com.ruanwq.externalios` (definido na task-5).

## Arquitetura (v1.1 — SEM jailbreak)

- App instalado como o 3106 (AltStore/SideStore/Sideloadly), build Theos → **`.app`/IPA** (NÃO .deb; SEM helper setuid).
- Camada de acesso herdada do 3106 (fontes de `projeto-3106/src/3106-main/ThreeOneOSSix/`: `exploit/` e `kexploit/`; expor C/ObjC via header próprio `XAccess.h`; remover Swift):
  - `kernel` (kexploit_opa334 + offsets + sandbox_escape + vnode): iOS **17.0–18.7.1** (ativação manual no app).
  - `bad_query` (bad_query.c + mcm_bridge): iOS **26.0–26.6.1**.
  - `worse_query` (worse_query.m): iOS **26.7–27.2.1** (+ 27.3 beta experimental) — **exige App Group entitlement**.
- API única: `grant(path) → handle` / `release(handle)`.
- Fluxo toggle ON: catalog → package → sha256 → `Documents/ExternaliOS/downloads/<id>/<filename>` → grant → busca recursiva → backup (nunca sobrescreve) → substitui preservando permissões → release → alerta "Injetado com sucesso" [Fechar].
- toggle OFF: grant → restore do backup → release → alerta "Desativado com sucesso" [Fechar].

## API (SPEC §5)

| Método | Rota | Corpo/params | Resposta esperada |
|---|---|---|---|
| POST | `/api/admin/login` | credentials do painel | token de sessão |
| POST | `/api/admin/functions/publish` | multipart: `game`, `code`, `target_filename`, `version`, `file` | função criada **inativa** |
| POST | `/api/admin/functions/{id}/activate` | — | função ativa (1 versão servida) |
| POST | `/api/admin/functions/{id}/deactivate` | — | função inativa |
| GET | `/api/admin/functions` | — | lista com status |
| POST | `/api/device/register` | JSON `{device_id, ios_version, ios_build, key}` | registro/validação da access key |
| GET | `/api/catalog?game=ff&device_id=` | query | funções ATIVAS (id, nome, versão, sha256) |
| GET | `/api/package/{id}?device_id=` | query | arquivo ativo + headers `X-Target-Filename`, `X-SHA256` |
| GET | `/api/health` | — | saúde do serviço |

- Erros SEMPRE JSON: `{"error": {"code": "X", "message": "..."}}`
- Função ativa = uma versão servida. Publicação NÃO ativa automaticamente.

## Códigos de erro (SPEC §6 v1.1 — 18 códigos)

`INVALID_KEY`, `KEY_EXPIRED`, `DEVICE_LIMIT`, `GAME_NOT_FOUND`, `FUNCTION_NOT_FOUND`,
`FUNCTION_INACTIVE`, `UP_TO_DATE`, `NETWORK`, `CHECKSUM_MISMATCH`,
`FILE_NOT_FOUND_IN_CONTAINER`, `BACKUP_FAILED`, `REPLACE_FAILED`, `RESTORE_FAILED`,
`INCOMPATIBLE_IOS`, `EXPLOIT_FAILED`, `ACCESS_GRANT_FAILED`, `APP_GROUP_MISSING`,
`PERMISSION_DENIED`

(v1.1 removeu `HELPER_MISSING` e `NOT_JAILBROKEN` da v1.0 e adicionou `EXPLOIT_FAILED`,
`ACCESS_GRANT_FAILED`, `APP_GROUP_MISSING`.)

## Compatibilidade (SPEC §7 — matriz 3106)

- iOS **17.0–18.7.1** (kernel) · **26.0–26.6.1** (bad_query) · **26.7–27.2.1** (worse_query) · **27.3b1** experimental.
- Aba Conta: verde "Compatível" / vermelho "Incompatível".

## Aba Conta (SPEC §7)

Bateria %, iOS versão+build (gestalt), compatibilidade (matriz acima), status da key/device_id/última
sincronização, créditos "External iOS — All rights reserved · ruanwq".

## Design (SPEC §8)

Dark (#0B0D12 fundo, #151923 cards, #7C5CFF accent), SF Symbols: abas house.fill/person.crop.circle;
ícones de função scope (HS Alto), figure.archery (Pescoço), heart (Peito); segmented control ff/max;
UISwitch; UIAlertController padrão.

## Localização

pt-BR (padrão), en, es — chaves em `design/LOCALIZATION-KEYS.md` (task-4) e `app/Resources/Localizations/*.strings`.
Mensagens de erro do backend são localizáveis no app pelos códigos da §6.
