extends Node
## Measures the real game at the tour stops (spawn, lander outside, slope 70 m, vents 220 m, KESTREL) and in a big built base:
## frame time, script time per system, render CPU/GPU, draw calls, VRAM and process memory. PERF_STOPS=spawn,base_in picks stops.
var T
const DIR := "/tmp/claude-1000/s/906258323848/scratchpad/perf/"
const Probe := preload("res://tests/perf_probe.gd")
const BigBase := preload("res://tests/perf_base.gd")

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	var probe: Node = Probe.new(); add_child(probe)
	await _frames(150)
	var p: Node3D = Game.player
	var want: String = OS.get_environment("PERF_STOPS")
	var pick := func(k: String) -> bool: return want == "" or k in want.split(",")
	var lander := Vector3(Sim.base.xform.origin.x + 3.0, Sim.base.xform.origin.y + 2.0, Sim.base.xform.origin.z + 3.0)
	var v: Vector3 = WorldGen.vents()[0]
	var stops := {
		"spawn": [],
		"lander": [lander + Vector3(9, 2, 12), lander],
		"slope": [Vector3(30, WorldGen.height(30, 330) + 6.0, 330), Vector3(40, WorldGen.height(40, 380) + 2.0, 380)],
		"vents": [v + Vector3(14, 7, 14), v + Vector3(0, 3, 0)],
	}
	if Game.sys("sites"):
		for s in Game.sys("sites").list():
			if String(s.id).to_lower().contains("kestrel"): stops["kestrel"] = [s.pos + Vector3(22, 10, 22), s.pos + Vector3(0, 4, 0)]
	var results := []
	print("PERF boot rss %d MB" % Probe.rss_mb())
	for k: String in stops:
		if not pick.call(k): continue
		if not (stops[k] as Array).is_empty():
			_view(p, stops[k][0], stops[k][1]); p.set_lamp(true); p.suit.helmet = true
		await _frames(140)
		if not (stops[k] as Array).is_empty(): _view(p, stops[k][0], stops[k][1])
		probe.adopt(); await _frames(10)
		results.append(await probe.measure(k)); probe.release()
		await T.shot(DIR + "tour_%s.png" % k, 2)
	if pick.call("base_in") or pick.call("base_out"):
		var t0 := Time.get_ticks_msec()
		var info: Dictionary = BigBase.build(Sim.base)
		print("PERF base built in %d ms: %s" % [Time.get_ticks_msec() - t0, info])
		t0 = Time.get_ticks_msec(); await _frames(1)
		print("PERF first frame after building %d ms" % (Time.get_ticks_msec() - t0))
		var s := Sim.base
		var inside := s.to_world(Structure.cell_center(BigBase.LO + Vector3i(4, 0, 2)) + Vector3(0, -1.2, 0))
		var views := {"base_in": [inside, inside + Vector3(-8, 1.4, -3)],
			"base_out": [s.to_world(Structure.cell_center(BigBase.LO + Vector3i(5, 1, 12))), s.to_world(Structure.cell_center(BigBase.LO + Vector3i(5, 0, 3)))]}
		for k: String in views:
			if not pick.call(k): continue
			_view(p, views[k][0], views[k][1]); p.set_lamp(k == "base_out"); p.suit.helmet = k == "base_out"
			await _frames(140)
			_view(p, views[k][0], views[k][1])
			probe.adopt(); await _frames(10)
			results.append(await probe.measure(k)); probe.release()
			await T.shot(DIR + "tour_%s.png" % k, 2)
		var steps := 0; t0 = Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < 300000: Sim.step(Defs.SIM_DT); steps += 1
		print("PERF Sim.step with the big base: %.3f ms" % ((Time.get_ticks_usec() - t0) / 1000.0 / steps))
	for r: Dictionary in results: T.check(r.rss_mb < 1200.0, "%s: rss %d MB under 1200" % [r.label, r.rss_mb])
