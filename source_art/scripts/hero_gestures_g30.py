"""RB-R1 G30: gestos de fala dos herois v2 (Rastro, Pico, Leme). FK + IK de 2 ossos, 30 fps, sem root motion. PROVISORIO.

Clipes (sem laco, mesmos 30 ossos do G19, nenhuma malha nova):
  look_far 2,0 s  mao aberta na testa fazendo sombra, tronco levemente a frente, olha longe; segura ~1,5 s e volta.
  think    1,8 s  mao no queixo, cabeca inclinada, peso numa perna (a outra solta, ponta do pe no chao).
  nod      1,3 s  concorda com a cabeca duas vezes, com um leve balanco do corpo.
  shrug    1,4 s  ombros e maos para cima ("nao sei").
  explain  1,8 s  maos abertas a frente, abrindo e fechando duas vezes, como quem explica.

Como cada clipe comeca e termina no `idle`: a pose do gesto (funcao `_g_<nome>`) e calculada inteira em cada instante e
misturada com o quadro 0 do idle do proprio heroi pelo peso w(t) (0 no primeiro e no ultimo quadro). A mistura e por
rotacao absoluta de cada osso (slerp) e posicao do quadril (lerp); as pernas sao resolvidas de novo por IK com o tornozelo
interpolado, para os pes nao patinarem. Assim o primeiro e o ultimo quadro sao identicos ao quadro 0 do idle.

As posicoes de mao junto a cabeca (testa, queixo) vem da malha do heroi em repouso (`head_geo`): topo dos olhos, frente da
testa/franja/capacete e frente do queixo, medidos nos vertices com peso dominante na cabeca. A mao fica abaixo da aba do
capacete (Pico, Leme) e dos oculos erguidos (Rastro); a auditoria de interpenetracao fica em g30_check.py.
"""
import math

import bpy
from mathutils import Quaternion, Vector

from char_anim import lerp, put_foot, reach, smooth, torso
from char_lib import eul

NAMES = ("look_far", "think", "nod", "shrug", "explain")
DUR = {"look_far": 2.0, "think": 1.8, "nod": 1.3, "shrug": 1.4, "explain": 1.8}
# entrada e saida do peso w (s): w = smooth(0, IN) * (1 - smooth(T - OUT, T))
BLEND_IN = {"look_far": 0.40, "think": 0.40, "nod": 0.22, "shrug": 0.30, "explain": 0.36}
BLEND_OUT = {"look_far": 0.36, "think": 0.38, "nod": 0.24, "shrug": 0.36, "explain": 0.36}
# quadro principal (s) de cada clipe: onde o teste de interpenetracao e as capturas olham
MAIN_T = {"look_far": 1.0, "think": 0.9, "nod": 0.42, "shrug": 0.6, "explain": 0.62}
PALM_AT = 0.45                      # centro da palma no osso da mao (o mesmo do HoldPoint, hero_anim.PALM_AT)


def weight(name, t):
    T = DUR[name]
    return smooth(t, 0.0, BLEND_IN[name]) * (1.0 - smooth(t, T - BLEND_OUT[name], T))


def hold_window(name, thr=0.95):
    """Trecho (s) em que o gesto esta inteiro (w >= thr)."""
    T = DUR[name]
    n = int(round(T * 300))
    ts = [T * i / n for i in range(n + 1) if weight(name, T * i / n) >= thr]
    return (ts[0], ts[-1]) if ts else (MAIN_T[name], MAIN_T[name])


# ------------------------------------------------------------------ geometria da cabeca (malha em repouso)
HEADWEAR = ("gear", "glass", "screen", "suit")     # grupos onde ficam capacete, oculos e capuz (nao pele/cabelo/rosto)


