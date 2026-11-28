class_name Ep01V3Main
extends Node3D
## Episodio 01 v3 (RB-R1 E1/E4): o Ep01 jogavel na vila v2.1 (game/worlds/village_v3/village_world.tscn), com os herois
## v2, a camera baixa da vitrine e o barco v2 atracado no M6. O fluxo antigo (porto, rio, ilha, volta) segue em
## episodes/ep01/ep01_main.tscn, fora do fluxo do jogo (cenas e testes guardados).
##
## Missoes M0-M8 em ep01_v3_missions.json no formato de game/systems/mission (Mission). M1-M4 (E4, Ep01V3Land) e M5-M8
## (E5, Ep01V3Late, que estende a Land) sao reais: montam os pontos de acao e informam `notify_mission`. M0 segue
## "chegar ao marcador" (cena de chegada).
## Aqui ficam: acao contextual (`interact`), troca de heroi contextual (cartao + pose de equipe), ajuda em 3 degraus
## (MissionHelp: gesto, Farol 7 no radio, seta), emblemas por missao, objetivo por icone do passo, salvamento em user://
## e o trio que acompanha o heroi em controle.

signal mission_started(mission_id: StringName)
signal mission_completed(mission_id: StringName)
signal episode_completed

const WORLD_SCENE := "res://worlds/village_v3/village_world.tscn"
const MISSIONS_PATH := "res://episodes/ep01/v3/ep01_v3_missions.json"
const MENU_SCENE := "res://ui/main_menu.tscn"
const EPISODE_ID := &"ep01"
const HEROES: Array[StringName] = [&"tracker", &"climber", &"pilot"]
## Trio no M0: Rastro no marcador; Pico e Leme ao lado dele (o mundo tem um marcador so para o M0).
const TRIO_OFFSETS := {&"tracker": Vector3.ZERO, &"climber": Vector3(1.1, 0, 0.5), &"pilot": Vector3(-1.1, 0, 0.5)}
## Distancia vertical maxima para contar "chegou" (andares diferentes nao contam).
const REACH_DY := 1.5
const PORTRAIT_FILES := {&"tracker": "rastro", &"climber": "pico", &"pilot": "leme"}
const TEAM_POSE_SECONDS := 1.2
const TEAM_POSE_ANIMS: Array[StringName] = [&"team_pose", &"celebrate", &"wave"]
const GESTURE_ANIMS: Array[StringName] = [&"point", &"wave"]
## F2 (P6): degraus da ajuda (s parado) no 1o passo de cada missao e nos demais.
static var HELP_TIMES_FIRST := PackedFloat32Array([5.0, 12.0, 20.0])
static var HELP_TIMES_NEXT := PackedFloat32Array([8.0, 16.0, 28.0])
## Acerto parcial (D19c): intervalo minimo entre duas falas de acerto (s).
const SUCCESS_COOLDOWN := 6.0
## Passos de pisar em pegadas/penas: cada uma ja brilha; sem fala de acerto a cada pisada.
const QUIET_STEPS: Array[StringName] = [&"trail", &"feathers", &"buoys"]
## Distancia vertical maxima para usar um ponto de acao (o topo do galpao nao serve a quem esta no chao).
const INTERACT_DY := 1.0
## Seguidores (F1): longe demais (preso atras de algo), reaparecem perto do lider fora da vista da camera. Desistido
## (`gave_up`) e fora da vista ha GAVE_UP_HIDDEN s, reaparece tambem mais perto que FOLLOW_FAR.
const FOLLOW_FAR := 9.0
const GAVE_UP_HIDDEN := 2.0
## C2: zonas de subida (pulo livre bloqueado; quem sobe e o Pico pela acao da missao). Marcador -> raio (m) do
## cilindro, cobrindo a estrutura e ~1,5 m de corrida antes da borda (pulo correndo avanca ~1,3 m). Tabela de degraus
## do ticket RB-R1: chafariz M3 (centro -22,8; 3,6, anel r 2,08), galpao M2, caixotes/toldo/telhado M5, farol M7.
const CLIMB_ZONES := {
	&"M3_UpperBasin": 3.9,
	&"M2_ShedStep_1": 2.2, &"M2_ShedStep_2": 2.2, &"M2_ShedTop": 2.6,
	&"M5_Crates": 2.2, &"M5_Awning": 2.4, &"M5_ShedRoof": 3.4,
	&"M7_StairStep": 2.2, &"M7_StairBase": 2.4, &"M7_Landing_1": 3.0, &"M7_Gallery": 3.6,
}

## Teste/dev: missao inicial (vazio = M0, ou a do salvo). Salvamento: o jogo real grava e le em user:// (MissionSave);
## vazio = nao salva nem le (testes). Os bots de demonstracao (--ep01-demo*) comecam do zero e nao gravam.
static var start_mission: StringName = &""
## F1: seguidores ligados (cenas desligam com `set_followers_enabled(false)`); tempo de cada um desistido fora da vista.
var followers_enabled: bool = true
var _hidden_stuck: Dictionary = {}
static var save_path: String = MissionSave.DEFAULT_PATH

var world: VillageWorld
var camera_rig: CameraRig
## Corpos invisiveis fora do desvio (agua, limites, rampas), sem as pecas do G24a2: cenas desviam de tudo.
var _solid_exclude: Array[RID] = []
var _mission_rids: Array[RID] = []
var boat: BoatActor
var hud: Hud
var touch: TouchControls
var audio: AudioDirector
var actors: Dictionary = {}
var controlled_node: Node3D
var active_member: StringName = &"tracker"
var missions: Array[Mission] = []
## Dados extras do JSON por id (radius, camera_yaw, icon).
var mission_data: Dictionary = {}
var current: Mission
var complete: bool = false
var land: Ep01V3Late
## F2: olhar dirigido, anel de alvo, rastros entre missoes e falas que apontam (Ep01V3Guide).
var guide: Ep01V3Guide
var help: MissionHelp
var posing: bool = false
var emblems_found: int = 0
var emblems_total: int = 0
var arrow: Node3D
var _save: String = ""
var _pending_switch: StringName = &""
var _current_target: Ep01Interactable
var _clock: float = 0.0


