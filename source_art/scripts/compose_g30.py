"""RB-R1 G30: monta as pranchas das capturas da Godot (tools/capture_g30.gd).

Uso: python3 source_art/scripts/compose_g30.py <pasta das capturas>
Gera <pasta>/prancha_<heroi>.png (linha por gesto: frente, 3/4 e os 5 instantes da sequencia) e
<pasta>/prancha_principal.png (os 3 herois x 5 gestos, frente e 3/4 no quadro principal).
"""
import os
import sys

from PIL import Image, ImageDraw

D = os.path.abspath(sys.argv[1])
HEROES = ("rastro", "pico", "leme")
CLIPS = ("look_far", "think", "nod", "shrug", "explain")
W, H = 280, 320


def tile(name):
    p = os.path.join(D, name + ".png")
    im = Image.open(p).convert("RGB") if os.path.exists(p) else Image.new("RGB", (W, H), (60, 0, 0))
    return im.resize((W, H))


def label(im, text):
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, len(text) * 7 + 8, 16), fill=(0, 0, 0))
    d.text((4, 2), text, fill=(255, 255, 255))
    return im


for h in HEROES:
    cols = ["frente", "34"] + ["seq%d" % i for i in range(5)]
    out = Image.new("RGB", (W * len(cols), H * len(CLIPS)), (240, 238, 232))
    for j, c in enumerate(CLIPS):
        for i, v in enumerate(cols):
            out.paste(label(tile("%s_%s_%s" % (h, c, v)), "%s %s" % (c, v)), (W * i, H * j))
    out.save(os.path.join(D, "prancha_%s.png" % h))
    print("PRANCHA", h)
out = Image.new("RGB", (W * 2 * len(CLIPS), H * len(HEROES)), (240, 238, 232))
for j, h in enumerate(HEROES):
    for i, c in enumerate(CLIPS):
        for k, v in enumerate(("frente", "34")):
            out.paste(label(tile("%s_%s_%s" % (h, c, v)), "%s %s %s" % (h, c, v)), (W * (2 * i + k), H * j))
out.save(os.path.join(D, "prancha_principal.png"))
print("PRANCHA principal")
# tira do arco de entrada do explain (6 quadros, 0,1 a 0,6 s) e prancha so de look_far/explain, frente e 3/4
for h in HEROES:
    out = Image.new("RGB", (W * 6, H), (240, 238, 232))
    for k in range(6):
        out.paste(label(tile("%s_explain_tira%d" % (h, k)), "%s explain %.1f s" % (h, 0.1 + 0.1 * k)), (W * k, 0))
    out.save(os.path.join(D, "tira_explain_%s.png" % h))
out = Image.new("RGB", (W * 4, H * len(HEROES)), (240, 238, 232))
for j, h in enumerate(HEROES):
    for i, (c, v) in enumerate((("look_far", "frente"), ("look_far", "34"), ("explain", "frente"), ("explain", "34"))):
        out.paste(label(tile("%s_%s_%s" % (h, c, v)), "%s %s %s" % (h, c, v)), (W * i, H * j))
out.save(os.path.join(D, "prancha_look_far_explain.png"))
print("PRANCHA look_far/explain e tiras")
