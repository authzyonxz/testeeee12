# DESIGN.md — External iOS · Especificação Visual v1.0

> Projeto: **External iOS** · © ruanwq — All rights reserved
> Fonte da verdade: `docs/SPEC.md` §8 (tema, abas, navegação). Este documento é a especificação visual/UI completa para o agente de sistema (Theos/UIKit) e para o QA.
> Mockups: `mockup-01-home.svg`, `mockup-02-alerts.svg`, `mockup-03-account.svg`, `mockup-04-states.svg` (mesma pasta).
> Chaves de texto: `LOCALIZATION-KEYS.md` (lista mestra pt-BR / en / es — **obrigatório usar, não criar strings avulsas**).

---

## 1. Princípios

1. **UIKit nativo, sempre.** Nada de UI customizada desnecessária: `UITableView` (inset grouped), `UISwitch`, `UIAlertController`, `UIActivityIndicatorView`, `UIProgressView`, `UISegmentedControl`, `UITabBarController` padrão Apple.
2. **Dark-first.** O app é dark por design (não depende do modo do sistema). Cores fixas via `UIColor` (não usar cores de sistema dinâmicas; exceto as 3 cores de sistema documentadas em §2.2).
3. **Accent #7C5CFF** usado com moderação: interação primária (switch ligado, ícone de aba ativa, spinners, barras de progresso, ícones de função ativos). Nunca em fundos grandes.
4. **Hierarquia:** fundo (#0B0D12) < cards (#151923) < alertas/elevados (#202638). Máximo 2 níveis de elevação.
5. **Estados sempre visíveis:** nenhuma ação silenciosa — baixando/aplicando/erro/sucesso têm feedback visual + (no sucesso/erro) alerta padrão Apple.

---

## 2. Tokens de design

### 2.1 Paleta de cores completa (hex)

| Token | Hex | RGB | Uso |
|---|---|---|---|
| `background` | `#0B0D12` | 11,13,18 | Fundo das telas (janela, nav bar em scrollEdge) |
| `surface` (card) | `#151923` | 21,25,35 | Cards, células agrupadas, track do segmented |
| `surfaceElevated` | `#202638` | 32,38,56 | Alertas, banners, popovers (aproximação do alerta dark do iOS) |
| `separator` | `#262B3B` | 38,43,59 | Separadores de célula, hairlines |
| `accent` | `#7C5CFF` | 124,92,255 | Switch ON, aba ativa, progresso, spinner, ícones ativos |
| `accentPressed` | `#6A4BE0` | 106,75,224 | Accent em estado highlighted |
| `accentText` | `#8F74FF` | 143,116,255 | Accent para **texto pequeno** (contraste ≥ 4.5:1 sobre cards) |
| `accentContainer` | `#252446` | 37,36,70 | Fundo de ícone ativo (accent 16% sobre card) |
| `iconContainer` | `#1F2433` | 31,36,51 | Fundo de ícone neutro/inativo |
| `textPrimary` | `#F2F4F8` | 242,244,248 | Títulos, valores principais |
| `textSecondary` | `#9BA4B8` | 155,164,184 | Subtítulos, valores de célula |
| `textTertiary` | `#6B7488` | 107,116,136 | Rótulos de seção, rodapés, ícones inativos (só ≥ 13pt) |
| `success` | `#30D158` | 48,209,88 | "Compatível", "Aplicado", selos de status OK |
| `successContainer` | `#19362B` | 25,54,43 | Fundo de selo/badge de sucesso |
| `warning` | `#FFD60A` | 255,214,10 | Avisos (ex.: chave expirando) |
| `danger` | `#FF453A` | 255,69,58 | Erros, "Incompatível" |
| `dangerContainer` | `#3A2027` | 58,32,39 | Fundo de selo/badge de erro |
| `switchOffTrack` | `#3A3C46` | 58,60,70 | Track do UISwitch desligado (sobre card) |
| `tabBarBackground` | `#0E1118` | 14,17,24 | Barra de abas |
| `navBarBackground` | `#0B0D12` | 11,13,18 | Barra de navegação (opaca ao rolar) |
| `scrim` | `rgba(0,0,0,0.55)` | — | Overlay de alerta/banner modal |

### 2.2 Cores de sistema (UIKit) usadas "como são"

| Cor | Hex (dark) | Onde |
|---|---|---|
| `systemBlue` | `#0A84FF` | Botões dos `UIAlertController` (padrão Apple) |
| `systemGreen`/`systemRed` | `#30D158` / `#FF453A` | Substituídas pelos tokens `success`/`danger` |
| Alertas nativos | fundo ~`#1C1C1E` | **Não customizar**: UIAlertController usa o visual padrão do sistema (mockup aproxima com `surfaceElevated`) |

> Regra: o app **não** customiza a aparência dos `UIAlertController` — apenas os textos (chaves `alert.*`/`error.*`). Isso garante o visual padrão Apple pedido na SPEC.

### 2.3 Tipografia (system font — SF Pro)

| Estilo | Tamanho/linha | Peso | Tracking | Uso |
|---|---|---|---|---|
| Large Title | 34 / 41 | Bold | 0 | Título da aba na nav bar |
| Title 3 | 20 / 25 | Semibold | 0 | Títulos de alerta (sistema usa 17 Semibold — ver nota) |
| Body | 17 / 22 | Regular | 0 | Título de célula (funções, linhas da Conta) |
| Body Emphasis | 17 / 22 | Semibold | 0 | Título de alerta (padrão iOS), valores principais |
| Callout | 16 / 21 | Regular | 0 | Valores de célula (alternativa ao Body) |
| Subhead | 15 / 20 | Regular | 0 | Valores longos (ID do dispositivo, chave mascarada) |
| Footnote | 13 / 18 | Regular | 0 | Subtítulo de célula, mensagem de alerta (padrão iOS) |
| Caption 1 | 12 / 16 | Regular | 0 | Status em célula ("Baixando… 64%"), rodapés |
| Caption 2 | 11 / 13 | Regular | 0 | Créditos, versão do app |
| Section Header | 13 / 16 | Semibold | +0.5 | Cabeçalhos de seção EM MAIÚSCULAS (`FUNÇÕES`, `DISPOSITIVO`…) |
| Tab Label | 10 / 12 | Medium | 0 | Rótulos da tab bar |
| Segmented | 13 / 16 | Medium | 0 | Rótulos do segmented control |

- **Fonte:** sempre a fonte do sistema (`UIFont systemFontOfSize:weight:` / `preferredFontForTextStyle:`). Nunca fonte customizada.
- **Dynamic Type:** usar `preferredFontForTextStyle:` + `adjustsFontForContentSizeCategory`; células com altura automática (`UITableViewAutomaticDimension`). Ícones de função fixos em 36×36 (não escalam com fonte).
- Suportar Type até XXXL; rodapés truncam com `…`.

### 2.4 Espaçamento (grade de 8pt)

| Token | Valor |
|---|---|
| Margem lateral da tela | 16 pt |
| Margem interna do card | 12 pt |
| Altura de linha/célula (função) | 58 pt |
| Altura de linha/célula (conta, 1 linha) | 58 pt |
| Altura de célula (compatibilidade, 2 linhas) | 96 pt |
| Ícone de função (container) | 36 × 36 pt, raio 10 (contínuo) |
| Espaço título → subtítulo | 4 pt |
| Espaço entre seções | 24 pt (topo), 8 pt (base) |
| Cabeçalho de seção → card | 8 pt |
| Raios: card | 14 pt (contínuo) |
| Raios: alerta | ~14 pt (padrão do sistema) |
| Raios: segmented | 9 pt (track) / 7 pt (segmento) |
| Segmented control | altura 32 pt, largura total (margens 16) |
| UISwitch | 51×31 pt nativo (mockup ~42×25) |
| Tab bar | 49 pt + safe area inferior |

### 2.5 Separadores, sombras e efeitos

- Separador de célula: `separator #262B3B`, 1 px, recuado à esquerda em 84 pt (alinhado ao texto, não ao ícone) — `separatorInset` padrão do inset grouped.
- Sem sombras em cards (flat, dark moderno). Elevação = diferença de cor.
- Hairline do topo da tab bar: `#232838`, 1 px.
- Status translúcido: navbar com `UINavigationBarAppearance.configureWithOpaqueBackground` (cor `background`) + `scrollEdgeAppearance` transparente; tab bar idem com `tabBarBackground`.

### 2.6 Motion & haptics

| Interação | Especificação |
|---|---|
| UISwitch | Animação spring nativa (~0.25 s) |
| Spinner | `UIActivityIndicatorViewStyleMedium`, cor `accent` |
| Progresso | `UIProgressView` animado 0.25 s por atualização de fração |
| Alertas | Animação padrão do `UIAlertController` |
| Haptics | `UIImpactFeedbackGenerator(style: UIImpactFeedbackStyleLight)` ao ligar/desligar switch; `Rigid` no sucesso |
| Troca de aba | Padrão `UITabBarController` (sem animação customizada) |

---

## 3. Arquitetura de navegação

```
UITabBarController
├── tab 0 "Início" — house.fill  → UINavigationController → HomeViewController (large title)
└── tab 1 "Conta"  — person.crop.circle → UINavigationController → AccountViewController (large title)
```

- `tabBar.tintColor = accent` (aba ativa), `unselectedItemTintColor = textTertiary`, fundo `tabBarBackground`.
- Nav bars com large title (34 bold). Título = `tab.home` / `tab.account` na nav; tab bar usa os mesmos rótulos.
- Sem botão de voltar na raiz; sem gesto de pull-to-refresh na Home (atualização sob demanda via alerta de erro/`button.retry`).
- A aba **Conta** sempre acessível — erros de chave (INVALID_KEY/KEY_EXPIRED/DEVICE_LIMIT) orientam o usuário a ela na mensagem do alerta.

---

## 4. Aba Início

### 4.1 Layout (topo → base, medidas em pt)

1. **Nav bar** — large title `home.title` ("Início"), fundo `background`.
2. **Segmented control de jogo** (topo, fixo, margens 16) — 2 segmentos: `home.game.ff` (Free Fire) e `home.game.max` (Free Fire MAX). Larguras iguais. Track `surface`, segmento selecionado `surfaceElevated` com texto `textPrimary` (Medium), não selecionado `textTertiary`. **Padrão: Free Fire selecionado.** Trocar de jogo recarrega o catálogo (`GET /api/catalog?game=…`) — células entram em "Carregando…" (§4.3).
3. **Seção "FUNÇÕES"** (header 13 Semibold, maiúsculas, `textTertiary`, tracking +0.5) — contém 1 card com as 3 funções do jogo selecionado, sempre nesta ordem:
   `ff:hs_alto` (scope) · `ff:hs_pescoco` (figure.archery) · `ff:hs_peito` (heart) — e `max:*` no MAX.
4. **Card de funções** (`surface`, raio 14) — células de 58 pt:
   - Esquerda: ícone SF Symbol em container 36×36 (`accentContainer` quando a função está ligada/ativa, `iconContainer` quando desligada, raio 10).
   - Meio: título (17 Regular, `textPrimary`) = nome da função; subtítulo (12–13, `textSecondary`) = versão/estado (§4.3).
   - Direita: `UISwitch` (acessório padrão) com `onTintColor = accent` e `tintColor` de track off = `switchOffTrack`.
5. **Rodapé** (Caption 1, `textTertiary`, alinhado à esquerda, margens 16): `home.footer.restore_note` — "Desativar uma função restaura o arquivo original do jogo."
6. **Estado vazio** (nenhuma função publicada para o jogo): célula única no card com `home.empty.functions`, sem switch.

### 4.2 Comportamento dos switches

- **Ligar** (fluxo SPEC §3): toggle → verificação de compatibilidade/jailbreak/helper → `GET /api/catalog` → `GET /api/package/<id>` (baixa) → valida sha256 → helper `apply` (backup + substitui) → alerta **"Injetado com sucesso" [Fechar]** → célula fica ON com subtítulo "Versão X · Aplicado" (verde).
- **Desligar**: helper `restore` → alerta **"Desativado com sucesso" [Fechar]** → célula OFF com subtítulo "Desativado".
- Enquanto uma operação roda, **o switch daquela célula é ocultado e substituído pelo activity indicator**; o switch volta no término (sucesso ou erro). Operações de células diferentes são bloqueadas durante uma operação ativa (uma de cada vez, fila simples).
- Se o switch volta por erro: subtítulo = título do erro (vermelho) + pill "Tentar novamente" (ver §4.3, estado Erro).

### 4.3 Estados por célula (matriz completa)

| Estado | Switch | Acessório direito | Subtítulo | Observações |
|---|---|---|---|---|
| **Carregando** (catálogo) | oculto | spinner (`accent`) | `home.state.loading` "Carregando…" | Ao entrar na aba/ao trocar de jogo |
| **Verificando** | oculto | spinner (`accent`) | `home.state.checking` "Verificando…" | Pós-toggle ON, antes do download |
| **Baixando** | oculto | spinner (`accent`) | `home.state.downloading` "Baixando… N%" + `UIProgressView` (4 pt, track `separator`, fill `accent`) | N = progresso real do download |
| **Aplicando** | oculto | hourglass (`accent`) | `home.state.applying` "Aplicando…" | helper `apply` em andamento |
| **Restaurando** | oculto | hourglass (`accent`) | `home.state.restoring` "Restaurando…" | helper `restore` em andamento |
| **ON (aplicado)** | ON (accent) | — | `home.function.version` + " · " + `home.state.applied` (verde) | Ícone do container em `accentContainer` |
| **OFF (desativado)** | OFF | — | `home.state.disabled` "Desativado" | Ícone em `iconContainer`, glyph `textTertiary` |
| **Erro** | OFF | pill "Tentar novamente" (borda `accent`, texto `accentText`, raio 14, altura 28) | título do erro (`danger`) | Retry = repete a última intenção (ON/OFF) |
| **Indisponível** (FUNCTION_INACTIVE) | OFF, desabilitado (alpha 0.4) | — | `home.state.disabled` | Sem retry |

> Mockup de referência com todos os estados: `mockup-04-states.svg`.

### 4.4 Alertas (UIAlertController — padrão Apple, sem ícone)

| Alerta | Título | Mensagem | Botões |
|---|---|---|---|
| Sucesso ON | `alert.injected.title` "Injetado com sucesso" | `alert.injected.message` | `button.close` [Fechar] (cancel) |
| Sucesso OFF | `alert.disabled.title` "Desativado com sucesso" | `alert.disabled.message` | `button.close` [Fechar] (cancel) |
| Info (UP_TO_DATE) | `alert.up_to_date.title` "Nada a fazer" | `alert.up_to_date.message` | `button.close` [Fechar] |
| Erro (todos os códigos §4.5) | `error.<CODE>.title` | `error.<CODE>.message` | [Fechar] (cancel) + [Tentar novamente] (default/preferred) quando `retry = sim`; senão só [Fechar] |

- O alerta de **erro** é mostrado **além** do estado Erro da célula (feedback duplo, nunca silencioso).
- Botões em linha horizontal (2 botões = lado a lado, hairline vertical central) — comportamento nativo.

### 4.5 Códigos de erro → UI (SPEC §6)

| Código | Retry? | Onde aparece | Chaves |
|---|---|---|---|
| INVALID_KEY / KEY_EXPIRED / DEVICE_LIMIT | não | alerta (sugere ir à Conta) | `error.*` |
| GAME_NOT_FOUND / FUNCTION_NOT_FOUND / FUNCTION_INACTIVE | não | célula indisponível + alerta | `error.*` |
| UP_TO_DATE | — | alerta informativo | `alert.up_to_date.*` |
| NETWORK | **sim** | célula Erro + alerta | `error.NETWORK.*` |
| CHECKSUM_MISMATCH | **sim** | célula Erro + alerta | `error.CHECKSUM_MISMATCH.*` |
| FILE_NOT_FOUND_IN_CONTAINER | **sim** | célula Erro + alerta | `error.FILE_NOT_FOUND_IN_CONTAINER.*` |
| BACKUP_FAILED / REPLACE_FAILED / RESTORE_FAILED | **sim** | célula Erro + alerta | `error.*` |
| INCOMPATIBLE_IOS | não | alerta no boot e ao tentar ligar | `error.INCOMPATIBLE_IOS.*` |
| HELPER_MISSING / NOT_JAILBROKEN / PERMISSION_DENIED | **sim** | alerta (bloqueia operação) | `error.*` |
| Qualquer código desconhecido | não | alerta | `error.UNKNOWN.*` (com código) |

### 4.6 Estado global offline

- Banner fixo abaixo da nav bar (altura 36, fundo `dangerContainer`, texto `danger` 13): `home.offline.banner` "Sem conexão com a internet" + ícone `wifi.slash`. Some ao reconectar (`/api/health` OK). Switches ficam desabilitados enquanto offline.

---

## 5. Aba Conta

### 5.1 Layout (ordem = SPEC §7)

1. Nav large title `account.title` ("Conta").
2. **Seção DISPOSITIVO** (`account.section.device`) — card com:
   - **Bateria** (`account.battery`): ícone `battery.*` dinâmico + valor "NN%" (`UIDevice.batteryLevel`, com `batteryMonitoringEnabled = YES`). Ícone por faixa: ≤25% `battery.25` (danger se ≤20%), ≤50% `battery.50`, ≤75% `battery.75`, senão `battery.100` (iOS 14+; iOS 13 só `battery.25`/texto; iOS 12 só texto).
   - **iOS** (`account.ios`): valor "16.5.1 (20F75)" (`systemVersion` + build via gestalt). Ícone `iphone`.
3. **Seção COMPATIBILIDADE** (`account.section.compatibility`) — card de 2 linhas:
   - **Compatível** (verde `success`, ícone `checkmark.seal`): detail `account.compatibility.detail.compatible` "iOS 12.0 – 16.5.1 · Jailbreak ativo".
   - **Incompatível** (vermelho `danger`, ícone `exclamationmark.triangle`): detail `account.compatibility.detail.incompatible` "iOS fora do intervalo suportado (12.0 – 16.5.1)."
   - Regra: verde só se (12.0 ≤ iOS ≤ 16.5.1) **e** jailbreak/root detectado.
4. **Seção SISTEMA DE ACESSO** (`account.section.access`) — card com:
   - **Status** (`account.access.status`): badge pill à direita (raio 13, altura 26) — `Registrada`/`Válida` (verde `success` sobre `successContainer`), `Expirada` (amarelo `warning` sobre container amarelo 16%), `Inválida` (vermelho), sem chave → "Nenhuma chave registrada" como valor neutro. Ícone `lock.shield`.
   - **Chave de Acesso** (`account.access.key`): valor mascarado `xxxx-••••-xxxx` (só últimos 4). Ícone `key`.
   - **ID do Dispositivo** (`account.access.device_id`): valor `device_id` (truncado no meio, 12 chars). Ícone `barcode`.
   - **Última Sincronização** (`account.access.last_sync`): data local (`NSDateFormatter`, estilo curto) ou `account.access.never` "Nunca". Ícone `arrow.triangle.2.circlepath`.
   - Sem chave registrada: a primeira linha vira botão `account.access.register.title` "Registrar Dispositivo" (texto accent) → abre `UIAlertController` com `UITextField` (`account.access.enter_key.*`) → `POST /api/device/register` → sucesso: alerta `account.access.register.success.*`.
5. **Seção SOBRE** (`account.section.about`) — card:
   - Ícone do app (scope em `accentContainer`), título **External iOS**, subtítulo dos créditos exatos: `account.credits` = **"External iOS — All rights reserved · ruanwq"**, valor à direita `v1.0` (`account.app_version`).

### 5.2 Atualização

- Bateria atualiza com notificação `UIDeviceBatteryStateDidChangeNotification`/`UIDeviceBatteryLevelDidChangeNotification`.
- Status da chave atualiza a cada abertura da aba (e após registro).

---

## 6. Seleção de ícones SF Symbols (nome EXATO)

> iOS 12 **não tem SF Symbols** (framework é iOS 13+). Estratégia: `[UIImage systemImageNamed:]` atrás de `if (@available(iOS 13.0, *))`; no iOS 12 usar **fallback do asset catalog** (PNGs exportáveis dos mockups SVG desta pasta; se ausentes, renderizar sem ícone). `figure.archery`, `lock.shield`, `battery.50/75/100`, `arrow.triangle.2.circlepath`, `gearshape` e `checkmark.shield` são **iOS 14+** — usar os fallbacks iOS 13 indicados.

### 6.1 Abas

| Uso | Symbol (selecionado) | Symbol (normal) | Desde | Fallback iOS 12 |
|---|---|---|---|---|
| Início | `house.fill` | `house` | 13.0 | PNG `tab_home*` |
| Conta | `person.crop.circle.fill` | `person.crop.circle` | 13.0 | PNG `tab_account*` |

### 6.2 Funções

| Função | Symbol | Desde | Fallback iOS 13 | Fallback iOS 12 |
|---|---|---|---|---|
| HS Alto | `scope` | 13.0 | — | PNG |
| HS Pescoço + Antena | `figure.archery` | **14.0** | `circle.grid.cross` | PNG |
| HS Peito (OFF) | `heart` | 13.0 | — | PNG |
| HS Peito (ON) | `heart.fill` | 13.0 | — | PNG |

### 6.3 Estados (célula / acessórios)

| Estado | Symbol | Desde | Notas |
|---|---|---|---|
| Baixando | `arrow.down.circle.fill` | 13.0 | Junto do `UIProgressView` |
| Aplicando / Restaurando | `hourglass` | 13.0 | Acessório direito |
| Sucesso | `checkmark.circle.fill` | 13.0 | Subtítulo "Aplicado" |
| Erro | `xmark.circle.fill` | 13.0 | Subtítulo vermelho |
| Aviso | `exclamationmark.triangle.fill` | 13.0 | Incompatível / atenção |
| Rede | `wifi.exclamationmark` | 13.0 | Erro NETWORK, banner offline usa `wifi.slash` (13.0) |
| Já atualizado | `checkmark.circle` | 13.0 | Alerta UP_TO_DATE (opcional no subtítulo) |

### 6.4 Conta

| Linha | Symbol | Desde | Fallback iOS 13 | Fallback iOS 12 |
|---|---|---|---|---|
| Bateria | `battery.25` / `battery.50` / `battery.75` / `battery.100` | 13.0 (25) / 14.0 (50–100) | só `battery.25` | texto "NN%" |
| iOS | `iphone` | 13.0 | — | PNG/texto |
| Compatível | `checkmark.seal.fill` | 13.0 | — | PNG |
| Incompatível | `exclamationmark.triangle.fill` | 13.0 | — | PNG |
| Status de acesso | `lock.shield` | **14.0** | `lock.fill` | PNG |
| Chave | `key` | 13.0 | — | PNG |
| Device ID | `barcode` | 13.0 | — | PNG |
| Última sincronização | `arrow.triangle.2.circlepath` | **14.0** | `arrow.clockwise` | PNG |
| Sobre/app | `gearshape.fill` | **14.0** | `info.circle` | PNG |
| Jailbreak (detail) | `checkmark.shield` | **14.0** | `lock.open` | texto |

> Tint: ícones ativos `accent`/`accentText`; neutros `textTertiary`; sucesso/danger usam suas cores. Alerta (`UIAlertController`) **não leva ícone** (padrão Apple).

---

## 7. Especificação de componentes UIKit

| Componente | Configuração |
|---|---|
| `UISwitch` | `onTintColor = accent`; `tintColor` (track off) via `layer`/subview não é oficial — usar `switch.tintColor = switchOffTrack` (funciona para track off em iOS 10+). Altura nativa. |
| `UIActivityIndicatorView` | `style = Medium` (White em iOS 12), `color = accent`, `hidesWhenStopped = YES` |
| `UIProgressView` | `progressTintColor = accent`, `trackTintColor = separator`, altura 4, cantos 2 |
| `UIAlertController` | `.alert`, botões: cancel style em [Fechar]; default (preferredAction) em [Tentar novamente]; **sem ícones, sem customização de cor** |
| `UITableView` | `.insetGrouped` (iOS 13+; `.grouped` no iOS 12), `backgroundColor = background`, `separatorColor = separator`, `separatorInset.left = 84` |
| `UISegmentedControl` | `selectedSegmentTintColor = surfaceElevated`; texto selecionado via `setTitleTextAttributes` (`textPrimary`, Medium 13); não selecionado `textTertiary`; fundo `surface` |
| `UINavigationBar` | `configureWithOpaqueBackground`, `backgroundColor = background`, `largeTitleTextAttributes` (Bold 34, `textPrimary`) |
| `UITabBar` | `tintColor = accent`, `unselectedItemTintColor = textTertiary`, fundo `tabBarBackground`, itens: `house.fill`/`person.crop.circle` |

**Constantes de cor prontas para o código (Objective-C):**

```objc
#define XIO_RGB(r,g,b) [UIColor colorWithRed:(r)/255.0 green:(g)/255.0 blue:(b)/255.0 alpha:1.0]
// background  XIO_RGB(11,13,18)    surface      XIO_RGB(21,25,35)
// surfaceElevated XIO_RGB(32,38,56) separator   XIO_RGB(38,43,59)
// accent      XIO_RGB(124,92,255)  accentText   XIO_RGB(143,116,255)
// accentContainer XIO_RGB(37,36,70) iconContainer XIO_RGB(31,36,51)
// textPrimary XIO_RGB(242,244,248) textSecondary XIO_RGB(155,164,184)
// textTertiary XIO_RGB(107,116,136) success     XIO_RGB(48,209,88)
// successContainer XIO_RGB(25,54,43) danger     XIO_RGB(255,69,58)
// dangerContainer XIO_RGB(58,32,39) switchOffTrack XIO_RGB(58,60,70)
// tabBarBackground XIO_RGB(14,17,24)
```

---

## 8. Acessibilidade

- **Contraste calculado:** `textPrimary` sobre `background` ≈ 17.6:1 (AAA) · `textSecondary` sobre `surface` ≈ 7.0:1 (AAA) · `textTertiary` ≈ 3.7:1 (usar só ≥ 13pt/status) · `accentText` sobre `surface` ≈ 5.1:1 (AA) · `accent` **não** usar para texto < 17pt (usar `accentText`).
- **Dynamic Type** até XXXL; células adaptáveis; valores longos truncados com `…`.
- **VoiceOver:** switches com `a11y.function.switch` ("Alternar %@"), segmented com `a11y.game.selector`, bateria com `a11y.battery` ("Bateria: 87%"), selos com `a11y.status.badge`. Alertas são lidos pelo sistema automaticamente.
- **Reduce Motion:** respeitado (spinners/progress nativos já obedecem).
- **Haptics:** feedback leve nos switches (§2.6).

---

## 9. Arquivos deste pacote de design

| Arquivo | Conteúdo |
|---|---|
| `DESIGN.md` | Este documento (tokens, layout, estados, símbolos, componentes) |
| `mockup-01-home.svg` | Aba Início: segmented FF/FF MAX, 3 funções (ON aplicado, baixando 64%, OFF), tab bar |
| `mockup-02-alerts.svg` | Alertas "Injetado com sucesso" e "Desativado com sucesso" [Fechar] sobre a Home |
| `mockup-03-account.svg` | Aba Conta: bateria, iOS, compatibilidade, sistema de acesso, créditos |
| `mockup-04-states.svg` | Matriz de estados da célula + alertas de erro/info + paleta |
| `LOCALIZATION-KEYS.md` | Lista MESTRA de chaves (pt-BR/en/es) — usar no `Localizable.strings` |

## 10. Regras para o agente de sistema (Theos)

1. Toda string da UI vem de `LOCALIZATION-KEYS.md` — zero strings hardcoded.
2. `Resources/Localizations/{pt-BR,en,es}.lproj/Localizable.strings` + `CFBundleDevelopmentRegion = pt-BR`.
3. Cores só pelas constantes da §7 (tabela §2.1). Não usar cores dinâmicas de sistema (exceto §2.2).
4. SF Symbols com `@available` + fallbacks da §6. Nunca acessar `UIImage systemImageNamed:` em iOS < 13.
5. Alertas **somente** via `UIAlertController` padrão; botões conforme §4.4; erros conforme §4.5 (retry onde marcado).
6. Estados de célula conforme §4.3; uma operação por vez; switch oculto durante operação.
