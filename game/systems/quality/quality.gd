class_name QualityService
extends Node
## RB-M1 M1-P1: nivel de qualidade grafica (autoload `Quality`). Ponto unico dos ajustes de desempenho.
## Niveis e regras de deteccao em quality_profiles.json. `alto` nao mexe em nada (visual atual); `medio` e `baixo`
## baixam a escala 3D, sombras, glow, ceu e alcance da folhagem e travam em 30 fps.
## - Primeiro uso: detecta pela GPU (nome/fabricante), nucleos de CPU e tela, e grava em user://options.cfg
##   ([video] quality / quality_source). Sem aviso nem pergunta para a crianca.
## - So a PRIMEIRA janela valida de 20 s de jogo e avaliada, uma vez (marca auto_checked gravada; zera so numa deteccao
##   nova): media abaixo de 27 fps desce UM nivel e grava. Nao contam pausa, cutscene, carregamento, os 10 s depois da
##   primeira cena 3D da sessao (shaders compilando), os 2 s apos trocar de cena e quadros acima de 0,5 s. So vale para
##   nivel vindo da deteccao (escolhido a mao nao muda).
## - A cada 5 s escreve no log uma linha RB_PERF (fps medio e minimo, p95 do quadro, nivel, escala 3D, cena). So log:
##   nada aparece na tela. No Android sai no `adb logcat` (tag godot); tools/android-install.ps1 -Perf le essas linhas.
## - Linha de comando (testes, capturas, medicao): --rb-quality=alto|medio|baixo forca o nivel sem gravar.
## - Cada no ajustado guarda o valor original (meta) e o ajuste e sempre calculado a partir dele: trocar de nivel em
##   jogo e voltar para `alto` devolve exatamente os valores da cena.
## Nao ha area de opcoes de adulto no jogo hoje: set_level(nivel, true) fica pronto para quando houver (M1-P1 crit. 6).

signal level_changed(level: String)

const PROFILES := "res://systems/quality/quality_profiles.json"
const LEVELS: Array[String] = ["minimo", "baixo", "medio", "alto"]
const META := &"_rb_quality_orig"
const SECTION := "video"

var profiles: Dictionary = {}
var level: String = "alto"
## "auto" (deteccao), "auto_down" (desceu sozinho), "manual" (adulto), "cmdline", "default".
var source: String = "default"
var detect_reason: String = ""
## Desligado em headless (testes): sem RB_PERF, sem descida automatica e sem gravar. Testes ligam a mao.
var monitor_enabled := true
var save_enabled := true
## Ultima linha RB_PERF (para testes).
var last_perf_line := ""

var _orig_global: Dictionary = {}
var _frames: PackedFloat32Array = PackedFloat32Array()
var _log_t := 0.0
var _clock := 0.0
var _scene_id := 0
var _scene_t := 0.0
var _win_t := 0.0
var _win_frames := 0

# ---------- M1-P2: override de desenvolvimento (rb_override.json) ----------
## Lido UMA vez ao abrir, so se o arquivo existir (no Android: pasta externa do app; no PC/testes: --rb-override=<arq>).
## Vazio = nenhum efeito (params() devolve o perfil do nivel sem copia). Em headless so com --rb-override.
## Chaves: level, scale, sun_shadows (false), max_omni (int), grass (false), foliage_density, max_fps, msaa,
## post (false: glow, ajuste de cor, SSAO/SSIL), start ("vila"|"intro"), bot (true), label (nome na varredura).
var override: Dictionary = {}
## Lidos pelo menu (start) e pelo Ep01 (bot) - estaticos para nao depender da ordem dos autoloads.
static var dev_start := ""
static var dev_bot := false
var _pos_lights: Array[Light3D] = []
var _omni_t := 0.0
var _max_omni_cache := 0
## Acumulado da janela de 5 s para a linha RB_PERF (ms por quadro e contagens do quadro).
var _acc := {}
var _acc_n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# M1-P4: relogio proprio do quadro. A Quality roda PRIMEIRO (_process e _physics_process) e o no QualityClockEnd
	# por ULTIMO; a diferenca e o tempo de script da thread principal no quadro, sem espera de max_fps/vsync.
	process_priority = -2147483648
	process_physics_priority = -2147483648
	var end := QualityClockEnd.new()
	end.name = "QualityClockEnd"
	end.quality = self
	end.process_mode = Node.PROCESS_MODE_ALWAYS
	end.process_priority = 2147483647
	end.process_physics_priority = 2147483647
	add_child(end)
	RenderingServer.frame_pre_draw.connect(_on_frame_pre_draw)
	profiles = load_profiles()
	var headless := DisplayServer.get_name() == "headless"
	monitor_enabled = not headless
	save_enabled = not headless
	_capture_global()
	override = load_override(override_path(headless))
	_apply_dev_flags()
	_resolve_start_level()
	get_tree().node_added.connect(_on_node_added)
	_apply_global()
	if monitor_enabled:
		# M1-P2r2: medir o render tem custo; so liga com override (varredura/-Perf empurram {"measure": true}).
		measure_render = measure_wanted(override)
		if measure_render:
			RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
		perf_out(info_line())
		if not override.is_empty():
			perf_out("RB_PERF_OVERRIDE " + JSON.stringify(override))


