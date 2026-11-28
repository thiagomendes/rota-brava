extends SceneTree
## RB-R1 G28 rodada 2 (art3d): capturas do ESTUDO "galhos com folhas" (D folhas soltas, E cartoes scissor, F hibrido)
## na vila v3 real, com a camera do jogo (CameraRig: 1,95 m de altura, 4,1 m atras, olhando 1,08 m acima, FOV 50).
## NAO muda o jogo: g28_galhos.glb e lido em tempo de execucao; wv2_leaf/wv2_bark vem da biblioteca (WV2Materials);
## o cartao da opcao E usa o shader do estudo (source_art/studies/g28/g28_leafcard.gdshader) e a textura desenhada por
## make_leafcard.py. As arvores do kit so sao escondidas/trocadas NESTA cena, em memoria.
## LOD proposto (medido aqui): as 321 instancias divididas em celulas de CELL m, cada celula com um MultiMesh perto
## (arvore cheia, ate NEAR m) e um longe (copa simplificada far_G/far_M, dali em diante). Sem isso o MultiMesh unico
## nao tem LOD por instancia (o alcance de visibilidade vale para a caixa do MultiMesh inteiro).
## Uso (Linux, Vulkan por software):
##   xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan --resolution 1600x900 \
##     --script res://../source_art/studies/g28/capture_g28_r2.gd -- --out=/abs/dir [--only=prefixo1,prefixo2]
## PROVISORIO / ESTUDO.

const WORLD := "res://worlds/village_v3/village_world.tscn"
const KIT := "res://assets/models/environment_v2/wv2_kit.glb"
const HERO := "res://lookdev/%s_v2_model.tscn"
const OFFSET := Vector3(0, 1.95, 4.1)
const LOOK_Y := 1.08
const OPTS := ["D", "E", "F"]
const KIT_TREES := ["tree_a", "tree_b", "tree_c"]
const CELL := 16.0
const NEAR := 30.0
const NIGHT_FRAMES := 8
## Causa do "A mais escuro a noite" da rodada 1: o ceu do mundo usa Sky.PROCESS_MODE_INCREMENTAL, a luz ambiente que vem
## do ceu converge ao longo de muitos quadros depois de set_night; com espera por TEMPO no Vulkan por software, cada
## tomada pegava um ponto diferente da transicao. So NESTA cena de captura o ceu vai para REALTIME (converge em 1-2
## quadros); o jogo nao muda.

var out_dir := ""
var only := ""
var world: VillageWorld
var cam: Camera3D
var meshes: Dictionary = {}
var extra: Array[Node] = []
var lod_nodes: Array[Node] = []
var perf_lines: PackedStringArray = []
var trio_g := Vector3.ZERO
var card_mat: ShaderMaterial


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


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _study(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../source_art/studies/g28/" + rel).simplify_path()


func _tris(m: Mesh) -> int:
	var tris := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		tris += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tris


func _load_meshes() -> void:
	var sh := Shader.new()
	sh.code = FileAccess.get_file_as_string(_study("g28_leafcard.gdshader"))
	var img := Image.load_from_file(_study("g28_leafcard.png"))
	img.generate_mipmaps()
	card_mat = ShaderMaterial.new()
	card_mat.shader = sh
	card_mat.set_shader_parameter("leaf_tex", ImageTexture.create_from_image(img))
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(_study("g28_galhos.glb"), st) != OK:
		push_error("G28: GLB nao abriu")
		quit(1)
		return
	var sc := doc.generate_scene(st)
	for n in sc.find_children("g28_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var im := ImporterMesh.new()
		var names: Array[String] = []
		for s in mi.mesh.get_surface_count():
			var mt := mi.mesh.surface_get_material(s)
			names.append(mt.resource_name if mt != null else "")
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s), [], {}, mt)
		im.generate_lods(25.0, 60.0, [])  # o mesmo LOD automatico do importador da Godot
		var baked := WV2Materials.baked_mesh(im.get_mesh())
		for s in names.size():
			if names[s] == "g28_leafcard":
				baked.surface_set_material(s, card_mat)
		meshes[String(mi.name).trim_prefix("g28_")] = baked
	sc.free()
	var kit := (load(KIT) as PackedScene).instantiate()
	for k in KIT_TREES:
		var mi2 := kit.find_child("kit_" + k, true, false) as MeshInstance3D
		meshes["cur_" + k.trim_prefix("tree_")] = WV2Materials.baked_mesh(mi2.mesh)
	kit.free()
	for k: String in meshes:
		var m := meshes[k] as Mesh
		var lods := []
		var am := m as ArrayMesh
		print("[G28] malha %s tris=%d superficies=%d aabb=%s" % [k, _tris(m), m.get_surface_count(), m.get_aabb().size])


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


