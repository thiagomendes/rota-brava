extends RefCounted
## RB-M1 M1-P1: niveis de qualidade (autoload Quality). Mapeamento GPU -> nivel, valores de cada nivel no Viewport,
## no Engine e nos nos (ambiente, luzes, folhagem) da vila e do palco da intro (Farol7Base), `alto` igual ao visual
## atual (nada muda em relacao ao que a cena e o projeto definem), volta de `baixo` para `alto` restaura tudo, descida
## automatica simulada e formato da linha RB_PERF. Nao mede desempenho (headless).

const WORLD := "res://worlds/village_v3/village_world.tscn"
const STAGE := "res://worlds/farol7_base/farol7_base.tscn"

var r
var q: QualityService


func run(runner) -> void:
	r = runner
	q = r.tree.root.get_node(^"Quality") as QualityService
	var saved_level := q.level
	var saved_source := q.source
	var saved_save := q.save_enabled
	q.save_enabled = false
	_test_detect()
	_test_perf_format()
	await _test_levels_on_scenes()
	_test_auto_down()
	_test_foliage_density()
	_test_perf_file()
	_test_override_absent()
	await _test_override_applied()
	_test_perf_extra()
	_test_override_expiry()
	_test_cpu_ms()
	await _test_minimo()
	await _test_festa_lights()
	await _test_cpu_clock()
	_test_static_lod_hook()
	await _test_lights_list()
	q.source = saved_source
	q.set_level(saved_level, false, false)
	q.save_enabled = saved_save


func _hw(os_name: String, gpu: String, cores: int = 8, screen := Vector2i(2560, 1600)) -> Dictionary:
	return {"os": os_name, "gpu": gpu, "vendor": "", "cores": cores, "screen": screen}


func _test_detect() -> void:
	var p := q.profiles
	var cases := [
		[_hw("Android", "Mali-G57 MC2"), "minimo", "Redmi Pad 2 (Mali-G57 MC2)"],
		[_hw("Android", "Mali-G57"), "baixo", "Mali-G57 sem contagem"],
		[_hw("Android", "Mali-G68 MC4"), "baixo", "Mali-G68 MC4 (linha media)"],
		[_hw("Android", "Mali-G68 MC6"), "medio", "Mali-G68 MC6"],
		[_hw("Android", "Mali-G52 MC2"), "minimo", "Mali-G52 MC2"],
		[_hw("Android", "PowerVR Rogue GE8320"), "baixo", "PowerVR"],
		[_hw("Android", "Adreno (TM) 610"), "baixo", "Adreno 610"],
		[_hw("Android", "Adreno (TM) 506"), "baixo", "Adreno 506"],
		[_hw("Android", "Adreno (TM) 650"), "medio", "Adreno 650"],
		[_hw("Android", "Adreno (TM) 740"), "alto", "Adreno 740"],
		[_hw("Android", "Samsung Xclipse 540"), "alto", "Galaxy Tab S10 FE (Xclipse 540)"],
		[_hw("iOS", "Apple A15 GPU", 6, Vector2i(1170, 2532)), "alto", "iPhone"],
		[_hw("Android", "Samsung Xclipse 540", 4), "medio", "GPU boa com 4 nucleos desce um"],
		[_hw("Android", "Mali-G57 MC2", 4), "minimo", "nunca abaixo de minimo"],
		[_hw("Android", "Adreno (TM) 740", 8, Vector2i(3000, 2000)), "medio", "tela acima de 4,5 Mpx desce um"],
		[_hw("Android", "Adreno (TM) 642L"), "medio", "Adreno 642L (letra depois do numero)"],
		[_hw("Android", "PowerVR B-Series BXM-8-256"), "baixo", "PowerVR B-Series"],
		[_hw("Android", "Mali-G610 MC6"), "medio", "Mali-G610 MC6"],
		[_hw("Android", "Mali-G615 MC2"), "baixo", "Mali-G615 MC2 (linha media)"],
		[_hw("Android", "Mali-G52"), "baixo", "Mali-G52 sem contagem"],
		[_hw("Android", "Mali-G51 MC1"), "minimo", "Mali-G51 MC1"],
		[_hw("Windows", "Mali-G57 MC2", 2), "alto", "desktop e sempre alto"],
		[_hw("Linux", "llvmpipe (LLVM 15.0.7, 256 bits)", 4), "alto", "Linux desktop"],
	]
	for c: Array in cases:
		var got: Array = QualityService.detect(c[0], p)
		r.check(got[0] == c[1], "M1-P1 deteccao: %s -> %s (veio %s: %s)" % [c[2], c[1], got[0], got[1]])


