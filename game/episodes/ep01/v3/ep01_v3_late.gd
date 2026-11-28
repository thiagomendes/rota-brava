class_name Ep01V3Late
extends Ep01V3Land
## Missoes M5-M8 do Ep01 v3 (RB-R1 E5), sobre a mesma base de pontos de acao das M1-M4 (Ep01V3Land):
## - M5 gaivota com o peixe: Rastro segue as penas (passar por cima), Leme le a bussola do cata-vento, Pico sobe caixotes,
##   toldo e telhado (saltos encadeados pelos marcadores), a gaivota foge, ele pega o peixe e baixa na corda.
## - M6 resgate na baia (unica de barco): Leme embarca com o Pico (colete so nesta missao), passa as 2 boias, encosta no bote
##   (atracacao assistida nos metros finais), Pico joga a corda; reboque curto e corte para o cais.
## - M7 lanterna do farol: Rastro acha a lente, Pico sobe escada e patamares ate a galeria (saltos encadeados; as rampas
##   AccessRamps ficam desligadas), resgata o filhote e repoe a lente; Leme gira a lanterna para os 4 barquinhos da festa.
## - M8 festa: noite de festa, barquinhos com lanterna e icone acesos, o capitao agradece na praca e a tela final mostra os
##   emblemas por heroi.
## Pecas PROVISORIAS por Ep01V3Pieces (um ponto de troca por peca). Nada e gravado no mundo do art3d: so posicao e
## visibilidade das pecas soltas dele (bote, lente, lanterna) mudam em tempo de jogo.

const LATE: Array[StringName] = [&"M5", &"M6", &"M7", &"M8"]
## Heroi de cada emblema do episodio (tela final: emblemas por heroi).
const EMBLEM_HERO := {
	&"emb_m1_mooring": &"tracker", &"emb_m2_shed": &"climber", &"emb_m2_reeds": &"tracker", &"emb_m3_basin": &"climber",
	&"emb_m4_stall": &"pilot", &"emb_m5_vane": &"pilot", &"emb_m5_roof": &"climber", &"emb_m6_bay": &"pilot",
	&"emb_m7_lens": &"tracker", &"emb_m7_gallery": &"climber",
}
## Ordem das penas (da rua do mercado ate o cata-vento) e barquinhos da festa (marcador, icone).
const FEATHERS: Array[StringName] = [&"M5_FeatherTrail_4", &"M5_FeatherTrail_3", &"M5_FeatherTrail_2", &"M5_FeatherTrail_1"]
const FESTA_BOATS: Array[StringName] = [&"M7_FestaBoat_1_star", &"M7_FestaBoat_2_moon", &"M7_FestaBoat_3_fish", &"M7_FestaBoat_4_flower"]
## Icones PROVISORIOS: a marca ainda nao tem lua, peixe e flor (pedir ao ux); usam pictogramas que ja existem.
const FESTA_ICONS: Array[StringName] = Ep01V3Pieces.FESTA_BOAT_ICONS
## Barco: raio do casco para a folga (m), raio de passagem nas boias e da aproximacao assistida.
const HULL := 1.0
const BOW_HULL := 0.5
const BUOY_RADIUS := 3.0
const APPROACH_RADIUS := 3.5
## G24b: ponta da corda (m) que pode encostar onde ela esta presa ou na mao.
const ROPE_END := 0.12
## G24b: centro da torre do farol no plano (o mesmo de lens_mount_xf) e corrida do filhote (m/s).
const TOWER_XZ := Vector2(31.0, -24.0)
const PUP_RUN_MPS := 2.2
## G24b: o chao onde a peca pousa pode ficar ate isto acima/abaixo do pedido (rua com degrau, cais).
const DROP_DY := 1.0
const DOCK_TIME := 1.4
const TOW_TIME := 2.4
## G24c: recuo do reboque (m); o bote vem 1 m a menos (encurta a corda).
const TOW_BACK := 4.0
const FADE_TIME := 0.35
## Visao de barco: mais alta e mais longe (o casco tem 5 m).
const BOAT_VIEW := Vector3(0, 3.4, 8.0)
const BOAT_LOOK_Y := 0.9
## Cais: lugar do bote rebocado e onde o trio desembarca (perto do capitao).
const DINGHY_DOCKED := Vector3(-6.0, -0.38, -4.3)
## Retomada do M5: na rua de pedra, entre o mercado e a 1a pena (chao conferido por raio).
const M5_START_OFFSET := Vector3(-0.5, 0.0, 1.4)
## G19: corda baixada mao a mao: lower_rope desce 0,333 m por ciclo; tocado LOWER_SPEED vezes mais rapido. O peixe
## (2,9 m) leva ~2,9 s e o filhote (5,5 m) ~4 s: excecao declarada a regra de 0,6-1,5 s (como o reboque).
const LOWER_MPS := 0.3333
const LOWER_SPEED := 3.0
## Estaca do canto oeste-norte do cais (a da amarra vazia, wv3_world.dock_loose_rope): voltas de corda do mundo com raio
## ~0,21 m entre 0,39 e 0,61 m (medido nas pecas wv2_dock#230-232).
const MOORING_POST := Vector3(-7.6, 0.0, -3.12)
const MOORING_RING_Y := 0.5
const MOORING_RING_R := 0.2
## Lente (wv3_lens: aro deitado no plano XZ, centro a 0,04 m do pivo): de pe, virada para a frente, nas maos e no encaixe.
const LENS_UPRIGHT := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
const LENS_CENTER := Vector3(0, 0.04, 0)
## Encaixe a esta altura acima do piso da galeria (mao erguida do Pico no place_high: 0,81 m) e o Pico a esta distancia.
const LENS_HEIGHT := 0.81
const LENS_REACH := 0.13

var _keep: Node3D
var _icons: Array[Sprite3D] = []
var _feather_next: int = 0
var _lit: int = 0
var _rope: Node3D
var _gull: Node3D
var _fish: Node3D
## G25: a Dona Amora espera o peixe na rua do M5; folga (m) do peixe contra o chao quando a corda o pousou na rua.
var amora: Node3D
var fish_street_gap: float = INF
var captain: Node3D
var pup: Node3D
var _dinghy_home: Transform3D
var _fade: ColorRect
var sailing: bool = false
var _hand_compass: Node3D


func setup(m: Ep01V3Main) -> void:
	super.setup(m)
	name = "Land"
	_keep = Node3D.new()
	_keep.name = "Keep"
	_keep.set_meta(PROVISIONAL, true)
	add_child(_keep)
	_derive_late_points()
	var d := _dinghy()
	if d != null:
		_dinghy_home = d.global_transform
	for i in FESTA_BOATS.size():
		var s := Ep01V3Pieces.boat_icon(_keep, "FestaIcon_%d" % i, FESTA_ICONS[i])
		s.global_position = _mk(FESTA_BOATS[i]) + Vector3(0, 2.2, 0)
		_icons.append(s)
	captain = StoryFigure.spawn(_keep, "captain_model", "Captain")
	pup = StoryFigure.spawn(_keep, "pup_model", "Pup")
	captain.visible = false
	pup.visible = false
	main.boat.clearance_func = boat_clearance_all
	main.boat.process_physics_priority = -10   # G24c: o barco anda antes da guarda de giro (_guard_boat_turn)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.05, 0.12, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


func _dinghy() -> Node3D:
	return world.props.get("wv3_dinghy") as Node3D


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p + Vector3(0, -4.0, 0), 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p


## Pontos derivados das M5-M8 (no proprio no, como os da E4): base dos caixotes, base e bussola do farol, embarque.
func _derive_late_points() -> void:
	var c := _mk(&"M5_Crates")
	var aw := _mk(&"M5_Awning")
	var away := c - aw
	away.y = 0.0
	points[&"CratesBase"] = Vector3(c.x, 0.0, c.z) + away.normalized() * 0.8
	var st := _mk(&"M7_StairStep")
	var sb := _mk(&"M7_StairBase")
	var out := st - sb
	out.y = 0.0
	points[&"StairFoot"] = Vector3(st.x, st.y, st.z) + out.normalized() * 0.85
	# G6: 0,6 m para -z: a rosa dos ventos (raio 0,45) ficava sob a base da casa do faroleiro (x 27-31, z > -19) e a
	# agulha entrava 3 cm nela. O ponto de acao `aim` usa o mesmo ponto.
	points[&"Compass"] = Vector3(st.x, st.y, st.z) + out.normalized() * 2.2 + Vector3(-1.0, 0, -0.6)
	var berth := _mk(&"M6_BoatStart")
	points[&"BoardSpot"] = Vector3(berth.x, 0.0, -2.6)
	points[&"DockLanding"] = _mk(&"M8_CaptainDock") + Vector3(2.0, 0, -1.0)
	var holder := get_node("DerivedPoints")
	for k: StringName in [&"CratesBase", &"StairFoot", &"Compass", &"BoardSpot", &"DockLanding"]:
		var mk := Marker3D.new()
		mk.name = String(k)
		holder.add_child(mk)
		mk.position = points[k]


func _ready() -> void:
	# Alturas do chao dos pontos derivados do farol (o promontorio nao e plano); fisica pronta so depois de entrar.
	await get_tree().physics_frame
	for k: StringName in [&"StairFoot", &"Compass"]:
		points[k] = _ground(points[k])
		var mk := get_node_or_null("DerivedPoints/" + String(k)) as Marker3D
		if mk != null:
			mk.global_position = points[k]
	# M7 montada antes da fisica (retomada direto no M7): reposiciona os pontos no chao.
	if mission_id == &"M7" and spots.has(&"stair_climb"):
		(spots[&"stair_climb"] as Ep01Interactable).global_position = points[&"StairFoot"]
		(spots[&"aim"] as Ep01Interactable).global_position = points[&"Compass"]
		var c := _root.get_node_or_null("Compass") as Node3D
		if c != null:
			c.global_position = points[&"Compass"]
		if is_instance_valid(_hand_compass) and carried != _hand_compass:
			_hand_compass.global_transform = rest_xf(_hand_compass, _compass_spot(), 0.0)


## G19: onde a bussola de mao descansa: em cima da rosa dos ventos (disco de 0,06 m), ao lado da agulha.
func _compass_spot() -> Vector3:
	return (points[&"Compass"] as Vector3) + Vector3(0.24, 0.06, 0.0)


func handles(id: StringName) -> bool:
	return super.handles(id) or id in LATE


## F2: a mira da lanterna (passo `aim`, marcador M7_StairStep) e feita na bussola ao lado da escada.
func clue_point(marker: StringName) -> Vector3:
	if marker == &"M7_StairStep":
		return points[&"Compass"]
	return super.clue_point(marker)


func start_position(id: StringName) -> Vector3:
	match id:
		&"M5":
			# F2: antes (+1,5; +1,0) caia num vao sem chao (dentro de uma casa) e o trio despencava (tela azul).
			return _mk(&"M5_FeatherTrail_4") + M5_START_OFFSET
		&"M6", &"M7":
			return points[&"DockLanding"]
		&"M8":
			return _mk(&"M8_FestaPlaza")
	return super.start_position(id)


# ---------------------------------------------------------------- montagem

func build(id: StringName) -> void:
	super.build(id)
	if not id in LATE:
		return
	match id:
		&"M5":
			_build_m5()
		&"M6":
			_build_m6()
		&"M7":
			_build_m7()
		&"M8":
			_build_m8()
	refresh()


func clear() -> void:
	_end_sailing()
	if main != null and is_instance_valid(main.actors.get(&"pilot")):
		(main.actors[&"pilot"] as MemberActor).set_accessory(&"Acc_LifeVest", false)
	_feather_next = 0
	_lit = 0
	_rope = null
	_rope_more.clear()
	_gull = null
	_fish = null
	amora = null
	fish_street_gap = INF
	last_route = PackedVector3Array()
	belt = null
	_hand_compass = null
	super.clear()


