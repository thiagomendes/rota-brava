"""RB-R1 G30: estudo rapido dos gestos (nao grava .blend nem GLB). Abre o .blend versionado de um heroi v2, regrava em
memoria so o idle e os 5 gestos com o codigo atual, roda a auditoria (g30_check.audit) no quadro principal e, com
--render, faz um render de estudo (Cycles, poucas amostras) de frente e 3/4 de cada gesto. PROVISORIO.

Uso: bash tools/blender.sh --background --factory-startup --python source_art/scripts/g30_dev.py -- <heroi> <saida> [--render]
"""
import importlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
args = sys.argv[sys.argv.index("--") + 1:]
HERO, OUT = args[0], os.path.abspath(args[1])
DO_RENDER = "--render" in args
HDIR = os.path.join(REPO, "source_art", "characters", HERO + "_v2")
for p in (HDIR, HERE, os.path.join(REPO, "source_art", "characters", "rastro_v2")):
    if p not in sys.path:
        sys.path.insert(0, p)

import bpy

import g19_rebuild
import g30_check
import hero_gestures_g30 as g30

PFX = {"rastro": "rv2", "pico": "pv2", "leme": "lv2"}[HERO]
anim = importlib.import_module(PFX + "_anim")
body = importlib.import_module(PFX + "_body")
blend = os.path.join(HDIR, HERO + "_v2.blend")
b, rig, groups = g19_rebuild.reopen(blend, body.build)
bpy.context.scene.render.fps = 30
names = list(g30.NAMES) + ["idle"]
if HERO == "leme":
    bl = importlib.import_module("build_leme_v2")
    rep = anim.author(rig, groups["face"], b.F, names=names, hand_ob=groups["gear"], sole=bl.sole_points(groups["gear"]))
else:
    rep = anim.author(rig, groups["face"], b.F, names=names, gear_ob=groups["gear"])
print("G30_PARAMS", json.dumps(rep["g30"]["parametros"]))
os.makedirs(OUT, exist_ok=True)
dom = g30_check.classify(rig)
sc = bpy.context.scene
res = {}
for name in g30.NAMES:
    g30_check._use_clip(rig, name)
    sc.frame_set(int(round(g30.MAIN_T[name] * 30)))
    res[name] = g30_check.audit(rig, dom)
    print("G30_DEV", HERO, name, json.dumps(res[name]))
with open(os.path.join(OUT, HERO + "_audit.json"), "w") as f:
    json.dump({"parametros": rep["g30"]["parametros"], "audit": res}, f, indent=2)

if DO_RENDER:
    import rv2_render as RR
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith("Acc_"):
            o.hide_render = True
    RR.scene_lights(sc)
    cam = RR.camera(sc, (0, 0, 0.62), 3.0, 6, 0, 70)
    RR.cycles(sc, 360, 460, int(os.environ.get("G30_SAMPLES", "10")))
    sc.render.film_transparent = False
    rows = []
    for name in g30.NAMES:
        g30_check._use_clip(rig, name)
        sc.frame_set(int(round(g30.MAIN_T[name] * 30)))
        row = []
        for vn, az in (("frente", 0.0), ("tres_quartos", -38.0), ("lado", -90.0)):
            RR.place(cam, (0, 0.02, 0.66), 2.7, 6.0, az)
            row.append(RR.render(sc, os.path.join(OUT, "%s_%s_%s.png" % (HERO, name, vn))))
        rows.append(row)
    RR.compose(rows, os.path.join(OUT, HERO + "_prancha.png"))
    print("PRANCHA", os.path.join(OUT, HERO + "_prancha.png"))