func _ready() -> void:
	name = "Ep01V3Main"
	MouseLock.reset()  # G5: nada de bloqueio/captura herdado de outra cena
	world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	world.name = "World"
	add_child(world)
	_solid_ground_props()
	for m: StringName in HEROES:
		var a := MemberActor.new()
		a.setup(m)
		world.add_child(a)
		a.footstep.connect(_on_footstep)
		actors[m] = a
	_place_trio()
	_build_climb_zones()
	boat = BoatActor.new()
	world.add_child(boat)
	var berth := world.marker(&"M6_BoatStart")
	boat.place(berth.global_position, berth.global_rotation.y)
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	camera_rig.set_low_view(0.0)
	camera_rig.recenter_enabled = true   # G31
	_setup_camera_avoidance()
	Options.apply_all()
	camera_rig.reduced_motion = Options.reduced_motion()
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	for member: StringName in PORTRAIT_FILES:
		var path := "res://ui/portraits/%s_neutra.png" % PORTRAIT_FILES[member]
		if ResourceLoader.exists(path):
			hud.set_portrait_texture(member, load(path) as Texture2D)
	hud.pause_requested.connect(_pause)
	hud.resume_requested.connect(_resume)
	hud.menu_requested.connect(_on_menu)
	hud.replay_requested.connect(_on_replay)
	# RB-M1: controle por toque (so aparece depois do primeiro toque; some com teclado/controle ou painel aberto).
	touch = TouchControls.new()
	touch.setup(self)
	add_child(touch)
	audio = AudioDirector.new()
	audio.name = "AudioDirector"
	add_child(audio)
	audio.bind_episode_music(self)
	audio.ambience_hold = true
	audio.set_ambience_zone(&"dock")
	_start_ambience_when_released()
	_setup_speech()
	hud.handoff_confirmed.connect(_on_handoff_confirmed)
	land = Ep01V3Late.new()
	add_child(land)
	land.setup(self)
	land.hop_aborted.connect(func() -> void: say(Ep01V3Dialogue.pick("oops.climber")))
	guide = Ep01V3Guide.new()
	add_child(guide)
	guide.setup(self)
	Ep01V3Dialogue.randomize_picks()
	_build_arrow()
	help = MissionHelp.new()
	help.reduced_motion = Options.reduced_motion()
	help.gesture_hint.connect(_on_gesture_hint)
	help.radio_hint.connect(_on_radio_hint)
	help.pointer_hint.connect(_on_pointer_hint)
	# D19c: no ultimo degrau o Farol 7 se oferece (variante do grupo, sem repetir a ultima).
	help.pointer_hint.connect(func(_t: StringName, _m: bool) -> void: say(Ep01V3Dialogue.pick("help.radio.invite")))
	help.cleared.connect(_hide_arrow)
	_load_missions()
	set_controlled(actors[active_member])
	camera_rig.follow(controlled_node, true)
	var demo := _has_flag("--ep01-demo") or _has_flag("--ep01-demo-human")
	_save = "" if demo else save_path
	var first := start_mission
	if _user_arg("--ep01v3-mission") != "":
		first = StringName(_user_arg("--ep01v3-mission"))
	if _save != "":
		var resumed := MissionSave.load_into(_save, EPISODE_ID, missions)
		if resumed != &"" and first == &"":
			first = resumed
	emblems_found = 0
	for m in missions:
		emblems_found += m.found_emblems.size()
	hud.set_collectibles(emblems_found, emblems_total, false)
	if first != &"" and first != &"M0":
		_place_trio_at(land.start_position(first))
		_settle_trio.call_deferred()
	_cutscene_setup()  # D21
	_start_mission(_index_of(first) if first != &"" else 0)
	_apply_dev_args()
	if demo:
		var bot := Ep01V3Bot.new()
		bot.main = self
		bot.finished.connect(func(ok: bool) -> void: get_tree().quit(0 if ok else 1))
		add_child(bot)


## G31b: as boias de enfeite no chao (perto do inicio do M1, no cais e na prateleira) nao tinham colisao: seguidor e
## heroi passavam por dentro delas (G24d: Leme/Pico x float_buoy no M1). Ganham um cilindro na colisao de pecas
## (Collision/Props, camada 1; a camera ja ignora esse corpo). As boias na agua ficam sem (o barco do M6 passa).
const SOLID_PROPS := {"float_buoy": [0.21, 0.46]}


func _solid_ground_props() -> void:
	var body := world.get_node_or_null("Collision/Props") as CollisionObject3D
	var kit: Dictionary = world.layout.get("kit", {}) if world.layout is Dictionary else {}
	if body == null:
		return
	for kind: String in SOLID_PROPS:
		var rows: Array = kit.get(kind, [])
		for i in rows.size():
			var row: Array = rows[i]
			var at := Vector3(float(row[0]), float(row[1]), float(row[2]))
			if at.y < -0.1:
				continue   # na agua
			var k := float(row[4])
			var cyl := CylinderShape3D.new()
			cyl.radius = float(SOLID_PROPS[kind][0]) * k
			cyl.height = float(SOLID_PROPS[kind][1]) * k
			var cs := CollisionShape3D.new()
			cs.name = "%s_%d" % [kind, i]
			cs.shape = cyl
			body.add_child(cs)
			cs.global_position = at + Vector3(0, cyl.height * 0.5, 0)


## Camera desvia de paredes, telhados e troncos (camada 1) e das copas das arvores; paredes invisiveis nao contam.
func _setup_camera_avoidance() -> void:
	camera_rig.orbit_enabled = true
	camera_rig.collision_mask = 1
	for path: String in ["Collision/WaterLimits", "Collision/MapBounds", "Collision/AccessRamps"]:
		var b := world.get_node_or_null(path) as CollisionObject3D
		if b != null:
			camera_rig.exclude.append(b.get_rid())
	camera_rig.occluders = tree_canopies()
	_solid_exclude = camera_rig.exclude.duplicate()
	# G24a2 v2: pecas (kit e toldo/banca do galpao) saem do desvio da camera e ficam pontilhadas quando tapam o heroi;
	# a estrutura continua na mola de braco (G6). Variantes aquecidas na frente da camera, na carga.
	camera_rig.exclude.append_array(CameraOcclusion.piece_bodies(world))
	camera_rig.avoid_canopies = false
	camera_rig.occlusion = CameraOcclusion.new(world)
	camera_rig.occlusion.warm_up(camera_rig.camera)


## G24a2 v2: tudo volta ao normal antes de `land.build` (a instancia CART_KIT_INDEX do kit nao pode reaparecer ao lado
## do carrinho dirigivel), ao entrar em cena e ao trocar de heroi.
func _occlusion_reset() -> void:
	if camera_rig != null and camera_rig.occlusion != null:
		camera_rig.occlusion.restore_all()


## G24a2 v2: pecas de missao (carrinho do M4, banco do varal do G19) pontilham como as do kit e saem do desvio
## da camera. Refeito a cada `land.build` (as pecas sao recriadas por missao).
func _link_mission_pieces() -> void:
	if camera_rig == null or camera_rig.occlusion == null:
		return
	for rid in _mission_rids:
		camera_rig.exclude.erase(rid)
	_mission_rids.clear()
	var nodes: Array = []
	# Carrinho so enquanto a missao dele esta montada (land.build libera o velho; is_inside_tree descarta o liberado).
	if is_instance_valid(land.cart) and land.cart.is_inside_tree():
		nodes.append(land.cart)
	for b in get_tree().get_nodes_in_group(&"g19_bench"):
		var body := b as CollisionObject3D
		if body != null and body.get_parent() is Node3D:
			nodes.append(body.get_parent() as Node3D)
			_mission_rids.append(body.get_rid())
	camera_rig.exclude.append_array(_mission_rids)
	camera_rig.occlusion.set_dynamic(nodes)


## Copas das arvores do kit como esferas (centro, raio), da caixa da malha de cada tipo e do layout do mundo.
func tree_canopies() -> Array[Vector4]:
	var out: Array[Vector4] = []
	var kit: Dictionary = world.layout.get("kit", {})
	for kind: String in kit:
		if not kind.begins_with("tree_"):
			continue
		var mmi := world.get_node_or_null("Kit/" + kind) as MultiMeshInstance3D
		var box := AABB(Vector3(-1.2, 0, -1.2), Vector3(2.4, 4.0, 2.4))
		if mmi != null and mmi.multimesh != null and mmi.multimesh.mesh != null:
			box = mmi.multimesh.mesh.get_aabb()
		for row: Variant in kit[kind]:
			var r: Array = row
			var s := float(r[4])
			var radius := maxf(box.size.x, box.size.z) * 0.5 * s * 0.85
			var cy := float(r[1]) + (box.position.y + box.size.y * 0.68) * s
			out.append(Vector4(float(r[0]), cy, float(r[2]), radius))
	return out


