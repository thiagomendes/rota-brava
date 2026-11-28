extends RefCounted
## RB-R1 G32 parte 2 (art3d): passagem entre o tronco da arvore do varal (M2) e o banco do varal. Thiago (Redmi): "nao
## consigo passar entre ela e a bancada". A causa era o colisor do galho baixo (caixa de 0,22 m descendo ate 1,3-1,45 m)
## contra a capsula do heroi (MemberActor: raio 0,35, altura 1,5): todo o vao tronco->banco ficava sob o galho.
## Mede no Ep01 v3 aberto no M2 (banco e mundo reais):
##   1. ha um corte do vao em que uma capsula com 0,25 m de folga de cada lado (raio 0,35 + 0,25) cabe sem tocar nada;
##   2. a capsula do heroi anda em linha reta pelo vao (perpendicular a linha tronco->banco) com move_and_slide e
##      atravessa, sem desviar mais que 0,1 m do rumo.
## Reprova no mundo de antes do G32 (o galho barrava o vao inteiro). Geometrico: nao comprova a leitura na tela.

const TREE := Vector2(15.5, 6.5)
const CAP_R := 0.35
const CAP_H := 1.5
const MARGIN := 0.25

var r
var ground_ref := 0.0


func run(runner) -> void:
	r = runner
	var cs_was := Ep01V3Cutscene.enabled
	Ep01V3Cutscene.enabled = false
	Ep01V3Main.save_path = ""
	Ep01V3Main.start_mission = &"M2"
	var main := (load("res://episodes/ep01/v3/ep01_v3_main.tscn") as PackedScene).instantiate() as Ep01V3Main
	r.tree.root.add_child(main)
	r.tree.current_scene = main
	await r.frames(4)
	if main.hud.handoff_open:
		main.hud._handoff_since = -100.0
		main.hud._confirm_handoff()
		await r.frames(3)
	main.set_followers_enabled(false)
	await r.frames(10)
	var bench := main.land.get("_bench") as Node3D
	r.check(bench != null, "G32: banco do varal montado no M2")
	if bench != null:
		await _passage(main, bench)
	main.queue_free()
	await r.frames(2)
	r.tree.current_scene = null
	Ep01V3Main.start_mission = &""
	Ep01V3Cutscene.enabled = cs_was


func _free_at(space: PhysicsDirectSpaceState3D, at: Vector3, radius: float, skip: Array[RID]) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = CAP_H
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.exclude = skip
	q.transform = Transform3D(Basis(), at + Vector3(0, CAP_H * 0.5 + 0.05, 0))
	return space.intersect_shape(q, 1).is_empty()


## Chao sob (x, z): o raio sai 1 m acima do pe do banco (de cima ele pararia no galho).
func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float, skip: Array[RID]) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, ground_ref + 1.0, z), Vector3(x, ground_ref - 3.0, z), 1, skip)
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


func _passage(main: Ep01V3Main, bench: Node3D) -> void:
	var space := main.get_world_3d().direct_space_state
	var bx := bench.global_transform.basis.x.normalized()
	var bc := bench.global_position
	ground_ref = bc.y
	var tree3 := Vector3(TREE.x, bc.y, TREE.y)
	var e0 := bc + bx * 1.0
	var e1 := bc - bx * 1.0
	var end := e0 if e0.distance_to(tree3) < e1.distance_to(tree3) else e1
	var axis := Vector3(end.x - tree3.x, 0, end.z - tree3.z)
	var dist := axis.length()
	axis = axis.normalized()
	var across := Vector3(-axis.z, 0, axis.x)
	# atores (herois, NPCs) nao sao obstaculo do mundo: so o que e cenario, kit, banco e missao
	var skip: Array[RID] = []
	for a: Node in main.actors.values():
		if a is CollisionObject3D:
			skip.append((a as CollisionObject3D).get_rid())
	var best_d := -1.0
	for k in 41:
		var d := dist * float(k) / 40.0
		var ok := true
		# folga de MARGIN dos dois lados: a capsula do heroi cabe no centro e deslocada MARGIN para o tronco e para o banco
		for off in [-MARGIN, 0.0, MARGIN]:
			var c := tree3 + axis * (d + float(off))
			c.y = _ground(space, c.x, c.z, skip)
			ok = ok and _free_at(space, c, CAP_R, skip)
		if ok:
			if best_d < 0.0 or absf(d - dist * 0.55) < absf(best_d - dist * 0.55):
				best_d = d
	r.check(best_d >= 0.0, "G32: vao tronco->banco (%.2f m) tem corte livre para a capsula com %.2f m de folga de cada lado (centro a %.2f m do tronco)"
		% [dist, MARGIN, best_d])
	if best_d < 0.0:
		return
	# anda em linha reta pelo vao, de 2 m de um lado a 2 m do outro
	var mid := tree3 + axis * best_d
	var from := mid - across * 2.0
	var to := mid + across * 2.0
	from.y = _ground(space, from.x, from.z, skip) + 0.05
	var body := CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = CAP_R
	cap.height = CAP_H
	cs.shape = cap
	cs.position.y = CAP_H * 0.5
	body.add_child(cs)
	main.add_child(body)
	for rid in skip:
		body.add_collision_exception_with(instance_from_id(PhysicsServer3D.body_get_object_instance_id(rid)) as PhysicsBody3D)
	body.global_position = from
	await r.tree.physics_frame
	var dt := 1.0 / 60.0
	var worst_off := 0.0
	var arrived := false
	for i in 600:
		var d2 := Vector2(to.x - body.global_position.x, to.z - body.global_position.z)
		if d2.length() < 0.2:
			arrived = true
			break
		var v := Vector3(across.x, 0, across.z) * 2.6
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = -0.5 if body.is_on_floor() else body.velocity.y - 20.0 * dt
		body.move_and_slide()
		var off := absf((body.global_position - mid).dot(axis))
		worst_off = maxf(worst_off, off)
		await r.tree.physics_frame
	r.check(arrived and worst_off < 0.1, "G32: capsula do heroi atravessa o vao em linha reta (chegou %s, desvio %.2f m)"
		% [arrived, worst_off])
	body.queue_free()
