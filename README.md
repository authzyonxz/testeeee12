# External iOS — © ruanwq (All rights reserved)

App UIKit (arm64, iOS 14+) com **camada de acesso herdada do 3106** (sem
jailbreak): kernel (17.0–18.7.1) · bad_query (26.0–26.6.1) · worse_query
(26.7–27.2.1 + 27.3 experimental, exige App Group).

- **Início**: alterna Free Fire / Free Fire MAX → funções publicadas pelo painel
  (HS alto, HS pescoço + antena, HS peito, bala mágica) → ativa/desativa com
  switch nativo. O app resolve o container do jogo automaticamente
  (`com.dts.freefireth` / `com.dts.freefiremax`) pela camada de acesso; o
  seletor de pasta continua como fallback.
- **Aplicação**: baixa do catálogo → valida SHA-256 → busca o arquivo pelo nome
  completo dentro do container → backup com journal → substitui. Desativar
  restaura o original.
- **Conta**: bateria, iOS, build, compatibilidade (matriz 17–27) e **Acesso**
  (kernel: toque para ativar; bad_query/worse_query: automático).

## Build (CI ou local)

GitHub Actions: `.github/workflows/build.yml` compila o IPA sem assinatura
(clang + SDK iPhoneOS 18.6 + lld) e roda os testes do backend.

Local com Theos (macOS/Linux + SDK):

```sh
make clean package FINALPACKAGE=1
```

Antes de compilar, defina `EXCatalogBaseURL` em `app/BuildConfig.h` (origem
HTTPS do painel). Assinatura: AltStore/SideStore/Sideloadly. **iOS 26.7+/27
exige App Group** (`group.com.ruanwq.externalios`) — edite `entitlements.plist`
com seu TEAM ID.

## Painel (server/)

```sh
EXTERNAL_IOS_ADMIN_TOKEN=seu-token python3 server/server.py
```

Publicação: `POST /api/publish?game=ff|ffmax&version=...&feature=high|neck|chest|magic&filename=...`
com header `Authorization: Bearer seu-token` e o arquivo no corpo.

External iOS — All rights reserved · ruanwq