def _dominant_head_points(rig, groups=None):
    pts = []
    eyes = []
    for o in bpy.data.objects:
        if o.type != "MESH" or "rbgroup" not in o or o.find_armature() != rig:
            continue
        gi = {g.index: g.name for g in o.vertex_groups}
        mw = o.matrix_world
        for v in o.data.vertices:
            best, bw = None, 0.0
            for g in v.groups:
                n = gi.get(g.group)
                if n is not None and g.weight > bw:
                    best, bw = n, g.weight
            if best == "head" and (groups is None or o["rbgroup"] in groups):
                pts.append(mw @ v.co)
        if o["rbgroup"] == "face":
            me = o.data
            for p in me.polygons:
                if p.material_index == 0:          # slot "eye" (branco do olho)
                    eyes.extend(mw @ me.vertices[i].co for i in p.vertices)
    return pts, eyes


def head_geo(rig):
    """Medidas da cabeca em repouso (m, referencial do ator: +X direita, +Y frente, +Z cima)."""
    pts, eyes = _dominant_head_points(rig)
    eye_top = max(p.z for p in eyes)
    eye_bot = min(p.z for p in eyes)
    eye_front = max(p.y for p in eyes)

    def front(z0, z1, x0, x1):
        s = [p.y for p in pts if z0 <= p.z <= z1 and x0 <= p.x <= x1]
        return max(s) if s else eye_front

    def side(z0, z1):
        s = [p.x for p in pts if z0 <= p.z <= z1 and p.y > 0.0]
        return max(s) if s else 0.2

    # aba (capacete/oculos/viseira): o ponto mais a frente acima da testa; a mao fica abaixo dela
    wear, _ = _dominant_head_points(rig, HEADWEAR)
    brim = [p for p in wear if p.z > eye_top + 0.02 and p.y > eye_front - 0.04 and abs(p.x) < 0.16]
    brim_z = min(p.z for p in brim) if brim else 9.0
    skin, _ = _dominant_head_points(rig, ("skin", "face"))
    chin_pts = [p for p in skin if p.y > 0.06 and abs(p.x) < 0.05]
    chin_z = min(p.z for p in chin_pts) if chin_pts else eye_bot - 0.06
    return {
        "eye_top": eye_top, "eye_bot": eye_bot, "eye_front": eye_front,
        "brow_front": front(eye_top, eye_top + 0.06, 0.02, 0.16),
        "brow_front_side": front(eye_top - 0.02, eye_top + 0.06, 0.10, 0.20),
        "brow_side_x": side(eye_top - 0.02, eye_top + 0.06),
        "brim_z": brim_z,
        "chin_z": chin_z,
        "chin_front": max([p.y for p in skin if chin_z <= p.z <= chin_z + 0.05 and abs(p.x) <= 0.05] or [eye_front - 0.06]),
    }


# ------------------------------------------------------------------ utilidades de pose
def head_point(R, p_rest):
    """Posicao atual de um ponto preso a cabeca (dado em repouso)."""
    return R.pos["head"] + R.acc["head"] @ (Vector(p_rest) - R.rest_head["head"])


def head_dir(R, d_rest):
    return (R.acc["head"] @ Vector(d_rest)).normalized()


def palm_reach(R, s, palm, hand_dir, pole, roll=0.0):
    """Centro da palma em `palm` (o IK e pela ponta da mao)."""
    hd = Vector(hand_dir).normalized()
    tip = Vector(palm) + hd * (1.0 - PALM_AT) * R.length("hand." + s)
    reach(R, s, tip, hd, pole, roll)


def palm_of(R, s):
    p = R.pos["hand." + s]
    return p + (R.tip("hand." + s) - p) * PALM_AT


def arm_slack(R, s, palm, hand_dir):
    """Quanto falta (m) para o pulso alcancar o alvo da palma (> 0 = braco esticado no limite)."""
    hd = Vector(hand_dir).normalized()
    wrist = Vector(palm) - hd * PALM_AT * R.length("hand." + s)
    R.evaluate()
    d = (wrist - R.pos["upper_arm." + s]).length
    return d - (R.length("upper_arm." + s) + R.length("forearm." + s))


