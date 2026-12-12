# External iOS — © ruanwq (All rights reserved)

Aplicativo iOS compilável em **Theos** (Objective-C/C++, sem jailbreak) com
sistema de injeção por substituição de arquivo nos containers de **Free Fire**
(`com.dts.freefireth`) e **Free Fire MAX** (`com.dts.freefiremax`), usando a
camada de acesso herdada do 3106 (kernel / bad_query / worse_query).

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `app/` | Projeto Theos completo (Makefile, Sources ObjC++, camada 3106 vendored, localizações pt-BR/en/es) |
| `backend/` | Site de publicação das funções (FastAPI + painel admin + API) |
| `design/` | DESIGN.md, mockups, paleta e chaves de localização |
| `docs/` | SPEC v1.1 (arquitetura completa) |
| `qa/` | Suite de validação (31 checagens) e relatórios |

## Build (GitHub Actions)

O workflow `.github/workflows/build.yml` compila o app Theos (IPA sem
assinatura) e roda os testes do backend automaticamente. Também é possível
compilar localmente (macOS/Linux + Theos + SDK iOS):

```bash
cd app
make package FINALPACKAGE=1
```

Assinatura: AltStore/SideStore/Sideloadly. **iOS 26.7+/27 exige App Group**
(`group.com.ruanwq.externalios`) na assinatura — edite `app/entitlements.plist`
com seu TEAM ID.

## Funções (IDs internos únicos)

`ff:hs_alto` · `ff:hs_pescoco` · `ff:hs_peito` · `max:hs_alto` · `max:hs_pescoco` · `max:hs_peito`

Fluxo: publica o arquivo no painel → ativa com toggle → o cliente liga o switch
no app → baixa → valida SHA-256 → busca pelo nome completo no container →
backup do original → substitui. Desativar restaura o original.

External iOS — All rights reserved · ruanwq