func _test_perf_format() -> void:
	var line := QualityService.format_perf_line(35.4, 29.86, 24.1, 38.26, "baixo", 0.5, "Game Intro")
	r.check(line == "RB_PERF t=35 fps_avg=29.9 fps_min=24.1 p95_ms=38.3 level=baixo scale=0.50 scene=Game_Intro",
		"M1-P1 formato RB_PERF: " + line)
	var re := RegEx.create_from_string(
		"^RB_PERF t=\\d+ fps_avg=[\\d.]+ fps_min=[\\d.]+ p95_ms=[\\d.]+ level=(alto|medio|baixo) scale=[\\d.]+ scene=\\S+$")
	r.check(re.search(line) != null, "M1-P1 RB_PERF casa o regex do leitor (android-install.ps1 -Perf)")
	var frames := PackedFloat32Array()
	for i in 19:
		frames.append(1.0 / 30.0)
	frames.append(0.1)
	var s: Array = QualityService.frame_stats(frames)
	r.check(absf(float(s[1]) - 10.0) < 0.01, "M1-P1 fps_min = pior quadro (100 ms -> 10 fps): %.2f" % s[1])
	r.check(absf(float(s[2]) - 33.33) < 0.1, "M1-P1 p95 de 20 quadros ignora 1 pico: %.2f ms" % s[2])
	r.check(absf(float(s[0]) - 20.0 / (19.0 / 30.0 + 0.1)) < 0.01, "M1-P1 fps medio = quadros / tempo")


## Snapshot de tudo que o nivel pode mexer.
func _snap(root: Node) -> Dictionary:
	var vp: Window = r.tree.root
	var out := {"vp": [vp.scaling_3d_scale, vp.scaling_3d_mode, vp.msaa_3d, vp.mesh_lod_threshold, Engine.max_fps]}
	for n: Node in root.find_children("*", "", true, false):
		var k := str(root.get_path_to(n))
		if n is WorldEnvironment and (n as WorldEnvironment).environment != null:
			var e := (n as WorldEnvironment).environment
			out[k] = [e.glow_enabled, e.ssao_enabled, e.ssil_enabled, e.sky.radiance_size if e.sky != null else -1]
		elif n is DirectionalLight3D:
			var d := n as DirectionalLight3D
			out[k] = [d.shadow_enabled, d.directional_shadow_max_distance, d.directional_shadow_mode, d.directional_shadow_blend_splits]
		elif n is Light3D:
			out[k] = [(n as Light3D).shadow_enabled, (n as Light3D).distance_fade_begin, QualityService.omni_lit(n as Light3D),
				(n as OmniLight3D).omni_range if n is OmniLight3D else 0.0]
		elif n is MultiMeshInstance3D:
			out[k] = [(n as GeometryInstance3D).visibility_range_end]
	return out


