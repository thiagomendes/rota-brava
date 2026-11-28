extends RefCounted
## RB-R1 G29: fala de heroi com trava e foco. Confere ESTADO: classificacao story/aside de toda fala do trio na ficha;
## fala de historia trava o controle (heroi parado, sem pulo, acao contextual bloqueada), solta no fim e com "agir"
## (`interact` pela Input Map); radio e narrador nao travam; comentario mostra o indicador sobre o falante; duas falas
## de heroi nunca se sobrepoem e o comentario velho sai da fila quando entra a historia; nenhuma acao comeca com a
## fala travada (espera e comeca depois); camera do foco anda <= 0,25 m por quadro na ida e na volta (normal e movimento
## reduzido); pausa no meio do foco; cena nao usa a trava. M5: "Daqui de cima vejo o bote" sai com o Pico no telhado,
## antes da descida, olhando o bote (< 25 graus) com o gesto tocando; toda fala de historia comeca perto (< 1 m) de onde
## o falante estava quando ela foi dita. Seguidores nunca sobem com o Pico (M2, M3, M5, M7), nem pela troca de heroi.
## Nao comprova o visual (capturas em captures/g29) nem a sensacao no aparelho.

const STORY_KEY := "ep01.plaza.tracker.dry_stream"
const ASIDE_KEY := "ep01.team.tracker.success_1"
const MAX_STEP := 0.25
## Clipes que o modelo ja tem ou que o G30 vai trazer (gesto marcado espera o clipe; sem ele cai na reserva ou em idle).
const KNOWN_CLIPS: Array[StringName] = [&"point", &"look_up", &"wave", &"celebrate", &"inspect", &"react_surprise",
	&"team_pose", &"look_far", &"think", &"nod", &"shrug", &"explain"]

var r


func run(runner) -> void:
	r = runner
	Ep01V3Main.save_path = ""
	_classification()
	await _lock_and_skip()
	await _natural_release_and_camera(false)
	await _natural_release_and_camera(true)
	await _radio_aside_queue()
	await _action_waits()
	await _pause_and_cutscene()
	await _m5_sees_boat()
	await _followers_stay_down()
	await _touch_skip_only_speech()
	await _aloft_cleared()
	Ep01V3Main.start_mission = &""


func _classification() -> void:
	var sheet := Ep01V3Dialogue.sheet()
	var lines: Dictionary = sheet.get("lines", {})
	var counts := {&"story": 0, &"aside": 0}
	var missing: Array[String] = []
	for k: String in lines:
		var who := Ep01V3Dialogue.speaker_of(k)
		if not who in Ep01V3Dialogue.HEROES:
			if Ep01V3Dialogue.line_class(k) != &"":
				missing.append(k + " (nao e heroi)")
			continue
		var c := Ep01V3Dialogue.line_class(k)
		if not counts.has(c):
			missing.append(k)
		else:
			counts[c] += 1
	r.check(missing.is_empty(), "G29: toda fala do trio tem class story/aside (e so elas) %s" % str(missing.slice(0, 5)))
	var not_story: Array[String] = []
	for sec: String in ["mission_start", "mission_done"]:
		for id: String in (sheet.get(sec, {}) as Dictionary):
			for k: Variant in (sheet[sec] as Dictionary)[id]:
				if Ep01V3Dialogue.speaker_of(str(k)) in Ep01V3Dialogue.HEROES and not Ep01V3Dialogue.is_story(str(k)):
					not_story.append(str(k))
	r.check(not_story.is_empty(), "G29: falas de heroi do inicio e fim de missao sao story %s" % str(not_story))
	r.check(Ep01V3Dialogue.is_story("ep01.street.climber.sees_boat") and Ep01V3Dialogue.look_at_of("ep01.street.climber.sees_boat") == &"M6_Dinghy",
		"G29: 'vejo o bote' e story e olha para o bote (M6_Dinghy)")
	r.check(Ep01V3Dialogue.line_class(ASIDE_KEY) == &"aside", "G29: sucesso do Rastro e aside")
	var bad_clip: Array[String] = []
	for k: String in lines:
		for c in Ep01V3Dialogue.gesture_clips(k):
			if not c in KNOWN_CLIPS:
				bad_clip.append("%s:%s" % [k, c])
	r.check(bad_clip.is_empty(), "G29: gestos da ficha sao clipes conhecidos ou do G30 %s" % str(bad_clip))
	print("[G29] story=%d aside=%d" % [counts[&"story"], counts[&"aside"]])
	r.check(counts[&"story"] > 20 and counts[&"aside"] > 40, "G29: contagem story %d / aside %d" % [counts[&"story"], counts[&"aside"]])


