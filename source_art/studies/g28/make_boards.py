"""G28: monta as pranchas comparativas (PNG <= ~1 MB) a partir das capturas em captures/g28/.
Uso: python3 source_art/studies/g28/make_boards.py <captures/g28> <docs/proposals/g28>   (precisa de Pillow)
ESTUDO."""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SRC, DST = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
os.makedirs(DST, exist_ok=True)
info = json.load(open(os.path.join(HERE, "g28_trees.info.json"), encoding="utf-8"))["arvores"]
CUR = {"G": 4952, "M": 3672}  # tree_a / tree_c (source_art/environment_v2/world_v2.info.json)


def font(sz):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default()


def save_small(im, path, colors=256):
    im.convert("RGB").quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(path, optimize=True)
    kb = os.path.getsize(path) / 1024
    print("prancha", path, "%.0f KB" % kb)


def board(rows, cols, name, title, tw=400, th=225, label_w=170):
    pad = 6
    head = 64
    W = label_w + len(cols) * (tw + pad) + pad
    H = head + 26 + len(rows) * (th + pad) + pad
    im = Image.new("RGB", (W, H), (250, 246, 238))
    d = ImageDraw.Draw(im)
    d.text((pad + 4, 14), title, fill=(40, 40, 40), font=font(26))
    for ci, (ctitle, _) in enumerate(cols):
        d.text((label_w + pad + ci * (tw + pad) + 4, head), ctitle, fill=(60, 60, 60), font=font(17))
    for ri, (rlabel, rkey) in enumerate(rows):
        y = head + 26 + pad + ri * (th + pad)
        lines = rlabel.split("\n")
        for li, ln in enumerate(lines):
            d.text((pad + 4, y + 8 + li * 22), ln, fill=(30, 30, 30) if li == 0 else (90, 90, 90), font=font(19 if li == 0 else 14))
        for ci, (_, pat) in enumerate(cols):
            p = os.path.join(SRC, pat.format(k=rkey) + ".png")
            if not os.path.exists(p):
                continue
            t = Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS)
            im.paste(t, (label_w + pad + ci * (tw + pad), y))
    save_small(im, os.path.join(DST, name))


def label(k):
    if k == "atual":
        return "ATUAL\nG %d / M %d tris" % (CUR["G"], CUR["M"])
    g, m = info["g28_%s_G" % k]["triangulos"], info["g28_%s_M" % k]["triangulos"]
    nm = {"A": "tufos", "B": "cachos", "C": "camadas"}[k]
    return "%s · %s\nG %d / M %d tris" % (k, nm, g, m)


rows = [(label(k), k) for k in ("atual", "A", "B", "C")]
board(rows, [("Trio, dia", "trio_{k}_dia"), ("Trio, noite", "trio_{k}_noite"), ("Margem (321 árvores trocadas), dia", "rua_{k}_dia"),
             ("Margem, noite", "rua_{k}_noite")], "g28_prancha_comparativa.png",
      "G28 · árvores: atual x A (tufos) x B (cachos) x C (camadas) · câmera do jogo")
board(rows[1:], [("Lado a lado: atual G, atual M | opção M, opção G", "lado_{k}"),
                 ("Pontilhado G24a2 (árvore na frente da câmera)", "pontilhado_{k}")],
      "g28_prancha_lado_a_lado.png", "G28 · lado a lado com a árvore atual e pontilhado", tw=560, th=315)
# capturas soltas em tamanho de leitura (960x540)
for n in ("trio_A_dia", "trio_B_dia", "trio_C_dia", "trio_atual_dia", "trio_A_noite", "trio_B_noite", "trio_C_noite",
          "rua_A_dia", "rua_B_dia", "rua_C_dia", "rua_atual_dia", "lado_A", "lado_B", "lado_C", "malha_solida", "malha_aramado"):
    p = os.path.join(SRC, n + ".png")
    if os.path.exists(p):
        save_small(Image.open(p).resize((960, 540), Image.LANCZOS), os.path.join(DST, n + ".png"))