static func load_profiles() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PROFILES)) as Dictionary


func params(lv: String = level) -> Dictionary:
	var base := (profiles["levels"] as Dictionary).get(lv, (profiles["levels"] as Dictionary)["alto"]) as Dictionary
	if override.is_empty():
		return base
	var p := base.duplicate()
	if override.has("scale"):
		p["scale_3d"] = float(override["scale"])
		if p.get("scaling_mode") == null:
			p["scaling_mode"] = "bilinear"
	if override.has("max_fps"):
		p["max_fps"] = int(override["max_fps"])
	if override.has("msaa"):
		p["msaa_3d"] = int(override["msaa"])
	if override.has("post") and not bool(override["post"]):
		p["glow"] = false
		p["ssao_ssil"] = false
		p["adjustment"] = false
	if override.has("sun_shadows") and not bool(override["sun_shadows"]):
		p["sun_shadows"] = false
	if override.has("grass") and not bool(override["grass"]):
		p["grass"] = false
	if override.has("far"):
		p["camera_far"] = float(override["far"])
	return p


## M1-P4: gancho do LOD do cenario em pedacos (art3d, feature/rb-m1-p4-lod). Override `lod_static` (true|false)
## manda; senao o perfil do nivel (`lod_static`: so o minimo liga; alto/medio/baixo false para o alto seguir igual
## ao visual atual); ausente = desligado. Quem monta o mundo consulta isto.
func static_lod_enabled() -> bool:
	if override.has("lod_static"):
		return bool(override["lod_static"])
	var v: Variant = params().get("lod_static")
	return false if v == null else bool(v)


func override_path(headless: bool) -> String:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--rb-override="):
			return a.trim_prefix("--rb-override=")
	if headless or OS.get_name() != "Android":
		return ""
	return str((profiles["perf_log"] as Dictionary).get("android_override", ""))


## {} quando o caminho e vazio, o arquivo nao existe ou nao e um objeto JSON.
## Medicao de render (CPU/GPU do viewport) so quando ha override (qualquer chave) - nunca para o jogador comum.
var measure_render := false


static func measure_wanted(ov: Dictionary) -> bool:
	return not ov.is_empty()


## Validade do override: ignorado se `expires` (unix, gravado pelo script) ja passou OU se o arquivo tem mais de
## OVERRIDE_MAX_AGE s (mtime). Protege a crianca de um override esquecido no tablet (varredura interrompida).
const OVERRIDE_MAX_AGE := 7200


static func load_override(path: String, now: float = -1.0) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	var mtime := FileAccess.get_modified_time(path)
	if mtime > 0 and now - float(mtime) > OVERRIDE_MAX_AGE:
		print("RB_PERF_OVERRIDE ignorado: arquivo com mais de 2 h")
		return {}
	var j := JSON.new()  # parse() sem erro no log quando o arquivo esta quebrado
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	if not (j.data is Dictionary):
		return {}
	var d := j.data as Dictionary
	if d.has("expires") and now > float(d["expires"]):
		print("RB_PERF_OVERRIDE ignorado: expirou")
		return {}
	return d


func _apply_dev_flags() -> void:
	dev_start = str(override.get("start", ""))
	dev_bot = bool(override.get("bot", false))


## Deteccao pura (testavel): hw = {os, gpu, vendor, cores, screen: Vector2i}. Devolve [nivel, motivo].
static func detect(hw: Dictionary, prof: Dictionary) -> Array:
	var d: Dictionary = prof["detect"]
	var os_name := str(hw.get("os", ""))
	if not (os_name in ["Android", "iOS"]):
		return ["alto", "desktop (%s)" % os_name]
	var gpu := str(hw.get("gpu", ""))
	var lv := str(d.get("default_mobile", "alto"))
	var why := "GPU sem regra"
	for rule: Dictionary in d["rules"]:
		var re := RegEx.create_from_string("(?i)" + str(rule["match"]))
		if re != null and re.search(gpu) != null:
			lv = str(rule["level"])
			why = str(rule["why"])
			break
	var idx := LEVELS.find(lv)
	if int(hw.get("cores", 99)) < int(d.get("min_cores", 0)):
		idx -= 1
		why += "; poucos nucleos"
	var scr: Vector2i = hw.get("screen", Vector2i.ZERO)
	if scr.x * scr.y > int(d.get("big_screen_px", 1 << 30)):
		idx -= 1
		why += "; tela grande"
	return [LEVELS[maxi(idx, 0)], why]