func _game_cam(target: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	cam.global_position = target + b * OFFSET
	cam.look_at(target + Vector3(0, LOOK_Y, 0), Vector3.UP)
	cam.fov = 50.0


func _clear() -> void:
	for n in extra:
		if is_instance_valid(n):
			n.queue_free()
	extra.clear()
	await process_frame


func _clear_lod() -> void:
	for n in lod_nodes:
		if is_instance_valid(n):
			n.queue_free()
	lod_nodes.clear()


## mode: "cur" (kit atual), "hide", "<opt>" (malha trocada no MultiMesh unico; so o LOD automatico) ou
## "<opt>+lod" (MultiMesh unico escondido; celulas perto/longe com far_G/far_M).
func _kit_trees(mode: String) -> void:
	_clear_lod()
	var opt := mode.trim_suffix("+lod")
	var cells := mode.ends_with("+lod")
	var kit_rows: Dictionary = world.layout["kit"]
	for k in KIT_TREES:
		var mmi := world.get_node("Kit/" + k) as MultiMeshInstance3D
		var size := "_M" if k == "tree_c" else "_G"
		mmi.visible = mode != "hide" and not cells
		if mode == "cur":
			mmi.multimesh.mesh = meshes["cur_" + k.trim_prefix("tree_")]
		elif opt in OPTS and not cells:
			mmi.multimesh.mesh = meshes[opt + size]
		if not cells:
			continue
		var groups: Dictionary = {}
		var rows: Array = kit_rows[k]
		for r: Array in rows:
			var key := Vector2i(floori(float(r[0]) / CELL), floori(float(r[2]) / CELL))
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append(r)
		for key: Vector2i in groups:
			for far in [false, true]:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[("far" if far else opt) + size]
				var g: Array = groups[key]
				mm.instance_count = g.size()
				for i in g.size():
					var r2: Array = g[i]
					var b := Basis(Vector3.UP, deg_to_rad(float(r2[3]))).scaled(Vector3.ONE * float(r2[4]))
					mm.set_instance_transform(i, Transform3D(b, Vector3(float(r2[0]), float(r2[1]), float(r2[2]))))
				var n := MultiMeshInstance3D.new()
				n.multimesh = mm
				if far:
					n.visibility_range_begin = NEAR
					n.visibility_range_begin_margin = 2.0
				else:
					n.visibility_range_end = NEAR
					n.visibility_range_end_margin = 2.0
				world.add_child(n)
				lod_nodes.append(n)


func _night(on: bool) -> void:
	world.set_night(on)
	await _frames(NIGHT_FRAMES)


func _perf() -> String:
	return "draw_calls=%d primitives=%d objects=%d" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)]


func _shot(n: String, save := true) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	if save:
		root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	var line := "[G28] shot %s %s" % [n, _perf()]
	print(line)
	perf_lines.append(line)


func _want(n: String) -> bool:
	if only == "":
		return true
	for o in only.split(","):
		if n.begins_with(o):
			return true
	return false


const TRIO_P := Vector3(-1.0, 0, 11.8)
const TRIO_YAW := 15.0


