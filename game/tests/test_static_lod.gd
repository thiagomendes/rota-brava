extends RefCounted
## RB-M1 M1-P4 (art3d): cenario fixo da vila em pedacos com versao de longe (wv2_static.glb gerado por
## source_art/environment_v2/wv3_chunks.py). Prova: a cena tem as celulas de cenario (c_*), os grupos de casas (h_*), o
## terreno grosso (t_*) e as de longe (h_*_far) com par de perto; `alto` (e medio/baixo) so desenha as de perto, sem
## visibility_parent, como antes; `minimo` (Quality.static_lod_enabled) liga a de longe; o override `lod_static` manda
## nos dois sentidos; a de longe tem a mesma pegada da de perto e bem menos triangulos; nenhum pedaco ganha corte por
## distancia, nem com o static_cull_m da Quality ligado (r2); varredura da camera: com a de longe ativa, nenhuma casa
## a menos de VillageWorld.STATIC_LOD_HOUSE_M (r2). Nao comprova visual nem desempenho (ver captures/m1-p4/ e o
## probe_quality.gd).

const WORLD := "res://worlds/village_v3/village_world.tscn"

var r
var q: QualityService


func run(runner) -> void:
	r = runner
	q = r.tree.root.get_node(^"Quality") as QualityService
	var old_level := q.level
	var old_override := q.override
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	r.tree.root.add_child(world)
	await r.frames(2)
	var st := world.get_node(^"Static")
	var cells := 0
	var houses := 0
	var terrain := 0
	var others := 0
	for c in st.get_children():
		var n := String(c.name)
		if n.ends_with("_far") or n.ends_with("_mid"):
			continue
		if n.begins_with("c_"):
			cells += 1
		elif n.begins_with("h_"):
			houses += 1
		elif n.begins_with("t_"):
			terrain += 1
		else:
			others += 1
	r.check(cells >= 5 and houses >= 10 and terrain >= 1 and others == 0,
		"M1-P4 cenario em pedacos: %d celulas, %d grupos de casas, %d de terreno, %d fora do padrao" % [cells, houses, terrain, others])
	r.check(world.static_lod_pairs.size() == houses,
		"M1-P4 todo grupo de casas tem versao de longe (%d/%d)" % [world.static_lod_pairs.size(), houses])
	var far_n := 0
	var mid_n := 0
	for c in st.get_children():
		far_n += int(String(c.name).ends_with("_far"))
		mid_n += int(String(c.name).ends_with("_mid"))
	r.check(far_n == world.static_lod_pairs.size(), "M1-P4 toda de longe tem a de perto (%d/%d)" % [world.static_lod_pairs.size(), far_n])
	var mid_ok := mid_n == far_n
	for pair: Array in world.static_lod_pairs:
		mid_ok = mid_ok and pair[3] != null
	r.check(mid_ok, "M1-P4r2 todo grupo tem a casa media do minimo (%d/%d)" % [mid_n, far_n])
	# pegada e peso: a de longe cobre a mesma area e tem bem menos triangulos
	var foot_ok := true
	var near_t := 0
	var far_t := 0
	var mid_t := 0
	for pair: Array in world.static_lod_pairs:
		var a := (pair[0] as MeshInstance3D).get_aabb()
		var b := (pair[1] as MeshInstance3D).get_aabb()
		var m := (pair[3] as MeshInstance3D).get_aabb()
		foot_ok = foot_ok and a.grow(1.0).encloses(b) and a.grow(0.01).encloses(m)
		near_t += (pair[0] as MeshInstance3D).mesh.get_faces().size() / 3
		far_t += (pair[1] as MeshInstance3D).mesh.get_faces().size() / 3
		mid_t += (pair[3] as MeshInstance3D).mesh.get_faces().size() / 3
	r.check(foot_ok, "M1-P4 longe e media ficam dentro da caixa da de perto (+1 m / +1 cm)")
	r.check(far_t > 0 and far_t * 4 < near_t, "M1-P4 versao de longe com %d triangulos contra %d de perto" % [far_t, near_t])
	r.check(mid_t > far_t and mid_t < near_t, "M1-P4r2 casa media com %d triangulos (perto %d, longe %d)" % [mid_t, near_t, far_t])
	# alto: so as de perto, sem visibility_parent (o desenho de antes)
	q.override = {}
	q.set_level("alto", false, false)
	await r.frames(1)
	r.check(not q.static_lod_enabled() and _state(world) == "off", "M1-P4 alto: LOD do cenario desligado (%s)" % _state(world))
	for lv in ["medio", "baixo"]:
		q.set_level(lv, false, false)
		await r.frames(1)
		r.check(_state(world) == "off", "M1-P4 %s: LOD do cenario desligado (%s)" % [lv, _state(world)])
	q.set_level("minimo", false, false)
	await r.frames(1)
	r.check(q.static_lod_enabled() and _state(world) == "on", "M1-P4 minimo: versao de longe ligada (%s)" % _state(world))
	var no_end := true
	for c in st.get_children():
		no_end = no_end and (c as GeometryInstance3D).visibility_range_end == 0.0
	r.check(no_end, "M1-P4 minimo: nenhum pedaco com corte por distancia (so troca perto/longe)")
	# r2: com o corte por distancia da Quality LIGADO, nenhum pedaco do cenario some (grupo rb_keep_visible)
	var lv_min: Dictionary = (q.profiles["levels"] as Dictionary)["minimo"]
	var old_cull: Variant = lv_min.get("static_cull_m")
	lv_min["static_cull_m"] = 45.0
	q.set_level("minimo", false, false)
	await r.frames(1)
	var kept := true
	var small := 0
	for c in st.get_children():
		var mi := c as MeshInstance3D
		var a := mi.get_aabb()
		small += int(maxf(a.size.x, maxf(a.size.y, a.size.z)) < 25.0)
		kept = kept and mi.visibility_range_end == 0.0 and not QualityService.cullable(mi, 25.0)
	r.check(kept and small > 0, "M1-P4r2 static_cull_m ligado: nenhum dos %d pedacos (%d com menos de 25 m) entra no corte" % [
		st.get_child_count(), small])
	lv_min["static_cull_m"] = old_cull
	q.set_level("minimo", false, false)
	await r.frames(1)
	_sweep(world)
	# override lod_static nos dois sentidos (varredura com e sem LOD)
	q.override = {"lod_static": false}
	q.set_level("minimo", false, false)
	await r.frames(1)
	r.check(_state(world) == "off", "M1-P4 override lod_static=false no minimo desliga (%s)" % _state(world))
	q.override = {"lod_static": true}
	q.set_level("alto", false, false)
	await r.frames(1)
	r.check(_state(world) == "on", "M1-P4 override lod_static=true no alto liga (%s)" % _state(world))
	q.override = {}
	q.set_level("alto", false, false)
	await r.frames(1)
	r.check(_state(world) == "off", "M1-P4 de volta ao alto: igual ao inicio (%s)" % _state(world))
	# vila carregada de novo ja nasce no estado do nivel (gancho chamado no build)
	q.set_level("minimo", false, false)
	var w2 := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	r.tree.root.add_child(w2)
	await r.frames(2)
	r.check(_state(w2) == "on", "M1-P4 vila carregada no minimo ja nasce com a versao de longe (%s)" % _state(w2))
	w2.queue_free()
	world.queue_free()
	q.override = old_override
	q.set_level(old_level, false, false)
	await r.frames(1)


