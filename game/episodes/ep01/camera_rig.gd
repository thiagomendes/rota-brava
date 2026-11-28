class_name CameraRig
extends Node3D
## Camera em terceira pessoa dirigida por area: segue `target` com deslocamento e giro definidos pelo estagio.
## Sensacao (RB-R1): leve atraso (suavizacao) e antecipacao na direcao do movimento do alvo; tremor curto opcional.
## Com `reduced_motion`: sem atraso, sem antecipacao e sem tremor.
## G24a (RB-R1): a antecipacao (`lead`) move so a MIRA, nunca a camera; o atraso do lerp e compensado pela velocidade
## suavizada e a distancia horizontal ao heroi nunca fica abaixo do braco pedido. Ao correr o braco abre RUN_ARM e o
## FOV abre RUN_FOV graus (sem variacao de FOV em `reduced_motion`), com transicao suave de ~RUN_TIME s.

var camera: Camera3D
var target: Node3D
var offset: Vector3 = Vector3(0, 7.5, 9.5)
const LOOK_Y := 0.75
## Camera baixa aprovada na vitrine do mundo v2 (lookdev, D14): ~1,95 m do chao, ~12 graus para baixo, FOV 50; a 4,1 m atras do
## heroi (~1,1 m) ele ocupa ~28% da altura da tela. Usada pelo Ep01 v3 (vila); o fluxo antigo mantem a camera alta.
const LOW_OFFSET := Vector3(0, 1.95, 4.1)
const LOW_LOOK_Y := 1.08
const LOW_FOV := 50.0
var look_offset: Vector3 = Vector3(0, LOOK_Y, 0)
## Giro em Y do conjunto; a entrada de movimento usa este valor.
var yaw: float = 0.0
var smooth: float = 4.0
var reduced_motion: bool = false
## Antecipacao: segundos de movimento a frente (limitado a LEAD_MAX metros), suavizado.
var lead_time: float = 0.35
const LEAD_MAX := 1.4
const LEAD_SMOOTH := 2.5
## Enquadramento livre (pose de equipe): offset em coordenadas do mundo, ignora `yaw`.
var framing_world: bool = false
## Desvio de obstaculos (RB-R1 E5): com mascara != 0, uma esfera de PROBE_RADIUS vai do ponto de mira ate a camera e a
## camera para antes do primeiro obstaculo (como um spring arm), nunca a menos de MIN_ARM do ponto de mira. Encurta na
## hora e volta suave (o proprio atraso da camera). `exclude` tira corpos invisiveis (paredes da agua, limites do mapa).
## `occluders` = esferas (xyz centro, w raio) sem colisao que tapam o heroi (copas das arvores). Mascara 0 = desligado.
var collision_mask: int = 0
var exclude: Array[RID] = []
var occluders: Array[Vector4] = []
## G24a2 v2: false = a camera nao desvia das copas (`occluders` viram peca, que fica pontilhada via `occlusion`).
var avoid_canopies: bool = true
## G24a2 v2: pecas (caixotes, toldos, barracas, arvores...) fora da mascara/`exclude` ficam pontilhadas quando tapam o
## heroi ou contem a camera (null = desligado). A mola de braco (G6) continua so para a estrutura.
var occlusion: CameraOcclusion
## Alguma peca pontilhada no ultimo quadro (testes/depuracao).
var occluded: bool = false
## Cena (cutscene) em curso: nada pontilha (o rig continua andando por baixo do plano da cena).
var occlusion_paused: bool = false
const PROBE_RADIUS := 0.2
const MIN_ARM := 0.9
const ARM_MARGIN := 0.08
## Braco (RB-R1): a mola (~ARM_IN_TIME s para encurtar, ~ARM_OUT_TIME s para voltar, histerese ARM_HYST) segue a zona
## macia (esfera de SOFT_RADIUS e copas com a mesma folga), que ve a parede antes; se ainda assim a parede corta o
## braco (esfera de PROBE_RADIUS), a camera encosta NA HORA, sem nunca ficar dentro ou atras dela.
const SOFT_RADIUS := 0.9
const ARM_IN_TIME := 0.25
const ARM_OUT_TIME := 1.2
const ARM_HYST := 0.04
## Encurtamento do ultimo quadro (m; 0 = livre), para testes e depuracao.
var last_pull: float = 0.0
var _probe: SphereShape3D
var _probe_soft: SphereShape3D
var _arm: float = -1.0
var _arm_vel: float = 0.0
var _follow_pos: Vector3 = Vector3.ZERO
var _written: Vector3 = Vector3(INF, INF, INF)
## Orbita (C1, RB-R1): alavanca direita (`cam_left/right/up/down`) e mouse capturado giram em volta do heroi; guinada livre,
## inclinacao limitada. `pitch` 0 = enquadramento baixo aprovado (positivo sobe a camera). Desligada por padrao (fluxo antigo).
var orbit_enabled: bool = false
var pitch: float = 0.0
const ORBIT_SPEED := 2.4
const PITCH_SPEED := 1.4
const PITCH_MIN := -0.22
const PITCH_MAX := 0.55
const MOUSE_SENS := 0.004

