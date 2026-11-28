extends SceneTree
## RB-R1 G28 (art3d): capturas do ESTUDO de arvores na vila v3 real, com a camera do jogo (CameraRig: 1,95 m de
## altura, 4,1 m atras, olhando 1,08 m acima do heroi, FOV 50). NAO muda o jogo: o GLB do estudo e lido em tempo de
## execucao (GLTFDocument) de source_art/studies/g28/g28_trees.glb e os materiais vem da biblioteca (WV2Materials) pelo
## nome; as arvores atuais do kit so sao escondidas ou trocadas NESTA cena, em memoria.
## Uso (Linux, Vulkan por software):
##   xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##     --script res://../source_art/studies/g28/capture_g28.gd -- --out=/abs/dir [--only=prefixo]
## PROVISORIO / ESTUDO.

const WORLD := "res://worlds/village_v3/village_world.tscn"
const KIT := "res://assets/models/environment_v2/wv2_kit.glb"
const HERO := "res://lookdev/%s_v2_model.tscn"
const OFFSET := Vector3(0, 1.95, 4.1)
const LOOK_Y := 1.08
const OPTS := ["A", "B", "C"]
const KIT_TREES := ["tree_a", "tree_b", "tree_c"]

var out_dir := ""
var only := ""
var world: VillageWorld
var cam: Camera3D
var meshes: Dictionary = {}   # "A_G" ... e "cur_a", "cur_b", "cur_c"
var extra: Array[Node] = []
var perf_lines: PackedStringArray = []
var trio_g := Vector3.ZERO


func _initialize() -> void:
	RenderingServer.set_debug_generate_wireframes(true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _load_meshes() -> void:
	var glb := ProjectSettings.globalize_path("res://").path_join("../source_art/studies/g28/g28_trees.glb").simplify_path()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(glb, st)
	if err != OK:
		push_error("G28: GLB nao abriu: %s (%d)" % [glb, err])
		quit(1)
		return
	var sc := doc.generate_scene(st)
	for n in sc.find_children("g28_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		# LOD automatico como o importador da Godot faz no wv2_kit.glb (o GLB lido em tempo de execucao nao traz LOD;
		# sem isto a comparacao de custo com o kit atual seria injusta)
		var im := ImporterMesh.new()
		for s in mi.mesh.get_surface_count():
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s), [], {}, mi.mesh.surface_get_material(s))
		im.generate_lods(25.0, 60.0, [])
		meshes[String(mi.name).trim_prefix("g28_")] = WV2Materials.baked_mesh(im.get_mesh())
	sc.free()
	var kit := (load(KIT) as PackedScene).instantiate()
	for k in KIT_TREES:
		var mi2 := kit.find_child("kit_" + k, true, false) as MeshInstance3D
		meshes["cur_" + k.trim_prefix("tree_")] = WV2Materials.baked_mesh(mi2.mesh)
	kit.free()
	for k: String in meshes:
		var m := meshes[k] as Mesh
		var tris := 0
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var mats := []
		for s in m.get_surface_count():
			mats.append(m.surface_get_material(s).resource_name if m.surface_get_material(s) != null else "-")
		print("[G28] malha %s tris=%d superficies=%d aabb=%s mats=%s" % [k, tris, m.get_surface_count(), m.get_aabb().size, mats])


func _ground(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, z), Vector3(x, -5.0, z), 1)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


func _tree(key: String, x: float, z: float, ry := 0.0, s := 1.0, y := INF) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = meshes[key]
	root.add_child(mi)
	mi.global_position = Vector3(x, _ground(x, z) if y == INF else y, z)
	mi.rotation.y = deg_to_rad(ry)
	mi.scale = Vector3.ONE * s
	extra.append(mi)
	return mi


func _hero(id: String, x: float, z: float, face: Vector3) -> Node3D:
	var h := (load(HERO % id) as PackedScene).instantiate() as Node3D
	root.add_child(h)
	h.global_position = Vector3(x, _ground(x, z), z)
	h.look_at(Vector3(face.x, h.global_position.y, face.z), Vector3.UP, false)
	var vis := h.get_node_or_null("Model") as CharacterVisual
	if vis != null:
		vis.play(&"idle")
	extra.append(h)
	return h


