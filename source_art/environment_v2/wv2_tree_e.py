"""Rota Brava · Mundo v2 · RB-R1 G28b · arvore de galhos com placas recortadas (opcao E, escolhida por Thiago).

Origem: estudo source_art/studies/g28/build_g28_galhos.py (branch feature/rb-r1-g28-arvores-estudo), passado para o
kit. Esqueleto por script: tronco com 5 raizes -> galhos principais -> galhos -> galhinhos (3 niveis acima do tronco).
Folhagem: placas de raminho (1 quad, 2 tris) com a textura desenhada por wv2_leafcard.py, material `wv2_leafcard`
(alpha scissor na Godot, sem cull). Cor das placas = verdes do kit misturados (#5DAE40, #7CC24A, #3F9244) na cor de
vertice; o ALPHA da cor de vertice guarda a ordem da placa para o gancho de densidade por nivel de qualidade
(WV2Materials.set_foliage_density: a placa com ordem acima da densidade some no vertex shader).

Tipos: "G" (tree_a, copa redonda grande), "M" (tree_c, menor) e "col" (tree_b, coluna estreita e alta, o mesmo
esqueleto com galhos fechados para cima: mantem o horizonte do morro).
O tronco ate ~1,7 m segue a MESMA linha do tronco antigo (wv2_kit.tree, mesma semente): o laco do varal (M2) e o galho
baixo do cenario (wv3_world.bank_extras) continuam no lugar. Geometria 100% procedural (bmesh + formulas).
"""
import math
import random

from mathutils import Matrix, Vector

from wv2lib import MB, hexc, lin

LEAF_CARD = "wv2_leafcard"
BARK = "wv2_bark"
BARK_C, ROOT_C = hexc("#8A6040"), hexc("#7A5636")
GREENS = [lin(hexc(h)) for h in ("#5DAE40", "#7CC24A", "#3F9244")]
UP = Vector((0, 1, 0))
GOLDEN = 0.6180339887

# old = (semente, altura, copa) do tree() antigo: o tronco baixo segue a mesma curva
KINDS = {
    "G": dict(old=(30, 4.6, 1.75), trunk=2.45, r=0.21, L=(1.15, 0.85, 0.56), kids=(5, 3, 3), elev=(22, 40), leader=(72, 80),
              up=(0.24, 0.14, 0.1), card=0.85, seed=41, mix=(5, 3, 2)),
    "M": dict(old=(32, 3.6, 1.4), trunk=1.6, r=0.18, L=(0.9, 0.68, 0.46), kids=(4, 3, 3), elev=(22, 40), leader=(72, 80),
              up=(0.24, 0.14, 0.1), card=0.72, seed=43, mix=(3, 5, 2)),
    "col": dict(old=(31, 6.0, 1.3), trunk=2.3, r=0.19, L=(0.95, 0.55, 0.4), kids=(6, 3, 2), elev=(60, 75), leader=(85, 89),
                up=(0.7, 0.5, 0.35), card=0.72, seed=47, mix=(2, 1, 6), leader_mul=3.6),
}


def rot_about(v, axis, ang):
    return (Matrix.Rotation(ang, 3, axis.normalized()) @ v).normalized()


def perp(d):
    a = UP if abs(d.y) < 0.95 else Vector((1, 0, 0))
    return d.cross(a).normalized()


def path(p0, d, L, rng, droop, n=4):
    side = perp(d) * rng.uniform(-0.12, 0.12) * L
    return [p0 + d * L * (i / n) + side * math.sin(i / n * math.pi) - UP * droop * L * (i / n) ** 2 for i in range(n + 1)]


def point_on(pts, t):
    f = t * (len(pts) - 1)
    i = min(len(pts) - 2, int(f))
    return pts[i].lerp(pts[i + 1], f - i)


def old_trunk(seed, height, crown, y_max):
    """Linha do tronco do tree() antigo (mesma formula), cortada em y_max; e o raio dele em cada ponto."""
    top = height - crown * 0.9
    pts, rads = [], []
    for k in range(0, 13):
        t = k / 12
        y = top * t
        if y > y_max + 1e-6:
            break
        pts.append(Vector((math.sin(t * 2.2 + seed) * 0.12 * t, y, math.cos(t * 1.7 + seed) * 0.08 * t)))
        rads.append(0.2 * (1 - t) + 0.09 * t + 0.08 * max(0, 0.15 - t) / 0.15)
    pts[0] = Vector((0, -0.05, 0))
    return pts, rads