# ---------- helpers ----------

func _new_main(mission: StringName) -> Ep01V3Main:
	Ep01V3Main.start_mission = mission
	var main := (load("res://episodes/ep01/v3/ep01_v3_main.tscn") as PackedScene).instantiate() as Ep01V3Main
	r.tree.root.add_child(main)
	r.tree.current_scene = main
	await r.frames(4)
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
		await r.frames(3)
	main.hud.clear_speech()
	main.guide.skip_look()
	await r.frames(3)
	await _wait_until(func() -> bool: return not main.speech_locked and not main.camera_rig.focusing(), 4.0)
	return main


func _free(main: Ep01V3Main) -> void:
	for a: StringName in [&"move_up", &"jump", &"interact"]:
		Input.action_release(a)
	main.queue_free()
	await r.frames(2)
	r.tree.current_scene = null
	r.tree.paused = false
	Ep01V3Main.start_mission = &""


func _hero(main: Ep01V3Main, m: StringName) -> MemberActor:
	var a := main.actors[m] as MemberActor
	main.active_member = m
	main.set_controlled(a)
	if main.current != null:
		main.current.set_active_hero(m)
	return a


func _wait_until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while t < limit:
		if cond.call():
			return true
		await r.tree.physics_frame
		t += r.tree.root.get_physics_process_delta_time()
	return bool(cond.call())


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await r.frames(1)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await r.frames(2)


func _act(main: Ep01V3Main, m: StringName, id: StringName, limit: float = 25.0) -> void:
	var a := _hero(main, m)
	main.land.call("_on_spot", id, a)
	await _wait_until(func() -> bool: return int(main.land.get("_acts")) == 0 and not main.speech_locked, limit)
	await r.frames(2)


# ---------- trava, soltura e pular ----------

func _lock_and_skip() -> void:
	var main := await _new_main(&"M3")
	var rastro := _hero(main, &"tracker")
	await r.frames(3)
	var p0 := rastro.global_position
	main.say(STORY_KEY)
	var started := await _wait_until(func() -> bool: return main.speech_locked, 2.0)
	r.check(started and main.speech_speaker == rastro, "G29 trava: a fala de historia do Rastro liga a trava")
	r.check(main.blocked() and rastro.speech_hold, "G29 trava: controle bloqueado (blocked) e heroi segurado")
	Input.action_press(&"move_up")
	Input.action_press(&"jump")
	await r.frames(40)
	Input.action_release(&"move_up")
	Input.action_release(&"jump")
	var moved := Vector2(rastro.global_position.x - p0.x, rastro.global_position.z - p0.z).length()
	r.check(moved < 0.05 and rastro.jumps == 0, "G29 trava: andar e pular nao mexem o heroi (%.3f m, %d pulos)" % [moved, rastro.jumps])
	r.check(main.camera_rig.focusing(), "G29 trava: camera em foco no rosto")
	# "agir" pula a fala e devolve o controle
	await _press(&"interact")
	await r.frames(3)
	r.check(not main.speech_locked and not rastro.speech_hold and not main.hud.has_pending(STORY_KEY),
		"G29 pular: interact pula a fala e solta a trava")
	var p1 := rastro.global_position
	Input.action_press(&"move_up")
	await r.frames(30)
	Input.action_release(&"move_up")
	var moved2 := Vector2(rastro.global_position.x - p1.x, rastro.global_position.z - p1.z).length()
	r.check(moved2 > 0.2, "G29 pular: depois de pular o heroi anda (%.2f m)" % moved2)
	await _free(main)


