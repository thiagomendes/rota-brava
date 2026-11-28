extends SceneTree
## RB-R1 G28b (art3d): capturas e medidas das arvores do mundo v3 (village_world.tscn, o mesmo do jogo), com a camera do
## jogo (CameraRig: 4,1 m atras e 1,95 m acima do heroi, olhando 1,08 m acima dele, FOV 50). Roda igual antes e depois
## da troca do kit: so le o mundo, nao troca nada.
## Tomadas: trio na margem, caminho da margem, rua do cais, morro sul (dia e noite) e pontilhado do G24a2 (uma copia da
## arvore do kit entre a camera e o heroi com a variante de WV2Materials.occl_mesh no fade cheio).
## Para as noites serem comparaveis, SO nesta cena o ceu vai para Sky.PROCESS_MODE_REALTIME (no jogo e INCREMENTAL e a
## luz ambiente leva quadros para assentar depois de set_night; ver docs/proposals/g28_arvores.md).
## Uso (Linux, Vulkan por software):
##   xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan --resolution 1600x900 \
##     --script res://../tools/capture_g28b.gd -- --out=/abs/dir [--tag=antes|depois] [--density=0.6] [--only=farol,trio]
## Imprime "[G28B] <tag> <tomada> draw_calls=.. primitives=.. objects=.." e grava <out>/<tag>_<tomada>.png. Nao e teste.

const WORLD := "res://worlds/village_v3/village_world.tscn"
const HERO := "res://lookdev/%s_v2_model.tscn"
const OFFSET := Vector3(0, 1.95, 4.1)
const LOOK_Y := 1.08
const TRIO_P := Vector3(-1.0, 0, 11.8)
## [nome, heroi (x, z), yaw da camera (graus; 0 = olhando para -Z), olhar extra para cima (m)]
const VIEWS := [
	["trio", Vector2(-1.0, 11.8), 15.0, 0.9],
	["margem", Vector2(0.9, 3.4), 240.0, 0.0],
	["rua", Vector2(-4.0, -14.6), 95.0, 0.0],
	["morro", Vector2(2.0, 16.5), 180.0, 1.2],
	["farol", Vector2(27.6, -23.1), 52.0, 1.0],   # G28b-fix: caminho do M7 junto da tree_c#73 (24,3; -25,5)
]

var out_dir := ""
var tag := "antes"
var density := 1.0
var only: PackedStringArray = []   ## --only=farol,trio: so essas tomadas (sem o pontilhado)
var world: VillageWorld
var cam: Camera3D
var extra: Array[Node] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--density="):
			density = float(a.trim_prefix("--density="))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _ground(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, z), Vector3(x, -5.0, z), 1)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


func _hero(id: String, x: float, z: float, face: Vector3) -> void:
	var h := (load(HERO % id) as PackedScene).instantiate() as Node3D
	root.add_child(h)
	h.global_position = Vector3(x, _ground(x, z), z)
	h.look_at(Vector3(face.x, h.global_position.y, face.z), Vector3.UP, false)
	var vis := h.get_node_or_null("Model") as CharacterVisual
	if vis != null:
		vis.play(&"idle")
	extra.append(h)


func _game_cam(target: Vector3, yaw: float, look_up: float) -> void:
	cam.global_position = target + Basis(Vector3.UP, deg_to_rad(yaw)) * OFFSET
	cam.look_at(target + Vector3(0, LOOK_Y + look_up, 0), Vector3.UP)
	cam.fov = 50.0


func _shot(n: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("%s_%s.png" % [tag, n]))
	print("[G28B] %s %s draw_calls=%d primitives=%d objects=%d" % [tag, n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])


func _clear() -> void:
	for n in extra:
		if is_instance_valid(n):
			n.queue_free()
	extra.clear()
	await process_frame


func _run() -> void:
	world = (load(WORLD) as PackedScene).instantiate() as VillageWorld
	root.add_child(world)
	current_scene = world
	world.env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	if density < 1.0:
		WV2Materials.set_foliage_density(density)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 600.0
	root.add_child(cam)
	cam.current = true
	root.get_viewport().msaa_3d = Viewport.MSAA_4X
	await create_timer(0.5).timeout
	await physics_frame
	await physics_frame
	for v: Array in VIEWS:
		if not only.is_empty() and not String(v[0]) in only:
			continue
		var p: Vector2 = v[1]
		var target := Vector3(p.x, _ground(p.x, p.y), p.y)
		var camp := target + Basis(Vector3.UP, deg_to_rad(float(v[2]))) * OFFSET
		if String(v[0]) == "trio":
			var b := Basis(Vector3.UP, deg_to_rad(float(v[2])))
			_hero("rastro", p.x, p.y, camp)
			var pp := TRIO_P + b * Vector3(-0.9, 0, 0.25)
			var pl := TRIO_P + b * Vector3(0.9, 0, 0.2)
			_hero("pico", pp.x, pp.z, camp)
			_hero("leme", pl.x, pl.z, camp)
		else:
			_hero("rastro", p.x, p.y, target + (target - camp) * Vector3(1, 0, 1))
		_game_cam(target, float(v[2]), float(v[3]))
		world.set_night(false)
		await _shot(String(v[0]) + "_dia")
		world.set_night(true)
		await _shot(String(v[0]) + "_noite")
		world.set_night(false)
		await _clear()
	# pontilhado: copia da arvore G do kit entre a camera e o heroi, variante pontilhada com o fade cheio
	var mmi := world.get_node_or_null("Kit/tree_a") as MultiMeshInstance3D
	if mmi != null and (only.is_empty() or "pontilhado" in only):
		var b2 := Basis(Vector3.UP, deg_to_rad(15.0))
		var tg := Vector3(TRIO_P.x, _ground(TRIO_P.x, TRIO_P.z), TRIO_P.z)
		_game_cam(tg, 15.0, 0.0)
		_hero("rastro", tg.x, tg.z, cam.global_position)
		var t := MeshInstance3D.new()
		t.mesh = WV2Materials.occl_mesh(mmi.multimesh.mesh)
		root.add_child(t)
		extra.append(t)
		var tp := tg + b2 * Vector3(0.0, 0, 4.1 * 0.45)
		t.global_position = Vector3(tp.x, _ground(tp.x, tp.z), tp.z)
		t.rotation.y = 0.5
		var cp := cam.global_position
		t.set_instance_shader_parameter(&"occl_cam", Vector4(cp.x, cp.y, cp.z, 0.0))
		t.set_instance_shader_parameter(&"occl_amount", 1.0)
		await _shot("pontilhado")
		await _clear()
	print("[G28B] fim")
	quit(0)