func _build_m5() -> void:
	# F2: penas de verdade na rua (antes so pontos invisiveis): decalque grande entre as penas e uma pena 3D em cada uma.
	var path: Array[Vector3] = []
	for i in FEATHERS.size():
		path.append(_mk(FEATHERS[i]))
		_spot(StringName("feather_%d" % (i + 1)), _mk(FEATHERS[i]), &"paw", "", &"tracker", 1.0, true)
		var f := Ep01V3Pieces.final(_root, "feather", "Feather_%d" % (i + 1))
		if f != null:
			f.global_position = _floor_at(_mk(FEATHERS[i]) + Vector3(0.25, 0, 0.2))
			f.rotation.y = deg_to_rad(70.0 + 40.0 * i)
			f.add_to_group(&"ep01v3_clue")
	trail_decals(_root, "decal_feather_big", path, 1.8)
	_spot(&"vane", _mk(&"M5_Weathervane"), &"star", "ui.action.examine", &"pilot", 1.6)
	_spot(&"crates_climb", points[&"CratesBase"], &"carabiner", "ui.action.climb", &"climber")
	_spot(&"fish", _mk(&"M5_ShedRoof"), &"rope", "ui.action.pick", &"climber", 1.3)
	_gull = Ep01V3Pieces.gull_with_fish(_root)
	_gull.global_position = _mk(&"M5_ShedRoof") + Vector3(0.2, 0.02, -0.3)
	_emblem(&"emb_m5_vane", _mk(&"M5_Weathervane") + Vector3(-1.2, 0, 0.9), &"pilot")
	_emblem(&"emb_m5_roof", _mk(&"M5_ShedRoof") + Vector3(0.75, 0, 0.45), &"climber")
	# G25: a Dona Amora espera o peixe na rua, alem do ponto onde a corda o pousa (longe dos caixotes).
	amora = StoryFigure.spawn(_root, "amora_model", "Amora")
	amora.global_position = amora_point()
	StoryFigure.face(amora, fish_down_point())


func _build_m6() -> void:
	var boat := main.boat
	var berth := world.marker(&"M6_BoatStart")
	boat.place(berth.global_position, berth.global_rotation.y)
	boat.input_locked = false
	var d := _dinghy()
	if d != null:
		d.global_transform = _dinghy_home
	(main.actors[&"pilot"] as MemberActor).set_accessory(&"Acc_LifeVest", true)
	captain.visible = d != null
	if d != null:
		captain.global_position = d.global_position + Vector3(0, 0.25, 0)
		StoryFigure.face(captain, _mk(&"M6_DinghyApproach"))
	pup.visible = false
	_spot(&"board", points[&"BoardSpot"], &"boat", "ui.action.board", &"pilot", 1.7)
	_spot(&"buoy_a", _mk(&"M6_BuoyA"), &"buoy", "", &"pilot", BUOY_RADIUS, true)
	_spot(&"buoy_b", _mk(&"M6_BuoyB"), &"buoy", "", &"pilot", BUOY_RADIUS, true)
	_spot(&"approach", _mk(&"M6_DinghyApproach"), &"helm", "", &"pilot", APPROACH_RADIUS, true)
	_spot(&"rope", _mk(&"M6_DinghyApproach"), &"rope", "ui.action.throw", &"climber", 3.0)
	var a := _mk(&"M6_BuoyB")
	var b := _mk(&"M6_DinghyApproach")
	# G24c: o emblema fica em agua livre entre a boia B e o bote (antes ficava colado no barco parado rowboat_b: so dava
	# para pegar atravessando o barco)
	var em_at := a.lerp(b, 0.5) + Vector3(0, 0.0, -0.6)
	var best_gap := -INF
	for t: float in [0.5, 0.42, 0.58, 0.34, 0.66, 0.26]:
		for off: float in [-0.6, -1.4, 0.4, -2.2, 1.2]:
			var c := a.lerp(b, t) + Vector3(0, 0, off)
			var g := 1000.0
			for f in floaters():
				g = minf(g, _pt_seg(Vector2(c.x, c.z), f["a"], f["b"]) - float(f["r"]))
			if g >= 3.0:
				em_at = c
				best_gap = g
				break
			if g > best_gap:
				best_gap = g
				em_at = c
		if best_gap >= 3.0:
			break
	_emblem(&"emb_m6_bay", em_at, &"pilot")
	var em := spots[&"emb_m6_bay"] as Ep01Interactable
	em.radius = 2.6
	em.set_meta(&"auto", true)


func _build_m7() -> void:
	_dinghy_docked()
	captain.visible = true
	captain.global_position = _mk(&"M8_CaptainDock")
	pup.visible = true
	var g := _mk(&"M7_Gallery")
	pup.global_position = g + (g - Vector3(31.0, g.y, -24.0)).normalized().cross(Vector3.UP) * 0.7
	StoryFigure.face(pup, Vector3(31.0, g.y, -24.0) + (g - Vector3(31.0, g.y, -24.0)) * 3.0)
	var lens := world.props.get("wv3_lens") as Node3D
	if lens != null:
		lens.visible = true
	world.set_beam(false)
	_lit = 0
	for s in _icons:
		Ep01V3Pieces.light_boat_icon(s, false)
	# Lente meio tapada por arbustos: o ponto fica do lado do caminho (rumo ao pe da escada), com a lente a vista.
	var lens_side := _mk(&"M7_Lens").lerp(points[&"StairFoot"] as Vector3, 0.25)
	_spot(&"lens", Vector3(lens_side.x, _mk(&"M7_Lens").y, lens_side.z), &"magnifier", "ui.action.examine", &"tracker", 1.8)
	_spot(&"stair_climb", points[&"StairFoot"], &"carabiner", "ui.action.climb", &"climber", 1.5)
	# Filhote ao lado do pouso; o emblema fica no proprio pouso (a galeria e estreita: nada de andar nela).
	_spot(&"pup", g + Vector3(0, 0, 0.4), &"heart", "ui.action.rescue", &"climber", 1.4)
	_spot(&"aim", points[&"Compass"], &"star", "ui.action.aim", &"pilot", 1.6)
	var c := Ep01V3Pieces.compass(_root)
	c.global_position = points[&"Compass"]
	_hand_compass = Ep01V3Pieces.final(_root, "hand_compass", "HandCompass")
	if _hand_compass != null:
		_hand_compass.global_transform = rest_xf(_hand_compass, _compass_spot(), 0.0)
	_emblem(&"emb_m7_lens", _ground(_mk(&"M7_Lens") + Vector3(-1.3, 0, 0.6)), &"tracker")
	_emblem(&"emb_m7_gallery", g, &"climber")


## G24d: ponto no chao perto de `p` em que uma capsula de raio r e altura h (acima de 5 cm do chao) nao toca a camada 1.
func free_spot(p: Vector3, r: float, h: float) -> Vector3:
	if not is_inside_tree():
		return p
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(h, r * 2.0 + 0.01)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	for ring: float in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
		var n := 1 if ring == 0.0 else 8
		for i in n:
			var c := p + Vector3(sin(TAU * i / n), 0, cos(TAU * i / n)) * ring
			var g := _ground(c)
			q.transform = Transform3D(Basis(), g + Vector3(0, 0.05 + cap.height * 0.5, 0))
			if space.intersect_shape(q, 1).is_empty():
				return g
	return p


func _build_m8() -> void:
	_dinghy_docked()
	world.set_festival(true)
	for s in _icons:
		Ep01V3Pieces.light_boat_icon(s, true)
	_aim_lantern(_icons.size() - 1, 0.0)
	var plaza := _mk(&"M8_FestaPlaza")
	captain.visible = true
	pup.visible = true
	# G24d: o filhote ficava dentro dos caixotes da praca (15 cm); os dois vao para o lugar livre mais perto
	captain.global_position = free_spot(plaza + Vector3(1.6, 0, -1.2), 0.3, 1.5)
	pup.global_position = free_spot(plaza + Vector3(0.6, 0, -1.5), 0.25, 0.6)
	StoryFigure.face(captain, plaza)
	StoryFigure.face(pup, plaza)
	_spot(&"captain", captain.global_position, &"heart", "ui.action.talk", &"", 1.9)
	# Corte para a praca (o farol fica a ~55 m): o trio chega junto para a festa.
	if main.controlled_node != null and main.controlled_node.global_position.distance_to(plaza) > 8.0:
		_cut(func() -> void: main._place_trio_at(plaza + Vector3(1.0, 0, 1.2)))   # F2: longe da borda do chafariz


func _dinghy_docked() -> void:
	var d := _dinghy()
	if d != null:
		d.global_position = DINGHY_DOCKED
		d.rotation.y = PI / 2.0
		_tie_dinghy(d)


## G19 (M6): o bote fica amarrado no cais depois do reboque: a corda sai das voltas de corda que ja existem na estaca do
## canto do cais (a amarra vazia do M1, wv3_world.dock_loose_rope) ate a proa do bote. Fica no `Keep` (M7, M8, retomada).
func _tie_dinghy(d: Node3D) -> void:
	var line := _keep.get_node_or_null(^"RopeDinghyLine") as Node3D
	if line == null:
		line = Ep01V3Pieces.rope(_keep, "RopeDinghyLine")
	var bow := d.global_position + d.global_basis.z.normalized() * -1.1 + Vector3(0, 0.45, 0)
	var knot := Vector3(MOORING_POST.x, MOORING_RING_Y, MOORING_POST.z)
	knot += (Vector3(bow.x, knot.y, bow.z) - knot).normalized() * MOORING_RING_R
	Ep01V3Pieces.aim_rope(line, knot, bow)


# ---------------------------------------------------------------- estado

func refresh() -> void:
	super.refresh()
	if main == null or main.current == null or _root == null or not mission_id in LATE:
		return
	var step: StringName = main.current.current_step().get("id", &"")
	match mission_id:
		&"M5":
			match step:
				&"feathers":
					_enable(StringName("feather_%d" % (_feather_next + 1)), true)
				&"compass":
					_enable(&"vane", true)
				&"fish":
					var up := _on_roof()
					_enable(&"crates_climb", not up)
					_enable(&"fish", up)
		&"M6":
			match step:
				&"board":
					_enable(&"board", true)
				&"buoys":
					_enable(&"buoy_a" if not spots[&"buoy_a"].get_meta(&"passed", false) else &"buoy_b", true)
				&"approach":
					_enable(&"approach", true)
				&"rope":
					_enable(&"rope", true)
			# Emblema da baia so com o barco e depois das boias (nunca chama quem esta no cais para a agua).
			if spots.has(&"emb_m6_bay"):
				(spots[&"emb_m6_bay"] as Ep01Interactable).enabled = sailing and step in [&"approach", &"rope"]
		&"M7":
			match step:
				&"lens":
					_enable(&"lens", true)
				&"climb":
					var up := _on_gallery()
					_enable(&"stair_climb", not up)
					_enable(&"pup", up)
				&"aim":
					_enable(&"aim", true)
		&"M8":
			_enable(&"captain", true)


func _on_roof() -> bool:
	var a := _actor()
	return a != null and a.global_position.y > 2.4 and a.global_position.distance_to(_mk(&"M5_ShedRoof")) < 2.5


func _on_gallery() -> bool:
	var a := _actor()
	return a != null and a.global_position.y > 7.0 and a.global_position.distance_to(_mk(&"M7_Gallery")) < 2.5


func help_target() -> Node3D:
	if mission_id == &"M6" and main.current != null and main.current.current_step().get("id", &"") == &"buoys":
		for k: StringName in [&"buoy_a", &"buoy_b"]:
			if (spots[k] as Ep01Interactable).enabled:
				return spots[k] as Node3D
	return super.help_target()


func emblem_for(member: StringName) -> Ep01Interactable:
	var e := super.emblem_for(member)
	if e != null and e.action_id == &"emb_m6_bay" and not (sailing and e.enabled):
		return null
	return e


