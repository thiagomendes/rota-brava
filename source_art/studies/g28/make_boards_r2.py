"""G28 rodada 2: pranchas (PNG <= ~1 MB) das opcoes "galhos com folhas" D/E/F contra a atual, a partir de captures/g28/r2_*.
Uso: python3 source_art/studies/g28/make_boards_r2.py <captures/g28> <docs/proposals/g28>   (Pillow). ESTUDO."""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont, ImageStat

SRC, DST = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
os.makedirs(DST, exist_ok=True)
info = json.load(open(os.path.join(HERE, "g28_galhos.info.json"), encoding="utf-8"))["arvores"]
CUR = {"G": 4952, "M": 3672}
NAMES = {"D": "folhas soltas", "E": "cartões scissor", "F": "híbrido"}


def font(sz):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default()


def save_small(im, path):
    im.convert("RGB").quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(path, optimize=True)
    print("prancha", path, "%.0f KB" % (os.path.getsize(path) / 1024))


def label(k):
    if k == "atual":
        return "ATUAL (esferas)\nG %d / M %d tris" % (CUR["G"], CUR["M"])
    return "%s · %s\nG %d / M %d tris" % (k, NAMES[k], info["g28_%s_G" % k]["triangulos"], info["g28_%s_M" % k]["triangulos"])


def board(rows, cols, name, title, tw=400, th=225, label_w=190):
    pad, head = 6, 64
    W = label_w + len(cols) * (tw + pad) + pad
    H = head + 26 + len(rows) * (th + pad) + pad
    im = Image.new("RGB", (W, H), (250, 246, 238))
    d = ImageDraw.Draw(im)
    d.text((pad + 4, 14), title, fill=(40, 40, 40), font=font(26))
    for ci, (ct, _) in enumerate(cols):
        d.text((label_w + pad + ci * (tw + pad) + 4, head), ct, fill=(60, 60, 60), font=font(17))
    for ri, k in enumerate(rows):
        y = head + 26 + pad + ri * (th + pad)
        for li, ln in enumerate(label(k).split("\n")):
            d.text((pad + 4, y + 8 + li * 22), ln, fill=(30, 30, 30) if li == 0 else (90, 90, 90), font=font(18 if li == 0 else 14))
        for ci, (_, pat) in enumerate(cols):
            p = os.path.join(SRC, pat.format(k=k) + ".png")
            if os.path.exists(p):
                im.paste(Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS), (label_w + pad + ci * (tw + pad), y))
    save_small(im, os.path.join(DST, name))


rows = ["atual", "D", "E", "F"]
board(rows, [("Trio, dia", "r2_trio_{k}_dia"), ("Trio, noite", "r2_trio_{k}_noite"),
             ("Margem, dia (LOD perto/longe)", "r2_rua_{k}_dia"), ("Margem, noite", "r2_rua_{k}_noite")],
      "g28_r2_prancha_comparativa.png", "G28 rodada 2 · galhos com folhas: atual x D x E x F · câmera do jogo")
board(rows[1:], [("Lado a lado: atual G, atual M | opção M, opção G", "r2_lado_{k}"),
                 ("Pontilhado G24a2", "r2_pontilhado_{k}"), ("Close: árvore a 3 m do herói", "r2_close_{k}")],
      "g28_r2_prancha_lado_a_lado.png", "G28 rodada 2 · lado a lado, pontilhado e close", tw=480, th=270)
for n in ("r2_close_D", "r2_close_E", "r2_close_F", "r2_close_atual", "r2_malha_solida", "r2_malha_aramado"):
    p = os.path.join(SRC, n + ".png")
    if os.path.exists(p):
        save_small(Image.open(p).resize((960, 540), Image.LANCZOS), os.path.join(DST, n + ".png"))
# overdraw: brilho medio do passe de depuracao (proporcional as camadas desenhadas), relativo a atual
od = {}
for k in rows:
    p = os.path.join(SRC, "r2_overdraw_%s.png" % k)
    if os.path.exists(p):
        od[k] = ImageStat.Stat(Image.open(p).convert("L")).mean[0]
if "atual" in od:
    for k, v in od.items():
        print("overdraw %s media=%.1f relativo=%.2f" % (k, v, v / od["atual"]))
# luminancia media das noites (consistencia da luz entre tomadas)
for k in rows:
    for t in ("trio", "rua"):
        p = os.path.join(SRC, "r2_%s_%s_noite.png" % (t, k))
        q = os.path.join(SRC, "r2_%s_%s_dia.png" % (t, k))
        if os.path.exists(p) and os.path.exists(q):
            print("luz %s %s dia=%.1f noite=%.1f" % (t, k, ImageStat.Stat(Image.open(q).convert("L")).mean[0],
                                                   ImageStat.Stat(Image.open(p).convert("L")).mean[0]))
