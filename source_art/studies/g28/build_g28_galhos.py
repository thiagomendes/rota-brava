"""Rota Brava · RB-R1 G28 rodada 2 · ESTUDO "galhos com folhas". NAO entra no jogo.

Thiago reprovou A/B/C (rodada 1: "ainda le como massa esculpida") e pediu "galhos com folhas mesmo": tronco que se
divide em galhos e galhinhos, com folhas individuais presas a eles. Esqueleto comum (mesma semente por tamanho):
tronco com raizes -> 3-4 galhos -> 2-3 galhos -> 3 galhinhos (3 niveis de ramificacao acima do tronco). Folhagem:
  D  folhas soltas     folha geometrica low-poly (4 tris, frente e verso) aos milhares nos galhinhos; wv2_leaf, opaca
  E  cartoes scissor   raminhos-cartao (1 quad, 2 tris) com textura de folhas desenhada por nos (make_leafcard.py),
                       alpha SCISSOR (nunca blend), sem cull; material proprio do estudo g28_leafcard
  F  hibrido           miolo escuro low-poly na ponta de cada galho de 2o nivel + folhas soltas so no contorno
  far_G / far_M        LOD distante proposto: copa simplificada (gomos low-poly + tronco e galhos de 5 lados)
Tamanhos: G (no lugar de tree_a/tree_b) e M (tree_c). Cores das folhas: as tres verdes do kit (#5DAE40, #7CC24A,
#3F9244) misturadas por folha; casca #8A6040 / #7A5636.

Geometria 100% procedural (bmesh + formulas). Uso:
  bash tools/blender.sh --background --factory-startup --python source_art/studies/g28/build_g28_galhos.py
Saidas: source_art/studies/g28/g28_galhos.blend, g28_galhos.glb, g28_galhos.info.json. PROVISORIO / ESTUDO.
"""
import hashlib
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_g28_trees as R1  # noqa: E402  (add_colored, materials, bounds; o main() dele nao roda no import)
from wv2lib import MB, hexc, lin, _bm_sphere, blob  # noqa: E402

LEAF, BARK, CARD = "wv2_leaf", "wv2_bark", "g28_leafcard"
BARK_C, ROOT_C = hexc("#8A6040"), hexc("#7A5636")
GREENS = [lin(hexc(h)) for h in ("#5DAE40", "#7CC24A", "#3F9244")]
UP = Vector((0, 1, 0))

SIZES = {
    #     altura do tronco, raio, comprimentos por nivel, filhos por nivel, folhas por galhinho (D), cartoes, semente
    "G": dict(trunk=2.1, r=0.22, L=(1.6, 1.1, 0.7), kids=(5, 3, 3), leaves=62, seed=41, blob_r=0.55, card=0.95),
    "M": dict(trunk=1.6, r=0.18, L=(1.2, 0.85, 0.55), kids=(4, 3, 3), leaves=58, seed=43, blob_r=0.45, card=0.8),
}


# ------------------------------------------------------------------ esqueleto
def rot_about(v, axis, ang):
    return (Matrix.Rotation(ang, 3, axis.normalized()) @ v).normalized()


def perp(d):
    a = UP if abs(d.y) < 0.95 else Vector((1, 0, 0))
    return d.cross(a).normalized()


def path(p0, d, L, rng, droop, n=4):
    """Pontos de um galho levemente curvo; `droop` puxa a ponta para baixo (galhinhos pesam)."""
    side = perp(d) * rng.uniform(-0.12, 0.12) * L
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append(p0 + d * L * t + side * math.sin(t * math.pi) - UP * droop * L * t * t)
    return pts


def point_on(pts, t):
    f = t * (len(pts) - 1)
    i = min(len(pts) - 2, int(f))
    return pts[i].lerp(pts[i + 1], f - i)


