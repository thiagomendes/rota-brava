extends SceneTree
## Capturas dos gestos de fala G30 (RB-R1, art3d): look_far, think, nod, shrug e explain nos tres herois v2, de frente e
## de 3/4, no quadro principal de cada clipe e numa sequencia de 5 instantes (inicio, entrada, principal, saida, fim).
## Camera de estudo na vila jogavel (village_world.tscn, luz do jogo), heroi em M0_RastroStart, FOV 30, altura do rosto.
## Uso (Linux, Vulkan por software):
##   xvfb-run -a -s "-screen 0 1920x1080x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##     --script res://../tools/capture_g30.gd -- --out=/abs/dir
## Nao e teste: so produz imagens para olhar (pranchas montadas por source_art/scripts/compose_g30.py).

const CLIPS := {"look_far": 1.0, "think": 0.9, "nod": 0.42, "shrug": 0.6, "explain": 0.62}
const HEROES := [["rastro", "res://actors/characters/rastro_model.tscn"], ["pico", "res://actors/characters/pico_model.tscn"],
	["leme", "res://actors/characters/leme_model.tscn"]]

var out_dir := ""
var world: VillageWorld
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("[RB] shot ", n, " ", img.get_size())


## Camera de estudo olhando o heroi (em `base`, de frente para +Z do mundo apos o giro) pelo angulo `az` (graus; 0 = frente).
func _view(base: Vector3, az: float, dist: float = 2.6, h: float = 0.80, look_h: float = 0.62) -> void:
	var d := Vector3(0, 0, dist).rotated(Vector3.UP, deg_to_rad(az))
	cam.fov = 30.0
	cam.global_position = base + d + Vector3(0, h, 0)
	cam.look_at(base + Vector3(0, look_h, 0), Vector3.UP)


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(560, 640))
	root.size = Vector2i(560, 640)
	world = (load("res://worlds/village_v3/village_world.tscn") as PackedScene).instantiate() as VillageWorld
	root.add_child(world)
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true
	await _wait(1.5)
	var base := world.marker(&"M0_RastroStart").global_position
	for hc: Array in HEROES:
		var n := (load(String(hc[1])) as PackedScene).instantiate() as Node3D
		world.add_child(n)
		n.global_position = base
		n.rotation.y = 0.0          # modelo olha -Z local; com giro 0 a frente do heroi e -Z: camera "de frente" fica em -Z
		if n is CharacterBody3D:
			(n as CharacterBody3D).set_physics_process(false)
		var vis := n.find_child("Model", false, false) as CharacterVisual
		vis.set_process(false)
		await _wait(0.3)
		for clip: String in CLIPS:
			var len := vis.animation_length(StringName(clip))
			var tm: float = CLIPS[clip]
			vis.seek_clip(StringName(clip), tm)
			_view(base, 180.0)
			await _shot("%s_%s_frente" % [hc[0], clip])
			_view(base, 180.0 + 40.0)
			await _shot("%s_%s_34" % [hc[0], clip])
			var i := 0
			for t: float in [0.0, tm * 0.4, tm, (tm + len) * 0.5, len]:
				vis.seek_clip(StringName(clip), minf(t, len - 0.001) if t >= len else t)
				_view(base, 180.0 + 25.0)
				await _shot("%s_%s_seq%d" % [hc[0], clip, i])
				i += 1
			if clip == "explain":
				# tira do arco de entrada (rodada 2: o estalo do cotovelo era entre 0,30 e 0,40 s), 6 quadros de 0,1 em 0,1 s
				for k in 6:
					vis.seek_clip(&"explain", 0.1 + 0.1 * k)
					_view(base, 180.0 + 40.0)
					await _shot("%s_explain_tira%d" % [hc[0], k])
		n.queue_free()
		await _wait(0.2)
	print("[RB] capturas g30 ok")
	quit(0)
