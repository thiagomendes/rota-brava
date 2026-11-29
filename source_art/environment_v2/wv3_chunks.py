"""Rota Brava · RB-M1 M1-P4 · cenario fixo em PEDACOS com versao de LONGE (LOD). PROVISORIO ate aprovacao de Thiago.

Antes, o wv2_static.glb tinha 8 malhas enormes (cais, cais de pedra, rua, praca, segunda fileira, farol, margem,
terreno): bastava um canto perto da camera para a malha inteira ser desenhada, e nem o corte por frustum nem o `far`
da camera tiravam nada. Aqui as mesmas faces sao redistribuidas, SEM MUDAR NENHUMA, em pedacos:
  - `c_<i>_<j>`      celula de CELL m (XZ) com o cenario que nao e casa nem terreno grosso: cada primitiva (caixa,
                     torno, tubo...) pelo centro da sua caixa (nunca cortada) e o terreno fino (margem, ponta do farol)
                     por FACE; sem versao de longe;
  - `h_<i>_<j>`      grupo de casas de HOUSE_CELL m (pelo centro da caixa da casa; casas inteiras);
  - `h_<i>_<j>_mid`  versao MEDIA do grupo (so no minimo, de perto): as mesmas casas com MB.lod 2 e sem as primitivas
                     menores que MID_TINY m;
  - `h_<i>_<j>_far`  versao de LONGE do grupo (wv2_houses.build_house_far: telhado liso com textura de telha, fachada
                     chapada);
  - `t_<i>_<j>`      terreno grosso (morros, fundo do porto), por face, em celulas de TERRAIN_CELL m.
As normais de cada face sao as da malha inteira (modificador WeightedNormal avaliado no objeto cheio e gravadas como
normais proprias no pedaco): o corte no terreno nao deixa costura de sombreado. A Godot liga a versao de longe so no
nivel `minimo` (game/worlds/village_v3/village_world.gd, apply_static_lod).
"""
import math

import bpy

CELL = 20.0
ORIGIN = (-10.0, -10.0)   # celulas em x, z = -10 + 20 k: as fileiras de casas (z -30..-10) ficam numa so linha de celulas
TERRAIN_CELL = 400.0   # r2: um objeto so de terreno grosso (morros ao fundo, ~10 mil tris): menos draws
# celula com menos triangulos que isto vai para a vizinha (r2: cenario 4000, para os draws nao passarem de +30%)
MIN_TRIS = {"c": 3000, "t": 1500}
# M1-P4r2: as casas saem das celulas de 20 m e vao para grupos de HOUSE_CELL m (1 a 2 casas), com a propria versao de
# longe: a troca e medida perto da casa, nao do centro de uma celula de 50 m (a Godot mede o alcance ate o CENTRO da
# caixa do objeto). Origem em z -5: a 1a fileira (centro z ~ -20) e a 2a (z ~ -27) ficam em grupos diferentes.
HOUSE_CELL = 10.0
MID_TINY = 0.12           # primitivas menores que isto (maior lado, m) saem da casa media (flores, macanetas, mercadoria)
HOUSE_ORIGIN = (0.0, -5.0)
SMOOTH_ANGLE = 50.0


def _tag(k):
    return ("n%d" % -k) if k < 0 else str(k)


def _cell(x, z, size=CELL, ox=ORIGIN[0], oz=ORIGIN[1]):
    return (int(math.floor((x - ox) / size)), int(math.floor((z - oz) / size)))


