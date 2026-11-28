"""RB-R1 G30: auditoria de interpenetracao das maos nos gestos de fala, na malha deformada (Blender).

Para cada clipe G30 no quadro principal (hero_gestures_g30.MAIN_T) e, como medida extra, em todos os quadros:
  - triangulos da mao (vertices com peso dominante em hand.R/hand.L) x triangulos da cabeca, capacete, oculos, cabelo e
    pescoco (peso dominante em head/neck): pares que se cruzam (BVHTree.overlap, teste triangulo a triangulo) e a menor
    distancia de um vertice da mao a essa superficie;
  - mao x tronco (chest/spine/hips) e antebraco x cabeca, do mesmo jeito.
Aprovado: 0 pares mao x cabeca, mao x tronco e antebraco x cabeca no quadro principal E em todos os quadros (com
--all-frames). Rodada 3 do G30: o look_far virou "apontar longe" e o antebraco nao passa mais pela orelha.

Uso (le o .blend versionado; nao grava nada):
  bash tools/blender.sh --background source_art/characters/rastro_v2/rastro_v2.blend \
      --python source_art/scripts/g30_check.py -- [--json saida.json] [--all-frames]
Codigo de saida 1 se algum clipe reprovar no quadro principal.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import hero_gestures_g30 as g30

SETS = {"mao": ("hand.R", "hand.L"), "antebraco": ("forearm.R", "forearm.L"), "cabeca": ("head", "neck"),
        "tronco": ("chest", "spine", "hips")}
PAIRS = (("mao", "cabeca"), ("mao", "tronco"), ("antebraco", "cabeca"))
FPS = 30


def _meshes(rig):
    return [o for o in bpy.data.objects if o.type == "MESH" and "rbgroup" in o and o.find_armature() == rig
            and not o.hide_render and o.get("rbgroup") != "acc_lifevest"]


def classify(rig):
    """Osso dominante de cada vertice (por objeto), no .blend em repouso."""
    out = {}
    for o in _meshes(rig):
        gi = {g.index: g.name for g in o.vertex_groups}
        dom = []
        for v in o.data.vertices:
            best, bw = None, 0.0
            for g in v.groups:
                n = gi.get(g.group)
                if n is not None and g.weight > bw:
                    best, bw = n, g.weight
            dom.append(best)
        out[o.name] = dom
    return out


def audit(rig, dom):
    """Mede a pose atual (depsgraph avaliado)."""
    dg = bpy.context.evaluated_depsgraph_get()
    verts = {k: [] for k in SETS}
    tris = {k: [] for k in SETS}
    owner = {k: [] for k in SETS}
    for o in _meshes(rig):
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        d = dom[o.name]
        assert len(me.vertices) == len(d), (o.name, len(me.vertices), len(d))
        mw = o.matrix_world
        co = [mw @ v.co for v in me.vertices]
        for k, bones in SETS.items():
            base = len(verts[k])
            idx = {}
            for p in me.polygons:
                vs = list(p.vertices)
                if all(d[i] in bones for i in vs):
                    for i in vs:
                        if i not in idx:
                            idx[i] = base + len(idx)
                    loc = [idx[i] for i in vs]
                    for j in range(1, len(loc) - 1):
                        tris[k].append((loc[0], loc[j], loc[j + 1]))
                        owner[k].append(o.get("rbgroup"))
            inv = sorted(idx.items(), key=lambda kv: kv[1])
            verts[k].extend(co[i].copy() for i, _ in inv)
        ev.to_mesh_clear()
    bvh = {k: BVHTree.FromPolygons(verts[k], tris[k], all_triangles=True) for k in SETS if tris[k]}
    rep = {}
    for a, b in PAIRS:
        if a not in bvh or b not in bvh:
            rep[a + "_x_" + b] = {"pares": None}
            continue
        pairs = bvh[a].overlap(bvh[b])
        dmin = 9.0
        for p in verts[a]:
            h = bvh[b].find_nearest(p)
            if h[0] is not None and h[3] < dmin:
                dmin = h[3]
        rep[a + "_x_" + b] = {"pares": len(pairs), "dist_min_mm": round(dmin * 1000, 1)}
        if pairs:
            grp = {}
            for _, j in pairs:
                grp[owner[b][j]] = grp.get(owner[b][j], 0) + 1
            zs = [verts[a][tris[a][i][0]].z for i, _ in pairs]
            rep[a + "_x_" + b]["onde"] = {"grupos": grp, "z_m": [round(min(zs), 3), round(max(zs), 3)]}
    return rep


def _use_clip(rig, name):
    owners = [rig] + [o.data.shape_keys for o in _meshes(rig) if o.data.shape_keys is not None]
    for ow in owners:
        ad = ow.animation_data
        if ad is None:
            continue
        for tr in ad.nla_tracks:
            tr.mute = True
        ad.action = None
    rig.animation_data.action = bpy.data.actions[name]
    for o in _meshes(rig):
        sk = o.data.shape_keys
        if sk is None or sk.animation_data is None:
            continue
        for suf in ("_key", "_gear", "_hand"):
            a = bpy.data.actions.get(name + suf)
            if a is not None and any(fc.data_path.startswith("key_blocks") and
                                     fc.data_path.split('"')[1] in sk.key_blocks for fc in a.fcurves):
                # cada Action de forma pertence a um objeto (rosto ou luvas): usa a que tem as chaves deste
                names = {fc.data_path.split('"')[1] for fc in a.fcurves}
                if names <= set(sk.key_blocks.keys()):
                    sk.animation_data.action = a


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_json = argv[argv.index("--json") + 1] if "--json" in argv else None
    all_frames = "--all-frames" in argv
    rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    dom = classify(rig)
    sc = bpy.context.scene
    result = {"heroi": rig.name, "clipes": {}, "aprovado": True}
    # referencia: quadro 0 do idle (o que ja se toca no repouso nao e culpa do gesto)
    _use_clip(rig, "idle")
    sc.frame_set(0)
    result["idle_quadro_0"] = audit(rig, dom)
    for name in g30.NAMES:
        if name not in bpy.data.actions:
            result["clipes"][name] = {"ausente": True}
            result["aprovado"] = False
            continue
        _use_clip(rig, name)
        fr = int(round(g30.MAIN_T[name] * FPS))
        sc.frame_set(fr)
        main_rep = audit(rig, dom)
        ok = all(main_rep[a + "_x_" + b]["pares"] == 0 for a, b in PAIRS)
        entry = {"quadro_principal": fr, "t_s": g30.MAIN_T[name], "medida": main_rep, "aprovado": ok}
        if all_frames:
            n = int(round(g30.DUR[name] * FPS))
            worst = {}
            for f in range(n + 1):
                sc.frame_set(f)
                r = audit(rig, dom)
                for k, v in r.items():
                    w = worst.setdefault(k, {"pares_max": 0, "quadro": None, "dist_min_mm": 9e9})
                    if v["pares"] is not None and v["pares"] > w["pares_max"]:
                        w["pares_max"], w["quadro"] = v["pares"], f
                    if v.get("dist_min_mm", 9e9) < w["dist_min_mm"]:
                        w["dist_min_mm"] = v["dist_min_mm"]
            entry["todos_os_quadros"] = worst
            ok = ok and all(v["pares_max"] == 0 for v in worst.values())
            entry["aprovado"] = ok
        result["clipes"][name] = entry
        result["aprovado"] = result["aprovado"] and ok
        print("G30_CHECK", rig.name, name, "quadro", fr, json.dumps(main_rep), "OK" if ok else "REPROVADO")
    print("G30_RESULT", json.dumps(result))
    if out_json:
        with open(out_json, "w", encoding="utf-8") as f:
            json.dump(result, f, indent=2, ensure_ascii=False)
    return result


if __name__ == "__main__":
    res = main()
    if not res["aprovado"]:
        sys.exit(1)