## Dev/captura: --ep01v3-at=<marcador> poe o trio junto do marcador; --ep01v3-yaw=<graus> gira a camera baixa;
## --ep01v3-mission=<id> comeca na missao; --ep01v3-help=<1..3> forca o degrau de ajuda; --ep01v3-step=<n> pula passos.
func _apply_dev_args() -> void:
	var at := _user_arg("--ep01v3-at")
	if at != "" and world.marker(StringName(at)) != null:
		var p := world.marker(StringName(at)).global_position
		for m: StringName in HEROES:
			(actors[m] as MemberActor).teleport(p + (TRIO_OFFSETS[m] as Vector3) + Vector3(0, 0.05, 0))
	# --ep01v3-step=<n>: pula os n primeiros passos da missao (captura do inicio de um passo do meio).
	var sk := int(_user_arg("--ep01v3-step")) if _user_arg("--ep01v3-step") != "" else 0
	for i in sk:
		if current == null or not current.is_active():
			break
		var st := current.current_step()
		current.set_active_hero(StringName(st["hero"]) if st["hero"] != &"" else active_member)
		for c in int(st["count"]):
			current.notify(StringName(st["event"]), current.active_hero)
	if sk > 0:
		var need := current.required_hero() if current != null else &""
		if need != &"" and need != active_member:
			_pending_switch = &""
			active_member = need
			set_controlled(actors[need])
		land.refresh()
	var yaw := _user_arg("--ep01v3-yaw")
	if yaw != "":
		camera_rig.set_low_view(deg_to_rad(float(yaw)))
		for m: StringName in HEROES:
			var a := actors[m] as MemberActor
			a.face_now(a.global_position + Basis(Vector3.UP, camera_rig.yaw) * Vector3(0, 0, 3))
	camera_rig.follow(controlled_node, true)
	var hl := _user_arg("--ep01v3-help")
	if hl != "":
		for i in clampi(int(hl), 0, 3):
			help_now()


func _user_arg(flag: String) -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with(flag + "="):
			return arg.trim_prefix(flag + "=")
	return ""


func _has_flag(flag: String) -> bool:
	# M1-P2: rb_override.json com bot=true liga o jogador automatico como a demo (medicao sem ninguem jogando).
	if flag == "--ep01-demo" and QualityService.dev_bot:
		return true
	return OS.get_cmdline_user_args().has(flag) or OS.get_cmdline_args().has(flag)


func _place_trio() -> void:
	var start := world.marker(&"M0_RastroStart")
	for m: StringName in HEROES:
		var a := actors[m] as MemberActor
		a.teleport(start.global_position + (TRIO_OFFSETS[m] as Vector3) + Vector3(0, 0.05, 0))
		a.face_now(world.marker(&"M0_BoatDocked").global_position)


## Retomada: trio junto no ponto onde a missao anterior terminou.
func _place_trio_at(p: Vector3) -> void:
	if p == Vector3.INF:
		return
	for m: StringName in HEROES:
		# F2: cada um no chao do mesmo nivel (antes a Leme da festa caia na borda do chafariz e o bot ficava sem caminho).
		var to := p + (TRIO_OFFSETS[m] as Vector3)
		var g := ground_near(to, p.y + 0.4) if is_inside_tree() else Vector3.INF
		(actors[m] as MemberActor).teleport((g if g != Vector3.INF else to) + Vector3(0, 0.05, 0))


## Retomada (F2): depois do 1o quadro de fisica, quem nao tem chao embaixo (vao, dentro de casa) vai para o chao livre
## mais perto do lider. Antes o M5 retomado caia num vao e a camera seguia o trio despencando (tela azul).
func _settle_trio() -> void:
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	for m: StringName in HEROES:
		var a := actors[m] as MemberActor
		var p := ground_near(a.global_position)
		if p != Vector3.INF and p.distance_to(a.global_position) > 0.3:
			a.teleport(p + Vector3(0, 0.05, 0))
	camera_rig.follow(controlled_node, true)
	_refocus()


## Onde o heroi chamado aparece ao lado do lider (F2): o lugar de sempre (a direita, um pouco atras na vista) se tiver
## linha livre e folga (`slot_clear`); senao, o primeiro lugar livre em volta. Antes dependia so do rumo da camera e,
## com o olhar dirigido girando a camera, chegava a cair dentro de arbusto ou na borda do chafariz.
func handoff_point(lead: MemberActor, a: MemberActor) -> Vector3:
	var base := Basis(Vector3.UP, camera_rig.yaw) * Vector3(1.0, 0.0, 0.6)
	var from := lead.global_position
	for radius: float in [1.0, 1.6, 2.4]:
		for k in 12:
			var p := from + base.normalized().rotated(Vector3.UP, TAU * k / 12.0) * radius
			var ground := floor_at(p)
			# Chao no mesmo nivel (nada de cair do promontorio ou parar na borda de algo).
			if ground != Vector3.INF and absf(ground.y - from.y) < 0.35 and a.slot_clear(from, ground):
				return ground + Vector3(0, 0.05, 0)
	return from + base + Vector3(0, 0.05, 0)


## Chao (camada 1) logo abaixo de `p` (de 0,6 m acima ate 1,5 m abaixo); INF se nao houver.
func floor_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -1.5, 0), 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF


## Chao andavel (camada 1, acima da agua e ate `max_y`) sob `p` ou, se nao houver, no anel mais perto ate 4 m; INF se
## nada serve.
func ground_near(p: Vector3, max_y: float = INF) -> Vector3:
	var ss := world.get_world_3d().direct_space_state
	for radius: float in [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0]:
		var n := 1 if radius == 0.0 else 12
		for k in n:
			var o := Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * k / n)
			var from := Vector3(p.x, maxf(p.y, 0.0), p.z) + o
			var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.9, 0), from + Vector3(0, -3.0, 0), 1)
			var hit := ss.intersect_ray(q)
			if not hit.is_empty() and float((hit.position as Vector3).y) > -0.25 and float((hit.position as Vector3).y) <= max_y:
				return hit.position
	return Vector3.INF


# ---------- missoes ----------

func _load_missions() -> void:
	missions = Mission.load_list(MISSIONS_PATH)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MISSIONS_PATH))
	for d: Variant in (parsed as Dictionary).get("missions", []):
		var dd := d as Dictionary
		mission_data[StringName(str(dd["id"]))] = dd
	emblems_total = 0
	for m in missions:
		m.completed.connect(_on_mission_completed)
		m.hero_switch_requested.connect(_on_switch_requested)
		m.emblem_found.connect(_on_emblem_found)
		m.step_started.connect(_on_step_started)
		m.step_done.connect(func(i: StringName, n: int, s: StringName) -> void:
			_hide_arrow()
			guide.on_step_done(i, n, s))
		m.progressed.connect(_on_progressed)
		emblems_total += m.emblems.size()


func _index_of(id: StringName) -> int:
	for i in missions.size():
		if missions[i].id == id:
			return i
	return 0


func _start_mission(index: int) -> void:
	if _cutscene_gate(index):  # D21: cenas antes da missao (voltam aqui ao terminar)
		return
	if index >= missions.size():
		_finish_episode()
		return
	current = missions[index]
	_occlusion_reset()
	land.build(current.id)
	_link_mission_pieces()
	var data: Dictionary = mission_data.get(current.id, {})
	hud.set_objective(Loc.t(String(current.title_key)), StringName(str(data.get("icon", "notebook"))))
	help.attach(current)
	current.start(active_member)
	land.refresh()
	if data.has("camera_yaw"):
		camera_rig.set_low_view(deg_to_rad(float(data["camera_yaw"])))
	guide.on_mission_started(current.id)
	for k in Ep01V3Dialogue.start_lines(current.id):
		say(Ep01V3Dialogue.vary(k))
	print("[RB] v3 mission %s" % current.id)
	mission_started.emit(current.id)


## Marcador alvo do passo atual (null fora de missao).
func target_marker() -> Marker3D:
	if current == null or not current.is_active():
		return null
	return world.marker(StringName(current.current_step().get("target", &"")))


## O que avanca a missao agora: ponto de acao da Ep01V3Land (M1-M4) ou o marcador do passo (provisorias).
func help_target() -> Node3D:
	if current == null or not current.is_active():
		return null
	if land.handles(current.id):
		return land.help_target()
	return target_marker()


func target_radius() -> float:
	return float((mission_data.get(current.id, {}) as Dictionary).get("radius", 1.2)) if current != null else 0.0