static func hardware() -> Dictionary:
	return {"os": OS.get_name(), "gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(), "cores": OS.get_processor_count(),
		"screen": DisplayServer.screen_get_size()}


func _resolve_start_level() -> void:
	if str(override.get("level", "")) in LEVELS:
		level = str(override["level"])
		source = "override"
		detect_reason = "rb_override.json"
		return
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--rb-quality="):
			var v := a.trim_prefix("--rb-quality=")
			if v in LEVELS:
				level = v
				source = "cmdline"
				detect_reason = "linha de comando"
				return
	var saved := str(Options.cfg().get_value(SECTION, "quality", ""))
	if saved in LEVELS:
		level = saved
		source = str(Options.cfg().get_value(SECTION, "quality_source", "auto"))
		auto_checked = bool(Options.cfg().get_value(SECTION, "auto_checked", false))
		detect_reason = "salvo"
		return
	var r := detect(hardware(), profiles)
	level = str(r[0])
	detect_reason = str(r[1])
	source = "auto"
	auto_checked = false  # deteccao nova (primeiro uso ou dados apagados): a primeira janela volta a valer
	_save()


func _save() -> void:
	if not save_enabled:
		return
	Options.cfg().set_value(SECTION, "quality", level)
	Options.cfg().set_value(SECTION, "quality_source", source)
	Options.cfg().set_value(SECTION, "auto_checked", auto_checked)
	Options.save_file()


## Troca o nivel em jogo (reaplica em tudo que ja esta na arvore). manual = escolhido pelo adulto (sem descida automatica).
func set_level(lv: String, manual: bool = false, save: bool = true) -> void:
	if not (lv in LEVELS):
		return
	level = lv
	if manual:
		source = "manual"
	if save:
		_save()
	_apply_global()
	_apply_tree(get_tree().root)
	if _max_omni_cache <= 0:
		limit_omni(1 << 30)  # sem limite: devolve as luzes que um nivel/override anterior apagou
	else:
		limit_omni(_max_omni_cache)
	_reset_window()
	level_changed.emit(level)


# ---------- valores globais (viewport raiz, RenderingServer, Engine) ----------

func _capture_global() -> void:
	var vp := get_tree().root
	_orig_global = {
		"scale_3d": vp.scaling_3d_scale, "scaling_mode": vp.scaling_3d_mode, "msaa_3d": vp.msaa_3d,
		"lod_threshold": vp.mesh_lod_threshold, "max_fps": Engine.max_fps,
		"dir_shadow_size": int(ProjectSettings.get_setting_with_override(&"rendering/lights_and_shadows/directional_shadow/size")),
		"dir_shadow_16": bool(ProjectSettings.get_setting_with_override(&"rendering/lights_and_shadows/directional_shadow/16_bits")),
		"dir_filter": int(ProjectSettings.get_setting_with_override(&"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")),
		"pos_filter": int(ProjectSettings.get_setting_with_override(&"rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality")),
	}


func original_global() -> Dictionary:
	return _orig_global.duplicate()


func _pick(p: Dictionary, key: String, orig: Variant) -> Variant:
	var v: Variant = p.get(key)
	return orig if v == null else v


func _apply_global() -> void:
	var p := params()
	var o := _orig_global
	var vp := get_tree().root
	vp.scaling_3d_scale = float(_pick(p, "scale_3d", o["scale_3d"]))
	var mode: Variant = p.get("scaling_mode")
	if mode == null:
		vp.scaling_3d_mode = o["scaling_mode"]
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if mode == "fsr" else Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = int(_pick(p, "msaa_3d", o["msaa_3d"])) as Viewport.MSAA
	vp.mesh_lod_threshold = float(_pick(p, "lod_threshold", o["lod_threshold"]))
	Engine.max_fps = int(_pick(p, "max_fps", o["max_fps"]))
	var mo: Variant = override.get("max_omni", p.get("max_omni"))
	_max_omni_cache = int(mo) if mo != null else 0
	_apply_foliage_density()
	# Sombra direcional: so chama o RenderingServer quando o nivel pede (alto nao toca no atlas).
	if p.get("dir_shadow_size") != null:
		RenderingServer.directional_shadow_atlas_set_size(mini(int(p["dir_shadow_size"]), int(o["dir_shadow_size"])), bool(o["dir_shadow_16"]))
	elif _touched_shadow:
		RenderingServer.directional_shadow_atlas_set_size(int(o["dir_shadow_size"]), bool(o["dir_shadow_16"]))
	if p.get("shadow_filter") != null:
		var q := mini(int(p["shadow_filter"]), int(o["dir_filter"])) as RenderingServer.ShadowQuality
		RenderingServer.directional_soft_shadow_filter_set_quality(q)
		RenderingServer.positional_soft_shadow_filter_set_quality(mini(int(p["shadow_filter"]), int(o["pos_filter"])) as RenderingServer.ShadowQuality)
	elif _touched_shadow:
		RenderingServer.directional_soft_shadow_filter_set_quality(int(o["dir_filter"]) as RenderingServer.ShadowQuality)
		RenderingServer.positional_soft_shadow_filter_set_quality(int(o["pos_filter"]) as RenderingServer.ShadowQuality)
	_touched_shadow = p.get("dir_shadow_size") != null or p.get("shadow_filter") != null