func _test_levels_on_scenes() -> void:
	var holder := Node3D.new()
	holder.name = "QualityTest"
	q.set_level("alto", false, false)
	var vp_ref: Array = [r.tree.root.scaling_3d_scale, r.tree.root.scaling_3d_mode, r.tree.root.msaa_3d,
		r.tree.root.mesh_lod_threshold, Engine.max_fps]
	var g := q.original_global()
	r.check(vp_ref == [g["scale_3d"], g["scaling_mode"], g["msaa_3d"], g["lod_threshold"], g["max_fps"]],
		"M1-P1 alto: viewport e max_fps iguais aos do projeto %s" % [vp_ref])
	r.check(is_equal_approx(float(vp_ref[0]), 1.0) and int(vp_ref[4]) == 0 and int(vp_ref[2]) == 0,
		"M1-P1 alto: escala 1.0, sem trava de fps, sem MSAA (como hoje)")
	var world := (load(WORLD) as PackedScene).instantiate()
	var stage := (load(STAGE) as PackedScene).instantiate()
	holder.add_child(world)
	holder.add_child(stage)
	# referencia: valores da cena montada, lidos antes do ajuste (o Quality aplica no fim do quadro)
	r.tree.root.add_child(holder)
	var scene_vals := _snap(holder)
	await r.frames(2)
	var alto := _snap(holder)
	r.check(scene_vals.size() > 10, "M1-P1 snapshot pegou ambiente, luzes e folhagem (%d itens)" % scene_vals.size())
	r.check(alto == scene_vals, "M1-P1 alto: vila e palco da intro identicos ao que a cena define")
	var grass := holder.find_child("grass_tuft", true, false) as MultiMeshInstance3D
	var sun := world.get_node(^"Sun") as DirectionalLight3D
	var env := (world.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	var stage_lights := 0
	for n in stage.find_children("*", "Light3D", true, false):
		stage_lights += 1
	r.check(grass != null and stage_lights > 0, "M1-P1 cena tem grama e o palco tem %d luzes" % stage_lights)

	q.set_level("baixo", false, false)
	var p := q.params("baixo")
	var vp: Window = r.tree.root
	r.check(is_equal_approx(vp.scaling_3d_scale, float(p["scale_3d"])) and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR,
		"M1-P1 baixo: escala 3D %.2f bilinear" % vp.scaling_3d_scale)
	r.check(Engine.max_fps == 30 and vp.msaa_3d == Viewport.MSAA_DISABLED and is_equal_approx(vp.mesh_lod_threshold, 4.0),
		"M1-P1 baixo: 30 fps, sem MSAA, LOD bias 4")
	r.check(not env.glow_enabled and not env.ssao_enabled and not env.ssil_enabled, "M1-P1 baixo: glow/SSAO/SSIL desligados na vila")
	r.check(env.sky.radiance_size == Sky.RADIANCE_SIZE_32, "M1-P1 baixo: radiancia do ceu 32")
	r.check(sun.shadow_enabled and is_equal_approx(sun.directional_shadow_max_distance, 30.0)
		and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL,
		"M1-P1 baixo: sol com sombra ortogonal ate 30 m")
	var pos_shadow := false
	var stage_dirs_ok := true
	for n in holder.find_children("*", "Light3D", true, false):
		if n is DirectionalLight3D:
			stage_dirs_ok = stage_dirs_ok and (n as DirectionalLight3D).directional_shadow_max_distance <= 30.0
		elif (n as Light3D).shadow_enabled:
			pos_shadow = true
	var lamp: OmniLight3D = null
	for n in world.find_children("*", "OmniLight3D", true, false):
		if (n as Light3D).distance_fade_enabled:
			lamp = n
			break
	r.check(lamp != null and is_equal_approx(lamp.distance_fade_begin, float(lamp.get_meta(QualityService.META)["begin"]) * 0.5),
		"M1-P1 baixo: luzes locais somem na metade da distancia")
	r.check(not pos_shadow and stage_dirs_ok, "M1-P1 baixo: nenhuma luz pontual com sombra; sol do palco da intro tambem reduzido")
	var g_end := float((grass.get_meta(QualityService.META) as Dictionary)["end"])
	r.check(is_equal_approx(grass.visibility_range_end, g_end * 0.5), "M1-P1 baixo: grama ate %.1f m (era %.1f)" % [grass.visibility_range_end, g_end])
	# no novo entrando ja em baixo (intro instancia o palco depois)
	var late := OmniLight3D.new()
	late.shadow_enabled = true
	holder.add_child(late)
	await r.frames(1)
	r.check(not late.shadow_enabled, "M1-P1 baixo: luz criada depois tambem segue o nivel")
	late.free()

	q.set_level("medio", false, false)
	r.check(is_equal_approx(vp.scaling_3d_scale, 0.75) and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR
		and Engine.max_fps == 30 and env.glow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"M1-P1 medio: escala 0.75 FSR1, 30 fps, glow, sol em 2 cortes")

	q.set_level("alto", false, false)
	r.check(_snap(holder) == scene_vals, "M1-P1 baixo -> alto restaura exatamente os valores da cena")
	r.check([vp.scaling_3d_scale, vp.scaling_3d_mode, vp.msaa_3d, vp.mesh_lod_threshold, Engine.max_fps] == vp_ref,
		"M1-P1 baixo -> alto restaura viewport e max_fps")
	holder.queue_free()
	await r.frames(1)


func _fresh_auto() -> void:
	q.source = "auto"
	q.auto_checked = false
	q._warm_t = 0.0
	q._scene_t = 99.0
	q.set_level("alto", false, false)
	q.source = "auto"


func _feed(fps: float, seconds: float) -> void:
	for i in int(fps * seconds):
		q.feed(1.0 / fps)


func _test_auto_down() -> void:
	var old_monitor := q.monitor_enabled
	q.monitor_enabled = false  # so os feed() abaixo contam
	q.playing_check = func() -> bool: return true
	_fresh_auto()
	_feed(22.0, 9.0)
	r.check(q.level == "alto" and q._win_t == 0.0, "M1-P1 primeiros 10 s apos a 1a cena 3D (shaders) nao contam")
	_feed(22.0, 25.0)
	r.check(q.level == "medio" and q.source == "auto_down" and q.auto_checked, "M1-P1 primeira janela a 22 fps -> medio, marca avaliado (%s)" % q.level)
	r.check(q.last_perf_line.begins_with("RB_PERF t=") and q.last_perf_line.contains("fps_avg=22.0"),
		"M1-P1 linha RB_PERF a cada 5 s: " + q.last_perf_line)
	q.source = "auto"  # mesmo como deteccao, com a marca nao avalia de novo
	_feed(10.0, 60.0)
	r.check(q.level == "medio", "M1-P1 no maximo uma descida: depois de avaliado nao desce de novo")
	_fresh_auto()
	_feed(40.0, 35.0)
	r.check(q.level == "alto" and q.auto_checked, "M1-P1 primeira janela boa marca avaliado sem descer")
	_feed(10.0, 60.0)
	r.check(q.level == "alto", "M1-P1 janela ruim depois da primeira avaliada nao conta")
	_fresh_auto()
	q.source = "manual"
	_feed(15.0, 60.0)
	r.check(q.level == "alto" and not q.auto_checked, "M1-P1 nivel escolhido a mao nao desce sozinho")
	_fresh_auto()
	q._warm_t = 99.0
	for i in 1500:
		q.feed(1.0 if i % 2 == 0 else 1.0 / 60.0)
	r.check(q.level == "alto", "M1-P1 quadros > 0,5 s (carregamento) nao contam na media")
	r.check(q.skip_reason(0.6) == "quadro_longo", "M1-P1 motivo: quadro longo")
	# pausa
	_fresh_auto()
	q._warm_t = 99.0
	r.tree.paused = true
	r.check(q.skip_reason(0.05) == "pausa", "M1-P1 motivo: pausa")
	_feed(10.0, 30.0)
	r.tree.paused = false
	r.check(q.level == "alto" and not q.auto_checked, "M1-P1 tempo em pausa nao conta")
	# cutscene
	var cs := Node.new()
	r.tree.root.add_child(cs)
	cs.add_to_group(&"rb_cutscene_playing")
	r.check(q.skip_reason(0.05) == "cutscene", "M1-P1 motivo: cutscene")
	_feed(10.0, 30.0)
	r.check(q.level == "alto" and not q.auto_checked, "M1-P1 tempo em cutscene nao conta")
	cs.free()
	# carregamento (SceneLoader ocupado)
	var sl := r.tree.root.get_node(^"SceneLoader") as SceneLoaderService
	var old_phase := sl.phase
	sl.phase = SceneLoaderService.Phase.LOADING
	r.check(q.skip_reason(0.05) == "carregando", "M1-P1 motivo: carregando")
	_feed(10.0, 30.0)
	r.check(q.level == "alto" and not q.auto_checked, "M1-P1 tempo de carregamento nao conta")
	sl.phase = old_phase
	# sem camera 3D
	q.playing_check = func() -> bool: return false
	r.check(q.skip_reason(0.05) == "sem_camera_3d", "M1-P1 motivo: sem camera 3D")
	q.playing_check = func() -> bool: return true
	r.check(q.skip_reason(0.05) == "", "M1-P1 quadro normal conta")
	q.auto_checked = false
	q.playing_check = Callable()
	q.monitor_enabled = old_monitor


## M1-P1b: o nivel chama o gancho do G28b (densidade das placas de folhagem) no material real.
func _test_foliage_density() -> void:
	var lc := WV2Materials.get_material("wv2_leafcard") as ShaderMaterial
	r.check(lc != null, "M1-P1b material das placas existe")
	if lc == null:
		return
	var v := WV2Materials.occl_variant(lc) as ShaderMaterial
	r.check(is_equal_approx(q.foliage_density_for("alto"), 1.0) and is_equal_approx(q.foliage_density_for("baixo"), 0.6),
		"M1-P1b tabela lida de WV2Materials.FOLIAGE_DENSITY (alto 1,0, baixo 0,6)")
	q.set_level("baixo", false, false)
	r.check(is_equal_approx(float(lc.get_shader_parameter("foliage_density")), 0.6)
		and is_equal_approx(float(v.get_shader_parameter("foliage_density")), 0.6),
		"M1-P1b baixo: placas (base e pontilhada) com densidade 0,6")
	q.set_level("alto", false, false)
	r.check(float(lc.get_shader_parameter("foliage_density")) == 1.0 and float(v.get_shader_parameter("foliage_density")) == 1.0
		and WV2Materials.foliage_density == 1.0, "M1-P1b baixo -> alto: densidade exatamente 1,0")
	# mundo carregando com o nivel ja em baixo: material novo nasce com a densidade do nivel
	q.set_level("baixo", false, false)
	WV2Materials._cache.erase("wv2_leafcard")
	var fresh := WV2Materials.get_material("wv2_leafcard") as ShaderMaterial
	r.check(is_equal_approx(float(fresh.get_shader_parameter("foliage_density")), 0.6),
		"M1-P1b material criado depois (mundo carregando) ja vem em 0,6")
	q.set_level("alto", false, false)
	r.check(float(fresh.get_shader_parameter("foliage_density")) == 1.0, "M1-P1b e volta a 1,0")


## M1-P1c: as linhas RB_PERF tambem vao para arquivo (no Android, a pasta externa do app, lida por adb pull).
func _test_perf_file() -> void:
	var path := OS.get_user_data_dir().path_join("rb_perf_test.log")
	q.perf_file_path = path
	q._perf_file_tried = false
	q._perf_file = null
	q.perf_out("RB_PERF_INFO teste=1")
	q.perf_out(QualityService.format_perf_line(5.0, 30.0, 25.0, 36.0, "baixo", 0.5, "Vila"))
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	r.check(lines.size() == 2 and lines[0] == "RB_PERF_INFO teste=1" and lines[1].begins_with("RB_PERF t=5 "),
		"M1-P1c linhas RB_PERF gravadas no arquivo (%d linhas)" % lines.size())
	var p := QualityService.load_profiles()
	r.check(str(p["perf_log"]["android_file"]) == "/sdcard/Android/data/com.thiagomendes.rotabrava/files/rb_perf.log",
		"M1-P1c caminho do arquivo no Android = pasta externa do app (o mesmo que o -Perf puxa)")
	q._perf_file = null
	q.perf_file_path = ""
	q._perf_file_tried = false
	DirAccess.remove_absolute(path)


## M1-P2: sem rb_override.json nada muda (headless nao le; arquivo ausente ou invalido = {}).
func _test_override_absent() -> void:
	r.check(q.override.is_empty() and QualityService.dev_start == "" and not QualityService.dev_bot,
		"M1-P2 headless sem --rb-override: override vazio, sem start/bot")
	r.check(q.override_path(true) == "", "M1-P2 headless nao procura o arquivo do aparelho")
	r.check(QualityService.load_override("").is_empty() and QualityService.load_override("user://nao_existe_rb.json").is_empty(),
		"M1-P2 arquivo ausente = override vazio")
	var bad := "user://rb_override_bad.json"
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string("[1, 2")
	f.close()
	r.check(QualityService.load_override(bad).is_empty(), "M1-P2 arquivo invalido = override vazio")
	for lv: String in QualityService.LEVELS:
		r.check(q.params(lv) == (q.profiles["levels"] as Dictionary)[lv], "M1-P2 sem override params(%s) = perfil do JSON" % lv)
	var good := "user://rb_override_ok.json"
	f = FileAccess.open(good, FileAccess.WRITE)
	f.store_string('{"level": "baixo", "sun_shadows": false, "start": "vila", "bot": true}')
	f.close()
	var o := QualityService.load_override(good)
	r.check(o.get("level") == "baixo" and o.get("sun_shadows") == false and o.get("bot") == true, "M1-P2 override lido do arquivo")
	DirAccess.remove_absolute(bad)
	DirAccess.remove_absolute(good)


func _test_override_applied() -> void:
	var saved_level := q.level
	var saved_source := q.source
	q.set_level("baixo", false, false)
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	r.tree.root.add_child(world)
	await r.frames(2)
	var sun := world.get_node(^"Sun") as DirectionalLight3D
	var env := (world.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	var grass := world.find_child("grass_tuft", true, false) as MultiMeshInstance3D
	var omnis: Array[OmniLight3D] = []
	for n in world.find_children("*", "OmniLight3D", true, false):
		if (n as OmniLight3D).visible:
			omnis.append(n)
	r.check(sun.shadow_enabled and grass.visible and env.adjustment_enabled and omnis.size() > 8,
		"M1-P2 baixo sem override: sol com sombra, grama visivel, ajuste de cor, %d omni acesas" % omnis.size())
	q.override = {"scale": 0.35, "sun_shadows": false, "grass": false, "post": false, "foliage_density": 0.3,
		"max_fps": 20, "msaa": 0, "max_omni": 8}
	q.set_level("baixo", false, false)
	q.limit_omni(8)
	var vp: Window = r.tree.root
	# conta em toda a arvore: outra cena de teste ainda viva tambem tem OmniLight (as 8 mais perto podem ser dela)
	var lit := 0
	for n in r.tree.root.find_children("*", "OmniLight3D", true, false):
		lit += int(QualityService.omni_lit(n as OmniLight3D))
	r.check(is_equal_approx(vp.scaling_3d_scale, 0.35) and Engine.max_fps == 20, "M1-P2 override: escala 0,35 e max_fps 20")
	r.check(not sun.shadow_enabled and not grass.visible and not env.glow_enabled and not env.adjustment_enabled,
		"M1-P2 override: sol sem sombra, grama oculta, sem pos-processamento")
	r.check(is_equal_approx(WV2Materials.foliage_density, 0.3), "M1-P2 override: densidade da folhagem 0,3")
	r.check(lit == 8, "M1-P2 override max_omni=8: %d omni acesas" % lit)
	q.override = {}
	q.set_level("baixo", false, false)
	lit = 0
	for l in omnis:
		lit += int(QualityService.omni_lit(l))
	r.check(sun.shadow_enabled and grass.visible and env.adjustment_enabled and lit == omnis.size()
		and is_equal_approx(vp.scaling_3d_scale, 0.5) and Engine.max_fps == 30 and is_equal_approx(WV2Materials.foliage_density, 0.6),
		"M1-P2 override removido: tudo volta ao baixo (%d omni)" % lit)
	# nivel pelo override
	q.override = {"level": "medio"}
	var old_save := q.save_enabled
	q.save_enabled = false
	q._resolve_start_level()
	r.check(q.level == "medio" and q.source == "override", "M1-P2 override level=medio forca o nivel (fonte override)")
	q.override = {}
	q.save_enabled = old_save
	q.source = saved_source
	q.set_level(saved_level, false, false)
	world.queue_free()
	await r.frames(1)


func _test_perf_extra() -> void:
	var line := QualityService.format_perf_line(10.0, 12.0, 8.0, 120.0, "baixo", 0.5, "Ep01",
		{"cpu_ms": 9.04, "phys_ms": 1.2, "rcpu_ms": 6.5, "rgpu_ms": 70.25, "draws": 300.4, "prims": 500000.0, "objs": 210.0,
		"lights": 12, "fps_cap": 30})
	r.check(line.ends_with("scene=Ep01 cpu_ms=9.0 phys_ms=1.2 rcpu_ms=6.5 rgpu_ms=70.2 draws=300 prims=500000 objs=210 lights=12 fps_cap=30")
		or line.ends_with("rgpu_ms=70.3 draws=300 prims=500000 objs=210 lights=12 fps_cap=30"),
		"M1-P2 RB_PERF com CPU, GPU, draws, luzes e fps_cap: " + line)
	var old := q.monitor_enabled
	q.monitor_enabled = false
	q._log_t = 0.0
	for i in 160:
		q.feed(1.0 / 30.0)
	r.check(q.last_perf_line.contains(" cpu_ms=") and q.last_perf_line.contains(" rgpu_ms=") and q.last_perf_line.contains(" lights=")
		and q.last_perf_line.contains(" fps_cap="), "M1-P2 linha real traz os campos novos: " + q.last_perf_line)
	q.monitor_enabled = old


## M1-P2r2: override esquecido no tablet nao vale depois de 2 h (expires ou idade do arquivo); medicao de render so com override.
func _test_override_expiry() -> void:
	var path := "user://rb_override_exp.json"
	var now := Time.get_unix_time_from_system()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"start": "vila", "bot": true, "expires": %d}' % int(now - 10))
	f.close()
	r.check(QualityService.load_override(path).is_empty(), "M1-P2r2 override com expires no passado e ignorado")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"start": "vila", "bot": true, "expires": %d}' % int(now + 3600))
	f.close()
	r.check(QualityService.load_override(path).get("bot") == true, "M1-P2r2 override dentro do prazo vale")
	# sem expires: so a idade do arquivo (mtime) pode recusar
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"bot": true}')
	f.close()
	r.check(not QualityService.load_override(path).is_empty(), "M1-P2r2 arquivo novo sem expires vale")
	var mt := float(FileAccess.get_modified_time(path))
	r.check(QualityService.load_override(path, mt + 3.0 * 3600.0).is_empty(), "M1-P2r2 arquivo sem expires com mais de 2 h e ignorado (mtime)")
	DirAccess.remove_absolute(path)
	r.check(not QualityService.measure_wanted({}) and QualityService.measure_wanted({"measure": true})
		and QualityService.measure_wanted({"level": "baixo"}), "M1-P2r2 medicao de render so com override")
	r.check(not q.measure_render, "M1-P2r2 sem override (jogo comum/headless) a medicao de render fica desligada")