## G24a: abertura na corrida (0 = andando/parado, 1 = correndo), entre RUN_FROM e RUN_TO m/s de velocidade planar.
const RUN_FROM := 1.8
const RUN_TO := 3.0
const RUN_ARM := 0.10
const RUN_FOV := 4.0
const RUN_TIME := 0.6
var run_open: float = 0.0
var _vel: Vector3 = Vector3.ZERO
var _fov_base: float = -1.0
var _fov_written: float = -1.0

var lead: Vector3 = Vector3.ZERO
var _last_focus: Vector3 = Vector3.ZERO
var _has_last: bool = false
var _shake_time: float = 0.0
var _shake_amp: float = 0.0
var _clock: float = 0.0

## RB-R1 G29: foco de fala (camera livre, sem corte). `focus_on(node)` aproxima do rosto de `node` (FOCUS_HEAD acima dos
## pes), a FOCUS_DIST m, um pouco de lado e virada para onde ele olha (`look_dir`); `focus_off()` volta ao seguir. A
## mistura vai de 0 a 1 em FOCUS_TIME (FOCUS_TIME_REDUCED com movimento reduzido, sem easing) e o passo da camera por
## quadro de fisica nunca passa de FOCUS_MAX_STEP m durante a ida, o foco e a volta (nada de salto).
const FOCUS_HEAD := 1.0
const FOCUS_DIST := 2.1
const FOCUS_SIDE := 0.55
const FOCUS_RISE := 0.25
const FOCUS_TIME := 1.1
const FOCUS_TIME_REDUCED := 0.7
const FOCUS_MAX_STEP := 0.24
var focus_node: Node3D = null
var focus_look_dir: Vector3 = Vector3.ZERO
var focus_w: float = 0.0
## Altura do centro do rosto acima dos pes do falante (main passa a do osso `head`).
var focus_head_y: float = FOCUS_HEAD
## A mira fica abaixo do rosto: o rosto cai no terco superior do quadro, centrado na horizontal.
const FOCUS_FACE_ABOVE := 0.42
var _focus_on: bool = false
var _focus_pos: Vector3 = Vector3.ZERO
var _focus_has: bool = false
var _focus_last: Vector3 = Vector3.ZERO
var _focus_last_ok: bool = false
var _focus_side: Vector3 = Vector3.ZERO


func _ready() -> void:
	name = "CameraRig"
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 55.0
	camera.current = true
	add_child(camera)
	_ready_priority()


## look_y: altura do ponto de mira acima do alvo (0,75 = peito de crianca de ~1,14 m).
func set_view(new_offset: Vector3, new_yaw: float = 0.0, look_y: float = LOOK_Y) -> void:
	cut_serial += 1   # G31 r2: corte de guinada (o jogo zera o desconto do comando de andar)
	offset = new_offset
	yaw = new_yaw
	framing_world = false
	look_offset = Vector3(0, look_y, 0)