def arms_rest(R, bend=16.0, out=7.0):
    for s, sx in (("R", 1), ("L", -1)):
        R.rel("upper_arm." + s, eul(y=-out * sx))
        R.rel("forearm." + s, eul(x=bend))


def plant(R, heel_dy=(0.0, 0.0), dx=(0.0, 0.0), free=None, free_phi=0.0):
    """Pes plantados no lugar de repouso; `free` ("R"/"L") rola sobre a bola do pe (calcanhar erguido, bola parada)."""
    for i, s in enumerate("RL"):
        sx = 1 if s == "R" else -1
        if s == free and free_phi < -0.1:
            put_foot(R, s, R.rest_head["heel." + s].y + heel_dy[i], free_phi, "ball", dx=dx[i], pole=(sx * 0.3, 1.0, 0.0))
        else:
            put_foot(R, s, R.rest_head["heel." + s].y + heel_dy[i], 0.0, "heel", dx=dx[i], pole=(sx * 0.05, 1.0, 0.0))


def face(**kw):
    f = {"atenta": 0.0, "surpresa": 0.0, "alegre": 0.0, "triste": 0.0, "blink": 0.0}
    f.update(kw)
    return f


# ------------------------------------------------------------------ poses inteiras de cada gesto (w = 1)
def _g_look_far(R, F, t, T, G):
    """Mao direita aberta em aba na testa (palma para baixo, abaixo da aba), cabeca inclinada para a mao e queixo um pouco
    erguido, tronco a frente; mao esquerda na cintura e NA PONTA DOS PES (rodada 2: le "espiar longe", nao continencia);
    varre o horizonte devagar."""
    scan = math.sin(2 * math.pi * (t - 0.35) / 2.6) * smooth(t, 0.3, 0.6)
    toes = G.get("toes", 0.0)
    R.hips_off = Vector((-0.010, 0.012, -0.014 + 0.30 * toes / 12.0 * 0.05))
    R.rel("hips", eul(z=-4.0, y=-2.0))
    # o tronco gira para a esquerda (o ombro direito vem para a frente, perto da testa) e o pescoco devolve o rosto
    # a cabeca pode virar para a direita (olha longe para o lado da mao): a testa direita vai para perto do ombro
    torso(R, lean=G["lean"], yaw=G["yaw"] + 2.0 * scan, roll=-3.0, head_pitch=G["hp"],
          head_yaw=-G["yaw"] + G["hyaw"] + 5.0 * scan, head_roll=G["roll"])
    R.rel("shoulder.R", eul(y=-G["sh_up"], z=G["sh_fwd"]))
    arms_rest(R, bend=18.0, out=8.0)
    R.rel("upper_arm.L", eul(x=-4.0, y=12.0))
    R.evaluate()
    palm = head_point(R, G["palm"])
    hd = head_dir(R, G["dir"])
    palm_reach(R, "R", palm, hd, pole=G["pole"], roll=G["wrist_roll"])
    if G.get("hip_L"):
        # ponta dos dedos na lateral da cintura (como a team_pose do Rastro), cotovelo para tras e para fora
        reach(R, "L", Vector((-(F.v["belly"] + 0.045), 0.005, F.hz + 0.065)), (0.45, 0.05, -0.9), pole=(-1.0, -0.9, 0.3))
    if toes > 0.1:
        for s in "RL":
            sx = 1 if s == "R" else -1
            put_foot(R, s, R.rest_head["heel." + s].y, -toes, "ball", pole=(sx * 0.05, 1.0, 0.0))
    else:
        plant(R, heel_dy=(0.0, -0.01), dx=(0.0, 0.0))
    return face(atenta=0.55 + 0.1 * scan), {"fist_R": 0.0, "fist_L": 0.30 if G.get("hip_L") else 0.12}