func _at(f: float, r: float) -> Vector2:
	var b := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
	var p := TRIO_P + b * Vector3(r, 0, -f)
	return Vector2(p.x, p.z)


func _trio_set(key_g: String, key_m: String) -> void:
	var pg := _at(3.4, -2.6)
	var pm := _at(2.6, 2.4)
	_tree(key_g, pg.x, pg.y, 20.0)
	_tree(key_m, pm.x, pm.y, 140.0)
	var b := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
	var camp := TRIO_P + b * OFFSET
	_hero("rastro", TRIO_P.x, TRIO_P.z, camp)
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
	world.env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	await _wait(0.5)
	await physics_frame
	await physics_frame
	_load_meshes()
	trio_g = Vector3(TRIO_P.x, _ground(TRIO_P.x, TRIO_P.z), TRIO_P.z)

	# 1. trio, dia e noite (kit de arvores escondido)
	for o: String in OPTS + ["atual"]:
		var n: String = "r2_trio_" + o
		if not _want(n):
			continue
		_kit_trees("hide")
		if o == "atual":
			_trio_set("cur_a", "cur_c")
		else:
			_trio_set(o + "_G", o + "_M")
		_game_cam(trio_g, TRIO_YAW)
		cam.look_at(trio_g + Vector3(0, 2.0, 0), Vector3.UP)
		await _night(false)
		await _shot(n + "_dia")
		await _night(true)
		await _shot(n + "_noite")
		await _night(false)
		# overdraw na mesma tomada (o passe de depuracao conta toda camada desenhada, inclusive o que o scissor descarta)
		root.get_viewport().debug_draw = Viewport.DEBUG_DRAW_OVERDRAW
		await _shot("r2_overdraw_" + o)
		root.get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
		await _clear()

	# 2. caminho da margem: 321 arvores trocadas (com o LOD proposto) + 4 ao longo do caminho
	for o: String in ["atual"] + OPTS:
		var n2: String = "r2_rua_" + o
		if not _want(n2):
			continue
		var g: String = "cur_a" if o == "atual" else o + "_G"
		var m: String = "cur_c" if o == "atual" else o + "_M"
		var spots := [[4.2, 4.3, 30.0, g], [7.9, 5.9, 110.0, m], [2.3, 7.7, 200.0, m], [8.6, 10.9, 280.0, g]]
		for sp: Array in spots:
			_tree(String(sp[3]), float(sp[0]), float(sp[1]), float(sp[2]))
		var hp := Vector3(0.9, 0, 3.4)
		_hero("rastro", hp.x, hp.z, hp + Vector3(8.7, 0, 5.0))
		_game_cam(Vector3(hp.x, _ground(hp.x, hp.z), hp.z), 240.0)
		if o != "atual":
			_kit_trees(o)  # so LOD automatico: mede, sem salvar imagem
			await _shot(n2 + "_semcelulas", false)
			_kit_trees(o + "+lod")
		else:
			_kit_trees("cur")
		await _night(false)
		await _shot(n2 + "_dia")
		await _night(true)
		await _shot(n2 + "_noite")
		await _night(false)
		await _clear()
	_clear_lod()
	_kit_trees("cur")

	# 3. lado a lado com a atual
	for o: String in OPTS:
		var n3: String = "r2_lado_" + o
		if not _want(n3):
			continue
		_kit_trees("hide")
		var p1 := _at(3.2, -3.8)
		var p2 := _at(4.6, -1.3)
		var p3 := _at(4.6, 1.3)
		var p4 := _at(3.2, 3.8)
		_tree("cur_a", p1.x, p1.y, 20.0)
		_tree("cur_c", p2.x, p2.y, 60.0)
		_tree(o + "_M", p3.x, p3.y, 140.0)
		_tree(o + "_G", p4.x, p4.y, 200.0)
		var b := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
		_hero("rastro", TRIO_P.x, TRIO_P.z, TRIO_P + b * OFFSET)
		_game_cam(trio_g, TRIO_YAW)
		cam.global_position += b * Vector3(0, 0.6, 2.6)
		cam.look_at(trio_g + Vector3(0, 2.1, 0), Vector3.UP)
		await _shot(n3)
		await _clear()

	# 4. pontilhado (G24a2): arvore entre a camera e o heroi, variante pontilhada no fade cheio
	for o: String in OPTS:
		var n4: String = "r2_pontilhado_" + o
		if not _want(n4):
			continue
		_kit_trees("hide")
		var b2 := Basis(Vector3.UP, deg_to_rad(TRIO_YAW))
		var camp := TRIO_P + b2 * OFFSET
		_hero("rastro", TRIO_P.x, TRIO_P.z, camp)
		var t := _tree(o + "_G", TRIO_P.x + (camp.x - TRIO_P.x) * 0.45, TRIO_P.z + (camp.z - TRIO_P.z) * 0.45, 30.0)
		t.mesh = WV2Materials.occl_mesh(t.mesh)
		t.set_instance_shader_parameter(&"occl_cam", Vector4(camp.x, camp.y + trio_g.y, camp.z, 0.0))
		t.set_instance_shader_parameter(&"occl_amount", 1.0)
		var pq := _at(3.0, -2.5)
		_tree(o + "_M", pq.x, pq.y, 100.0)
		_game_cam(trio_g, TRIO_YAW)
		t.set_instance_shader_parameter(&"occl_cam", Vector4(cam.global_position.x, cam.global_position.y, cam.global_position.z, 0.0))
		await _shot(n4)
		await _clear()

	# 5. close: arvore G a 3 m a frente do heroi, camera do jogo atras dele erguida no limite do orbital
	for o: String in OPTS + ["atual"]:
		var n5: String = "r2_close_" + o
		if not _want(n5):
			continue
		_kit_trees("hide")
		var key: String = "cur_a" if o == "atual" else o + "_G"
		var pt := _at(3.0, 0.4)
		_tree(key, pt.x, pt.y, 50.0)
		var b3 := Basis(Vector3.UP, deg_to_rad(TRIO_YAW + 180.0))
		_hero("rastro", TRIO_P.x, TRIO_P.z, Vector3(pt.x, 0, pt.y))
		# camera atras do heroi (ele de costas, olhando a arvore), arco de pitch do CameraRig (ate 0,55 rad)
		var back := Basis(Vector3.UP, deg_to_rad(TRIO_YAW)) * Vector3(0, 0, 1)
		cam.global_position = trio_g + back * 5.2 + Vector3(0, 1.8, 0)
		cam.look_at(Vector3(pt.x, trio_g.y + 3.3, pt.y), Vector3.UP)
		cam.fov = 50.0
		await _shot(n5)
		await _clear()

	# 6. malha (aramado): atual G/M, D, E, F e o LOD longe
	if _want("r2_malha"):
		_kit_trees("hide")
		var keys := ["cur_a", "D_G", "E_G", "F_G", "far_G", "cur_c", "D_M", "E_M", "F_M", "far_M"]
		var base := Vector3(-10.0, 0, 30.5)
		for i in keys.size():
			_tree(keys[i], base.x + i * 4.6, base.z, 0.0, 1.0, 0.0)
		cam.global_position = base + Vector3(20.7, 3.2, 31.0)
		cam.look_at(base + Vector3(20.7, 2.6, 0), Vector3.UP)
		cam.fov = 45.0
		await _shot("r2_malha_solida")
		root.get_viewport().debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
		await _shot("r2_malha_aramado")
		root.get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
		await _clear()

	var f := FileAccess.open(out_dir.path_join("perf_g28_r2.txt"), FileAccess.WRITE)
	f.store_string("\n".join(perf_lines) + "\n")
	f.close()
	print("[G28] fim")
	quit(0)