## Camera baixa do jogo (vila v3) com giro `new_yaw` (inclinacao volta ao enquadramento aprovado).
func set_low_view(new_yaw: float = 0.0) -> void:
	set_view(LOW_OFFSET, new_yaw, LOW_LOOK_Y)
	pitch = 0.0
	if camera != null:
		camera.fov = LOW_FOV


## Enquadra `node` de frente: camera em `node + front * distance + altura`, olhando para o peito.
func frame_front(node: Node3D, front: Vector3, distance: float = 3.0, height: float = 1.2) -> void:
	front.y = 0.0
	if front.length() < 0.01:
		front = Vector3.BACK
	offset = front.normalized() * distance + Vector3(0, height, 0)
	look_offset = Vector3(0, 0.9, 0)
	framing_world = true
	follow(node)


func follow(node: Node3D, snap: bool = false) -> void:
	if node != target:
		_has_last = false
		lead = Vector3.ZERO
	target = node
	if snap:
		# G29: o corte pedido por fora (cena, teleporte, testes) encerra o foco de fala na hora
		_focus_on = false
		focus_w = 0.0
		focus_node = null
		_focus_last_ok = false
		_arm = -1.0
		_update(1.0, 0.0)


## G29: aproxima do rosto de `node`. `look_dir`: para onde ele olha (horizontal; ZERO = para a camera).
func focus_on(node: Node3D, look_dir: Vector3 = Vector3.ZERO, head_y: float = FOCUS_HEAD) -> void:
	if node == null:
		return
	focus_head_y = head_y
	if not _focus_on or node != focus_node:
		_focus_has = false
	focus_node = node
	focus_look_dir = Vector3(look_dir.x, 0.0, look_dir.z)
	_focus_on = true


func focus_off() -> void:
	_focus_on = false


func focusing() -> bool:
	return _focus_on or focus_w > 0.0


## Onde a camera do foco fica: na frente do rosto (lado da camera ou do olhar), um pouco de lado e acima.
func focus_pose(node: Node3D, from_cam: Vector3) -> Array[Vector3]:
	var head := node.global_position + Vector3(0, focus_head_y, 0)
	var to_cam := Vector3(from_cam.x - head.x, 0.0, from_cam.z - head.z)
	if to_cam.length() < 0.05:
		to_cam = Vector3.BACK
	to_cam = to_cam.normalized()
	var front := to_cam
	if focus_look_dir.length() > 0.05:
		# o rosto vira para o alvo: a camera fica do lado do olhar, a ~50 graus dele, no lado mais perto da camera
		var ld := focus_look_dir.normalized()
		var a := ld.rotated(Vector3.UP, deg_to_rad(50.0))
		var b := ld.rotated(Vector3.UP, deg_to_rad(-50.0))
		front = a if a.dot(to_cam) >= b.dot(to_cam) else b
	var side := front.cross(Vector3.UP).normalized() * FOCUS_SIDE
	var pos := head + front * FOCUS_DIST + side + Vector3(0, FOCUS_RISE, 0)
	var look := head + Vector3(0, -FOCUS_FACE_ABOVE, 0)
	return [pos, look]


func _apply_focus(pos: Vector3, look: Vector3, delta: float) -> Array[Vector3]:
	var t := FOCUS_TIME_REDUCED if reduced_motion else FOCUS_TIME
	if delta > 0.0:
		focus_w = move_toward(focus_w, 1.0 if _focus_on else 0.0, delta / t)
	if focus_w <= 0.0 and not _focus_on:
		focus_node = null
		return [pos, look]
	if focus_node != null and is_instance_valid(focus_node):
		var pose := focus_pose(focus_node, pos)
		var fp := pose[0]
		if collision_mask != 0:
			fp = avoid(focus_node.global_position + Vector3(0, focus_head_y, 0), fp)
		if not _focus_has:
			_focus_pos = fp
			_focus_has = true
		else:
			_focus_pos = _focus_pos.lerp(fp, 1.0 - exp(-6.0 * maxf(delta, 0.0)))
		var k := focus_w if reduced_motion else smoothstep(0.0, 1.0, focus_w)
		pos = pos.lerp(_focus_pos, k)
		look = look.lerp(pose[1], k)
	return [pos, look]