def skeleton(p, rng):
    """(tubos, galhinhos, pontas de 2o nivel, centro da copa, tronco). tubo = (pontos, r0, r1, lados, nivel)."""
    tubes, twigs, l2_ends = [], [], []
    seed, h_old, c_old = p["old"]
    trunk, rads = old_trunk(seed, h_old, c_old, p["trunk"])
    tubes.append((trunk, rads, None, 10, 0))

    def grow(p0, d, level, r0, Lmul=1.0):
        L = p["L"][level - 1] * rng.uniform(0.85, 1.12) * Lmul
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
            t = rng.uniform(0.45, 0.95) if k < n - 1 else 1.0
            q = point_on(pts, t)
            ang = a0 + k / n * 2 * math.pi + rng.uniform(-0.4, 0.4)
            spread = math.radians(rng.uniform(32, 52) if k < n - 1 else rng.uniform(8, 20))
            nd = rot_about(d, rot_about(perp(d), d, ang), spread)
            nd = (nd + UP * p["up"][level - 1]).normalized()
            if nd.y < -0.15:
                nd.y = -0.15
                nd.normalize()
            grow(q, nd, level + 1, r0 * (0.62 if level == 1 else 0.6) * (1.0 - 0.25 * t * (k < n - 1)))

    n1 = p["kids"][0]
    a0 = rng.uniform(0, 6.28)
    for k in range(n1):
        ang = a0 + k / n1 * 2 * math.pi + rng.uniform(-0.3, 0.3)
        leader = k == n1 - 1
        el = math.radians(rng.uniform(*p["leader"]) if leader else rng.uniform(*p["elev"]))
        d = Vector((math.cos(ang) * math.cos(el), math.sin(el), math.sin(ang) * math.cos(el)))
        y0 = 1.0 if leader else rng.uniform(0.62, 0.95)
        r_here = rads[-1] if leader else rads[min(len(rads) - 1, int(y0 * (len(rads) - 1)))]
        grow(point_on(trunk, y0), d, 1, r_here * (0.95 if leader else 0.7), p.get("leader_mul", 1.0) if leader else 1.0)
    tips = [t[-1] for t in twigs]
    return tubes, twigs, l2_ends, sum(tips, Vector()) / len(tips), trunk


def _wood(m, tubes, rng):
    for pts, r0, r1, seg, level in tubes:
        if level == 0:
            rads = r0
            m.tube(pts, lambda t, rads=rads: rads[min(len(rads) - 1, int(round(t * (len(rads) - 1))))], BARK, BARK_C, seg=seg,
                   uv="box")
        else:
            m.tube(pts, lambda t, a=r0, b=r1: a + (b - a) * t, BARK, BARK_C, seg=seg, uv="box")
    base_r = tubes[0][1][0]
    for k in range(5):
        a = k / 5 * 2 * math.pi + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), 0, math.sin(a)))
        L = rng.uniform(0.3, 0.45) * base_r / 0.22   # raiz curta: o pe alarga sem invadir pedra/caminho vizinho
        pts = [Vector((0, 0.36, 0)) + d * base_r * 0.3, d * (base_r * 0.9 + L * 0.35) + Vector((0, 0.15, 0)),
               d * (base_r + L * 0.75) + Vector((0, 0.03, 0)), d * (base_r + L) + Vector((0, -0.08, 0))]
        r0 = base_r * rng.uniform(0.4, 0.5)
        m.tube(pts, lambda t, r0=r0: r0 * (1 - 0.78 * t), BARK, ROOT_C, seg=6, uv="box")


def _card_col(rng, p, c, R, mix):
    g = GREENS[rng.choices((0, 1, 2), weights=mix)[0]]
    k = rng.uniform(0.85, 1.12)
    t = max(0.0, min(1.0, (p.y - (c.y - R)) / (2 * R)))
    k *= 0.7 + 0.42 * t                                # topo mais claro
    k *= 0.74 + 0.32 * min(1.0, (p - c).length / R)    # miolo mais escuro (oclusao)
    return tuple(x * k for x in g)


def _cards(m, rng, twigs, l2_ends, c, R, size, mix):
    """4 placas por galhinho + 2 por ponta de galho de 2o nivel. O pe do raminho (meio da borda de baixo) fica no galho.
    Alpha da cor de vertice = ordem da placa (0 = sempre fica): as de 2o nivel (estrutura da copa) primeiro, depois os
    galhinhos em sequencia de razao aurea (some uma fracao bem espalhada quando a densidade cai)."""
    mi = m.mat_index(LEAF_CARD)
    spots = []
    for e in l2_ends:
        for k in range(2):
            spots.append((e, ((e - c).normalized() + UP * 0.4 + perp(UP) * rng.uniform(-0.6, 0.6)).normalized()))
    n_struct = len(spots)
    for pts in twigs:
        d = (pts[-1] - pts[0]).normalized()
        for k in range(4):
            spots.append((point_on(pts, rng.uniform(0.35, 1.0)), (d + UP * 0.3 + perp(d) * rng.uniform(-0.9, 0.9)).normalized()))
    for i, (pos, up) in enumerate(spots):
        s = size * rng.uniform(0.85, 1.15)
        nrm = rot_about(perp(up), up, rng.uniform(0, 6.28))
        side = up.cross(nrm).normalized()
        quad = [pos - side * s * 0.5, pos + side * s * 0.5, pos + side * s * 0.5 + up * s, pos - side * s * 0.5 + up * s]
        uvs = [(1, 0), (0, 0), (0, 1), (1, 1)] if rng.random() < 0.5 else [(0, 0), (1, 0), (1, 1), (0, 1)]
        col = _card_col(rng, pos + up * s * 0.5, c, R, mix)
        rank = 0.0 if i < n_struct else 0.02 + 0.97 * (((i - n_struct) * GOLDEN) % 1.0)
        b0 = len(m.verts)
        m.verts.extend(quad)
        prim = m.new_prim()   # M1-P4: etiqueta e primitiva por face (pedacos do cenario fixo)
        for tri in ((0, 1, 2), (0, 2, 3)):
            m.faces.append([b0 + j for j in tri])
            m.fmat.append(mi)
            m.cuv.append([uvs[j] for j in tri])
            m.ccol.append([col + (rank,)] * 3)
            m.fgrp.append(m.group)
            m.fprim.append(prim)
    return len(spots)