def _eval_normals(mb, mats, col):
    """Objeto cheio (o mesmo de antes: smooth, aresta viva > 50 graus, WeightedNormal) -> normais por canto avaliadas."""
    ob = mb.to_object(mats, col, SMOOTH_ANGLE)
    dg = bpy.context.evaluated_depsgraph_get()
    oe = ob.evaluated_get(dg)
    me = oe.to_mesh()
    if len(me.polygons) != len(mb.faces):
        raise RuntimeError("%s: %d faces no Blender, %d no MB" % (mb.name, len(me.polygons), len(mb.faces)))
    n = len(me.corner_normals)
    flat = [0.0] * (n * 3)
    me.corner_normals.foreach_get("vector", flat)
    starts = [0] * len(me.polygons)
    me.polygons.foreach_get("loop_start", starts)
    cn = [tuple(flat[i * 3:i * 3 + 3]) for i in range(n)]
    oe.to_mesh_clear()
    me_data = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me_data)
    return cn, starts


def _prim_boxes(mb):
    box = {}
    for fi, f in enumerate(mb.faces):
        pid = mb.fprim[fi]
        b = box.get(pid)
        for vi in f:
            v = mb.verts[vi]
            if b is None:
                b = [v.x, v.y, v.z, v.x, v.y, v.z]
                box[pid] = b
            else:
                b[0] = min(b[0], v.x); b[1] = min(b[1], v.y); b[2] = min(b[2], v.z)
                b[3] = max(b[3], v.x); b[4] = max(b[4], v.y); b[5] = max(b[5], v.z)
    return box


def _make(name, parts, mats, col):
    """parts: [(mb, [faces], normais, starts)] -> objeto com as faces dadas (mesmos vertices, UV, cor e normais)."""
    verts, faces, fmat, uvs, cols, nors = [], [], [], [], [], []
    mat_names = []
    for mb, fis, cn, starts in parts:
        remap = {}
        for fi in fis:
            f = mb.faces[fi]
            nf = []
            for vi in f:
                j = remap.get(vi)
                if j is None:
                    j = len(verts)
                    remap[vi] = j
                    v = mb.verts[vi]
                    verts.append((v.x, -v.z, v.y))
                nf.append(j)
            faces.append(nf)
            mname = mb.mats[mb.fmat[fi]]
            if mname not in mat_names:
                mat_names.append(mname)
            fmat.append(mat_names.index(mname))
            uvs.extend(c for uv in mb.cuv[fi] for c in uv)
            cols.extend(c for cc in mb.ccol[fi] for c in cc)
            ls = starts[fi]
            nors.extend(cn[ls:ls + len(f)])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    if len(me.polygons) != len(faces):
        raise RuntimeError("%s: faces perdidas" % name)
    for m in mat_names:
        me.materials.append(mats[m])
    me.polygons.foreach_set("material_index", fmat)
    uvl = me.uv_layers.new(name="UVMap")
    uvl.data.foreach_set("uv", uvs)
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    ca.data.foreach_set("color", cols)
    me.color_attributes.active_color = ca
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(SMOOTH_ANGLE))
    me.normals_split_custom_set(nors)
    me.update()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    return ob