## r2: varredura da camera (XZ a cada 1 m em x -70..70, z -60..50; alturas 1,95 / 4 / 8 / 14 m). A de longe pode estar
## ativa quando a camera esta a >= inicio - margem do centro da caixa dela (a Godot mede ate o centro; a margem e a
## histerese). Para cada grupo: menor distancia camera <-> caixa da casa de perto nessas posicoes (tem de ser >=
## STATIC_LOD_HOUSE_M) e a menor distancia possivel camera <-> vertice da casa em qualquer posicao (conta exata:
## inicio - margem - maior distancia de um vertice ao centro), impressas por grupo.
func _sweep(world: VillageWorld) -> void:
	var worst_box := 1e9
	var worst_vert := 1e9
	var lines: PackedStringArray = []
	for pair: Array in world.static_lod_pairs:
		var near := pair[0] as MeshInstance3D
		var far := pair[1] as MeshInstance3D
		var r0 := float(pair[2]) - far.visibility_range_begin_margin
		var fc := (far.global_transform * far.get_aabb()).get_center()
		var nb := near.global_transform * near.get_aabb()
		var best := 1e9
		for y: float in [1.95, 4.0, 8.0, 14.0]:
			for xi in range(-70, 71):
				for zi in range(-60, 51):
					var cam := Vector3(xi, y, zi)
					if cam.distance_to(fc) < r0:
						continue
					var p := Vector3(clampf(cam.x, nb.position.x, nb.end.x), clampf(cam.y, nb.position.y, nb.end.y),
						clampf(cam.z, nb.position.z, nb.end.z))
					best = minf(best, cam.distance_to(p))
		var far_v := 0.0
		for v in near.mesh.get_faces():
			far_v = maxf(far_v, fc.distance_to(near.global_transform * v))
		var exact := r0 - far_v
		worst_box = minf(worst_box, best)
		worst_vert = minf(worst_vert, exact)
		lines.append("%s inicio=%.1f caixa>=%.1f casa>=%.1f" % [near.name, float(pair[2]), best, exact])
	print("[M1-P4r2] varredura: ", ", ".join(lines))
	r.check(worst_box >= VillageWorld.STATIC_LOD_HOUSE_M - 0.01,
		"M1-P4r2 varredura: com a de longe ativa, a caixa da casa de perto mais proxima fica a %.1f m (>= %.0f)" % [
			worst_box, VillageWorld.STATIC_LOD_HOUSE_M])
	r.check(worst_vert >= VillageWorld.STATIC_LOD_HOUSE_M - 0.01,
		"M1-P4r2 com a de longe ativa, nenhum vertice de casa a menos de %.1f m da camera (>= %.0f)" % [
			worst_vert, VillageWorld.STATIC_LOD_HOUSE_M])


## "on" (de perto oculta; media visivel com a de longe como visibility_parent; de longe visivel com o inicio do grupo),
## "off" (so a de perto, sem visibility_parent; media e longe ocultas) ou "misto".
func _state(world: VillageWorld) -> String:
	var on := 0
	var off := 0
	for pair: Array in world.static_lod_pairs:
		var n := pair[0] as MeshInstance3D
		var f := pair[1] as MeshInstance3D
		var m := pair[3] as MeshInstance3D
		if f.visible and not n.visible and m.visible and m.visibility_parent == m.get_path_to(f) \
				and is_equal_approx(f.visibility_range_begin, float(pair[2])):
			on += 1
		elif not f.visible and n.visible and not m.visible and n.visibility_parent.is_empty() and m.visibility_parent.is_empty():
			off += 1
	if on == world.static_lod_pairs.size():
		return "on"
	if off == world.static_lod_pairs.size():
		return "off"
	return "misto %d/%d" % [on, off]
