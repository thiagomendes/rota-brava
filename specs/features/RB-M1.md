# RB-M1 · Builds de validação em Android e iOS, com toque básico

Status: **aberto** (pedido de Thiago em 2026-11-27, em paralelo ao fechamento do RB-R1). Não é o RB-05: o conteúdo do jogo não muda. O que muda é onde ele roda e como se controla.

## Objetivo
Thiago instala e joga o Ep01 v3 nos próprios aparelhos:
- **Android:** APK instalado pelo cabo no celular ligado ao PC Windows.
- **iOS:** build enviada ao TestFlight a partir do GitHub Actions. Thiago tem a conta do Apple Developer Program e não tem Mac.

Por enquanto o objetivo é só validação. Não há publicação em loja.

## Decisões de Thiago (2026-11-27)
- **Android e iOS só sob demanda** (Thiago, 2026-11-27): os dois workflows rodam só por disparo manual (`workflow_dispatch`), nunca a cada push.
- **Android:** o GitHub Actions gera o APK quando disparado. Um script PowerShell no PC baixa o último APK e instala pelo `adb`. Thiago não instala o Android SDK.
- **Toque:** entra um **controle por toque básico** já neste ticket. Ele é provisório e tem UX infantil.
- **Assinatura iOS automática** com chave da App Store Connect API, papel Admin. Thiago cadastra os segredos no GitHub. O Xcode no Actions cria o certificado e o perfil com `-allowProvisioningUpdates` e envia ao TestFlight.
- **Bundle ID:** `com.thiagomendes.rotabrava`, igual no Android e no iOS.

## Escopo
1. **Presets de exportação** Android (APK arm64-v8a) e iOS no `game/export_presets.cfg`.
   - Renderizador móvel nos dois (`rendering_method.mobile`). O desktop continua em Forward+.
   - Ícone e nome do app vindos da identidade do jogo (logo C), sem marca de terceiros.
