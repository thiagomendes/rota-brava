# Rota Brava

Jogo 3D de aventuras episódicas para crianças de 5 a 12 anos (Godot 4.7.2 + Blender 4.5.16, GDScript tipado). Contrato de produto: [`SPEC.md`](SPEC.md). Estado atual e como retomar: [`docs/STATE.md`](docs/STATE.md) — **leia primeiro**.

## Qual branch usar

| Branch | O que tem | Estado |
|---|---|---|
| **`feature/rb-r1-reorientacao`** | **Trabalho mais recente.** RB-01 a RB-04 + todo o RB-R1 (heróis crianças-heróis, vila Farol 7, rio, ilha, UI v2, balbucio + rádio, jogabilidade nova), `docs/STATE.md`, agentes do Claude Code (`.claude/`) e toolchain Linux. Suíte: ~5500 PASS. | **Integração ativa — continue daqui e gere os builds de celular a partir dela.** Cada etapa do RB-R1 passa por revisão independente antes de entrar; falta o Portão 2 de Thiago. |
| `main` | RB-01 (fundação), RB-02 (missão em blocos), RB-03 (referências), RB-04 (primeiro minuto). | Estável e revisado, mas **desatualizado**: a arte/som/UI do RB-04 foi **reprovada** por Thiago e substituída no RB-R1. Só recebe o RB-R1 depois da revisão e do Portão 2. |
| `feature/rb-r1-{herois,mundo,marca-ui,audio,conteudo,jogo}` | Frentes do RB-R1, uma por agente. | Já integradas em `feature/rb-r1-reorientacao`. Reusar só para follow-ups. |
| `feature/rb-01-*` a `feature/rb-04-*` | Histórico de RB-01 a RB-04. | Já integradas em `main`. Só histórico. |

## Tickets (SDD)
`specs/features/RB-01.md` … `RB-04.md` (concluídos; RB-04 reprovado na arte) e **`RB-R1.md` (ativo)**. Cada ticket traz objetivo, critérios, evidências e revisão.

## Começar
- Windows: `./tools/setup-toolchain.ps1`, `./tools/godot.ps1 --headless --path game --script res://tests/run_tests.gd`, `./tools/build-windows.ps1`.
- Linux/nuvem: `bash tools/setup-linux.sh`, `bash tools/test.sh`, `bash tools/build-windows.sh` (só na branch de integração).
- Agentes: `.claude/agents/` (Claude Code) e `.opencode/agents/` (OpenCode). Regras: `CLAUDE.md` / `AGENTS.md`.

## Testar no celular (Android e iOS)
Os builds de celular são gerados no GitHub Actions, sob demanda. Detalhes, segredos e solução de problemas: [`docs/mobile.md`](docs/mobile.md).

### 1. Gerar o build
1. No GitHub, abra a aba **Actions**.
2. À esquerda, escolha **Android APK** ou **iOS TestFlight**.
3. Clique em **Run workflow**, escolha a branch **`feature/rb-r1-reorientacao`** (a mais atual) e confirme com **Run workflow**.
4. Espere ficar verde: o iOS levou cerca de 7 min na última vez. O resumo da execução mostra o commit, o tamanho e o SHA-256.

Pela linha de comando, com o `gh`:
```bash
gh workflow run android.yml --ref feature/rb-r1-reorientacao
```
```bash
gh workflow run ios.yml --ref feature/rb-r1-reorientacao
```
No iOS, dispare sempre um **Run workflow** novo e nunca use **Re-run**, porque a Apple recusa número de build repetido.

### 2. Android: instalar pelo cabo (Windows, PowerShell 7)
**No aparelho, uma vez só:**
1. Ative o modo desenvolvedor: **Configurações > Sobre o telefone** (na Samsung, em **Informações do software**) e toque 7 vezes em "Número da versão" ou "Número de compilação".
2. Em **Opções do desenvolvedor**, ligue **Depuração USB**. Na Samsung, desligue antes o "Bloqueador automático".
3. Ligue o cabo de dados, desbloqueie a tela e aceite **Permitir depuração USB**.

**No PC**, na pasta do repositório, já na branch `feature/rb-r1-reorientacao`:
```bash
pwsh tools/android-install.ps1 -DryRun
```
O comando acima é um ensaio: lista os aparelhos e mostra qual build seria baixado, sem instalar nada. Para instalar de verdade:
```bash
pwsh tools/android-install.ps1
```
O que o script faz:
- baixa o APK da última execução verde e confere o SHA-256 (não baixa de novo se já tiver);
- lista só celulares e tablets reais;
- deixa você escolher o aparelho, ou "todos";
- instala, abre o jogo e mostra um resumo por aparelho.

Se faltar o `gh`, ele oferece instalar com o `winget` e pede o login.

Opções:
| Opção | O que faz |
|---|---|
| `-Branch <nome>` | usa o build de uma branch |
| `-Pick` | escolhe entre as 5 últimas execuções verdes |
| `-Device <serial>` ou `-All` | instala sem perguntar |
| `-Apk <arquivo>` | instala um APK local |
| `-NoLaunch` | não abre o jogo depois de instalar |
| `-Perf` | abre o jogo e grava as linhas de desempenho `RB_PERF` em `logs/perf-<modelo>-<data>.txt` por 5 min (`-PerfSeconds`); jogue a intro e 2 min na vila e mande o arquivo ([como ler](docs/mobile.md#6b-medir-o-desempenho-no-aparelho--perf-m1-p1)) |
| `-PerfSweep` | sem ninguém jogando: roda uma escada de cortes na vila com o jogador automático e grava a tabela em `logs/sweep-<modelo>-<data>.md` ([passo a passo](docs/mobile.md#6c-varredura-de-cortes-sem-jogar--perfsweep-m1-p2)) |

Se a assinatura do APK for diferente da que está instalada, o script avisa. Para continuar, é preciso digitar `APAGAR`, e isso apaga o save daquele aparelho.

Códigos de saída: `0` ok, `1` erro, `2` sem aparelho, `3` cancelado, `4` algum aparelho falhou ou foi pulado.

### 3. iOS: instalar pelo TestFlight
1. Depois do **iOS TestFlight** verde, a Apple processa o build. Leva de 5 a 30 min, e chega um e-mail quando termina.
2. No App Store Connect, abra **Apps > Rota Brava > TestFlight**.
   - Na primeira vez, ele pede a conformidade de criptografia. Responda que o jogo não usa nenhum dos algoritmos listados.
   - Coloque o build no grupo de testadores internos.
3. No iPhone ou iPad, instale o app **TestFlight** da App Store, entre com o mesmo Apple ID e toque em **Instalar** (ou **Atualizar**) no Rota Brava.

Os segredos do Android e da Apple ficam só em **Settings > Secrets and variables > Actions** do GitHub. Nunca coloque segredo no repositório nem no chat.