var _touched_shadow := false


# ---------- valores por no (ambiente, luzes, folhagem) ----------

func _on_node_added(n: Node) -> void:
	if n is Light3D and not n is DirectionalLight3D:
		_pos_lights.append(n as Light3D)

		# sai da lista ao sair da arvore (vila carregada varias vezes nao acumula luzes mortas)
		if not n.tree_exiting.is_connected(_on_light_exit):
			n.tree_exiting.connect(_on_light_exit.bind(n), CONNECT_ONE_SHOT)
	if n is WorldEnvironment or n is Light3D or n is MultiMeshInstance3D or n is Camera3D or _is_static_piece(n):
		_apply_node_deferred.call_deferred(n)


func _on_light_exit(l: Light3D) -> void:
	_pos_lights.erase(l)


func _apply_node_deferred(n: Node) -> void:
	if is_instance_valid(n) and n.is_inside_tree():
		apply_node(n)


func _apply_tree(root: Node) -> void:
	apply_node(root)
	for c in root.get_children():
		_apply_tree(c)


## Aplica o nivel atual a um no (a partir do valor original guardado na primeira vez).
func apply_node(n: Node) -> void:
	var p := params()
	if n is WorldEnvironment:
		_apply_foliage_density()  # mundo carregando: material das placas (se ja existe) acompanha o nivel
		var env := (n as WorldEnvironment).environment
		if env == null:
			return
		if not n.has_meta(META):
			n.set_meta(META, {"glow": env.glow_enabled, "ssao": env.ssao_enabled, "ssil": env.ssil_enabled,
				"adj": env.adjustment_enabled, "radiance": env.sky.radiance_size if env.sky != null else -1})
		var o: Dictionary = n.get_meta(META)
		env.glow_enabled = bool(o["glow"]) and bool(_pick(p, "glow", true))
		env.ssao_enabled = bool(o["ssao"]) and bool(_pick(p, "ssao_ssil", true))
		env.ssil_enabled = bool(o["ssil"]) and bool(_pick(p, "ssao_ssil", true))
		env.adjustment_enabled = bool(o["adj"]) and bool(_pick(p, "adjustment", true))
		if env.sky != null and int(o["radiance"]) >= 0:
			var want: int = int(o["radiance"])
			if p.get("sky_radiance") != null:
				want = mini(want, _radiance_enum(int(p["sky_radiance"])))
			if env.sky.radiance_size != want:
				env.sky.radiance_size = want as Sky.RadianceSize
	elif n is DirectionalLight3D:
		var l := n as DirectionalLight3D
		if not n.has_meta(META):
			n.set_meta(META, {"dist": l.directional_shadow_max_distance, "mode": l.directional_shadow_mode,
				"blend": l.directional_shadow_blend_splits, "shadow": l.shadow_enabled})
		var o: Dictionary = n.get_meta(META)
		l.shadow_enabled = bool(o["shadow"]) and bool(_pick(p, "sun_shadows", true))
		l.directional_shadow_max_distance = minf(float(o["dist"]), float(_pick(p, "dir_shadow_max_distance", o["dist"])))
		var mode: int = int(o["mode"])
		if p.get("dir_shadow_splits") != null:
			mode = mini(mode, _splits_mode(int(p["dir_shadow_splits"])))
		l.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode
		l.directional_shadow_blend_splits = bool(o["blend"]) and mode == int(o["mode"])
	elif n is Light3D:
		var l3 := n as Light3D
		if not n.has_meta(META):
			n.set_meta(META, {"shadow": l3.shadow_enabled, "fade": l3.distance_fade_enabled, "begin": l3.distance_fade_begin})
		var ol: Dictionary = n.get_meta(META)
		l3.shadow_enabled = bool(ol["shadow"]) and bool(_pick(p, "positional_shadows", true))
		# luzes locais com corte por distancia (79 visiveis na vila): o nivel encurta o corte
		if bool(ol["fade"]):
			l3.distance_fade_begin = float(ol["begin"]) * float(_pick(p, "light_fade_scale", 1.0))
	elif n is Camera3D:
		var c := n as Camera3D
		if not n.has_meta(META):
			n.set_meta(META, {"far": c.far})
		c.far = minf(float(n.get_meta(META)["far"]), float(_pick(p, "camera_far", n.get_meta(META)["far"])))
	elif n is MeshInstance3D and _is_static_piece(n):
		var mi := n as MeshInstance3D
		if not n.has_meta(META):
			n.set_meta(META, {"end": mi.visibility_range_end})
		var o_end := float(n.get_meta(META)["end"])
		var cull: Variant = p.get("static_cull_m")
		if cull == null or not cullable(mi, float(_pick(p, "static_cull_max_size", 25.0))):
			mi.visibility_range_end = o_end
		else:
			mi.visibility_range_end = float(cull) if o_end <= 0.0 else minf(o_end, float(cull))
			mi.visibility_range_end_margin = 4.0
	elif n is MultiMeshInstance3D:
		var g := n as GeometryInstance3D
		if not n.has_meta(META):
			n.set_meta(META, {"end": g.visibility_range_end, "vis": g.visible})
		if String(n.name).begins_with("grass_") or String(n.name).begins_with("flowers_"):
			g.visible = bool(n.get_meta(META)["vis"]) and bool(_pick(p, "grass", true))
		var end := float(n.get_meta(META)["end"])
		if end > 0.0:
			g.visibility_range_end = end * float(_pick(p, "foliage_range_scale", 1.0))