func _test_lights_list() -> void:
	await r.frames(1)
	var base := q._pos_lights.size()
	var sizes: Array[int] = []
	for i in 3:
		var w := (load(WORLD) as PackedScene).instantiate()
		r.tree.root.add_child(w)
		await r.frames(1)
		sizes.append(q._pos_lights.size())
		w.free()
		await r.frames(1)
	r.check(sizes[0] > base and sizes[0] == sizes[1] and sizes[1] == sizes[2] and q._pos_lights.size() == base,
		"M1-P2r2 lista de luzes nao cresce ao carregar a vila 3 vezes (%d -> %s -> %d)" % [base, sizes, q._pos_lights.size()])


## M1-P3: cpu_ms = media por quadro de TIME_PROCESS (s) x 1000, sem quadros de carga; frame_ms = delta medio.
func _test_cpu_ms() -> void:
	q._acc.clear()
	q._acc_n = 0
	for i in 10:
		q._sample(1.0 / 30.0, 0.008, 0.0)
	q._sample(2.5, 0.004, 0.0)   # quadro de carga (delta longo): fora
	q._sample(1.0 / 30.0, 1.9, 0.0)  # quadro com 1,9 s de process (carregamento sincrono): fora
	var e := q.perf_extra()
	r.check(is_equal_approx(float(e["cpu_ms"]), 8.0) and q._acc_n == 10, "M1-P3 cpu_ms = 8,0 ms (10 quadros de 8 ms; cargas fora): %.2f" % e["cpu_ms"])
	r.check(absf(float(e["frame_ms"]) - 33.33) < 0.01, "M1-P3 frame_ms = delta medio 33,3 ms: %.2f" % e["frame_ms"])
	q._acc.clear()
	q._acc_n = 0