def build(sources, far_mb, mid_mb, mats, col):
    """sources: MBs do cenario fixo (com fgrp/fprim); far_mb: casas de longe (grupo ("far", n)); mid_mb: casas medias
    (grupo ("mid", n)). Devolve (objetos_perto_e_terreno, objetos_longe_e_medios, info)."""
    # caixa XZ de cada casa (pelas faces da casa de perto) -> grupo de casas de HOUSE_CELL m
    hbox = {}
    for mb in sources:
        for fi, g in enumerate(mb.fgrp):
            if g is None or g[0] != "house":
                continue
            b = hbox.setdefault(g[1], [1e9, 1e9, -1e9, -1e9])
            for vi in mb.faces[fi]:
                v = mb.verts[vi]
                b[0] = min(b[0], v.x); b[1] = min(b[1], v.z); b[2] = max(b[2], v.x); b[3] = max(b[3], v.z)
    hcell = {n: _cell((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, HOUSE_CELL, HOUSE_ORIGIN[0], HOUSE_ORIGIN[1])
             for n, b in hbox.items()}
    data = {}
    rows = []    # (mb, fi, tipo "c"/"t"/"h"/"far", celula)
    for mb in list(sources) + [far_mb, mid_mb]:
        cn, starts = _eval_normals(mb, mats, col)
        data[mb.name] = (cn, starts)
        pbox = _prim_boxes(mb)
        pcell = {pid: _cell((b[0] + b[3]) / 2, (b[2] + b[5]) / 2) for pid, b in pbox.items()}
        for fi, f in enumerate(mb.faces):
            g = mb.fgrp[fi] if fi < len(mb.fgrp) else None
            if g is not None and g[0] == "far":
                rows.append((mb, fi, "far", hcell[g[1]]))
            elif g is not None and g[0] == "mid":
                b = pbox[mb.fprim[fi]]
                if max(b[3] - b[0], b[4] - b[1], b[5] - b[2]) >= MID_TINY:
                    rows.append((mb, fi, "mid", hcell[g[1]]))
            elif g is not None and g[0] == "house":
                rows.append((mb, fi, "h", hcell[g[1]]))
            elif g is not None and g[0] == "terrain":
                xs = [mb.verts[vi].x for vi in f]
                zs = [mb.verts[vi].z for vi in f]
                cx, cz = sum(xs) / len(xs), sum(zs) / len(zs)
                if g[1] >= 1.0 or g[1] == 0:
                    # terreno grosso (passo >= 1 m: morros, fundo do porto) em celulas de 80 m (poucos objetos ao fundo)
                    rows.append((mb, fi, "t", _cell(cx, cz, TERRAIN_CELL, -TERRAIN_CELL / 2, -TERRAIN_CELL / 2)))
                else:
                    # terreno fino (margem 0,5 m, ponta do farol 0,75 m): por face, na mesma celula de 20 m do resto
                    rows.append((mb, fi, "c", _cell(cx, cz)))
            else:
                rows.append((mb, fi, "c", pcell[mb.fprim[fi]]))
    # celulas pequenas (< MIN_TRIS triangulos) de cenario/terreno entram na vizinha maior mais perto: menos draws
    tris = {}
    for mb, fi, kind, c in rows:
        if kind in ("c", "t"):
            tris[(kind, c)] = tris.get((kind, c), 0) + len(mb.faces[fi]) - 2
    remap = {}
    for key in sorted(tris):
        kind, c = key
        if tris[key] >= MIN_TRIS[kind]:
            continue
        big = [k for k in sorted(tris) if k[0] == kind and tris[k] >= MIN_TRIS[kind]]
        if big:
            remap[key] = min(big, key=lambda k: (k[1][0] - c[0]) ** 2 + (k[1][1] - c[1]) ** 2)
    near = {}    # nome -> {nome do MB: [faces]}
    far = {}
    for mb, fi, kind, c in rows:
        if kind in ("far", "mid"):
            far.setdefault("h_%s_%s_%s" % (_tag(c[0]), _tag(c[1]), kind), {}).setdefault(mb.name, []).append(fi)
            continue
        kind, c = remap.get((kind, c), (kind, c))
        nm = "%s_%s_%s" % (kind, _tag(c[0]), _tag(c[1]))
        near.setdefault(nm, {}).setdefault(mb.name, []).append(fi)
    by_name = {mb.name: mb for mb in list(sources) + [far_mb, mid_mb]}
    order = [mb.name for mb in list(sources) + [far_mb, mid_mb]]

    def parts(d):
        return [(by_name[k], d[k], data[k][0], data[k][1]) for k in order if k in d]

    near_objs = [_make(nm, parts(near[nm]), mats, col) for nm in sorted(near)]
    far_objs = [_make(nm, parts(far[nm]), mats, col) for nm in sorted(far)]
    info = {}
    for ob in near_objs + far_objs:
        info[ob.name] = {"triangulos": sum(len(p.vertices) - 2 for p in ob.data.polygons),
                         "materiais": [m.name for m in ob.data.materials]}
    return near_objs, far_objs, info
