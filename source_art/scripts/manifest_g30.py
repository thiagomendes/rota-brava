"""RB-R1 G30: atualiza no source_art/manifest.json as entradas rastro_v2, pico_v2 e leme_v2 (sha256, bytes, duracoes dos
clipes, gestos G30, nota e fontes novas) a partir dos GLB e info.json reexportados. Malha e materiais nao mudam
(conferido: triangulos e materiais iguais ao info.json; canal a canal em g30_compare_glb.py).

Uso: python3 source_art/scripts/manifest_g30.py
"""
import hashlib
import json
import os

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
MAN = os.path.join(REPO, "source_art", "manifest.json")
NOTE = ("RB-R1 G30 (2026-11-28): gestos de fala look_far, think, nod, shrug e explain (1,3-2,0 s, sem laco), comecando e "
        "terminando no quadro 0 do idle; look_far = apontar longe (rodada 3, decisao de Thiago); mao do queixo a partir "
        "da malha da cabeca; mao e antebraco sem cruzar cabeca nem tronco em nenhum quadro (g30_check.py). Malha, materiais, texturas, ossos e clipes antigos sem mudanca (regravados por "
        "build_%s_v2.py --anim-only; g30_compare_glb.py). PROVISORIO.")
NEW_SRC = ["source_art/scripts/hero_gestures_g30.py", "source_art/scripts/g30_check.py", "source_art/scripts/g30_compare_glb.py",
           "source_art/scripts/g30_dev.py", "source_art/scripts/compose_g30.py", "tools/capture_g30.gd"]


def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


with open(MAN, encoding="utf-8") as f:
    man = json.load(f)
for a in man["ativos"]:
    if a["id"] not in ("rastro_v2", "pico_v2", "leme_v2"):
        continue
    hid = a["id"][:-3]
    with open(os.path.join(REPO, "source_art", "characters", a["id"], a["id"] + ".info.json"), encoding="utf-8") as f:
        info = json.load(f)
    glb = os.path.join(REPO, a["saida_glb"])
    a["glb_sha256"] = sha(glb)
    a["glb_bytes"] = os.path.getsize(glb)
    assert a["triangulos"] == info["tris"], (a["id"], a["triangulos"], info["tris"])
    assert sorted(a["materiais"]) == sorted(info["materials"]), a["id"]
    assert a["ossos"] == info["bones"], a["id"]
    a["animacoes_duracao_s"] = {k: round((v[1] - v[0]) / 30.0, 4) for k, v in sorted(info["animations"].items())
                                if not k.endswith(("_key", "_gear", "_hand"))}
    a["gestos_g30"] = {"clipes": ["look_far", "think", "nod", "shrug", "explain"],
                       "quadro_principal_s": info["g30"]["quadro_principal_s"],
                       "auditoria": "source_art/characters/%s/%s.g30_check.json" % (a["id"], a["id"])}
    a["nota_g30"] = NOTE % hid
    for s in NEW_SRC + ["source_art/characters/%s/%s.g30_check.json" % (a["id"], a["id"])]:
        if s not in a["origem"]:
            a["origem"].append(s)
    print(a["id"], a["glb_sha256"], a["glb_bytes"], len(a["animacoes_duracao_s"]))
with open(MAN, "w", encoding="utf-8") as f:
    json.dump(man, f, indent=2, ensure_ascii=False)
    f.write("\n")