## M1-P1b: densidade das placas de folhagem das arvores (G28b). Fonte unica: WV2Materials.FOLIAGE_DENSITY (tabela do
## dono do material, junto do shader que a usa); aqui so se escolhe a linha pelo nivel. Nivel sem linha = 1,0. O valor
## estatico tambem vale para o material criado depois (o mundo carregando em seguida le WV2Materials.foliage_density).
func foliage_density_for(lv: String) -> float:
	return float(WV2Materials.FOLIAGE_DENSITY.get(lv, 1.0))


func _apply_foliage_density() -> void:
	var d := float(override["foliage_density"]) if override.has("foliage_density") else foliage_density_for(level)
	if not is_equal_approx(WV2Materials.foliage_density, d) or WV2Materials._cache.has("wv2_leafcard"):
		WV2Materials.set_foliage_density(d)


static func _radiance_enum(px: int) -> int:
	var sizes := [32, 64, 128, 256, 512, 1024, 2048]
	var i := sizes.find(px)
	return i if i >= 0 else Sky.RADIANCE_SIZE_256


## 1 split = ortogonal, 2 = paralelo 2, 4 = paralelo 4 (os valores do enum crescem com o custo).
static func _splits_mode(splits: int) -> int:
	if splits <= 1:
		return DirectionalLight3D.SHADOW_ORTHOGONAL
	if splits == 2:
		return DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	return DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


# ---------- medicao: RB_PERF e descida automatica ----------

func info_line() -> String:
	var hw := hardware()
	var scr: Vector2i = hw["screen"]
	return "RB_PERF_INFO gpu=\"%s\" vendor=\"%s\" os=%s cores=%d screen=%dx%d level=%s source=%s why=\"%s\"" % [
		hw["gpu"], hw["vendor"], hw["os"], int(hw["cores"]), scr.x, scr.y, level, source, detect_reason]


## Formato da linha (testado): RB_PERF t=<s> fps_avg=<f> fps_min=<f> p95_ms=<f> level=<nivel> scale=<f> scene=<nome>
## M1-P2: `extra` acrescenta, nesta ordem, cpu_ms (process), phys_ms, rcpu_ms/rgpu_ms (render do viewport, CPU e GPU;
## 0 = o driver nao mediu), draws, prims, objs (medias por quadro), lights (luzes locais visiveis) e fps_cap.
const PERF_EXTRA_KEYS: Array[String] = ["frame_ms", "cpu_ms", "frame_cpu_ms", "wait_ms", "phys_ms", "rcpu_ms", "rgpu_ms", "draws", "prims", "objs", "lights", "fps_cap"]


static func format_perf_line(t: float, fps_avg: float, fps_min: float, p95_ms: float, lv: String, scale: float,
		scene: String, extra: Dictionary = {}) -> String:
	var line := "RB_PERF t=%d fps_avg=%.1f fps_min=%.1f p95_ms=%.1f level=%s scale=%.2f scene=%s" % [
		int(t), fps_avg, fps_min, p95_ms, lv, scale, scene.replace(" ", "_")]
	for k in PERF_EXTRA_KEYS:
		if extra.has(k):
			var v: float = float(extra[k])
			line += (" %s=%.1f" % [k, v]) if k.ends_with("_ms") else (" %s=%d" % [k, roundi(v)])
	return line