## Fala inteira (sem pular): trava ate o fim do tempo da fala; camera vai e volta sem salto.
func _natural_release_and_camera(reduced: bool) -> void:
	var main := await _new_main(&"M3")
	var rastro := _hero(main, &"tracker")
	main.camera_rig.reduced_motion = reduced
	await r.frames(30)
	var tag := "reduzido" if reduced else "normal"
	var cam := main.camera_rig.camera
	var last := cam.global_position
	var max_step := 0.0
	var max_w := 0.0
	main.say(STORY_KEY)
	var t := 0.0
	var locked_s := 0.0
	var released_at := -1.0
	var min_head := INF
	while t < 8.0:
		await r.tree.physics_frame
		var dt: float = r.tree.root.get_physics_process_delta_time()
		t += dt
		max_step = maxf(max_step, cam.global_position.distance_to(last))
		last = cam.global_position
		max_w = maxf(max_w, main.camera_rig.focus_w)
		if main.speech_locked:
			locked_s += dt
			min_head = minf(min_head, cam.global_position.distance_to(rastro.global_position + Vector3(0, 1.0, 0)))
		elif locked_s > 0.0 and released_at < 0.0:
			released_at = t
		if released_at > 0.0 and main.camera_rig.focus_w <= 0.0 and not main.camera_rig.focusing() and t > released_at + 0.5:
			break
	var want := Hud.line_seconds(STORY_KEY)
	r.check(locked_s >= want * 0.8 and locked_s <= want + 1.5,
		"G29 %s: trava dura a fala (%.2f s; Hud.line_seconds sem voz %.2f s)" % [tag, locked_s, want])
	r.check(released_at > 0.0 and not rastro.speech_hold, "G29 %s: no fim da fala a trava solta sozinha" % tag)
	r.check(max_w >= 0.99 and min_head < 3.2, "G29 %s: camera chega ao rosto (peso %.2f, %.2f m da cabeca)" % [tag, max_w, min_head])
	r.check(max_step <= MAX_STEP, "G29 %s: maior passo da camera no foco e na volta %.3f m (<= %.2f)" % [tag, max_step, MAX_STEP])
	r.check(main.camera_rig.focus_w <= 0.0, "G29 %s: camera volta ao seguir (peso %.2f)" % [tag, main.camera_rig.focus_w])
	await _free(main)


# ---------- radio, narrador, comentario e fila ----------

func _radio_aside_queue() -> void:
	var main := await _new_main(&"M3")
	_hero(main, &"tracker")
	var ever_locked := [false]
	var watch := func(_k: String) -> void: ever_locked[0] = ever_locked[0] or main.speech_locked
	main.hud.line_started.connect(watch)   # main ligou antes: a trava ja esta decidida aqui
	for k: String in ["ep01.lumi.cheer_1", "ep01.narrator.bridge.m1_m2"]:
		main.say(k)
	var any_lock := false
	var t := 0.0
	while main.hud.is_speaking() and t < 12.0:
		await r.tree.physics_frame
		t += r.tree.root.get_physics_process_delta_time()
		any_lock = any_lock or main.speech_locked or main.camera_rig.focusing()
	r.check(not any_lock and not main.blocked(), "G29: radio (Lumi) e narrador nao travam nem aproximam a camera")
	# comentario: indicador sobre o falante, sem trava
	main.say(ASIDE_KEY)
	await _wait_until(func() -> bool: return main.aside_badge_for != &"", 2.0)
	r.check(main.aside_badge_for == &"tracker" and not main.speech_locked and not main.blocked(),
		"G29 comentario: indicador sobre o Rastro e jogo livre (%s)" % main.aside_badge_for)
	main.hud.clear_speech()
	await _wait_until(func() -> bool: return not main.hud.is_speaking(), 3.0)
	r.check(main.aside_badge_for == &"", "G29 comentario: indicador some com a fala")
	# fila: radio tocando, comentario esperando, historia chega: o comentario sai, a historia espera o radio
	main.speech_log.clear()
	main.say("ep01.lumi.cheer_2")
	main.say("ep01.team.climber.success_1")
	main.say("ep01.street.climber.gull_fish")
	main.say("ep01.plaza.climber.m3_done")
	main.say("ep01.team.pilot.success_1")
	await _wait_until(func() -> bool: return not main.hud.is_speaking(), 25.0)
	var keys: Array[String] = []
	for e: Dictionary in main.speech_log:
		keys.append(String(e["key"]))
	r.check(not "ep01.team.climber.success_1" in keys and "ep01.team.pilot.success_1" in keys,
		"G29 fila: comentario velho sai quando entra a historia; o novo espera a vez %s" % str(keys))
	var overlap := 0
	for i in range(1, main.speech_log.size()):
		var a: Dictionary = main.speech_log[i - 1]
		var b: Dictionary = main.speech_log[i]
		if int(a["t1"]) < 0 or int(b["t0"]) < int(a["t1"]):
			overlap += 1
	r.check(overlap == 0 and main.speech_log.size() == 4, "G29 fila: %d sobreposicoes entre %d falas (0)" % [overlap, main.speech_log.size()])
	await _free(main)