func _on_spot(id: StringName, actor: Node3D) -> void:
	var it := spots.get(id) as Ep01Interactable
	if it == null or it.get_meta(&"emblem", false) or not mission_id in LATE:
		await super._on_spot(id, actor)
		return
	match id:
		&"feather_1", &"feather_2", &"feather_3", &"feather_4":
			FeedbackFx.pulse(world, it.global_position)
			_feather_next += 1
			if main.notify_mission(&"feather_followed") and _feather_next == 1:
				main.say("ep01.street.tracker.feathers")
		&"vane":
			_examine(actor, it, [&"point"])
			if main.notify_mission(&"compass_read"):
				main.say("ep01.street.pilot.compass_west")
				FeedbackFx.ring(world, points[&"CratesBase"] + Vector3(0, 0.2, 0))
		&"crates_climb":
			await _hop_chain(actor as MemberActor, [_mk(&"M5_Crates"), _mk(&"M5_Awning"), _mk(&"M5_ShedRoof")])
		&"fish":
			await _recover_fish(actor as MemberActor)
		&"board":
			await _board()
		&"buoy_a", &"buoy_b":
			it.set_meta(&"passed", true)
			FeedbackFx.ring(world, it.global_position + Vector3(0, 0.6, 0))
			if main.notify_mission(&"buoy_passed") and id == &"buoy_a":
				main.say("ep01.bay.pilot.slow")
		&"approach":
			await _assisted_docking()
		&"rope":
			await _throw_rope_and_tow(actor as MemberActor)
		&"lens":
			await _act_find_lens(actor as MemberActor)
			if main.notify_mission(&"lens_found"):
				main.say("ep01.lighthouse.tracker.lens")
		&"stair_climb":
			var pico := actor as MemberActor
			await _speech_gate()
			var s := _act_begin(pico)
			if carried != null and carried.get_meta(&"lens", false) and carrier != pico:
				if not await _give(carrier, pico, s):
					_act_end(pico, s)
					return
			if not await _climb_chain(pico, [_mk(&"M7_StairStep"), _mk(&"M7_StairBase"), _mk(&"M7_Landing_1"),
					_mk(&"M7_Landing_2"), _mk(&"M7_Landing_3"), _mk(&"M7_Gallery")], s):
				_act_end(pico, s)
				return
			_act_end(pico, s)
		&"pup":
			await _rescue_pup(actor as MemberActor)
		&"aim":
			_aim_next(actor as MemberActor)
		&"captain":
			_examine(actor, it, [&"wave", &"point"])
			var cv := StoryFigure.visual(captain)
			if cv != null and cv.has_animation(&"thanks"):
				cv.play(&"thanks")
			main.say("ep01.festival.captain.thanks_m8")
			main.notify_mission(&"captain_thanked")
	refresh()


# ---------------------------------------------------------------- M5