def _g_think(R, F, t, T, G):
    """Punho frouxo sob o queixo (mao direita), cotovelo baixo a frente do peito; braco esquerdo solto; peso na perna
    direita (a esquerda dobra com a ponta do pe no chao); cabeca inclinada, queixo um pouco erguido; pondera."""
    sway = math.sin(2 * math.pi * (t - 0.3) / 1.6) * smooth(t, 0.3, 0.6)
    R.hips_off = Vector((0.018, 0.0, -0.016 + 0.002 * sway))
    R.rel("hips", eul(y=5.0, z=-5.0))
    torso(R, lean=2.0, yaw=6.0, roll=-7.0, head_pitch=6.0 + 2.0 * sway, head_yaw=-10.0 + 3.0 * sway, head_roll=-11.0)
    arms_rest(R, bend=22.0, out=9.0)
    R.evaluate()
    palm = head_point(R, G["chin_palm"])
    hd = head_dir(R, G["chin_dir"])
    palm_reach(R, "R", palm, hd, pole=G["chin_pole"], roll=-70.0)
    plant(R, heel_dy=(0.0, 0.0), dx=(0.0, 0.0), free="L", free_phi=-14.0)
    return face(atenta=0.45 + 0.1 * sway), {"fist_R": 0.55, "fist_L": 0.15}


def _nod_curve(t):
    """Dois acenos de cabeca: desce rapido e volta (0,30-0,62 s e 0,62-0,98 s)."""
    def bump(t0, t1):
        u = min(max((t - t0) / (t1 - t0), 0.0), 1.0)
        return math.sin(math.pi * u) ** 1.4
    return bump(0.26, 0.60) + 0.85 * bump(0.62, 0.98)


def _g_nod(R, F, t, T, G):
    """Concorda: cabeca desce duas vezes, o corpo acompanha com um leve balanco (joelhos e tronco)."""
    k = _nod_curve(t)
    R.hips_off = Vector((0.0, 0.0, -0.012 - 0.008 * k))
    torso(R, lean=2.5 + 4.0 * k, head_pitch=3.0 - 17.0 * k, head_roll=2.0, head_yaw=-3.0)
    arms_rest(R, bend=17.0 + 4.0 * k, out=7.0)
    plant(R)
    return face(atenta=0.25), {"fist_R": 0.12, "fist_L": 0.12}


def _g_shrug(R, F, t, T, G):
    """Nao sei: ombros sobem, antebracos abrem para fora com as palmas para cima, cabeca inclinada e sobrancelhas erguidas."""
    up = smooth(t, 0.05, 0.36) * (1 - 0.35 * smooth(t, 0.80, 1.10))
    R.hips_off = Vector((0.0, 0.0, -0.012 + 0.004 * up))
    torso(R, lean=-2.0 * up, roll=2.0 * up, head_pitch=-2.0 * up, head_roll=10.0 * up, head_yaw=4.0 * up)
    for s, sx in (("R", 1), ("L", -1)):
        R.rel("shoulder." + s, eul(y=-sx * 20.0 * up))
    arms_rest(R, bend=16.0, out=8.0)
    R.evaluate()
    for s, sx in (("R", 1), ("L", -1)):
        rest_tip = R.tip("hand." + s)
        rest_dir = (R.tip("hand." + s) - R.pos["hand." + s]).normalized()
        palm = Vector((sx * (F.sh.x + 0.105), F.v["belly"] - 0.02, F.hz + 0.15))
        hd = Vector((sx * 0.85, 0.45, 0.10)).normalized()
        tip = palm + hd * (1.0 - PALM_AT) * R.length("hand." + s)
        reach(R, s, rest_tip.lerp(tip, up), rest_dir.lerp(hd, up).normalized(), pole=(sx * 0.4, -1.0, -0.6), roll=-75.0 * up)
    plant(R)
    return face(surpresa=0.35 * up, atenta=0.15), {"fist_R": 0.0, "fist_L": 0.0}