## O jogo informa acontecimentos da missao atual (ex.: &"piece_freed").
func notify_mission(event: StringName) -> bool:
	if current == null:
		return false
	return current.notify(event, active_member)


func _on_mission_completed(id: StringName) -> void:
	print("[RB] v3 mission_done %s" % id)
	_hide_arrow()
	if controlled_node != null:
		FeedbackFx.sparkle(world, controlled_node.global_position + Vector3(0, 1.0, 0))
	if _save != "":
		MissionSave.save(_save, EPISODE_ID, missions)
	# Comemoracao (D19c): a fala da missao entra no sorteio do grupo do falante; sem fala, um viva do heroi em controle.
	# G9: depois do viva vem a ponte (conversa da equipe que leva a proxima missao), com o controle na mao.
	var done := Ep01V3Dialogue.done_lines(id)
	var cheered := false
	for k in done:
		var group := "cheer.%s" % Ep01V3Dialogue.speaker(k)
		cheered = cheered or k in Ep01V3Dialogue.group_keys(group)
	if not cheered and id != &"M0":
		say(Ep01V3Dialogue.pick("cheer.%s" % active_member))
	for k in done:
		var group := "cheer.%s" % Ep01V3Dialogue.speaker(k)
		say(Ep01V3Dialogue.pick(group, k) if k in Ep01V3Dialogue.group_keys(group) else Ep01V3Dialogue.vary(k))
	guide.on_mission_completed(id)
	mission_completed.emit(id)
	_start_after_hops.call_deferred(_index_of(id) + 1)


## F2: a missao seguinte so monta depois do salto encadeado em curso (antes a montagem cortava a descida do Pico e ele
## ficava no degrau do chafariz; o heroi trazido pela troca caia na borda).
func _start_after_hops(index: int) -> void:
	while land.busy and is_inside_tree():
		await land.busy_changed
	if is_inside_tree():
		_start_mission(index)


func _finish_episode() -> void:
	_occlusion_reset()
	land.build(&"")
	_link_mission_pieces()
	current = null
	complete = true
	world.set_festival(true)
	print("[RB] v3 complete")
	hud.set_complete_emblems(land.emblems_by_hero(missions))
	episode_completed.emit()
	hud.open_complete()


func _physics_process(delta: float) -> void:
	# G31 r2: no passo de fisica, antes dos atores (filhos andam depois do pai), com o corte de camera ja descontado
	_update_move_yaw(delta)
	for m: StringName in actors:
		(actors[m] as MemberActor).move_yaw = move_yaw_latch
	_update_followers()
	if controlled_node == null or current == null:
		return
	if land.handles(current.id):
		# Pontos automaticos (pegadinhas): basta passar por cima.
		if not blocked():
			for k: StringName in land.spots.keys():
				var it := land.spots.get(k) as Ep01Interactable
				if it != null and it.get_meta(&"auto", false) and _usable(it) \
						and it.distance_to(controlled_node.global_position) <= it.radius:
					it.trigger(controlled_node)
		return
	var t := target_marker()
	if t == null:
		return
	var d := t.global_position - controlled_node.global_position
	if absf(d.y) <= REACH_DY and Vector2(d.x, d.z).length() <= target_radius():
		notify_mission(&"marker_reached")


func _process(delta: float) -> void:
	_clock += delta
	_update_prompt()
	if current != null and current.is_active() and not blocked() and not guide.looking:
		help.tick(delta)
	if arrow.visible:
		var t := help_target()
		if t == null:
			_hide_arrow()
		else:
			arrow.global_position = t.global_position + Vector3(0, 2.0 + 0.15 * sin(_clock * 4.0), 0)


# ---------- G31: camera volta para tras do heroi; direcao do controle presa enquanto o comando nao muda ----------

## Guinada usada para traduzir o comando de andar: a da camera menos o que a recentralizacao girou desde que o comando
## comecou ou mudou. Sem isso, segurar "para a camera" com a camera voltando faria o heroi girar junto com ela, sem fim.
## Sem recentralizacao em curso e igual a guinada da camera (o comando continua relativo a camera, como antes).
var move_yaw_latch: float = 0.0
var _stick_last: Vector2 = Vector2.ZERO
var _rc_base: float = 0.0
var _rebasing: bool = false
var _cut_seen: int = -1
const STICK_SAME_DEG := 20.0
## G31 r2: o desconto volta a zero (rebase) com velocidade limitada: sem virada brusca do heroi quando o comando muda.
const REBASE_DEG_S := 720.0


## Guinada do comando de andar agora (calculada na hora em que e lida): um corte de camera (set_view, cena, troca de
## heroi) zera o desconto na hora, para o primeiro comando depois do corte ja sair relativo a camera nova.
func current_move_yaw() -> float:
	if camera_rig.cut_serial != _cut_seen:
		_cut_seen = camera_rig.cut_serial
		_rc_base = camera_rig.recenter_total
		_rebasing = false
	return wrapf(camera_rig.yaw - (camera_rig.recenter_total - _rc_base), -PI, PI)


func _update_move_yaw(delta: float = 0.0) -> void:
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if stick.length() < 0.2:
		_stick_last = Vector2.ZERO
		_rc_base = camera_rig.recenter_total   # parado: nada anda, pode zerar na hora
		_rebasing = false
	elif _stick_last == Vector2.ZERO:
		_stick_last = stick
		_rc_base = camera_rig.recenter_total
		_rebasing = false
	elif rad_to_deg(absf(stick.angle_to(_stick_last))) > STICK_SAME_DEG or camera_rig.manual_recent():
		_stick_last = stick
		_rebasing = true
	if _rebasing:
		_rc_base = move_toward(_rc_base, camera_rig.recenter_total, deg_to_rad(REBASE_DEG_S) * delta)
		_rebasing = absf(_rc_base - camera_rig.recenter_total) > 0.0001
	move_yaw_latch = current_move_yaw()
	camera_rig.recenter_hold = (cutscene != null and cutscene.playing) or posing or guide.looking \
		or (controlled_node is MemberActor and ((controlled_node as MemberActor).scripted \
		or (controlled_node as MemberActor).airborne or (controlled_node as MemberActor).aloft \
		or (controlled_node as MemberActor).hands == &"push"))   # carrinho do M4: a camera fica onde o jogador deixou


# ---------- acao contextual ----------

func blocked() -> bool:
	return hud.handoff_open or hud.pause_open or hud.complete_open or posing or land.busy or controlled_node == null \
		or speech_locked \
		or (cutscene != null and cutscene.playing)


func _usable(it: Ep01Interactable) -> bool:
	if it == null or not is_instance_valid(it) or it.is_queued_for_deletion() or not it.can_use(active_member):
		return false
	return absf(it.global_position.y - controlled_node.global_position.y) <= INTERACT_DY


## Ponto de acao ao alcance do heroi em controle (o mais perto); nunca os automaticos.
func best_interactable() -> Ep01Interactable:
	if controlled_node == null:
		return null
	var best: Ep01Interactable = null
	var best_d := INF
	for k: StringName in land.spots.keys():
		var it := land.spots.get(k) as Ep01Interactable
		if it == null or it.get_meta(&"auto", false) or not _usable(it):
			continue
		var d := it.distance_to(controlled_node.global_position)
		if d <= it.radius and d < best_d:
			best = it
			best_d = d
	return best


func _update_prompt() -> void:
	var target: Ep01Interactable = null if blocked() else best_interactable()
	if target == _current_target and (target == null) == (not hud.prompt_visible()):
		return
	_current_target = target
	if target == null:
		hud.hide_prompt()
	else:
		hud.show_prompt(Loc.t(target.label_key), target.icon)
		FeedbackFx.pulse(world, target.global_position)