func _recover_fish(a: MemberActor) -> void:
	if a == null:
		return
	await _speech_gate()
	var s := _act_begin(a)
	# A gaivota foge (sobe e vai para o mar) e solta o peixe no telhado.
	if _gull != null:
		_fish = _gull.get_node_or_null("Fish") as Node3D
		if _fish != null:
			var at := _fish.global_position
			_gull.remove_child(_fish)
			_root.add_child(_fish)
			_fish.global_position = at
			_fish.visible = true
		if "carrying_fish" in _gull:
			_gull.set("carrying_fish", false)
		Ep01V3Pieces.play(_gull, &"flee")
		var tw := _gull.create_tween()
		tw.tween_property(_gull, "global_position", _gull.global_position + Vector3(6.0, 7.0, 8.0), 1.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(_gull.hide)
	if _fish != null:
		# G19: o peixe cai na telha a frente do Pico (queda, nao voo), ele abaixa e pega (pick_up)
		var roof := _floor_at(a.global_position + a.facing() * 0.4 + Vector3(0, 0.3, 0))
		var land_xf := rest_xf(_fish, roof, 30.0)
		var f0 := _fish.global_position
		var q0 := _fish.global_basis.get_rotation_quaternion()
		if not await _over(0.3, s, func(k: float) -> void:
			if is_instance_valid(_fish):
				_fish.global_transform = Transform3D(Basis(q0.slerp(land_xf.basis.get_rotation_quaternion(), k)),
					f0.lerp(land_xf.origin, k * k))):
			_act_end(a, s)
			return
		a.face_now(_fish.global_position)
		var L := _clip(a, &"pick_up", 1.0)
		if not await _wait(L * 0.5, s):
			_act_end(a, s)
			return
		_take(a, _fish, true, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
		if not await _wait(L * 0.5, s):
			_act_end(a, s)
			return
	await main.say_and_wait("ep01.street.climber.fish_got")
	var down := fish_down_point()
	if amora != null and is_instance_valid(amora):
		# G25b: a corda do telhado so acha prumo no beco fechado atras do galpao; com a Amora esperando na rua, o Pico
		# prende o peixe no cinto (quadril) e desce escalando com as maos livres.
		if not await _stow_on_belt(a, _fish, s):
			_act_end(a, s)
			return
	else:
		# Baixa o peixe na corda ate o chao (lower_rope): a corda sai da mao e o peixe desce na ponta dela.
		if not await _lower_on_rope(a, _fish, down, s):
			_act_end(a, s)
			return
		if is_instance_valid(_fish):
			fish_street_gap = _fish.global_position.y + piece_low(_fish, _fish.global_basis) - _floor_y(_fish.global_position)
		FeedbackFx.sparkle(world, _fish.global_position if is_instance_valid(_fish) else down)
	await main.say_and_wait("ep01.street.climber.sees_boat")
	# Desce escalando antes de concluir (a missao seguinte desmonta esta).
	var foot: Vector3 = points[&"CratesBase"]
	if amora != null and is_instance_valid(amora):
		foot = free_near(_floor_at(_mk(&"M5_Crates") + DESCENT_OUT + Vector3(0, 0.3, 0)), START_CLEAR_R)
	if not await _climb_chain(a, [_mk(&"M5_Awning"), _mk(&"M5_Crates"), foot], s):
		_act_end(a, s)
		return
	if not await _return_fish(a, s):
		_act_end(a, s)
		return
	_act_end(a, s)
	main.notify_mission(&"fish_recovered")


## G25: ponto da rua onde a corda pousa o peixe, e onde a Dona Amora espera (1,4 m alem, longe dos caixotes).
func fish_down_point() -> Vector3:
	return _floor_at((points[&"CratesBase"] as Vector3) + Vector3(0.6, 0.1, 0.4))


func amora_point() -> Vector3:
	var down := fish_down_point()
	var away := Vector3(down.x - (points[&"CratesBase"] as Vector3).x, 0.0, down.z - (points[&"CratesBase"] as Vector3).z)
	return _floor_at(down + away.normalized() * 1.4 + Vector3(0, 0.3, 0))


## G25: o Pico leva o peixe (no cinto) ate a Dona Amora, pega com as maos e entrega (place_low): no alto do gesto o peixe passa
## para a mao direita dela, que agradece (thanks). Sem a Amora (ou sem peixe) nao faz nada.
func _return_fish(a: MemberActor, s: int) -> bool:
	if not is_instance_valid(_fish) or amora == null or not is_instance_valid(amora):
		return true
	# G25b: com o peixe no cinto, o Pico contorna os caixotes por um caminho livre (capsula com folga) ate a Amora, na rua,
	# tira o peixe do cinto (mao ao quadril) e entrega.
	if not await _walk_route(a, amora.global_position, AMORA_MEET_R, s):
		return false
	if _fish.has_meta(&"on_belt"):
		# mao ao quadril (trecho de ida do place_low, que baixa as maos ate a cintura) e o peixe volta para as maos no
		# ponto mais baixo do gesto
		var L := _clip(a, &"place_low", BELT_GESTURE_SPEED)
		if not await _wait(L * BELT_SWAP_AT, s):
			return false
		_fish.remove_meta(&"on_belt")
		belt = null
		_take(a, _fish, true, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
		if not await _wait(L * (1.0 - BELT_SWAP_AT), s):
			return false
	a.face_now(amora.global_position)
	StoryFigure.face(amora, a.global_position)
	var P := _clip(a, &"place_low", 1.3)
	if not await _wait(P * 0.45, s):
		return false
	var hand := _figure_hand(amora)
	var piece := _fish
	still(piece)
	piece.reparent(hand, false)
	piece.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	piece.set_meta(&"in_hand", &"vendor")
	piece.set_meta(&"returned_to", &"vendor")
	carried = null
	carrier = null
	a.hands = &""
	hand_log.append({"piece": piece, "member": &"vendor", "two": false})
	StoryFigure.once(amora, &"thanks")
	FeedbackFx.sparkle(world, amora.global_position + Vector3(0, 1.2, 0))
	if not await _wait(P * 0.55, s):
		return false
	_rest(a)
	return true


## G25b: raio (m) livre em volta do heroi no caminho com o peixe na mao (corpo ~0,3 + peixe a frente) e distancias de
## parada: perto do peixe (para abaixar e pegar) e de frente para a Amora (para entregar).
const CARRY_CLEAR_R := 0.4
const FISH_PICK_R := 0.55
const AMORA_MEET_R := 0.7
const ROUTE_CELL := 0.2
## Folga do corpo (m) no primeiro passo, saindo de junto dos caixotes.
const START_CLEAR_R := 0.32
const ROUTE_MARGIN := 3.0
## G25b: com a Amora, o Pico desce da pilha de caixotes para este lado (em relacao ao topo M5_Crates), longe do caixote
## baixo ao pe da pilha (crate#9), e dali anda ate ela.
const DESCENT_OUT := Vector3(1.2, 0.0, 0.9)
## Ultimo caminho andado por _walk_route (pontos no chao), para os testes.
var last_route: PackedVector3Array = []


## O chao em `p` (x, z) esta livre para o heroi com folga `r`? Capsula na camada 1 (casas, kit, caixotes; os herois e
## figurantes ficam na camada 2).
func clear_for(p: Vector3, r: float) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(1.3, 2.0 * r + 0.1)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), Vector3(p.x, _floor_y(p) + 0.12 + cap.height * 0.5, p.z))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Caminho livre (pontos no chao) de `from` ate um ponto livre a `stop` m de `to`, por uma grade local (A*) na caixa dos
## dois pontos mais ROUTE_MARGIN. Vazio se nao houver.
func plan_route(from: Vector3, to: Vector3, stop: float, r: float = CARRY_CLEAR_R) -> PackedVector3Array:
	var lo := Vector2(minf(from.x, to.x) - ROUTE_MARGIN, minf(from.z, to.z) - ROUTE_MARGIN)
	var hi := Vector2(maxf(from.x, to.x) + ROUTE_MARGIN, maxf(from.z, to.z) + ROUTE_MARGIN)
	var n := Vector2i(ceili((hi.x - lo.x) / ROUTE_CELL), ceili((hi.y - lo.y) / ROUTE_CELL))
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, n)
	g.cell_size = Vector2(ROUTE_CELL, ROUTE_CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var at := func(c: Vector2i) -> Vector3:
		return Vector3(lo.x + (c.x + 0.5) * ROUTE_CELL, from.y, lo.y + (c.y + 0.5) * ROUTE_CELL)
	var start := Vector2i(-1, -1)
	var best_s := INF
	var goals: Array[Vector2i] = []
	for ix in n.x:
		for iz in n.y:
			var c := Vector2i(ix, iz)
			var w: Vector3 = at.call(c)
			var free := absf(_floor_y(w) - from.y) < 0.15 and clear_for(w, r)
			g.set_point_solid(c, not free)
			if not free:
				continue
			var ds := Vector2(w.x - from.x, w.z - from.z).length()
			# o primeiro passo (de onde o heroi esta ate a celula) tambem tem de ser livre para o corpo
			if ds < best_s and ds < 1.5 and _segment_clear(from.lerp(w, 0.35), w, START_CLEAR_R):
				best_s = ds
				start = c
			var dg := Vector2(w.x - to.x, w.z - to.z).length()
			if dg <= stop and dg >= stop - 0.25:
				goals.append(c)
	if start.x < 0 or best_s > 1.5 or goals.is_empty():
		return PackedVector3Array()
	var best: Array[Vector2i] = []
	for gc in goals:
		var path := g.get_id_path(start, gc)
		if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
			best = path
	var out := PackedVector3Array()
	for c in best:
		out.append(at.call(c))
	return out


## Junta trechos do caminho em retas que continuam livres (amostra a cada 0,1 m com a mesma folga).
func _straighten(way: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var i := 0
	while i < way.size() - 1:
		var j := way.size() - 1
		while j > i + 1 and not _segment_clear(way[i], way[j], CARRY_CLEAR_R):
			j -= 1
		out.append(way[j])
		i = j
	return out


func _segment_clear(p0: Vector3, p1: Vector3, r: float) -> bool:
	var n := maxi(1, ceili(p0.distance_to(p1) / 0.1))
	for k in range(n + 1):
		if not clear_for(p0.lerp(p1, float(k) / n), r):
			return false
	return true


## Anda pelo caminho de plan_route (passinhos de _step_walk, ponto a ponto) e para virado para `to`. Sem caminho: fica.
func _walk_route(a: MemberActor, to: Vector3, stop: float, s: int) -> bool:
	var flat := Vector2(to.x - a.global_position.x, to.z - a.global_position.z).length()
	if flat > stop + 0.1:
		var way := plan_route(a.global_position, to, stop)
		last_route = way
		# primeiro o passo curto ate a celula livre mais perto (sai de junto dos caixotes), depois retas livres
		var legs := PackedVector3Array()
		if not way.is_empty():
			legs.append(way[0])
			legs.append_array(_straighten(way))
		for p in legs:
			p.y = a.global_position.y
			if not await _step_walk(a, p, s):
				return false
	a.face_now(to)
	return true


## G25b: prende o peixe no cinto do heroi (osso hips), pendurado nas costas: as maos ficam livres para escalar. Gesto:
## trecho de ida do place_low (as maos descem a frente ate a cintura; nao ha clipe de levar a mao ao quadril) e a troca
## de no no ponto mais baixo do gesto. A peca no cinto fica em `belt` (a auditoria G24d a mede como a da mao).
func _stow_on_belt(a: MemberActor, piece: Node3D, s: int) -> bool:
	if piece == null or not is_instance_valid(piece):
		return true
	var sk := a.model.skeleton() if a.model != null else null
	var holder: Node3D = a
	if sk != null and sk.find_bone(BELT_BONE) >= 0:
		var att := sk.get_node_or_null(^"G25_Belt") as Node3D
		if att == null:
			var b := BoneAttachment3D.new()
			b.name = "G25_Belt"
			b.bone_name = BELT_BONE
			sk.add_child(b)
			att = b
		holder = att
	var L := _clip(a, &"place_low", BELT_GESTURE_SPEED)
	if not await _wait(L * BELT_SWAP_AT, s):
		return false
	# nas costas, abaixo da mochila: na descida o Pico fica de frente para a parede e o peixe, do lado oposto (de lado ele
	# raspava no toldo)
	var at := a.global_position - a.facing() * BELT_SIDE + Vector3(0, BELT_Y, 0)
	still(piece)
	piece.reparent(holder, true)
	piece.global_transform = Transform3D(Basis(a.global_basis.get_rotation_quaternion()) * Basis(Vector3.BACK, PI / 2.0), at)
	piece.set_meta(&"on_belt", a.member)
	belt = piece
	if carried == piece:
		carried = null
		carrier = null
		a.hands = &""
	if not await _wait(L * (1.0 - BELT_SWAP_AT), s):
		return false
	_rest(a)
	return true


## Peixe no cinto: distancia (m) atras do corpo e altura do quadril do Pico.
const BELT_SIDE := 0.12
const BELT_Y := 0.85
## Osso em que o peixe fica preso (costas, na altura do peito: na descida pelo toldo o quadril raspa na beira).
const BELT_BONE := "chest"
## Gesto de prender/tirar do cinto: velocidade do place_low e fracao do clipe em que a peca troca de no (maos mais baixas).
const BELT_GESTURE_SPEED := 1.3
const BELT_SWAP_AT := 0.45
## G25b: peca presa no cinto do heroi agora (null se nenhuma); a auditoria G24d mede como a peca na mao.
var belt: Node3D


## G25b: `p` se o corpo de raio `r` cabe ali (camada 1); senao o vizinho livre mais perto (aneis de 0,1 m ate 0,8 m, no
## mesmo nivel de chao); sem nenhum, o proprio `p`.
func free_near(p: Vector3, r: float) -> Vector3:
	if clear_for(p, r):
		return p
	for ring in range(1, 9):
		var d := ring * 0.1
		for k in 16:
			var q := _floor_at(p + Vector3(sin(TAU * k / 16.0) * d, 0.3, cos(TAU * k / 16.0) * d))
			if absf(q.y - p.y) < 0.15 and clear_for(q, r):
				return q
	return p


## Ponto de pega na mao direita de um figurante (BoneAttachment3D no osso hand.R; sem esqueleto, o proprio figurante).
func _figure_hand(fig: Node3D) -> Node3D:
	var cv := StoryFigure.visual(fig)
	var sk := cv.skeleton() if cv != null else null
	if sk == null or sk.find_bone("hand.R") < 0:
		return fig
	var att := sk.get_node_or_null(^"G25_HandR") as Node3D
	if att == null:
		var b := BoneAttachment3D.new()
		b.name = "G25_HandR"
		b.bone_name = "hand.R"
		sk.add_child(b)
		att = b
	return att


## G19 (M5/M7): baixa `thing` na corda, mao a mao (lower_rope em laco). A corda vai da mao do Pico (a ponta fica presa no
## alto) ate o objeto, que desce a LOWER_MPS e termina apoiado no chao perto de `down`.
## G24b: nenhum trecho da corda nem o objeto atravessam a camada 1. O objeto sai da mao, vai ate a beira (`drop_spot`: um
## ponto no ar com o prumo livre ate o chao, o mais perto possivel de `down`) e desce a prumo; a corda apoia nessa beira
## (polilinha mao -> beira -> objeto). Sem ponto livre, desce como antes (e a auditoria G24d acusa).
func _lower_on_rope(a: MemberActor, thing: Node3D, down: Vector3, serial: int) -> bool:
	if thing == null or not is_instance_valid(thing):
		return true
	var top := _grip(a, true).global_position
	if carried == thing:
		thing.reparent(_root, true)
		thing.remove_meta(&"in_hand")
		carried = null
		carrier = null
		a.hands = &""
	_rope = Ep01V3Pieces.rope(_root)
	var from := thing.global_position
	var spot := drop_spot(top, down, piece_radius(thing), [thing])
	var land_at: Vector3 = spot.get("ground", down)
	var end_xf := rest_xf(thing, land_at, rad_to_deg(thing.global_rotation.y))
	var hang := Vector3(0, 0.12, 0)
	var way: PackedVector3Array = spot.get("way", PackedVector3Array([top, top]))
	_clip(a, &"lower_rope", LOWER_SPEED)
	# 1) da mao ate a beira pelo caminho livre (passa por cima do parapeito se preciso); a corda segue a peca
	var pts := PackedVector3Array([from])
	for i in range(1, way.size()):
		pts.append(way[i] - hang)
	for i in range(1, pts.size()):
		var p0 := pts[i - 1]
		var p1 := pts[i]
		var bend := way.slice(1, i)   # dobras ja passadas (a corda apoia nelas)
		var t1 := p0.distance_to(p1) / (LOWER_MPS * LOWER_SPEED * 2.0)
		if t1 < 0.01:
			continue
		var ok1 := await _over(t1, serial, func(k: float) -> void:
			if is_instance_valid(thing):
				thing.global_position = p0.lerp(p1, k)
				var path := PackedVector3Array([top])
				path.append_array(bend)
				path.append(thing.global_position + hang)
				_aim_rope_path(path))
		if not ok1:
			return false
	# 2) a prumo ate o chao. A corda nao fica esticada no ar: da mao desce ao piso sob o heroi, deita ate a borda e cai
	# pela beira (lip, rente ao piso); sem esse apoio, a dobra no alto como antes.
	var anchor := _floor_at(top) + Vector3(0, 0.05, 0)
	var lip := _lip(anchor, way[way.size() - 1], land_at)
	if absf(anchor.y - top.y) < 2.0 and lip != Vector3.INF and seg_clear(top, anchor) and seg_clear(anchor, lip):
		way = PackedVector3Array([top, anchor, lip])
	var start := thing.global_position
	var ok := await _over(start.distance_to(end_xf.origin) / (LOWER_MPS * LOWER_SPEED), serial, func(k: float) -> void:
		if is_instance_valid(thing):
			thing.global_position = start.lerp(end_xf.origin, k)
			_aim_rope_path(_via(way, thing.global_position + hang)))
	if not ok:
		return false
	thing.global_transform = end_xf
	_aim_rope_path(_via(way, thing.global_position + hang))
	_rest(a)
	# G24b: quando o heroi solta, a corda fica amarrada no piso sob a mao e cai pela borda (sem ponta no ar)
	if way.size() >= 3 and way[1].distance_to(anchor) < 0.01:
		_aim_rope_path(PackedVector3Array([anchor, way[2], thing.global_position + hang]))
	else:
		var lip2 := _lip(anchor, way[way.size() - 1], land_at)
		if absf(anchor.y - top.y) < 2.0 and lip2 != Vector3.INF and seg_clear(anchor, lip2):
			_aim_rope_path(PackedVector3Array([anchor, lip2, thing.global_position + hang]))
	return true


## G24b: ponto da beira rente ao piso: na vertical de `edge`, o mais baixo (a partir do piso `anchor`) em que o trecho
## anchor -> beira e o prumo ate `ground` ficam livres. INF se nao houver.
func _lip(anchor: Vector3, edge: Vector3, ground: Vector3) -> Vector3:
	for k in 30:
		var b := Vector3(edge.x, anchor.y + 0.04 * k, edge.z)
		if b.y > edge.y + 0.01:
			break
		if seg_clear(anchor, b) and _column_clear(b, ground + Vector3(0, 0.15, 0), 0.02):
			return b
	return Vector3.INF


## Corda pendurada: o caminho ate a beira (`way`, da mao a beira) e dai a prumo ate `b`.
func _via(way: PackedVector3Array, b: Vector3) -> PackedVector3Array:
	if way.size() < 2 or way[0].distance_to(way[way.size() - 1]) < 0.05:
		return rope_path(way[0], b)
	var out := way.duplicate()
	out.append(b)
	return out


## G24b: trechos extras da corda (mesma peca da corda, um no por trecho: Rope_2, Rope_3...) para a polilinha.
var _rope_more: Array[Node3D] = []


## Estica `_rope` (e os trechos extras) pela polilinha `path`. Trechos que sobram ficam escondidos.
func _aim_rope_path(path: PackedVector3Array) -> void:
	if not is_instance_valid(_rope) or path.size() < 2:
		return
	Ep01V3Pieces.aim_rope(_rope, path[0], path[1])
	var need := path.size() - 2
	_rope_more = _rope_more.filter(func(r: Node3D) -> bool: return is_instance_valid(r))
	while _rope_more.size() < need:
		var r := Ep01V3Pieces.rope(_rope.get_parent(), "Rope_%d" % (_rope_more.size() + 2))
		if r.get_meta(&"final_rope", false):
			r.set("coiled", false)
		_rope_more.append(r)
	for i in _rope_more.size():
		var r := _rope_more[i]
		r.visible = i < need
		if i < need:
			Ep01V3Pieces.aim_rope(r, path[i + 1], path[i + 2])


func _free_rope() -> void:
	if is_instance_valid(_rope):
		_rope.queue_free()
	for r in _rope_more:
		if is_instance_valid(r):
			r.queue_free()
	_rope = null
	_rope_more.clear()


## G24b: o segmento a-b (sem ROPE_END cm em cada ponta, onde a corda esta presa ou na mao) nao toca a camada 1.
func seg_clear(a: Vector3, b: Vector3, exclude: Array[RID] = []) -> bool:
	if not is_inside_tree():
		return true
	var L := a.distance_to(b)
	if L <= ROPE_END * 2.0:
		return true
	var dir := (b - a) / L
	var p := a + dir * ROPE_END
	var q := b - dir * ROPE_END
	var space := get_world_3d().direct_space_state
	for pair: Array in [[p, q], [q, p]]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pair[0], pair[1], 1, exclude))
		if not hit.is_empty() and not _invisible_wall(hit):
			return false
	return true