def skeleton(p, rng):
    """Devolve (tubos, galhinhos, pontas_nivel2, centro_da_copa). tubo = (pontos, r0, r1, lados, nivel)."""
    tubes, twigs, l2_ends = [], [], []
    ph = rng.uniform(0, 6.28)
    trunk = [Vector((math.sin(t * 2.0 + ph) * 0.1 * t, p["trunk"] * t, math.cos(t * 1.6 + ph) * 0.07 * t)) for t in
             [k / 6 for k in range(7)]]
    trunk[0] = Vector((0, -0.05, 0))
    tubes.append((trunk, p["r"] * 1.18, p["r"] * 0.78, 10, 0))
    top = trunk[-1]

    def grow(p0, d, level, r0):
        L = p["L"][level - 1] * rng.uniform(0.85, 1.12)
        pts = path(p0, d, L, rng, droop=(0.0, 0.05, 0.12, 0.22)[level], n=4 if level == 1 else 3)
        r1 = r0 * (0.55 if level < 3 else 0.35)
        tubes.append((pts, r0, r1, (8, 5, 3)[level - 1], level))
        if level == 3:
            twigs.append(pts)
            return
        if level == 2:
            l2_ends.append(pts[-1])
        n = p["kids"][level]
        a0 = rng.uniform(0, 6.28)
        for k in range(n):
            t = rng.uniform(0.45, 0.95) if k < n - 1 else 1.0  # o ultimo filho continua da ponta
            q = point_on(pts, t)
            ang = a0 + k / n * 2 * math.pi + rng.uniform(-0.4, 0.4)
            spread = math.radians(rng.uniform(32, 52) if k < n - 1 else rng.uniform(8, 20))
            nd = rot_about(d, rot_about(perp(d), d, ang), spread)
            nd = (nd + UP * (0.2, 0.12, 0.08)[level - 1]).normalized()
            if nd.y < -0.15:
                nd.y = -0.15
                nd.normalize()
            grow(q, nd, level + 1, r0 * (0.62 if level == 1 else 0.6) * (1.0 - 0.25 * t * (k < n - 1)))

    n1 = p["kids"][0]
    a0 = rng.uniform(0, 6.28)
    for k in range(n1):
        ang = a0 + k / n1 * 2 * math.pi + rng.uniform(-0.3, 0.3)
        # galhos principais saem em alturas diferentes do terco alto do tronco, mais abertos (copa larga, nao em V);
        # o ultimo e o lider, quase vertical
        leader = k == n1 - 1
        el = math.radians(rng.uniform(72, 80) if leader else rng.uniform(22, 40))
        d = Vector((math.cos(ang) * math.cos(el), math.sin(el), math.sin(ang) * math.cos(el)))
        y0 = 1.0 if leader else rng.uniform(0.62, 0.95)
        grow(point_on(trunk, y0), d, 1, p["r"] * (0.72 if leader else 0.62))
    tips = [t[-1] for t in twigs]
    c = sum(tips, Vector()) / len(tips)
    return tubes, twigs, l2_ends, c


def add_wood(m, tubes, rng, low=False):
    for pts, r0, r1, seg, level in tubes:
        if low and level >= 2:
            continue
        m.tube(pts, lambda t, a=r0, b=r1: a + (b - a) * t, BARK, BARK_C, seg=5 if low else seg, uv="box")
    # raizes (5) que arqueiam e entram no chao
    base_r = tubes[0][1]
    for k in range(5 if not low else 0):
        a = k / 5 * 2 * math.pi + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), 0, math.sin(a)))
        L = rng.uniform(0.5, 0.75) * base_r / 0.22
        pts = [Vector((0, 0.36, 0)) + d * base_r * 0.3, d * (base_r * 0.9 + L * 0.35) + Vector((0, 0.15, 0)),
               d * (base_r + L * 0.75) + Vector((0, 0.03, 0)), d * (base_r + L) + Vector((0, -0.08, 0))]
        r0 = base_r * rng.uniform(0.4, 0.5)
        m.tube(pts, lambda t, r0=r0: r0 * (1 - 0.78 * t), BARK, ROOT_C, seg=6, uv="box")


