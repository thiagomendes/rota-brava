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
