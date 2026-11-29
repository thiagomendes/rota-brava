extends SceneTree
## RB-M1 M1-P4 (art3d): capturas do cenario fixo em pedacos com LOD, no nivel pedido, nas mesmas vistas do
## probe de contagem (game/tests/probe_quality.gd: vila 1 = M0, vila 2 = varal olhando o porto) e em 4 vistas baixas da
## camera do jogo (1,95 m). Imprime prims/draws de cada vista. Nao e teste: so produz imagens para olhar.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##        --rendering-method mobile --script res://../tools/capture_m1p4.gd -- --rb-quality=minimo --out=/abs/dir [--probe-only]
## --probe-only: so as duas vistas do probe (o Forward+ no lavapipe leva minutos por quadro).

const WORLD := "res://worlds/village_v3/village_world.tscn"
## nome -> [posicao, alvo] (vistas baixas: as do village_v3_capture.gd)
const LOW := {
	"street": [Vector3(16.2, 1.95, -13.95), Vector3(6.0, 1.95, -16.9)],
	"plaza": [Vector3(-15.6, 1.95, 4.2), Vector3(-24.0, 1.95, -3.0)],
	"lighthouse": [Vector3(20.5, 1.95, -12.0), Vector3(31.0, 1.95, -24.0)],
	"bank": [Vector3(-9.0, 1.95, 13.6), Vector3(-3.0, 1.95, 7.0)],
}

var out_dir := ""
var probe_only := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a == "--probe-only":
			probe_only = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func _info() -> String:
	var rs := RenderingServer
	return "prims=%d draws=%d" % [rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


func _shot(cam: Camera3D, pos: Vector3, look: Vector3, n: String, frames: int = 12) -> void:
	cam.global_position = pos
	cam.look_at(look)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("[M1P4] ", n, " ", _info())


func _run() -> void:
	var q := root.get_node(^"Quality") as QualityService
	print("[M1P4] nivel=", q.level)
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	for i in 20:
		await process_frame
	var m := world.marker(&"M0_RastroStart").global_position
	var m2 := world.marker(&"M2_Clothesline").global_position
	await _shot(cam, m + Vector3(0, 3.0, 6.0), m + Vector3(0, 1.0, 0), "probe_vila1", 20)
	await _shot(cam, m2 + Vector3(0, 4.0, 8.0), m + Vector3(0, 1.0, 0), "probe_vila2")
	if probe_only:
		quit(0)
		return
	cam.fov = 50.0
	cam.near = 0.05
	for n: String in LOW:
		await _shot(cam, LOW[n][0], LOW[n][1], "low_" + n)
	quit(0)