# ------------------------------------------------------------------ folhagem
def leaf_col(rng, p, c, R):
    g = GREENS[rng.choices((0, 1, 2), weights=(5, 3, 2))[0]]
    k = rng.uniform(0.85, 1.12)
    t = max(0.0, min(1.0, (p.y - (c.y - R)) / (2 * R)))
    k *= 0.7 + 0.42 * t                         # topo mais claro
    k *= 0.74 + 0.32 * min(1.0, (p - c).length / R)  # miolo mais escuro (oclusao)
    return tuple(x * k for x in g)


def leaf_mesh(L, W, fold, droop):
    """Folha low-poly frente e verso: losango dobrado na nervura (4 tris). Ao longo de +X, face de cima +Y."""
    bm = bmesh.new()
    for side in (1, -1):
        b = bm.verts.new((0, 0, 0))
        l_ = bm.verts.new((L * 0.42, fold * W, -W))
        r_ = bm.verts.new((L * 0.42, fold * W, W))
        t = bm.verts.new((L, -droop, 0))
        if side == 1:
            bm.faces.new((b, l_, t))
            bm.faces.new((b, t, r_))
        else:
            bm.faces.new((b, t, l_))
            bm.faces.new((b, r_, t))
    return bm


def place_leaf(m, rng, pos, out, size, c, R):
    x_ = (out + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.2, 0.5), rng.uniform(-0.5, 0.5)))).normalized()
    y_ = (UP * 0.7 + (pos - c).normalized() * 0.6)
    y_ = (y_ - x_ * y_.dot(x_)).normalized()
    roll = rng.uniform(-0.5, 0.5)
    z_ = x_.cross(y_)
    y_, z_ = (y_ * math.cos(roll) + z_ * math.sin(roll)), (z_ * math.cos(roll) - y_ * math.sin(roll))
    L = size * rng.uniform(0.8, 1.2)
    bm = leaf_mesh(L, L * 0.3, 0.45, L * 0.12)
    for v in bm.verts:
        lx, ly, lz = v.co
        v.co = pos + x_ * lx + y_ * ly + z_ * lz
    col = leaf_col(rng, pos, c, R)
    R1.add_colored(m, bm, LEAF, lambda p, n, col=col: col)


def foliage_leaves(m, rng, twigs, c, R, per_twig, size, skip=None):
    n_out = 0
    for pts in twigs:
        d = (pts[-1] - pts[0]).normalized()
        for k in range(per_twig):
            if k < per_twig * 0.45:   # ao longo do galhinho
                q = point_on(pts, rng.uniform(0.25, 1.0))
                off = perp(d) * rng.uniform(-0.08, 0.08)
                q = q + off
                out = rot_about(perp(d), d, rng.uniform(0, 6.28))
            else:                      # tufo na ponta
                dirv = Vector((rng.uniform(-1, 1), rng.uniform(-0.4, 1), rng.uniform(-1, 1))).normalized()
                q = pts[-1] + dirv * rng.uniform(0.05, 0.26) * size / 0.22
                out = (dirv + d * 0.6).normalized()
            if skip and skip(q):
                continue
            place_leaf(m, rng, q, out, size, c, R)
            n_out += 1
    return n_out