func _test_minimo() -> void:
	var p := q.params("minimo")
	r.check(p["sun_shadows"] == false and p["grass"] == false and p["glow"] == false and p["adjustment"] == false
		and int(p["max_omni"]) == 8 and is_equal_approx(q.foliage_density_for("minimo"), 0.3) and is_equal_approx(float(p["scale_3d"]), 0.5),
		"M1-P3 perfil minimo: sem sombra do sol, sem grama, sem pos, 8 omni, folhagem 0,3, escala 0,5")
	# descida automatica chega no minimo
	var old_monitor := q.monitor_enabled
	q.monitor_enabled = false
	q.playing_check = func() -> bool: return true
	q.source = "auto"
	q.auto_checked = false
	q._warm_t = 99.0
	q._scene_t = 99.0
	q.set_level("baixo", false, false)
	q.source = "auto"
	_feed(12.0, 25.0)
	r.check(q.level == "minimo", "M1-P3 descida automatica baixo -> minimo (%s)" % q.level)
	q.playing_check = Callable()
	q.monitor_enabled = old_monitor
	# corte por distancia na vila sem tocar no que e de missao
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	r.tree.root.add_child(world)
	var cam := Camera3D.new()
	cam.far = 4000.0
	world.add_child(cam)
	await r.frames(2)
	var sun := world.get_node(^"Sun") as DirectionalLight3D
	var grass := world.find_child("grass_tuft", true, false) as MultiMeshInstance3D
	r.check(not sun.shadow_enabled and not grass.visible, "M1-P3 minimo na vila: sol sem sombra e grama oculta")
	var culled := 0
	var big_kept := true
	for mi: MeshInstance3D in world.get_node(^"Static").find_children("*", "MeshInstance3D", false, false):
		if mi.visibility_range_end > 0.0:
			culled += 1
		var a := mi.get_aabb()
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) >= 25.0 and mi.visibility_range_end > 0.0:
			big_kept = false
	r.check(big_kept, "M1-P3 minimo: chao/ruas/praca (>= 25 m) nunca tem corte (%d pecas reais cortadas)" % culled)
	var props_ok := true
	for g: GeometryInstance3D in world.get_node(^"Props").find_children("*", "GeometryInstance3D", true, false):
		props_ok = props_ok and g.visibility_range_end == 0.0
	r.check(props_ok, "M1-P3 minimo: pecas de missao (Props) sem corte por distancia")
	# peca marcada como de missao (grupo) nunca entra no corte, mesmo pequena
	# peca pequena de cenario sem marcador em cima: entra no corte; com o grupo rb_keep_visible, sai
	var lv_min: Dictionary = (q.profiles["levels"] as Dictionary)["minimo"]
	lv_min["static_cull_m"] = 45.0  # desligado no perfil (sem ganho medido); ligado so aqui para provar o mecanismo
	var small := MeshInstance3D.new()
	small.mesh = BoxMesh.new()
	world.get_node(^"Static").add_child(small)
	small.global_position = Vector3(500, 0, 500)
	await r.frames(1)
	r.check(is_equal_approx(small.visibility_range_end, 45.0), "M1-P3 peca pequena de cenario some a 45 m no minimo (%.1f)" % small.visibility_range_end)
	small.add_to_group(&"rb_keep_visible")
	q.apply_node(small)
	r.check(small.visibility_range_end == 0.0, "M1-P3 peca no grupo rb_keep_visible sai do corte")
	small.free()
	lv_min["static_cull_m"] = null
	r.check(q.params("minimo")["static_cull_m"] == null, "M1-P3r2 corte por distancia desligado no perfil minimo")
	# marcadores de missao: a peca de cenario sob cada um (raio para baixo) nunca e cortada
	var under_ok := true
	var checked := 0
	for mk: Node in world.get_node(^"Markers").get_children():
		var m3 := mk as Node3D
		for mi: MeshInstance3D in world.get_node(^"Static").find_children("*", "MeshInstance3D", false, false):
			var box := mi.global_transform * mi.get_aabb()
			var pxz := Vector3(m3.global_position.x, box.get_center().y, m3.global_position.z)
			if box.grow(0.01).has_point(pxz):
				checked += 1
				if mi.visibility_range_end > 0.0:
					under_ok = false
	r.check(under_ok and checked > 0, "M1-P3 cenario sob os pontos de missao (%d pares marcador x peca) nunca e cortado" % checked)
	# far da camera por override
	q.override = {"far": 40.0}
	q.set_level("minimo", false, false)
	r.check(is_equal_approx(cam.far, 40.0), "M1-P3 override far=40 encurta a camera")
	q.override = {}
	q.set_level("alto", false, false)
	r.check(is_equal_approx(cam.far, 4000.0) and sun.shadow_enabled and grass.visible, "M1-P3 minimo -> alto devolve far, sombra e grama")
	var none := true
	for mi: MeshInstance3D in world.get_node(^"Static").find_children("*", "MeshInstance3D", false, false):
		none = none and mi.visibility_range_end == 0.0
	r.check(none, "M1-P3 alto: nenhum corte por distancia no cenario")
	world.queue_free()
	await r.frames(1)


