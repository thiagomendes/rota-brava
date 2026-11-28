extends RefCounted
## RB-R1 G31: a camera volta para tras do heroi ao andar. Deterministico: um CameraRig com alvo que anda em linha reta
## a passo fixo de 1/60 s (recenter_step chamado direto, sem fisica). Mede, partindo de 180 graus (camera olhando o
## rosto, heroi andando para ela): tempo ate < 20 graus de tras, maior passo de guinada por quadro (<= 4 graus),
## maior variacao de velocidade angular por quadro (aceleracao suave), parado sem mexer, giro manual suspende na hora e
## so volta depois de ~1 s, lateral curto e zigue-zague nao giram, foco do G29 e `recenter_hold` seguram, movimento
## reduzido mais lento e sem acelerar com a corrida, desligado nao mexe. Nao comprova a sensacao (pendente de Thiago).

const DT := 1.0 / 60.0
const WALK := 1.4
const RUN := 3.6

var r


func run(runner) -> void:
	r = runner
	var res := await _from_behind_face(false, WALK)
	r.check(res["t"] >= 1.5 and res["t"] <= 2.5, "G31: de 180 graus a < 20 graus andando em %.2f s (1,5 a 2,5 s)" % res["t"])
	r.check(res["max_step"] <= 4.0, "G31: maior passo de guinada %.2f graus/quadro (<= 4)" % res["max_step"])
	r.check(res["max_dv"] <= 6.0, "G31: aceleracao angular suave: maior variacao %.2f graus/s por quadro (<= 6)" % res["max_dv"])
	r.check(res["final"] < 5.0, "G31: segue andando e fica atras (%.1f graus no fim)" % res["final"])
	var run_res := await _from_behind_face(false, RUN)
	r.check(run_res["t"] < res["t"], "G31: correndo volta mais rapido (%.2f s contra %.2f s)" % [run_res["t"], res["t"]])
	var red := await _from_behind_face(true, WALK)
	var red_run := await _from_behind_face(true, RUN)
	r.check(red["t"] > res["t"] and red["max_step"] <= 4.0, "G31 reduzido: mais lento (%.2f s contra %.2f s)" % [red["t"], res["t"]])
	r.check(absf(red_run["t"] - red["t"]) < 0.05, "G31 reduzido: correr nao acelera (%.2f s / %.2f s)" % [red_run["t"], red["t"]])
	await _still()
	await _manual()
	await _short_moves()
	await _holds()


func _rig() -> Array:
	var root := Node3D.new()
	r.tree.root.add_child(root)
	var rig := CameraRig.new()
	root.add_child(rig)
	rig.set_physics_process(false)
	var t := Node3D.new()
	root.add_child(t)
	rig.set_low_view(0.0)
	rig.follow(t, true)
	rig.recenter_enabled = true
	await r.frames(1)
	return [root, rig, t]


func _err(rig: CameraRig, d: Vector3) -> float:
	return absf(rad_to_deg(wrapf(CameraRig.yaw_behind(d) - rig.yaw, -PI, PI)))


## Anda em linha reta (d) com a camera de frente para o heroi; devolve {t, max_step, max_dv, final}.
func _from_behind_face(reduced: bool, speed: float) -> Dictionary:
	var parts := await _rig()
	var rig: CameraRig = parts[1]
	var t: Node3D = parts[2]
	rig.reduced_motion = reduced
	var d := Vector3(0.6, 0, -0.8).normalized()
	rig.yaw = wrapf(CameraRig.yaw_behind(d) + PI, -PI, PI)
	var reach := -1.0
	var max_step := 0.0
	var max_dv := 0.0
	var last_v := 0.0
	var time := 0.0
	for i in 60 * 8:
		t.global_position += d * speed * DT
		var y0 := rig.yaw
		rig.recenter_step(DT)
		time += DT
		max_step = maxf(max_step, absf(rad_to_deg(wrapf(rig.yaw - y0, -PI, PI))))
		max_dv = maxf(max_dv, absf(rad_to_deg(rig.recenter_vel - last_v)))
		last_v = rig.recenter_vel
		if reach < 0.0 and _err(rig, d) < 20.0:
			reach = time
	var out := {"t": reach if reach > 0.0 else INF, "max_step": max_step, "max_dv": max_dv, "final": _err(rig, d)}
	parts[0].queue_free()
	await r.frames(1)
	return out