## Tremor curto (desligado em reduced_motion).
func shake(amplitude: float = 0.12, duration: float = 0.25) -> void:
	if reduced_motion:
		return
	_shake_amp = maxf(_shake_amp, amplitude)
	_shake_time = maxf(_shake_time, duration)


## RB-R1 (tremor na corrida): o heroi anda em _physics_process sem interpolacao; a camera seguia em _process e, com
## render != 60 Hz, ora avancava sem o heroi ter andado, ora o alcancava aos saltos (serrilhado). Agora a camera anda no
## MESMO passo de fisica, depois dos atores (prioridade alta), com suavizacao exponencial (independente do delta).
func _ready_priority() -> void:
	process_physics_priority = 100


func _physics_process(delta: float) -> void:
	if orbit_enabled:
		orbit_step(delta)
	recenter_step(delta)
	_update(1.0 if reduced_motion else 1.0 - exp(-smooth * delta), delta)


func _update(weight: float, delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	_clock += delta
	var focus := target.global_position
	_update_lead(focus, delta)
	_update_run(delta)
	var rel := offset if framing_world else Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, -pitch) * offset)
	if not framing_world:
		rel *= 1.0 + RUN_ARM * run_open
	# Compensa o atraso do lerp (v / smooth em regime) com a velocidade suavizada: sem isso a camera fica para tras
	# (ou, correndo para ela, chega perto). Nada da antecipacao entra aqui.
	var lag := Vector3.ZERO if weight >= 1.0 else _vel / smooth
	var wanted := focus + rel + lag
	# Alguem moveu a camera por fora (captura, cena): parte de onde ela esta.
	if camera.global_position.distance_to(_written) > 0.0001:
		_follow_pos = camera.global_position
	_follow_pos = _follow_pos.lerp(wanted, weight)
	if not framing_world:
		_follow_pos = _keep_arm(focus, _follow_pos, Vector2(rel.x, rel.z).length())
	var pivot := focus + look_offset
	var look := pivot + (lead if not framing_world else Vector3.ZERO)
	var pos := _follow_pos
	if collision_mask != 0:
		var soft := avoid(pivot, _follow_pos, SOFT_RADIUS, SOFT_RADIUS - PROBE_RADIUS)
		pos = _smooth_arm(pivot, _follow_pos, avoid(pivot, _follow_pos), soft, delta)
	var fl := _apply_focus(pos, look, delta)
	if focusing() or _focus_last_ok:
		pos = fl[0]
		look = fl[1]
		# G29: passo maximo por quadro durante o foco e a volta (a partir de onde a camera esta)
		if not _focus_last_ok:
			_focus_last = camera.global_position
			_focus_last_ok = true
		if delta > 0.0 and pos.distance_to(_focus_last) > FOCUS_MAX_STEP:
			pos = _focus_last + (pos - _focus_last).normalized() * FOCUS_MAX_STEP
		_focus_last = pos
		_focus_last_ok = focusing() or pos.distance_to(fl[0]) > 0.01
	camera.global_position = pos
	_written = pos
	if _shake_time > 0.0 and not reduced_motion:
		_shake_time = maxf(0.0, _shake_time - delta)
		var a := _shake_amp * (_shake_time / maxf(_shake_time + delta, 0.001))
		look += Vector3(sin(_clock * 53.0), cos(_clock * 41.0), 0.0) * a
		if _shake_time <= 0.0:
			_shake_amp = 0.0
	if camera.global_position.distance_to(look) > 0.01:
		camera.look_at(look, Vector3.UP)
	_apply_fov()
	if occlusion != null:
		if occlusion_paused:
			occlusion.restore_all()
		else:
			occlusion.update(pos, focus, delta, reduced_motion, not framing_world)
		occluded = occlusion.swapped_now > 0


