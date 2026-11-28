# G28 · Árvores: estudo de copas (rodadas 1 e 2)

**Pedido de Thiago, no iPhone, em 2026-11-28:** as árvores parecem "um tronco com uma bola em cima".
**Status:** é só um estudo; nada mudou no jogo. A troca no mundo acontece depois que Thiago escolher.
**Autor:** `art3d`. **Branch:** `feature/rb-r1-g28-arvores-estudo`.

# Rodada 2 · galhos com folhas
Thiago reprovou A, B e C da rodada 1: "Ainda acho que não está legal! Queria galhos com folhas mesmo…". As três ainda liam como massa esculpida.

Nesta rodada, as três opções usam o **mesmo esqueleto**, gerado por script em `source_art/studies/g28/build_g28_galhos.py`:
- tronco com 5 raízes;
- 5 galhos (4 na árvore M) saindo em alturas diferentes, um deles o líder;
- cada galho com 3 galhos, e cada um destes com 3 galhinhos.

São **3 níveis de ramificação acima do tronco**: 45 galhinhos na G e 36 na M. O que muda entre as opções é a folhagem:

| | D · folhas soltas | E · cartões scissor | F · híbrido | atual |
|---|---|---|---|---|
| Folhagem | 2.790 folhas na G (2.088 na M), de 4 tris cada (losango dobrado, frente e verso) | 210 raminhos-cartão na G (168 na M), de 2 tris cada | 15 miolos escuros na ponta dos galhos de 2º nível, cobertos por folhas, mais folhas soltas no contorno (973 na G) | esferas fundidas |
| Material | `wv2_leaf`, opaco | `g28_leafcard`, novo, do estudo: textura de folhas desenhada por script (`make_leafcard.py`), alpha **scissor** 0,5, sem cull | `wv2_leaf`, opaco | `wv2_leaf` |
| Tris por árvore (G / M) | 13.336 / 10.164 | 2.596 / 2.148 | 7.268 / 5.108 | 4.952 / 3.672 |
| Total nas 321 árvores (a, b → G; c → M) | 4.042.956 (3,3×) | 799.716 (−34%) | 2.171.028 (1,8×) | 1.207.992 |
| Primitivas no quadro, margem, um MultiMesh por tipo com LOD automático (medido) | 1.291.327 (+25%) | 983.059 (−4%) | 1.110.307 (+8%) | 1.029.083 |
| Primitivas, margem, com células perto/longe e copa simplificada (medido) | 1.574.687 | 1.084.151 | 1.281.363 | — |
| Primitivas no quadro, trio (medido) | 1.445.908 | 1.352.128 | 1.390.288 | 1.371.528 |
| Draw calls na margem (MultiMesh único / células) | 511 / 640 | 511 / 639 | 511 / 637 | 509 |
| Overdraw na região das copas, relativo à atual (passe de depuração) | 0,66–0,95 | 0,83–1,00 | 0,60–0,92 | 1,00 |
| Alpha | não | scissor, nunca blend | não | não |
| Pontilhado G24a2 | funciona (visto) | funciona (visto; a variante pontilhada injeta o descarte no shader do cartão) | funciona (visto) | funciona |

**Como medi o overdraw.** Usei o `DEBUG_DRAW_OVERDRAW` da Godot na tomada do trio e tirei o brilho médio nas regiões das duas copas. O passe de depuração conta o quad inteiro de cada cartão, inclusive o que o scissor descarta, e é isso que a GPU rasteriza. As copas novas têm mais vãos que a "bola" atual, por isso nenhuma passa da atual.

**LOD distante, proposta medida e honesta.** Testei dividir as 321 árvores em células de 16 m, cada uma com um MultiMesh perto (árvore cheia até 30 m) e um longe (copa simplificada `far_G`/`far_M`, de 1.496 e 1.210 tris). O resultado foi **pior** que manter um MultiMesh por tipo com o LOD automático do importador: mais primitivas (+10% a +22%) e cerca de 130 draw calls a mais. O LOD automático da Godot já reduz bastante as árvores distantes. Por isso a proposta é:
1. manter um MultiMesh por tipo de árvore, com LOD automático na importação;
2. se no aparelho as árvores do morro ainda pesarem, ligar uma folhagem mais rala por LOD manual, ou um impostor (cartão com a árvore pintada) só para o morro, que é o que mais pesa;
3. não usar a copa simplificada em células.

