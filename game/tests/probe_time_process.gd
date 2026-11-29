extends SceneTree
## M1-P3/M1-P4: o que Performance.TIME_PROCESS mede (probe, nao e teste). Cenarios de 12 quadros cada:
##   A) _process gasta 20 ms                         -> TIME_PROCESS ~ 20 ms?
##   B) _process leve, Engine.max_fps = 10           -> inclui a espera da trava (~100 ms)?
##   C) _process leve, 15 ms gastos num call_deferred -> inclui o trabalho adiado?
##   D) _process leve, 15 ms num _physics_process     -> inclui fisica?
##   E) _process leve, 15 ms num process_frame (sinal do SceneTree) -> inclui?
## Cada linha: TIME_PROCESS (ms), TIME_PHYSICS_PROCESS (ms) e o tempo real do quadro (ms).
var n := 0
var mode := "A"
var last_us := 0
var node: Node


class Burner:
	extends Node
	var burn_process := 0
	var burn_physics := 0

	func _process(_d: float) -> void:
		_spin(burn_process)

	func _physics_process(_d: float) -> void:
		_spin(burn_physics)

	static func _spin(us: int) -> void:
		if us <= 0:
			return
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < us:
			pass


func _initialize() -> void:
	node = Burner.new()
	root.add_child.call_deferred(node)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if mode == "E":
		Burner._spin(15000)


func _deferred_burn() -> void:
	Burner._spin(15000)


func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	var real_ms := (now - last_us) / 1000.0
	last_us = now
	n += 1
	if n > 3:
		print("%s TIME_PROCESS=%.1f TIME_PHYSICS=%.1f quadro_real=%.1f" % [mode,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, real_ms])
	if n >= 12:
		n = 0
		var b := node as Burner
		b.burn_process = 0
		b.burn_physics = 0
		Engine.max_fps = 0
		match mode:
			"A":
				mode = "B"
				Engine.max_fps = 10
			"B":
				mode = "C"
			"C":
				mode = "D"
				b.burn_physics = 15000
			"D":
				mode = "E"
			"E":
				return true
	if mode == "A":
		(node as Burner).burn_process = 20000
	if mode == "C":
		_deferred_burn.call_deferred()
	return false
