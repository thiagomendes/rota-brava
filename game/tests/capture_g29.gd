extends Node
## Capturas do G29 pela camera do jogo (HUD visivel): foco de fala de historia no inicio do M5 (Pico, "A gaivota pegou
## um peixe") e um comentario (aside) com o indicador sobre o falante. So prova visual; NAO e jogo.
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##   res://tests/capture_g29.tscn -- --g29-out=/ABS/captures/g29

const MAIN := "res://episodes/ep01/v3/ep01_v3_main.tscn"
var main: Ep01V3Main
var out := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g29-out="):
			out = a.substr("--g29-out=".length())
	DirAccess.make_dir_recursive_absolute(out)
	Ep01V3Main.save_path = ""
	Ep01V3Cutscene.enabled = false
	Ep01V3Main.start_mission = &"M5"
	main = (load(MAIN) as PackedScene).instantiate() as Ep01V3Main
	add_child(main)
	await _wait(0.5)
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
	await _until(func() -> bool: return main.speech_locked, 20.0)
	await _wait(0.3)
	await _save("g29_a_inicio_foco_entrando.png")
	await _until(func() -> bool: return main.camera_rig.focus_w >= 1.0, 5.0)
	await _wait(0.3)
	print("[G29cap] foco: falante=%s peso=%.2f chave=%s" % [main.speech_speaker.member if main.speech_speaker else &"", main.camera_rig.focus_w, main.hud._current_key])
	await _save("g29_b_inicio_foco_rosto.png")
	await _until(func() -> bool: return not main.hud.is_speaking() and not main.camera_rig.focusing(), 30.0)
	await _wait(0.5)
	await _save("g29_c_volta_ao_seguir.png")
	main.say("ep01.team.tracker.success_1")
	await _until(func() -> bool: return main.aside_badge_for != &"", 3.0)
	await _wait(0.4)
	print("[G29cap] aside: indicador=%s travado=%s" % [main.aside_badge_for, main.speech_locked])
	await _save("g29_d_aside_indicador.png")
	get_tree().quit(0)


func _until(cond: Callable, limit: float) -> void:
	var t := 0.0
	while t < limit and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(file))
	print("[G29cap] ", file)


func _wait(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()