**Custo comparado com o de hoje.**
- **E** fica abaixo de hoje em tris (−34% no total; −4% no quadro medido). Na cena das árvores, o overdraw fica igual ou menor.
- O risco de E é o **scissor em GPU de celular**: o descarte tira parte do teste de profundidade antecipado nos fragmentos dos cartões. Isso só se mede em aparelho real; não medi em GPU real.
- **F** custa +8% no quadro e 1,8× a malha na memória.
- **D** custa +25% no quadro e 3,3× a malha. É pesada demais para o celular sem trabalho extra de LOD.

## Recomendação da rodada 2: **E (cartões scissor)**
- É a que mais lê como árvore de verdade: tronco que se divide em galhos finos, raminhos com folhas desenhadas presas a eles, e copa aberta onde o galho aparece nos vãos e no contorno.
- Fica bonita de dia e de noite e é a mais barata em tris.
- A textura de folhas é desenhada por script, sem imagem baixada nem gerada por modelo. É cinza tingida pela cor de vértice, então usa as cores do kit.
- **D** tem o visual mais "geométrico" e honesto (folha por folha, sem alpha), mas custa demais. **F** fica no meio: os miolos fecham a copa, mas ainda se nota um volume por baixo das folhas.

## O que ficou fraco na rodada 2
- **E:** de lado, alguns cartões viram um risco fino. Ao longe, a mipmap afina a folha recortada; o remédio é preservar a cobertura do alpha nos mips (alpha-to-coverage ou mip com cobertura), e não testei.
- **E:** o material do cartão é novo (`g28_leafcard`) e não está na `WV2Materials`. Integrar exige registrar o material lá.
- **D e F:** as folhas são losangos facetados. De perto, leem como low-poly.
- **Close:** a tomada "a 3 m do herói" é a câmera do jogo atrás do herói, a cerca de 8 m da árvore, então a folha aparece pequena. O FOV 50 do jogo não cabe a copa inteira mais perto que isso.
- **`tree_b`:** a árvore coluna continua sem equivalente; nas capturas da margem ela virou G.
- **Captura:** a máquina estava dividida com a suíte de outra sessão, e a captura completa levou cerca de 35 min.

## A noite mais escura da opção A na rodada 1: causa achada
A causa não era a árvore. O céu do mundo usa `Sky.PROCESS_MODE_INCREMENTAL`, e a luz ambiente que vem do céu converge ao longo de muitos quadros depois de `set_night`. A rodada 1 esperava por **tempo** (0,9 s) no Vulkan por software, então cada tomada pegava um ponto diferente da transição:
- o "dia" da atual era mais escuro (78,9) que a "noite" dela (87,8);
- a noite da A (36,2) era a única convergida.

Na rodada 2, a cena de captura põe o céu em `PROCESS_MODE_REALTIME`, só nela. As noites ficaram consistentes: luminância média de 31 a 38 na margem e de 45 a 48 no trio, nas 4 versões. No jogo, a noite também leva alguns quadros para assentar depois de `set_night`, mas a 60 fps isso é imperceptível. Não mexi no jogo.

## Arquivos da rodada 2
- Fonte: `build_g28_galhos.py`, `g28_galhos.blend`, `g28_galhos.glb`, `g28_galhos.info.json`, `make_leafcard.py`, `g28_leafcard.png`, `g28_leafcard.gdshader`.
- Capturas: `capture_g28_r2.gd`, todos em `source_art/studies/g28/`.
- Pranchas:
  - `docs/proposals/g28/g28_r2_prancha_comparativa.png`: trio de dia e de noite e margem de dia e de noite, comparando atual, D, E e F;
  - `docs/proposals/g28/g28_r2_prancha_lado_a_lado.png`: lado a lado com a atual, pontilhado e close;
  - closes soltos `r2_close_*.png` e malha `r2_malha_*.png`.

---

# Rodada 1 · massas de copa (reprovada por Thiago)

## Hoje
- O mundo tem **321 árvores**, todas instâncias do kit v2 por MultiMesh (`source_art/environment_v2/wv2_kit.py`, função `tree`):
  - `tree_a`: 141 instâncias, 4.952 tris;
  - `tree_b`: 105 instâncias, 2.232 tris (coluna alta);
  - `tree_c`: 75 instâncias, 3.672 tris.
- Total: **1.207.992 tris** se todas estivessem no nível de detalhe máximo.
- A copa atual é feita de 8 esferas com ruído e 26 tufos colados na casca. De perto e de longe, tudo se funde num volume só: é a "bola".

