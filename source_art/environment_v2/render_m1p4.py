"""RB-M1 M1-P4 · imagens da malha da versao de perto e de longe das celulas de casas (Workbench, cor de vertice + aramado).
Abre o world_v2.blend salvo pelo build. Saida fora do Git: captures/m1-p4/blender/.
Uso: bash tools/blender.sh --background source_art/environment_v2/world_v2.blend --python source_art/environment_v2/render_m1p4.py
"""
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
import render_world_v2 as RW  # noqa: E402

G = RW.G
RW.render_lod([
    ("c_0_n1", G(10.0, 7.0, -6.0), G(-1.0, 4.0, -20.0)),
    ("c_n2_0", G(-18.0, 7.0, 6.0), G(-31.0, 4.0, -1.0)),
], os.path.join(SCRIPT_DIR, "..", "..", "captures", "m1-p4", "blender"))