def foliage_cards(m, rng, twigs, l2_ends, c, R, size):
    """Cartoes de raminho: 2 por galhinho (na ponta) e 1 por ponta de galho de 2o nivel. UV 0..1 (com espelho)."""
    mi = m.mat_index(CARD)
    spots = []
    for pts in twigs:
        d = (pts[-1] - pts[0]).normalized()
        for k in range(4):
            spots.append((point_on(pts, rng.uniform(0.35, 1.0)), (d + UP * 0.3 + perp(d) * rng.uniform(-0.9, 0.9)).normalized()))
    for e in l2_ends:
        for k in range(2):
            spots.append((e, ((e - c).normalized() + UP * 0.4 + perp(UP) * rng.uniform(-0.6, 0.6)).normalized()))
    for pos, up in spots:
        s = size * rng.uniform(0.85, 1.15)
        # o pe do raminho (meio da borda de baixo do cartao) fica no galho; o cartao "sobe" na direcao `up`
        nrm = rot_about(perp(up), up, rng.uniform(0, 6.28))
        side = up.cross(nrm).normalized()
        base = pos
        quad = [base - side * s * 0.5, base + side * s * 0.5, base + side * s * 0.5 + up * s, base - side * s * 0.5 + up * s]
        flip = rng.random() < 0.5
        uvs = [(1, 0), (0, 0), (0, 1), (1, 1)] if flip else [(0, 0), (1, 0), (1, 1), (0, 1)]
        col = leaf_col(rng, base + up * s * 0.5, c, R)
        b0 = len(m.verts)
        m.verts.extend(quad)
        for tri in ((0, 1, 2), (0, 2, 3)):
            m.faces.append([b0 + i for i in tri])
            m.fmat.append(mi)
            m.cuv.append([uvs[i] for i in tri])
            m.ccol.append([col + (1.0,)] * 3)
    return len(spots)


def far_crown(m, rng, l2_ends, c, R, br):
    for i, e in enumerate(l2_ends):
        bm = _bm_sphere(1.0, 2)
        blob(bm, 900 + i, 0.12, 2.2)
        r = br * rng.uniform(0.95, 1.2)
        for v in bm.verts:
            v.co = Vector((v.co.x * r, v.co.y * r * 0.85, v.co.z * r)) + e + UP * r * 0.25
        R1.add_colored(m, bm, LEAF, lambda p, n: leaf_col(random.Random(int(p.x * 97 + p.z * 31)), p, c, R))


# ------------------------------------------------------------------ montagem
def build(style, size):
    p = SIZES[size]
    rng = random.Random(p["seed"])          # mesmo esqueleto para D, E, F e far
    tubes, twigs, l2, c = skeleton(p, rng)
    R = max((t[-1] - c).length for t in twigs)
    m = MB("g28_%s_%s" % (style, size))
    frng = random.Random(p["seed"] * 7 + sum(map(ord, style)))
    note = {}
    if style == "far":
        add_wood(m, tubes, frng, low=True)
        far_crown(m, frng, l2, c, R, p["blob_r"] * 1.25)
        return m, note
    add_wood(m, tubes, frng)
    leaf = 0.26 if size == "G" else 0.23
    if style == "D":
        note["folhas"] = foliage_leaves(m, frng, twigs, c, R, p["leaves"], leaf)
    elif style == "E":
        note["cartoes"] = foliage_cards(m, frng, twigs, l2, c, R, p["card"])
    elif style == "F":
        blobs = []
        for i, e in enumerate(l2):
            r = p["blob_r"] * frng.uniform(0.75, 0.95)
            ce = e + UP * r * 0.15
            blobs.append((ce, r))
            bm = _bm_sphere(1.0, 2)
            blob(bm, 700 + i, 0.15, 2.4)
            for v in bm.verts:
                v.co = Vector((v.co.x * r, v.co.y * r * 0.8, v.co.z * r)) + ce
            R1.add_colored(m, bm, LEAF, lambda q, n: tuple(x * 0.7 for x in leaf_col(random.Random(7), q, c, R)))
        note["miolos"] = len(blobs)
        # folhas assentadas na casca de cada miolo (escondem a bola) + poucas soltas nos galhinhos (contorno)
        n_leaf = 0
        for bc, br in blobs:
            k = int(48 * (br / 0.55) ** 2)
            for j in range(k):
                dv = Vector((frng.uniform(-1, 1), frng.uniform(-0.35, 1), frng.uniform(-1, 1))).normalized()
                q = bc + Vector((dv.x, dv.y * 0.8, dv.z)) * br * frng.uniform(0.82, 0.98)
                if any((q - oc).length < orr * 0.75 for oc, orr in blobs if oc is not bc):
                    continue
                place_leaf(m, frng, q, (dv + UP * 0.2).normalized(), leaf * 1.15, c, R)
                n_leaf += 1
        n_leaf += foliage_leaves(m, frng, twigs, c, R, int(p["leaves"] * 0.25), leaf,
                                 skip=lambda q: any((q - bc).length < br * 0.8 for bc, br in blobs))
        note["folhas"] = n_leaf
    note["galhinhos"] = len(twigs)
    note["niveis"] = 3
    return m, note