def _g_explain(R, F, t, T, G):
    """Explica: maos abertas a frente do peito, palmas para cima e para dentro, abrem e fecham duas vezes; a cabeca
    acompanha com um aceno leve. Rodada 2: os bracos vao direto para a pose a frente (sem rampa da ponta da mao em linha
    reta, que estalava o cotovelo quando o braco saia esticado do repouso); a entrada fica so na mistura com o idle, que e
    por rotacao de osso (slerp) e nao estala."""
    o = 0.5 - 0.5 * math.cos(2 * math.pi * min(max((t - 0.30) / 0.62, 0.0), 2.0))   # 2 ciclos a partir de 0,30 s
    R.hips_off = Vector((0.0, 0.0, -0.013 + 0.003 * o))
    torso(R, lean=4.0 + 2.0 * o, yaw=3.0 * math.sin(math.pi * o), head_pitch=1.0 - 4.0 * o, head_yaw=-3.0 + 4.0 * o,
          head_roll=3.0)
    arms_rest(R, bend=20.0, out=8.0)
    R.evaluate()
    for s, sx in (("R", 1), ("L", -1)):
        xh = lerp(0.075, 0.175, o)
        palm = Vector((sx * xh, F.v["belly"] + 0.12 + 0.02 * o, F.sh.z - 0.13 + 0.02 * o))
        hd = Vector((sx * lerp(-0.05, 0.45, o), 0.95, 0.12)).normalized()
        tip = palm + hd * (1.0 - PALM_AT) * R.length("hand." + s)
        reach(R, s, tip, hd, pole=(sx * 1.0, -0.6, -0.7), roll=lerp(-30.0, -70.0, o))
    plant(R)
    return face(atenta=0.3), {"fist_R": 0.10, "fist_L": 0.10}


GESTURES = {"look_far": _g_look_far, "think": _g_think, "nod": _g_nod, "shrug": _g_shrug, "explain": _g_explain}


# ------------------------------------------------------------------ mistura com o quadro 0 do idle
def _snap(R):
    R.evaluate()
    return ({n: R.acc[n].copy() for n in R.order}, R.hips_off.copy(), {s: R.pos["foot." + s].copy() for s in "RL"})


def make_clip(name, idle_fn, idle_T, G, hand_keys):
    """Funcao de pose (R, F, t, T) -> chaves de forma, no formato dos CLIPS dos herois."""
    gest = GESTURES[name]

    def fn(R, F, t, T):
        R.reset()
        f0 = dict(idle_fn(R, F, 0.0, idle_T))
        A = _snap(R)
        R.reset()
        fg, hk = gest(R, F, t, T, G)
        f1 = dict(fg)
        f1.update(hk)
        B = _snap(R)
        w = weight(name, t)
        R.reset()
        R.hips_off = A[1].lerp(B[1], w)
        for n in R.order:
            qa, qb = A[0][n], B[0][n]
            if qa.dot(qb) < 0:
                qb = Quaternion((-qb.w, -qb.x, -qb.y, -qb.z))
            R.absolute[n] = qa.slerp(qb, w)
        R.evaluate()
        for s in "RL":
            sx = 1 if s == "R" else -1
            knee_a = A[0]["thigh." + s]
            pole = (knee_a.slerp(B[0]["thigh." + s], w) @ Vector((0.0, 0.0, -1.0))).cross(Vector((sx, 0.0, 0.0)))
            pole = Vector((sx * 0.05, 1.0, 0.0)) if pole.length < 1e-6 or pole.y < 0.2 else pole
            foot_q, toe_q = R.absolute["foot." + s], R.absolute["toe." + s]
            R.solve2("thigh." + s, "shin." + s, None, A[2][s].lerp(B[2][s], w), pole)
            R.absolute["foot." + s], R.absolute["toe." + s] = foot_q, toe_q
        R.evaluate()
        keys = set(f0) | set(f1)
        out = {k: f0.get(k, 0.0) * (1.0 - w) + f1.get(k, 0.0) * w for k in keys}
        out["blink"] = f0.get("blink", 0.0) * (1.0 - w)        # sem piscada no gesto (olhos abertos na pose principal)
        out["alegre"] = f0.get("alegre", 0.0) * (1.0 - w)      # "alegre" e o sorriso de olhos fechados: nao entra
        return {k: v for k, v in out.items() if k in hand_keys or k in ("atenta", "surpresa", "alegre", "triste", "blink")}
    return fn