def tree(name, kind):
    """Arvore E do kit. Devolve o MB com `card_center` (centro da copa, coordenadas da Godot) para as normais das placas."""
    p = KINDS[kind]
    rng = random.Random(p["seed"])
    tubes, twigs, l2, c, trunk = skeleton(p, rng)
    R = max((t[-1] - c).length for t in twigs)
    m = MB(name)
    frng = random.Random(p["seed"] * 7 + 69)
    _wood(m, tubes, frng)
    m.cards = _cards(m, frng, twigs, l2, c, R, p["card"], p["mix"])
    m.card_center = c
    m.trunk_top = trunk[-1].y
    return m


def card_normals(ob, mb):
    """Depois de MB.to_object: normais das placas curvadas para fora do centro da copa (a copa acende como volume, nao
    como plano). Tira o WeightedNormal (custom normals mandam); o resto da malha fica com as normais que ja tinha."""
    c = getattr(mb, "card_center", None)
    if c is None:
        return
    import bpy
    me = ob.data
    me.update()
    # normais da casca/galhos com o WeightedNormal ja aplicado (mesma topologia), depois o modificador sai
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    normals = [Vector(n.vector) for n in ev.data.corner_normals]
    for mod in list(ob.modifiers):
        ob.modifiers.remove(mod)
    ci = [i for i, mt in enumerate(me.materials) if mt.name == LEAF_CARD]
    cb = Vector((c.x, -c.z, c.y))  # Godot -> Blender
    for poly in me.polygons:
        if poly.material_index in ci:
            for li in poly.loop_indices:
                v = me.vertices[me.loops[li].vertex_index].co
                normals[li] = ((v - cb).normalized() * 0.75 + Vector(poly.normal) * 0.25).normalized()
    me.normals_split_custom_set(normals)


def cluster_cards(m, center, n, size, seed, out_dir=None):
    """Tufo de placas em volta de um ponto (ponta do galho baixo do varal, no cenario fixo). Nao usa o random global
    (UV explicita), entao o resto do cenario sai identico. Ordem 0: o tufo fica em qualquer densidade."""
    rng = random.Random(seed)
    mi = m.mat_index(LEAF_CARD)
    c = Vector(center)
    for i in range(n):
        dv = Vector((rng.uniform(-1, 1), rng.uniform(0.2, 1), rng.uniform(-1, 1))).normalized()  # so para cima
        if out_dir is not None:
            dv = (dv + Vector(out_dir) * 0.6).normalized()
        up = (dv + UP * 0.5).normalized()
        pos = c + dv * size * 0.25
        s = size * rng.uniform(0.85, 1.15)
        nrm = rot_about(perp(up), up, rng.uniform(0, 6.28))
        side = up.cross(nrm).normalized()
        quad = [pos - side * s * 0.5, pos + side * s * 0.5, pos + side * s * 0.5 + up * s, pos - side * s * 0.5 + up * s]
        uvs = [(1, 0), (0, 0), (0, 1), (1, 1)] if rng.random() < 0.5 else [(0, 0), (1, 0), (1, 1), (0, 1)]
        g = GREENS[rng.choices((0, 1, 2), weights=(5, 3, 2))[0]]
        col = tuple(x * rng.uniform(0.8, 1.05) for x in g)
        b0 = len(m.verts)
        m.verts.extend(quad)
        prim = m.new_prim()   # M1-P4: etiqueta e primitiva por face (pedacos do cenario fixo)
        for tri in ((0, 1, 2), (0, 2, 3)):
            m.faces.append([b0 + j for j in tri])
            m.fmat.append(mi)
            m.cuv.append([uvs[j] for j in tri])
            m.ccol.append([col + (0.0,)] * 3)
            m.fgrp.append(m.group)
            m.fprim.append(prim)
