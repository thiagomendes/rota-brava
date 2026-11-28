extends RefCounted
## RB-R1 G28b (art3d): arvores de galhos com placas recortadas (opcao E do estudo G28) no kit do mundo v3.
## Guarda geometrica e de material: cada arvore do kit tem casca + placas `wv2_leafcard`; o material das placas e de
## recorte (alpha scissor, sem cull, cobertura no mipmap), a densidade por nivel de qualidade chega na base e na variante
## pontilhada do G24a2, e cada arvore ficou abaixo do teto de tris (a arvore de esferas tinha 4.952 / 2.232 / 3.672).
## Nao comprova gosto nem desempenho no aparelho: isso e visto nas capturas (tools/capture_g28b.gd) e no tablet.

const KIT_GLB := "res://assets/models/environment_v2/wv2_kit.glb"
## teto de tris por arvore (G28b): G e M bem abaixo da antiga; a coluna pode passar um pouco da antiga (2.232)
const MAX_TRIS := {"tree_a": 3000, "tree_b": 2800, "tree_c": 2500}


func run(r) -> void:
	var kit := (load(KIT_GLB) as PackedScene).instantiate()
	for k: String in MAX_TRIS:
		var mi := kit.find_child("kit_" + k, true, false) as MeshInstance3D
		r.check(mi != null and mi.mesh != null, "g28b: %s no kit" % k)
		if mi == null:
			continue
		var names: Array[String] = []
		var tris := 0
		var card_alpha_ok := true
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			names.append(m.resource_name if m != null else "")
			var arr := mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3
			if names[-1] == "wv2_leafcard":
				var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
				var lo := 1.0
				var hi := 0.0
				for c in cols:
					lo = minf(lo, c.a)
					hi = maxf(hi, c.a)
				card_alpha_ok = cols.size() > 0 and lo <= 0.01 and hi > 0.9
		r.check("wv2_bark" in names and "wv2_leafcard" in names and names.size() == 2,
			"g28b: %s = casca + placas, 2 superficies (%s)" % [k, names])
		r.check(tris > 0 and tris <= int(MAX_TRIS[k]), "g28b: %s com %d tris (teto %d)" % [k, tris, MAX_TRIS[k]])
		r.check(card_alpha_ok, "g28b: %s guarda a ordem das placas no alpha da cor de vertice (0 = estrutura ... ~1)" % k)
	kit.free()
	var lc := WV2Materials.get_material("wv2_leafcard") as ShaderMaterial
	r.check(lc != null and lc.shader != null, "g28b: wv2_leafcard registrado em WV2Materials")
	if lc == null:
		return
	var code := lc.shader.code
	r.check(code.contains("cull_disabled") and code.contains("ALPHA_SCISSOR_THRESHOLD") and not code.contains("blend_"),
		"g28b: placas com alpha scissor, sem cull, sem blend")
	r.check(code.contains("dFdx") and code.contains("mip_coverage"), "g28b: cobertura do recorte preservada no mipmap")
	r.check(lc.get_shader_parameter("leaf_tex") is Texture2D, "g28b: textura das placas carregada")
	var v := WV2Materials.occl_variant(lc) as ShaderMaterial
	r.check(v != null and v != lc, "g28b: placas tem variante pontilhada (G24a2)")
	WV2Materials.set_foliage_density(0.6)
	r.check(is_equal_approx(float(lc.get_shader_parameter("foliage_density")), 0.6)
		and is_equal_approx(float(v.get_shader_parameter("foliage_density")), 0.6), "g28b: densidade 0,6 na base e na variante")
	WV2Materials.set_foliage_density(1.0)
	r.check(is_equal_approx(float(lc.get_shader_parameter("foliage_density")), 1.0), "g28b: densidade volta a 1")
	r.check(WV2Materials.FOLIAGE_DENSITY.has("medio") and float(WV2Materials.FOLIAGE_DENSITY["medio"]) < 1.0,
		"g28b: gancho de densidade por nivel (medio < 1)")