# ------------------------------------------------------------------ parametros por heroi (a partir da malha)
# mao da testa: (direcao pulso->dedos no referencial da cabeca, giro da mao) -- palma para baixo fazendo aba:
# dedos para a frente saindo da tempora, ou dedos para dentro sobre a testa
HAND_OPTS = (((-0.30, 0.94, 0.10), -90.0), ((-0.55, 0.80, 0.10), -90.0))
POLES = ((1.0, -0.1, -0.1), (1.0, -0.3, 0.35), (0.6, 0.8, -0.3), (0.6, 0.5, 0.6), (1.0, 0.0, 0.8))
LIMB_R = {"forearm": 0.048, "hand": 0.032}      # raio de folga (m) da manga/antebraco e do dorso da luva ate a cabeca


def _clearance(R, kd):
    """Menor folga (m) do antebraco direito e do pulso->palma ate a malha da cabeca (pontos em repouso, levados pela
    rotacao atual da cabeca): distancia ao vertice mais proximo menos o raio do membro."""
    inv = R.acc["head"].inverted()
    worst = 9.0
    segs = (("forearm", R.pos["forearm.R"].lerp(R.pos["hand.R"], 0.25), R.pos["hand.R"], 6),
            ("hand", R.pos["hand.R"], palm_of(R, "R"), 3))
    for kind, a, b, n in segs:
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            q = R.rest_head["head"] + inv @ (p - R.pos["head"])
            _, _, d = kd.find(q)
            worst = min(worst, d - LIMB_R[kind])
    return worst


def pose_rig(R):
    """Poe a pose do Rigger no Armature sem chaves (para medir a malha deformada)."""
    R.evaluate()
    pbs = R.rig.pose.bones
    for n in R.order:
        p = R.parent[n]
        base = R.acc[p] if p else Quaternion((1, 0, 0, 0))
        q = R.M[n].inverted() @ (base.inverted() @ R.acc[n]) @ R.M[n]
        pbs[n].rotation_mode = "QUATERNION"
        pbs[n].rotation_quaternion = q
        if n == "hips":
            pbs[n].location = R.M[n].inverted() @ R.hips_off
    bpy.context.view_layer.update()


def _mesh_pairs(R, dom):
    import g30_check
    pose_rig(R)
    rep = g30_check.audit(R.rig, dom)
    return rep["mao_x_cabeca"]["pares"] + rep["antebraco_x_cabeca"]["pares"] + rep["mao_x_tronco"]["pares"], rep