# ---------- acao espera a fala ----------

func _action_waits() -> void:
	var main := await _new_main(&"M3")
	var land := main.land
	var pico := _hero(main, &"climber")
	pico.teleport(land.points[&"FountainBase"] + Vector3(0, 0.05, 0))
	await r.frames(3)
	land.acts_begun_locked = 0
	main.say("ep01.plaza.climber.m3_done")
	await _wait_until(func() -> bool: return main.speech_locked, 2.0)
	r.check(main.speech_locked, "G29 acao: fala travada antes da acao")
	# o jogador ja apertou agir (ou a missao pediu a acao): ela espera a fala acabar
	land.call("_on_spot", &"fountain_climb", pico)
	var acts_during := 0
	while main.speech_locked:
		await r.tree.physics_frame
		if main.speech_locked and (pico.scripted or pico.aloft):
			acts_during += 1
	await _wait_until(func() -> bool: return pico.scripted, 2.0)
	r.check(acts_during == 0 and land.acts_begun_locked == 0, "G29 acao: nenhuma acao comeca com a fala travada (%d quadros, %d inicios)" % [acts_during, land.acts_begun_locked])
	r.check(pico.scripted or pico.aloft, "G29 acao: depois da fala a acao comeca")
	await _wait_until(func() -> bool: return int(land.get("_acts")) == 0, 20.0)
	await _free(main)


# ---------- pausa e cena ----------

func _pause_and_cutscene() -> void:
	var main := await _new_main(&"M3")
	var rastro := _hero(main, &"tracker")
	main.say(STORY_KEY)
	await _wait_until(func() -> bool: return main.speech_locked, 2.0)
	await r.frames(20)
	main._pause()
	await r.frames(90)
	var still := main.speech_locked and main.hud.pause_open
	main._resume()
	await _wait_until(func() -> bool: return not main.speech_locked, 8.0)
	r.check(still and not main.speech_locked and not rastro.speech_hold and not main.blocked(),
		"G29 pausa: pausar no foco segura a fala e depois ela termina e solta")
	var cs := main.cutscene
	if cs != null:
		await _wait_until(func() -> bool: return not main.camera_rig.focusing(), 4.0)
		cs.playing = true
		main.speech_log.clear()
		main.say("ep01.plaza.climber.m3_done")
		await _wait_until(func() -> bool: return not main.speech_log.is_empty(), 3.0)
		await r.frames(5)
		r.check(not main.speech_locked and not main.camera_rig.focusing(), "G29 cena: fala dentro da cena nao usa a trava nem o foco")
		cs.playing = false
		main.hud.clear_speech()
	else:
		r.check(false, "G29 cena: Ep01V3Main sem cutscene")
	await _free(main)


# ---------- M5: a fala do bote sai no telhado ----------