func _invisible_wall(hit: Dictionary) -> bool:
	var n := hit.get("collider") as Node
	while n != null and n != world:
		if String(n.name).begins_with("WaterLimits") or String(n.name).begins_with("AccessRamps"):
			return true
		n = n.get_parent()
	return false


## G24b: caminho da corda de a ate b sem atravessar a camada 1: reto se der; senao apoia numa dobra no alto (ao longo de
## a->b, acima da beira que bloqueia). Sem caminho livre: reto (a auditoria G24d acusa).
func rope_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var r := route(a, b)
	return r if not r.is_empty() else PackedVector3Array([a, b])


## Caminho livre de a ate b com no maximo uma dobra no alto; vazio se nao houver.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	if seg_clear(a, b):
		return PackedVector3Array([a, b])
	var hi := maxf(a.y, b.y)
	for t: float in [0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.0]:
		var best := PackedVector3Array()
		var best_len := INF
		for h: float in [0.05, 0.2, 0.4, 0.7, 1.0, 1.4]:
			var p := a.lerp(b, t)
			p.y = hi + h
			if seg_clear(a, p) and seg_clear(p, b):
				var L := a.distance_to(p) + p.distance_to(b)
				if L < best_len:
					best_len = L
					best = PackedVector3Array([a, p, b])
		if not best.is_empty():
			return best
	return PackedVector3Array()


## G24b: ponto de descida a prumo para baixar uma peca de raio `r` da mao em `top` ate o chao perto de `want`:
## {edge: ponto no ar onde a corda dobra, ground: chao onde a peca pousa}, o mais perto de `want`; {} se nao houver.
## Exige: mao -> beira livre (corda e peca passam), prumo livre (centro e 4 bordas da peca) e chao a ate 0,6 m da altura
## pedida (nao pousa no toldo nem num patamar no meio).
func drop_spot(top: Vector3, want: Vector3, r: float, _ignore: Array = []) -> Dictionary:
	if not is_inside_tree():
		return {}
	var space := get_world_3d().direct_space_state
	var cands: Array[Vector3] = []
	for ring: float in [0.0, 0.4, 0.8, 1.2, 1.6, 2.0, 2.5, 3.0]:
		var n := 1 if ring == 0.0 else 12
		for i in n:
			var ang := TAU * i / n
			cands.append(Vector3(want.x + sin(ang) * ring, 0, want.z + cos(ang) * ring))
	for ring: float in [0.5, 0.8, 1.1, 1.5, 2.0, 2.5]:
		for i in 16:
			var ang := TAU * i / 16.0
			cands.append(Vector3(top.x + sin(ang) * ring, 0, top.z + cos(ang) * ring))
	var best := {}
	var best_d := INF
	for c in cands:
		var dw := Vector2(c.x - want.x, c.z - want.z).length()
		if dw * 0.5 >= best_d:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, top.y + 0.2, c.z),
			Vector3(c.x, want.y - 1.0, c.z), 1))
		if hit.is_empty() or absf((hit.position as Vector3).y - want.y) > DROP_DY or (hit.normal as Vector3).y < 0.8:
			continue
		var ground := hit.position as Vector3
		for h: float in [0.0, 0.2, 0.45, 0.8, 1.2]:
			var edge := Vector3(c.x, top.y + h, c.z)
			var way := route(top, edge)
			if way.is_empty():
				continue
			if not _column_clear(edge, ground, r):
				continue
			# nota: perto do pedido, corda curta e sem subir muito acima da mao
			# corda esticada no ar (trecho horizontal) pesa mais: de preferencia desce rente a beira de onde o heroi esta
			var span := 0.0
			var lift := 0.0
			for i in range(1, way.size()):
				span += Vector2(way[i].x - way[i - 1].x, way[i].z - way[i - 1].z).length()
				lift = maxf(lift, way[i].y - top.y)
			var score := dw * 0.5 + span * 3.0 + lift * 2.0
			if score < best_d:
				best = {"edge": edge, "ground": ground, "way": way}
				best_d = score
			break
	return best


## Prumo livre para uma peca de raio r: centro e 4 bordas de `from` ate `to` (o fim e o chao, fica de fora).
func _column_clear(from: Vector3, to: Vector3, r: float) -> bool:
	var space := get_world_3d().direct_space_state
	for o: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + o, to + o + Vector3(0, 0.08, 0), 1))
		if not hit.is_empty():
			return false
	return true


## Raio no plano da peca (metade da maior medida horizontal das malhas).
static func piece_radius(n: Node3D) -> float:
	var box := AABB()
	var first := true
	var inv := Transform3D(n.global_basis.orthonormalized(), n.global_position).affine_inverse()
	var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for mi: Node in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b := (inv * m.global_transform) * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return 0.15 if first else clampf(maxf(box.size.x, box.size.z) * 0.5, 0.05, 0.6)


# ---------------------------------------------------------------- M6

## Folga do casco (m) para o BoatActor: raios na camada 1 (inclui as paredes WaterLimits, que contem o barco na bacia)
## a partir do centro, da proa e da popa. Descontado o raio do casco. Travado (atracado/rebocando): sem folga minima.
func boat_clearance(pos: Vector3) -> float:
	var boat := main.boat
	if boat.input_locked:
		return 1000.0
	var space := world.get_world_3d().direct_space_state
	var f := boat.forward()
	var best := 1000.0
	# Centro (meia boca do casco) e proa (estreita). A popa encosta no cais na atracacao (fica de fora de proposito).
	for o: Array in [[Vector3.ZERO, HULL], [f * 2.3, BOW_HULL]]:
		var p := pos + (o[0] as Vector3)
		p.y = pos.y + 0.3
		for i in 8:
			var d := Vector3(sin(i * TAU / 8.0), 0, cos(i * TAU / 8.0))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d * 7.0, 1))
			if not hit.is_empty():
				best = minf(best, p.distance_to(hit.position) - float(o[1]))
	return best


## G24c: folga que o BoatActor usa (clearance_func): a da camada 1 (boat_clearance) e a do que boia. Barcos parados,
## boias e bote nao estao na camada 1: o contato com eles e resolvido em _guard_boat_turn.
func boat_clearance_all(pos: Vector3) -> float:
	# so freia perto do que boia (o contato e resolvido por _guard_boat_turn, sem empurrao de volta que prende)
	return boat_clearance(pos)


# ---------------------------------------------------------------- G24c: o que boia na baia

## Capsulas no plano (x, z) do que boia e o barco nao pode atravessar: {a: Vector2, b: Vector2, r: float, id: String}.
## Barcos parados e boias do kit e do mundo, os barquinhos da festa e o bote (este no lugar de agora). O que fica a mais
## de FLOAT_NEAR m da agua da baia nao entra.
var _floaters: Array[Dictionary] = []
const FLOAT_KINDS := ["rowboat_a", "rowboat_b", "float_buoy"]
const FLOAT_PREFIX := ["wv3_buoy", "wv3_festa_boat"]


func floaters() -> Array[Dictionary]:
	if _floaters.is_empty() and world != null:
		var kit: Dictionary = world.layout.get("kit", {})
		for kind: String in FLOAT_KINDS:
			var mmi := world.get_node_or_null("Kit/" + kind) as MultiMeshInstance3D
			if mmi == null or mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			var box := mmi.multimesh.mesh.get_aabb()
			var rows: Array = kit.get(kind, [])
			for i in rows.size():
				var r: Array = rows[i]
				var b := Basis(Vector3.UP, deg_to_rad(float(r[3]))).scaled(Vector3.ONE * float(r[4]))
				_floaters.append(_capsule("kit:%s#%d" % [kind, i], Transform3D(b, Vector3(float(r[0]), float(r[1]), float(r[2]))), box))
		for k: String in world.props:
			for pre: String in FLOAT_PREFIX:
				if k.begins_with(pre):
					var n := world.props[k] as Node3D
					if n != null:
						_floaters.append(_capsule(k, n.global_transform, _local_box(n)))
	var out := _floaters.duplicate()
	var d := _dinghy()
	if d != null and d.is_visible_in_tree():
		out.append(_capsule("wv3_dinghy", d.global_transform, _local_box(d)))
	return out


## AABB das malhas no espaco do no.
static func _local_box(n: Node3D) -> AABB:
	var inv := n.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for mi: Node in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b := (inv * m.global_transform) * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Capsula no plano a partir de uma caixa local: eixo no lado mais comprido, raio = metade do lado curto.
static func _capsule(id: String, xf: Transform3D, box: AABB) -> Dictionary:
	var c := box.get_center()
	var sx := box.size.x * xf.basis.get_scale().x
	var sz := box.size.z * xf.basis.get_scale().z
	var ax := Vector3(1, 0, 0) if sx >= sz else Vector3(0, 0, 1)
	var r := minf(sx, sz) * 0.5
	var half := maxf(maxf(sx, sz) * 0.5 - r, 0.0)
	var dir := (xf.basis * ax).normalized()
	var wc := xf * c
	var a := wc - dir * half
	var b := wc + dir * half
	return {"id": id, "a": Vector2(a.x, a.z), "b": Vector2(b.x, b.z), "r": r}


## Casco do barco do jogador como capsula na pose (pos, heading).
func hull_capsule(pos: Vector3, heading: float) -> Dictionary:
	var boat := main.boat
	if _hull_box.size == Vector3.ZERO:
		var col := boat.find_child("Collision", true, false) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			var sz := (col.shape as BoxShape3D).size
			var lc := boat.to_local(col.global_position)
			_hull_box = AABB(lc - sz * 0.5, sz)
		else:
			_hull_box = AABB(Vector3(-1.1, -0.4, -3.0), Vector3(2.2, 0.8, 5.0))
	var xf := Transform3D(Basis(Vector3.UP, heading), pos)
	return _capsule("boat", xf, _hull_box)


var _hull_box: AABB = AABB()


## Menor folga (m) entre o casco na pose e o que boia (negativa = atravessando). `skip`: ids que nao contam.
## O casco e a caixa Body/Collision no plano (retangulo orientado); cada obstaculo e uma capsula.
func boat_gap(pos: Vector3, heading: float, skip: Array = []) -> float:
	hull_capsule(pos, heading)   # garante _hull_box
	var inv := Transform3D(Basis(Vector3.UP, heading), pos).affine_inverse()
	var lo := Vector2(_hull_box.position.x, _hull_box.position.z)
	var hi := Vector2(_hull_box.end.x, _hull_box.end.z)
	var best := 1000.0
	for f in floaters():
		if f["id"] in skip:
			continue
		var a3 := inv * Vector3((f["a"] as Vector2).x, 0, (f["a"] as Vector2).y)
		var b3 := inv * Vector3((f["b"] as Vector2).x, 0, (f["b"] as Vector2).y)
		best = minf(best, seg_rect(Vector2(a3.x, a3.z), Vector2(b3.x, b3.z), lo, hi) - float(f["r"]))
	return best


