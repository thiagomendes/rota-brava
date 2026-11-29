# Procedência do Mundo v2 (RB-R1 W1, vitrine "vila e cais v2") — PROVISÓRIO

Agente: `art3d`. Tudo abaixo é **provisório** até Thiago aprovar. Não substitui o porto do jogo: só a vitrine
`game/lookdev/world_v2/world_v2.tscn` usa estes arquivos. Manifesto: entradas `world_v2_static`, `world_v2_kit`,
`world_v2_boat` e `world_v2_textures` em `source_art/manifest.json` (sha256, triângulos, materiais, origem), escritas pelo próprio build.

## Originalidade
- **Geometria 100% por script** (`bmesh` do Blender e fórmulas próprias): caixas chanfradas, tornos, prismas, tubos,
  esferas deformadas por somas de senos, grades de terreno por função de altura. Nenhum modelo, malha, kit, textura, foto,
  HDRI, scan ou biblioteca de terceiros foi baixado, importado ou usado como base. Sem modelo de imagem.
- **Texturas 100% procedurais** (`wv2_textures.py`, numpy): ruído de valor ladrilhável, células de Voronoi e formas
  analíticas (tábuas, blocos de pedra, paralelepípedos, telha capa, listras de lona, folhas em gota, cascas, corda, rede).
- O mapa parte do layout do projeto (`game/episodes/ep01/world/harbor_layout.json`, `LAYOUT_PROPOSTO.md`) e da paleta da
  `docs/style-bible.md`. Reaproveitados do projeto, sem mudança: `art/sky.gdshader`, `art/water.gdshader`
  (`WaterSurface`, com cores ajustadas só na vitrine), barco `boat_v2` e o trio v2 (`game/lookdev/*_v2_model.tscn`).

