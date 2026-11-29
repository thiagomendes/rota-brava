extends RefCounted
## RB-M1 M1-P4 (art3d): cenario fixo da vila em pedacos com versao de longe (wv2_static.glb gerado por
## source_art/environment_v2/wv3_chunks.py). Prova: a cena tem as celulas de perto (c_*), o terreno grosso (t_*) e as de
## longe (c_*_far) com par de perto; `alto` (e medio/baixo) so desenha as de perto, sem visibility_parent, como antes;
## `minimo` (Quality.static_lod_enabled) liga a de longe a partir de VillageWorld.STATIC_LOD_M; o override `lod_static`
## manda nos dois sentidos; a de longe tem a mesma pegada da de perto e bem menos triangulos; nenhum pedaco ganha corte
## por distancia (visibility_range_end). Nao comprova visual nem desempenho (ver captures/m1-p4/ e o probe_quality.gd).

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
	var near := 0
	var terrain := 0
	var others := 0
	for c in st.get_children():
		var n := String(c.name)
		if n.ends_with("_far"):
			continue
		if n.begins_with("c_"):
			near += 1
		elif n.begins_with("t_"):
			terrain += 1
		else:
			others += 1
	r.check(near >= 10 and terrain >= 1 and others == 0,
		"M1-P4 cenario em pedacos: %d celulas de perto, %d de terreno, %d fora do padrao" % [near, terrain, others])
	r.check(world.static_lod_pairs.size() >= 5, "M1-P4 %d celulas com versao de longe (par perto/longe)" % world.static_lod_pairs.size())
	var far_n := 0
	for c in st.get_children():
		far_n += int(String(c.name).ends_with("_far"))
	r.check(far_n == world.static_lod_pairs.size(), "M1-P4 toda celula de longe tem a de perto (%d/%d)" % [world.static_lod_pairs.size(), far_n])
	# pegada e peso: a de longe cobre a mesma area e tem bem menos triangulos
	var foot_ok := true
	var near_t := 0
	var far_t := 0
	for pair: Array in world.static_lod_pairs:
		var a := (pair[0] as MeshInstance3D).get_aabb()
		var b := (pair[1] as MeshInstance3D).get_aabb()
		foot_ok = foot_ok and a.grow(1.0).encloses(b)
		near_t += (pair[0] as MeshInstance3D).mesh.get_faces().size() / 3
		far_t += (pair[1] as MeshInstance3D).mesh.get_faces().size() / 3
	r.check(foot_ok, "M1-P4 a versao de longe fica dentro da caixa da de perto (+1 m)")
	r.check(far_t > 0 and far_t * 4 < near_t, "M1-P4 versao de longe com %d triangulos contra %d de perto" % [far_t, near_t])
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
	r.check(q.static_lod_enabled() and _state(world) == "on", "M1-P4 minimo: versao de longe ligada a %.0f m (%s)" % [
		VillageWorld.STATIC_LOD_M, _state(world)])
	var no_end := true
	for c in st.get_children():
		no_end = no_end and (c as GeometryInstance3D).visibility_range_end == 0.0
	r.check(no_end, "M1-P4 minimo: nenhum pedaco com corte por distancia (so troca perto/longe)")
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


## "on" (todas as de longe visiveis com inicio de alcance e a de perto com visibility_parent nelas), "off" (todas as de
## longe ocultas e nenhuma de perto com visibility_parent) ou "misto".
func _state(world: VillageWorld) -> String:
	var on := 0
	var off := 0
	for pair: Array in world.static_lod_pairs:
		var n := pair[0] as MeshInstance3D
		var f := pair[1] as MeshInstance3D
		if f.visible and n.visibility_parent == n.get_path_to(f) and is_equal_approx(f.visibility_range_begin, VillageWorld.STATIC_LOD_M):
			on += 1
		elif not f.visible and n.visibility_parent.is_empty():
			off += 1
	if on == world.static_lod_pairs.size():
		return "on"
	if off == world.static_lod_pairs.size():
		return "off"
	return "misto %d/%d" % [on, off]