func try_interact() -> bool:
	if blocked():
		return false
	guide.skip_look()
	var target := best_interactable()
	if target == null:
		return false
	help.reset()
	FeedbackFx.sparkle(world, target.global_position + Vector3(0, 0.3, 0))
	target.trigger(controlled_node)
	return true


func find_emblem(emblem_id: StringName) -> bool:
	return current != null and current.find_emblem(emblem_id)


func _on_emblem_found(_mission: StringName, emblem_id: StringName, _found: int, _total: int) -> void:
	emblems_found += 1
	print("[RB] v3 emblem %s %d/%d" % [emblem_id, emblems_found, emblems_total])
	hud.set_collectibles(emblems_found, emblems_total)
	audio.play_badge_sting()


## Objetivo por icone: o icone do cartao segue o passo atual (pata, corda, folha, leme...). F2: ajuda mais cedo no 1o
## passo (P6), fala que aponta e olhar dirigido (diferido: as falas de abertura da missao vem antes).
func _on_step_started(mission: StringName, index: int, step: StringName) -> void:
	help.tier_times = HELP_TIMES_FIRST if index == 0 else HELP_TIMES_NEXT
	guide.on_step_started.call_deferred(mission, step)
	var s := current.current_step() if current != null else {}
	var icon: StringName = s.get("icon", &"")
	if icon != &"" and IconView.has_icon(icon):
		hud.set_objective(Loc.t(String(current.title_key)), icon)


var _success_at: float = -INF


## Acerto parcial (D19c): passo de varias partes andou sem terminar (roupa solta, caixote entregue...).
func _on_progressed(_id: StringName) -> void:
	# So o acerto parcial: o progresso que fecha o passo ja tem a fala do acontecimento e a do passo seguinte.
	if current == null or not current.is_active() or current.step_progress == 0 \
			or current.step_progress >= int(current.current_step().get("count", 1)):
		return
	if current.current_step().get("id", &"") in QUIET_STEPS or _clock - _success_at < SUCCESS_COOLDOWN:
		return
	_success_at = _clock
	say(Ep01V3Dialogue.pick("success.%s" % active_member))


## RB-R1 ("as vozes falam repetidamente"): a mesma chave nao entra na fila de novo antes de SAY_REPEAT_S de jogo. Caso
## achado pelo teste: `success.climber` (sorteio do acerto parcial) inclui "sock_high", que o M2 tambem diz ao soltar a
## meia; os dois caiam no mesmo quadro.
const SAY_REPEAT_S := 5.0
## G9: teto da espera pela conversa da ponte antes da cena da missao seguinte.
const BRIDGE_WAIT_S := 12.0
var _said_at: Dictionary = {}


func say(key: String) -> void:
	if not Loc.has_key(key):
		return
	if _said_at.has(key) and _clock - float(_said_at[key]) < SAY_REPEAT_S:
		return
	_said_at[key] = _clock
	var who := Ep01V3Dialogue.speaker_of(key)
	if actors.has(who):
		_said_pos[key] = (actors[who] as MemberActor).global_position
	# G29 (fila): fala de historia substitui os comentarios de heroi ainda na fila (nunca toca depois de um comentario
	# velho); comentarios novos esperam a vez como sempre. A fala de heroi so comeca quando a anterior termina (fila unica).
	if Ep01V3Dialogue.is_story(key):
		speech_dropped += hud.drop_queued(func(k: String) -> bool:
			return Ep01V3Dialogue.line_class(k) == &"aside")
	hud.say(key)


# ---------- G29: fala de historia (trava, heroi parado, camera no rosto) e comentario (indicador) ----------

## Trava ligada (fala de historia de heroi em exibicao, fora de cena).
var speech_locked: bool = false
var speech_speaker: MemberActor = null
## Registro para testes: {key, speaker, story, locked, t0, t1, said_pos, start_pos}.
var speech_log: Array[Dictionary] = []
var speech_dropped: int = 0
var _said_pos: Dictionary = {}
var _aside_badge: Sprite3D
var aside_badge_for: StringName = &""
## Altura do indicador acima do topo da cabeca (m).
const BADGE_ABOVE_HEAD := 0.35


## Diz `key` e espera ela sair inteira (ou ser pulada). Usada dentro das acoes: a acao continua so depois da fala.
func say_and_wait(key: String) -> void:
	say(key)
	while is_inside_tree() and hud.has_pending(key):
		await get_tree().process_frame


## Espera a trava soltar (as acoes nao comecam no meio de uma fala travada).
func speech_clear() -> void:
	while speech_locked and is_inside_tree():
		await get_tree().process_frame


func _story_can_lock(key: String) -> MemberActor:
	if not Ep01V3Dialogue.is_story(key):
		return null
	if cutscene != null and cutscene.playing:
		return null   # a cena tem camera propria
	var a := actors.get(Ep01V3Dialogue.speaker_of(key)) as MemberActor
	if a == null or a.riding_on != null or land.sailing or controlled_node == boat:
		return null
	return a


func _on_line_started(key: String) -> void:
	var who := Ep01V3Dialogue.speaker_of(key)
	var a := _story_can_lock(key)
	var entry := {"key": key, "speaker": who, "story": Ep01V3Dialogue.is_story(key), "locked": a != null,
		"t0": Time.get_ticks_msec(), "t1": -1, "said_pos": _said_pos.get(key, Vector3.INF),
		"start_pos": (actors[who] as MemberActor).global_position if actors.has(who) else Vector3.INF}
	speech_log.append(entry)
	_hide_badge()
	if a != null:
		_speech_lock(a, key)
	else:
		if speech_locked:
			_speech_release()
		if actors.has(who) and Ep01V3Dialogue.line_class(key) == &"aside":
			_show_badge(actors[who] as MemberActor, who)


func _on_line_finished() -> void:
	if not speech_log.is_empty():
		speech_log[-1]["t1"] = Time.get_ticks_msec()
	_hide_badge()
	# fala de historia seguida de outra: a trava continua (a camera troca de rosto sem voltar ao seguir)
	if speech_locked and _story_can_lock(hud.next_key()) == null:
		_speech_release()


func _speech_lock(a: MemberActor, key: String) -> void:
	speech_locked = true
	speech_speaker = a
	if guide.looking:
		guide.end_look(false)   # sem corte: a camera sai do olhar suave para o rosto
	hud.hide_prompt()
	# o heroi em controle e quem fala param; os outros seguem na formacao (param sozinhos perto do lider)
	for m: StringName in actors:
		var o := actors[m] as MemberActor
		if o != a and o != controlled_node:
			continue
		o.speech_hold = true
		if not o.scripted and not o.airborne:
			o.velocity.x = 0.0
			o.velocity.z = 0.0
	var look := Vector3.INF
	var mk := Ep01V3Dialogue.look_at_of(key)
	if mk != &"" and world.marker(mk) != null:
		look = world.marker(mk).global_position
	var cam := camera_rig.camera.global_position
	var dir := Vector3.ZERO
	if look != Vector3.INF:
		dir = look - a.global_position
		dir.y = 0.0
	if a.scripted:
		a.face_now(look if look != Vector3.INF else cam)
	else:
		a.face_point(look if look != Vector3.INF else cam)
	for clip: StringName in Ep01V3Dialogue.gesture_clips(key):
		if a.model != null and a.model.has_animation(clip):
			a.play_action(clip)
			break
	_speech_dir = dir
	camera_rig.focus_on(a, dir, head_height(a))


## G29: depois de um corte de camera do proprio jogo (retomada assenta o trio), a fala travada volta ao rosto.
var _speech_dir: Vector3 = Vector3.ZERO


## Altura do centro do rosto (osso `head` na pose de repouso, mais metade do osso) acima dos pes; sem osso, a do rig.
func head_height(a: MemberActor) -> float:
	var sk: Skeleton3D = a.model.skeleton() if a != null and a.model != null else null
	var i := sk.find_bone("head") if sk != null else -1
	if i < 0:
		return CameraRig.FOCUS_HEAD
	var rest := sk.global_transform * sk.get_bone_global_rest(i)
	return clampf(rest.origin.y - a.global_position.y + 0.08, 0.5, 2.0)


