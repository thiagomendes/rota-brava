extends SceneTree
## RB-M1 M1-P4r2 (art3d): o renderer mobile limita decalques (como luzes) POR OBJETO. Esta sonda poe 20 pegadinhas
## (decal_paw_big) em fila no cais de madeira (x -7,6..7,6, z 0) e 20 na margem (x 1..12, z 6..12), olha de cima e grava
## a imagem: com o cenario em malha unica (antes) e em pedacos (depois) da para contar quantas aparecem. Nao e teste.
## Uso: xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##        --rendering-method mobile --script res://../tools/probe_m1p4_decals.gd -- --out=/abs/arquivo.png

const WORLD := "res://worlds/village_v3/village_world.tscn"
const DECAL := "res://worlds/village_v3/decals/decal_paw_big.tscn"

var out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DisplayServer.window_set_size(Vector2i(1600, 900))
	root.size = Vector2i(1600, 900)
	_run.call_deferred()


func _run() -> void:
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	root.add_child(world)
	for i in 4:
		await physics_frame
	var space := world.get_world_3d().direct_space_state
	var pts: Array[Vector3] = []
	for i in 20:
		pts.append(Vector3(-7.6 + i * 0.8, 0.0, 0.0))
	for i in 20:
		pts.append(Vector3(1.0 + i * 0.58, 0.0, 6.0 + i * 0.3))
	var n := 0
	for p in pts:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p + Vector3(0, -6, 0)))
		if hit.is_empty():
			continue
		var d := (load(DECAL) as PackedScene).instantiate() as Node3D
		world.add_child(d)
		d.global_position = (hit["position"] as Vector3) + Vector3(0, 0.05, 0)
		n += 1
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = Vector3(2.0, 16.0, 7.0)
	cam.look_at(Vector3(2.0, 0.0, 5.0))
	cam.make_current()
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("[M1P4-DECAL] decalques=", n, " -> ", out)
	quit(0)
