extends SceneTree
## RB-M1 M1-P1: contagem do que pesa no render da vila e da intro (primitivas, draw calls, objetos, luzes, sombras,
## folhagem) no nivel ativo. Nao e teste e NAO mede desempenho: com Vulkan por software (lavapipe) os numeros de
## contagem valem, os tempos nao.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##        --rendering-method mobile --script res://tests/probe_quality.gd -- --rb-quality=baixo

const WORLD := "res://worlds/village_v3/village_world.tscn"
const INTRO := "res://episodes/ep01/v3/cutscene/game_intro.tscn"


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func _info() -> String:
	var rs := RenderingServer
	return "prims=%d draws=%d objs=%d vmem_MB=%.0f" % [
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0]


func _lights(n: Node) -> String:
	var dir := 0
	var dir_sh := 0
	var pos := 0
	var pos_sh := 0
	var pos_vis := 0
	for l: Light3D in n.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			dir += 1
			dir_sh += int(l.shadow_enabled)
		else:
			pos += 1
			pos_sh += int(l.shadow_enabled)
			pos_vis += int(l.is_visible_in_tree())
	var mm := 0
	var inst := 0
	for m: MultiMeshInstance3D in n.find_children("*", "MultiMeshInstance3D", true, false):
		mm += 1
		inst += m.multimesh.instance_count if m.multimesh != null else 0
	return "dir=%d(sombra %d) pontuais=%d(visiveis %d, sombra %d) multimesh=%d inst=%d" % [dir, dir_sh, pos, pos_vis, pos_sh, mm, inst]


func _run() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var q := root.get_node(^"Quality") as QualityService
	print("[PROBE] nivel=", q.level, " escala=", root.scaling_3d_scale, " gpu=", RenderingServer.get_video_adapter_name(),
		" metodo=", RenderingServer.get_current_rendering_method())
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	var m := world.marker(&"M0_RastroStart")
	cam.global_position = m.global_position + Vector3(0, 3.0, 6.0)
	cam.look_at(m.global_position + Vector3(0, 1.0, 0))
	cam.make_current()
	for i in 20:
		await process_frame
	print("[PROBE] vila   ", _info(), " ", _lights(world))
	# M1-P3: segunda vista (praca, olhando o porto) para nao medir so um angulo
	var m2 := world.marker(&"M2_Clothesline")
	if m2 != null:
		cam.global_position = m2.global_position + Vector3(0, 4.0, 8.0)
		cam.look_at(m.global_position + Vector3(0, 1.0, 0))
		for i in 10:
			await process_frame
		print("[PROBE] vila2  ", _info())
		cam.global_position = m.global_position + Vector3(0, 3.0, 6.0)
		cam.look_at(m.global_position + Vector3(0, 1.0, 0))
		for i in 6:
			await process_frame
	var vp := root.get_viewport_rid()
	print("[PROBE] tempo de render do viewport (M1-P2): cpu_ms=%.2f gpu_ms=%.2f metodo=%s" % [
		RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp),
		RenderingServer.get_current_rendering_method()])
	await _breakdown(world)
	world.queue_free()
	await process_frame
	var intro := (load(INTRO) as PackedScene).instantiate()
	root.add_child(intro)
	for i in 60:
		await process_frame
	print("[PROBE] intro  ", _info(), " ", _lights(intro))
	quit(0)



static func _tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var t := 0
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		t += (idx as PackedInt32Array).size() / 3 if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


## M1-P3: de onde vem a geometria (triangulos por grupo) e prims do quadro escondendo cada grupo.
func _breakdown(world: Node) -> void:
	var rows: Array = []
	for n: Node in world.find_children("*", "GeometryInstance3D", true, false):
		var tris := 0
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			tris = _tris(mm.mesh) * mm.instance_count
		elif n is MeshInstance3D:
			tris = _tris((n as MeshInstance3D).mesh)
		if tris > 0:
			rows.append([tris, str(world.get_path_to(n)), n is MultiMeshInstance3D])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var total := 0
	for r in rows:
		total += int(r[0])
	print("[PROBE] triangulos na cena: %d em %d nos; maiores:" % [total, rows.size()])
	for i in mini(15, rows.size()):
		print("[PROBE]   %7d  %s%s" % [rows[i][0], rows[i][1], " (multimesh)" if rows[i][2] else ""])
	for part in ["Kit", "Static", "Props"]:
		var node := world.get_node_or_null(NodePath(part)) as Node3D
		if node == null:
			continue
		node.visible = false
		for i in 6:
			await process_frame
		print("[PROBE] sem %s: %s" % [part, _info()])
		node.visible = true