def solve_params(rig, F, idle_fn, idle_T):
    """Alvos de mao a partir da cabeca medida.

    look_far: os bracos do trio sao curtos para a cabeca grande (a testa fica 0,30-0,38 m do ombro e braco + meia mao
    medem 0,27-0,30 m), entao a mao nao alcanca o meio da testa. A cabeca inclina para a mao e pode virar para o lado
    dela (olha longe para a direita), o ombro sobe, o tronco gira, e a mao faz aba na lateral da testa, palma para baixo e
    dedos para a frente, abaixo da aba do capacete/oculos. Busca numa grade fixa (deterministica): o IK leva a mao ate
    onde o braco alcanca (alvo 3 cm acima do olho); vale o ponto REAL da palma no referencial da cabeca (que passa a ser o
    alvo do clipe). As poses de maior folga do antebraco ate a cabeca (pontos da malha) sao conferidas na malha deformada
    (g30_check.audit); entre as sem nenhum cruzamento fica a de palma mais alta; se nenhuma, a de menos cruzamentos.
    think: punho sob o queixo; primeira opcao (ordem fixa) sem cruzar cabeca, pescoco nem tronco na malha.
    """
    import os
    import char_lib as cl
    import g30_check
    from mathutils.kdtree import KDTree
    pts, _ = _dominant_head_points(rig)
    kd = KDTree(len(pts))
    for i, p in enumerate(pts):
        kd.insert(p, i)
    kd.balance()
    g = head_geo(rig)
    dom = g30_check.classify(rig)

    def front_at(z, x):
        s = [p.y for p in pts if z - 0.04 <= p.z <= z + 0.03 and x - 0.07 <= p.x <= x + 0.045]
        return max(s) if s else g["brow_front"]

    G = {"geo": {k: round(v, 4) for k, v in g.items()}}
    R = cl.Rigger(rig)
    # Grade fixa: o IK leva a mao ate onde o braco alcanca (alvo 3 cm acima do olho, a frente da testa); vale a posicao
    # REAL da palma no referencial da cabeca. Ordem: mais alta acima do olho (de 5 em 5 mm), depois maior folga do
    # antebraco ate a cabeca; as melhores sao conferidas na malha deformada e fica a primeira sem cruzar nada.
    combos = [(y, u, f, h) for y in (0.0, 14.0, 28.0) for u in (40.0, 55.0) for f in (0.0, 12.0) for h in (0.0, -20.0, -40.0)]
    palm_z = min(g["eye_top"] + 0.030, g["brim_z"] - 0.026)
    cands = []
    for roll in (8.0, 14.0, 20.0, 26.0, 32.0):
        for yaw, sh_up, sh_fwd, hyaw in combos:
            for px in (0.10, 0.16, 0.22):
                for hd, wr in HAND_OPTS:
                    for pole in POLES:
                        palm = Vector((px, front_at(palm_z, px) + 0.045, palm_z))
                        G2 = dict(G, palm=palm, dir=Vector(hd).normalized(), wrist_roll=wr, roll=roll, sh_up=sh_up,
                                  sh_fwd=sh_fwd, yaw=yaw, hyaw=hyaw, pole=pole, lean=9.0, hp=5.0)
                        R.reset()
                        _g_look_far(R, F, 1.0, DUR["look_far"], G2)
                        R.evaluate()
                        ph = R.rest_head["head"] + R.acc["head"].inverted() @ (palm_of(R, "R") - R.pos["head"])
                        c = _clearance(R, kd)
                        if ph.y < g["eye_front"] - 0.02 or ph.x > g["brow_side_x"] + 0.05 or ph.z > g["brim_z"] - 0.02:
                            continue
                        G2["palm"] = ph.copy()          # o alvo passa a ser o ponto alcancado (o clipe chega exatamente nele)
                        G2["dz_eye"] = round(ph.z - g["eye_top"], 4)
                        cands.append((-round(c, 3), -round(ph.z / 0.005), roll, len(cands), G2))
    cands.sort(key=lambda c: c[:4])
    if os.environ.get("G30_DEBUG"):
        print("G30_DEBUG candidatos", len(cands), "melhor altura", cands[0][4]["dz_eye"] if cands else None)
    chosen, chosen_rep, tested = None, None, 0
    fallback = (10 ** 9, None, None)
    for c in cands[:80]:
        R.reset()
        _g_look_far(R, F, 1.0, DUR["look_far"], c[4])
        n, rep = _mesh_pairs(R, dom)
        tested += 1
        if n == 0 and (chosen is None or c[4]["dz_eye"] > chosen["dz_eye"] + 1e-6):
            chosen, chosen_rep = c[4], rep
        if n < fallback[0]:
            fallback = (n, c[4], rep)
    if chosen is None:
        chosen, chosen_rep = fallback[1], fallback[2]
    # leitura (rodada 2): mao esquerda na cintura e ponta dos pes, se a mao esquerda nao cruzar o tronco
    for extra in ({"hip_L": True, "toes": 12.0}, {"hip_L": False, "toes": 12.0}):
        G4 = dict(chosen, **extra)
        R.reset()
        _g_look_far(R, F, 1.0, DUR["look_far"], G4)
        n4, rep4 = _mesh_pairs(R, dom)
        tested += 1
        base_n = sum(chosen_rep[k]["pares"] for k in ("mao_x_cabeca", "mao_x_tronco", "antebraco_x_cabeca"))
        if rep4["mao_x_cabeca"]["pares"] == 0 and rep4["mao_x_tronco"]["pares"] == 0 and n4 <= base_n:
            chosen, chosen_rep = G4, rep4
            break
    # think: punho sob o queixo, a frente; procura o primeiro sem cruzar cabeca/pescoco/tronco na malha
    th_best, th_rep, th_fb = None, None, (10 ** 9, None, None)
    for zoff in (0.005, -0.012):
        for yoff in (0.03, 0.05, 0.07):
            for cdir in ((-0.25, 0.10, 1.0), (-0.25, 0.45, 0.85)):
                for pole in ((0.7, -0.2, -1.0), (1.0, 0.2, -0.6)):
                    G3 = dict(chosen, chin_palm=Vector((0.015, g["chin_front"] + yoff, g["chin_z"] + zoff)),
                              chin_dir=Vector(cdir).normalized(), chin_pole=pole)
                    R.reset()
                    _g_think(R, F, MAIN_T["think"], DUR["think"], G3)
                    n, rep = _mesh_pairs(R, dom)
                    tested += 1
                    if n == 0:
                        th_best, th_rep = G3, rep
                        break
                    if n < th_fb[0]:
                        th_fb = (n, G3, rep)
                if th_best:
                    break
            if th_best:
                break
        if th_best:
            break
    if th_best is None:
        th_best, th_rep = th_fb[1], th_fb[2]
    chosen = dict(chosen, chin_palm=th_best["chin_palm"], chin_dir=th_best["chin_dir"], chin_pole=th_best["chin_pole"])
    chosen["think_rep"] = th_rep
    R.reset()
    _g_look_far(R, F, 1.0, DUR["look_far"], chosen)
    R.evaluate()
    chosen["palm_err_m"] = round((palm_of(R, "R") - head_point(R, chosen["palm"])).length, 4)
    chosen["clear_m"] = round(_clearance(R, kd), 4)
    chosen["mesh_rep"] = chosen_rep
    chosen["tested"] = tested
    for pb in rig.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    return chosen