## G24a2 v2: `point` esta numa peca pontilhada, na area que o shader faz sumir? (testes)
func occlusion_covers(point: Vector3) -> bool:
	if occlusion == null or target == null:
		return false
	return occlusion.covers_point(point, camera.global_position, target.global_position)


## G24a: o atraso nunca aproxima a camera do heroi (distancia horizontal >= `arm`); so a mola de obstaculo encurta.
func _keep_arm(focus: Vector3, pos: Vector3, arm: float) -> Vector3:
	var flat := Vector3(pos.x - focus.x, 0.0, pos.z - focus.z)
	var h := flat.length()
	if h >= arm or h < 0.001:
		return pos
	var out := focus + flat * (arm / h)
	out.y = pos.y
	return out


## G24a: abertura suave na corrida pela velocidade planar suavizada.
func _update_run(delta: float) -> void:
	var want := 0.0 if framing_world else smoothstep(RUN_FROM, RUN_TO, Vector2(_vel.x, _vel.z).length())
	if delta <= 0.0:
		run_open = want
		return
	run_open = lerpf(run_open, want, 1.0 - exp(-3.0 / RUN_TIME * delta))


## FOV base = o que o estagio pediu (set_low_view, cenas); a corrida soma ate RUN_FOV, exceto em `reduced_motion`.
func _apply_fov() -> void:
	if absf(camera.fov - _fov_written) > 0.001:
		_fov_base = camera.fov
	camera.fov = _fov_base + (0.0 if reduced_motion else RUN_FOV * run_open)
	_fov_written = camera.fov


## Braco suavizado: a mola encurta (ARM_IN_TIME) e volta devagar (ARM_OUT_TIME) rumo a zona macia, com histerese de
## ARM_HYST (a esfera/copa que liga e desliga a cada quadro nao faz o braco ir e voltar); acima do limite duro
## (`hard_pos`) encosta na hora e zera a velocidade.
func _smooth_arm(look: Vector3, free_pos: Vector3, hard_pos: Vector3, soft_pos: Vector3, delta: float) -> Vector3:
	var free_len := free_pos.distance_to(look)
	if free_len < 0.01:
		return free_pos
	var hard := hard_pos.distance_to(look)
	var want := minf(soft_pos.distance_to(look), hard)
	# G24a2 v2: tambem com movimento reduzido a mola e suave (reduzido nunca pode saltar mais que o normal).
	if _arm < 0.0 or delta <= 0.0:
		_arm = want
		_arm_vel = 0.0
	elif want < _arm:
		_arm = _damp(_arm, want, ARM_IN_TIME, delta)
	elif want > _arm + ARM_HYST:
		_arm = _damp(_arm, want, ARM_OUT_TIME, delta)
	else:
		_arm = _damp(_arm, _arm, ARM_OUT_TIME, delta)
	if _arm > hard:
		# Limite duro: a camera encosta na hora, nunca fica dentro ou atras do obstaculo.
		_arm = hard
		_arm_vel = 0.0
	if _arm > free_len:
		_arm_vel = minf(_arm_vel, 0.0)
	_arm = clampf(_arm, minf(MIN_ARM, free_len), free_len)
	last_pull = free_len - _arm
	return look + (free_pos - look) / free_len * _arm


## Mola criticamente amortecida (sem salto de velocidade): `smooth_time` ~ tempo para chegar ao alvo.
func _damp(cur: float, want: float, smooth_time: float, delta: float) -> float:
	var omega := 2.0 / smooth_time
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := cur - want
	var temp := (_arm_vel + omega * change) * delta
	_arm_vel = (_arm_vel - omega * temp) * e
	return want + (change + temp) * e


