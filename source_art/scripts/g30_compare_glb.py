"""RB-R1 G30: prova por script de que a reexportacao de um heroi v2 so ACRESCENTOU clipes.

Compara o GLB antigo com o novo, canal a canal:
  - malhas: cada primitiva (atributos POSITION/NORMAL/TEXCOORD/JOINTS/WEIGHTS, indices, alvos de shape key) com os mesmos
    valores, mesmo material e mesmos nomes de shape key;
  - materiais: JSON igual (fora os indices de textura) e as texturas iguais (bytes; se o JPEG mudar, pixel a pixel);
  - esqueleto: mesmos ossos, mesma ordem, matrizes inversas de bind e TRS de repouso dos nos iguais;
  - animacoes antigas: mesmo conjunto de canais (no + propriedade) e, em cada canal, os mesmos tempos e valores.
Animacoes novas sao listadas a parte. Saida 0 se tudo igual (diferenca maxima 0, sem tolerancia), 1 se nao.

Uso: python3 source_art/scripts/g30_compare_glb.py <antigo.glb> <novo.glb> [--json saida.json]
"""
import io
import json
import struct
import sys

import numpy as np

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}


def load(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, ver, total = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", path
    off = 12
    js, bin_ = None, b""
    while off < total:
        ln, typ = struct.unpack_from("<II", data, off)
        chunk = data[off + 8: off + 8 + ln]
        if typ == 0x4E4F534A:
            js = json.loads(chunk.decode("utf-8"))
        elif typ == 0x004E4942:
            bin_ = chunk
        off += 8 + ln
    return js, bin_


def view_bytes(js, bin_, vi):
    bv = js["bufferViews"][vi]
    o = bv.get("byteOffset", 0)
    return bin_[o: o + bv["byteLength"]], bv.get("byteStride")


def accessor(js, bin_, ai):
    a = js["accessors"][ai]
    dt = np.dtype(COMP[a["componentType"]])
    nc = NCOMP[a["type"]]
    n = a["count"]
    if "bufferView" not in a:
        return np.zeros((n, nc), dt)
    raw, stride = view_bytes(js, bin_, a["bufferView"])
    base = a.get("byteOffset", 0)
    if stride and stride != dt.itemsize * nc:
        out = np.empty((n, nc), dt)
        for i in range(n):
            out[i] = np.frombuffer(raw, dt, nc, base + i * stride)
        return out
    return np.frombuffer(raw, dt, n * nc, base).reshape(n, nc)


def node_name(js, i):
    return js["nodes"][i].get("name", "#%d" % i)


def diff(a, b):
    if a.shape != b.shape:
        return float("inf")
    if a.size == 0:
        return 0.0
    return float(np.max(np.abs(a.astype(np.float64) - b.astype(np.float64))))


def image_bytes(js, bin_, ii):
    im = js["images"][ii]
    return view_bytes(js, bin_, im["bufferView"])[0]


def compare(old_p, new_p):
    A, a_bin = load(old_p)
    B, b_bin = load(new_p)
    rep = {"antigo": old_p, "novo": new_p, "malhas": {}, "materiais": {}, "texturas": {}, "esqueleto": {}, "animacoes": {},
           "animacoes_novas": [], "diferencas": []}
    bad = rep["diferencas"]
    # --- malhas
    bm = {m["name"]: m for m in B["meshes"]}
    for m in A["meshes"]:
        n = m["name"]
        if n not in bm:
            bad.append("malha ausente: " + n)
            continue
        m2 = bm[n]
        if m.get("extras", {}).get("targetNames") != m2.get("extras", {}).get("targetNames"):
            bad.append("nomes de shape key mudaram: " + n)
        worst = 0.0
        if len(m["primitives"]) != len(m2["primitives"]):
            bad.append("primitivas mudaram: " + n)
            continue
        for p, p2 in zip(m["primitives"], m2["primitives"]):
            if set(p["attributes"]) != set(p2["attributes"]):
                bad.append("atributos mudaram: " + n)
            for k in p["attributes"]:
                worst = max(worst, diff(accessor(A, a_bin, p["attributes"][k]), accessor(B, b_bin, p2["attributes"][k])))
            if "indices" in p:
                worst = max(worst, diff(accessor(A, a_bin, p["indices"]), accessor(B, b_bin, p2["indices"])))
            for t, t2 in zip(p.get("targets", []), p2.get("targets", [])):
                for k in t:
                    worst = max(worst, diff(accessor(A, a_bin, t[k]), accessor(B, b_bin, t2[k])))
            if len(p.get("targets", [])) != len(p2.get("targets", [])):
                bad.append("alvos mudaram: " + n)
            ma = A["materials"][p["material"]]["name"] if "material" in p else None
            mb = B["materials"][p2["material"]]["name"] if "material" in p2 else None
            if ma != mb:
                bad.append("material da primitiva mudou: %s %s -> %s" % (n, ma, mb))
        rep["malhas"][n] = worst
        if worst != 0.0:
            bad.append("malha %s difere (max %g)" % (n, worst))
    # --- materiais e texturas
    bmat = {m["name"]: m for m in B["materials"]}

    def strip(o):
        if isinstance(o, dict):
            return {k: strip(v) for k, v in o.items() if k != "index"}
        if isinstance(o, list):
            return [strip(v) for v in o]
        return o

    def tex_refs(o, acc):
        """Indices de textura citados no material, em ordem (chaves *Texture -> {"index": i})."""
        if isinstance(o, dict):
            for k, v in o.items():
                if k.endswith("Texture") and isinstance(v, dict) and isinstance(v.get("index"), int):
                    acc.append(v["index"])
                tex_refs(v, acc)
        elif isinstance(o, list):
            for v in o:
                tex_refs(v, acc)
        return acc

    for m in A["materials"]:
        n = m["name"]
        m2 = bmat.get(n)
        if m2 is None:
            bad.append("material ausente: " + n)
            continue
        same = strip(m) == strip(m2)
        rep["materiais"][n] = same
        if not same:
            bad.append("material mudou: " + n)
        for ta, tb in zip(tex_refs(m, []), tex_refs(m2, [])):
            ia, ib = A["textures"][ta]["source"], B["textures"][tb]["source"]
            ra, rb = image_bytes(A, a_bin, ia), image_bytes(B, b_bin, ib)
            name = A["images"][ia].get("name", str(ia))
            if ra == rb:
                rep["texturas"][name] = "bytes iguais"
                continue
            from PIL import Image
            pa = np.asarray(Image.open(io.BytesIO(ra)).convert("RGBA"), dtype=np.int16)
            pb = np.asarray(Image.open(io.BytesIO(rb)).convert("RGBA"), dtype=np.int16)
            d = int(np.max(np.abs(pa - pb))) if pa.shape == pb.shape else -1
            rep["texturas"][name] = "pixels max dif %d" % d
            if d != 0:
                bad.append("textura %s difere (%d)" % (name, d))
    # --- esqueleto
    for si, s in enumerate(A["skins"]):
        s2 = B["skins"][si]
        ja = [node_name(A, j) for j in s["joints"]]
        jb = [node_name(B, j) for j in s2["joints"]]
        rep["esqueleto"]["ossos"] = [len(ja), len(jb)]
        if ja != jb:
            bad.append("ossos mudaram (skin %d)" % si)
        d = diff(accessor(A, a_bin, s["inverseBindMatrices"]), accessor(B, b_bin, s2["inverseBindMatrices"]))
        rep["esqueleto"]["bind_max_dif"] = d
        if d != 0.0:
            bad.append("bind difere (%g)" % d)
    bn = {node_name(B, i): nd for i, nd in enumerate(B["nodes"])}
    trs_worst = 0.0
    for i, nd in enumerate(A["nodes"]):
        nd2 = bn.get(node_name(A, i))
        if nd2 is None:
            bad.append("no ausente: " + node_name(A, i))
            continue
        for k in ("translation", "rotation", "scale"):
            if (k in nd) != (k in nd2):
                bad.append("TRS %s de %s" % (k, node_name(A, i)))
            elif k in nd:
                trs_worst = max(trs_worst, diff(np.array(nd[k]), np.array(nd2[k])))
    rep["esqueleto"]["trs_max_dif"] = trs_worst
    if trs_worst != 0.0:
        bad.append("TRS de repouso difere (%g)" % trs_worst)
    # --- animacoes
    ban = {an["name"]: an for an in B.get("animations", [])}
    old_names = set()
    for an in A.get("animations", []):
        n = an["name"]
        old_names.add(n)
        an2 = ban.get(n)
        if an2 is None:
            bad.append("animacao ausente: " + n)
            continue

        def chans(js, bin_, a):
            out = {}
            for c in a["channels"]:
                key = (node_name(js, c["target"]["node"]), c["target"]["path"])
                smp = a["samplers"][c["sampler"]]
                out[key] = (accessor(js, bin_, smp["input"]), accessor(js, bin_, smp["output"]),
                            smp.get("interpolation", "LINEAR"))
            return out

        ca, cb = chans(A, a_bin, an), chans(B, b_bin, an2)
        worst = 0.0
        if set(ca) != set(cb):
            bad.append("canais de %s mudaram (%d -> %d)" % (n, len(ca), len(cb)))
        for k in ca:
            if k not in cb:
                continue
            ia, oa, ma = ca[k]
            ib, ob, mb = cb[k]
            worst = max(worst, diff(ia, ib), diff(oa, ob))
            if ma != mb:
                bad.append("interpolacao de %s %s" % (n, k))
        rep["animacoes"][n] = {"canais": len(ca), "max_dif": worst}
        if worst != 0.0:
            bad.append("animacao %s difere (max %g)" % (n, worst))
    rep["animacoes_novas"] = sorted(an["name"] for an in B.get("animations", []) if an["name"] not in old_names)
    rep["igual"] = not bad
    return rep


if __name__ == "__main__":
    args = sys.argv[1:]
    out = None
    if "--json" in args:
        i = args.index("--json")
        out = args[i + 1]
        args = args[:i] + args[i + 2:]
    r = compare(args[0], args[1])
    print("malhas %d (max dif %g), materiais %d (iguais %d), texturas %d, ossos %s, animacoes antigas %d (max dif %g), novas %s"
          % (len(r["malhas"]), max(r["malhas"].values() or [0]), len(r["materiais"]), sum(r["materiais"].values()),
             len(r["texturas"]), r["esqueleto"].get("ossos"), len(r["animacoes"]),
             max([v["max_dif"] for v in r["animacoes"].values()] or [0]), r["animacoes_novas"]))
    for d in r["diferencas"]:
        print("DIFERENCA", d)
    print("IGUAL" if r["igual"] else "DIFERENTE")
    if out:
        with open(out, "w", encoding="utf-8") as f:
            json.dump(r, f, indent=2, ensure_ascii=False, default=str)
    sys.exit(0 if r["igual"] else 1)