## Camera do jogo atras de um ponto (heroi) olhando na direcao `yaw` (graus; 0 = olhando para -Z).
func _game_cam(target: Vector3, yaw: float, pitch_up := 0.0) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	cam.global_position = target + b * (OFFSET + Vector3(0, pitch_up, 0))
	cam.look_at(target + Vector3(0, LOOK_Y, 0), Vector3.UP)
	cam.fov = 50.0


func _clear() -> void:
	for n in extra:
		if is_instance_valid(n):
			n.queue_free()
	extra.clear()
	await process_frame


func _kit_trees(mode: String) -> void:
	## mode: "cur" (kit atual), "hide", ou "A"/"B"/"C" (troca a malha das 321 instancias pela opcao: a e b -> G, c -> M)
	for k in KIT_TREES:
		var mmi := world.get_node("Kit/" + k) as MultiMeshInstance3D
		mmi.visible = mode != "hide"
		if mode == "cur":
			mmi.multimesh.mesh = meshes["cur_" + k.trim_prefix("tree_")]
		elif mode in OPTS:
			mmi.multimesh.mesh = meshes[mode + ("_M" if k == "tree_c" else "_G")]


func _night(on: bool) -> void:
	world.set_night(on)
	await _wait(0.3)


func _shot(n: String) -> void:
	await _wait(0.6)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	var line := "[G28] shot %s draw_calls=%d primitives=%d objects=%d" % [n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)]
	print(line)
	perf_lines.append(line)


func _want(n: String) -> bool:
	if only == "":
		return true
	for o in only.split(","):
		if n.begins_with(o):
			return true
	return false


# ------------------------------------------------------------------ tomadas
## Trio na margem (campo aberto perto do caminho), arvores G e M atras, de dia e de noite.
const TRIO_P := Vector3(-1.0, 0, 11.8)
const TRIO_YAW := 15.0


## Ponto no chao a `f` m a frente (na direcao da camera do trio) e `r` m a direita do TRIO_P.
func _at(f: float, r: float) -> Vector2:
	var b := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
	var p := TRIO_P + b * Vector3(r, 0, -f)
	return Vector2(p.x, p.z)


func _trio_set(key_g: String, key_m: String) -> void:
	var c := TRIO_P
	var pg := _at(3.4, -2.6)
	var pm := _at(2.6, 2.4)
	_tree(key_g, pg.x, pg.y, 20.0)
	_tree(key_m, pm.x, pm.y, 140.0)
	var b := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
	var camp := c + b * OFFSET
	_hero("rastro", c.x, c.z, camp)
	var pp := _at(-0.25, -0.9)
	var pl := _at(-0.2, 0.9)
	_hero("pico", pp.x, pp.y, camp)
	_hero("leme", pl.x, pl.y, camp)


