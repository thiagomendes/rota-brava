"""RB-R1 G28b: prancha antes x depois (x medio, densidade 0,6) das capturas de tools/capture_g28b.gd. PNG <= ~1 MB.
Uso: python3 tools/g28b_board.py <captures/g28b> <saida.png>   (Pillow)"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
ROWS = ["trio_dia", "trio_noite", "margem_dia", "margem_noite", "rua_dia", "morro_dia", "morro_noite", "pontilhado"]
COLS = [("antes (esferas)", "antes"), ("depois (galhos + placas)", "depois"), ("depois, densidade 0,6 (medio/baixo)", "medio")]
TW, TH, PAD, LW, HEAD = 420, 236, 6, 150, 60


def font(sz):
    p = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    return ImageFont.truetype(p, sz) if os.path.exists(p) else ImageFont.load_default()


W = LW + len(COLS) * (TW + PAD) + PAD
H = HEAD + 24 + len(ROWS) * (TH + PAD)
im = Image.new("RGB", (W, H), (250, 246, 238))
d = ImageDraw.Draw(im)
d.text((PAD + 4, 12), "G28b · árvores no jogo: antes x depois · câmera do jogo", fill=(40, 40, 40), font=font(24))
for ci, (t, _) in enumerate(COLS):
    d.text((LW + PAD + ci * (TW + PAD) + 4, HEAD), t, fill=(60, 60, 60), font=font(16))
for ri, r in enumerate(ROWS):
    y = HEAD + 24 + PAD + ri * (TH + PAD)
    d.text((PAD + 4, y + 8), r.replace("_", " "), fill=(30, 30, 30), font=font(17))
    for ci, (_, tag) in enumerate(COLS):
        p = os.path.join(SRC, "%s_%s.png" % (tag, r))
        if os.path.exists(p):
            im.paste(Image.open(p).convert("RGB").resize((TW, TH), Image.LANCZOS), (LW + PAD + ci * (TW + PAD), y))
im.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(OUT, optimize=True)
print(OUT, "%.0f KB" % (os.path.getsize(OUT) / 1024))