## Distancia do segmento a-b ao retangulo [lo, hi] (alinhado aos eixos); 0 se toca.
static func seg_rect(a: Vector2, b: Vector2, lo: Vector2, hi: Vector2) -> float:
	var r := Rect2(lo, hi - lo)
	if r.has_point(a) or r.has_point(b):
		return 0.0
	var c := [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
	var best := INF
	for i in 4:
		var p: Vector2 = c[i]
		var q: Vector2 = c[(i + 1) % 4]
		best = minf(best, seg_seg(a, b, p, q))
	return best


## Distancia entre os segmentos p1-q1 e p2-q2 no plano.
static func seg_seg(p1: Vector2, q1: Vector2, p2: Vector2, q2: Vector2) -> float:
	if _cross(p1, q1, p2, q2):
		return 0.0
	return minf(minf(_pt_seg(p1, p2, q2), _pt_seg(q1, p2, q2)), minf(_pt_seg(p2, p1, q1), _pt_seg(q2, p1, q1)))


static func _pt_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := 0.0 if ab.length_squared() < 1e-8 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _cross(p1: Vector2, q1: Vector2, p2: Vector2, q2: Vector2) -> bool:
	var d1 := (q1 - p1).cross(p2 - p1)
	var d2 := (q1 - p1).cross(q2 - p1)
	var d3 := (q2 - p2).cross(p1 - p2)
	var d4 := (q2 - p2).cross(q1 - p2)
	return d1 * d2 < 0.0 and d3 * d4 < 0.0


## G24c: folga do casco na camada 1 (rochas, cais, margem), sem as paredes invisiveis, na pose dada.
func _hull_free(pos: Vector3, heading: float) -> bool:
	var col := main.boat.find_child("Collision", true, false) as CollisionShape3D
	if col == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = col.shape
	var lx := main.boat.global_transform.affine_inverse() * col.global_transform
	q.transform = Transform3D(Basis(Vector3.UP, heading), pos) * lx
	q.transform.origin.y += 0.25   # o fundo raso sob a agua nao conta (nao aparece)
	q.collision_mask = 1
	for hit: Dictionary in world.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not _invisible_wall(hit):
			return false
	return true


## G24c: pose de atracacao ao lado do bote: na mesma distancia do bote que o marcador M6_DinghyApproach, girando ao
## redor do bote ate +-80 graus, a proa para o bote; a mais perto do marcador em que o casco fica livre (folga >= 0,3 m
## do que boia, sem tocar a camada 1) e o caminho ate ela tambem. [posicao, rumo]; sem pose livre, o marcador.
func dock_pose(from: Vector3, from_heading: float) -> Array:
	var mk := _mk(&"M6_DinghyApproach")
	var dn := _mk(&"M6_Dinghy")
	var rel := mk - dn
	rel.y = 0.0
	var start_gap := boat_gap(from, from_heading, ["wv3_dinghy"])
	var d0 := dn - mk
	var best: Array = [mk, atan2(-d0.x, -d0.z)]
	var best_score := -INF
	for deg: float in [0.0, 10.0, -10.0, 20.0, -20.0, 30.0, -30.0, 40.0, -40.0, 50.0, -50.0, 60.0, -60.0, 70.0, -70.0, 80.0, -80.0]:
		var p := dn + rel.rotated(Vector3.UP, deg_to_rad(deg))
		p.y = mk.y
		var d := dn - p
		var h := atan2(-d.x, -d.z)
		var ok := true
		var low := 1000.0
		for i in range(1, 11):
			var k := i / 10.0
			var q := from.lerp(p, k)
			var hh := lerp_angle(from_heading, h, k)
			var g := boat_gap(q, hh, ["wv3_dinghy"])
			low = minf(low, g)
			# (o barco pode chegar ja encostado em algo: no comeco basta nao piorar)
			if g < (0.3 if i == 10 else minf(0.05, start_gap - 0.005)) or not _hull_free(q, hh):
				ok = false
		var tow_ok := bool(tow_plan(p, h, _dinghy(), TOW_BACK, TOW_BACK - 1.0, Vector3(dn.x, _dinghy().global_position.y, dn.z) if _dinghy() != null else Vector3.INF)[3])
		if ok and tow_ok:
			return [p, h]
		# sem pose perfeita: a de maior folga no caminho (com recuo livre de preferencia)
		var score := low + (1.0 if tow_ok else 0.0)
		if score > best_score:
			best_score = score
			best = [p, h]
	return best


## G24c: o reboque recua o barco (e o bote atras da proa) RECUO m. Em vez de ir reto para tras (passava pelo meio dos
## barcos parados), escolhe o recuo mais reto em que o casco e o bote nao tocam nada em nenhum quadro (gira a popa para
## a agua livre). [destino do barco, rumo final, destino do bote]; sem saida livre, reto como antes.
func tow_plan(boat_pos: Vector3, heading: float, d: Node3D, dist: float = TOW_BACK, d_dist: float = TOW_BACK - 1.0,
		d_from: Vector3 = Vector3.INF) -> Array:
	var fwd := Vector3(-sin(heading), 0, -cos(heading))
	var dpos := d_from if d_from != Vector3.INF else (d.global_position if d != null else boat_pos)
	var best: Array = [boat_pos - fwd * dist, heading, dpos - fwd * d_dist if d != null else boat_pos, false]
	var best_low := -INF
	for deg: float in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0, 75.0, -75.0, 90.0, -90.0]:
		var dir := (-fwd).rotated(Vector3.UP, deg_to_rad(deg))
		var back := boat_pos + dir * dist
		var d_end := (dpos + dir * d_dist) if d != null else back
		var to_d := d_end - back
		var h_end := atan2(-to_d.x, -to_d.z) if d != null else heading
		var ok := true
		for i in range(1, 11):
			var k := i / 10.0
			var p := boat_pos.lerp(back, k)
			var hh := lerp_angle(heading, h_end, k)
			if boat_gap(p, hh, ["wv3_dinghy"]) < 0.15 or not _hull_free(p, hh):
				ok = false
				break
			if d != null:
				var dp := dpos.lerp(d_end, k)
				var dc := _capsule("wv3_dinghy", Transform3D(d.global_basis, dp), _local_box(d))
				for f in _floaters:
					if seg_seg(dc["a"], dc["b"], f["a"], f["b"]) - float(dc["r"]) - float(f["r"]) < 0.1:
						ok = false
						break
			if not ok:
				break
		if ok:
			return [back, h_end, d_end, true]
		var low := 1000.0
		for i in range(1, 11):
			var k := i / 10.0
			low = minf(low, boat_gap(boat_pos.lerp(back, k), lerp_angle(heading, h_end, k), ["wv3_dinghy"]))
		if low > best_low:
			best_low = low
			best = [back, h_end, d_end, false]
	return best


func _board() -> void:
	var boat := main.boat
	# G19 (sem clipe board_step): a Leme e depois o Pico dao um pulinho do cais para o conves (clipe `jump`), cada um no
	# lugar dele; so entao embarcam (antes iam para o barco na hora).
	for m: StringName in [&"pilot", &"climber"]:
		var a := main.actors[m] as MemberActor
		if a.global_position.distance_to(boat.to_global(BoatActor.CREW[m])) < 4.0:
			await _speech_gate()
			var s := _act_begin(a)
			if not await _hop_to(a, boat.to_global(BoatActor.CREW[m]), 0.45, 0.3, s):
				_act_end(a, s)
				return
			_act_end(a, s)
		a.ride(boat, BoatActor.CREW[m])
	(main.actors[&"pilot"] as MemberActor).set_accessory(&"Acc_LifeVest", true)
	sailing = true
	main.set_controlled(boat)
	main.camera_rig.set_view(BOAT_VIEW, boat.heading, BOAT_LOOK_Y)
	main.camera_rig.orbit_enabled = false
	main.camera_rig.follow(boat, true)
	main.say("ep01.bay.pilot.start")
	main.notify_mission(&"boat_boarded")


func _end_sailing() -> void:
	if main == null:
		return
	if sailing:
		sailing = false
		main.boat.input_locked = false
		main.camera_rig.orbit_enabled = true
		main.camera_rig.set_low_view(main.camera_rig.yaw)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_guard_boat_turn()


## G24c: contato do casco com o que boia (boias, barcos parados, bote). Em vez de travar (o BoatActor nao da re, e
## uma trava de giro deixava o barco preso de vez com a proa na boia), o casco DESLIZA: depois do passo do barco, se a
## folga ficou abaixo de TOUCH_GAP, ele e empurrado para fora, na direcao que separa os dois, ate a folga voltar. Assim
## acelerar contra a boia so encosta, e girar sempre solta (a proa escorrega pela boia), para qualquer lado.
const TOUCH_GAP := 0.03
## Teto do empurrao de saida por quadro (m), somando boia e cais: o barco escorrega, nao salta.
const PUSH_MAX := 0.05
## Perto do que boia (folga em m), de frente, a velocidade cai para CONTACT_SPEED (m/s: 2 cm por quadro a 60 Hz).
const APPROACH_SLOW := 0.6
const CONTACT_SPEED := 1.2


func _guard_boat_turn() -> void:
	if main == null or main.boat == null or not sailing or main.boat.input_locked:
		_prev_heading = NAN
		return
	var boat := main.boat
	# deslocamento maximo da correcao neste quadro (o resto fica para o proximo); PUSH_MAX e por quadro de 1/60 s
	var budget := PUSH_MAX * clampf(get_physics_process_delta_time() * 60.0, 1.0, 10.0)
	# chegando perto de frente: o barco perde o embalo antes de encostar (a correcao de 4 cm/quadro da conta do resto)
	var near := boat_gap(boat.global_position, boat.heading)
	if near < APPROACH_SLOW:
		var nn := _separation(boat.global_position, boat.heading)
		if nn != Vector3.ZERO and (boat.forward().dot(nn) < -0.2 or near < 0.0):
			boat.speed = minf(boat.speed, CONTACT_SPEED)
	# cais e margem (camada 1): o giro encostado podia enfiar a quina; sai pela normal do contato
	var col := boat.find_child("Collision", true, false) as CollisionShape3D
	if col != null:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = col.shape
		q.collision_mask = 1
		var lx := boat.global_transform.affine_inverse() * col.global_transform
		var space := world.get_world_3d().direct_space_state
		for i in 20:
			if budget <= 0.0001:
				break
			q.transform = Transform3D(Basis(Vector3.UP, boat.heading), boat.global_position) * lx
			q.transform.origin.y += 0.25
			var ex: Array[RID] = []
			for h: Dictionary in space.intersect_shape(q, 8):
				if _invisible_wall(h):
					ex.append(h["rid"])
			q.exclude = ex
			var info := space.get_rest_info(q)
			if info.is_empty():
				break
			var n := info["normal"] as Vector3
			n.y = 0.0
			if n.length() < 0.1:
				break
			var st := minf(0.02, budget)
			boat.global_position += n.normalized() * st
			budget -= st
			if boat.forward().dot(n) < 0.0:
				boat.speed = minf(boat.speed, 0.5)
	for i in 40:
		if budget <= 0.0001:
			break
		var gap := boat_gap(boat.global_position, boat.heading)
		if gap >= TOUCH_GAP:
			break
		var n := _separation(boat.global_position, boat.heading)
		if n == Vector3.ZERO:
			break
		var step := minf(maxf(TOUCH_GAP - gap, 0.01), budget)
		boat.global_position += n * step
		if not _hull_free(boat.global_position, boat.heading):
			# espremido entre a boia e a margem: nao empurra para dentro da margem; o passo deste quadro (giro e
			# avanco) nao vale, se o quadro anterior estava livre
			boat.global_position -= n * step
			if not is_nan(_prev_heading) and _prev_pos.distance_to(boat.global_position) < 0.2:
				boat.global_position = _prev_pos
				boat.heading = _prev_heading
				boat.rotation.y = boat.heading
				boat.speed = 0.0
			break
		budget -= step
		if boat.forward().dot(n) < 0.0:
			boat.speed = minf(boat.speed, 0.5)   # bateu de frente: perde o embalo
	# preso (acelerador ou leme acionados e ~1,5 s sem andar nem girar, ex.: espremido entre a boia e a margem): o barco
	# recua devagar (ou desliza de lado) para fora da quina, sem passar do teto do quadro. Qualquer leme solta.
	var dt := get_physics_process_delta_time()
	var trying := absf(boat.throttle) > 0.05 or absf(boat.steer) > 0.05
	if trying and _stuck_from != Vector3.INF and boat.global_position.distance_to(_stuck_from) < STUCK_MOVE \
			and absf(wrapf(boat.heading - _stuck_h, -PI, PI)) < STUCK_TURN:
		_stuck_t += dt
	else:
		_stuck_t = 0.0
		_stuck_from = boat.global_position
		_stuck_h = boat.heading
	if _stuck_t > STUCK_S:
		_backing = BACK_S
		_stuck_t = 0.0
	if _backing > 0.0:
		_backing -= dt
		var step := minf(budget, BACK_SPEED * dt)
		var back := -boat.forward()
		var side := Vector3(-back.z, 0, back.x)
		for d: Vector3 in [back, (back + side).normalized(), (back - side).normalized(), side, -side]:
			var p := boat.global_position + d * step
			if _hull_free(p, boat.heading) and boat_gap(p, boat.heading) >= minf(boat_gap(boat.global_position, boat.heading), TOUCH_GAP):
				boat.global_position = p
				budget -= step
				break
		boat.speed = 0.0
		_stuck_from = boat.global_position
		_stuck_h = boat.heading
	# giro que enfia a quina na margem alem do que a correcao do quadro tira: o giro deste quadro nao vale (o outro
	# lado e o motor continuam livres)
	if not is_nan(_prev_heading) and not _hull_free(boat.global_position, boat.heading) \
			and _hull_free(boat.global_position, _prev_heading):
		boat.heading = _prev_heading
		boat.rotation.y = boat.heading
	_prev_heading = boat.heading
	_prev_pos = boat.global_position


