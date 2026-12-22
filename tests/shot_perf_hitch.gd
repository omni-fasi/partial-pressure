extends Node
## Does the game stumble? In the real game with a big base: every window opened twice, a ready-made room going up, a boat starting, a frame
## placed and finished, a save. Prints the worst main-thread time of the frames about each, and the scripts in them.
var T
const Probe := preload("res://tests/perf_probe.gd")
const BigBase := preload("res://tests/perf_base.gd")
const Plans := preload("res://vehicles/templates.gd")
const Start := preload("res://vehicles/boat_start.gd")
const LIMIT := 50.0
var worst: Array = []

## ms this thread has really worked: the tests run at idle priority and lose the processor often.
static func cpu() -> float: var f := FileAccess.open("/proc/self/schedstat", FileAccess.READ); return float(f.get_line().get_slice(" ", 0)) / 1000000.0

func _frames(n: int) -> void: for i in n: await get_tree().process_frame

## Calls `f` and watches the next `n` frames: ms of work of f itself, then the busiest frame.
func _try(what: String, f: Callable, n := 20, tag := Callable()) -> void:
	await _frames(20); var q0: float = Probe.throttled_ms() + Probe.waited_ms(); var p0: int = Probe.pipelines()
	var c0 := cpu(); f.call(); var own := cpu() - c0; var last := Time.get_ticks_usec(); var long := 0.0; var at := 0; var busy := 0.0; var c1 := cpu()
	for i in n:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); if (now - last) / 1000.0 > long: long = (now - last) / 1000.0; at = i
		last = now; var c := cpu() - c1; c1 = cpu(); busy = maxf(busy, c)
		if c > 30.0 and tag.is_valid(): print("  %.1f ms: %s" % [c, tag.call()])
	var stolen: float = Probe.throttled_ms() + Probe.waited_ms() - q0
	print("PERF %-28s itself %5.1f ms, busiest frame %5.1f ms; on the wall %5.1f ms (no. %d), stolen %4.1f ms, shaders %d" % [what, own, busy, long, at, stolen, Probe.pipelines() - p0])
	worst.append([what, own, busy])

func run() -> void:
	Game.seed_ = 1337; Game.pending_load = {}
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); await _frames(60)
	BigBase.build(Sim.base); var s := Sim.base; var p: Player = Game.player
	var at := s.to_world(Structure.cell_center(BigBase.LO + Vector3i(2, 0, 0)) + Vector3(0.6, -1.2, 1.6))
	p.teleport(at); await _frames(150)
	await _try("nothing", func() -> void: pass, 60)
	var ui: Node = Game.ui
	var dev := func(id: String) -> Device:
		for d: Device in s.devices.values(): if d.def_id == id: return d
		return null
	for again in 2:
		for w: String in ["inventory", "build", "journal", "map", "handbook", "pause"]:
			await _try("%s %d" % [w, again + 1], func() -> void: ui.open(w)); ui.close_all()
		for id: String in ["console", "fabricator", "locker", "battery_small", "turbine_small", "wall_monitor"]:
			var d: Device = dev.call(id)
			if d: await _try("%s %d" % [id, again + 1], func() -> void: ui.open_device(d)); ui.close_all()
	# a set, seen going up
	var b: Node = Game.sys("builder"); var job := {}
	for x in range(5, 30): if job.is_empty(): job = Sets.begin(s, "set_workshop", Vector3i(x, 1, 7), 0)
	T.check(not job.is_empty(), "room for a set")
	var view := s.to_world(Structure.cell_center(job.at + Vector3i(0, 1, 4)) if not job.is_empty() else Vector3.ZERO); p.teleport(view); p.rotation.y = 0.0; await _frames(40)
	await _try("a workshop going up", func() -> void: b.add_job(job), 400, func() -> String: var parts: Array = Sets.plan("set_workshop").parts; return str(job.i, " ", (parts[clampi(job.i - 1, 0, parts.size() - 1)] as Array).slice(0, 3)))
	await T.shot("user://shots/perf/hitch_set.png", 2)
	# a frame placed, filled, closed
	var made: Array = []
	await _try("a turbine frame", func() -> void: var d := s.add_device("turbine_small", Transform3D(Basis.IDENTITY, s.to_local(view + Vector3(0, -2.4, -3)))); Assembly.begin(d); made.append(d))
	await _try("its rotor", func() -> void: Assembly.fit(made[0], "part_rotor")); await _try("its motor", func() -> void: Assembly.fit(made[0], "part_motor")); await _try("closed", func() -> void: Assembly.finish(made[0]))
	# a boat
	var sub := Sim.add_structure("sub", "MINNOW", Transform3D(Basis.IDENTITY, view + Vector3(0, 3, 12))); Plans.build(sub, "MINNOW"); sub.rebuild_nets()
	var q := SubBody.of(sub); q.survey(); q.launch(); Start.put_to_sleep(q); p.rotation.y = PI; await _frames(60)
	await _try("a boat's first start", func() -> void: q.starter.begin(), 300); T.check(bool(q.helm.state.started), "she runs")
	await T.shot("user://shots/perf/hitch_boat.png", 2)
	await _try("a save", func() -> void: Game.save_game("perf_hitch")); Game.delete_save("perf_hitch")
	for w: Array in worst: T.check(w[1] < LIMIT and w[2] < LIMIT, "%s: no frame over %d ms (%.0f itself, %.0f frame)" % [w[0], LIMIT, w[1], w[2]])
	g.queue_free(); await _frames(2)
