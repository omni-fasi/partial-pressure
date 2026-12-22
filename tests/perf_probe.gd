extends Node
## Frame profiler for the real game scene. adopt() takes over every script _process/_physics_process in the tree and calls them itself,
## in the engine's order, timing each script; measure(n) then records n frames: main-thread CPU (first physics callback to the start
## of drawing, so vsync waits are not counted), render CPU/GPU, draw calls, memory, and the scripts behind the worst frame.
var procs: Array = []                 ## [node, key]
var phys: Array = []
var cost := {}                        ## key -> usec summed while recording
var peak := {}                        ## key -> worst usec in one frame
var recording := false
var _frame := {}                      ## key -> usec in the current frame
var _iter := 0                        ## usec when this main-loop iteration began (first physics or process callback)
var _cpu := PackedFloat32Array()      ## ms of main-thread work per frame
var _worst := {}                      ## script costs of the worst frame so far
var _worst_ms := 0.0
var _rcpu := 0.0
var _rgpu := 0.0
var _gpu_max := 0.0
var _draws := 0.0
var _objs := 0.0
var _prims := 0.0
var _n := 0
var hitch_ms := 40.0                  ## frames longer than this (wall clock) while `watching` are kept with the scripts that ran in them
var watching := false
var hitches: Array = []               ## [ms, "script ms, ...", main thread ms, render cpu ms, frame]
var walls := PackedFloat32Array()     ## ms per watched frame
var gpus := PackedFloat32Array()      ## GPU ms per watched frame
var _last := 0
var _main_ms := 0.0
var _rc_ms := 0.0
var _shown := {}

func _init() -> void:
	process_priority = -1000; process_physics_priority = -1000

func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	RenderingServer.frame_pre_draw.connect(_pre_draw)

func _exit_tree() -> void:
	release()
	if RenderingServer.frame_pre_draw.is_connected(_pre_draw): RenderingServer.frame_pre_draw.disconnect(_pre_draw)

static func _key(n: Node) -> String:
	var s: Script = n.get_script()
	var p := s.resource_path.get_file() if s else n.get_class()
	if p == "" or p.contains("::"): p = "%s(inner of %s)" % [n.get_class(), n.get_parent().get_script().resource_path.get_file() if n.get_parent() and n.get_parent().get_script() else "?"]
	return p

## Takes every processing script node (except the test runner and this probe) under its own control.
func adopt() -> void:
	release()
	var all: Array[Node] = get_tree().root.find_children("*", "", true, false)
	var p_list := []; var f_list := []
	for i in all.size():
		var n := all[i]
		if n == self or n.get_script() == null or n is Window: continue
		if (n.get_script() as Script).resource_path.begins_with("res://tests/"): continue
		if n.is_processing() and n.has_method("_process"): p_list.append([n.process_priority, i, n])
		if n.is_physics_processing() and n.has_method("_physics_process"): f_list.append([n.process_physics_priority, i, n])
	var by := func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])
	p_list.sort_custom(by); f_list.sort_custom(by)
	for e in p_list: (e[2] as Node).set_process(false); procs.append([e[2], _key(e[2])])
	for e in f_list: (e[2] as Node).set_physics_process(false); phys.append([e[2], _key(e[2])])

func release() -> void:
	for e in procs:
		if is_instance_valid(e[0]): (e[0] as Node).set_process(true)
	for e in phys:
		if is_instance_valid(e[0]): (e[0] as Node).set_physics_process(true)
	procs.clear(); phys.clear()

func _run(list: Array, method: StringName, dt: float) -> void:
	var i := 0
	while i < list.size():
		if not is_instance_valid(list[i][0]): list.remove_at(i); continue
		var n: Node = list[i][0]
		i += 1
		if not n.is_inside_tree() or not n.can_process(): continue
		if method == &"_process" and n.is_processing(): n.set_process(false)
		if method == &"_physics_process" and n.is_physics_processing(): n.set_physics_process(false)
		var t0 := Time.get_ticks_usec()
		n.call(method, dt)
		if recording:
			var k: String = list[i - 1][1]
			_frame[k] = _frame.get(k, 0.0) + float(Time.get_ticks_usec() - t0)

func _physics_process(dt: float) -> void:
	if _iter == 0: _iter = Time.get_ticks_usec()
	_run(phys, &"_physics_process", dt)

func _process(dt: float) -> void:
	_wall()
	if _iter == 0: _iter = Time.get_ticks_usec()
	_run(procs, &"_process", dt)

## tools/gd caps the CPU: when that cap bites, the whole program is stopped for a while, which is no fault of the game.
static var _stat_path := ""
static func throttled_ms() -> float:
	if _stat_path == "":
		_stat_path = "-"
		var c := FileAccess.open("/proc/self/cgroup", FileAccess.READ)
		if c: _stat_path = "/sys/fs/cgroup" + c.get_line().get_slice("::", 1) + "/cpu.stat"
	var f := FileAccess.open(_stat_path, FileAccess.READ)
	while f and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("throttled_usec"): return float(l.get_slice(" ", 1)) / 1000.0
	return 0.0