var _prev_heading := NAN
var _prev_pos := Vector3.ZERO
var _stuck_t := 0.0
var _stuck_from := Vector3.INF
var _stuck_h := 0.0
var _backing := 0.0
## Preso: STUCK_S s andando menos que STUCK_MOVE m e girando menos que STUCK_TURN rad, com comando: recua BACK_S s a
## BACK_SPEED m/s (dentro do teto do quadro).
const STUCK_S := 1.2
const STUCK_MOVE := 0.15
const STUCK_TURN := 0.15
const BACK_S := 1.2
const BACK_SPEED := 1.0


## Direcao (plano) que afasta o casco do que boia mais perto: do ponto mais perto do obstaculo ao eixo do casco.
func _separation(pos: Vector3, heading: float) -> Vector3:
	var h := hull_capsule(pos, heading)
	var best := INF
	var out := Vector3.ZERO
	for f in floaters():
		var g := seg_seg(h["a"], h["b"], f["a"], f["b"])
		if g < best:
			best = g
			var pf := _closest_on(f["a"], f["b"], h["a"], h["b"])
			var ph := _closest_on(h["a"], h["b"], pf, pf)
			var d := ph - pf
			if d.length() < 0.001:
				d = Vector2(pos.x, pos.z) - pf
			d = d.normalized()
			out = Vector3(d.x, 0, d.y)
	return out


## Ponto do segmento a-b mais perto do segmento p-q (amostrado).
static func _closest_on(a: Vector2, b: Vector2, p: Vector2, q: Vector2) -> Vector2:
	var best := a
	var bd := INF
	for i in 21:
		var c := a.lerp(b, i / 20.0)
		var d := _pt_seg(c, p, q)
		if d < bd:
			bd = d
			best = c
	return best


func _process(delta: float) -> void:
	super._process(delta)
	if main != null and main.controlled_node == main.boat and sailing:
		main.camera_rig.yaw = lerp_angle(main.camera_rig.yaw, main.boat.heading, clampf(delta * 2.5, 0.0, 1.0))


## Atracacao assistida: nos metros finais o barco desliza sozinho ate encostar no bote (sem reinicio, sem castigo).
func _assisted_docking() -> void:
	var boat := main.boat
	_set_busy(true)
	boat.input_locked = true
	boat.speed = 0.0
	var dinghy := _mk(&"M6_Dinghy")
	# G24c: encosta numa pose em que o casco nao toca nada (no marcador a popa ficava dentro do barco parado rowboat_b)
	var pose := dock_pose(boat.global_position, boat.heading)
	var to: Vector3 = pose[0]
	var want: float = pose[1]
	var from_heading := boat.heading
	var tw := boat.create_tween().set_parallel(true)
	tw.tween_property(boat, "global_position", Vector3(to.x, boat.global_position.y, to.z), DOCK_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float) -> void: boat.heading = lerp_angle(from_heading, want, t), 0.0, 1.0, DOCK_TIME)
	# G19: a Leme gira o leme para o lado da curva durante a atracacao (steer_left/steer_right)
	var pilot := main.actors[&"pilot"] as MemberActor
	var turn: StringName = &"steer_left" if wrapf(want - from_heading, -PI, PI) > 0.0 else &"steer_right"
	if pilot != null and pilot.model != null and pilot.model.has_animation(turn):
		pilot.play_action(turn, pilot.model.animation_length(turn) / DOCK_TIME)
	await tw.finished
	if not is_inside_tree():
		return
	(spots[&"rope"] as Ep01Interactable).global_position = boat.global_position + boat.forward() * 1.2
	_set_busy(false)
	main.notify_mission(&"dinghy_reached")


## G24b: a corda sai do cunho da proa (RopeBow, no conves) e passa por cima da roda de proa ate `end`: dobra no bico do
## casco (frente da malha do barco, um pouco acima do cunho) em vez de atravessar a proa. O casco nao esta na camada 1.
func _bow_path(bow: Vector3, end: Vector3) -> PackedVector3Array:
	var boat := main.boat
	var lb := boat.to_local(bow)
	# (sai do cunho para cima e passa ao lado do mastro da luz de proa, que fica no eixo do barco)
	var tip := boat.to_global(Vector3(BOW_SIDE, lb.y + 0.32, _stem_z()))
	var lift := boat.to_global(Vector3(BOW_SIDE, lb.y + 0.28, lb.z))
	var le := boat.to_local(end)
	if le.z > _stem_z() + 0.05:
		# a ponta ainda esta sobre o conves (comeco do arremesso): sobe do cunho antes de ir a mao
		# (por cima da cabine e da borda: dobra no alto entre o cunho e a mao)
		var up := bow + Vector3(0, 0.3, 0)
		var mid := up.lerp(end, 0.5)
		mid.y = maxf(up.y, end.y) + 0.45
		return PackedVector3Array([bow, up, mid, end])
	return PackedVector3Array([bow, lift, tip, end])


var _stem_cache: float = INF
## G24b: desvio lateral da corda na proa (m), ao lado do mastro da luz de proa.
const BOW_SIDE := 0.12


## G24b: a corda amarra na ponta do bote mais perto do barco, por cima da borda (antes ia ao meio do bote, por dentro
## da borda).
func _dinghy_tie(d: Node3D) -> Vector3:
	var z := d.global_basis.z.normalized()
	var tip := main.boat.to_global(Vector3(0, 0, _stem_z()))
	var p1 := d.global_position - z * 1.1 + Vector3(0, 0.45, 0)
	var p2 := d.global_position + z * 1.1 + Vector3(0, 0.45, 0)
	return p1 if p1.distance_to(tip) < p2.distance_to(tip) else p2


## Bico da proa no espaco do barco (menor z das malhas do modelo; a frente e -Z).
func _stem_z() -> float:
	if _stem_cache != INF:
		return _stem_cache
	var boat := main.boat
	var z := 0.0
	var inv := boat.global_transform.affine_inverse()
	for mi: Node in boat.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var b := (inv * m.global_transform) * m.mesh.get_aabb()
		z = minf(z, b.position.z)
	_stem_cache = z - 0.15
	return _stem_cache


func _throw_rope_and_tow(a: MemberActor) -> void:
	var boat := main.boat
	var d := _dinghy()
	await _speech_gate()
	var s := _act_begin(a)
	var bow := boat.global_position + boat.forward() * 2.6 + Vector3(0, 0.6, 0)
	var bow_node := boat.find_child("RopeBow", true, false) as Node3D
	if bow_node != null:
		bow = bow_node.global_position
	var tie := _dinghy_tie(d) if d != null else _mk(&"M6_Dinghy") + Vector3(0, 0.3, 0)
	# G19: o Pico gira o rolo de corda e lanca (throw_rope); a ponta sai da mao no instante do lancamento (0,74 s do
	# clipe) e voa em arco ate o bote; a outra ponta fica presa na proa.
	_rope = Ep01V3Pieces.rope(_root)
	if a != null:
		a.face_now(_mk(&"M6_Dinghy"))
		if _rope.get_meta(&"final_rope", false):
			_rope.set("coiled", true)
			_take(a, _rope, false, Transform3D(Basis(), Vector3(0, -0.08, 0)))
		var L := _clip(a, &"throw_rope", 1.0)
		if not await _wait(L * (0.74 / 1.2), s):
			_act_end(a, s)
			return
		var hand := _rope.global_position
		_rope.reparent(_root, true)
		_rope.remove_meta(&"in_hand")
		carried = null
		carrier = null
		a.hands = &""
		if _rope.get_meta(&"final_rope", false):
			_rope.set("coiled", false)
		if not await _over(0.4, s, func(k: float) -> void:
			if is_instance_valid(_rope):
				var e := hand.lerp(tie, k)
				e.y += 1.2 * 4.0 * k * (1.0 - k)
				_aim_rope_path(_bow_path(bow, e))):
			_act_end(a, s)
			return
	_aim_rope_path(_bow_path(bow, tie))
	FeedbackFx.sparkle(world, tie)
	var cv := StoryFigure.visual(captain)
	if cv != null and cv.has_animation(&"thanks"):
		cv.play(&"thanks")
	main.say("ep01.bay.climber.throw_rope")
	main.say("ep01.bay.captain.thanks_tow")
	# no reboque o Pico puxa a corda (pull_rope) e a Leme pilota (steer_*)
	if a != null:
		_clip(a, &"pull_rope", 1.6 / TOW_TIME)
	var pilot := main.actors[&"pilot"] as MemberActor
	if pilot != null and pilot.model != null and pilot.model.has_animation(&"steer_left"):
		pilot.play_action(&"steer_left", pilot.model.animation_length(&"steer_left") / TOW_TIME)
	# Reboque curto: o barco recua e o bote desencalha atras dele; depois corte para o cais (a volta inteira nao aparece).
	# G24c: recuo que nao passa pelos barcos parados (tow_plan); a popa gira para a agua livre e a proa segue o bote.
	var plan := tow_plan(boat.global_position, boat.heading, d)
	var b0 := boat.global_position
	var h0 := boat.heading
	var d0 := d.global_position if d != null else Vector3.ZERO
	var tw := boat.create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void:
		boat.global_position = b0.lerp(plan[0] as Vector3, k)
		boat.heading = lerp_angle(h0, float(plan[1]), k)
		if d != null:
			d.global_position = d0.lerp(plan[2] as Vector3, k), 0.0, 1.0, TOW_TIME).set_trans(Tween.TRANS_SINE)
	var follow := func(_t: float) -> void:
		if is_instance_valid(_rope) and bow_node != null and d != null:
			_aim_rope_path(_bow_path(bow_node.global_position, _dinghy_tie(d)))
		if d != null and captain.visible:
			captain.global_position = d.global_position + Vector3(0, 0.25, 0)
	tw.tween_method(follow, 0.0, 1.0, TOW_TIME)
	await tw.finished
	if not is_inside_tree():
		_act_end(a, s)
		return
	await _cut(_land_on_dock)
	if not is_inside_tree() or s != _hop_serial:
		_act_end(a, s)
		return
	main.say("ep01.bay.captain.pup_lighthouse")
	_act_end(a, s)
	main.notify_mission(&"rope_thrown")


## Volta do reboque (dentro do corte): barco no cais, bote amarrado ao lado, trio no cais junto do capitao.
func _land_on_dock() -> void:
	var boat := main.boat
	var berth := world.marker(&"M6_BoatStart")
	boat.place(berth.global_position, berth.global_rotation.y)
	_dinghy_docked()
	# G19: a corda do reboque fica: amarrada da proa do bote a estaca do cais (antes sumia no corte)
	_free_rope()
	var land := points[&"DockLanding"] as Vector3
	for m: StringName in [&"pilot", &"climber"]:
		(main.actors[m] as MemberActor).dismount(land + (Ep01V3Main.TRIO_OFFSETS[m] as Vector3) + Vector3(0, 0.05, 0))
	(main.actors[&"tracker"] as MemberActor).teleport(land + Vector3(0, 0.05, 0))
	(main.actors[&"pilot"] as MemberActor).set_accessory(&"Acc_LifeVest", false)
	captain.visible = true
	captain.global_position = _mk(&"M8_CaptainDock")
	StoryFigure.face(captain, land)
	sailing = false
	main.camera_rig.orbit_enabled = true
	boat.input_locked = false
	main.set_controlled(main.actors[main.active_member])
	main.camera_rig.set_low_view(main.camera_rig.yaw)
	main.camera_rig.follow(main.controlled_node, true)


