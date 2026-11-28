extends SceneTree
## RB-R1 G32 parte 2 (art3d): sonda e captura da passagem entre o tronco da arvore do varal (M2) e o banco do varal.
## Abre o Ep01 v3 no M2, varre cortes perpendiculares a linha tronco->ponta do banco com a capsula do heroi (a mesma do
## MemberActor: raio 0,35, altura 1,5) listando o que bloqueia, poe o heroi controlado no meio da passagem e, com
## --out, grava a tomada com a camera do jogo (4,1 m atras, 1,95 m acima, FOV 50). Nao e teste (ver test_g32_passage).
## Uso: xvfb-run -a -s "-screen 0 1600x900x24" bash tools/godot.sh --path game --rendering-driver vulkan \
##        --resolution 1600x900 --script res://../tools/capture_g32.gd -- [--out=/abs/dir]

const TREE := Vector2(15.5, 6.5)

var main: Ep01V3Main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Ep01V3Main.save_path = ""
	Ep01V3Cutscene.enabled = false
	Ep01V3Main.start_mission = &"M2"
	main = (load("res://episodes/ep01/v3/ep01_v3_main.tscn") as PackedScene).instantiate() as Ep01V3Main
	root.add_child(main)
	current_scene = main
	for i in 4:
		await process_frame
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
	for i in 60:
		await physics_frame
	print("[G32] missao ", main.current.id if main.current else &"-")
	var bench := main.land.get("_bench") as Node3D
	print("[G32] banco ", bench.global_transform if bench else "nenhum")
	var space := root.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.5
	if bench == null:
		quit(1)
		return
	var bx := bench.global_transform.basis.x.normalized()
	var bc := bench.global_position
	var ends := [bc + bx * 1.0, bc - bx * 1.0]
	var tree3 := Vector3(TREE.x, bc.y, TREE.y)
	var end: Vector3 = ends[0] if ends[0].distance_to(tree3) < ends[1].distance_to(tree3) else ends[1]
	print("[G32] ponta do banco ", end, " tronco ", tree3, " distancia ", Vector2(end.x - tree3.x, end.z - tree3.z).length())
	var axis := Vector3(end.x - tree3.x, 0, end.z - tree3.z).normalized()
	var across := Vector3(-axis.z, 0, axis.x)
	var dist := Vector2(end.x - tree3.x, end.z - tree3.z).length()
	for k in 13:
		var d := dist * float(k) / 12.0
		var c := tree3 + axis * d
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		q.transform = Transform3D(Basis(), Vector3(c.x, bc.y + 0.75 + 0.05, c.z))
		var hits := space.intersect_shape(q, 8)
		var names: Array[String] = []
		for h in hits:
			var o := h["collider"] as Node
			var s := ""
			if o is CollisionObject3D:
				var sh := (o as CollisionObject3D).shape_owner_get_owner((o as CollisionObject3D).shape_find_owner(int(h["shape"])))
				s = String((sh as Node).name) if sh is Node else ""
			names.append("%s/%s" % [o.name, s])
		print("[G32] d=%.2f m do tronco: %s" % [d, names])
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		main.world.env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
		var mid := tree3 + axis * 1.35
		var hero := main.controlled_node as Node3D
		var fwd := Vector3(-axis.z, 0, axis.x)
		hero.global_position = mid - fwd * 0.6
		hero.look_at(hero.global_position + fwd, Vector3.UP, true)
		var cam := Camera3D.new()
		root.add_child(cam)
		cam.current = true
		cam.fov = 50.0
		for side in [1.0, -1.0]:
			var f2: Vector3 = fwd * side
			var tgt := mid - f2 * 0.6
			cam.global_position = tgt - f2 * 4.1 + Vector3(0, 1.95, 0)
			cam.look_at(tgt + Vector3(0, 1.08, 0), Vector3.UP)
			for i in 8:
				await process_frame
			await RenderingServer.frame_post_draw
			var n := "g32_passagem_%s.png" % ("a" if side > 0.0 else "b")
			root.get_texture().get_image().save_png(out.path_join(n))
			print("[G32] captura ", n)
	quit(0)
