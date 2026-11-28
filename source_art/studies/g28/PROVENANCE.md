# G28 · estudo de árvores · proveniência

**Status:** ESTUDO (provisório). Não entra no jogo; nada em `game/` foi alterado. Thiago escolhe a opção antes da troca.
**Agente:** `art3d` · **Data:** 2026-11-28 · **Ticket:** `specs/features/RB-R1.md`, item G28.

| Arquivo | O que é | Como reproduzir |
|---|---|---|
| `build_g28_trees.py` | gera as 6 árvores (A, B, C × G, M) | `bash tools/blender.sh --background --factory-startup --python source_art/studies/g28/build_g28_trees.py` |
| `g28_trees.blend` | fonte Blender 4.5.16 com as 6 árvores lado a lado | sai do script acima |
| `g28_trees.glb` | glTF binário, +Y para cima, metros, cor de vértice, cada árvore com origem no pé do tronco | sai do script acima |
| `g28_trees.info.json` | tris por árvore e por material, medidas, sha256 do GLB e do .blend | sai do script acima |
| `capture_g28.gd` | capturas na vila v3 real com a câmera do jogo | `xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan --resolution 1600x900 --script res://../source_art/studies/g28/capture_g28.gd -- --out=$PWD/captures/g28` |

**Originalidade.** Toda a geometria é gerada por fórmula neste script e em `source_art/environment_v2/wv2lib.py` (bmesh do Blender: icosferas deformadas por somas de senos, tubos, superfícies de revolução, folhas montadas vértice a vértice). Não há modelo, malha, textura, foto, HDRI ou kit de terceiros. As texturas que aparecem nas capturas são as procedurais do mundo v2 (`wv2_leaf`, `wv2_bark`), aplicadas pela biblioteca `WV2Materials` pelo nome do material; o GLB não embute imagem.

**Materiais e cores.** Só `wv2_leaf` e `wv2_bark`, opacos e sem alpha. Folha #5DAE40 no tamanho G e #7CC24A no M (as mesmas de `tree_a` e `tree_c`), casca #8A6040 e raízes #7A5636. A sombra interna da copa (oclusão por amostragem em volumes) e o degradê de baixo para cima ficam assados na cor de vértice.

## Rodada 2 · galhos com folhas (D, E, F)

| Arquivo | O que é | Como reproduzir |
|---|---|---|
| `build_g28_galhos.py` | esqueleto de 3 níveis de galhos + folhagem D (folhas soltas), E (cartões), F (híbrido) e o LOD `far_G`/`far_M` | `bash tools/blender.sh --background --factory-startup --python source_art/studies/g28/build_g28_galhos.py` |
| `g28_galhos.blend`, `g28_galhos.glb`, `g28_galhos.info.json` | fonte, GLB (metros, +Y para cima, cor de vértice, UV só nos cartões) e números | saem do script acima |
| `make_leafcard.py` → `g28_leafcard.png` | textura do cartão (raminho com folhas, 512×512 RGBA), desenhada por fórmula com Pillow | `python3 source_art/studies/g28/make_leafcard.py` |
| `g28_leafcard.gdshader` | shader do cartão: alpha scissor, sem cull, tingido pela cor de vértice, vento e luz atravessando iguais aos do `wv2_leaf` | carregado em tempo de execução por `capture_g28_r2.gd` |
| `capture_g28_r2.gd`, `make_boards_r2.py` | capturas na vila v3 com a câmera do jogo e pranchas | `xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan --resolution 1600x900 --script res://../source_art/studies/g28/capture_g28_r2.gd -- --out=$PWD/captures/g28` e depois `python3 source_art/studies/g28/make_boards_r2.py captures/g28 docs/proposals/g28` |

**Originalidade.** A geometria e a textura são 100% feitas por script: bmesh e fórmulas no Blender, polígonos de folha com nervuras desenhados por Pillow. Não há imagem baixada nem gerada por modelo. O alpha do cartão é só recorte (scissor), nunca mistura.