func _steps(rig: CameraRig, t: Node3D, d: Vector3, speed: float, frames: int) -> void:
	for i in frames:
		t.global_position += d * speed * DT
		rig.recenter_step(DT)


func _still() -> void:
	var parts := await _rig()
	var rig: CameraRig = parts[1]
	var t: Node3D = parts[2]
	rig.yaw = 2.5
	_steps(rig, t, Vector3.ZERO, 0.0, 180)
	r.check(absf(rig.yaw - 2.5) < 0.0001, "G31: parado a camera nao se mexe (%.4f rad)" % absf(rig.yaw - 2.5))
	rig.recenter_enabled = false
	_steps(rig, t, Vector3(1, 0, 0), WALK, 180)
	r.check(absf(rig.yaw - 2.5) < 0.0001, "G31: desligada (cenas antigas) nao gira")
	parts[0].queue_free()
	await r.frames(1)


func _manual() -> void:
	var parts := await _rig()
	var rig: CameraRig = parts[1]
	var t: Node3D = parts[2]
	var d := Vector3(1, 0, 0)
	rig.yaw = wrapf(CameraRig.yaw_behind(d) + deg_to_rad(90.0), -PI, PI)
	_steps(rig, t, d, WALK, 50)
	var turning := absf(rig.recenter_vel) > 0.1
	rig.orbit_by(Vector2(40, 0))   # arrasto/mouse
	var after := rig.yaw
	_steps(rig, t, d, WALK, 1)
	r.check(turning and rig.recenter_vel == 0.0 and absf(rig.yaw - after) < 0.0001,
		"G31: giro manual suspende na hora (girava: %s)" % turning)
	_steps(rig, t, d, WALK, 54)   # 0,9 s
	r.check(absf(rig.yaw - after) < 0.0001, "G31: sem giro manual por 0,9 s ainda espera")
	var y0 := rig.yaw
	_steps(rig, t, d, WALK, 30)
	var moved := absf(rad_to_deg(wrapf(rig.yaw - y0, -PI, PI)))
	r.check(moved > 0.5 and rig.recenter_ramp > 0.0 and rig.recenter_ramp < 1.0,
		"G31: depois de ~1 s volta com rampa (%.2f graus, rampa %.2f)" % [moved, rig.recenter_ramp])
	parts[0].queue_free()
	await r.frames(1)


## Lateral curto (0,4 s) e zigue-zague de frente para a camera nao giram.
func _short_moves() -> void:
	var parts := await _rig()
	var rig: CameraRig = parts[1]
	var t: Node3D = parts[2]
	rig.yaw = 0.0
	var side := Vector3(1, 0, 0)    # camera atras de -Z; andar em X e lateral (90 graus)
	_steps(rig, t, side, WALK, 24)
	r.check(absf(rad_to_deg(rig.yaw)) < 0.5, "G31: deslocamento lateral curto (0,4 s) nao gira (%.2f graus)" % rad_to_deg(rig.yaw))
	_steps(rig, t, Vector3.ZERO, 0.0, 30)
	rig.yaw = 0.0
	rig.recenter_vel = 0.0
	for k in 6:   # zigue-zague para a camera (+Z) a cada 0,5 s
		var dz := Vector3(0.7 if k % 2 == 0 else -0.7, 0, 1).normalized()
		_steps(rig, t, dz, WALK, 30)
	r.check(absf(rad_to_deg(rig.yaw)) < 3.0, "G31: zigue-zague de frente para a camera nao gira a tela (%.2f graus)" % rad_to_deg(rig.yaw))
	parts[0].queue_free()
	await r.frames(1)


func _holds() -> void:
	var parts := await _rig()
	var rig: CameraRig = parts[1]
	var t: Node3D = parts[2]
	var d := Vector3(1, 0, 0)
	rig.yaw = wrapf(CameraRig.yaw_behind(d) + deg_to_rad(90.0), -PI, PI)
	var y0 := rig.yaw
	rig.recenter_hold = true   # cena, escalada, olhar dirigido
	_steps(rig, t, d, WALK, 120)
	r.check(absf(rig.yaw - y0) < 0.0001, "G31: cena/escalada (recenter_hold) segura")
	rig.recenter_hold = false
	rig.focus_on(t)            # foco de fala do G29
	_steps(rig, t, d, WALK, 120)
	r.check(absf(rig.yaw - y0) < 0.0001, "G31: foco de fala do G29 segura")
	parts[0].queue_free()
	await r.frames(1)