## As três opções
Todas as opções:
- são geradas por script, com geometria 100% original;
- usam só `wv2_leaf` e `wv2_bark`, sem alpha, e as mesmas cores do kit;
- têm tronco novo, com 5 raízes que entram no chão e galhos que somem dentro da copa;
- têm a sombra interna da copa assada na cor de vértice.

Tamanhos: G no lugar de `tree_a`/`tree_b` e M no lugar de `tree_c`.

| | A · tufos | B · cachos | C · camadas | atual |
|---|---|---|---|---|
| Ideia | 11 a 13 tufos redondos de barriga achatada, tamanhos diferentes, dois "escapando" do contorno | 4 massas escuras de miolo cobertas por ~18 cachos de 5 folhas largas sólidas, com vinco e borda ondulada | 3 ou 4 camadas empilhadas com aba saliente e reentrâncias em V entre os lobos | esferas fundidas |
| Tris por árvore (G / M) | 3.492 / 2.852 | 4.408 / 3.608 | 2.316 / 1.728 | 4.952 / 3.672 |
| Total nas 321 árvores (a, b → G; c → M) | 1.072.932 (−11%) | 1.354.968 (+12%) | 699.336 (−42%) | 1.207.992 |
| Primitivas no quadro, vista da margem, com LOD automático (medido) | 1.005.743 | 1.032.059 | 969.963 | 1.029.083 |
| Alpha | não | não | não | não |
| Pontilhado G24a2 | funciona (visto) | funciona (visto) | funciona (visto) | funciona |
| Custo estimado no celular | igual ao de hoje ou um pouco menor | igual ao de hoje no quadro; +12% de malha na memória | o mais barato (−6% do quadro nesta vista) | referência |

**Custo no celular.** As chamadas de desenho não mudam: são 3 MultiMesh com 2 materiais cada, e a medição deu 509 nas quatro versões. Também não há alpha, então não há sobreposição de pixels transparentes nem conflito com o descarte do pontilhado. O custo fica nos vértices, e o LOD automático da Godot corta a maior parte nas árvores do morro. Por isso, com A ou C o celular faz no máximo o trabalho de hoje, que já roda no iPhone de Thiago. Com B, a malha completa é 12% maior. Não medi em GPU real: o número acima é o contador de primitivas da Godot no Vulkan por software.

## Recomendação da rodada 1 (reprovada): A (tufos)
- É a opção que melhor responde à queixa. A copa vira um cacho de nuvens com volumes que se leem separados: cada tufo tem luz em cima e sombra na barriga. O contorno fica irregular e o tronco com galhos aparece nos vãos.
- Combina com o resto do mundo v2, que tem arbustos de tufos, telhas arredondadas e heróis "brinquedo". Funciona de dia e de noite.
- Custa 11% menos tris que a árvore atual.
- **C** é a alternativa barata e muito legível (−42%), mas puxa para o "bonsai/pinheiro de bolo". Ao lado das casas pastel fica mais estilizada que o resto. Pode servir como a árvore **coluna** (`tree_b`) junto com a A.
- **B** ficou a mais fraca: com a textura triplanar de folhinhas, as folhas grandes parecem papel recortado. Também é a mais cara.

## O que ficou de fora ou fraco
- `tree_b` (coluna de 7,5 m) não tem equivalente no estudo. Nas capturas da margem, ela foi trocada pela versão G, então o horizonte do morro muda.
- O "lado da rua" foi capturado no **caminho da margem**, não na rua calçada do cais. A rua é estreita e tem cordões de lanternas a 3–4 m de altura, e uma árvore ali atravessaria os cordões.
- Na captura do pontilhado, a câmera mostra o tronco e o pé da copa pontilhados. A copa inteira na frente da câmera não aparece.
- À noite as copas ficam escuras em todas as versões. Na margem, a captura da A saiu mais escura que as outras, com a mesma luz e o mesmo quadro. Não investiguei a causa; vale conferir antes da troca.

## Arquivos
- Fonte: `source_art/studies/g28/build_g28_trees.py`, `g28_trees.blend`, `g28_trees.glb`, `g28_trees.info.json`, `PROVENANCE.md`.
- Capturas: `source_art/studies/g28/capture_g28.gd`, saída em `captures/g28/` (fora do Git).
- Pranchas no Git:
  - `docs/proposals/g28/g28_prancha_comparativa.png`: trio de dia e de noite e margem, comparando atual, A, B e C;
  - `docs/proposals/g28/g28_prancha_lado_a_lado.png`: cada opção lado a lado com a atual, mais o pontilhado;
  - capturas soltas de 960×540 e a malha (`malha_solida.png`, `malha_aramado.png`).