func _refocus() -> void:
	if speech_locked and speech_speaker != null:
		camera_rig.focus_on(speech_speaker, _speech_dir, head_height(speech_speaker))


func _speech_release() -> void:
	speech_locked = false
	speech_speaker = null
	for m: StringName in actors:
		(actors[m] as MemberActor).speech_hold = false
	camera_rig.focus_off()


## Pula a fala travada (o mesmo "agir"); false se nao ha trava.
func skip_story_line() -> bool:
	if not speech_locked:
		return false
	hud.skip_line()
	return true


## Indicador do comentario: retrato do falante numa plaquinha acima da cabeca (mesma imagem da legenda).
func _show_badge(a: MemberActor, who: StringName) -> void:
	if _aside_badge == null:
		_aside_badge = Sprite3D.new()
		_aside_badge.name = "AsideBadge"
		_aside_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_aside_badge.no_depth_test = true
		_aside_badge.fixed_size = false
		_aside_badge.pixel_size = 0.00012
		_aside_badge.render_priority = 10
		_aside_badge.shaded = false
	var tex := hud.speaker_texture(who)
	if tex == null:
		return
	if _aside_badge.get_parent() != a:
		if _aside_badge.get_parent() != null:
			_aside_badge.get_parent().remove_child(_aside_badge)
		a.add_child(_aside_badge)
	_aside_badge.texture = tex
	_aside_badge.pixel_size = BADGE_SIZE / maxf(tex.get_width(), 1.0)
	_badge_disc(hud.speaker_color(who))
	# G29 r2: centro do retrato ~0,35 m acima do topo da cabeca; a cauda do disco aponta o falante
	_aside_badge.position = Vector3(0, head_height(a) + 0.12 + BADGE_ABOVE_HEAD, 0)
	_aside_badge.modulate = Color(1, 1, 1, 1)
	_aside_badge.visible = true
	aside_badge_for = who
	_aside_badge.scale = Vector3.ONE * 0.6
	var tw := _aside_badge.create_tween()
	tw.tween_property(_aside_badge, "scale", Vector3.ONE, 0.2 if Options.reduced_motion() else 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fundo do indicador: disco branco com aro na cor do falante (como o retrato da legenda), atras do retrato.
const BADGE_SIZE := 0.26
var _badge_ring: Sprite3D


func _badge_disc(color: Color) -> void:
	if _badge_ring == null:
		_badge_ring = Sprite3D.new()
		_badge_ring.name = "Ring"
		_badge_ring.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_badge_ring.no_depth_test = true
		_badge_ring.shaded = false
		_badge_ring.render_priority = 9
		_aside_badge.add_child(_badge_ring)
	# disco (n x n) com cauda para baixo apontando o falante (TAIL px)
	var n := 96
	var tail := 26
	var img := Image.create(n, n + tail, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n + tail:
		for x in n:
			var col := Color(0, 0, 0, 0)
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / (n * 0.5)
			if d <= 1.0:
				col = color if d > 0.86 else Color(1, 1, 1, 0.95)
			elif y >= n * 0.8:
				# cauda: triangulo na cor do aro, do pe do disco ate a ponta
				var half := (1.0 - float(y - n * 0.8) / float(n * 0.2 + tail)) * n * 0.18
				if absf(x + 0.5 - n * 0.5) <= half:
					col = color
			img.set_pixel(x, y, col)
	_badge_ring.texture = ImageTexture.create_from_image(img)
	_badge_ring.pixel_size = BADGE_SIZE * 1.12 / n
	_badge_ring.offset = Vector2(0, -tail * 0.5)


func _hide_badge() -> void:
	aside_badge_for = &""
	if _aside_badge != null:
		_aside_badge.visible = false


# ---------- troca de heroi contextual ----------

func _on_switch_requested(_mission: StringName, hero: StringName, _icon: StringName) -> void:
	if hero == active_member or not actors.has(hero):
		return
	_pending_switch = hero
	_open_switch.call_deferred()


func _open_switch() -> void:
	# F2: o cartao espera o fim do salto encadeado (antes abria no meio e o novo heroi era trazido para o degrau).
	while land.busy and is_inside_tree():
		await land.busy_changed
	if _pending_switch == &"" or hud.handoff_open:
		return
	var hero := _pending_switch
	var text := Loc.t("ui.swap.look", {"name": Loc.member_name(active_member), "other": Loc.member_name(hero)}) + "\n" \
		+ Loc.t("ui.swap.confirm", {"name": Loc.member_name(hero), "skill": Loc.member_skill(hero)})
	hud.hide_prompt()
	_current_target = null
	(actors[active_member] as MemberActor).face_point((actors[hero] as MemberActor).global_position)
	hud.open_handoff(text, hero)
	print("[RB] v3 handoff_open %s" % hero)


func _on_handoff_confirmed() -> void:
	var hero := _pending_switch
	_pending_switch = &""
	if hero == &"":
		return
	var a := actors[hero] as MemberActor
	var lead := controlled_node as MemberActor
	# G29: com o lider no alto (escalou), o novo heroi fica no chao onde esta (nada de aparecer no telhado)
	if lead != null and a.global_position.distance_to(lead.global_position) > 4.0 and lead.is_on_floor() and not lead.aloft:
		a.teleport(handoff_point(lead, a))
	posing = true
	active_member = hero
	set_controlled(a)
	for anim: StringName in TEAM_POSE_ANIMS:
		if a.model != null and a.model.has_animation(anim):
			a.play_action(anim)
			break
	FeedbackFx.sparkle(world, a.global_position + Vector3(0, 1.0, 0))
	audio.play_hero_switch_sting()
	if current != null:
		say(Ep01V3Dialogue.pick("switch.to_%s" % hero, Ep01V3Dialogue.switch_line(current.id, hero)))
	print("[RB] v3 control %s" % hero)
	await get_tree().create_timer(TEAM_POSE_SECONDS).timeout
	if not is_inside_tree():
		return
	posing = false
	if current != null:
		current.set_active_hero(hero)
	land.refresh()
	guide.request_look()


func _update_followers() -> void:
	var lead := controlled_node as MemberActor
	var dt := get_physics_process_delta_time()
	for m: StringName in actors:
		var a := actors[m] as MemberActor
		# F1: o ator e o dono unico do proprio movimento de seguidor (formacao, parada, desistencia); aqui so liga o modo
		# e decide o teleporte. Embarcados (M6) nao seguem nem sao seguidos: o barco leva quem esta nele.
		a.follow_on = followers_enabled and lead != null and a != lead and lead.riding_on == null
		# G19: quem esta numa acao (escalada, gesto) nao segue nem e seguido por teleporte ate ela acabar
		if not a.follow_on or a.airborne or a.scripted or a.riding_on != null:
			_hidden_stuck[m] = 0.0
			continue
		var d := lead.global_position - a.global_position
		d.y = 0.0
		var hidden_for := 0.0
		if a.gave_up and not in_camera_view(a.global_position):
			hidden_for = float(_hidden_stuck.get(m, 0.0)) + dt
		_hidden_stuck[m] = hidden_for
		var far := d.length() > FOLLOW_FAR
		# G29: o lider escalou (telhado, toldo, galpao, farol): o seguidor espera no chao, nunca vai la para cima
		if (far or hidden_for >= GAVE_UP_HIDDEN) and lead.is_on_floor() and not lead.airborne and not lead.scripted \
				and not lead.aloft:
			var to: Variant = follower_teleport_point(lead, a, m)
			if to != null:
				a.teleport(to as Vector3)
				_hidden_stuck[m] = 0.0


## Contrato para cenas (cutscenes): false desliga o modo seguidor e o teleporte dos seguidores ate voltar a true.
func set_followers_enabled(on: bool) -> void:
	followers_enabled = on
	for m: StringName in actors:
		var a := actors[m] as MemberActor
		if not on:
			a.follow_on = false
			a.velocity = Vector3.ZERO
		_hidden_stuck[m] = 0.0


## F1: algum ponto do corpo (pes, peito, cabeca, com a largura da capsula) dentro do enquadramento da camera?
func in_camera_view(feet: Vector3) -> bool:
	var cam := camera_rig.camera if camera_rig != null else null
	if cam == null or not cam.is_inside_tree():
		return false
	var right := cam.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() * (MemberActor.CAPSULE_RADIUS + 0.15)
	for h: float in [0.05, 0.75, 1.5]:
		for off: Vector3 in [Vector3.ZERO, right, -right]:
			if cam.is_position_in_frustum(feet + off + Vector3(0, h, 0)):
				return true
	return false


## G9: fim da conversa da ponte (antes da cena seguinte). Durante a conversa o jogador anda livre e o teleporte de
## seguidor pode deixar alguem num telhado ou no galpao (ex.: a Leme no telhado do M5, que o M6 nao alcanca); quem nao
## esta no nivel do lider volta para o chao ao lado dele.
func _regroup_followers() -> void:
	var lead := controlled_node as MemberActor
	if lead == null or lead.riding_on != null or not lead.is_on_floor() or lead.aloft:
		return
	for m: StringName in actors:
		var a := actors[m] as MemberActor
		if a == lead or a.riding_on != null or absf(a.global_position.y - lead.global_position.y) <= 0.6:
			continue
		var to: Variant = follower_teleport_point(lead, a, m)
		a.teleport(to as Vector3 if to != null else lead.global_position + (TRIO_OFFSETS[m] as Vector3) + Vector3(0, 0.05, 0))
		print("[RB] v3 ponte: %s volta ao chao junto de %s" % [m, active_member])


## Destino do teleporte de um seguidor (F1): em aneis em volta do lider, so pontos FORA do frustum da camera, com chao
## livre e linha reta ate o lider sem parede (`slot_clear`); prefere o mais perto e o lado do seguidor. null: nenhum
## lugar fora da vista serve, e o seguidor espera (nunca aparece na frente do jogador).
func follower_teleport_point(lead: MemberActor, a: MemberActor, m: StringName) -> Variant:
	var cam_basis := Basis(Vector3.UP, camera_rig.yaw)
	var side := signf((TRIO_OFFSETS[m] as Vector3).x)
	for radius: float in [1.6, 2.4, 3.4, 4.6, 6.0]:
		for k: int in 16:
			# Comeca atras do lider na vista (-Z da camera) e abre para o lado do seguidor, alternando.
			var step := (k + 1) / 2
			var ang := PI + side * (1.0 if k % 2 == 1 else -1.0) * step * TAU / 16.0
			var p := lead.global_position + cam_basis * (Vector3(0, 0, radius).rotated(Vector3.UP, ang))
			if in_camera_view(p):
				continue
			if a.slot_clear(lead.global_position, p):
				return p + Vector3(0, 0.05, 0)
	return null


## Zonas de subida (camada MemberActor.CLIMB_ZONE_LAYER): Area3D com cilindro em volta das estruturas das missoes.
func _build_climb_zones() -> void:
	var root := Node3D.new()
	root.name = "ClimbZones"
	world.add_child(root)
	for mk: StringName in CLIMB_ZONES:
		var marker := world.marker(mk)
		if marker == null:
			continue
		var area := Area3D.new()
		area.name = "Zone_" + String(mk)
		area.collision_layer = MemberActor.CLIMB_ZONE_LAYER
		area.collision_mask = 0
		area.monitoring = false
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = float(CLIMB_ZONES[mk])
		cyl.height = 12.0
		shape.shape = cyl
		area.add_child(shape)
		root.add_child(area)
		area.global_position = Vector3(marker.global_position.x, marker.global_position.y, marker.global_position.z)


# ---------- ajuda em 3 degraus ----------

func _build_arrow() -> void:
	arrow = Ep01V3Pieces.help_arrow(self)
	arrow.visible = false


func _hide_arrow() -> void:
	if arrow != null:
		arrow.visible = false


func _on_gesture_hint(_target: StringName, _key: StringName) -> void:
	var t := help_target()
	var a := controlled_node as MemberActor
	if t == null or a == null:
		return
	print("[RB] v3 help gesture")
	a.face_point(t.global_position)
	for anim: StringName in GESTURE_ANIMS:
		if a.model != null and a.model.has_animation(anim):
			a.play_action(anim)
			break
	FeedbackFx.pulse(world, t.global_position)


## Dica do radio (D19c): variante do grupo do passo, sem repetir a ultima (a 1a vez, a dica da ficha da missao).
func _on_radio_hint(key: StringName) -> void:
	var k := String(key)
	if current != null:
		var group := "hint.radio.%s.%s" % [current.id, current.current_step().get("id", &"")]
		if Ep01V3Dialogue.has_group(group):
			# 1a vez: a dica da ficha da missao; depois, variantes do grupo sem repetir a ultima.
			k = Ep01V3Dialogue.pick(group, "" if Ep01V3Dialogue.said(group) else k)
	print("[RB] v3 help radio %s" % k)
	if k != "" and Loc.has_key(k):
		hud.clear_speech(true)
		hud.say(k, {}, true)


func _on_pointer_hint(_target: StringName, move_camera: bool) -> void:
	var t := help_target()
	if t == null or controlled_node == null:
		return
	print("[RB] v3 help arrow")
	arrow.visible = true
	arrow.global_position = t.global_position + Vector3(0, 2.0, 0)
	if move_camera and not land.sailing:
		var d := t.global_position - controlled_node.global_position
		d.y = 0.0
		if d.length() > 0.5:
			camera_rig.set_low_view(atan2(d.x, d.z) + PI)


## Mostra o alvo ja (seta), sem esperar o tempo: entrega errada no mercado.
func flash_help_target() -> void:
	_on_pointer_hint(&"", false)


## Botao de ajuda (`help`): pula para o proximo degrau.
func help_now() -> void:
	if current == null or not current.is_active():
		return
	var next := mini(help.tier, 2)
	help.idle_time = maxf(help.idle_time, help.tier_times[next])
	help.tick(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"help"):
		get_viewport().set_input_as_handled()
		if not blocked():
			help_now()
	elif event.is_action_pressed(&"interact"):
		# G29: na fala travada o "agir" pula a fala e devolve o controle
		if skip_story_line():
			get_viewport().set_input_as_handled()
			return
		# G19: durante uma acao (pegar, pendurar, escalar) o mesmo "agir" acelera o resto dela.
		if land.busy and land.skip_action():
			get_viewport().set_input_as_handled()
			return
		# G7: com acao ao alcance o mesmo E age (try_interact ja encerra o olhar); sem acao, o E so encerra o olhar.
		if try_interact() or guide.skip_look():
			get_viewport().set_input_as_handled()


## G17: o som da vila so entra quando a tela de carregamento sai.
func _start_ambience_when_released() -> void:
	await SceneLoaderService.wait_released(self)
	if is_inside_tree():
		audio.ambience_hold = false
		audio.start_ambience()


func _setup_speech() -> void:
	# E6: icones da legenda e take ja existente pela ficha ep01_v3_dialogue.json (balbucio do mesmo personagem);
	# chave sem take na ficha tenta a propria chave (radio/balbucio que ja existem) e senao fica so com a legenda.
	hud.emotes_hook = func(key: String) -> Array[StringName]: return Ep01V3Dialogue.emotes(key)
	hud.voice_hook = func(key: String) -> float:
		var id := Ep01V3Dialogue.take(key)
		return float(audio.play_line(id if id != "" else key).get("duration", 0.0))
	hud.voice_stop_hook = func() -> void:
		audio.stop_voice()
	hud.line_started.connect(_on_line_started)
	hud.line_finished.connect(_on_line_finished)


# ---------- controle ----------

func set_controlled(node: Node3D) -> void:
	if node != controlled_node:
		_occlusion_reset()  # G24a2: troca de heroi nao herda pecas pontilhadas do outro
	controlled_node = node
	for m: StringName in actors:
		(actors[m] as MemberActor).controlled = (actors[m] == node)
	boat.controlled = (node == boat)
	hud.set_member(active_member if node != null else &"")
	if node != null:
		camera_rig.follow(node)
	if land != null and node is MemberActor:
		land.hero_changed(node)   # G19b (C): o heroi antigo pousa no chao o que tinha na mao (M2/M4)


## Piso sob o heroi para o som do passo (PROVISORIO): madeira no cais, pedra no resto da vila.
static func surface_at(pos: Vector3) -> StringName:
	if absf(pos.x) <= 9.0 and pos.z >= -4.0 and pos.z <= 0.6:
		return &"wood"
	return &"stone"


func _on_footstep(speed: float, pos: Vector3) -> void:
	if audio != null:
		audio.play_footstep(speed, surface_at(pos), pos)


## G5: sair da arvore (inclusive no meio de uma cutscene) nao deixa bloqueio nem captura para a cena seguinte.
func _exit_tree() -> void:
	MouseLock.unblock(&"cutscene")
	MouseLock.reset()


func _pause() -> void:
	get_tree().paused = true
	hud.open_pause()


func _resume() -> void:
	get_tree().paused = false
	hud.close_pause()


func _on_replay() -> void:
	get_tree().paused = false
	SceneLoaderService.go(scene_file_path)


func _on_menu() -> void:
	get_tree().paused = false
	SceneLoaderService.go(MENU_SCENE)


# ---------- D21: cutscenes (RB-R1; player em episodes/ep01/v3/cutscene/) ----------
# Abertura do episodio e intro de cada missao antes de `_start_mission`; transicoes por fim de passo ("M6.board.done")
# e por fim de missao ("M7.done", "M8.done"). Durante a cena: seguidores desligados, ninguem em controle, camera da cena;
# ao sair, a camera do jogo olha para o `exit_look` e o controle volta. --ep01-cutscenes=off|skip (dev/medicao).

var cutscene: Ep01V3Cutscene
var _cs_gate_index: int = -1
## Ponto do ultimo exit_look ainda nao "gasto" pelo olhar dirigido (INF = nenhum).
var _cs_exit: Vector3 = Vector3.INF
## Olhares dirigidos cancelados porque a cena acabou de mostrar o mesmo alvo (testes).
var cutscene_looks_skipped: int = 0


func _cutscene_setup() -> void:
	match _user_arg("--ep01-cutscenes"):
		"off":
			Ep01V3Cutscene.enabled = false
		"skip":
			Ep01V3Cutscene.auto_skip = true
	if _has_flag("--ep01-demo") or _has_flag("--ep01-demo-human"):
		Ep01V3Cutscene.seen_path = ""
	cutscene = Ep01V3Cutscene.new()
	cutscene.reduced_motion = Options.reduced_motion()
	add_child(cutscene)
	cutscene.setup(world, hud, {&"tracker": actors[&"tracker"], &"climber": actors[&"climber"],
		&"pilot": actors[&"pilot"], &"captain": land.captain, &"pup": land.pup})
	cutscene.on_step = _cutscene_hold_input
	cutscene.exclude = _solid_exclude.duplicate()  # cenas: desvio de tudo, como antes do G24a2
	cutscene.occluders = camera_rig.occluders
	for m in missions:
		m.step_done.connect(func(mid: StringName, _n: int, step: StringName) -> void:
			var sid := Ep01V3Cutscene.scene_for("%s.%s.done" % [mid, step])
			if sid != &"":
				play_cutscene(sid, false))


## true: ha cena(s) antes da missao `index`; `_start_mission(index)` e chamada de novo ao terminar.
func _cutscene_gate(index: int) -> bool:
	if cutscene == null or not Ep01V3Cutscene.enabled or index == _cs_gate_index:
		return false
	var queue: Array[StringName] = []
	var whens: Array[String] = []
	if index == 0:
		whens.append("episode_start")
	elif index - 1 < missions.size():
		whens.append("%s.done" % missions[index - 1].id)
	if index < missions.size():
		whens.append("%s.start" % missions[index].id)
	for w in whens:
		var sid := Ep01V3Cutscene.scene_for(w)
		if sid != &"":
			queue.append(sid)
	_cs_gate_index = index
	if queue.is_empty():
		return false
	_cutscene_run(queue, index)
	return true


func _cutscene_run(queue: Array[StringName], index: int) -> void:
	# G9: a cena seguinte espera a conversa da ponte acabar (a cena limpa a legenda), com teto de BRIDGE_WAIT_S.
	var waited := 0.0
	while index > 0 and hud.is_speaking() and waited < BRIDGE_WAIT_S and is_inside_tree():
		await get_tree().process_frame
		waited += get_process_delta_time()
	if index > 0:
		_regroup_followers()
	for sid in queue:
		await play_cutscene(sid)
		if not is_inside_tree():
			return
	_start_mission(index)


## Toca uma cena (espera a que estiver tocando) e devolve o jogo apontando para o `exit_look` dela.
func play_cutscene(sid: StringName, restore_members: bool = true) -> void:
	while cutscene.playing:
		await cutscene.finished
	cutscene.restore_members = restore_members
	if not is_inside_tree() or not Ep01V3Cutscene.enabled:
		return
	var orbit := camera_rig.orbit_enabled
	set_followers_enabled(false)
	camera_rig.orbit_enabled = false
	MouseLock.block(&"cutscene")
	camera_rig.occlusion_paused = true
	_occlusion_reset()
	if cutscene.play(sid):
		_cutscene_hold_input()
		await cutscene.finished
	camera_rig.occlusion_paused = false
	MouseLock.unblock(&"cutscene")
	if not is_inside_tree():
		return
	camera_rig.orbit_enabled = orbit
	set_followers_enabled(true)
	set_controlled(controlled_node)
	_cutscene_exit_look(sid)


## Ninguem em controle durante a cena (o jogo pode trocar o controle no meio, ex.: embarque no M6).
func _cutscene_hold_input() -> void:
	for m: StringName in actors:
		(actors[m] as MemberActor).controlled = false
	boat.controlled = false


func _cutscene_exit_look(sid: StringName) -> void:
	var p := cutscene.exit_point(sid)
	_cs_exit = p
	if controlled_node != null:
		var d := p - controlled_node.global_position
		d.y = 0.0
		if d.length() > 0.3:
			var yaw := atan2(d.x, d.z) + PI
			if controlled_node == boat or land.sailing:
				camera_rig.yaw = yaw
			else:
				camera_rig.set_low_view(yaw)
		camera_rig.follow(controlled_node, true)
	camera_rig.camera.current = true


## Guia (F2) pergunta antes de olhar: cena tocando bloqueia; o primeiro olhar depois dela para perto do exit_look
## (3 m) e cancelado, porque a cena ja deixou a camera apontando para la.
func cutscene_blocks_look() -> bool:
	if cutscene == null:
		return false
	if cutscene.playing:
		return true
	if _cs_exit == Vector3.INF:
		return false
	var t := help_target()
	var near := t != null and t.global_position.distance_to(_cs_exit) < 3.0
	_cs_exit = Vector3.INF
	if near:
		guide._pending_look = false
		cutscene_looks_skipped += 1
		print("[RB] cutscene: olhar dirigido coberto pelo exit_look")
	return near
