extends RefCounted
## RB-R1 G32 (Thiago: "a arvore do varal esta ficando com transparencia a todo momento"). Percurso no M2 em volta da
## arvore do varal (a do kit mais perto de M2_TreeBranch), camera do jogo seguindo o heroi. A verdade e a malha real da
## arvore (forma concava da propria malha num corpo de teste, camada propria): em cada passo, um raio camera -> heroi
## (pe, centro, cabeca) que bate na malha conta como "tapa". Mede quadros
## pontilhados sem tapar (falso), quadros tapando sem pontilhado (falta) e trocas liga/desliga. Geometrico: nao
## comprova o que se ve na tela.

const TRUTH_LAYER := 1 << 19
const LAPS := 2
const RADII: Array[float] = [2.2, 3.4]
const FRAMES_PER_LAP := 480
const RAYS: Array[float] = [0.2, 0.6, 1.0]
## Tetos: falso <= 15% dos quadros, falta <= 20% dos quadros que tapam (entrada do fade), no maximo 6 trocas por volta.
const FALSE_MAX := 0.15
const MISS_MAX := 0.20
const SWAPS_PER_LAP := 6

var r


func run(runner) -> void:
	r = runner
	Ep01V3Main.start_mission = &"M2"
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
	main.camera_rig.recenter_enabled = false   # camera em giro fixo pelo percurso (deterministico)
	await r.frames(5)
	var occ := main.camera_rig.occlusion
	var branch := main.world.marker(&"M2_TreeBranch").global_position
	var best := -1
	var best_d := INF
	var pieces: Array = occ.get("_pieces")
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		if not String((p["mmi"] as Node).name).begins_with("tree_"):
			continue
		var b: AABB = p["box"]
		var d := Vector2(b.get_center().x - branch.x, b.get_center().z - branch.z).length()
		if d < best_d:
			best_d = d
			best = i
	r.check(best >= 0 and best_d < 4.0, "G32: achou a arvore do varal no kit (%.1f m do galho)" % best_d)
	if best < 0:
		await _free(main)
		return
	var piece: Dictionary = pieces[best]
	print("  G32 arvore: %s caixa %s forma %s" % [(piece["mmi"] as Node).name, piece["box"], piece.get("shape", {})])
	var mmi := piece["mmi"] as MultiMeshInstance3D
	var xf := mmi.global_transform * (piece["xf"] as Transform3D)
	var body := StaticBody3D.new()
	body.collision_layer = TRUTH_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mmi.multimesh.mesh.create_trimesh_shape()
	body.add_child(cs)
	main.world.add_child(body)
	body.global_transform = xf
	await r.frames(2)
	var trunk: Vector3 = xf.origin
	var hero := main.controlled_node as MemberActor
	var rig := main.camera_rig
	var space := main.world.get_world_3d().direct_space_state
	var frames := 0
	var truth_n := 0
	var false_on := 0
	var miss := 0
	var swaps := 0
	var was := false
	var since_truth := INF
	for radius: float in RADII:
		for lap in LAPS:
			for f in FRAMES_PER_LAP:
				var ang := TAU * (float(f) / FRAMES_PER_LAP) * (1.0 if lap % 2 == 0 else -1.0)
				var want := trunk + Vector3(cos(ang), 0, sin(ang)) * radius
				var g := main.ground_near(want)
				if g == Vector3.INF:
					g = want
				hero.global_position = g + Vector3(0, 0.02, 0)
				hero.velocity = Vector3.ZERO
				await r.tree.physics_frame
				var cam := rig.camera.global_position
				var truth := false
				for h: float in RAYS:
					var q := PhysicsRayQueryParameters3D.create(cam, hero.global_position + Vector3(0, h, 0), TRUTH_LAYER)
					q.hit_back_faces = true
					if not space.intersect_ray(q).is_empty():
						truth = true
						break
				var on: bool = (occ.get("_active") as Dictionary).has(best)
				frames += 1
				since_truth = 0.0 if truth else since_truth + 1.0 / 60.0
				if truth:
					truth_n += 1
					if not on:
						miss += 1
				elif on and since_truth > 0.35:   # a saida tem histerese (folga e tempo minimo): so conta depois dela
					false_on += 1
				if on != was:
					swaps += 1
					was = on
	var laps := RADII.size() * LAPS
	var fr := float(false_on) / maxf(frames, 1)
	var mr := float(miss) / maxf(truth_n, 1)
	print("  medida G32: %d quadros, %d tapando, pontilhado sem tapar %d (%.1f%%), tapando sem pontilhado %d (%.1f%%), trocas %d em %d voltas" % [
		frames, truth_n, false_on, fr * 100.0, miss, mr * 100.0, swaps, laps])
	r.check(fr <= FALSE_MAX, "G32: arvore do varal pontilhada sem tapar o heroi em %.1f%% dos quadros (<= %.0f%%)" % [fr * 100.0, FALSE_MAX * 100.0])
	r.check(mr <= MISS_MAX, "G32: quando a malha tapa, o pontilhado esta ligado (falta %.1f%% <= %.0f%%)" % [mr * 100.0, MISS_MAX * 100.0])
	r.check(swaps <= SWAPS_PER_LAP * laps, "G32: sem piscar: %d trocas em %d voltas (<= %d)" % [swaps, laps, SWAPS_PER_LAP * laps])
	await _free(main)


func _free(main: Ep01V3Main) -> void:
	main.queue_free()
	await r.frames(2)
	r.tree.current_scene = null
	Ep01V3Main.start_mission = &""