## Posicao da camera sem obstaculo entre `from` (ponto de mira) e `to` (camera desejada).
## `radius`/`grow`: esfera e folga nas copas maiores para a zona macia (a mola comeca a encurtar antes da parede).
func avoid(from: Vector3, to: Vector3, radius: float = PROBE_RADIUS, grow: float = 0.0) -> Vector3:
	last_pull = 0.0
	var seg := to - from
	var dist := seg.length()
	if dist < 0.01 or not is_inside_tree():
		return to
	var dir := seg / dist
	var allowed := dist
	if _probe == null:
		_probe = SphereShape3D.new()
		_probe.radius = PROBE_RADIUS
		_probe_soft = SphereShape3D.new()
		_probe_soft.radius = SOFT_RADIUS
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe if radius <= PROBE_RADIUS else _probe_soft
	q.transform = Transform3D(Basis(), from)
	q.motion = seg
	q.collision_mask = collision_mask
	q.exclude = exclude
	var res := get_world_3d().direct_space_state.cast_motion(q)
	# [1, 1] = livre; [0, 0] = a mira ja comeca dentro de algo (ignora: nao colar a camera no heroi).
	if res.size() == 2 and res[1] > 0.0 and res[0] < 1.0:
		allowed = minf(allowed, dist * res[0] - ARM_MARGIN)
	var canopy_list: Array[Vector4] = occluders if avoid_canopies else ([] as Array[Vector4])
	for s in canopy_list:
		var c := Vector3(s.x, s.y, s.z)
		var w := s.w + grow
		var oc := from - c
		if oc.length() <= w:
			continue
		var b := oc.dot(dir)
		var disc := b * b - (oc.length_squared() - w * w)
		if disc < 0.0:
			continue
		var t := -b - sqrt(disc)
		if t > 0.0 and t < allowed:
			allowed = t - ARM_MARGIN
	if allowed >= dist:
		return to
	allowed = maxf(allowed, MIN_ARM)
	last_pull = dist - allowed
	return from + dir * allowed


# ---------- G31: a camera volta para tras do heroi ao andar ----------
## Liga a recentralizacao (o jogo v3 liga; cenas antigas e testes de camera ficam como estavam).
var recenter_enabled: bool = false
## O jogo segura a recentralizacao (cena, escalada, acao do heroi). O foco do G29 e o enquadramento livre seguram sozinhos.
var recenter_hold: bool = false
## Velocidade de andar (m/s) que da o ritmo base; correndo acelera ate RC_RUN_GAIN vezes (nao com movimento reduzido).
const RC_WALK := 1.4
const RC_RUN_GAIN := 1.6
## Ganho (1/s) sobre o erro de guinada, teto de velocidade (rad/s) e aceleracao angular maxima (rad/s^2).
const RC_GAIN := 3.0
const RC_MAX_SPEED := 2.6
const RC_ACCEL := 5.0
## Movimento reduzido: mais lento (fracao) e sem acelerar com a corrida.
const RC_REDUCED := 0.45
## Sem giro manual por isto (s) antes de voltar; depois, rampa de entrada (s).
const RC_MANUAL_WAIT := 1.0
const RC_RAMP := 0.6
## Abaixo disto (m/s) o heroi esta parado: a camera nao se mexe sozinha.
const RC_MIN_SPEED := 0.5
## Acima disto (m/s) o alvo foi teleportado ou trocado.
const RC_TELEPORT_SPEED := 12.0
## Braco encurtado (m) por obstaculo em que a recentralizacao para.
const RC_PULL_STOP := 0.4
## Olha esta guinada (rad) a frente: se ali a camera encosta (mais que RC_AHEAD_PULL m), nao gira.
const RC_LOOK_AHEAD := 0.35
const RC_AHEAD_PULL := 0.05
## Direcao precisa ficar firme por isto (s): lateral (erro > 60 graus) e de frente para a camera (erro > 135 graus).
const RC_SIDE_HOLD := 0.5
const RC_TOWARD_HOLD := 1.0
## Desvio (graus) que ainda conta como a mesma direcao de andar.
const RC_SAME_DIR_DEG := 25.0
var recenter_vel: float = 0.0       ## rad/s (publico para teste)
var recenter_ramp: float = 1.0
## Soma (rad) de tudo que a recentralizacao girou (o jogo desconta do comando de andar enquanto ele nao muda).
var recenter_total: float = 0.0
## Muda a cada corte de guinada (set_view).
var cut_serial: int = 0
var _rc_free: float = 1.0
var _since_manual: float = INF
var _rc_last: Vector3 = Vector3.INF
var _rc_dir: Vector3 = Vector3.ZERO
var _rc_dir_t: float = 0.0