func _m5_sees_boat() -> void:
	var main := await _new_main(&"M5")
	var land := main.land
	for ev: StringName in [&"feather_followed", &"feather_followed", &"feather_followed", &"feather_followed", &"compass_read"]:
		for who: StringName in [&"tracker", &"climber", &"pilot"]:
			if main.current.notify(ev, who):
				break
	await r.frames(3)
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
		await r.frames(3)
	main.hud.clear_speech()
	await _wait_until(func() -> bool: return not main.hud.is_speaking() and not main.speech_locked, 8.0)
	var pico := _hero(main, &"climber")
	var base: Vector3 = land.points[&"CratesBase"]
	pico.teleport(base + Vector3(0, 0.05, 0))
	await r.frames(2)
	main.speech_log.clear()
	var at_line := {}
	var probe := func(k: String) -> void:
		if k == "ep01.street.climber.sees_boat":
			at_line["pos"] = pico.global_position
			at_line["aloft"] = pico.aloft
			at_line["locked"] = main.speech_locked
	main.hud.line_started.connect(probe)   # main ligou antes: a trava ja esta decidida aqui
	await _act(main, &"climber", &"crates_climb", 20.0)
	land.call("_set_busy", true)
	main.land.call("_on_spot", &"fish", pico)
	# no meio da fala do bote: angulo do olhar e gesto
	var on_boat_line := func() -> bool:
		return main.speech_locked and main.speech_speaker == pico and at_line.has("pos") \
			and main.hud.has_pending("ep01.street.climber.sees_boat")
	await _wait_until(on_boat_line, 40.0)
	await r.frames(20)
	var dinghy := main.world.marker(&"M6_Dinghy").global_position
	var head := head_dir(pico)
	var hpos: Vector3 = head[1]
	var hdir: Vector3 = head[0]
	var to := dinghy - hpos
	to.y = 0.0
	hdir.y = 0.0
	var ang := rad_to_deg(hdir.angle_to(to)) if hdir.length() > 0.01 and to.length() > 0.01 else 180.0
	var gest := pico.action_playing()
	var ground := base.y
	var pos: Vector3 = at_line.get("pos", Vector3.ZERO)
	r.check(at_line.get("locked", false) and at_line.get("aloft", false) and pos.y - ground > 1.5,
		"G29 M5: 'vejo o bote' comeca com o Pico no telhado e a trava ligada (%.2f m acima da rua)" % (pos.y - ground))
	r.check(head[2] and ang < 25.0, "G29 M5: a cabeca do Pico (osso head) aponta para o bote durante a fala (%.1f graus)" % ang)
	r.check(gest == &"look_far", "G29 M5 (G30): o Pico toca look_far na fala do bote (%s)" % gest)
	# G30: todo gesto marcado numa fala de historia existe no modelo do falante (toca o clipe, nao a reserva)
	var missing: Array[String] = []
	var n_g := 0
	for k: String in Ep01V3Dialogue.all_keys():
		if not Ep01V3Dialogue.is_story(k):
			continue
		var clips := Ep01V3Dialogue.gesture_clips(k)
		if clips.is_empty():
			continue
		n_g += 1
		var who := main.actors.get(Ep01V3Dialogue.speaker_of(k)) as MemberActor
		if who == null or who.model == null or not who.model.has_animation(clips[0]):
			missing.append("%s:%s" % [k, clips[0]])
	r.check(missing.is_empty(), "G29/G30: o primeiro gesto das %d falas de historia existe no modelo do falante %s" % [n_g, str(missing)])
	r.check(main.camera_rig.focusing(), "G29 M5: camera no rosto do Pico no telhado")
	await _wait_until(func() -> bool: return int(land.get("_acts")) == 0, 40.0)
	r.check(main.current == null or main.missions[5].is_completed(), "G29 M5: a missao conclui depois da fala e da descida")
	# geral: toda fala de historia comeca perto de onde o falante estava quando ela foi dita
	var far: Array[String] = []
	var n := 0
	for e: Dictionary in main.speech_log:
		if not bool(e["story"]) or (e["said_pos"] as Vector3) == Vector3.INF or (e["start_pos"] as Vector3) == Vector3.INF:
			continue
		n += 1
		var d := (e["said_pos"] as Vector3).distance_to(e["start_pos"] as Vector3)
		if d > 1.0:
			far.append("%s %.1f m" % [e["key"], d])
	r.check(n >= 2 and far.is_empty(), "G29 M5: %d falas de historia comecam onde foram ditas (< 1 m) %s" % [n, str(far)])
	land.call("_set_busy", false)
	await _free(main)