## M1-P3r2: luz que o jogo apaga (festa acaba) nao volta acesa pela Quality.
func _test_festa_lights() -> void:
	var world := (load(WORLD) as PackedScene).instantiate() as VillageWorld
	r.tree.root.add_child(world)
	await r.frames(2)
	r.check(world.festa_lights.size() > 0, "M1-P3r2 vila tem %d luzes de festa" % world.festa_lights.size())
	q.set_level("minimo", false, false)
	world.set_festival(true)
	q.limit_omni(8)
	var lit_on := 0
	for l in world.festa_lights:
		lit_on += int(QualityService.omni_lit(l))
	r.check(lit_on <= 8, "M1-P3r2 festa ligada no minimo: no maximo 8 omni contando as da festa (%d da festa)" % lit_on)
	world.set_festival(false)
	q.limit_omni(8)
	q.limit_omni(8)
	var lit := 0
	for l in world.festa_lights:
		lit += int(l.is_visible_in_tree())
	r.check(lit == 0, "M1-P3r2 festa liga, festa desliga, minimo: nenhuma luz da festa acesa (%d)" % lit)
	q.set_level("alto", false, false)
	lit = 0
	for l in world.festa_lights:
		lit += int(l.is_visible_in_tree())
	r.check(lit == 0, "M1-P3r2 de volta ao alto, as luzes da festa seguem apagadas como o jogo deixou (%d)" % lit)
	world.queue_free()
	await r.frames(1)


