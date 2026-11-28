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
	var vp := root.get_viewport_rid()
	print("[PROBE] tempo de render do viewport (M1-P2): cpu_ms=%.2f gpu_ms=%.2f metodo=%s" % [
		RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp),
		RenderingServer.get_current_rendering_method()])
	world.queue_free()
	await process_frame
	var intro := (load(INTRO) as PackedScene).instantiate()
	root.add_child(intro)
	for i in 60:
		await process_frame
	print("[PROBE] intro  ", _info(), " ", _lights(intro))
	quit(0)
