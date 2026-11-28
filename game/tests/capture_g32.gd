extends Node
## Captura do G32 pela camera do jogo: o heroi ao lado da arvore do varal (M2), com a copa acima da linha de visao.
## Antes do G32 a arvore ficava pontilhada; depois, so quando tapa. So prova visual; NAO e jogo.
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##   res://tests/capture_g32.tscn -- --g32-out=/ABS/captures/g32 --g32-tag=depois

const MAIN := "res://episodes/ep01/v3/ep01_v3_main.tscn"
var main: Ep01V3Main
var out := ""
var tag := "depois"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g32-out="):
			out = a.substr("--g32-out=".length())
		elif a.begins_with("--g32-tag="):
			tag = a.substr("--g32-tag=".length())
	DirAccess.make_dir_recursive_absolute(out)
	Ep01V3Main.save_path = ""
	Ep01V3Cutscene.enabled = false
	Ep01V3Main.start_mission = &"M2"
	main = (load(MAIN) as PackedScene).instantiate() as Ep01V3Main
	add_child(main)
	await _wait(1.0)
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
	main.hud.clear_speech()
	main.guide.skip_look()
	main.set_followers_enabled(false)
	main.camera_rig.recenter_enabled = false
	await _wait(1.0)
	main.hud.clear_speech()
	var branch := main.world.marker(&"M2_TreeBranch").global_position
	var occ := main.camera_rig.occlusion
	var pieces: Array = occ.get("_pieces")
	var best := -1
	var best_d := INF
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		if String((p["mmi"] as Node).name).begins_with("tree_"):
			var c := (p["box"] as AABB).get_center()
			var d := Vector2(c.x - branch.x, c.z - branch.z).length()
			if d < best_d:
				best_d = d
				best = i
	var xf: Transform3D = (pieces[best]["mmi"] as Node3D).global_transform * (pieces[best]["xf"] as Transform3D)
	var hero := main.controlled_node as MemberActor
	# ao lado da arvore, com a camera do lado de fora: a copa fica acima da linha camera -> heroi
	var spots := [[Vector3(-2.2, 0, 0.0), 0.0, "a"], [Vector3(0.0, 0, 3.0), PI * 0.5, "b"]]
	for s: Array in spots:
		var g := main.ground_near(xf.origin + (s[0] as Vector3))
		hero.teleport(g + Vector3(0, 0.05, 0))
		var away := (g - xf.origin)
		main.camera_rig.set_low_view(atan2(away.x, away.z))
		main.camera_rig.follow(hero, true)
		await _wait(1.2)
		var on: bool = (occ.get("_active") as Dictionary).has(best)
		print("[G32cap] %s %s pontilhada=%s" % [tag, s[2], on])
		await _save("g32_%s_%s.png" % [tag, s[2]])
	get_tree().quit(0)


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(file))


func _wait(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()