func _wall() -> void:
	var now := Time.get_ticks_usec()
	if watching and _last > 0:
		var ms := (now - _last) / 1000.0
		var wait := waited_ms(); var pipes := pipelines()
		walls.append(ms)
		if ms > hitch_ms * 0.75:
			var th := throttled_ms()
			if ms > hitch_ms: hitches.append([ms, _top(_shown, 4, 0.001), _main_ms, _rc_ms, Engine.get_process_frames(), th - _thr + wait - _wait, pipes - _pipes, _gpu_now])
			_thr = th
		_wait = wait; _pipes = pipes
	if watching and Engine.get_process_frames() % 5 == 0: _thr = throttled_ms()
	_last = Time.get_ticks_usec() if watching else 0
var _thr := 0.0
var _wait := 0.0
var _pipes := 0
var _gpu_now := 0.0

## ms this thread has waited for a free core since it started (the test runs at idle priority: everything else goes first).
static func waited_ms() -> float:
	var f := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
	return float(f.get_line().get_slice(" ", 1)) / 1000000.0 if f else 0.0

static func pipelines() -> int:
	var n := 0
	for i: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]: n += RenderingServer.get_rendering_info(i)
	return n

func watch(on: bool) -> void:
	watching = on; recording = on; _last = 0
	if on: hitches.clear(); walls.clear(); gpus.clear(); _shown = {}; _frame.clear()

func _pre_draw() -> void:
	var now := Time.get_ticks_usec()
	var main := (now - _iter) / 1000.0 if _iter > 0 else 0.0
	_iter = 0
	if not recording: _frame.clear(); return
	var vp := get_viewport().get_viewport_rid()
	var rc := RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var rg := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_cpu.append(main + rc)
	_rcpu += rc; _rgpu += rg; _gpu_max = maxf(_gpu_max, rg)
	_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); _objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	_prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	for k in _frame:
		cost[k] = cost.get(k, 0.0) + _frame[k]; peak[k] = maxf(peak.get(k, 0.0), _frame[k])
	if main + rc > _worst_ms: _worst_ms = main + rc; _worst = _frame.duplicate()
	_main_ms = main; _rc_ms = rc; _gpu_now = rg
	if watching: _shown = _frame.duplicate(); gpus.append(rg)
	_frame.clear()
	_n += 1

static func rss_mb() -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null: return -1.0
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS:"): return float(l.split(":")[1].strip_edges().split(" ")[0]) / 1024.0
	return -1.0

static func _top(d: Dictionary, n: int, scale: float) -> String:
	var keys := d.keys(); keys.sort_custom(func(a, b): return d[a] > d[b])
	var out := PackedStringArray()
	for k in keys.slice(0, n): out.append("%s %.2f" % [k, d[k] * scale])
	return ", ".join(out)

## Records `frames` frames and returns a summary; prints it with the costliest scripts.
func measure(label: String, frames := 120) -> Dictionary:
	cost.clear(); peak.clear(); _frame.clear(); _cpu.clear(); _worst = {}; _worst_ms = 0.0
	_rcpu = 0.0; _rgpu = 0.0; _gpu_max = 0.0; _draws = 0.0; _objs = 0.0; _prims = 0.0; _n = 0
	recording = true
	for i in frames: await get_tree().process_frame
	recording = false
	var n := maxf(_n, 1.0)
	var sorted := Array(_cpu); sorted.sort()
	var avg := 0.0
	for d in sorted: avg += d
	avg /= maxf(sorted.size(), 1.0)
	var lights := 0; var shadows := 0
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		if (l as Light3D).is_visible_in_tree() and (l as Light3D).light_energy > 0.0:
			lights += 1
			if (l as Light3D).shadow_enabled: shadows += 1
	var script_ms := 0.0
	for k in cost: script_ms += cost[k]
	var r := {"label": label, "cpu_avg": avg, "cpu_p95": sorted[int(sorted.size() * 0.95)] if sorted.size() > 0 else 0.0, "cpu_max": sorted[-1] if sorted.size() > 0 else 0.0,
		"script_ms": script_ms / n / 1000.0, "render_cpu": _rcpu / n, "render_gpu": _rgpu / n, "gpu_max": _gpu_max, "draws": _draws / n, "objects": _objs / n, "prims": _prims / n,
		"vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, "rss_mb": rss_mb(), "static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "objs": Performance.get_monitor(Performance.OBJECT_COUNT), "lights": lights, "shadow_lights": shadows,
		"fps": Engine.get_frames_per_second()}
	print("PERF %s: cpu %.2f ms avg, p95 %.2f, max %.2f (scripts %.2f, render cpu %.2f) | gpu %.2f ms avg, max %.2f | fps %d | draws %d, objects %d, prims %dk | vram %d MB, rss %d MB, static %d MB | nodes %d, objects %d, lights %d (%d shadowed)" % [
		label, r.cpu_avg, r.cpu_p95, r.cpu_max, r.script_ms, r.render_cpu, r.render_gpu, r.gpu_max, r.fps, r.draws, r.objects, r.prims / 1000.0, r.vram_mb, r.rss_mb, r.static_mb, r.nodes, r.objs, lights, shadows])
	print("  scripts ms/frame: ", _top(cost, 12, 0.001 / n))
	print("  worst single frame ms: ", _top(peak, 6, 0.001))
	print("  worst frame (%.1f ms) was: %s" % [_worst_ms, _top(_worst, 5, 0.001)])
	return r
