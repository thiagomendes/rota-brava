"""Rota Brava · Mundo v2 · RB-R1 G28b · textura das placas de folhagem (raminho com folhas), desenhada por formula
(Pillow): poligonos de folha com nervuras, 3 hastes. Nada baixado, nenhum modelo de imagem. Tons de cinza claro: o verde
vem da cor de vertice (verdes do kit). Alpha recortado (o shader wv2_leafcard usa alpha scissor), supersample 4x.
Origem: source_art/studies/g28/make_leafcard.py (estudo G28, opcao E escolhida por Thiago).
Roda FORA do Blender (python3 com Pillow), e o build do mundo NAO a chama (a textura e estavel; refazer so se mudar):
  python3 source_art/environment_v2/wv2_leafcard.py  ->  game/assets/textures/environment_v2/leafcard_albedo.png (512x512 RGBA)
"""
import math
import os
import random

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "game", "assets", "textures", "environment_v2", "leafcard_albedo.png")
N = 512
SS = 4
S = N * SS
rng = random.Random(28)
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)


def leaf(cx, cy, ang, L, W, tone):
    """Folha em gota (ponta fina, ombro largo), com nervura central e 3 pares de nervuras laterais mais escuras."""
    pts = []
    n = 24
    for i in range(n + 1):
        t = i / n
        w = W * (math.sin(math.pi * t) ** 0.8) * (1.0 - 0.25 * t)
        pts.append((t * L, w))
    pts = pts + [(x, -y) for x, y in reversed(pts[1:-1])]
    ca, sa = math.cos(ang), math.sin(ang)
    poly = [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]
    g = int(255 * tone)
    d.polygon(poly, fill=(g, g, g, 255))
    # borda levemente mais escura (le como contorno de desenho, sem linha preta)
    d.line(poly + [poly[0]], fill=(int(g * 0.8),) * 3 + (255,), width=int(SS * 2.2))
    rib = int(g * 0.72)
    d.line([(cx, cy), (cx + L * 0.92 * ca, cy + L * 0.92 * sa)], fill=(rib, rib, rib, 255), width=int(SS * 2.5))
    for k in (0.3, 0.5, 0.7):
        bx, by = cx + L * k * ca, cy + L * k * sa
        for sgn in (-1, 1):
            a2 = ang + sgn * 0.75
            ln = W * 0.75 * (1 - abs(k - 0.4))
            d.line([(bx, by), (bx + ln * math.cos(a2), by + ln * math.sin(a2))], fill=(rib, rib, rib, 255), width=int(SS * 1.4))


# raminho: sobe do pe do cartao e abre em 3 hastes (centro e duas a +-38 graus); folhas aos pares em cada haste
leaves = []
for hs, (a0, Lst) in enumerate(((0.0, 0.62), (-0.66, 0.46), (0.66, 0.46))):
    base = (S * 0.5, S * 0.97) if hs == 0 else (S * 0.5, S * 0.72)
    stem = [base]
    for i in range(1, 6):
        t = i / 5
        a = -math.pi / 2 + a0 * (0.6 + 0.4 * t)
        px_, py_ = stem[-1]
        stem.append((px_ + math.cos(a) * S * Lst / 5, py_ + math.sin(a) * S * Lst / 5))
    d.line(stem, fill=(120, 100, 80, 255), width=int(SS * (6 if hs == 0 else 4.5)))
    for i, (sx, sy) in enumerate(stem[2:]):
        for sgn in (-1, 1):
            ang = -math.pi / 2 + a0 + sgn * rng.uniform(0.9, 1.3)
            L = S * rng.uniform(0.17, 0.21) * (1.0 - 0.06 * i)
            leaves.append((sx, sy, ang, L, L * 0.44, rng.uniform(0.78, 1.0)))
    leaves.append((stem[-1][0], stem[-1][1], -math.pi / 2 + a0, S * 0.2, S * 0.085, 0.95))
# desenha de tras para frente: as de baixo por cima (sombra de sobreposicao implicita pelos tons)
for lf in sorted(leaves, key=lambda v: v[1]):
    leaf(*lf)
out = im.resize((N, N), Image.LANCZOS)
# alpha limpo: o scissor corta em 0,5; a cor da borda transparente puxa para o verde medio (sem halo escuro no mip)
px = out.load()
for y in range(N):
    for x in range(N):
        r, g, b, a = px[x, y]
        if a < 8:
            px[x, y] = (200, 200, 200, 0)
out.save(os.path.abspath(OUT), optimize=True)
print("leafcard ok")
