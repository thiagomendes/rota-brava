"""Rota Brava · RB-R1 G28 · ESTUDO de copas de arvore (3 estilos x 2 tamanhos). NAO entra no jogo.

Pedido de Thiago (iPhone, 2026-11-28): as arvores parecem "um tronco com uma bola em cima". Tres opcoes, no padrao
do mundo v2 (cartoon infantil, chanfrado, PBR pelos materiais wv2_leaf / wv2_bark da biblioteca, cores da paleta):
  A  tufos     varios tufos arredondados, sobrepostos, de tamanhos diferentes, silhueta irregular
  B  cachos    cachos de folhas largas estilizadas (solidas, sem alpha) com o recorte da folha na borda
  C  camadas   copa esculpida em camadas com reentrancias (entre o low-poly e o "algodao")
Cada estilo em 2 tamanhos (G ~ tree_a, M ~ tree_c), com tronco novo: raizes na base e galhos que entram na copa.
Cores: as mesmas do kit atual (folha #5DAE40 no G, #7CC24A no M; casca #8A6040 / #7A5636).

Geometria 100% procedural (bmesh + formulas deste arquivo e de source_art/environment_v2/wv2lib.py). Nada baixado.
Sem alpha: so superficies opacas, entao o pontilhado do G24a2 (WV2Materials.occl_variant) vale igual.

Uso: bash tools/blender.sh --background --factory-startup --python source_art/studies/g28/build_g28_trees.py
Saidas: source_art/studies/g28/g28_trees.blend, g28_trees.glb, g28_trees.info.json (tris e medidas por arvore).
PROVISORIO / ESTUDO.
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(REPO, "source_art", "environment_v2"))
from wv2lib import MB, hexc, lin, _bm_sphere, _bm_tube, blob  # noqa: E402

LEAF = "wv2_leaf"
BARK = "wv2_bark"
BARK_C = hexc("#8A6040")
ROOT_C = hexc("#7A5636")
SIZES = {  # altura total aproximada, raio da copa, cor da folha (as do kit atual)
    "G": dict(height=5.0, crown=1.9, leaf="#5DAE40", seed=30),
    "M": dict(height=3.8, crown=1.45, leaf="#7CC24A", seed=32),
}


# ------------------------------------------------------------------ utilidades
def add_colored(m, bm, mat, colfun):
    """Acrescenta `bm` (ja em coordenadas da Godot) ao MB com cor por vertice colfun(p, n) -> rgb linear. Sem UV."""
    bm.normal_update()
    bm.verts.index_update()
    base = len(m.verts)
    mi = m.mat_index(mat)
    cols = [colfun(v.co.copy(), v.normal.copy()) for v in bm.verts]
    m.verts.extend([v.co.copy() for v in bm.verts])
    for f in bm.faces:
        idx = [v.index for v in f.verts]
        m.faces.append([base + i for i in idx])
        m.fmat.append(mi)
        m.cuv.append([(0.0, 0.0)] * len(idx))
        m.ccol.append([tuple(min(1.0, max(0.0, c)) for c in cols[i]) + (1.0,) for i in idx])
    bm.free()


def ao_factor(p, n, proxies, reach):
    """Oclusao barata assada na cor: amostra 2 pontos ao longo da normal e conta quantos caem dentro dos volumes
    da copa (esferas). Vale para os vaos entre tufos/cachos/camadas."""
    occ = 0.0
    for d, w in ((reach * 0.35, 0.6), (reach * 0.8, 0.4)):
        q = p + n * d
        for c, r in proxies:
            if (q - c).length < r:
                occ += w
                break
    return 1.0 - 0.5 * occ


def leaf_color(base_hex, cy, rad, proxies, reach, tint=1.0, top_gain=0.55):
    base = lin(hexc(base_hex, tint))

    def f(p, n):
        t = max(0.0, min(1.0, (p.y - (cy - rad)) / (2 * rad)))
        k = (0.58 + top_gain * t) * (0.86 + 0.14 * max(0.0, n.y))  # baixo mais escuro, topo mais claro
        k *= ao_factor(p, n, proxies, reach)
        return tuple(x * k for x in base)
    return f


def trunk(m, rng, top, crown, targets, base_r=0.21):
    """Tronco levemente curvo com alargamento na base, 5 raizes que entram no chao e galhos ate dentro da copa.
    `targets`: pontos (Vector) dentro dos volumes da copa onde cada galho termina."""
    ph = rng.uniform(0, 6.28)
    pts = [Vector((0, -0.05, 0))]
    for k in range(1, 8):
        t = k / 7
        pts.append(Vector((math.sin(t * 2.4 + ph) * 0.13 * t, top * t, math.cos(t * 1.9 + ph) * 0.09 * t)))

    def rad(t):
        return base_r * (1 - t) + base_r * 0.45 * t + base_r * 0.55 * max(0.0, 0.16 - t) / 0.16

    m.tube(pts, rad, BARK, BARK_C, seg=10, uv="box")
    # raizes: saem do pe do tronco, arqueiam e somem no chao
    n_roots = 5
    for k in range(n_roots):
        a = k / n_roots * 2 * math.pi + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), 0, math.sin(a)))
        L = rng.uniform(0.55, 0.8) * base_r / 0.21
        p0 = Vector((0, 0.38, 0)) + d * base_r * 0.35
        p1 = d * (base_r * 0.9 + L * 0.35) + Vector((0, 0.16, 0))
        p2 = d * (base_r + L * 0.75) + Vector((0, 0.03, 0))
        p3 = d * (base_r + L) + Vector((0, -0.08, 0))
        r0 = base_r * rng.uniform(0.42, 0.55)
        m.tube([p0, p1, p2, p3], lambda t, r0=r0: r0 * (1 - 0.78 * t), BARK, ROOT_C, seg=7, uv="box")
    # galhos: do terco alto do tronco ate dentro da copa (aparecem nos vaos)
    for i, tip in enumerate(targets):
        t0 = rng.uniform(0.62, 0.9)
        j = int(t0 * 7)
        b0 = pts[j].lerp(pts[min(7, j + 1)], t0 * 7 - j)
        mid = b0.lerp(tip, 0.5) + Vector((0, 0.22, 0))
        r0 = base_r * rng.uniform(0.42, 0.5)
        m.tube([b0, b0.lerp(mid, 0.5), mid, tip], lambda t, r0=r0: r0 * (1 - 0.7 * t), BARK, BARK_C, seg=7, uv="box")
        # galhinho em forquilha a meio caminho
        if i % 2 == 0:
            side = (tip - b0).cross(Vector((0, 1, 0))).normalized() * (0.45 * crown * (1 if i % 4 == 0 else -1))
            t2 = mid + side + Vector((0, 0.35, 0))
            m.tube([mid, mid.lerp(t2, 0.5), t2], lambda t, r0=r0: r0 * 0.55 * (1 - 0.6 * t), BARK, BARK_C, seg=6, uv="box")
    return pts


def shell_points(rng, n, rx, ry, y_lo=-0.55, y_hi=1.0, jitter=0.25):
    """n direcoes espalhadas (espiral de Fibonacci) numa casca elipsoidal, com sacudida para a silhueta ficar irregular."""
    out = []
    ga = math.pi * (3 - math.sqrt(5))
    for i in range(n):
        yy = y_hi - (y_hi - y_lo) * (i + 0.5) / n
        r = math.sqrt(max(0.0, 1 - yy * yy))
        a = i * ga + rng.uniform(-jitter, jitter)
        d = Vector((math.cos(a) * r, yy, math.sin(a) * r))
        d += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * jitter * 0.4
        d.normalize()
        out.append(Vector((d.x * rx, d.y * ry, d.z * rx)))
    return out


# ------------------------------------------------------------------ A: tufos
def style_a(name, height, crown, leaf, seed):
    m = MB(name)
    rng = random.Random(seed * 11 + 1)
    top = height - crown * 1.6
    C = Vector((0, top + crown * 0.8, 0))
    tufts = [(C + Vector((0.1 * crown, crown * 0.45, -0.05 * crown)), crown * 0.6)]  # tufo do alto
    n = 10 if crown > 1.6 else 8
    for i, d in enumerate(shell_points(rng, n, crown * 0.8, crown * 0.5, y_lo=-0.7, y_hi=0.75, jitter=0.35)):
        r = crown * rng.choice((0.36, 0.42, 0.48, 0.55, 0.6))
        tufts.append((C + d, r))
    # dois tufos "fora da curva" (galhos que escapam): quebram o contorno redondo
    for k in range(2):
        a = rng.uniform(0, 6.28)
        tufts.append((C + Vector((math.cos(a) * crown * 0.95, rng.uniform(-0.25, 0.1) * crown, math.sin(a) * crown * 0.95)),
                      crown * rng.uniform(0.3, 0.36)))
    proxies = [(c, r * 0.95) for c, r in tufts]
    targets = [c.lerp(C, 0.25) for c, r in tufts[1:6]]
    trunk(m, rng, top + crown * 0.35, crown, targets, base_r=0.23 if crown > 1.6 else 0.19)
    for i, (c, r) in enumerate(tufts):
        bm = _bm_sphere(1.0, 3 if r >= crown * 0.45 else 2)
        blob(bm, seed * 31 + i, 0.07, 2.6)
        flat = -0.42
        for v in bm.verts:
            x, y, z = v.co
            if y < flat:  # fundo do tufo achatado: le como "nuvem" com barriga na sombra
                y = flat + (y - flat) * 0.35
            v.co = Vector((x * r, y * r * 0.84, z * r)) + c
        tint = rng.uniform(0.92, 1.1)
        add_colored(m, bm, LEAF, leaf_color(leaf, C.y, crown * 1.15, [p for j, p in enumerate(proxies) if j != i],
                                            crown * 0.5, tint))
    return m, tufts


# ------------------------------------------------------------------ B: cachos de folhas
def leaf_bm(length, width, fold, droop, thick, lobes=2, stations=5):
    """Folha larga estilizada, solida (lente: borda fina, nervura central grossa), dobrada em V ao longo da nervura e
    caida na ponta. Borda com 'lobes' ondas: o recorte que aparece no contorno. Ao longo de +X, face de cima +Y."""
    bm = bmesh.new()
    top, bot = [], []
    edgeL, edgeR = [], []
    tip = None
    base = bm.verts.new((0, 0, 0))
    for i in range(1, stations + 1):
        s = i / (stations + 1)
        w = width * 0.5 * (math.sin(math.pi * s) ** 0.75) * (1 + 0.18 * math.sin(s * lobes * 2 * math.pi + 0.6))
        y = -droop * s * s
        x = length * s
        edgeL.append(bm.verts.new((x, y + fold * w, -w)))
        edgeR.append(bm.verts.new((x, y + fold * w, w)))
        top.append(bm.verts.new((x, y + thick, 0)))
        bot.append(bm.verts.new((x, y - thick, 0)))
    tip = bm.verts.new((length, -droop, 0))
    for i in range(stations - 1):
        bm.faces.new((edgeL[i], top[i], top[i + 1], edgeL[i + 1]))
        bm.faces.new((top[i], edgeR[i], edgeR[i + 1], top[i + 1]))
        bm.faces.new((edgeL[i + 1], bot[i + 1], bot[i], edgeL[i]))
        bm.faces.new((bot[i + 1], edgeR[i + 1], edgeR[i], bot[i]))
    for a, b in ((edgeL, top), (top, edgeR)):
        bm.faces.new((base, b[0], a[0]) if a is edgeL else (base, a[0], b[0]))
        bm.faces.new((tip, a[-1], b[-1]) if a is edgeL else (tip, b[-1], a[-1]))
    for a, b in ((edgeL, bot), (bot, edgeR)):
        bm.faces.new((base, a[0], b[0]) if a is edgeL else (base, b[0], a[0]))
        bm.faces.new((tip, b[-1], a[-1]) if a is edgeL else (tip, a[-1], b[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def frame_from(axis):
    a = axis.normalized()
    up = Vector((0, 1, 0)) if abs(a.y) < 0.95 else Vector((1, 0, 0))
    s = a.cross(up).normalized()
    u = s.cross(a).normalized()
    return a, u, s


def style_b(name, height, crown, leaf, seed):
    m = MB(name)
    rng = random.Random(seed * 13 + 2)
    top = height - crown * 1.55
    C = Vector((0, top + crown * 0.8, 0))
    # miolo em 4 massas (centro, dois lados, topo): os cachos assentam na superficie de cada uma, entao a silhueta
    # fica em gomos irregulares e o miolo escuro so aparece no fundo dos vaos
    cores = [(C + Vector((0, crown * 0.05, 0)), crown * 0.55), (C + Vector((crown * 0.44, -crown * 0.14, 0.2 * crown)), crown * 0.42),
             (C + Vector((-crown * 0.42, -crown * 0.06, -0.24 * crown)), crown * 0.42),
             (C + Vector((crown * 0.08, crown * 0.5, -crown * 0.06)), crown * 0.38)]
    total = 19 if crown > 1.6 else 14
    area = sum(r * r for _, r in cores)
    clusters = []  # (centro, normal para fora)
    for ci, (cc, cr) in enumerate(cores):
        k = max(3, round(total * cr * cr / area * 1.35))
        for d in shell_points(rng, k, 1.0, 1.0, y_lo=-0.5, y_hi=0.97, jitter=0.3):
            p = cc + d * cr * 1.0
            if any((p - oc).length < orr * 0.92 for oj, (oc, orr) in enumerate(cores) if oj != ci):
                continue
            clusters.append((p, d.normalized()))
    centers = [c for c, _ in clusters]
    proxies = [(c, r) for c, r in cores]
    targets = [c.lerp(C, 0.5) for c, _ in cores[1:]] + [cores[0][0]]
    trunk(m, rng, top + crown * 0.35, crown, targets, base_r=0.23 if crown > 1.6 else 0.19)
    for i, (c, r) in enumerate(cores):
        bm = _bm_sphere(1.0, 2)
        blob(bm, seed * 7 + i, 0.1, 2.4)
        for v in bm.verts:
            v.co = Vector((v.co.x * r * 0.93, v.co.y * r * 0.85, v.co.z * r * 0.93)) + c
        add_colored(m, bm, LEAF, leaf_color(leaf, C.y, crown * 1.2, [], crown * 0.4, 0.6, top_gain=0.3))
    L = crown * 0.4
    for i, (c, out) in enumerate(clusters):
        a, u, s = frame_from(out + Vector((0, 0.3, 0)))
        tint = rng.uniform(0.9, 1.12)
        nl = 5
        twist = rng.uniform(0, 6.28)
        col = leaf_color(leaf, C.y, crown * 1.2, proxies, crown * 0.45, tint)
        for k in range(nl):
            ang = twist + k / nl * 2 * math.pi
            spread = math.radians(rng.uniform(58, 76))  # deitadas sobre a copa, como escamas
            d = (a * math.cos(spread) + (u * math.cos(ang) + s * math.sin(ang)) * math.sin(spread)).normalized()
            ll = L * rng.uniform(0.85, 1.15)
            bm = leaf_bm(ll, ll * 0.72, 0.32, ll * 0.12, ll * 0.05, lobes=2, stations=5)
            # folha ao longo de d, face de cima voltada para fora/cima
            x_ = d
            z_ = x_.cross(out if abs(x_.dot(out)) < 0.95 else Vector((0, 1, 0))).normalized()
            y_ = z_.cross(x_).normalized()
            if y_.dot(out) < 0:
                y_, z_ = -y_, -z_
            roll = rng.uniform(-0.3, 0.3)
            y2 = y_ * math.cos(roll) + z_ * math.sin(roll)
            z2 = x_.cross(y2)
            base_p = c - out * crown * 0.05
            for v in bm.verts:
                lx, ly, lz = v.co
                v.co = base_p + x_ * lx + y2 * ly + z2 * lz  # base destra (sem espelhar: o sentido das faces fica)

            def lcol(p, n, col=col, bp=base_p, ax=x_, ll=ll):
                t = max(0.0, min(1.0, (p - bp).dot(ax) / ll))
                k = 0.72 + 0.42 * t  # pe da folha escuro, ponta clara: cada folha se destaca da vizinha
                return tuple(c * k for c in col(p, n))
            add_colored(m, bm, LEAF, lcol)
    return m, [(c, crown * 0.32) for c in centers]


# ------------------------------------------------------------------ C: camadas esculpidas
def tier_bm(R, H, lobes, depth, seed, seg=30, rows=8, lip=0.32):
    """Uma camada da copa: volume de revolucao fechado (polo embaixo e em cima) com borda saliente (`lip`, a aba que
    faz sombra na camada de baixo) e reentrancias em V entre lobos arredondados (|sin|^0.55)."""
    rnd = random.Random(seed)
    ph = rnd.uniform(0, 6.28)
    ph2 = rnd.uniform(0, 6.28)
    bm = bmesh.new()
    # perfil (raio relativo, altura relativa) de baixo para cima: barriga recolhida, aba, ombro, topo
    prof = [(0.0, 0.0), (0.42, 0.04), (0.78, 0.16), (1.0, lip), (0.97, lip + 0.14), (0.84, 0.66), (0.6, 0.86), (0.3, 0.97), (0.0, 1.0)]
    rings = []
    bot = bm.verts.new((0, 0, 0))
    topv = bm.verts.new((0, H, 0))
    for (pr, py) in prof[1:-1]:
        ring = []
        lw = math.sin(min(1.0, py / 0.75) * math.pi) ** 0.6  # reentrancia forte na aba, some no topo e embaixo
        for k in range(seg):
            th = 2 * math.pi * k / seg
            lobe = abs(math.sin(lobes * th / 2 + ph)) ** 0.55
            wob = 0.06 * math.sin(2 * th + ph2) + 0.04 * math.sin(3 * th + ph)
            r = R * pr * (1 - depth * lw * (1 - lobe) + wob)
            ring.append(bm.verts.new((math.cos(th) * r, H * py, math.sin(th) * r)))
        rings.append(ring)
    for k in range(seg):
        j = (k + 1) % seg
        bm.faces.new((bot, rings[0][j], rings[0][k]))
        bm.faces.new((topv, rings[-1][k], rings[-1][j]))
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def style_c(name, height, crown, leaf, seed):
    m = MB(name)
    rng = random.Random(seed * 17 + 3)
    top = height - crown * 1.55
    big = crown > 1.6
    # camadas de baixo para cima: (raio, altura, y da base, deslocamento lateral, lobos)
    spec = [(1.0, 0.78, -0.05, 0.0, 7), (0.8, 0.74, 0.36, 0.1, 6), (0.56, 0.66, 0.72, -0.08, 5)]
    if big:
        spec.insert(1, (0.9, 0.76, 0.17, -0.07, 7))
        spec = [(r, h, y * 1.0, o, l) for r, h, y, o, l in spec]
    y0 = top
    tiers = []
    for i, (r, h, y, off, lobes) in enumerate(spec):
        R = crown * r
        H = crown * h
        a = rng.uniform(0, 6.28)
        c = Vector((math.cos(a) * off * crown, y0 + y * crown * 1.25, math.sin(a) * off * crown))
        tiers.append((c, R, H, lobes))
    proxies = [(c + Vector((0, H * 0.5, 0)), min(R, H) * 0.95) for c, R, H, _ in tiers]
    C = Vector((0, top + crown * 0.6, 0))
    targets = [Vector((math.cos(k * 2.1) * crown * 0.45, tiers[0][0].y + crown * 0.25, math.sin(k * 2.1) * crown * 0.45))
               for k in range(3)]
    trunk(m, rng, top + crown * 0.35, crown, targets, base_r=0.23 if big else 0.19)
    for i, (c, R, H, lobes) in enumerate(tiers):
        bm = tier_bm(R, H, lobes, 0.3, seed * 5 + i, seg=30 if big else 26, rows=8)
        tilt = rng.uniform(-0.06, 0.06)
        for v in bm.verts:
            x, y, z = v.co
            v.co = Vector((x, y + x * tilt, z)) + c
        tint = 0.94 + 0.05 * i
        add_colored(m, bm, LEAF, leaf_color(leaf, C.y, crown * 1.3, [p for j, p in enumerate(proxies) if j != i],
                                            crown * 0.42, tint))
    return m, [(c + Vector((0, H * 0.5, 0)), R) for c, R, H, _ in tiers]


# ------------------------------------------------------------------ cena e saida
def materials():
    mats = {}
    for name, h in ((LEAF, "#5DB043"), (BARK, "#7A5636")):
        mt = bpy.data.materials.new(name)
        mt.use_nodes = True
        b = mt.node_tree.nodes["Principled BSDF"]
        c = lin(hexc(h)) + (1.0,)
        b.inputs["Base Color"].default_value = c
        b.inputs["Roughness"].default_value = 0.8
        mt.diffuse_color = c
        mt["provisional"] = True
        mats[name] = mt
    return mats


def bounds(mb):
    xs = [v.x for v in mb.verts]
    ys = [v.y for v in mb.verts]
    zs = [v.z for v in mb.verts]
    return [round(max(xs) - min(xs), 3), round(max(ys) - min(ys), 3), round(max(zs) - min(zs), 3)]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    mats = materials()
    col = bpy.data.collections.new("G28_Estudo")
    bpy.context.scene.collection.children.link(col)
    info = {"estudo": "RB-R1 G28", "status": "estudo (provisorio), nao entra no jogo", "arvores": {}}
    objs = []
    for si, (style, fn) in enumerate((("A", style_a), ("B", style_b), ("C", style_c))):
        for zi, (size, p) in enumerate(SIZES.items()):
            name = "g28_%s_%s" % (style, size)
            mb, _ = fn(name, p["height"], p["crown"], p["leaf"], p["seed"])
            per = {}
            for f, mi in zip(mb.faces, mb.fmat):
                per[mb.mats[mi]] = per.get(mb.mats[mi], 0) + len(f) - 2
            ob = mb.to_object(mats, col, smooth_angle={"A": 55.0, "B": 30.0, "C": 40.0}[style])
            ob.location = (si * 6.0, 0, zi * 6.0)  # so no .blend; o GLB sai com cada arvore na origem (abaixo)
            objs.append(ob)
            info["arvores"][name] = {"estilo": style, "tamanho": size, "triangulos": mb.tris(), "tris_por_material": per,
                                     "tamanho_m": bounds(mb), "materiais": mb.mats, "alpha": False}
            print("G28", name, "tris", mb.tris(), per, "m", bounds(mb))
    blend = os.path.join(HERE, "g28_trees.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    for ob in objs:
        ob.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    glb = os.path.join(HERE, "g28_trees.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_materials="EXPORT", export_cameras=False, export_lights=False, export_extras=False,
                              export_vertex_color="ACTIVE", export_normals=True, export_tangents=False,
                              export_texcoords=True, export_image_format="NONE")
    import hashlib
    for p, k in ((glb, "glb"), (blend, "blend")):
        with open(p, "rb") as f:
            info[k + "_sha256"] = hashlib.sha256(f.read()).hexdigest()
        info[k + "_bytes"] = os.path.getsize(p)
    with open(os.path.join(HERE, "g28_trees.info.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, indent=1, ensure_ascii=False)
    print("G28 ok", glb)


if __name__ == "__main__":  # importavel pela rodada 2 (build_g28_galhos.py)
    main()
