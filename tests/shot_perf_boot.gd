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

## PERF_MAPS=1: what the memory is, by kind of mapping (heap and thread arenas, driver, files), largest first.
static func _maps(label: String) -> void:
	if OS.get_environment("PERF_MAPS") == "": return
	var by := {}; var name_ := ""; var biggest := {}
	var f := FileAccess.open("/proc/self/smaps", FileAccess.READ)
	while f and not f.eof_reached():
		var l := f.get_line()
		if l.length() > 0 and not l[0].to_upper() == l[0] or l.length() > 0 and l[0].is_valid_int():
			var w := l.split(" ", false); name_ = " ".join(w.slice(5)) if w.size() > 5 else "anonymous"
		elif l.begins_with("Rss:"):
			var kb := l.split(":")[1].strip_edges().to_int(); by[name_] = by.get(name_, 0) + kb; biggest[name_] = maxi(biggest.get(name_, 0), kb)
	var keys := by.keys(); keys.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
	for k: String in keys.slice(0, 9): print("PERF maps %s: %4d MB %s (largest piece %d MB)" % [label, by[k] / 1024, k.right(60), biggest[k] / 1024])

func run() -> void:
	_line("runner"); _maps("runner")
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	_line("scene made")
	add_child(g)
	_line("game ready")
	var f0 := Engine.get_process_frames()
	for n: int in [1, 2, 5, 10, 20, 40, 80, 150, 300]:
		while Engine.get_process_frames() < f0 + n: await get_tree().process_frame
		_line("frame %d" % n)
	_maps("settled")
	# half of it is the graphics driver: its libraries, the pipelines, and two copies of the pipeline cache (175 MB on a developer's machine, 40 on a player's)
	T.check(Performance.get_monitor(Performance.MEMORY_STATIC) < 480.0 * 1048576.0, "the engine's own memory stays under 480 MB (%d MB)" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
	T.check(Probe.rss_mb() < 1750.0, "the game settles under 1.75 GB (%d MB)" % Probe.rss_mb())
