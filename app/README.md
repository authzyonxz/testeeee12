# External iOS — app Theos (SEM jailbreak)

App iOS compilado com **Theos** (Objective-C/C++), usando a **camada de acesso
herdada do 3106** (kernel / bad_query / worse_query). Não requer jailbreak:
instale como o 3106 (assinatura AltStore/SideStore/Sideloadly).

## Estrutura

```
app/
├── Makefile                  # Theos (target app:clang, arm64/arm64e, iOS 17+)
├── ExternaliOS-Info.plist    # Info do app (com.ruanwq.externalios)
├── entitlements.plist        # App Group (obrigatório p/ iOS 26.7+/27)
├── Sources/
│   ├── main.mm, AppDelegate  # UITabBarController com abas Início/Conta
│   ├── XModels / XError      # jogos, funções (IDs únicos), códigos de erro
│   ├── XAccess               # camada 3106: backend por versão + grant/release
│   ├── XAPIClient            # endpoints da SPEC (register/catalog/package)
│   ├── XInjectionService     # baixa → sha256 → busca no container → backup → substitui → restaura
│   ├── Home/Account          # telas (segmented control, UISwitch, alertas Apple)
│   └── access/               # fontes vendored do 3106 (bad_query, worse_query, kexploit, mcm)
└── Resources/                # Localizable.strings: pt-BR (padrão), en, es
```

## Build

Requer macOS/Linux + [Theos](https://theos.dev) + SDK iOS (17+):

```bash
make package            # gera .app (e IPA com make package FINALPACKAGE=1)
```

Sem jailbreak: o `.app` sai **sem assinatura** — assine com AltStore/SideStore/
Sideloadly (Apple ID) ou `ldid`. Para **iOS 26.7+/27**, a assinatura DEVE incluir
o **App Group** `group.com.ruanwq.externalios` (edite `entitlements.plist`
com seu TEAM ID e crie o App Group no seu developer account).

## Configuração do app

- URL do backend: `defaults` do app (`external_base_url`) — padrão
  `https://externalios.example.com` (troque no XAPIClient.mm se quiser fixo).
- Chave de acesso: aba **Conta** → toque em "Chave de acesso".

## Fluxo de injeção (SPEC v1.1 §3)

1. Alternador Free Fire / Free Fire MAX → funções do jogo.
2. Ligar o switch: registra device → baixa o pacote ativo do backend →
   valida SHA-256 → grant no container do jogo → busca o arquivo pelo nome
   completo → **backup do original** (Documents/ExternaliOS/backups/...) →
   substitui → alerta "Injetado com sucesso".
3. Desligar: restaura o original → alerta "Desativado com sucesso".

## Pendências conhecidas

- Ícone do app (AppIcon) ainda não incluído — adicionar asset no Resources.
- Testar em device real antes de distribuir (matrix 17–27).

© External iOS — All rights reserved · ruanwq