func _run() -> void:
	world = (load(WORLD) as PackedScene).instantiate() as VillageWorld
	root.add_child(world)
	current_scene = world
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 600.0
	root.add_child(cam)
	cam.current = true
	root.get_viewport().msaa_3d = Viewport.MSAA_4X
	await _wait(0.5)
	await physics_frame
	await physics_frame
	_load_meshes()
	trio_g = Vector3(TRIO_P.x, _ground(TRIO_P.x, TRIO_P.z), TRIO_P.z)

	# 1. ao lado do trio, dia e noite (kit de arvores escondido para nao misturar)
	for o: String in OPTS + ["atual"]:
		var n: String = "trio_" + o
		if not _want(n):
			continue
		_kit_trees("hide")
		if o == "atual":
			_trio_set("cur_a", "cur_c")
		else:
			_trio_set(o + "_G", o + "_M")
		_game_cam(trio_g, TRIO_YAW, 0.0)
		cam.look_at(trio_g + Vector3(0, 2.0, 0), Vector3.UP)
		await _night(false)
		await _shot(n + "_dia")
		await _night(true)
		await _shot(n + "_noite")
		await _night(false)
		await _clear()

	# 2. rua da vila: as 321 arvores do kit trocadas pela opcao + 5 arvores a mais ao longo da rua
	for o: String in ["atual"] + OPTS:
		var n2: String = "rua_" + o
		if not _want(n2):
			continue
		_kit_trees("cur" if o == "atual" else o)
		var g: String = "cur_a" if o == "atual" else o + "_G"
		var m: String = "cur_c" if o == "atual" else o + "_M"
		# caminho da margem (PATH2 do mundo v2): as arvores do kit ali (tree_a em 5,2/9,8, tree_c em 10,5/12,8...) mais 4
		# ao longo do caminho. A rua calcada do cais e estreita e cheia de cordoes de lanternas a 3-4 m: arvore ali atravessa.
		var spots := [[4.2, 4.3, 30.0, g], [7.9, 5.9, 110.0, m], [2.3, 7.7, 200.0, m], [8.6, 10.9, 280.0, g]]
		for sp: Array in spots:
			_tree(String(sp[3]), float(sp[0]), float(sp[1]), float(sp[2]))
		var hp := Vector3(0.9, 0, 3.4)
		_hero("rastro", hp.x, hp.z, hp + Vector3(8.7, 0, 5.0))
		_game_cam(Vector3(hp.x, _ground(hp.x, hp.z), hp.z), 240.0)
		await _shot(n2 + "_dia")
		await _night(true)
		await _shot(n2 + "_noite")
		await _night(false)
		await _clear()
	_kit_trees("cur")

	# 3. lado a lado com a arvore atual (G e M de cada), trio na frente para a escala
	for o: String in OPTS:
		var n3: String = "lado_" + o
		if not _want(n3):
			continue
		_kit_trees("hide")
		var c := TRIO_P
		var p1 := _at(3.2, -3.8)
		var p2 := _at(4.6, -1.3)
		var p3 := _at(4.6, 1.3)
		var p4 := _at(3.2, 3.8)
		_tree("cur_a", p1.x, p1.y, 20.0)
		_tree("cur_c", p2.x, p2.y, 60.0)
		_tree(o + "_M", p3.x, p3.y, 140.0)
		_tree(o + "_G", p4.x, p4.y, 200.0)
		var b := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
		_hero("rastro", c.x, c.z, c + b * OFFSET)
		_game_cam(trio_g, TRIO_YAW, 0.6)
		cam.global_position += b * Vector3(0, 0, 2.6)
		cam.look_at(trio_g + Vector3(0, 2.1, 0), Vector3.UP)
		await _shot(n3)
		await _clear()

	# 4. pontilhado (G24a2): arvore entre a camera e o heroi, com a variante pontilhada no fade cheio
	for o: String in OPTS:
		var n4: String = "pontilhado_" + o
		if not _want(n4):
			continue
		_kit_trees("hide")
		var c2 := TRIO_P
		var b2 := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
		var camp := c2 + b2 * OFFSET
		_hero("rastro", c2.x, c2.z, camp)
		var t := _tree(o + "_G", c2.x + (camp.x - c2.x) * 0.45, c2.z + (camp.z - c2.z) * 0.45, 30.0)
		t.mesh = WV2Materials.occl_mesh(t.mesh)
		t.set_instance_shader_parameter(&"occl_cam", Vector4(camp.x, camp.y, camp.z, 0.0))
		t.set_instance_shader_parameter(&"occl_amount", 1.0)
		var pq := _at(3.0, -2.5)
		_tree(o + "_M", pq.x, pq.y, 100.0)
		_game_cam(trio_g, TRIO_YAW)
		await _shot(n4)
		await _clear()

	# 5. malha (aramado) das 8 arvores: atual G/M e as 6 do estudo, fundo do ceu
	if _want("malha"):
		_kit_trees("hide")
		var keys := ["cur_a", "cur_c", "A_G", "A_M", "B_G", "B_M", "C_G", "C_M"]
		var base := Vector3(-8.0, 0, 30.5)
		for i in keys.size():
			_tree(keys[i], base.x + i * 4.6, base.z, 0.0, 1.0, 0.0)
		cam.global_position = base + Vector3(16.1, 3.2, 27.0)
		cam.look_at(base + Vector3(16.1, 2.6, 0), Vector3.UP)
		cam.fov = 45.0
		await _shot("malha_solida")
		root.get_viewport().debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
		await _shot("malha_aramado")
		root.get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
		await _clear()

	var f := FileAccess.open(out_dir.path_join("perf_g28.txt"), FileAccess.WRITE)
	f.store_string("\n".join(perf_lines) + "\n")
	f.close()
	print("[G28] fim")
	quit(0)
