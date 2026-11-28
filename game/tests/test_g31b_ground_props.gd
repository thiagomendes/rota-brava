extends RefCounted
## RB-R1 G31b: as boias de enfeite no chao (perto do inicio do M1) nao tinham colisao e o heroi/seguidor passava por
## dentro (G24d: Leme/Pico x float_buoy no M1). O heroi anda (entrada real) direto contra cada boia no chao por 2 s e
## nunca entra nela (centro do heroi sempre a pelo menos raio da boia + capsula - 5 cm (margem do deslize)). Geometrico.

var r


func run(runner) -> void:
	r = runner
	Ep01V3Main.start_mission = &"M1"
	Ep01V3Main.save_path = ""
	var main := (load("res://episodes/ep01/v3/ep01_v3_main.tscn") as PackedScene).instantiate() as Ep01V3Main
	r.tree.root.add_child(main)
	r.tree.current_scene = main
	await r.frames(4)
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
		await r.frames(3)
	main.hud.clear_speech()
	main.guide.skip_look()
	main.set_followers_enabled(false)
	main.camera_rig.recenter_enabled = false
	await r.frames(5)
	main.hud.clear_speech()
	var rows: Array = (main.world.layout["kit"] as Dictionary).get("float_buoy", [])
	var hero := main.controlled_node as MemberActor
	var n := 0
	for row: Array in rows:
		var at := Vector3(float(row[0]), float(row[1]), float(row[2]))
		if at.y < -0.1 or at.y > 0.3:
			continue   # na agua ou na prateleira
		n += 1
		var need := 0.21 * float(row[4]) + MemberActor.CAPSULE_RADIUS - 0.05
		var closest := INF
		for side: Vector3 in [Vector3(0, 0, 1.5), Vector3(0, 0, -1.5), Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0)]:
			var start := main.ground_near(at + side, at.y + 0.4)
			if start == Vector3.INF:
				continue
			hero.teleport(start + Vector3(0, 0.05, 0))
			await r.frames(3)
			for f in 90:
				_push(main, at - hero.global_position)
				await r.tree.physics_frame
				closest = minf(closest, Vector2(hero.global_position.x - at.x, hero.global_position.z - at.z).length())
			_release()
			await r.frames(5)
		r.check(closest >= need, "G31b: andando contra a boia em (%.1f, %.1f) o heroi nao entra nela (%.2f m do centro, minimo %.2f)" % [at.x, at.z, closest, need])
	r.check(n >= 2, "G31b: %d boias no chao testadas" % n)
	main.queue_free()
	await r.frames(2)
	r.tree.current_scene = null
	Ep01V3Main.start_mission = &""


func _push(main: Ep01V3Main, dir: Vector3) -> void:
	dir.y = 0.0
	var local := Basis(Vector3.UP, -main.current_move_yaw()) * dir.normalized()
	for pair: Array in [[&"move_right", local.x], [&"move_left", -local.x], [&"move_down", local.z], [&"move_up", -local.z]]:
		if float(pair[1]) > 0.01:
			Input.action_press(pair[0] as StringName, float(pair[1]))
		else:
			Input.action_release(pair[0] as StringName)


func _release() -> void:
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