2. **Workflows do GitHub Actions** em `.github/workflows/`.
   - **`android.yml`:**
     - Linux, Godot 4.7.2 e templates fixados com SHA-256, como em `tools/toolchain.json`; JDK e Android SDK.
     - Disparo manual (`workflow_dispatch`). Exporta o APK e publica como artefato.
     - Keystore: usa o segredo `ANDROID_KEYSTORE_B64`/`ANDROID_KEYSTORE_PASS` se ele existir. Senão, usa uma keystore temporária da execução; nesse caso o script de instalação trata a troca de assinatura.
   - **`ios.yml`:**
     - macOS com Xcode; exporta o projeto Xcode pela Godot.
     - `xcodebuild archive` + `-exportArchive` com destino de envio ao App Store Connect, usando a chave da API.
     - Segredos: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_B64` e `APPLE_TEAM_ID`.
     - Disparo manual (`workflow_dispatch`).
3. **Script `tools/android-install.ps1`** (Windows):
   - Baixa e instala por conta própria as platform-tools, com hash fixado, em `.tools/`.
   - Baixa o último APK do Actions. Usa o `gh` se o Thiago tiver; senão, aceita o caminho de um APK já baixado.
   - Instala com `adb install -r`. Se a assinatura for diferente, avisa que isso apaga o save do aparelho e pede confirmação antes de desinstalar.
4. **Controle por toque básico** (provisório):
   - Aparece só quando há toque.
   - Joystick virtual à esquerda; botões grandes de pular e de agir à direita; arrastar o lado direito gira a câmera.
   - Botões de UI tocáveis, com alvo de 110 px ou mais.
   - Aciona as mesmas intenções da Input Map, sem entrada direta.
   - Some quando a criança usa teclado ou controle.
5. **Passo a passo para Thiago** em `docs/mobile.md`: o que criar no site da Apple e no App Store Connect, quais segredos cadastrar no GitHub, como instalar o APK e o que é verificado onde. Nenhum segredo vai para o repositório nem para o chat.

## Fora do escopo
Publicação em loja; ajuste fino de desempenho; UX de toque definitiva; ícones por dispositivo de entrada (é o G15 do RB-R1).

## Critérios de aceite
- `android.yml` verde no GitHub, com o APK como artefato. Tamanho e SHA-256 registrados aqui.
- `ios.yml`: a exportação e o archive compilam no runner. O envio ao TestFlight funciona assim que Thiago cadastrar os segredos. Até lá, o workflow falha com uma mensagem clara de segredo ausente, não com erro obscuro.
- O script instala o APK num aparelho Android real. Isso só Thiago pode provar.
- Toque básico com testes headless de toque simulado (`InputEventScreenTouch`/`ScreenDrag`) acionando as intenções. Aparência e conforto ficam pendentes de Thiago no aparelho.
- O renderizador móvel abre o menu e o Ep01 sem erro de shader no export. Só dá para provar no aparelho: desempenho e visual no telefone ficam pendentes de Thiago.

## Riscos
- O renderizador móvel pode mudar luz, sombra e pós-processamento. A vila tem custo alto, e o celular pode ficar lento.
- O GitHub cobra minutos de macOS em repositório privado com multiplicador alto; os dois workflows rodam só por disparo manual.
- A Apple exige que o registro do app já exista no App Store Connect antes do primeiro envio. Thiago cria esse registro manualmente uma vez.
- Uma keystore temporária no Android troca a assinatura a cada build. Reinstalar apaga o save do aparelho até existir uma keystore fixa.

## Divisão
- `build-qa`: presets, workflows, script e `docs/mobile.md`. Dono de `export_presets.cfg`, `.github/` e da parte de renderização do `project.godot`.
- `ux` + `gameplay`: controle por toque. Não mexe em `export_presets.cfg` nem em `.github/`; no `project.godot` só toca o que for necessário de entrada, e o lead serializa.

## Evidências
### Item 4 · toque básico (ux, branch `feature/rb-m1-toque`, 2026-11-27)
- **Camada** `game/ui/touch/touch_controls.gd` (`TouchControls`, CanvasLayer 11, acima do HUD 10), criada só pelo `Ep01V3Main`. Aparece no primeiro `InputEventScreenTouch`; some com tecla, clique/movimento de mouse real (≥ 4 px lógicos) ou controle (botão ou alavanca ≥ 0,5); some e solta tudo com `MouseLock.blocked()`, pausa, cena ou sem herói em controle.
- **Último dispositivo:** `game/ui/touch/input_device.gd` (`InputDevice`, classe estática; `last`, `classify`, `note`, `family`). O mouse emulado do toque (`DEVICE_ID_EMULATION`) não conta. O HUD passou a usar a mesma detecção. Base para o G15.
- **Joystick** flutuante na metade esquerda (raio 130 px, ponta 128 px de diâmetro): `Input.action_press(move_*, força)`, força remapeada para fora da zona morta de 0,5 da Input Map; `run` a partir de 85% do raio (volta a andar abaixo de 78%); a base acompanha o dedo além de 1,25 raio.
- **Botões** (desenho no código + SVG, sem texto): agir 224 px embaixo à direita (mesmo lugar do botão de ação do HUD, que sai de cena no modo toque; amarelo com o pictograma da ação e rótulo "Examinar" quando há o que fazer, apagado com a mão quando não há); pular 180 px logo acima; pausa 120 px no alto, à esquerda dos retratos. A ajuda é o botão H do próprio HUD (128 px), que agora envia a intenção `help` (antes só emitia um sinal sem ouvinte).
- **Câmera:** arrastar a metade direita, fora dos botões, chama `CameraRig.orbit_by` (a mesma usada pelo mouse preso). A câmera ignora o mouse emulado, que antes prendia o cursor e girava junto.
- **Multitoque:** cada dedo tem um dono (joystick, câmera ou botão).
- **Cena pulável:** um toque pula a cena (equivale ao E), porque a camada está escondida durante a cena.
- **Testes:** `game/tests/test_touch_controls.gd`, com 65 checagens por toque simulado em `Input.parse_input_event` (passa pela emulação de mouse da Godot). Cobre: joystick move o herói e corre, pular, agir aciona o Examinar, arrastar gira a câmera, dois dedos, perda de foco, some com teclado, controle e mouse, painel bloqueia, ajuda, pausa, Opções, Continuar, Confirmar da troca, menu (Opções e Jogar), cartão do espaço, Apagar segurando 1,5 s com o dedo e Não da confirmação.
- **Correções da revisão:**
  - **Perda de foco:** `TouchControls._notification` chama `release_all()` em `APPLICATION_FOCUS_OUT`, `APPLICATION_PAUSED` e `WM_WINDOW_FOCUS_OUT`. O teste segura o joystick na borda e o pular, envia cada notificação e confere que nada fica pressionado e que o herói para (0,00 m em 20 quadros de física).
  - **Botão H:** o alvo de toque já media 128 × 128 px; só o disco desenhado tem 72 px. Agora o teste mede esse alvo (≥ 110 px) e confere que um toque no canto, fora do disco, pede ajuda.
- **Capturas** (fora do Git): `captures/m1-toque/ep01_toque_16x9.png`, `ep01_toque_20x9.png`, `ep01_toque_4x3.png` (xvfb + Vulkan lavapipe, `game/tests/capture_m1_touch.tscn`).
- **Pendente de Thiago no aparelho:** conforto, tamanho e sensibilidade da câmera ao toque. Também a área segura real com entalhe (lida de `DisplayServer.get_display_safe_area()` só em `mobile`; não medida).

## Decisão de Thiago (2026-11-27): workflows na main
O GitHub só mostra o "Run workflow" quando o arquivo do workflow existe na branch padrão. Thiago autorizou mandar para a `main` **só** `.github/workflows/android.yml` e `ios.yml`, depois da revisão, sem o resto do RB-R1 e do RB-M1. Para rodar, ele escolhe a branch de integração em "Use workflow from".
### build-qa (2026-11-27, nuvem Linux, Godot 4.7.2.stable.official.ed1daf0bf, OpenJDK 21 do sistema)
- **Medido:** `tools/mobile_icons.gd` gerou 4 PNGs em `game/ui/brand/app_icon/` (manifesto `app_icon_m1`). Export iOS (projeto Xcode, `export_project_only`) **concluiu no Linux** com Team ID fictício: esquema `RotaBrava`, assinatura `Automatic`, bundle `com.thiagomendes.rotabrava`, `RotaBrava.pck` de 307 MB. Export Android parou só por falta de SDK (sem erro de preset, ícone ou ETC2/ASTC).
- **Bloqueado:** `dl.google.com` recusado pelo proxy da nuvem (403): sem Android SDK local, sem APK local e sem o SHA-256 das platform-tools Windows (`toolchain.json` marca `PENDENTE`; o `android.yml` mede e mostra no resumo do job).
- **Sintaxe:** `actionlint 1.7` + `shellcheck`: só 2 avisos informativos (SC2012, `ls` em vez de `find`).
- **Testes:** `bash tools/test.sh foundation` OK (72 PASS); `bash tools/test.sh test_assets` OK (280 PASS).
- **Pendente:** `android.yml` e `ios.yml` verdes no GitHub (depois do push e merge em `main`); APK: tamanho e SHA-256; `android-install.ps1` não foi executado (sem `pwsh` aqui); instalação, visual e desempenho no aparelho (Thiago).

## Revisão e integração
- **Revisão** (`reviewer`, 3 rodadas):
  - 1ª, REPROVADA: o artefato de falha do iOS levava o teamID, as actions não estavam fixadas por SHA e a keystore não era apagada.
  - 2ª, REPROVADA: os logs ainda continham Key ID e Issuer ID.
  - 3ª, APROVADA: a máscara dos três valores foi testada com log falso, e o caso forçado de falha sai com 1 e não faz upload.
- `foundation` 72 PASS, `test_assets` 280 PASS, `ui_` 248 PASS.
- **Na `main`:** entraram só os dois workflows (`32969cb`), por decisão de Thiago. O resto do RB-M1 está integrado na `feature/rb-r1-reorientacao`.
- **Ainda não validado:**
  - nenhum dos dois workflows rodou no GitHub;
  - o `android-install.ps1` nunca foi executado (não há pwsh na nuvem);
  - o SHA-256 das platform-tools do Windows segue PENDENTE (`dl.google.com` bloqueado aqui);
  - tamanho e SHA-256 do APK só existem depois da 1ª execução;
  - o toque básico foi integrado depois (ver abaixo).
- **1ª execução do `android.yml`** (Thiago, run 45921259074, `e917b2a`): verde em 1 min 57 s.
  - APK exportado e assinado com a keystore temporária (CN=Rota Brava teste), porque não há segredo de keystore. Cada build sai com assinatura diferente, então reinstalar apaga o save do aparelho.
  - Artefato `rota-brava-android-apk`: 323.341.262 bytes compactados. Digest do zip: `sha256:d0ef6878…04a8`.
  - Tamanho e SHA-256 do APK e das platform-tools do Windows ficam no resumo do job; não aparecem no log.
  - Aviso do GitHub: as actions fixadas rodam em Node 20, que está obsoleto e é forçado para Node 24. Não é erro.
- **Instalação real** (Thiago, 2026-11-27): o APK da execução nº 1 foi instalado num tablet Samsung Galaxy Tab FE pelo cabo. Foi preciso desligar o "Bloqueador automático" da Samsung (Segurança e privacidade) para ligar a depuração USB. Thiago não relatou erro no `android-install.ps1`. Ainda faltam desempenho e visual no aparelho.
- **1ª execução do `ios.yml`** (Thiago, run 45921274599, `e917b2a`): verde em cerca de 6 min 45 s.
  - Export da Godot, `xcodebuild archive` com assinatura automática e envio ao App Store Connect concluídos ("Upload succeeded", "EXPORT SUCCEEDED").
  - O passo de máscara foi pulado porque não houve falha. Nenhum artefato.
  - **Avisos da Apple, válidos a partir de abril de 2027:** o build usou o SDK do iOS 26.5, e passará a ser exigido o SDK 27 (Xcode 27). O alvo é iOS 14.0, e o mínimo passará a ser 15.0. Subir o alvo para 15.0 numa próxima rodada.
  - Pendente de Thiago: processamento no TestFlight, conformidade de exportação, instalar no iPhone e jogar.
- **Travamento no iOS** (Thiago, 2026-11-27, iPhone14,8 com iOS 27.0.1, TestFlight build 1): o app ficou cerca de 2 min 17 s na estrela de carregamento sem chegar ao menu. Quando o app foi fechado, o sistema o encerrou por watchdog (`0x8BADF00D`, "Failed to terminate gracefully after 5.0s").
  - O relatório `.ips` mostra a thread principal e as `WorkerThread 0, 1, 3, 4 e 5` todas paradas no mesmo `recursive_mutex::lock()`. É um impasse entre threads durante o carregamento em segundo plano. Não falta memória: são 294 MB de regiões graváveis.
  - Causa provável: o `ResourceLoader.load_threaded_request(..., use_sub_threads=true)` do `SceneLoader` e do `title_screen.gd`. O G14 (`feature/rb-r1-g14-controle`, commit `aa45972`) já trocou para `use_sub_threads=false`, depois de achar SIGBUS e um travamento no fechamento com sub-threads no Linux.
  - Correção: integrar o G14 e gerar o build 2. Pendente: confirmar no iPhone.
- **Toque básico integrado** (`feature/rb-m1-toque`, autor `ux`). Revisão (`reviewer`, 2 rodadas):
  - 1ª: REPROVADO. Sem soltar o toque na perda de foco nem na pausa do app.
  - 2ª: APROVADO. A mutação remove o `_notification` e o teste falha (3 falhas). O alvo do "H" tem 128 px.
  - Resultados: `touch_controls` 65, `ui_` 248 e `assets` 282.
  - Pendente no aparelho: o conforto do toque e se o herói fica parado quando o app vai para segundo plano.
- **G16 integrado** (`feature/rb-r1-g16-carga-segura`, autor `gameplay`): carga segura contra impasse.
  - Fila única no `SceneLoader`: um `load_threaded_request` por vez, sem sub-threads, e nenhum outro ponto do jogo faz esse pedido.
  - O `title_screen` carrega a imagem parada, o logo e o shader antes de qualquer pedido.
  - No celular (`OS.has_feature("mobile")`), o menu usa só a imagem parada (`MOBILE_KEY_ART_3D = false` em `title_screen.gd`).
  - Teste `test_scene_loader_safety`: no código antigo dá 6 falhas (menu com 7 pedidos simultâneos, loader com 6). Suíte completa do autor: `OK (4359 PASS)`.
  - Revisão (`reviewer`): APROVADO, refazendo a prova do código antigo.
  - Ressalvas abertas:
    - um órfão recolhido pode roubar a vila de uma volta rápida ao menu; isso só degrada para o palco antigo e não trava;
    - cerca de 120 `load()` síncronos fora da fila, de risco baixo no desktop e quase nulo no celular;
    - "Parse Error" no fechamento: um pedido ainda vivo ao sair, que já existia antes do G16;
    - cancelamento e falha de carga não são exercitados pelo teste.
  - **Confirmar no iPhone que o travamento sumiu** é o próximo passo, com o build 2.
- **Build 2 no iPhone** (Thiago, 2026-11-27): "rodou bem aparentemente". Passou da estrela e o jogo abriu. O travamento do build 1 não se repetiu, o que confirma o efeito do G16 + G14 no aparelho. Defeito novo: na abertura, as vozes saem um pouco adiantadas, e um personagem fala enquanto outro aparece na tela (G17 do RB-R1).

## M1-I2 · Instalador Android inteligente (pedido de Thiago, 2026-11-28)
**Pedido:** "um script de instalação android mais inteligente para eu rodar localmente sem eu precisar fazer o download manual... que identifique os devices, eu escolha... e ele instale". Decisão de Thiago: **só aparelhos físicos** (celulares e tablets); emulador fica fora, e o APK continua só arm64.

**Escopo:** evoluir `tools/android-install.ps1` no Windows com PowerShell 7, sem quebrar o uso atual (`-Apk`, `-DryRun`). Também entra `docs/mobile.md` §6.

**Critérios:**
1. **Download sem passo manual.** Baixa sozinho o APK da última execução verde do `android.yml`, com SHA-256 conferido.
   - Sem `gh`: oferece instalar com `winget install --id GitHub.cli -e`, pede confirmação e depois chama `gh auth login`.
   - Se o APK dessa execução já estiver em `build/android/run-<id>`, com sha válido, não baixa de novo.
   - `-Branch <nome>` filtra a branch. `-Pick` lista as 5 últimas execuções verdes, com branch, data e commit, para escolher.
2. **Aparelhos.**
   - Lista só os físicos e descarta emuladores (serial `emulator-*` ou `ro.kernel.qemu=1`).
   - Para cada um mostra fabricante, modelo, versão do Android, ABI e a versão do Rota Brava instalada, se houver (`dumpsys package` → `versionCode`).
   - Avisa sobre os aparelhos em `unauthorized` e `offline`, com a instrução de como resolver.
   - Avisa se a ABI não for arm64-v8a (o APK não roda) e não instala nesse aparelho.
3. **Escolha.**
   - Com 1 aparelho, confirma e instala. Com 2 ou mais, mostra um menu numerado, com a opção "todos".
   - `-Device <serial>` e `-All` permitem rodar sem perguntar.
   - Sem nenhum aparelho, espera até 60 s, mostrando o passo a passo da depuração USB, antes de desistir.
4. **Instalar e abrir.**
   - Usa `adb install -r`. Mantém o fluxo atual de assinatura diferente, que só continua com `APAGAR`.
   - Depois de instalar, abre o jogo no aparelho (`monkey -p com.thiagomendes.rotabrava 1`). `-NoLaunch` desliga isso.
   - No fim, mostra um resumo por aparelho: ok, falhou ou pulado.
5. **adb.**
   - Se o Android SDK estiver instalado (`ANDROID_HOME` ou `%LOCALAPPDATA%\Android\Sdk\platform-tools`), usa o `adb` de lá.
   - Senão, usa `.tools/platform-tools`, com o fluxo de SHA atual.
6. **Robustez.**
   - Não imprime nem grava token ou segredo.
   - Tem `Set-StrictMode`, códigos de saída documentados e mensagens em português.
   - `-DryRun` funciona sem aparelho e sem `gh`.

**Prova:**
- `pwsh` no Linux, se disponível: análise estática (`Invoke-ScriptAnalyzer`, se der) e `-DryRun`.
- Testes Pester ou script de teste com `adb` e `gh` falsos (stubs) cobrindo:
  - 0 aparelhos;
  - 1 aparelho;
  - 3 aparelhos, sendo um emulador, um não autorizado e um com ABI x86;
  - escolha "todos";
  - APK em cache;
  - `gh` ausente.
- **Pendente de Thiago:** rodar no Windows com o tablet Samsung ligado. Teste na nuvem não prova o Windows real.

**Evidência M1-I2 (build-qa, 2026-11-28, nuvem Linux, branch `feature/rb-m1-android-install`):**
- **Ambiente:** PowerShell 7.4.6 (tarball linux-x64 do GitHub releases, no scratchpad, fora do repositório). Pester e PSScriptAnalyzer **não instalados**: o proxy bloqueia `www.powershellgallery.com` (403). Por isso o teste é um script próprio, sem Pester.
- **Medição realizada:**
  - `pwsh -NoProfile tools/tests/android-install.Tests.ps1` → `RESULTADO: OK (34 PASS, 0 FALHA(S))`. Stubs `adb`, `gh` e `winget` em `tools/tests/android-stubs/*.ps1`, injetados pelos parâmetros ocultos `-AdbPath`, `-GhPath` e `-WingetPath` (também `-Answers`, `-WaitSeconds`, `-BuildDir`). Cenários: 0 aparelhos (sai 2, ajuda USB); 1 aparelho (versão instalada lida do `dumpsys`, `install -r`, `monkey`, resumo); cache em `run-<id>` (não baixa de novo); misto com `emulator-*`, `ro.kernel.qemu=1`, `unauthorized`, `offline`, x86_64 e um arm64 ("todos" instala só no arm64, sai 4); "todos" com 2 arm64; `-All`; `-Device`; Enter cancela (3); `gh` ausente com winget aceito e recusado; `-Branch` + `-Pick`; SHA divergente (apaga, sai 1); assinatura diferente (`apagar` minúsculo não desinstala; `APAGAR` reinstala); `-DryRun` sem aparelho e sem gh; `-Apk` local.
  - Análise estática: só o parser do PowerShell (`Parser::ParseFile`, 0 erros). `Invoke-ScriptAnalyzer` não rodou (módulo indisponível).
  - `pwsh tools/android-install.ps1 -DryRun` com o `gh` real da nuvem: achou a execução verde `45921259074` (feature/rb-r1-reorientacao), mostrou o download e a instalação que faria, exit 0. Sem adb no Linux, a lista de aparelhos não foi exercitada de verdade.
- **Problema conhecido:** SHA-256 das platform-tools Windows continua `PENDENTE` (confirmação manual com `SIM`, como antes).
- **Pendente de Thiago:** rodar no Windows com o Galaxy Tab FE: `pwsh tools/tests/android-install.Tests.ps1`, depois `pwsh tools/android-install.ps1`. Nada aqui prova o Windows real, o winget real nem o `adb` real.

### M1-I2 · revisão (reviewer) e integração (2026-11-28)
- **Veredito: APROVADO COM RESSALVAS.**
  - O revisor rodou a suíte de stubs: `OK (34 PASS)`.
  - Cinco mutações, cada uma reprovada pela suíte:
    - deixar de filtrar `emulator-*`;
    - aceitar `apagar` em minúsculas;
    - manter o download com SHA divergente;
    - ignorar `ro.kernel.qemu`;
    - instalar sem `-r`.
- **Leitura para Windows, sem achado:** CRLF, aspas, `$LASTEXITCODE`, `.Count` sob StrictMode, `gh` resolvido depois do `winget`, nenhum token impresso, `APAGAR` pedido por aparelho.
- **Ressalvas:**
  - Os códigos de saída mudaram: recusar o `APAGAR` e falhar na instalação agora saem com 4. Está documentado.
  - Não se sabe se o `monkey` repassa o código de saída no `adb.exe` real.
  - O `Invoke-ScriptAnalyzer` não rodou, porque o proxy bloqueia a PowerShell Gallery.
  - O texto da depuração USB divergia entre o doc e o script. Corrigido pelo lead no `docs/mobile.md`, citando "Número da versão" e "Número de compilação".
- Integrado em `feature/rb-r1-reorientacao`.
- **Pendente de Thiago:** rodar no Windows com o Galaxy Tab FE.

## M1-P1 · Desempenho em aparelho fraco (Thiago, 2026-11-28)
**Relato de Thiago.** O instalador M1-I2 funcionou nos dois tablets.
- **Samsung Galaxy Tab S10 FE:** "funcionou bem, sem enroscar".
- **Xiaomi Redmi Pad 2:** "lag gigante, travando". O menu está normal; o problema começa **já na intro**.
- O Redmi Pad 2 tem GPU Mali-G57 MC2 (MediaTek Helio G100-Ultra) e tela 2.5K. Esses dados são da ficha pública, não foram medidos.
- Hoje o jogo não tem nenhum ajuste para celular: renderer `mobile`, resolução nativa cheia, sombras e efeitos de PC.

**Decisão de Thiago:** em aparelho fraco, a meta é **30 fps estável com visual reduzido**. Nos aparelhos fortes nada muda.

**Critérios:**
1. **Níveis de qualidade** `alto`, `medio` e `baixo`, num ponto único (autoload ou recurso). Cada nível define:
   - escala 3D (`scaling_3d_scale` com FSR1 ou bilinear, o que o renderer mobile aceitar);
   - tamanho e filtro das sombras, distância da sombra direcional e sombras de luzes pontuais;
   - MSAA e glow;
   - densidade e distância da grama e da folhagem, se houver como reduzir;
   - LOD bias e `max_fps`.
   - O nível `alto` reproduz exatamente o visual atual.
2. **Detecção automática no primeiro uso.** Usa nome da GPU e fabricante (`RenderingServer.get_video_adapter_name/vendor`), resolução da tela e núcleos de CPU.
   - Mali-G5x/G6x com poucos núcleos, PowerVR e Adreno 6xx baixos vão para `baixo`.
   - Desktop vai para `alto`.
   - A lista de GPUs e limites fica num JSON.
   - Depois de rodar, se a média de fps nos primeiros 20 s de jogo ficar abaixo de 27, o jogo desce um nível sozinho e grava no save.
   - Não dá aviso nem pergunta à criança.
3. **Trava de 30 fps** nos níveis `medio` e `baixo`, com `Engine.max_fps` e VSync compatível. Sem engasgo de ritmo: as animações e a física continuam corretas a 30.
4. **Intro da Lumi e vila.** Nenhum shader, efeito ou luz exclusiva da intro pode escapar do nível. Se houver um custo específico da intro (luzes extras, sombras do palco, plano de mar), ele também tem de seguir o nível.
5. **Medição para o aparelho.**
   - O jogo grava no log, a cada 5 s, uma linha `RB_PERF` com fps médio e mínimo, tempo de quadro p95, nível ativo, escala 3D e cena.
   - Isso não pode aparecer para a criança.
   - O `tools/android-install.ps1 -Perf` (ou um script irmão) lê `adb logcat` e mostra ou salva essas linhas, para que Thiago só precise jogar.
   - Um overlay de fps escondido, ativado por parâmetro de linha de comando ou por um gesto de adulto já existente, é opcional.
6. **Opção manual** para o adulto, na área de opções de adulto, se ela existir. Se não existir, fica registrado e não se cria uma tela nova.

**Prova:**
- Testes headless:
  - mapeamento GPU → nível;
  - valores de cada nível aplicados no Viewport/RenderingServer;
  - `alto` igual ao atual;
  - descida automática simulada;
  - formato da linha `RB_PERF`.
- Suíte completa OK com 0 SCRIPT ERROR.
- Capturas da intro e da vila em `alto` e em `baixo`, para comparar o visual.
- **Pendente de Thiago:** gerar o APK, instalar com `-Perf` nos dois tablets, jogar a intro e 2 min na vila e mandar as linhas. Teste headless e Vulkan por software não medem o desempenho real.

### M1-P1 · revisão 1 (reviewer): REPROVADO → rodada 2
- **O que foi aprovado:**
  - o `alto` fica idêntico ao de hoje; três mutações provam isso, cada uma pega pelo teste;
  - `options.cfg` só ganha a seção `[video]`;
  - `RB_PERF` só vai para o log;
  - em `project.godot`, só entrou a linha do autoload;
  - a suíte completa ficou com 5547 PASS e 1 falha, no teste instável de rádio, que passou ao repetir.
- **Defeitos encontrados:**
  - o caso 12 do `-Perf` falha (35 PASS, 3 falhas);
  - a GPU "Adreno 642L" cai em `alto`, por causa do `\b` antes de letra;
  - a descida automática vale para todas as janelas e sessões e pode descer duas vezes;
  - pausa, cutscene, carregamento e compilação de shaders contam na média de fps.
- **Sem verificação ainda:** o ritmo de 30 fps com `max_fps` sem alinhamento ao vblank fica para o aparelho (`p95_ms`).
- A rodada 2 ficou com o `build-qa`.
### Evidência M1-P1 (build-qa, 2026-11-28, branch `feature/rb-m1-p1-desempenho`)
**Onde estava o custo (levantamento; contagens por `game/tests/probe_quality.gd`, xvfb + Vulkan lavapipe, 1920x1080; contagem vale, tempo não).**
- Vila: ~1,24 milhão de primitivas por quadro (cena + passes de sombra), 99 draw calls, 104 OmniLight (79 visíveis, sem sombra), 44 MultiMesh com 2982 instâncias. Intro (palco Farol 7 + vila): ~1,48 milhão de primitivas, 111 luzes locais, **3 com sombra** (só da intro).
- Sol com sombra em 4 cortes até 80 m e mistura entre cortes (vila e palco); no renderer `mobile` cada corte reenvia a geometria.
- Resolução nativa cheia (2.5K no Redmi = ~4 Mpx por quadro) com glow; céu com `TIME` (nuvens) e radiância 256 recalculada aos poucos todo quadro.
- SSAO/SSIL estão ligados no ambiente, mas o renderer `mobile` não os usa; o `baixo` desliga mesmo assim (no PC forçado também alivia).
- O pontilhado `wv2_occlusion.gdshaderinc` só entra na variante da peça que tapa a câmera (sem custo nas outras); não mexi.
- Sem nenhum ajuste de celular no `project.godot` antes deste ticket.

**O que entrou.**
- Autoload `Quality` (`game/systems/quality/quality.gd`) e `game/systems/quality/quality_profiles.json` (níveis + regras de GPU). Única mudança no `project.godot`: a linha do autoload.
- Cada nó ajustado guarda o valor original e o nível é sempre calculado a partir dele; luz criada depois (palco da intro, festa) entra já no nível (`node_added`).

| | alto | medio | baixo |
|---|---|---|---|
| escala 3D | como hoje (1,0) | 0,75 FSR1 | 0,5 bilinear |
| `max_fps` | como hoje (0) | 30 | 30 |
| MSAA 3D | como hoje (off) | off | off |
| LOD bias (`mesh_lod_threshold`) | como hoje (1) | 2 | 4 |
| atlas sombra direcional / filtro | como hoje | 2048 / duro | 1024 / duro |
| sol: distância / cortes | como hoje (80 m / 4) | ≤ 50 m / 2 | ≤ 30 m / ortogonal |
| sombra de luz pontual | como hoje | off | off |
| corte das luzes locais | como hoje (45 m) | ×0,75 | ×0,5 |
| glow | como hoje | como hoje | off |
| SSAO/SSIL | como hoje | off | off |
| radiância do céu | como hoje (256) | 128 | 32 |
| alcance de grama/flores/aderecos (MultiMesh) | como hoje | ×0,75 | ×0,5 |

**Detecção (primeiro uso, grava `[video] quality` e `quality_source` em `user://options.cfg`).** Desktop: sempre `alto`. Celular: primeira regra do JSON que casa no nome da GPU: Mali-G5x/G6x MC1–MC4 ou sem contagem → `baixo` (Redmi Pad 2: Mali-G57 MC2); Mali-G5x/G6x com mais núcleos → `medio`; Mali-T/G3x, PowerVR, Adreno até 63x → `baixo`; Adreno 64x–69x → `medio`; resto (Xclipse do Tab S10 FE, Apple, Adreno 7xx) → `alto`. Mali-G6xx (G610, G615) segue a mesma contagem MC1–MC4 → `baixo`, mais → `medio`. Regras terminam em `(?![0-9])` (não `\b`), para casar "Adreno 642L". Depois, menos de 6 núcleos de CPU ou tela acima de 4,5 Mpx desce um nível cada. **Descida automática (rodada 2):** só a **primeira janela válida** de 20 s é avaliada, uma vez; desce **no máximo um nível**, grava e loga `RB_PERF_DOWN` (ou `RB_PERF_OK`), e grava a marca `[video] auto_checked`, que só volta a false quando o nível é detectado de novo (dados do app apagados). Não contam: pausa, cutscene (grupo `rb_cutscene_playing`), `SceneLoader` ocupado, sem câmera 3D, os 10 s depois da primeira cena 3D da sessão (shaders), os 2 s após trocar de cena e quadros > 0,5 s. Só vale para nível vindo da detecção. Sem aviso nem pergunta.
- **Trava de 30:** `Engine.max_fps = 30` com o VSync do projeto (ligado). A física continua a 60 ticks (2 por quadro a 30); animações e câmera usam `delta`. Não verificado em tela real.
- **RB_PERF:** a cada 5 s, `RB_PERF t=.. fps_avg=.. fps_min=.. p95_ms=.. level=.. scale=.. scene=..`, mais `RB_PERF_INFO` na abertura. Só log (desligado em headless). `tools/android-install.ps1 -Perf` limpa o logcat, abre o jogo, lê e grava `logs/perf-<modelo>-<data>.txt` e resume. Docs: `docs/mobile.md` 6b e README.
- **Opção manual (crit. 6):** não há área de opções de adulto no jogo; não criei tela. Fica `Quality.set_level(nivel, true)` pronto e `--rb-quality=alto|medio|baixo` na linha de comando (não grava).
- Overlay de fps (opcional): não feito.

**Prova.**
- `game/tests/test_quality.gd` (60 PASS na rodada 2): 21 casos GPU → nível (inclui Adreno 642L, PowerVR BXM, Mali-G610 MC6, Mali-G615 MC2); valores de `baixo` e `medio` no Viewport, Engine e nos nós da vila e do palco da intro; `alto` idêntico ao que a cena e o projeto definem; `baixo → alto` restaura tudo; descida automática simulada (aquecimento de 10 s não conta; 22 fps → medio uma vez só; primeira janela boa marca avaliado e uma ruim depois não conta; nível manual não desce; quadros > 0,5 s, pausa, cutscene, carregamento e falta de câmera não contam, cada um com teste); formato e estatística da linha `RB_PERF`.
- Suíte completa: rodada 1 `OK (5548 PASS)` em 607 s; **rodada 2 `bash tools/test.sh` → `RESULTADO: OK (5564 PASS, 0 FALHA(S))` em 596 s, 0 SCRIPT ERROR** (Linux, Godot 4.7.2).
- Probe (rodada 2) agora lê `RenderingServer.get_current_rendering_method()` e confirma `metodo=mobile` (a rodada 1 mostrava `forward_plus` porque lia o ProjectSettings). Contagens (probe acima) em `baixo`: vila 508 mil primitivas (era 1,24 milhão), intro 648 mil (era 1,48 milhão), 0 luzes da intro com sombra. Draw calls quase iguais (99→100, 112→131: o corte da sombra não reduz chamadas; o número da intro varia com o quadro). Isso é contagem, não tempo.
- Capturas (fora do Git, xvfb + lavapipe, `cutscene_capture.gd --rb-quality=..`): `captures/m1-p1/alto/game_intro_1_vila.png`, `captures/m1-p1/baixo/game_intro_1_vila.png`, `captures/m1-p1/alto/ep01_opening.png`, `captures/m1-p1/baixo/ep01_opening.png`. Abertas: em `baixo` a imagem fica serrilhada (metade da resolução), some o glow, e as sombras dos heróis no cais somem no plano de abertura; cores e composição iguais.
- `pwsh tools/tests/android-install.Tests.ps1` (PowerShell 7 no Linux): `RESULTADO: OK (38 PASS, 0 FALHA(S))`. Na rodada 1 o caso 12 falhava: a variável `$all` do laço colidia com o switch `-All` (PowerShell não diferencia maiúsculas), dando "Cannot convert System.Object[] to SwitchParameter". O teste agora grava em diretório temporário (`-PerfDir`, oculto).
- **Pendente de Thiago:** gerar o APK desta branch, `pwsh tools/android-install.ps1 -Perf` em cada tablet, jogar a intro e 2 min na vila, mandar os `logs/perf-*.txt`. Headless e lavapipe não medem o desempenho real.

### M1-P1 · re-revisão (reviewer) e integração (2026-11-28)
- **Veredito: APROVADO COM RESSALVAS.** Os resultados:
  - `quality`: 60 PASS.
  - Teste `pwsh`: 38 PASS.
  - Suíte completa: 5564 PASS, com 0 SCRIPT ERROR.
  - Mutações, todas reprovadas pelos testes: `\b` na regra Adreno, `auto_checked` (atribuição e checagem) e pausa.
- **Ressalvas:**
  - A intro da Lumi não entra no grupo de cutscene e por isso conta na média depois do aquecimento. Isso é desejável, porque é a cena que trava.
  - A saída do grupo por `queue_free` foi deduzida, sem teste que a cubra.
  - O ritmo dos 30 fps com VSync ainda não foi verificado em tela.
- O M1-P1 foi integrado em `feature/rb-r1-reorientacao`.
- **Pendente de Thiago:** gerar o APK, rodar `-Perf` nos dois tablets e julgar o visual do nível `baixo`.

### Evidência M1-P1b · densidade da folhagem pelo nível (build-qa, 2026-11-28, branch `feature/rb-m1-p1b-folhagem`)
- A `Quality` chama `WV2Materials.set_foliage_density(WV2Materials.FOLIAGE_DENSITY[nivel])` em toda troca de nível, na abertura e quando um `WorldEnvironment` entra na árvore (mundo carregando). Material das placas criado depois já nasce com o valor estático do nível.
- **Fonte única:** a tabela fica em `WV2Materials.FOLIAGE_DENSITY` (G28b), ao lado do shader que a usa e com o dono da arte; `quality_profiles.json` não repete o valor. Nível sem linha vale 1,0. `alto` = 1,0 exato.
- Teste em `game/tests/test_quality.gd`: `baixo` deixa a base e a variante pontilhada das placas em 0,6; `baixo → alto` volta a 1,0 exato; material criado depois já vem em 0,6. Com o gancho desligado, o teste reprova (2 FALHAS, conferido).
- `bash tools/test.sh quality,trees_g28b` → `OK (86 PASS, 0 FALHA(S))`. Suíte completa `bash tools/test.sh` → `RESULTADO: OK (5858 PASS, 0 FALHA(S))` em 583 s, 0 SCRIPT ERROR.
- Não mede desempenho nem render (headless); o efeito visual das árvores no `baixo` não foi capturado nesta etapa.

### M1-P1b · revisão (reviewer) e integração (2026-11-28)
- **Veredito: APROVADO COM RESSALVAS.** `quality,trees_g28b` deu 86 PASS e a suíte completa 5858 PASS, com 0 SCRIPT ERROR. O `alto` fica em 1,0 exatos. Nenhum caminho de carregamento deixa a densidade errada.
- **Dívida pequena, para a próxima vez que alguém mexer na `Quality`:**
  - O teste apaga `wv2_leafcard` do cache estando em `baixo`, e o material antigo fica órfão em 0,6. É preciso voltar ao `alto` antes do `erase`, ou recolocar o material original no cache.
  - A `Quality` lê `WV2Materials._cache`, que é privado. Trocar por um método público (`has_leafcard()`).
- Integrado em `feature/rb-r1-reorientacao`.

### Evidência M1-P1c · `-Perf` com 0 linhas no Redmi Pad 2 (build-qa, 2026-11-28, branch `feature/rb-m1-p1c-perf-fix`)
**Causa das 0 linhas (provada no script; certeza alta):** o `-Perf` antigo quebrava **na primeira leitura**, segundos depois de abrir o jogo. `Read-PerfLines` devolvia `@()`, que o PowerShell desenrola em `$null` (0 linhas) ou em escalar (1 linha). Com `Set-StrictMode -Version Latest`, `.Count` nos dois casos lança "The property 'Count' cannot be found on this object" (conferido no pwsh 7: as duas formas lançam). A primeira leitura vem antes de o jogo escrever qualquer `RB_PERF`, então o laço morria logo, e o `finally` mostrava "0 linhas", porque `Lines` nunca foi preenchido. O logcat nunca chegou a ser lido de verdade. Os casos novos 13 e 14 reprovam no código antigo: 8 FALHAS, com o mesmo erro de `Count`.
- **`print()` no release Android (certeza média, sem prova no aparelho):** a lib do template `android_release.apk` 4.7.2 (`lib/arm64-v8a/libgodot_android.so`) chama `__android_log_print`/`__android_log_vprint` e contém a string de tag `godot` e a configuração `application/run/disable_stdout`. Essa configuração não está no `project.godot`, então vale o padrão (stdout ligado). Por isso mantive o `print()`. Como Thiago viu o jogo mais leve (Quality ativa) e mesmo assim veio 0 linha, não dá para separar pela tela as duas causas. Por isso entrou também o caminho por arquivo, que não depende do logcat.
- **Comparação de caminhos para o APK release:**
  - `run-as`: só funciona em build debuggable. Descartado.
  - `user://`: fica em `/data/data/<pacote>`, fechado ao adb sem root. Descartado.
  - Pasta externa do próprio app, `/sdcard/Android/data/com.thiagomendes.rotabrava/files/rb_perf.log`: o app grava sem permissão e o `adb shell cat` lê sem root. **Escolhido**, junto com o logcat. Não confirmado no Android 16 da Xiaomi: se o adb não puder ler, o diagnóstico diz "arquivo não encontrado".
- **O que mudou:**
  - `quality.gd`: `perf_out()` escreve no log e no arquivo; o arquivo é zerado a cada abertura do jogo e o caminho está em `quality_profiles.json`.
  - `-Perf`:
    - tudo em `@()` ou em lista tipada;
    - `logcat -G 4M` antes do `-c`;
    - lê o logcat sem filtro de tag (`--pid` do jogo quando há pid) mais o arquivo, e uma linha repetida conta uma vez.
  - Diagnóstico com 0 linhas:
    - linhas do logcat no total e com a tag `godot`;
    - arquivo achado ou não;
    - `pidof` e as últimas 15 linhas do pid;
    - `versionCode`;
    - execução do Actions (run, branch, commit) e `gh api repos/<repo>/compare/6bb3653...<sha>`, que dá "este APK é anterior ao M1-P1" ou "contém o M1-P1".
  - Logcat contínuo em processo de fundo: não fiz. O buffer de 4M e a deduplicação por texto cobrem a perda entre leituras.
- **Testes:**
  - `pwsh tools/tests/android-install.Tests.ps1` → `OK (48 PASS, 0 FALHA(S))`. Casos novos 13, 14, 14b e 15: 0 linhas, exatamente 1 linha, arquivo sem logcat, repetição, APK anterior ou posterior ao M1-P1.
  - `bash tools/test.sh quality` → `OK (68 PASS)`, com o teste do arquivo.
  - Suíte completa: `RESULTADO: FALHOU (5919 PASS, 1 FALHA(S))` em 822 s, 0 SCRIPT ERROR. A única falha é `G24d` no M7 (heróis × `tree_c#73`). Ela já está na base (`237a61f`, "falha G24d no M7 após G29+G28b registrada; correção com art3d") e não tem relação com este ticket: também aparece na rodada anterior desta branch, só com mudanças em `tools/`.
- **Pendente de Thiago:** repetir `pwsh tools/android-install.ps1 -Perf` no Redmi com um APK desta branch. Se vier 0 de novo, o diagnóstico mostra qual das fontes falhou.

### M1-P1c · revisão (reviewer) e integração (2026-11-28)
- **Veredito: APROVADO COM RESSALVAS.**
  - Teste `pwsh` com 48 PASS.
  - Mutação com o script antigo: o teste reprova com o mesmo erro de `Count` que Thiago viu.
  - `quality` com 68 PASS. Suíte completa `OK (5920 PASS)`, 0 SCRIPT ERROR.
- **Causa confirmada.** Sob StrictMode, a função devolve `$null` ou um valor escalar quando a leitura vem com 0 ou 1 linha. O `.Count` então lança uma exceção já na primeira leitura do laço, e o logcat nunca era lido. Os 300 s nunca corriam.
- **Ressalvas:**
  - O caminho do `rb_perf.log` (`/sdcard/Android/data/com.thiagomendes.rotabrava/files/`) é fixo. O nome do pacote está duplicado no JSON e no script, e o caminho assume o usuário 0.
  - Gravar em release no Android 16 não foi provado. Se falhar, o jogo só deixa de gravar.
  - O código de saída do `gh api compare` não é verificado. Isso não quebra o script.
- Integrado em `feature/rb-r1-reorientacao`.
- **Pendente de Thiago:** APK novo e `-Perf` nos dois tablets.

### M1-P1 · primeira medição real (Thiago, Redmi Pad 2, 2026-11-28 17:20)
- Arquivo: `logs/perf-Xiaomi_25040RP0AL-20261128-1720.txt`, na máquina de Thiago. A detecção funcionou: `gpu="Mali-G57 MC2" cores=8 screen=2560x1600 level=baixo source=auto`.
- Medições, já no nível `baixo` (escala 0,5):

| Cena | fps médio | p95 |
|---|---|---|
| Menu | 28–29 (trava em 30) | 34–38 ms |
| Intro | 9–14 no começo, ~18–20 no fim | 51–133 ms |
| Vila | 11–14 | 77–142 ms |

- **Conclusão:** mesmo no `baixo`, a vila fica a menos da metade da meta de 30 fps. Ainda não se sabe se o gargalo é a GPU ou a CPU, porque na escala 0,5 a imagem interna já é de cerca de 1280×800.
- O script quebrou no resumo final com `Substring(-1)`. É outro defeito do `-Perf`.

### M1-P2 · diagnóstico no aparelho e experimentos sem recompilar (ticket)
**Objetivo:** descobrir o que limita o Redmi na vila e na intro e chegar a 30 fps no `baixo`, ou mais perto possível com uma escada de cortes medida no aparelho.

**Critérios:**
1. **Instrumentação.** A linha `RB_PERF` passa a trazer também:
   - tempo de CPU de process e physics (`Performance.TIME_PROCESS`/`TIME_PHYSICS_PROCESS`);
   - tempo de CPU e de GPU de render do viewport (`RenderingServer.viewport_set_measure_render_time` + `viewport_get_measured_render_time_cpu/gpu`), se o renderer mobile no Android fornecer;
   - draw calls, primitivas e objetos do quadro;
   - número de luzes visíveis;
   - `fps_cap`.
   Com isso dá para dizer se a limitação é de CPU ou de GPU.
2. **Override sem recompilar.** O jogo lê, ao abrir, `/sdcard/Android/data/com.thiagomendes.rotabrava/files/rb_override.json`, se existir:
   - nível;
   - escala;
   - sombras do sol totalmente desligadas;
   - limite de OmniLights ativas (por exemplo 8, as mais próximas);
   - grama e flores desligadas;
   - densidade de folhagem;
   - `max_fps`;
   - MSAA;
   - pós-processamento.
   O override só vale se o arquivo existir. É ferramenta de desenvolvimento, sem efeito para o jogador.
3. **Medição automática na vila.** O override também pode pedir `start=vila` e `bot=true`: o jogo pula a intro e o bot joga, e assim a medição repete sem Thiago jogar. Para a intro também existe `start=intro`.
4. **Varredura no script.** `tools/android-install.ps1 -PerfSweep` (ou um script irmão):
   - envia a lista de configurações com `adb push`;
   - para cada uma, reinicia o app, espera o aquecimento, coleta N s de `RB_PERF` e grava uma tabela comparativa em `logs/`.
   - A escada sugerida é: base `baixo` → sem sombra → luzes ≤ 8 → sem grama → escala 0,35 → tudo junto.
5. **Novo nível `minimo`**, se a varredura mostrar que é preciso, com os cortes que mais rendem. A descida automática passa a chegar nele.
6. Corrigir o `Substring(-1)` do resumo, com teste.

**Prova:**
- testes de headless, script e stubs;
- suíte completa.
- **Pendente de Thiago:** rodar a varredura uma vez no Redmi e uma no Galaxy (só ligar, deixar o tablet na mesa e mandar os arquivos).

### Evidência M1-P2 (build-qa, 2026-11-28, branch `feature/rb-m1-p2-diagnostico`)
- **Medição de GPU no renderer mobile:**
  - `RenderingServer.viewport_get_measured_render_time_gpu` usa marcas de tempo do RenderingDevice, o mesmo caminho do Forward+ e do Mobile.
  - Medido aqui com `--rendering-method mobile` sobre Vulkan (lavapipe), no `probe_quality.gd`: `cpu_ms=0.66 gpu_ms=809.23 metodo=mobile`. A medida existe no renderer mobile.
  - Que o driver da Mali-G57 entregue as marcas de tempo **não está provado**. Se não entregar, a linha traz `rgpu_ms=0.0`, e `docs/mobile.md` diz como ler isso.
  - Não li o código-fonte da Godot 4.7 nesta sessão; a afirmação sobre o caminho do código é conhecimento prévio, e a prova é a medida acima.
- **Instrumentação:** `RB_PERF ... scene=X cpu_ms phys_ms rcpu_ms rgpu_ms draws prims objs lights fps_cap`. São médias por quadro na janela de 5 s; `lights` conta as luzes locais visíveis.
- **Override:**
  - Lido uma vez ao abrir, de `/sdcard/Android/data/com.thiagomendes.rotabrava/files/rb_override.json`. No PC e nos testes, só com `--rb-override=<arq>`. Em headless não procura o arquivo.
  - Arquivo ausente ou inválido dá override vazio e `params()` igual ao perfil do JSON (teste por nível).
  - Chaves: `level` (fonte `override`, sem descida automática), `scale`, `sun_shadows`, `max_omni` (as N OmniLight mais perto da câmera, revisto a cada 0,5 s), `grass`, `foliage_density`, `max_fps`, `msaa`, `post`, `start`, `bot` e `label`.
- **Medição sem jogar:**
  - Com `start=vila`, o menu espera o carregador da tela inicial ficar livre e abre o Ep01 com as cutscenes puladas.
  - Com `bot=true`, entra o jogador automático da demo, `Ep01V3Bot`.
  - Com `start=intro`, abre a abertura.
  - Conferido em headless com `--rb-override`: `[RB] dev_start=vila bot=true` e o bot concluindo missões, com 7 linhas `v3 mission`.
- **`-PerfSweep`:**
  - Para cada configuração: `am force-stop`, `adb push` do override, abre o jogo e espera `-SweepWarmup` + `-SweepSeconds`.
  - Depois lê `rb_perf.log`, descarta as janelas de aquecimento e acrescenta uma linha à tabela `logs/sweep-<modelo>-<data>.md`. As linhas brutas vão para o `.txt`.
  - No fim, apaga o override.
  - Escada padrão: `base_baixo`, `sem_sombra`, `luzes_8`, `sem_grama`, `escala_035`, `tudo_junto`.
- **`Substring(-1)`:** o `-match` do PowerShell ignora maiúsculas, então uma linha do sistema com `rb_perf.log` casava e o `IndexOf('RB_PERF')` dava -1. Agora a busca é ordinal (`Get-PerfTexts`), com teste da linha em minúsculas.
- **Nível `minimo`:** não criado. Depende da tabela de Thiago.
- **Testes:**

| Comando | Resultado |
|---|---|
| `pwsh tools/tests/android-install.Tests.ps1` | `OK (52 PASS, 0 FALHA(S))`; casos novos 16 (`Substring`) e 17 (`-PerfSweep`: 6 overrides com `start=vila`/`bot`, reinício, remoção do override, tabela sem as janelas de aquecimento) |
| `bash tools/test.sh quality` | `OK (85 PASS)`; override ausente, inválido, lido, aplicado (escala, sombra, grama, pós, folhagem, `max_fps`, 8 OmniLight), removido (volta ao `baixo`), `level` por override, linha com os campos novos |
| `bash tools/test.sh` | `FALHOU (5957 PASS, 1 FALHA(S))` em 615 s, 0 SCRIPT ERROR |

  - A única falha da suíte é a `G24d` do M7 (`tree_c#73`), já registrada na base (`237a61f`). `bash tools/test.sh motion_audit` sozinho, nesta branch, falha igual duas vezes. Numa rodada intermediária ela apareceu no M1, com `float_buoy`: o resultado varia.
- **Pendente de Thiago:** `pwsh tools/android-install.ps1 -PerfSweep` uma vez no Redmi e uma no Galaxy (tablet na mesa, cerca de 11 min cada), e mandar os `logs/sweep-*.md` e `.txt`.
- A medição no Galaxy Tab S10 FE fica pendente: Thiago não conseguiu rodar em 2026-11-28.

### Evidência M1-P2 rodada 2 (build-qa, 2026-11-28, mesma branch, com merge de `origin/feature/rb-r1-reorientacao` em `48a9513`)
1. **Override preso no tablet** (bloqueava o merge):
   - (a) A varredura roda dentro de `try/finally`. O `finally` faz `am force-stop`, `rm -f rb_override.json` e `svc power stayon false`.
   - (b) Toda instalação pelo `android-install.ps1` faz `ls` do arquivo. Se ele existir, avisa ("esquecido") e pergunta antes de apagar (Enter = apaga).
   - (c) O jogo ignora o override se o campo `expires` já passou ou se o arquivo tem mais de 2 h (mtime). O script grava `expires` em todo override: na varredura, aquecimento + medição + 30 min; no `-Perf`, a duração + 1 h.
2. **Medição de render só com override:**
   - `viewport_set_measure_render_time` só é ligado quando `measure_wanted(override)`, ou seja, quando há qualquer override. `rcpu_ms` e `rgpu_ms` saem 0 sem ele.
   - O `-Perf` envia `{"measure":true,"expires":...}` antes de abrir o jogo e o apaga no `finally`.
3. **`_pos_lights` crescendo:** a luz sai da lista no `tree_exiting`. Teste: a vila carregada 3 vezes deixa a lista no mesmo tamanho e volta à base.
4. **Robustez da varredura:**
   - Antes de medir: `input keyevent KEYCODE_WAKEUP` e `svc power stayon usb`.
   - Tela bloqueada (`dumpsys window`): avisa e pede para desbloquear e teclar Enter.
   - Em cada degrau, depois do aquecimento, confere o `pidof` e o primeiro plano (`dumpsys activity activities`).
   - Degrau com N = 0: aparece um "AVISO" em amarelo.
   - Cada chamada de adb tem tempo máximo (`-AdbTimeout`, padrão 60 s; `install` ×10). Se estourar, aparece o aviso "sem resposta" e o script segue.
   - Achado e corrigido no caminho: `-SweepFile` quebrava sempre (`$c.Keys` num objeto vindo de `ConvertFrom-Json`, sob StrictMode).
5. **Limitação registrada:** o `max_omni` mexe na visibilidade das OmniLight e pode brigar com a `lantern_light` (SpotLight, não entra no limite) e com outras luzes que o jogo liga ou desliga no M7. Só afeta a medição.

**Testes:**

| Comando | Resultado |
|---|---|
| `pwsh tools/tests/android-install.Tests.ps1` | `OK (61 PASS, 0 FALHA(S))` |
| o mesmo teste no código anterior | `FALHOU (53 PASS, 8 FALHA(S))`: os casos novos 18 a 22 reprovam |
| `bash tools/test.sh quality` | `OK (92 PASS)` |
| o mesmo teste no `quality.gd` anterior | não carrega: as APIs novas não existem |
| `bash tools/test.sh` (suíte completa) | **`OK (5968 PASS, 0 FALHA(S))`** em 620 s, 0 SCRIPT ERROR. Com o M7 da base corrigido, a `G24d` não falha mais |

### M1-P2 · re-revisão (reviewer) e integração (2026-11-28)
- **Veredito: APROVADO COM RESSALVAS.**
  - Testes: `pwsh` 61 PASS, `quality` 92 PASS. A suíte completa deu 5967 PASS e 1 falha, nas boias do M1, que já estão corrigidas na integração pelo G31b.
  - Mutações pegas pelos testes:
    - `rm` do override no `finally` da varredura;
    - `rm` do override no `finally` do `-Perf`;
    - checagem de `expires`.
  - Nada no jogo escreve o override.
- **Ressalva corrigida** (`dded872`). O teste do mtime era mascarado pelo `expires`. Agora usa um arquivo sem `expires`. O lead conferiu a mutação: com a linha 141 desligada, `FALHOU (91 PASS, 1)`; restaurada, `OK (92 PASS)`.
- **Ressalvas que ficam:**
  - O `finally` faz `svc power stayon false`, o que zera um stayon que já existisse no aparelho.
  - `max_omni` contra `lantern_light`: só afeta a medição.
  - A detecção de tela bloqueada não foi conferida no Android 16 da Xiaomi.
- Integrado em `feature/rb-r1-reorientacao`.
- **Pendente de Thiago:** gerar o APK e rodar `-PerfSweep` no Redmi.

### M1-P2 · varredura real no Redmi Pad 2 (Thiago, 2026-11-28 20:57)
Dados: vila com o bot, aquecimento de 40 s e medição de 60 s por configuração. Arquivos `logs/sweep-Xiaomi_25040RP0AL-20261128-2057.{md,txt}` (na máquina de Thiago; cópia no chat).

| config | fps médio | p95 | gpu ms | draws | prims | luzes |
|---|---|---|---|---|---|---|
| base_baixo (escala 0,5) | 11,5 | 122 | 84,0 | 150 | 528 k | 81 |
| sem_sombra | 13,0 | 122 | 74,4 | 100 | 260 k | 81 |
| luzes_8 | 11,3 | 128 | 85,4 | 147 | 489 k | 8 |
| sem_grama | 12,7 | 115 | 75,5 | 138 | 475 k | 81 |
| escala_035 | 14,8 | 92 | 63,7 | 141 | 468 k | 81 |
| tudo_junto | 20,6 | 67 | 44,3 | 93 | 248 k | 8 |

**Leitura do lead:**
- **O gargalo é a GPU.** O `rgpu_ms` acompanha o tempo de quadro em todas as configurações: com 84 ms de GPU dá ~11,5 fps (87 ms), e com 44 ms dá ~20,6 fps (48 ms). O render na CPU fica em 2–3 ms.
- **A coluna `cpu_ms` não é confiável.** No menu ela marca 258 ms com 28 fps, o que é impossível por quadro, então a unidade ou a janela estão erradas. A suspeita é que inclua carga ou espera. Precisa de correção antes de concluir algo sobre a CPU. `phys_ms` dá ~9–12 ms.
- **O custo vem da geometria e dos pixels juntos, não das luzes:**
  - limitar a 8 luzes não muda nada;
  - tirar a sombra economiza ~10 ms, porque elimina o passe de sombra (prims −50%);
  - tirar a grama economiza ~9 ms;
  - cortar a escala pela metade dos pixels (0,5 → 0,35) economiza só ~20 ms.

  Os ~600 k prims da vila pesam muito numa Mali-G57 MC2.
- **Para 30 fps, o orçamento de GPU é ≤ 33 ms.** O `tudo_junto` está em 44 ms e ainda faltam ~25%.
- Escala 0,35 numa tela de 11" fica muito borrada. É melhor ganhar cortando geometria e manter 0,5 se der.

### M1-P3 · nível `minimo` cortando geometria (ticket)
**Objetivo:** 30 fps na vila do Redmi, com o p95 perto de 40 ms, sem descer a escala abaixo de 0,5 se der.

**Critérios:**
1. **Consertar o `cpu_ms`.** Tem de ser a média por quadro, em ms, do tempo de process: `Performance.TIME_PROCESS` em segundos × 1000, média dos quadros da janela, sem os quadros de carga. Adicionar `frame_ms` (delta médio) para conferir. Teste com valor conhecido.
2. **Nível `minimo`** em `quality_profiles.json`, com os cortes que a varredura mostrou que rendem:
   - sem sombra do sol;
   - sem grama, ou grama só até ~8 m;
   - folhagem 0,3;
   - sem pós-processamento;
   - `max_omni` 8.
3. **Corte de geometria por distância no `minimo` e no `baixo`, aplicado pela `Quality` em tempo de execução:**
   - `visibility_range_end`, com fade se for barato, nos MultiMesh do kit (árvores, adereços, barris, flores) e nas casas e peças do cenário fixo além de N m;
   - `lod_threshold`/`mesh_lod_threshold` mais agressivo;
   - `far` da câmera menor, com neblina simples ou cor do céu para esconder o corte, se o renderer mobile permitir sem custo.
   - Meta: ≤ 250 k prims na vila com escala 0,5.
   - Os caminhos e objetos de missão nunca podem sumir. Exigir distância mínima para o que é jogável, ou excluir esses objetos do corte por grupo.
4. **Detecção.** Mali-G5x/G6x com até 4 núcleos vai para `minimo`, e a descida automática passa a ir de `baixo` para `minimo`.
5. **Varredura.** Atualizar a escada padrão do `-PerfSweep` para: `minimo`, `minimo + escala 0,42`, `minimo + escala 0,35`, `minimo + far 40`, `minimo + far 30`. Assim Thiago roda uma vez e a gente escolhe.

**Prova:**
- headless: perfis, corte por distância respeitando os grupos de missão, `cpu_ms` correto;
- suíte completa;
- capturas da vila em `baixo` e em `minimo` para ver o visual.
- **Pendente de Thiago:** nova varredura.

### Evidência M1-P3 (build-qa, 2026-11-29, branch `feature/rb-m1-p3-minimo`)
- **`cpu_ms`:**
  - `Performance.TIME_PROCESS` está em segundos. Conferido com `game/tests/probe_time_process.gd`: um `_process` de 20 ms dá `0.02011`.
  - Os 258 ms no menu vinham dos quadros de carregamento da abertura, que entravam na média da janela.
  - Agora o quadro com delta ou `TIME_PROCESS` acima de 0,5 s não entra em nenhuma média.
  - Campo novo `frame_ms` (delta médio dos mesmos quadros).
  - Teste: 10 quadros de 8 ms mais 2 de carga dão `cpu_ms = 8,0` e `frame_ms = 33,3`.
- **Nível `minimo`** (`quality_profiles.json`): o `baixo` mais os cortes abaixo.
  - Sem sombra do sol.
  - Sem grama e sem flores (`grass_*`/`flowers_*` ocultos).
  - Sem pós-processamento: glow, ajuste de cor e SSAO/SSIL.
  - 8 OmniLight, as mais perto da câmera.
  - Folhagem 0,3: `"minimo": 0.3` acrescentado em `WV2Materials.FOLIAGE_DENSITY`, que continua sendo a fonte única.
  - Alcance do kit ×0,4, LOD bias 8, peças pequenas do cenário fixo até 45 m. Escala 0,5, 30 fps.
- **Corte por distância:**
  - Só em peças do `VillageWorld/Static` com o maior lado do AABB < 25 m.
  - Nunca corta: o que estiver em `rb_keep_visible`, `ep01_interactables` ou `ep01v3_clue`; o que estiver sob `Props` (peças de missão); peças que tenham um marcador de missão em cima (XZ).
  - O primeiro teste pegou o `wv2_lighthouse` (M7) sendo cortado; a regra dos marcadores corrigiu isso.
  - **Na vila de hoje nenhuma peça real entra no corte:** o cenário fixo é feito de poucas malhas grandes (ruas, praça, terreno, casas juntas). O mecanismo fica pronto e testado com uma peça sintética.
  - `far` da câmera só por override (`far`), sem neblina extra.
- **Detecção:** Mali-G5x/G6x/G6xx MC1–MC4 → `minimo` (Redmi Pad 2). A descida automática vai de `baixo` para `minimo`.
- **Varredura:** escada padrão `minimo`, `minimo_escala042`, `minimo_escala035`, `minimo_far40`, `minimo_far30`.
- **Prims** (probe `probe_quality.gd`, xvfb + lavapipe, renderer mobile, 1280×720; conta prims, não mede tempo):

| vista | `baixo` | `minimo` |
|---|---|---|
| vila, vista 1 (M0) | 500.913 | **250.447** |
| vila, vista 2 (praça) | 432.605 | 202.832 |
| intro | 640.974 | 313.473 |

  - Meta ≤ 250 k: a vista 2 atinge; a vista 1 passa por 0,2 %.
  - De onde vêm os prims no `minimo` (vista 1): `Static` ≈ 183 k, Kit (árvores) ≈ 25 k, Props ≈ 15 k. O ganho veio quase todo de tirar a sombra do sol, que redesenhava o cenário no passe de sombra.
  - `foliage_range_scale` 0,3 não mudou a vista 1; voltei para 0,4.
- **Capturas** (abertas):
  - Arquivos: `captures/m1-p3/{baixo,minimo}/game_intro_1_vila.png` e `ep01_opening.png`.
  - O que some no `minimo`: as sombras (cena chapada), a grama alta e as flores (gramado liso), parte das folhas das copas (folhagem 0,3) e um pouco de saturação (sem ajuste de cor).
  - Personagens, casas, cais e peças de missão seguem iguais.
- **Testes:**

| Comando | Resultado |
|---|---|
| `bash tools/test.sh quality` | `OK (106 PASS)` |
| `pwsh tools/tests/android-install.Tests.ps1` | `OK (61 PASS)` |
| `bash tools/test.sh` (suíte completa), 1ª rodada | `FALHOU (5989 PASS, 1)`: `G19 M2` "nenhum pé entra no degrau", instável |
| `bash tools/test.sh ep01_v3_g19` sozinho | `OK` duas vezes |
| `bash tools/test.sh` (suíte completa), 2ª rodada | **`OK (5990 PASS, 0 FALHA(S))`** em 640 s, 0 SCRIPT ERROR |

- **Pendente de Thiago:** nova varredura com `pwsh tools/android-install.ps1 -PerfSweep` no Redmi.

### Evidência M1-P3 rodada 2 (build-qa, 2026-11-29, mesma branch)
1. **`alto` idêntico agora inclui as luzes.** O snapshot do teste guarda, por luz local, se ela está acesa (`QualityService.omni_lit`: visível pelo jogo e sem corte do `max_omni`) e o `omni_range`. Mutação `"max_omni": 8` no `alto`: `FALHOU (111 PASS, 2)`, com "alto: vila e palco idênticos" e "baixo -> alto restaura" reprovando. Sem a mutação: OK.
2. **`max_omni` contra as luzes que o jogo apaga.**
   - O `limit_omni` não mexe mais em `visible`, que é o canal do jogo (festa, noite).
   - Para "apagar" uma luz, zera o `omni_range` (a luz sem alcance não toca nenhum objeto) e devolve o alcance guardado depois.
   - Só conta as luzes que o jogo deixou visíveis. Uma luz que o jogo apagou volta a ter o alcance original e continua apagada pelo `visible`.
   - Teste: festa liga (no máximo 8 omni acesas, 5 delas da festa), festa desliga, `minimo`, e nenhuma das 24 luzes da festa fica acesa; de volta ao `alto`, continuam apagadas.
   - A primeira tentativa, que observava o `visibility_changed`, reprovou nesse teste (2 e 19 luzes acesas). A causa: o jogo pôr `visible=false` numa luz que a Quality já tinha escondido não dispara o sinal.
3. **Detecção:**
   - `minimo` só para Mali-G5x de dois dígitos (G51, G52, G57) com MC1–MC4.
   - G6x e G6xx com MC1–MC4 → `baixo`: G68 MC4 e G615 MC2 → `baixo`.
   - `Mali-G52` sem contagem → `baixo`. G51 MC1 → `minimo`. G57 MC2 (Redmi) → `minimo`.
4. **Corte por distância:**
   - `static_cull_m: null` em todos os níveis. Sem ele, a Quality não chama `cullable()` nem varre os marcadores no carregamento.
   - O mecanismo continua testado com uma peça sintética, ligando o corte só dentro do teste.
   - **Dívida (art3d):** dividir as malhas do `wv2_static` em peças menores, para o corte por distância ter efeito.

**Testes:**

| Comando | Resultado |
|---|---|
| `bash tools/test.sh quality` | `OK (113 PASS)` |
| `pwsh tools/tests/android-install.Tests.ps1` | `OK (61 PASS)` |
| `bash tools/test.sh`, 1ª rodada | `FALHOU (5996 PASS, 1)`: `test_audio_radio_level`, instável conhecido |
| `bash tools/test.sh audio_radio_level` sozinho | `OK (7 PASS)` |
| `bash tools/test.sh`, 2ª rodada | **`OK (5997 PASS, 0 FALHA(S))`** em 647 s, 0 SCRIPT ERROR |

### M1-P3 · re-revisão (reviewer) e integração (2026-11-29)
- **Veredito: APROVADO COM RESSALVAS.**
  - `quality` 113 PASS, `pwsh` 61 PASS, suíte completa OK com 5997 PASS.
  - A mutação `max_omni` no `alto` agora é pega (2 falhas).
  - O `omni_range` original volta exato: só é guardado se ainda não houver marca. Hoje o jogo não muda alcance em tempo de jogo.
- **Ressalvas que ficam:**
  - Uma OmniLight com alcance 0 talvez continue ocupando slot de luz por objeto no renderer mobile. A afirmação é de memória, com certeza média-baixa. Isso pesa pouco: a varredura real mostrou que `luzes_8` não muda o fps no Redmi. Alternativa a avaliar: `light_cull_mask = 0`.
  - Se algum código passar a mudar o alcance de uma luz cortada, a restauração sobrescreve.
  - O corte por distância fica desligado. **Dívida (art3d):** dividir as malhas do `wv2_static`.
- Integrado em `feature/rb-r1-reorientacao`.
- **Pendente de Thiago:** APK novo, `-PerfSweep` no Redmi (escada do `minimo`) e julgar o visual do `minimo`.

### M1-P3 · varredura do `minimo` no Redmi Pad 2 (Thiago, 2026-11-29 12:26)

| config | fps médio | p95 | gpu ms | prims |
|---|---|---|---|---|
| minimo (escala 0,5) | 15,9 | 81 | 59,6 | 276 k |
| minimo + escala 0,42 | 18,0 | 78 | 52,1 | 257 k |
| minimo + escala 0,35 | 20,6 | 78 | 44,6 | 264 k |
| minimo + far 40 | 16,1 | 87 | 58,3 | 254 k |
| minimo + far 30 | 16,2 | 87 | 57,9 | 246 k |

**Leitura do lead:**
- O `minimo` rende cerca de +40% sobre o `baixo` (11,5 → 15,9 fps, com GPU de 84 → 60 ms), mas ainda fica longe de 30.
- **Diminuir o `far` não tira prims.** O cenário fixo (`wv2_static`) é feito de malhas enormes: basta um pedaço estar perto para a malha inteira ser desenhada. É o mesmo motivo pelo qual o corte por distância não rendeu nada.
- A GPU tem uma parte presa à quantidade de pixels, cerca de 15 ms entre as escalas 0,5 e 0,35, e outra parte presa à quantidade de geometria e de draws, cerca de 30 ms com ~300 k prims. Para chegar a 33 ms é preciso reduzir as duas.
- **O `cpu_ms` continua incoerente.** No menu ele marca de 152 a 270 ms com `frame_ms` em torno de 35. Na vila, de 40 a 55 ms com `frame_ms` em torno de 60. Se o valor da vila for real, a CPU também está perto do limite. Precisa de outra investigação: `Performance.TIME_PROCESS` no Android pode ter semântica diferente, ou a janela da média está errada.
- **Decisão de Thiago (2026-11-29):** "Só arte, sem paliativo". O `minimo` fica como está, sem trava em 20 e sem baixar a escala. O caminho é simplificar a geometria da vila, mirando 30 fps.

### M1-P4 · cenário em pedaços com LOD (ticket, `art3d` + `build-qa`)
**Objetivo:** cortar a geometria da vila no Redmi para a GPU caber em 33 ms no `minimo` com escala 0,5. Nos níveis `alto` e `medio` o visual fica igual.

**Critérios (art3d, build do mundo):**
1. **Dividir o `wv2_static`** em pedaços por casa, quarteirão ou zona, com tamanho de célula da ordem de 10–20 m, para o culling por frustum e por distância passar a funcionar.
   - A colisão não muda.
   - Os marcadores e objetos de missão continuam onde estão.
   - O build continua determinístico.
2. **LOD gerado por script para cada pedaço:**
   - casas com telhado de telhas modeladas viram telhado simples com textura de telha;
   - janelas, molduras, floreiras e cornijas simplificadas.
   - Pelo menos 2 níveis: perto (o atual) e longe.
   - Usar o LOD do importador (`generate_lods`) onde ele resolver, e LOD feito à mão no script onde ele não resolver, como nas telhas.
3. O `minimo` (e o `baixo`, se valer a pena) usa o LOD de longe mais cedo e um `visibility_range_end` por pedaço. O `alto` fica visualmente igual: provar com captura comparada e teste de prims.
4. **Meta medida no probe (lavapipe, renderer mobile):** ≤ 150 k prims na vila no `minimo`, nas duas vistas do probe. Draws sem explosão: no máximo +30% sobre o atual.
5. A auditoria de movimento, o `prop_overlap`, o pontilhado (G24a2/G32) e a oclusão de câmera continuam funcionando com o cenário em pedaços.

**Critérios (build-qa):**
6. **Investigar o `cpu_ms`.** No Android, o menu marca 152–270 ms com `frame_ms` de ~35. Descobrir o que `Performance.TIME_PROCESS` mede de fato no 4.7, provar com um probe no aparelho e corrigir.
7. A escada do `-PerfSweep` passa a comparar `minimo` antigo e novo.

**Prova:**
- suíte completa;
- capturas `alto` e `minimo`, antes e depois;
- tabela de prims e draws.
- **Pendente de Thiago:** varredura no Redmi e olhar o visual.

### Evidência M1-P4, critérios 6 e 7 (build-qa, 2026-11-29, branch `feature/rb-m1-p4-cpu`)
- **O que `Performance.TIME_PROCESS` mede.** Probe `game/tests/probe_time_process.gd`, rodado em headless, com 12 quadros por cenário:
  - (A) `_process` gastando 20 ms: monitor 20,1 ms, quadro real 20,1 ms.
  - (B) `_process` leve com `max_fps` 10: o monitor **continua em 20,2 ms** com quadros reais de 100 ms. O valor não é do quadro e não inclui a espera da trava.
  - (C/E) 15 ms num `call_deferred` ou no sinal `process_frame`: aparecem.
  - (D) 15 ms no `_physics_process`: o `TIME_PHYSICS` continua em 0,1 nos quadros mostrados.
  - **Conclusão:** o monitor é atualizado em lote. Pelo que sei do `main.cpp` (código não lido nesta sessão), ele publica o **maior** tempo do último segundo, uma vez por segundo, e o probe bate com isso.
  - Daí o `cpu_ms` de 152–270 ms no menu do Redmi: era o pico de cada segundo (carga, shader, vídeo), não a média por quadro.
  - Não houve probe no aparelho. A conclusão vem do probe acima e vale para a Godot 4.7.2 em qualquer plataforma.
- **Medida nova:**
  - A `Quality` roda primeiro (`process_priority`/`process_physics_priority` = mínimo) e o nó filho `QualityClockEnd` por último (máximo). `Time.get_ticks_usec()` entre os dois dá o tempo de script da thread principal em cada passo.
  - `cpu_ms` = process + física do quadro, sem espera. `phys_ms` = só a física.
  - `wait_ms` = `frame_ms − cpu_ms − rcpu_ms`: trava de fps, vsync ou espera da GPU. Só com a medição de render ligada.
  - O tempo de render na CPU (`rcpu_ms`) e o trabalho dos servidores (física, navegação) fora dos callbacks não entram no `cpu_ms`.
- **Gancho para o art3d:** `Quality.static_lod_enabled()`. Ordem: override `lod_static` → perfil do nível (`lod_static`) → ligado.
- **`-SweepPreset lod`:** 4 degraus alternados, `minimo_sem_lod`, `minimo_lod`, `minimo_sem_lod_2` e `minimo_lod_2`, com `lod_static` false/true. Docs atualizados.
- **Testes:**

| Comando | Resultado |
|---|---|
| `bash tools/test.sh quality` | `OK (121 PASS)` |
| `pwsh tools/tests/android-install.Tests.ps1` | `OK (62 PASS)`; caso 23: preset lod |
| `bash tools/test.sh` | **`OK (6005 PASS, 0 FALHA(S))`** em 645 s, 0 SCRIPT ERROR |

  - `quality` inclui: nó gastando 8 ms no `_process` → `last_process_ms` 8,01; 6 ms no `_physics_process` → 6,02; sem o nó, cai para 0,01; `cpu_ms` = process + física; gancho `lod_static`.
- **Pendente de Thiago:** confirmar no aparelho que o `cpu_ms` novo do menu fica abaixo do `frame_ms`.

### Evidência M1-P4 build-qa, rodada 2 (2026-11-29)
1. **Teste do `cpu_ms` determinístico.** Todas as chamadas de `_sample` no teste passam `physics_s = 0.0`. `bash tools/test.sh quality` rodado 5 vezes seguidas: `OK (125 PASS)` nas 5.
2. **`lod_static` por perfil:**
   - `alto`, `medio` e `baixo` com `false`; `minimo` com `true`. Ausente vale false; o override manda.
   - Testes por nível, incluindo "alto: `static_lod_enabled()` == false".
   - Mutação com o `alto` em true: `FALHOU (124 PASS, 1)`, justamente nesse teste.
3. **Nomes honestos** (comentário da `Quality` e `docs/mobile.md`):
   - `cpu_ms` = script do quadro (`_process` + `_physics_process`). Ficam fora `call_deferred`, fila de mensagens, solver de física, navegação, áudio e render.
   - **`frame_cpu_ms` novo:** thread principal do início do quadro (primeiro passo de física ou de process) até o `RenderingServer.frame_pre_draw`. Inclui o que o `cpu_ms` deixa de fora, menos áudio e render. Custo: um sinal por quadro.
   - Em headless o `frame_pre_draw` não chegou a medir nada (valor 0), então o teste só exige `frame_cpu_ms` ≥ `cpu_ms` quando houver medida. O valor real precisa ser conferido no aparelho.
   - `wait_ms` absorve o resto.
- **Testes:**

| Comando | Resultado |
|---|---|
| `pwsh tools/tests/android-install.Tests.ps1` | `OK (62 PASS)` |
| `bash tools/test.sh` | **`OK (6009 PASS, 0 FALHA(S))`** em 636 s, 0 SCRIPT ERROR |

### M1-P4 (build-qa) · re-revisão (reviewer): **APROVADO** (2026-11-29)
- Testes:
  - `quality` 3 de 3 OK (125 PASS).
  - `pwsh` 62 PASS.
  - A mutação `lod_static` no `alto` é pega.
  - Suíte completa `OK (6009 PASS)`, 0 SCRIPT ERROR.
- O `TIME_PROCESS` publica o maior tempo do segundo anterior. Isso foi confirmado pelo comportamento.
- O relógio próprio fica com prioridade `INT_MIN`/`INT_MAX`.
- O `frame_cpu_ms` vai até `frame_pre_draw`. Ele só vale com o render na thread principal, que é o padrão.
- **Dívida:** comentar no código que o modelo de thread separada para o render invalida a medida.
- Integrado em `feature/rb-r1-reorientacao`.
- **Pendente de Thiago:** confirmar no Redmi que `frame_cpu_ms` fica coerente.

### Evidência M1-P4 · arte (art3d, 2026-11-29, branch `feature/rb-m1-p4-lod`)
- **Critério 1, pedaços.** `source_art/environment_v2/wv3_chunks.py` redistribui as mesmas faces do `wv2_static` (antes 8 malhas) em 22 nós:
  - 13 células `c_<i>_<j>` de 20 m. As casas vão inteiras, pela caixa da casa; cada primitiva vai pelo centro da caixa dela; o terreno fino vai por face.
  - 3 nós de terreno grosso `t_<i>_<j>`, de 80 m.
  - 6 versões de longe `c_<i>_<j>_far`.
  - Uma célula com menos de 1.500 triângulos e sem casa entra na vizinha, para não multiplicar draws.
  - As normais saem do objeto cheio, como antes, e são gravadas como normais próprias. Não há costura no corte do terreno.
  - **Prova de que as faces de perto são as mesmas:** `python3 source_art/environment_v2/wv3_chunks_check.py <glb antigo> <glb novo>` deu `faltam 0; sobram 0`, 206.068 triângulos, com diferença máxima de normal de 0,040°.
  - **Colisão e marcadores:** `village_collision.tscn`, `wv2_kit.glb`, `wv3_props.glb` e o layout saíram iguais bit a bit. O barco e o ruído de float do `village_world.tscn` foram restaurados do Git, como nas rodadas anteriores.
  - **Determinismo:** duas rodadas seguidas do build deram o mesmo sha em todos os GLB e na colisão.
- **Critério 2, LOD.** `wv2_houses.build_house_far` refaz as 21 casas a partir do registro da casa de perto, sem tocar no sorteio.
  - Mantém medidas, cores, vãos e as mesmas janelas acesas.
  - O telhado vira duas águas lisas com a textura de telha. As fiadas modeladas saem.
  - A fachada fica chapada. Os vãos viram placas opacas com moldura e caixilho em cruz, e as venezianas também viram placas.
  - A sacada fica com laje e 6 balaústres. A floreira vira uma faixa. Os interiores saem.
  - O resto da célula entra igual, menos as primitivas menores que 0,3 m.
  - Peso: 26.604 triângulos nas 6 de longe, contra 154.830 nas 6 de perto correspondentes.
  - **Importador:** `generate_lods=false` no `wv2_static.glb.import`. Medido com o GLB antigo: o LOD automático entrava, sim, por malha inteira. No `minimo` ele tirava cerca de 23 mil prims na vila; no `alto`, 0,4% (1.222.854 com ele, 1.227.444 sem). Com pedaços, ele passaria a escolher célula por célula e mudaria o `alto`. Desligado, o `alto` desenha sempre a malha cheia.
- **Critério 3, níveis.** O mundo chama `VillageWorld.apply_static_lod(on)` no `level_changed` da Quality e ao montar a vila.
  - Ligado, a de longe aparece a partir de 24 m (`visibility_range_begin`, margem 2 m, sem fade) e a de perto a tem como `visibility_parent` (HLOD).
  - Desligado, a de longe fica oculta e nenhum `visibility_range_end` é usado.
  - Gancho: `Quality.static_lod_enabled()` é um **stub** em `quality.gd`, com a assinatura combinada: `minimo` ou override `lod_static`. A versão final vem do build-qa e é integrada pelo lead.
  - O `static_cull_m` continua `null`, porque não foi preciso para a meta.
- **Critério 4, contagem.** Medido com o probe `game/tests/probe_quality.gd`, xvfb + lavapipe, renderer mobile, 1920×1080:

| vista | `alto` antes | `alto` depois | `minimo` antes | `minimo` depois |
|---|---|---|---|---|
| vila 1 (M0) prims | 1.222.854 | 1.033.270 | 250.447 | **129.947** |
| vila 1 draws | 99 | 108 (+9%) | 53 | 56 (+6%) |
| vila 2 (varal) prims | 1.101.165 | 1.021.803 | 202.832 | **115.782** |
| vila 2 draws | 99 | 113 (+14%) | 49 | 55 (+12%) |
| intro prims | 1.462.500 | 1.183.246 | 313.734 | 199.508 |
| intro draws | 112 | 119 (+6%) | 70 | 74 (+6%) |

  - Meta ≤ 150 mil prims no `minimo` nas duas vistas: atingida.
  - Draws: no máximo +14% no renderer mobile.
  - No Forward+ (PC), que conta por superfície: 778 → 932 (+20%) e 717 → 897 (+25%).
  - Só o corte em pedaços, sem LOD (`minimo` + override `lod_static=false`): 230.945 / 241.372 / 300.245. O corte sozinho não basta, e a vista 2 até sobe, porque some o LOD automático do importador. O ganho vem da versão de longe.
  - No `alto` os prims caem cerca de 10–19% sem mudar o desenho: o corte por frustum passa a tirar as células fora da vista.
  - Vistas baixas da câmera de jogo no `minimo` (`tools/capture_m1p4.gd`), antes → depois:

| vista | antes | depois |
|---|---|---|
| rua | 244.535 | 195.973 |
| praça | 226.202 | 126.186 |
| farol | 192.570 | 96.898 |
| margem | 216.625 | 129.347 |

    Na rua, colada às casas, as células ficam de perto e não descem de 150 mil.
- **Visual.**
  - Capturas em `captures/m1-p4/{antes,depois}_{alto,minimo}/` e `{antes,depois}_alto_fwd/` (Forward+), fora do Git. Diferenças por pixel em `captures/m1-p4/diff_*`. Imagens da malha de perto e de longe em `captures/m1-p4/blender/`. Abri todas.
  - **`alto` no Forward+ (PC):** a diferença antes/depois só aparece no que anima (água, grama, folhas, nuvens, reflexo do vidro). Casas, cais e chão saem iguais.
  - **`alto` no renderer mobile:** igual, a não ser numa coisa. A Godot mobile acende no máximo 8 OmniLight por objeto. A malha enorme da rua recebia só 8 das 79 luzes; com pedaços, cada célula recebe as suas. Com isso, algumas arandelas passam a iluminar a parede ao lado da porta (`captures/m1-p4/crop_porta.png`: antes, depois e uma segunda rodada do depois). O resultado fica mais perto do PC, mas é mudança no tablet `alto`, e à noite a vila fica mais acesa no celular. Não há como reproduzir exatamente a escolha antiga de 8 luzes por malha.
  - Para calibrar o ruído, comparei duas rodadas iguais do depois no `alto` mobile: 1,9–14,5% dos pixels passam de 8. Antes contra depois dá 6–20%, nas mesmas áreas animadas.
  - **`minimo`:** a partir de ~24 m as casas ficam chapadas. O telhado continua com a textura de telha, mas sem o degrau das fiadas. As janelas viram placas escuras ou de interior aceso, com caixilho em cruz. Somem floreiras com flores, interiores e cortinas. As casas perto do jogador seguem completas.
- **Critério 5.**
  - **Oclusão (G24a2/G32):** o pontilhado só troca peças do kit e de missão. O cenário fixo é estrutura e nunca foi trocado, e a máscara da câmera usa a colisão, que não mudou. Os pedaços não entram no pontilhado, como as 8 malhas antes.
  - **`prop_overlap`:** lê as malhas visíveis do `Static`. As de longe ficam ocultas fora do `minimo`, e os testes rodam no `alto`.
  - Rodadas, abaixo: `camera_occlusion`, `g32_tree_occlusion`, `prop_overlap` e `motion_audit`.
- **Gancho:** depois do merge de `origin/feature/rb-r1-reorientacao` (`918cce7`), o stub saiu. O mundo usa o `Quality.static_lod_enabled()` do build-qa (perfil `lod_static`, só o `minimo` liga; override `lod_static`). O `quality.gd` ficou igual ao da integração. Números acima medidos depois do merge.
- **Testes:**

| Comando | Resultado |
|---|---|
| `bash tools/test.sh static_lod,quality,village_world,world_v2,occlusion` | `OK (299 PASS)` |
| `bash tools/test.sh` antes do merge | `OK (6011 PASS, 0 FALHA(S))` em 622 s |
| `bash tools/test.sh` depois do merge (`d5dc6bd`) | **`OK (6023 PASS, 0 FALHA(S))`** em 619 s, com `motion_audit`, `prop_overlap`, `camera_occlusion`, `camera_wall` e `g32_tree_occlusion` dentro |
| `python3 source_art/environment_v2/wv3_chunks_check.py` (GLB antigo × novo) | faltam 0, sobram 0, normal ≤ 0,040° |
| build duas vezes seguidas | mesmo sha em todos os GLB e na colisão |

- **O que ficou fraco:**
  - O `wv2_static.glb` passou de 10,58 MB para 12,05 MB (+14%), por causa das versões de longe.
  - No `minimo`, as casas além de ~24 m ficam visivelmente mais pobres para quem joga com a câmera baixa na praça e no cais. `STATIC_LOD_M` é ajustável e há folga de prims para subir (130 mil na vila 1).
  - A vista baixa da rua, colada às casas, fica em 196 mil.
  - As luzes no `alto` do tablet mudam, como descrito acima.
  - A medida real no aparelho é de Thiago (`-SweepPreset lod`).

### M1-P4 (arte) · revisão (reviewer): **APROVADO COM RESSALVAS** (2026-11-29)
Revisado `70e24fe` num worktree próprio (removido no fim), com `.godot` copiado e import headless.
- **Suíte:** `bash tools/test.sh` deu `OK (6023 PASS, 0 FALHA(S))` em 620 s. `test_static_lod`, `test_prop_overlap`, `test_motion_audit`, `test_camera_occlusion(_life)`, `test_camera_wall`, `test_g32_tree_occlusion` e `test_g32_passage` estão dentro.
- **Critério 1:**
  - `wv3_chunks_check.py` (GLB `22b5e60` contra o novo) deu 206.068 triângulos, 0 faltando, 0 sobrando e normal de no máximo 0,040°.
  - Rodei o build duas vezes. `wv2_static`, `wv2_kit`, `wv3_props` e `village_collision.tscn` saíram iguais ao commit, bit a bit.
  - Só variam `wv2_boat.glb` e o ruído de float do `village_world.tscn`, que são dívidas antigas e foram restauradas do Git. O manifesto confere com os sha commitados.
- **Prims no `alto` (−10 a −19%):**
  - A soma das faces de perto é idêntica à de antes, e no `alto` não há range nenhum (`test_static_lod.gd:60,72`). Por isso a queda só pode vir de culling: frustum, e também passes de sombra, por célula. Com o `generate_lods=false`, o desenho só tem a ganhar detalhe, nunca perder.
  - Nas capturas, as diferenças do Forward+ (`diff_alto_fwd`) e do mobile (`diff_alto`) aparecem só em água, folhas, nuvens, reflexo e nas arandelas (luz por objeto, `crop_porta.png`). Não achei buraco nem costura.
  - Não medi os prims eu mesmo.
- **Ressalva 1 (pendente de Thiago, só no `minimo`):**
  - A troca usa a distância até o **centro da caixa da célula**, não até a casa (`village_world.gd:79,98`). As caixas vão até 52 m (`c_0_n1`: 52×24 m).
  - Varri a câmera em XZ contra as paredes e telhados de cada `_far`. Com a de longe ativa (≥ 26 m do centro), a casa mais próxima pode estar a 9,9 m (`c_n2_n1`), 10,7 m (`c_0_n1`), 11,7 m (`c_1_n1`) e 12–16 m (nas demais).
  - Logo, "a partir de ~24 m", como diz a evidência, não vale. A célula troca inteira, várias casas de uma vez e sem fade, com 4 m de histerese no centro. É provável que o estalo apareça ao andar pela rua; só um humano pode julgar.
  - Ponto de retorno: medir a troca por casa, ou dividir `c_0_n1`, ou subir `STATIC_LOD_M`. Há folga: 130 k contra a meta de 150 k.
- **Ressalva 2 (latente):** `Quality.cullable()` (`quality.gd:600`) considera pequena qualquer peça com o maior lado abaixo de 25 m. Hoje as células de 20 m entram nessa regra. Se alguém ligar `static_cull_m`, células inteiras de casas somem à distância; o filtro por marcador só protege parte delas. Hoje está `null`, então não há defeito.
- **Luz no `alto` mobile:** a mudança das 8 luzes por objeto está confirmada. O mesmo limite por objeto vale para decais e sondas no renderer mobile. Não verifiquei se mudou também, e fica pendente olhar.
- **Critério 5:**
  - A câmera e a oclusão usam a colisão, que é igual.
  - O `prop_overlap` lê `Static` no `alto`, onde as de longe ficam ocultas.
  - Os marcadores não mudaram.
- **Tamanho:** GLB +14% (10,58 → 12,05 MB) e `.blend` +12%. Acho aceitável.
- **Origem:** PROVENANCE e manifesto estão atualizados e a geometria é toda por script. Não há nada de terceiros.
