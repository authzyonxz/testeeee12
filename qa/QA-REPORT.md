# QA-REPORT — External iOS (Fase 1)

> Data: 2026-12-12 · Suite: `qa/tools/run_validation.py` · Resultado: **25/25 PASS**

## 1. Backend (projeto-external-ios/backend)

- **35/35 testes de API OK** (`tests/test_api.py`): login, publish (cria inativa,
  auto-versão, códigos inválidos, target_filename com path traversal bloqueado),
  activate/deactivate, catalog, download com headers `X-Target-Filename`/`X-SHA256`,
  register com key inválida/desativada/expirada, formato de erro JSON.
- **Bug corrigido durante o QA**: `from __future__ import annotations` +
  modelos Pydantic locais (`LoginPayload`/`RegisterPayload`) faziam o FastAPI
  tratar o body como query param (login 422). Corrigido movendo os modelos para
  o nível do módulo. 25 falhas → 0.

## 2. Projeto Theos (projeto-external-ios/app) — validação estática

| Checagem | Resultado |
|---|---|
| `ExternaliOS-Info.plist` e `entitlements.plist` (XML) | PASS |
| Makefile: alvos, Sources, RESOURCE_DIRS, application.mk | PASS |
| Localizable.strings pt-BR/en/es | PASS (50 chaves, paridade total) |
| Códigos de erro app == SPEC §6 | PASS (18 códigos + fallback UNKNOWN) |
| Imports dos Sources resolvem | PASS |
| Camada 3106 vendored (bad_query, worse_query, kexploit, mcm) | PASS |
| IDs únicos das 6 funções presentes no app e no backend | PASS |

## 3. Achados / pendências (não bloqueiam)

1. ~~[MÉDIA] Kernel path iOS 17/18~~ **RESOLVIDO**: `xaccess_kernel_setup()`
   agora executa a cadeia REAL do 3106 (kexploit_opa334 → proc_self →
   sandbox_escape → probe), em thread de fundo (botão "Ativar Acesso").
2. **[BAIXA] Ícone do app** não incluído — adicionar AppIcon no Resources.
3. **[BAIXA] Build real** (Theos) não é possível em Windows — validado
   estaticamente; compilar em macOS/Linux antes de distribuir.
4. **[INFO] `ios_build`** é enviado vazio no register (preenchido na tela Conta
   via sysctl); alinhar o XInjectionService para usar a mesma função do Account.

## 4. Go/No-Go

- Backend: **GO** (testado e funcional localmente).
- Theos app: **GO com ressalvas** — código completo e consistente estaticamente;
  pendências 1–4 acima antes de device real.
