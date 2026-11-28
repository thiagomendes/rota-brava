# G28 · Árvores: três opções de copa (estudo)

**Pedido de Thiago, no iPhone, em 2026-11-28:** as árvores parecem "um tronco com uma bola em cima".
**Status:** é só um estudo; nada mudou no jogo. A troca no mundo acontece depois que Thiago escolher.
**Autor:** `art3d`. **Branch:** `feature/rb-r1-g28-arvores-estudo`.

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

## Recomendação: **A (tufos)**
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