def card_normals(ob, c):
    """Normais dos cartoes curvadas para fora do centro da copa (o cartao acende como volume, nao como plano)."""
    me = ob.data
    for mod in list(ob.modifiers):
        ob.modifiers.remove(mod)
    ci = [i for i, mt in enumerate(me.materials) if mt.name == CARD]
    if not ci:
        return
    me.update()
    normals = [Vector(n.vector) for n in me.corner_normals]
    cb = Vector((c.x, -c.z, c.y))  # Godot -> Blender
    for poly in me.polygons:
        for li in poly.loop_indices:
            if poly.material_index in ci:
                v = me.vertices[me.loops[li].vertex_index].co
                normals[li] = ((v - cb).normalized() * 0.75 + Vector(poly.normal) * 0.25).normalized()
    me.normals_split_custom_set(normals)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    mats = R1.materials()
    cm = bpy.data.materials.new(CARD)
    cm.use_nodes = True
    try:
        cm.blend_method = "CLIP"
    except (AttributeError, TypeError):
        pass
    mats[CARD] = cm
    col = bpy.data.collections.new("G28_Galhos")
    bpy.context.scene.collection.children.link(col)
    info = {"estudo": "RB-R1 G28 rodada 2 (galhos com folhas)", "status": "estudo (provisorio), nao entra no jogo", "arvores": {}}
    objs = []
    for si, style in enumerate(("D", "E", "F", "far")):
        for zi, size in enumerate(("G", "M")):
            mb, note = build(style, size)
            per = {}
            for f, mi in zip(mb.faces, mb.fmat):
                per[mb.mats[mi]] = per.get(mb.mats[mi], 0) + len(f) - 2
            ob = mb.to_object(mats, col, smooth_angle=60.0)
            if style == "E":
                _, _, _, c = skeleton(SIZES[size], random.Random(SIZES[size]["seed"]))
                card_normals(ob, c)
            ob.location = (si * 7.0, zi * 7.0, 0)
            objs.append(ob)
            info["arvores"][mb.name] = dict(estilo=style, tamanho=size, triangulos=mb.tris(), tris_por_material=per,
                                            tamanho_m=R1.bounds(mb), materiais=mb.mats, alpha=("scissor" if style == "E" else False),
                                            **note)
            print("G28R2", mb.name, "tris", mb.tris(), per, note, "m", R1.bounds(mb))
    blend = os.path.join(HERE, "g28_galhos.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    for ob in objs:
        ob.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    glb = os.path.join(HERE, "g28_galhos.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_materials="EXPORT", export_cameras=False, export_lights=False, export_extras=False,
                              export_vertex_color="ACTIVE", export_normals=True, export_tangents=False,
                              export_texcoords=True, export_image_format="NONE")
    for pth, k in ((glb, "glb"), (blend, "blend")):
        with open(pth, "rb") as f:
            info[k + "_sha256"] = hashlib.sha256(f.read()).hexdigest()
        info[k + "_bytes"] = os.path.getsize(pth)
    with open(os.path.join(HERE, "g28_galhos.info.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, indent=1, ensure_ascii=False)
    print("G28R2 ok", glb)


main()