## M1-P4: Performance.TIME_PROCESS NAO e o tempo do quadro. A Godot (main.cpp) guarda o MAIOR tempo de process do
## ultimo segundo e so atualiza o monitor uma vez por segundo. Probe (game/tests/probe_time_process.gd, headless):
## depois de quadros de 20 ms o monitor segue em 20,2 ms com quadros leves de 100 ms (max_fps 10); 15 ms gastos no
## _physics_process nao aparecem no TIME_PHYSICS na hora. No Redmi, um pico por segundo no menu (carga/shader) virava
## cpu_ms=258 com frame_ms=35. Agora o tempo vem de Time.get_ticks_usec() entre o primeiro e o ultimo no de cada passo.
class QualityClockEnd:
	extends Node
	var quality: QualityService

	func _process(_d: float) -> void:
		quality._proc_end()

	func _physics_process(_d: float) -> void:
		quality._phys_end()


var _proc_t0 := 0
var _phys_t0 := 0
var _phys_us_acc := 0       # fisica deste quadro (pode haver 0, 1 ou mais passos)
var last_process_ms := 0.0  # _process de todos os nos no ultimo quadro
var last_physics_ms := 0.0  # _physics_process de todos os nos no ultimo quadro
var last_frame_cpu_ms := 0.0  # inicio do quadro ate frame_pre_draw (0 = ainda nao medido)
var _frame_t0 := 0


func _on_frame_pre_draw() -> void:
	if _frame_t0 > 0:
		last_frame_cpu_ms = (Time.get_ticks_usec() - _frame_t0) / 1000.0
	_frame_t0 = 0


func _physics_process(_d: float) -> void:
	_phys_t0 = Time.get_ticks_usec()
	if _frame_t0 == 0:
		_frame_t0 = _phys_t0


func _phys_end() -> void:
	_phys_us_acc += Time.get_ticks_usec() - _phys_t0


func _proc_end() -> void:
	last_process_ms = (Time.get_ticks_usec() - _proc_t0) / 1000.0
	last_physics_ms = _phys_us_acc / 1000.0
	_phys_us_acc = 0


## M1-P3: media por quadro SEM os quadros de carga. O Redmi mostrava cpu_ms=258 no menu a 28 fps: a janela de 5 s
## da abertura somava os quadros de carregamento (segundos de TIME_PROCESS num quadro so). Quadro com delta ou
## TIME_PROCESS acima de auto_down.stall_s nao entra em nenhuma media; frame_ms = delta medio dos mesmos quadros.
## Nomes (M1-P4r2):
##   cpu_ms       = SCRIPT do quadro: _process + _physics_process de todos os nos (do primeiro ao ultimo no).
##                  Fica FORA: call_deferred, fila de mensagens, solver de fisica, navegacao, audio e render.
##   frame_cpu_ms = thread principal do inicio do quadro (primeiro passo de fisica ou de process) ate o
##                  RenderingServer.frame_pre_draw: inclui o que o cpu_ms deixa de fora, menos audio e render.
##   wait_ms      = frame_ms - cpu_ms - rcpu_ms: o resto (o que ficou fora do cpu_ms + trava de fps, vsync, GPU).
##                  So faz sentido com a medicao de render ligada.
func _sample(delta: float, process_s: float = -1.0, physics_s: float = -1.0) -> void:
	var stall := float((profiles["auto_down"] as Dictionary)["stall_s"])
	if process_s < 0.0:
		process_s = last_process_ms / 1000.0
	if physics_s < 0.0:
		physics_s = last_physics_ms / 1000.0
	if delta > stall or process_s + physics_s > stall:
		return
	var rs := RenderingServer
	var vp := get_tree().root.get_viewport_rid()
	var rcpu := (rs.viewport_get_measured_render_time_cpu(vp) + rs.get_frame_setup_time_cpu()) if measure_render else 0.0
	var cpu := (process_s + physics_s) * 1000.0
	var s := {"frame_ms": delta * 1000.0, "cpu_ms": cpu,
		"wait_ms": maxf(0.0, delta * 1000.0 - cpu - rcpu) if measure_render else 0.0,
		"frame_cpu_ms": last_frame_cpu_ms,
		"phys_ms": physics_s * 1000.0,
		"rcpu_ms": rcpu,
		"rgpu_ms": rs.viewport_get_measured_render_time_gpu(vp) if measure_render else 0.0,
		"draws": rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"objs": rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)}
	for k: String in s:
		_acc[k] = float(_acc.get(k, 0.0)) + float(s[k])
	_acc_n += 1


