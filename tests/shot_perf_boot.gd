extends Node
## Process memory while the real game starts: where the peak comes from (engine allocations or the driver compiling shaders).
var T
const Probe := preload("res://tests/perf_probe.gd")

static func _line(label: String) -> void:
	var hwm := -1.0
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmHWM:"): hwm = float(l.split(":")[1].strip_edges().split(" ")[0]) / 1024.0
	print("PERF %s: rss %d MB, peak %d MB, engine %d MB, vram %d MB, objects %d" % [label, Probe.rss_mb(), hwm, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT)])

func run() -> void:
	_line("runner")
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	_line("scene made")
	add_child(g)
	_line("game ready")
	var f0 := Engine.get_process_frames()
	for n: int in [1, 2, 5, 10, 20, 40, 80, 150, 300]:
		while Engine.get_process_frames() < f0 + n: await get_tree().process_frame
		_line("frame %d" % n)
	T.check(Probe.rss_mb() < 1200.0, "the game settles under 1.2 GB (%d MB)" % Probe.rss_mb())