class Burn8:
	extends Node
	var phys := false

	func _process(_d: float) -> void:
		if not phys:
			_spin(8000)

	func _physics_process(_d: float) -> void:
		if phys:
			_spin(6000)

	static func _spin(us: int) -> void:
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < us:
			pass


## M1-P4: cpu_ms vem do relogio proprio (primeiro e ultimo no do quadro), nao do TIME_PROCESS (maximo do segundo).
func _test_cpu_clock() -> void:
	var b := Burn8.new()
	r.tree.root.add_child(b)
	await r.frames(4)
	var proc := q.last_process_ms
	r.check(proc >= 7.5 and proc < 20.0, "M1-P4 relogio do quadro: no que gasta 8 ms no _process -> last_process_ms %.2f" % proc)
	b.phys = true
	await r.frames(6)
	r.check(q.last_physics_ms >= 5.5 or q.last_physics_ms == 0.0, "M1-P4 fisica medida a parte (0 se nao houve passo no quadro): %.2f" % q.last_physics_ms)
	var mx := 0.0
	for i in 6:
		await r.frames(1)
		mx = maxf(mx, q.last_physics_ms)
	r.check(mx >= 5.5, "M1-P4 no que gasta 6 ms no _physics_process aparece em last_physics_ms (max %.2f)" % mx)
	r.check(q.last_frame_cpu_ms == 0.0 or q.last_frame_cpu_ms >= q.last_process_ms,
		"M1-P4 frame_cpu_ms (inicio do quadro ate frame_pre_draw) >= script: %.2f >= %.2f" % [q.last_frame_cpu_ms, q.last_process_ms])
	b.queue_free()
	await r.frames(2)
	r.check(q.last_process_ms < 7.0, "M1-P4 sem o no pesado o process volta a cair (%.2f)" % q.last_process_ms)
	q._acc.clear()
	q._acc_n = 0
	for i in 5:
		q._sample(1.0 / 30.0, 0.004, 0.002)
	var e := q.perf_extra()
	r.check(is_equal_approx(float(e["cpu_ms"]), 6.0) and is_equal_approx(float(e["phys_ms"]), 2.0) and e.has("wait_ms"),
		"M1-P4 cpu_ms = process + fisica (4 + 2 = %.1f), phys_ms %.1f, wait_ms presente" % [e["cpu_ms"], e["phys_ms"]])
	q._acc.clear()
	q._acc_n = 0


func _test_static_lod_hook() -> void:
	var saved := q.level
	q.set_level("alto", false, false)
	r.check(not q.static_lod_enabled(), "M1-P4 alto: static_lod_enabled() == false (alto igual ao visual atual)")
	q.set_level("medio", false, false)
	r.check(not q.static_lod_enabled(), "M1-P4 medio: LOD do cenario desligado")
	q.set_level("baixo", false, false)
	r.check(not q.static_lod_enabled(), "M1-P4 baixo: LOD do cenario desligado (ate o art3d medir ganho)")
	q.set_level("minimo", false, false)
	r.check(q.static_lod_enabled(), "M1-P4 minimo: LOD do cenario ligado")
	q.set_level(saved, false, false)
	q.override = {"lod_static": false}
	r.check(not q.static_lod_enabled(), "M1-P4 override lod_static=false desliga")
	q.override = {"lod_static": true}
	r.check(q.static_lod_enabled(), "M1-P4 override lod_static=true liga")
	q.override = {}