func perf_extra() -> Dictionary:
	var out := {}
	for k: String in _acc:
		out[k] = float(_acc[k]) / maxf(_acc_n, 1)
	out["lights"] = visible_local_lights()
	out["fps_cap"] = Engine.max_fps
	return out


func visible_local_lights() -> int:
	var n := 0
	for l in _pos_lights:
		if is_instance_valid(l) and l.is_inside_tree() and omni_lit(l):
			n += 1
	return n


## M1-P3: grupos que NUNCA somem por corte de distancia (objetos e caminhos de missao). Pecas sob um no nesses
## grupos, ou sob o no "Props" da vila (pecas de missao wv3_*), ficam fora. Ver cullable().
const KEEP_GROUPS: Array[StringName] = [&"rb_keep_visible", &"ep01_interactables", &"ep01v3_clue"]


## Peca do cenario fixo da vila (filho de VillageWorld/Static): candidata ao corte por distancia do nivel.
static func _is_static_piece(n: Node) -> bool:
	if not (n is MeshInstance3D):
		return false
	var parent := n.get_parent()
	return parent != null and String(parent.name) == "Static" and parent.get_parent() is VillageWorld


## Pode sumir pela distancia: peca pequena (maior lado do AABB < max_size m; chao, ruas, praca, terreno e agua sao
## grandes e nunca somem), nenhum ancestral em KEEP_GROUPS nem sob "Props", e sem marcador de missao em cima (XZ).
static func cullable(mi: MeshInstance3D, max_size: float) -> bool:
	var a := mi.get_aabb()
	if maxf(a.size.x, maxf(a.size.y, a.size.z)) * mi.global_transform.basis.get_scale().x >= max_size:
		return false
	var n: Node = mi
	while n != null:
		for g in KEEP_GROUPS:
			if n.is_in_group(g):
				return false
		if String(n.name) == "Props":
			return false
		if n is VillageWorld:
			# peca que cobre (em XZ) um marcador de missao e caminho/lugar jogavel (ex.: farol do M7): nunca some
			var box := mi.global_transform * mi.get_aabb()
			var markers := n.get_node_or_null(^"Markers")
			if markers != null:
				for mk in markers.get_children():
					var pos := (mk as Node3D).global_position
					if box.grow(0.5).has_point(Vector3(pos.x, box.get_center().y, pos.z)):
						return false
		n = n.get_parent()
	return true


## M1-P2/M1-P3r2 (max_omni do nivel ou do override): deixa ativas so as `nmax` OmniLight mais perto da camera.
## NAO mexe em `visible` (canal do jogo: festa, noite, cutscene liga e desliga luzes). A Quality "apaga" zerando o
## omni_range (luz sem alcance nao toca nenhum objeto) e devolve o alcance original depois. So entram na conta as luzes
## que o JOGO deixou visiveis; uma luz que o jogo apagou continua apagada, qualquer que seja o nivel.
func limit_omni(nmax: int) -> void:
	var cam := get_tree().root.get_camera_3d()
	var cands: Array[OmniLight3D] = []
	var alive: Array[Light3D] = []
	for l in _pos_lights:
		if not is_instance_valid(l):
			continue
		alive.append(l)
		if l is OmniLight3D and l.is_inside_tree() and l.is_visible_in_tree():
			cands.append(l as OmniLight3D)
	_pos_lights = alive
	var origin := cam.global_position if cam != null else Vector3.ZERO
	cands.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin))
	for i in cands.size():
		_set_omni_active(cands[i], i < nmax)
	# luz que o jogo apagou: devolve o alcance (fica apagada pelo visible do jogo)
	for l in alive:
		if l is OmniLight3D and not l.is_visible_in_tree():
			_set_omni_active(l as OmniLight3D, true)


func _set_omni_active(l: OmniLight3D, on: bool) -> void:
	if on:
		if l.has_meta(&"_rb_omni_off"):
			l.omni_range = float(l.get_meta(&"_rb_omni_off"))
			l.remove_meta(&"_rb_omni_off")
	elif not l.has_meta(&"_rb_omni_off"):
		l.set_meta(&"_rb_omni_off", l.omni_range)
		l.omni_range = 0.0


## Luz local acesa de verdade: visivel pelo jogo e nao cortada pelo max_omni.
static func omni_lit(l: Light3D) -> bool:
	return l.is_visible_in_tree() and not l.has_meta(&"_rb_omni_off")


## Estatistica de uma janela de tempos de quadro (s): [fps_medio, fps_minimo, p95_ms].
static func frame_stats(frames: PackedFloat32Array) -> Array:
	if frames.is_empty():
		return [0.0, 0.0, 0.0]
	var total := 0.0
	var worst := 0.0
	for f in frames:
		total += f
		worst = maxf(worst, f)
	var sorted := frames.duplicate()
	sorted.sort()
	var p95: float = sorted[clampi(int(ceil(sorted.size() * 0.95)) - 1, 0, sorted.size() - 1)]
	return [frames.size() / maxf(total, 0.0001), 1.0 / maxf(worst, 0.0001), p95 * 1000.0]