## Fontes
| Arquivo | Papel |
|---|---|
| `build_world_v2.py` | ponto de entrada: mapa, cais, cais de pedra, ruas, praça, casas, margem, terreno, dispersão, vistas, percurso, exportação, manifesto |
| `wv2lib.py` | acumulador de malha (Godot -> Blender), primitivas, UV em metros (`box`/`world`/`cyl`/`slope`), cor de vértice |
| `wv2_houses.py` | gerador de casas (fachada com vãos reais, molduras, venezianas, floreiras, sacada, loja com toldo e placa, cunhais, cornijas, telhado com fiadas de telha modeladas, oitões, chaminés) |
| `wv2_kit.py` | kit instanciado (caixotes, barris, rede, boias, cordas, vasos, floreiras, bancos, postes com lanterna, carrinho, placas, café, guarda-sol, barracas, árvores, arbustos, grama, flores, juncos, rochas, botes) |
| `build_boat_wv2.py` | barco do porto v2 (W4): casco em seções (mesma função de casco do `build_boat_v2.py` do RB-04, reescrita com o acabamento novo), cabine com janelas de verdade e interior, convés em tábuas, console e volante, motor, âncora, defensas, cordas; mesmos pontos de encaixe do `boat_v2` |
| `wv2_textures.py` | 18 texturas ladrilháveis (cor JPEG + dados PNG) e os `.import` com mipmaps |
| `render_world_v2.py` | imagens da malha (Workbench, cor de vértice + aramado) em `captures/mundo_v2/blender/` (fora do Git) |
| `wv3_world.py` | E3 (Ep01 v3): farol com patamares/galeria e sala da lanterna, chafariz em 3 degraus + canaleta + grade, anexo do galpão da margem + 2 degraus + galho baixo, placas de fruta, amarra vazia; peças soltas (`wv3_props.glb`) e decalques |
| `wv3_collision.py` | E3: colisão, limites (beira d'água + mapa) e marcadores M0–M8 → `game/worlds/village_v3/village_collision.tscn` e `village_world.tscn` (gerados) |
| `wv3_glb.py` | E3 (peso): compacta o GLB exportado sem extensão (cor de vértice 8 bits, índices 16 bits quando cabem) |
| `wv2_tree_e.py` | G28b: árvore de galhos (3 níveis) com placas de folhagem recortadas; variantes G, M e coluna (`tree_a`/`tree_c`/`tree_b`), ordem da placa no alpha da cor de vértice para a densidade por nível |
| `wv2_leafcard.py` | G28b: textura de raminho de folhas desenhada por script (Pillow) → `game/assets/textures/environment_v2/leafcard_albedo.png`; original, sem imagem externa nem modelo de imagem |
| `world_v2.blend` | fonte salva pelo build (cenário + kit em fila) |

Saídas: `game/assets/models/environment_v2/wv2_static.glb`, `wv2_kit.glb`, `wv2_boat.glb`; `game/assets/textures/environment_v2/*`;
`game/lookdev/world_v2/world_v2_layout.json`; `source_art/environment_v2/world_v2.info.json`.

## Reproduzir
```bash
bash tools/blender.sh --background --factory-startup --python source_art/environment_v2/build_world_v2.py            # tudo
bash tools/blender.sh --background --factory-startup --python source_art/environment_v2/build_world_v2.py -- --no-tex  # sem refazer texturas
bash tools/blender.sh --background --factory-startup --python source_art/environment_v2/build_world_v2.py -- --renders # + imagens da malha
bash tools/godot.sh --headless --path game --import
```
Sementes fixas (`random.seed` e `random.Random(n)` por peça; `numpy.random.default_rng` por textura): duas execuções
seguidas dão GLB com o mesmo sha256 (conferido em 2026-11-25).

## Convenções
- Metros, +Y cima, mesmo referencial do `Ep01Layout` (água em y = −0,4; topo do cais em y = 0). Peças modeladas em
  coordenadas da Godot e convertidas para o Blender (x, −z, y); o glTF devolve as mesmas medidas.
- Materiais `wv2_*` (nome no GLB); a Godot troca cada um por um `ShaderMaterial` de `game/lookdev/world_v2/wv2_materials.gd`.
- Cor de vértice linear (COLOR_0) = tinta da peça; a máscara B da textura de dados decide onde ela tinge.
- A vitrine não tem colisão; o mundo jogável (E3) tem, em `game/worlds/village_v3/` (abaixo). LOD automático da Godot na importação + simplificação por objeto no build (E3).

## Barco v2 (W4) — pontos de encaixe
Pivô no eixo longitudinal a 40% da popa; popa z = +2,0, proa z = −3,0, boca 2,2 m; convés y = 0,40; banco com topo
y = 0,5 em z = 0,6; empties `DeckPoint`, `BenchMark`, `WheelPoint` (0; 1,12; −0,37), `HornPoint`, `PivotMark` iguais aos do
`boat_v2.glb`, mais `RopeBow`, `RopeSternL`, `RopeSternR` (pontos de corda); marca da pata é o objeto `PawMark`
(material `wv2_paw`). Para trocar no jogo falta só a cena com colisão (`StaticBody3D`) e a luz de proa, como em
`game/actors/environment/boat_v2.tscn` (não feito: fora de `game/lookdev/`).

## Provisório / limites conhecidos
- Interiores rasos (0,65 m) atrás de cada janela: paredes, teto, piso de madeira, cortinas, quadro, vaso; ~22% acesos
  (parede do fundo emissiva, forte à noite). Lojas com prateleiras e mercadoria do tipo da loja.
- Grama em tufos de lâminas (MultiMesh) + textura; sem grama em cartão alfa.
- Farol com 3 patamares + galeria desde a E3 (abaixo).

## E3 · Ep01 v3 (RB-R1, art3d, 2026-11-25) — PROVISÓRIO
Mesmas regras de originalidade: tudo por script (`wv3_world.py`, `wv3_collision.py`), decalques por numpy. Um só build
(`build_world_v2.py`) gera o cenário, as peças soltas, os decalques, a colisão, os marcadores e o manifesto.

**Peso (D18, sem Git LFS), medido:**
| Arquivo | Antes | Depois |
|---|---|---|
| `wv2_static.glb` | 13.902.076 B, 273.880 tris | 10.579.376 B, 206.126 tris (com o farol novo e o chafariz novo) |
| `wv2_kit.glb` | 2.019.144 B | 1.741.376 B |
| `wv2_boat.glb` | 657.212 B | 539.792 B |
| texturas `environment_v2/` (36 arquivos) | 18.669.736 B | 7.534.427 B (+ 4 decalques, 67.285 B) |
| `world_v2.blend` | 6.145.684 B | ~5,2 MB |
Como: PNG de dados com filtro adaptativo por linha (sem perda); dados de `plaster`, `stone`, `grass`, `dirt`, `leaf` em meia
resolução (cor continua cheia; cais e calçamento com dados cheios); `MB.lod` por objeto (`wv2_back` 2: sem chanfro ≤ 2 cm e
metade dos lados; rua e praça 1: chanfro em 1 segmento); micro-simplificação em todo o build (chanfro ≤ 1,2 cm em peça ≤ 5 cm
some; esfera ≤ 4,5 cm com 1 subdivisão a menos); cor de vértice em 8 bits no GLB (`wv3_glb.py`). Comparação na mesma tomada:
`captures/e3/peso_antes_depois_{dock,street,plaza,bank}.png` (+ `_detalhe`). JPEG de cor sem mudança.

**Mundo jogável:** `game/worlds/village_v3/village_world.tscn` (script `village_world.gd`: visual da vitrine sem câmera nem
teclas; `set_night`, `set_festival`, `set_beam`, `lantern`, `marker()`, `markers_for()`), `village_collision.tscn`
(Ground, Structures, Props, WaterLimits, MapBounds; camada 1, máscara 0), 54 marcadores M0–M8.
**Barco v2 jogável:** `game/worlds/village_v3/boat_wv2.tscn` (casco + cabine em caixa, `BowLight`, `CabinLight`; nós de encaixe do GLB).
**Peças soltas** (`wv3_props.glb`, origem no pivô): `wv3_lantern` (+ `wv3_lantern_beam`), `wv3_dinghy`, `wv3_buoy_a/b`,
`wv3_festa_boat_1..4` (ícones estrela, lua, peixe, flor), `wv3_festa_lanterns`, `wv3_lens`.
**Decalques:** `decal_paw`, `decal_paw_wet`, `decal_feather`, `decal_scale` (+ cenas em `game/worlds/village_v3/decals/`).
**Materiais novos:** `wv2_paper` (lanterna de papel, `wv2_paper.gdshader`, acende na festa) e `wv2_beam` (`wv2_beam.gdshader`).

Limites conhecidos: `wv2_boat.glb` não é bit a bit reprodutível (mesmo tamanho, sha muda; já era assim antes da E3); demais
saídas conferidas iguais em 2 execuções seguidas. Colisão do terreno em mapa de altura de 1 m (o visual usa 0,5 m).

## E3b · ajustes para a E4 (RB-R1, art3d, 2026-11-25) — PROVISORIO
Mesmas regras de originalidade (tudo por script). Mudancas, todas no mesmo build (`build_world_v2.py -- --no-tex`):
- **Passagem praca -> rua do mercado (~(-15; -14)):** os 3 caixotes do Pico (M5) recuaram 1,55 m para o norte, encostados no
  lado leste do toldo (`W3.PICO_CRATES`); entre eles e a beira d'agua ficam ~2,0 m livres (antes ~0,4 m). Subida do M5 mantida
  (caixote 0,6 -> toldo 1,6 -> telhado 2,92; do marcador `M5_Crates` ao `M5_Awning` agora 1,57 m, antes 2,4 m).
- **Subida do promontorio (~(20; -16)):** (a) `head_h` nasce 2 cm abaixo da rua em x = 20 e sobe no maximo 0,55 m/m: antes o
  retalho do promontorio comecava solto ate 0,55 m acima do calcamento (chapa no ar escondida pelo cafe e degrau que travava o
  heroi); muda o terreno visual (`wv2_static.glb`) e a colisao do mesmo jeito; o muro baixo da escadaria do beco (x 22,3) agora
  aparece ~0,5 m acima da grama. (b) pedras do promontorio saem do corredor `W3.HEAD_PATH` (+ ramal ate a lente), empurradas
  para o lado (meia largura 1,3 m + raio da pedra); a mesma ordem de sorteio mantem o resto da dispersao. Medido no layout:
  `rock_b` 43 -> 41 (3 empurradas, 2 sairam porque o lugar empurrado caia na rua ou na casa do faroleiro, 4 desceram com o
  terreno novo perto de x 20-22); fora do promontorio so mudou a altura de 6 tufos de grama/flor no mesmo trecho.
- **Rampas de acesso (colisao, invisiveis):** corpo `AccessRamps` na camada 5 (valor 16), fora da mascara do heroi, desligado
  por padrao: `Ramp_LighthouseStep` (terreno -> embasamento do farol, 1,2 m de largura) e `Ramp_FountainEast` (rua -> borda da
  bacia 0,50, 1,0 m). `VillageWorld.set_access_ramps(true)` liga (camada 1 tambem). Metadata em cada forma: `mission`, `covers`,
  `to_marker`.
- **Pesos:** `wv2_kit.glb`, `wv3_props.glb` e `wv2_boat.glb` sem mudanca (o barco foi restaurado do Git: o build nao o refaz bit a
  bit); `wv2_static.glb` regravado (mesmo numero de triangulos, so o terreno do promontorio muda).
- **Ferramentas de prova:** `tools/probe_walkmap.gd` (mapa de caminhabilidade da colisao) e `tools/probe_profile.gd` (perfil de
  altura e degraus ao longo de uma linha). Capturas em `captures/e3b/` (fora do Git).

## G6 · objetos que se atravessavam ou flutuavam (RB-R1, art3d, 2026-11-26) — PROVISORIO
- **Achados por** `bash tools/prop-overlap.sh` (criterios em `game/tests/prop_overlap.gd`; guarda em
  `game/tests/test_prop_overlap.gd`). Geometria continua 100% procedural, sem nada de terceiros.
- **Kit (`wv2_kit.py`):** carrinho com pe de apoio sob o fundo e calcos do eixo ao fundo (o fundo flutuava 0,2 m), sem as 5
  frutas soltas no ar (o fundo recebe os caixotes do M4); covo so com a metade de cima da rede (a de baixo descia 0,18 m pelo
  cais); guarda-sol com mastro ate a lona; encosto do conjunto do cafe e do banco encostados nos montantes; flores do canteiro
  e boias do monte de rede pousadas.
- **Disposicao (`build_world_v2.py`, `g6_fixes()` depois de toda a dispersao, por tipo e indice, sem mudar sorteios nem
  indices):** covos empilhados para o chao, sacos, caixotes, barris, vasos e canteiro fora de degraus de porta, meio-fio e uns
  dos outros, pilha junto ao carrinho do M4 25 cm para oeste, pedras fora de tronco/poste/barril e para dentro do barranco,
  duas arvores do promontorio fora das pedras, vaso sem chao para o chao, guarda-sois afastados, moitas 5 cm mais baixas.
- **Pesos:** `wv2_kit.glb` regravado; `wv2_static.glb`, `wv3_props.glb` sem mudanca; `wv2_boat.glb` e `village_world.tscn`
  restaurados do Git (o build nao os refaz bit a bit). `village_collision.tscn` regravada (caixas dos kits movidos).

## G18 · varal do M2 (RB-R1, art3d, 2026-11-27) — PROVISORIO
- **Varal (`build_bank`):** a corda (mesma polilinha de 13 pontos, flecha 0,25 m) fica com 4 panos fixos so nas pontas
  (t 0,12 / 0,235 / 0,765 / 0,885); o pano azul do meio saiu para abrir as 3 vagas do M2 (t 0,385 / 0,5 / 0,615,
  `CLOTHESLINE_SLOTS`). Cada pano pendura com a borda de cima na corda e inclinado como ela, com 2 prendedores sobre a corda
  (antes: borda reta numa corda curva e 1 prendedor deslocado 0,15 m em x, ate 6 cm fora da corda).
- **Contrato com o jogo:** o marcador `M2_Clothesline` leva `metadata/rope` (a polilinha, metros) e `metadata/rope_slots`
  (as 3 vagas); `Ep01V3Land.line_slot()` pendura as roupas ali. Escrito por `wv3_collision.write_scenes`.
- **Pesos:** `wv2_static.glb` regravado (+24 tris); o `random` global volta ao estado que os panos antigos deixavam (refeitos
  numa malha descartada), entao kit, props e o resto do mundo saem iguais. `wv2_boat.glb` restaurado do Git (o build muda
  so a ordem de 72 bytes de indices de uma primitiva). `village_world.tscn`: so as 2 linhas de metadado entraram na versao
  do Git (o gerador reescreve 3 transformacoes com -0 / 6e-17 em vez de -4e-08).

## M1-P4 · cenario fixo em pedacos com versao de longe (RB-M1, art3d, 2026-11-29) — PROVISORIO
- **Por que:** o `wv2_static.glb` era feito de 8 malhas enormes; no Redmi Pad 2 (nivel `minimo`) quase todo o cenario era
  desenhado em todo quadro, e nem o corte por frustum nem o `far` da camera tiravam nada.
- **Pedacos (`wv3_chunks.py`, forma da r2):** as MESMAS faces, sem mudar nenhuma, redistribuidas em celulas de cenario de
  20 m (`c_<i>_<j>`; cada primitiva pelo centro da sua caixa, terreno fino da margem e do promontorio por face), grupos de
  casas de 10 m (`h_<i>_<j>`, casas inteiras pela caixa da casa) e um objeto de terreno grosso (`t_<i>_<j>`).
  As normais sao as do objeto cheio de antes (WeightedNormal avaliado e gravado como normal propria): sem costura.
  Prova: `python3 source_art/environment_v2/wv3_chunks_check.py <glb antigo> <glb novo>` compara o multiconjunto de
  triangulos (posicao, UV, cor, material e normal) do antigo com os pedacos de perto: 0 faltando, 0 sobrando, maior
  diferenca de normal 0,04 grau.
- **Versao de longe (`h_<i>_<j>_far`, uma por grupo de casas):** `wv2_houses.build_house_far` refaz cada casa a partir do
  registro da casa de perto (mesmas medidas, cores, vaos e janelas acesas, sem tocar no sorteio): caixa de paredes com a
  fachada chapada, vaos em placa (comodo escuro ou interior aceso, opacos) com moldura, venezianas em placa, porta, vitrine
  com toldo em uma placa, sacada em laje, floreira em faixa, telhado em duas aguas LISAS com a textura de telha (as fiadas de
  telha modeladas uma a uma saem), cumeeira de 6 lados, oitoes e chamines em caixa. Geometria 100% por script, como o resto.
- **Na Godot:** `VillageWorld.apply_static_lod(on)` (gancho `Quality.static_lod_enabled()`: so o `minimo`, ou o override
  `lod_static`). Ligado, a casa media aparece de perto e a de longe a partir do inicio do grupo (ver r2 abaixo; margem
  2 m, sem fade), com a de longe como `visibility_parent` da media (HLOD). Desligado (alto, medio, baixo), media e longe ficam
  ocultas e a de perto desenha exatamente as faces de antes. `wv2_static.glb.import` com `generate_lods=false`: o LOD automatico da Godot
  escolhe o nivel por objeto; com 8 malhas enormes ele so simplificava uma malha inteira quando a camera ficava fora da caixa
  dela, e com os pedacos passaria a simplificar celula por celula, outra escolha. Sem ele, o `alto` desenha sempre a malha
  cheia (nunca menos detalhe que antes); o `minimo` usa a versao de longe feita a mao.
- **Colisao, marcadores, kit, pecas soltas:** sem mudanca (`village_collision.tscn`, `wv2_kit.glb`, `wv3_props.glb` iguais
  bit a bit). `wv2_boat.glb` e o ruido de float do `village_world.tscn` restaurados do Git, como antes.
- **Manifesto:** a entrada do mundo e trocada no lugar (antes ia para o fim e embaralhava o diff).
- **M1-P4r2 (revisao):** a Godot mede o alcance ate o CENTRO da caixa do objeto, e com celulas de ate 52 m a de longe
  ligava com casa a 10 m da camera. Agora:
  - as casas saem das celulas de 20 m para grupos de 10 m (`h_<i>_<j>`), cada um com a propria versao de longe;
  - o inicio de cada de longe e `STATIC_LOD_HOUSE_M` (18 m) + a maior distancia do centro dela a um canto da caixa da
    de perto + a margem. Com a de longe ativa, nenhuma casa fica a menos de 18 m da camera (varredura em
    `game/tests/test_static_lod.gd`);
  - no `minimo` as casas de perto sao a versao MEDIA (`h_<i>_<j>_mid`): a mesma casa refeita com `MB.lod` 2 (sem
    chanfro ate 2 cm, cilindros e tornos com metade dos lados) e sem as primitivas menores que 12 cm (flores,
    macanetas, mercadoria miuda). O sorteio e o mesmo da de perto (o `random` global volta ao estado de antes), entao
    o resto do mundo sai igual. Com 22 m em vez de 18, a vila 1 do probe fica em ~173 mil prims (acima da meta);
  - o cenario fica em 7 celulas (as com menos de 3.000 triangulos entram na vizinha) e o terreno grosso num objeto so,
    para os draws nao passarem de +30%;
  - todos os pedacos do `Static` entram no grupo `rb_keep_visible`: o `Quality.cullable` nunca os corta.
  - Peso: `wv2_static.glb` 17,5 MB (as casas medias somam 87 mil triangulos).