def clips(rig, F, idle_fn, idle_T, hand_keys=("fist_R", "fist_L")):
    """{nome: (duracao, laco, fn)} e o relatorio dos parametros (vai para o info.json em "g30")."""
    G = solve_params(rig, F, idle_fn, idle_T)
    out = {n: (DUR[n], False, make_clip(n, idle_fn, idle_T, G, hand_keys)) for n in NAMES}
    rep = {"parametros": {"cabeca_m": G["geo"], "palma_testa_m": [round(v, 4) for v in G["palm"]],
                          "dedos_testa_dir": [round(v, 3) for v in G["dir"]], "giro_mao_graus": G["wrist_roll"],
                          "palma_queixo_m": [round(v, 4) for v in G["chin_palm"]], "inclina_cabeca_graus": G["roll"],
                          "ergue_ombro_graus": G["sh_up"], "ombro_a_frente_graus": G["sh_fwd"],
                          "giro_tronco_graus": G["yaw"], "tronco_a_frente_graus": G["lean"], "queixo_erguido_graus": G["hp"], "cabeca_vira_graus": G["hyaw"], "erro_palma_testa_m": G["palm_err_m"],
                          "folga_antebraco_cabeca_m": G["clear_m"], "palma_acima_do_olho_m": G["dz_eye"],
                          "malha_na_busca": G["mesh_rep"], "poses_conferidas_na_malha": G["tested"],
                          "malha_think_na_busca": G["think_rep"], "mao_esquerda_na_cintura": bool(G.get("hip_L")),
                          "ponta_dos_pes_graus": G.get("toes", 0.0)},
           "duracao_s": dict(DUR), "quadro_principal_s": dict(MAIN_T),
           "pose_inteira_s": {n: [round(v, 3) for v in hold_window(n)] for n in NAMES}}
    return out, rep
