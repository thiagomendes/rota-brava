extends SceneTree
## M1-P3: unidade de Performance.TIME_PROCESS (probe, nao e teste): cada quadro gasta 20 ms de CPU no _process.
var n := 0


func _process(_d: float) -> bool:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 20000:
		pass
	n += 1
	print("frame ", n, " TIME_PROCESS=", Performance.get_monitor(Performance.TIME_PROCESS))
	return n >= 6
