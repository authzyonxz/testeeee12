# EXTERNAL iOS — SPEC v1.1 (fonte da verdade)

> Projeto: **External iOS** · Copyright: **All rights reserved — ruanwq**
> App iOS compilável em **Theos** (Objective-C/C++) **SEM jailbreak** + **backend web de publicação**.
> **Sistema de acesso herdado do repositório 3106** (mesma matriz de compatibilidade; ver §4).
> Idiomas: **pt-BR (padrão), en, es**. Estilo: dark, UIKit, SF Symbols, toggles/alertas padrão Apple.

---

## 1. Visão

App iOS instalado como o 3106 (assinado via AltStore/SideStore/Sideloadly, **sem jailbreak**), com duas abas:
- **Início**: alternador de jogo → funções publicadas pelo dono → toggle liga/desliga → baixa o arquivo do backend, **procura pelo nome completo dentro do container do jogo** (acesso via sandbox grant), faz **backup do original** e **substitui**. Desativar = **restaura o original**.
- **Conta**: bateria (%), versão/build do iOS, compatibilidade (matriz 3106), status do **sistema de acesso** (key do dispositivo) e créditos (© ruanwq).

## 2. Jogos e funções

| Jogo | Bundle ID | Funções (mesmas 3) |
|---|---|---|
| Free Fire | `com.dts.freefireth` | HS Alto · HS Pescoço + Antena · HS Peito |
| Free Fire MAX | `com.dts.freefiremax` | HS Alto · HS Pescoço + Antena · HS Peito |

**IDs internos únicos** (usados no backend e no app):

| ID | Nome |
|---|---|
| `ff:hs_alto` | Free Fire · HS Alto |
| `ff:hs_pescoco` | Free Fire · HS Pescoço + Antena |
| `ff:hs_peito` | Free Fire · HS Peito |
| `max:hs_alto` | Free Fire MAX · HS Alto |
| `max:hs_pescoco` | Free Fire MAX · HS Pescoço + Antena |
| `max:hs_peito` | Free Fire MAX · HS Peito |

Cada publicação define o **target_filename**: nome COMPLETO do arquivo a ser procurado/substituído dentro do container (ex.: `assets/script.hs`). A busca é recursiva no container do jogo; se o arquivo não existir → erro claro.

## 3. Fluxo de injeção (app)

```
toggle ON
  → GET /api/catalog?game=ff  (verifica versão ativa publicada)
  → GET /api/package/ff:hs_alto  (baixa o arquivo + sha256 + target_filename)
  → valida sha256 → salva em Documents/ExternaliOS/downloads/<id>/<filename>
  → grant de acesso ao container do jogo (SandboxAccess §4)
      1. procura recursivo do arquivo pelo nome no container
      2. backup do original em Documents/ExternaliOS/backups/... (nunca sobrescreve)
      3. copia o novo por cima (preserva permissões)
  → release do grant
  → UIAlertController: "Injetado com sucesso" [Fechar]   (ou erro claro)
toggle OFF
  → grant → restaura do backup → release
  → UIAlertController: "Desativado com sucesso" [Fechar]
```

## 4. Camada de acesso (herdada do 3106 — SEM jailbreak)

Mesmo mecanismo do repositório 3106, integrado ao app Theos (C/ObjC compilados direto):
- **kernel** (kexploit_opa334 + offsets + sandbox_escape + vnode): iOS **17.0–18.7.1** (ativação manual no app).
- **bad_query** (bad_query.c + mcm_bridge): iOS **26.0–26.6.1**.
- **worse_query** (worse_query.m): iOS **26.7–27.2.1** (+ 27.3 beta experimental). **Exige App Group entitlement** na assinatura.
- API única: `grant(path) → handle` / `release(handle)` — o resto do app não muda.
- Fontes a copiar de `projeto-3106/src/3106-main/ThreeOneOSSix/`: `exploit/` e `kexploit/` (adaptar: remover Swift, expor C/ObjC via header próprio `XAccess.h`).
- Assinatura: como o 3106 (AltStore/SideStore/Sideloadly, App ID explícito com App Groups para iOS 26.7+/27).

## 5. Backend (FastAPI + SQLite)

Tabelas:
- `admins` (login painel) · `functions` (id PK ex. `ff:hs_alto`, game, code, nomes pt/en/es, active, current_version, target_filename, sha256, updated_at) · `packages` (function_id, version, filename, sha256, created_at) · `access_keys` (key_hash, active, expires_at, device_limit) · `devices` (device_id, key_id, ios_version, ios_build, last_seen_at) · `sessions`.
- Publicação (admin): upload do arquivo → fica **inativo** até o admin **ativar** (toggle no painel). Uma função ativa = uma versão servida.