## Direcao (horizontal) para onde o osso `head` olha, a posicao dele e se achou o osso. O eixo da frente do rosto e
## calibrado na pose de repouso: o eixo do osso mais alinhado com a frente do corpo (-Z do visual) no repouso.
static func head_dir(a: MemberActor) -> Array:
	var sk: Skeleton3D = a.model.skeleton() if a.model != null and a.model.has_method(&"skeleton") else null
	var i := sk.find_bone("head") if sk != null else -1
	if i < 0:
		return [Vector3.ZERO, a.global_position + Vector3(0, 1.0, 0), false]
	var body_fwd_sk := (sk.global_basis.inverse() * -a.visual().global_basis.z).normalized()
	var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
	var best := Vector3.ZERO
	var best_dot := -INF
	for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var d := (rest * axis).dot(body_fwd_sk)
		if d > best_dot:
			best_dot = d
			best = axis
	var pose := sk.global_transform * sk.get_bone_global_pose(i)
	return [(pose.basis.orthonormalized() * best).normalized(), pose.origin, true]


# ---------- seguidores nunca sobem com o Pico ----------

const CLIMBS := [
	[&"M2", &"shed_climb", &"ShedBase"],
	[&"M3", &"fountain_climb", &"FountainBase"],
	[&"M5", &"crates_climb", &"CratesBase"],
	[&"M7", &"stair_climb", &"StairFoot"],
]


func _followers_stay_down() -> void:
	for c: Array in CLIMBS:
		var main := await _new_main(c[0])
		var land := main.land
		var pico := _hero(main, &"climber")
		var base: Vector3 = main.ground_near(land.points[c[2]] as Vector3)
		pico.teleport(base + Vector3(0, 0.05, 0))
		await r.frames(3)
		main.set_followers_enabled(true)
		await _act(main, &"climber", c[1], 30.0)
		var top := pico.global_position.y - base.y
		var others: Array[MemberActor] = []
		for m: StringName in [&"tracker", &"pilot"]:
			others.append(main.actors[m] as MemberActor)
		var aloft_after := pico.aloft
		# longe e fora da vista (o teleporte de reagrupar disparava) e por fim a troca para quem ficou no chao
		var y0 := {}
		for o in others:
			o.teleport(main.ground_near(base + Vector3(14.0, 0.0, 0.0)) + Vector3(0, 0.05, 0))
			o.gave_up = true
		await r.frames(10)
		for o in others:
			y0[o] = o.global_position.y
		await r.frames(200)
		main._regroup_followers()
		await r.frames(5)
		var worst := -INF
		for o in others:
			worst = maxf(worst, o.global_position.y - float(y0[o]))
		main._pending_switch = &"pilot"
		main._on_handoff_confirmed()
		await r.frames(10)
		var leme := main.actors[&"pilot"] as MemberActor
		var leme_up := leme.global_position.y - float(y0[leme])
		r.check(top > 0.6 and aloft_after, "G29 %s: o Pico subiu (%.2f m) e esta no alto" % [c[0], top])
		r.check(worst < 0.6, "G29 %s: seguidores nao sobem com o Pico (mais alto %.2f m acima do chao deles)" % [c[0], worst])
		r.check(leme_up < 0.6, "G29 %s: na troca a Leme fica no chao (%.2f m)" % [c[0], leme_up])
		land.call("_set_busy", false)
		await _free(main)


# ---------- r2: o toque so pula a fala na legenda ou no botao agir ----------