## A camera na guinada `y` (mesmo braco e inclinacao) ficaria encurtada por obstaculo?
func _blocked_ahead(focus: Vector3, y: float) -> bool:
	if not is_inside_tree():
		return false
	var keep := last_pull
	var rel := Basis(Vector3.UP, y) * (Basis(Vector3.RIGHT, -pitch) * offset)
	var pivot := focus + look_offset
	avoid(pivot, focus + rel, SOFT_RADIUS, SOFT_RADIUS - PROBE_RADIUS)
	var pulled := last_pull > RC_AHEAD_PULL
	last_pull = keep
	return pulled


## Giro manual (alavanca, mouse, arrasto de toque): suspende a recentralizacao na hora.
func manual_turned() -> void:
	_since_manual = 0.0
	recenter_ramp = 0.0
	recenter_vel = 0.0


## Houve giro manual ha pouco (o comando de andar volta a ser relativo a camera nova).
func manual_recent() -> bool:
	return _since_manual < 0.15


## Guinada que poe a camera atras de quem anda na direcao `d` (horizontal).
static func yaw_behind(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


## Um passo da recentralizacao (publico para teste deterministico).
func recenter_step(delta: float) -> void:
	if delta <= 0.0:
		return
	_since_manual += delta
	var pos := target.global_position if target != null and is_instance_valid(target) else Vector3.INF
	var v := Vector3.ZERO
	if pos != Vector3.INF and _rc_last != Vector3.INF:
		v = (pos - _rc_last) / delta
		v.y = 0.0
		if v.length() > RC_TELEPORT_SPEED:
			v = Vector3.ZERO   # teleporte ou troca de alvo: nao e andar
			_rc_dir = Vector3.ZERO
	_rc_last = pos
	var speed := v.length()
	var want := 0.0
	var blocked := not recenter_enabled or recenter_hold or framing_world or focusing() or pos == Vector3.INF \
		or _since_manual < RC_MANUAL_WAIT or speed < RC_MIN_SPEED
	if speed >= RC_MIN_SPEED:
		var d := v / speed
		if _rc_dir != Vector3.ZERO and rad_to_deg(_rc_dir.angle_to(d)) <= RC_SAME_DIR_DEG:
			_rc_dir_t += delta
			_rc_dir = _rc_dir.slerp(d, clampf(4.0 * delta, 0.0, 1.0)).normalized()
		else:
			_rc_dir = d
			_rc_dir_t = 0.0
	else:
		_rc_dir = Vector3.ZERO
		_rc_dir_t = 0.0
	if not blocked:
		if _since_manual >= RC_MANUAL_WAIT:
			recenter_ramp = minf(1.0, recenter_ramp + delta / RC_RAMP)
		var err := wrapf(yaw_behind(_rc_dir) - yaw, -PI, PI)
		var a := absf(rad_to_deg(err))
		var hold := RC_TOWARD_HOLD if a > 135.0 else (RC_SIDE_HOLD if a > 60.0 else 0.0)
		if _rc_dir_t >= hold:
			var gain := clampf(speed / RC_WALK, 0.0, 1.0 if reduced_motion else RC_RUN_GAIN)
			var k := RC_REDUCED if reduced_motion else 1.0
			want = signf(err) * minf(absf(err) * RC_GAIN, RC_MAX_SPEED) * gain * k * recenter_ramp
			# G24a/G24a2: com o braco encurtado por parede, nao gira para dentro dela (so a mola de obstaculo decide)
			want *= clampf(1.0 - last_pull / RC_PULL_STOP, 0.0, 1.0)
			# e nao gira para onde a camera ja estaria encostada numa estrutura (G24a3: nada de entrar na parede)
			# (fator suavizado: liga e desliga sem tranco, senao o heroi vai e volta na tela)
			var free := 1.0
			if want != 0.0 and collision_mask != 0 and _blocked_ahead(pos, yaw + signf(want) * RC_LOOK_AHEAD):
				free = 0.0
			_rc_free = move_toward(_rc_free, free, delta * 2.0)
			want *= _rc_free
	recenter_vel = move_toward(recenter_vel, want, RC_ACCEL * delta)
	if absf(recenter_vel) > 0.0001:
		yaw = wrapf(yaw + recenter_vel * delta, -PI, PI)
		recenter_total += recenter_vel * delta


## Um passo de orbita pelas acoes da Input Map (publico para teste deterministico).
func orbit_step(delta: float) -> void:
	var h := Input.get_axis(&"cam_left", &"cam_right")
	var v := Input.get_axis(&"cam_down", &"cam_up")
	if absf(h) > 0.05 or absf(v) > 0.05:
		manual_turned()
	yaw = wrapf(yaw - h * ORBIT_SPEED * delta, -PI, PI)
	pitch = clampf(pitch - v * PITCH_SPEED * delta, PITCH_MIN, PITCH_MAX)


## Giro por arrasto (mouse preso ou dedo, RB-M1): `rel` em px; x gira em volta do heroi, y inclina (limitado).
func orbit_by(rel: Vector2, yaw_sens: float = MOUSE_SENS, pitch_sens: float = MOUSE_SENS) -> void:
	if rel.length() > 0.01:
		manual_turned()
	yaw = wrapf(yaw - rel.x * yaw_sens, -PI, PI)
	pitch = clampf(pitch + rel.y * pitch_sens, PITCH_MIN, PITCH_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if not orbit_enabled:
		return
	# RB-M1: o mouse que a Godot emula do toque nao prende nem gira (o toque gira pela camada TouchControls).
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# G5: o modo do mouse e do MouseLock; com painel clicavel aberto o pedido de prender fica guardado.
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and not MouseLock.captured() and not MouseLock.blocked() and not get_tree().paused:
		MouseLock.capture()
	elif event is InputEventMouseMotion and MouseLock.captured():
		orbit_by((event as InputEventMouseMotion).relative)
	elif event.is_action_pressed(&"ui_cancel") and not event.is_action_pressed(&"pause"):
		# Esc fora da pausa solta o mouse de vez; a pausa so bloqueia (ao fechar, volta a prender).
		release_mouse()


func release_mouse() -> void:
	MouseLock.release()


func _exit_tree() -> void:
	release_mouse()


func _update_lead(focus: Vector3, delta: float) -> void:
	if delta <= 0.0 or not _has_last:
		lead = Vector3.ZERO
		_vel = Vector3.ZERO
		_last_focus = focus
		_has_last = true
		return
	var v := (focus - _last_focus) / delta
	_last_focus = focus
	v.y = 0.0
	if v.length() > 40.0:
		v = Vector3.ZERO
		_vel = Vector3.ZERO
	_vel = _vel.lerp(v, 1.0 - exp(-8.0 * delta))
	if reduced_motion:
		lead = Vector3.ZERO
		return
	var want := v * lead_time
	if want.length() > LEAD_MAX:
		want = want.normalized() * LEAD_MAX
	# Teleporte (salto grande num quadro) nao conta como movimento.
	if v.length() > 40.0:
		want = Vector3.ZERO
	lead = lead.lerp(want, clampf(LEAD_SMOOTH * delta, 0.0, 1.0))
