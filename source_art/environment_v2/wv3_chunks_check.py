"""RB-M1 M1-P4 · prova de que os pedacos de PERTO do wv2_static.glb sao as mesmas faces de antes (posicao, normal, UV,
cor e material de cada vertice de cada triangulo), so redistribuidas. Python + numpy, fora do Blender.

Uso: python3 source_art/environment_v2/wv3_chunks_check.py <glb_antigo> <glb_novo>
  (glb antigo: git show <commit>:game/assets/models/environment_v2/wv2_static.glb > /tmp/antigo.glb)
Compara o multiconjunto de triangulos (vertices arredondados: posicao 0,1 mm, UV 0,1 mm, cor 1/255) do antigo inteiro
com o dos nos novos que NAO terminam em "_far"; as normais de cada vertice, casadas pelo resto, tem de diferir menos de
NORMAL_TOL_DEG (a normal gravada como normal propria no pedaco volta com o arredondamento do Blender; medido 0,04 grau).
Os "_far" (versao de longe) e "_mid" (casa media do minimo) sao contados a parte.
"""
import collections
import json
import struct
import sys

import numpy as np

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
NORMAL_TOL_DEG = 0.5


def load(path):
    b = open(path, "rb").read()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack("<I", b[off:off + 4])[0]
    return j, b[off + 8:off + 8 + bl]


def acc(j, bin_, ai):
    a = j["accessors"][ai]
    bv = j["bufferViews"][a["bufferView"]]
    dt = np.dtype(COMP[a["componentType"]])
    n = NC[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", dt.itemsize * n)
    raw = np.frombuffer(bin_, dtype=np.uint8, count=a["count"] * stride, offset=start).reshape(a["count"], stride)
    arr = raw[:, :dt.itemsize * n].copy().view(dt).reshape(a["count"], n)
    if a.get("normalized"):
        arr = arr.astype(np.float64) / np.iinfo(dt).max
    return arr


def tris(path):
    """{nome do no: Counter(chave do triangulo)} (os nos do cenario estao na origem, sem transformacao)."""
    j, bin_ = load(path)
    out = {}
    for nd in j["nodes"]:
        if "mesh" not in nd:
            continue
        assert not any(k in nd for k in ("translation", "rotation", "scale", "matrix")), nd["name"]
        c = {}
        for pr in j["meshes"][nd["mesh"]]["primitives"]:
            mat = j["materials"][pr["material"]]["name"]
            at = pr["attributes"]
            p = np.round(acc(j, bin_, at["POSITION"]) * 1e4).astype(np.int64)
            nrm = acc(j, bin_, at["NORMAL"])
            uv = np.round(acc(j, bin_, at["TEXCOORD_0"]) * 1e4).astype(np.int64)
            col = np.round(acc(j, bin_, at["COLOR_0"]) * 255).astype(np.int64)
            v = [tuple(r) for r in np.concatenate([p, uv, col], axis=1)]
            idx = acc(j, bin_, pr["indices"]).reshape(-1, 3)
            for tri in idx:
                # mesma face mesmo com outra ordem de vertices no buffer
                t = sorted(((v[i], i) for i in tri), key=lambda x: x[0])
                c.setdefault((mat, tuple(x[0] for x in t)), []).append(np.array([nrm[x[1]] for x in t]))
        out[nd["name"]] = c
    return out


def _merge(ds):
    out = {}
    for d in ds:
        for k, ls in d.items():
            out.setdefault(k, []).extend(ls)
    return out


def _count(d):
    return sum(len(v) for v in d.values())


def _diff(a, b):
    """Triangulos de `a` sem par em `b` (mesmo resto; normais a menos de NORMAL_TOL_DEG). Devolve (faltam, pior_grau)."""
    cos_tol = np.cos(np.radians(NORMAL_TOL_DEG))
    miss = collections.Counter()
    worst = 0.0
    for k, la in a.items():
        lb = list(b.get(k, []))
        for na in la:
            hit = -1
            for i, nb in enumerate(lb):
                cs = np.sum(na * nb, axis=1) / (np.linalg.norm(na, axis=1) * np.linalg.norm(nb, axis=1))
                if np.all(cs >= cos_tol):
                    hit = i
                    worst = max(worst, float(np.degrees(np.arccos(np.clip(cs.min(), -1, 1)))))
                    break
            if hit < 0:
                miss[k] += 1
            else:
                lb.pop(hit)
    return miss, worst


def main():
    old = tris(sys.argv[1])
    new = tris(sys.argv[2])
    a = _merge(old.values())
    near = _merge(c for n, c in new.items() if not n.endswith(("_far", "_mid")))
    far = _merge(c for n, c in new.items() if n.endswith(("_far", "_mid")))
    miss, worst = _diff(a, near)
    extra, _ = _diff(near, a)
    print("antigo: %d nos, %d triangulos" % (len(old), _count(a)))
    print("novo: %d nos de perto/terreno, %d triangulos; %d nos de longe/medios, %d triangulos" % (
        len([n for n in new if not n.endswith(("_far", "_mid"))]), _count(near), len([n for n in new if n.endswith(("_far", "_mid"))]),
        _count(far)))
    print("faltam no novo: %d; sobram no novo: %d; maior diferenca de normal casada: %.3f grau" % (
        sum(miss.values()), sum(extra.values()), worst))
    for k in list(miss)[:5]:
        print("  falta", k[0], k[1][0][:3])
    for k in list(extra)[:5]:
        print("  sobra", k[0], k[1][0][:3])
    sys.exit(0 if not miss and not extra else 1)


if __name__ == "__main__":
    main()