func _touch(main: Ep01V3Main, p: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = r.tree.root.get_final_transform() * p   # janela -> mesma conta do test_touch_controls
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await r.frames(2)
	await r.frames(3)


func _touch_skip_only_speech() -> void:
	var main := await _new_main(&"M3")
	_hero(main, &"tracker")
	var tc := main.touch
	var vp := tc.view_size()
	var spots := {"joystick": tc.stick_home(), "pulo": tc.jump_center(), "camera": Vector2(vp.x * 0.62, vp.y * 0.3)}
	for name: String in spots:
		main.say(STORY_KEY)
		await _wait_until(func() -> bool: return main.speech_locked, 3.0)
		await _touch(main, spots[name])
		r.check(main.speech_locked, "G29 r2 toque: tocar no %s durante a fala travada nao pula a fala" % name)
		main.hud.clear_speech()
		await _wait_until(func() -> bool: return not main.speech_locked, 3.0)
		for a: StringName in [&"jump", &"move_up"]:
			Input.action_release(a)
		await r.frames(5)
		main._said_at.clear()
	# legenda e botao agir pulam
	main.say(STORY_KEY)
	await _wait_until(func() -> bool: return main.speech_locked, 3.0)
	await r.frames(30)   # a caixa da legenda termina de entrar (pop_in)
	var sub := main.hud.subtitle_rect()
	r.check(sub.has_area() and tc.skips_speech_at(sub.get_center()), "G29 r2 toque: a caixa da legenda aceita o toque de pular")
	await _touch(main, sub.get_center())
	r.check(not main.speech_locked, "G29 r2 toque: tocar na legenda pula a fala")
	main._said_at.clear()
	main.say(STORY_KEY)
	await _wait_until(func() -> bool: return main.speech_locked, 3.0)
	await _touch(main, tc.act_center())
	r.check(not main.speech_locked, "G29 r2 toque: o botao agir pula a fala")
	await _free(main)


# ---------- r2: aloft desliga quando a escalada aborta ou o heroi cai ----------

func _aloft_cleared() -> void:
	var main := await _new_main(&"M5")
	var land := main.land
	var pico := _hero(main, &"climber")
	var base: Vector3 = main.ground_near(land.points[&"CratesBase"] as Vector3)
	pico.teleport(base + Vector3(0, 0.05, 0))
	await r.frames(3)
	await _act(main, &"climber", &"crates_climb", 20.0)
	r.check(pico.aloft, "G29 r2: o Pico no telhado esta no alto")
	# descida abortada perto do chao (a missao e desmontada no meio): nao fica "no alto"
	land.call("_act_climb", pico, [land._mk(&"M5_Awning"), land._mk(&"M5_Crates"), base])
	await _wait_until(func() -> bool: return pico.global_position.y - base.y < 0.45, 20.0)
	var mid := int(land.get("_acts")) > 0
	land.call("clear")
	await r.frames(3)
	r.check(mid and not pico.aloft, "G29 r2: descida abortada perto do chao desliga aloft (acao ainda em curso: %s)" % mid)
	# reagrupar volta: seguidor longe vem para perto do lider no chao
	main.set_followers_enabled(true)
	var leme := main.actors[&"pilot"] as MemberActor
	leme.teleport(main.ground_near(base + Vector3(14.0, 0.0, 0.0)) + Vector3(0, 0.05, 0))
	leme.gave_up = true
	await _wait_until(func() -> bool: return leme.global_position.distance_to(pico.global_position) < 8.0, 6.0)
	var near := leme.global_position.distance_to(pico.global_position)
	r.check(near < 8.0, "G29 r2: com o Pico no chao o reagrupar volta a trazer a Leme (%.1f m)" % near)
	main.set_followers_enabled(false)
	await _free(main)
	# queda da beirada: no telhado, passa da borda e cai; no chao, aloft desliga sozinho
	main = await _new_main(&"M5")
	land = main.land
	pico = _hero(main, &"climber")
	base = main.ground_near(land.points[&"CratesBase"] as Vector3)
	pico.teleport(base + Vector3(0, 0.05, 0))
	await r.frames(3)
	await _act(main, &"climber", &"crates_climb", 20.0)
	var was := pico.aloft
	# empurra para fora do telhado pelo lado da rua (sem teleporte, que ja desligaria)
	var out := base - pico.global_position
	out.y = 0.0
	pico.global_position += out.normalized() * (out.length() + 1.5)
	await _wait_until(func() -> bool: return pico.is_on_floor() and pico.global_position.y - base.y < 0.4, 4.0)
	await r.frames(3)
	r.check(was and not pico.aloft, "G29 r2: caiu da beirada e chegou ao chao: aloft desliga (%.2f m acima da base)" % (pico.global_position.y - base.y))
	await _free(main)