## Corte curto com escurecer/clarear (PROVISORIO). Sem movimento reduzido: o mesmo corte, so mais rapido.
func _cut(during: Callable) -> void:
	var t := FADE_TIME * (0.5 if Options.reduced_motion() else 1.0)
	var tw := _fade.create_tween()
	tw.tween_property(_fade, "color:a", 1.0, t)
	await tw.finished
	if not is_inside_tree():
		return
	during.call()
	var tw2 := _fade.create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, t)
	await tw2.finished


# ---------------------------------------------------------------- M7

func _rescue_pup(a: MemberActor) -> void:
	if a == null:
		return
	await _speech_gate()
	var s := _act_begin(a)
	# G19 (M7): a lente vai para o encaixe na parede do farol, junto a galeria (place_high), e a luz acende. A lanterna
	# fica 9 m acima da galeria (LANTERN_Y 16,75 x galeria 7,8), fora do alcance do Pico: o encaixe e o ponto alcancavel.
	if carried != null and carried.get_meta(&"lens", false) and carrier == a:
		var mxf := lens_mount_xf()
		var mount := Ep01V3Pieces.final(_root, "lens_mount", "LensMount")
		if mount != null:
			mount.global_transform = mxf
		var stand := mxf.origin + mxf.basis.z * (0.12 + LENS_REACH)
		stand.y = a.global_position.y
		if not await _step_walk(a, stand, s):
			_act_end(a, s)
			return
		a.face_now(mxf.origin)
		var L := _clip(a, &"place_high", 1.3)
		if not await _wait(L * 0.5, s):
			_act_end(a, s)
			return
		var lens := carried
		if not await _put(lens, _root, mxf * Transform3D(LENS_UPRIGHT, Vector3(0, 0, 0.12)) * Transform3D(Basis(), -LENS_CENTER), 0.1, s):
			_act_end(a, s)
			return
		lens.set_meta(&"mounted", true)
		if not await _wait(L * 0.5, s):
			_act_end(a, s)
			return
	world.set_beam(true)
	if world.lantern != null:
		FeedbackFx.sparkle(world, world.lantern.global_position + Vector3(0, 0.6, 0))
	await main.say_and_wait("ep01.lighthouse.climber.pup_safe")
	# O filhote desce na corda, mao a mao, ate o pe da escada (fica pendurado na ponta; sem pose de arnes no modelo).
	a.face_now(pup.global_position)
	var foot := points[&"StairFoot"] as Vector3
	if not await _lower_on_rope(a, pup, _floor_at(foot + Vector3(0.8, 0.3, 0.4)), s):
		_act_end(a, s)
		return
	# G24b: a corda desce a prumo da beira da galeria (antes cruzava a torre ate o pe da escada); no chao o filhote
	# solta e corre em volta da torre ate o pe da escada.
	if not await _pup_run_to(foot + Vector3(0.8, 0.0, 0.4), s):
		_act_end(a, s)
		return
	main.notify_mission(&"pup_rescued")
	if not await _climb_chain(a, [_mk(&"M7_Landing_3"), _mk(&"M7_Landing_2"), _mk(&"M7_Landing_1"), _mk(&"M7_StairBase"),
			_mk(&"M7_StairStep"), points[&"StairFoot"]], s):
		_act_end(a, s)
		return
	_act_end(a, s)


## G24b: o filhote corre pelo chao em arco ao redor da torre (centro TOWER_XZ) ate `to`.
func _pup_run_to(to: Vector3, serial: int) -> bool:
	var from := pup.global_position
	var c := Vector3(TOWER_XZ.x, from.y, TOWER_XZ.y)
	var r0 := Vector2(from.x - c.x, from.z - c.z)
	var r1 := Vector2(to.x - c.x, to.z - c.z)
	if r0.distance_to(r1) < 0.5:
		return true
	var a0 := r0.angle()
	var da := wrapf(r1.angle() - a0, -PI, PI)
	var steps := maxi(2, int(absf(da) / 0.25))
	var pts := PackedVector3Array()
	for i in steps + 1:
		var k := float(i) / steps
		var rad := lerpf(r0.length(), r1.length(), k)
		var ang := a0 + da * k
		pts.append(_ground(Vector3(c.x + cos(ang) * rad, from.y + 0.5, c.z + sin(ang) * rad)))
	var L := 0.0
	for i in range(1, pts.size()):
		L += pts[i - 1].distance_to(pts[i])
	var cv := StoryFigure.visual(pup)
	if cv != null and cv.has_animation(&"run"):
		cv.play(&"run")
	var ok := await _over(L / PUP_RUN_MPS, serial, func(k: float) -> void:
		if not is_instance_valid(pup):
			return
		var d := k * L
		for i in range(1, pts.size()):
			var seg := pts[i - 1].distance_to(pts[i])
			if d <= seg or i == pts.size() - 1:
				var p := pts[i - 1].lerp(pts[i], clampf(d / maxf(seg, 0.001), 0.0, 1.0))
				StoryFigure.face(pup, p + (pts[i] - pts[i - 1]))
				pup.global_position = p
				return
			d -= seg)
	if cv != null and cv.has_animation(&"idle"):
		cv.play(&"idle")
	return ok


## Encaixe da lente na parede da torre, na altura da mao erguida (place_high) acima do piso da galeria; frente = para fora.
func lens_mount_xf() -> Transform3D:
	var g := _mk(&"M7_Gallery")
	var center := Vector3(31.0, g.y, -24.0)
	var out := g - center
	out.y = 0.0
	out = out.normalized()
	var h := g + Vector3(0, LENS_HEIGHT, 0)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h, h - out * 3.0, 1))
	var wall: Vector3 = hit.position if not hit.is_empty() else h - out * 0.45
	return Transform3D(Basis(out.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, out), wall)


## Rastro acha a lente: examina (inspect), abaixa e pega com as duas maos (pick_up); fica com ela (nada some).
func _act_find_lens(a: MemberActor) -> void:
	var src := world.props.get("wv3_lens") as Node3D
	if a == null or src == null:
		return
	await _speech_gate()
	var s := _act_begin(a)
	a.face_now(src.global_position)
	if not await _wait(_clip(a, &"inspect", 1.8), s):
		_act_end(a, s)
		return
	var L := _clip(a, &"pick_up", 1.0)
	if not await _wait(L * 0.5, s):
		_act_end(a, s)
		return
	# a lente do mundo vira peca da missao no mesmo lugar (o mundo do art3d nao e alterado; so a visibilidade)
	var lens := src.duplicate() as Node3D
	lens.name = "Lens"
	_root.add_child(lens)
	lens.global_transform = src.global_transform
	src.visible = false
	lens.set_meta(&"lens", true)
	_take(a, lens, true, Transform3D(LENS_UPRIGHT, -(LENS_UPRIGHT * LENS_CENTER)))
	if not await _wait(L * 0.5, s):
		_act_end(a, s)
		return
	_rest(a)
	_act_end(a, s)


## Entrega de mao para mao (Rastro -> Pico): os dois de frente, quem da estende (place_low) e a peca passa para as maos
## de quem recebe no alto do gesto.
func _give(from: MemberActor, to: MemberActor, serial: int) -> bool:
	if from == null or to == null or carried == null:
		return true
	var s2 := _act_begin(from)
	var meet := to.global_position + to.facing() * 0.55
	meet.y = from.global_position.y
	if from.global_position.distance_to(meet) > 4.0:
		from.teleport(to.global_position - to.facing() * 1.2)   # longe (fora do quadro): chega perto antes
	if not await _step_walk(from, meet, serial):
		_act_end(from, s2)
		return false
	from.face_now(to.global_position)
	to.face_now(from.global_position)
	var L := _clip(from, &"place_low", 1.3)
	if not await _wait(L * 0.45, serial):
		_act_end(from, s2)
		return false
	var piece := carried
	from.hands = &""
	_take(to, piece, true, piece.transform)
	if not await _wait(L * 0.55, serial):
		_act_end(from, s2)
		return false
	_rest(to)
	_act_end(from, s2)
	return true


## Bussola da Leme: cada aperto gira a lanterna para o proximo barquinho apagado e o acende (4 no total).
func _aim_next(a: MemberActor) -> void:
	if _lit >= FESTA_BOATS.size():
		return
	await _speech_gate()
	var s := _act_begin(a)
	# G19 (sem clipe hold_compass): a Leme pega a bussola de mao (pick_up) e segura a frente (carry_idle); cada "agir"
	# ela gira o corpo para o barquinho e a lanterna acompanha. No fim devolve a bussola a rosa (pick_up ao contrario).
	if a != null and _lit == 0 and carried == null and is_instance_valid(_hand_compass):
		a.face_now(_hand_compass.global_position)
		var L := _clip(a, &"pick_up", 1.0)
		if not await _wait(L * 0.5, s):
			_act_end(a, s)
			return
		_take(a, _hand_compass, true, _box_local(_hand_compass))
		if not await _wait(L * 0.5, s):
			_act_end(a, s)
			return
	if a != null:
		var want := _mk(FESTA_BOATS[_lit]) - a.global_position
		var y0 := a.visual().rotation.y
		var y1 := atan2(-want.x, -want.z)
		_rest(a)
		if not await _over(0.3, s, func(k: float) -> void:
			if is_instance_valid(a):
				a.visual().rotation.y = lerp_angle(y0, y1, k)):
			_act_end(a, s)
			return
	if _lit == 0:
		main.say("ep01.lighthouse.pilot.aim")
	var i := _lit
	_aim_lantern(i, 0.6)
	Ep01V3Pieces.light_boat_icon(_icons[i], true)
	FeedbackFx.ring(world, _mk(FESTA_BOATS[i]) + Vector3(0, 1.4, 0))
	_lit += 1
	main.notify_mission(&"boat_lit")
	if _lit == FESTA_BOATS.size():
		main.say("ep01.lighthouse.pup.horn")
		if pup != null:
			var cv := StoryFigure.visual(pup)
			if cv != null and cv.has_animation(&"wave"):
				cv.play(&"wave")
		if a != null and carried == _hand_compass and _hand_compass != null:
			var L2 := _clip(a, &"pick_up", 1.2, true)
			if not await _wait(L2 * 0.5, s):
				_act_end(a, s)
				return
			if not await _put(_hand_compass, _root, rest_xf(_hand_compass, _compass_spot(), 0.0), 0.1, s):
				_act_end(a, s)
				return
			if not await _wait(L2 * 0.4, s):
				_act_end(a, s)
				return
	if not await _wait(0.6, s):   # a lanterna termina de girar (0,6 s)
		_act_end(a, s)
		return
	_act_end(a, s)


## Lanterna do farol (frente = -Z local) virada para o barquinho `i`.
func _aim_lantern(i: int, t: float) -> void:
	var lan := world.lantern
	if lan == null:
		return
	var d := _mk(FESTA_BOATS[i]) - lan.global_position
	var yaw := atan2(-d.x, -d.z)
	if t <= 0.0:
		lan.rotation.y = yaw
	else:
		var from := lan.rotation.y
		lan.create_tween().tween_method(func(k: float) -> void: lan.rotation.y = lerp_angle(from, yaw, k), 0.0, 1.0, t)
	if _root != null:
		for c in _root.find_children("Needle", "", true, false):
			(c as Node3D).rotation.y = yaw


func lantern_yaw_to(i: int) -> float:
	var d := _mk(FESTA_BOATS[i]) - world.lantern.global_position
	return atan2(-d.x, -d.z)


func lit_count() -> int:
	return _lit


## Emblemas achados por heroi (tela final): heroi -> [achados, total].
func emblems_by_hero(missions: Array[Mission]) -> Dictionary:
	var out := {&"tracker": [0, 0], &"climber": [0, 0], &"pilot": [0, 0]}
	for m in missions:
		for e: StringName in m.emblems:
			var h: StringName = EMBLEM_HERO.get(e, &"")
			if out.has(h):
				var row: Array = out[h]
				row[1] += 1
				if e in m.found_emblems:
					row[0] += 1
	return out