func _process(delta: float) -> void:
	_proc_t0 = Time.get_ticks_usec()
	if _frame_t0 == 0:
		_frame_t0 = _proc_t0
	if _max_omni_cache > 0:
		_omni_t -= delta
		if _omni_t <= 0.0:
			_omni_t = 0.5
			limit_omni(_max_omni_cache)
	if monitor_enabled:
		feed(delta)


## Um quadro de medicao (o _process chama; testes chamam direto com tempos simulados).
func feed(delta: float) -> void:
	_clock += delta
	_frames.append(delta)
	_sample(delta)
	_log_t += delta
	if _log_t >= float(profiles["perf_log"]["every_s"]):
		var s := frame_stats(_frames)
		var scene := get_tree().current_scene
		last_perf_line = format_perf_line(_clock, s[0], s[1], s[2], level, get_tree().root.scaling_3d_scale,
			str(scene.name) if scene != null else "-", perf_extra())
		perf_out(last_perf_line)
		_frames.clear()
		_acc.clear()
		_acc_n = 0
		_log_t = 0.0
	_watch(delta)


func _reset_window() -> void:
	_win_t = 0.0
	_win_frames = 0


## Marca gravada: a primeira janela valida ja foi avaliada (desceu ou nao). So volta a false numa deteccao nova.
var auto_checked := false
var _warm_t := 0.0


## Por que este quadro nao conta na media (vazio = conta). Testavel.
func skip_reason(delta: float) -> String:
	var a: Dictionary = profiles["auto_down"]
	if delta > float(a["stall_s"]):
		return "quadro_longo"
	if get_tree().paused:
		return "pausa"
	if get_tree().has_group(&"rb_cutscene_playing"):
		return "cutscene"
	var sl := get_tree().root.get_node_or_null(^"SceneLoader")
	if sl != null and sl.has_method(&"is_busy") and bool(sl.call(&"is_busy")):
		return "carregando"
	if not _playing():
		return "sem_camera_3d"
	if _warm_t < float(a["warmup_s"]):
		_warm_t += delta
		return "aquecimento"
	if _scene_t < float(a["skip_after_scene_s"]):
		return "troca_de_cena"
	return ""


func _watch(delta: float) -> void:
	if auto_checked or source != "auto" or level == LEVELS[0]:
		return
	var a: Dictionary = profiles["auto_down"]
	var scene := get_tree().current_scene
	var sid := scene.get_instance_id() if scene != null else 0
	if sid != _scene_id:
		_scene_id = sid
		_scene_t = 0.0
	_scene_t += delta
	if skip_reason(delta) != "":
		return
	_win_t += delta
	_win_frames += 1
	if _win_t >= float(a["window_s"]):
		var avg := _win_frames / _win_t
		_reset_window()
		auto_checked = true
		if avg < float(a["min_fps"]):
			var from := level
			source = "auto_down"
			set_level(LEVELS[LEVELS.find(level) - 1])
			perf_out("RB_PERF_DOWN from=%s to=%s fps_avg=%.1f" % [from, level, avg])
		else:
			_save()
			perf_out("RB_PERF_OK level=%s fps_avg=%.1f" % [level, avg])


## Considera "jogo" quando ha camera 3D ativa (testes podem trocar).
var playing_check: Callable = Callable()


func _playing() -> bool:
	if playing_check.is_valid():
		return bool(playing_check.call())
	return get_tree().root.get_camera_3d() != null


# ---------- saida das linhas RB_PERF ----------
## M1-P1c: cada linha vai para o log (print -> logcat, tag "godot") E, no Android, para um arquivo na pasta externa do
## proprio app (perf_log.android_file). O arquivo e o caminho garantido para o build release: `adb pull` le essa pasta
## sem root e sem build debuggable (run-as nao serve em release; user:// fica em /data/data, fechado ao adb).
## Testes podem trocar perf_file_path antes da primeira linha.
var perf_file_path := ""
var _perf_file: FileAccess
var _perf_file_tried := false


func perf_out(line: String) -> void:
	print(line)
	if not _perf_file_tried:
		_perf_file_tried = true
		var path := perf_file_path
		if path == "" and OS.get_name() == "Android":
			path = str((profiles["perf_log"] as Dictionary).get("android_file", ""))
		if path != "":
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			_perf_file = FileAccess.open(path, FileAccess.WRITE)  # zera a cada abertura do jogo
	if _perf_file != null:
		_perf_file.store_line(line)
		_perf_file.flush()