API:
| Método | Rota | Uso |
|---|---|---|
| POST | `/api/admin/login` | login do painel |
| POST | `/api/admin/functions/publish` | multipart: game, code, target_filename, version, file |
| POST | `/api/admin/functions/{id}/activate` · `/deactivate` | toggle da função |
| GET | `/api/admin/functions` | lista com status (painel) |
| POST | `/api/device/register` | {device_id, ios_version, ios_build, key} → valida key de acesso |
| GET | `/api/catalog?game=ff&device_id=` | funções ATIVAS do jogo (id, nome, versão, sha256) |
| GET | `/api/package/{id}?device_id=` | download do arquivo ativo (+ headers X-Target-Filename, X-SHA256) |
| GET | `/api/health` | saúde do serviço |

Erros (sempre JSON): `{"error": {"code": "X", "message": "..."}}` — mensagens localizáveis no app.

## 6. Códigos de erro (app + backend + helper)

| Código | Significado |
|---|---|
| `INVALID_KEY` | Chave de acesso inválida |
| `KEY_EXPIRED` | Chave expirada |
| `DEVICE_LIMIT` | Limite de dispositivos da chave |
| `GAME_NOT_FOUND` | Jogo não encontrado |
| `FUNCTION_NOT_FOUND` | Função não existe |
| `FUNCTION_INACTIVE` | Função não ativada pelo dono |
| `UP_TO_DATE` | Já está na versão publicada |
| `NETWORK` | Falha de rede |
| `CHECKSUM_MISMATCH` | Arquivo baixado corrompido |
| `FILE_NOT_FOUND_IN_CONTAINER` | Arquivo não encontrado no container do jogo |
| `BACKUP_FAILED` | Falha ao criar backup |
| `REPLACE_FAILED` | Falha ao substituir arquivo |
| `RESTORE_FAILED` | Falha ao restaurar original |
| `INCOMPATIBLE_IOS` | iOS fora da matriz suportada |
| `EXPLOIT_FAILED` | Falha ao obter acesso (kernel/bad_query/worse_query) |
| `ACCESS_GRANT_FAILED` | Falha no grant do container do jogo |
| `APP_GROUP_MISSING` | Sem App Group (necessário no iOS 26.7+/27) |
| `PERMISSION_DENIED` | Sem permissão de escrita |

## 7. Aba Conta

- Bateria: `UIDevice.batteryLevel` (%), com `isBatteryMonitoringEnabled`.
- iOS: versão + build (`UIDevice.systemVersion` + build via gestalt).
- Compatibilidade: matriz do 3106 — iOS 17.0–18.7.1 (kernel) · 26.0–26.6.1 (bad_query) · 26.7–27.2.1 (worse_query) · 27.3b1 experimental; verde "Compatível" / vermelho "Incompatível".
- Sistema de acesso: status da key (registrada/validade), device_id, última sincronização.
- Créditos: **External iOS — All rights reserved · ruanwq**.

## 8. Design

- Dark theme (fundo #0B0D12, cards #151923, accent #7C5CFF), UIKit nativo, SF Symbols, UISwitch e UIAlertController padrão Apple.
- Abas: **Início** (house.fill) · **Conta** (person.crop.circle). Ícones de função: scope/crosshair (HS Alto), figure.archery (Pescoço), heart (Peito).
- Navegação otimizada: tabelas em grupo, alternador de jogo em segmented control no topo, células com switch à direita, estado "baixando/aplicando" com activity indicator.

## 9. Estrutura do repositório (workspace)

```
projeto-external-ios/
├── docs/SPEC.md          (este arquivo — lead)
├── design/               (agente A: mockups, paleta, assets, DESIGN.md)
├── app/                  (agente B: projeto Theos completo)
│   ├── Makefile, control, ExternaliOS.plist, postinst
│   ├── Sources/ (AppDelegate, Home, Account, InjectionService, APIClient, Models...)
│   ├── helper/main.c
│   └── Resources/Localizations (pt-BR/en/es .strings)
├── backend/              (agente C: FastAPI + painel admin + testes)
└── qa/                   (agente D: relatórios, testes, patches)
```

## 10. Build (Theos — SEM jailbreak)

- Requer macOS/Linux + Theos + SDK iOS. `make package` → **`.app` / IPA sem assinatura** (não .deb).
- Assinatura externa (como o 3106): AltStore/SideStore/Sideloadly com Apple ID, ou ldid/ios-deploy.
- iOS 26.7+/27 exige **App Group** na assinatura (worse_query) — documentar no README.
- Windows: build não disponível — QA faz validação estática (Makefile/plist XML/strings/referências).
