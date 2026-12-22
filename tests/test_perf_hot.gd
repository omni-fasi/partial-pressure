extends Node
## Headless timings of the hot paths of the real game: one simulation step split by structure and by listener, creature spawns,
## Sim.sample, and the same with a big built base. Prints PERF lines; checks the budgets that keep a frame under 16 ms.
var T
const BigBase := preload("res://tests/perf_base.gd")

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

## usec per call of `f`, run for about `budget_ms`.
static func _time(f: Callable, budget_ms := 60.0) -> float:
	var t0 := Time.get_ticks_usec(); var n := 0
	while Time.get_ticks_usec() - t0 < budget_ms * 1000.0: f.call(); n += 1
	return float(Time.get_ticks_usec() - t0) / n

## Times `steps` simulation steps by part. Returns the median whole step in ms: a shared machine preempts single steps now and then.
func _step_parts(label: String, steps := 30) -> float:
	Sim.running = false
	var parts := {}; var worst := {}; var total := 0.0; var whole := PackedFloat32Array()
	var add := func(k: String, us: float) -> void: parts[k] = parts.get(k, 0.0) + us; worst[k] = maxf(worst.get(k, 0.0), us)
	for i in steps:
		Sim.time += Defs.SIM_DT; var w0 := Time.get_ticks_usec()
		for s: Structure in Sim.structures.values():
			var t0 := Time.get_ticks_usec(); s.step(Defs.SIM_DT); add.call("%s%d" % [s.kind, s.uid], Time.get_ticks_usec() - t0)
		for c: Dictionary in Sim.stepped.get_connections():
			var cb: Callable = c.callable; var t0 := Time.get_ticks_usec(); cb.call(Defs.SIM_DT)
			var o: Object = cb.get_object()
			add.call("%s.%s" % [(o.get_script() as Script).resource_path.get_file() if o and o.get_script() else str(o), cb.get_method()], Time.get_ticks_usec() - t0)
		whole.append(Time.get_ticks_usec() - w0)
		if i % 6 == 0: await get_tree().physics_frame
	Sim.running = true
	var keys := parts.keys(); keys.sort_custom(func(a, b): return parts[a] > parts[b])
	var out := PackedStringArray()
	for k in keys:
		total += parts[k] / steps
		if out.size() < 12: out.append("%s %.3f" % [k, parts[k] / steps / 1000.0])
	whole.sort()
	var median := whole[whole.size() / 2] / 1000.0
	print("PERF %s: Sim.step %.3f ms mean, %.3f median: %s" % [label, total / 1000.0, median, ", ".join(out)])
	keys.sort_custom(func(a, b): return worst[a] > worst[b])
	out.clear()
	for k in keys.slice(0, 6): out.append("%s %.2f" % [k, worst[k] / 1000.0])
	print("  worst step ms: ", ", ".join(out))
	return median

## Worst device ticks over many steps, by machine type.
func _device_spikes(s: Structure, steps: int) -> void:
	var worst := {}
	for i in steps:
		for d: Device in s.devices.values():
			var t0 := Time.get_ticks_usec(); d.tick(Defs.SIM_DT); var us := float(Time.get_ticks_usec() - t0)
			if us > worst.get(d.def_id, 0.0): worst[d.def_id] = us
	var keys := worst.keys(); keys.sort_custom(func(a, b): return worst[a] > worst[b])
	var out := PackedStringArray()
	for k in keys.slice(0, 8): out.append("%s %.2f" % [k, worst[k] / 1000.0])
	print("PERF worst device tick ms (%s%d): %s" % [s.kind, s.uid, ", ".join(out)])

## Splits one structure step into its stages, and the device ticks by machine type.
func _structure_parts(s: Structure) -> void:
	var dt := Defs.SIM_DT
	var parts := {"flows": _time(func() -> void: s._step_flows(dt * 0.5), 30.0) * 2.0, "loads": _time(func() -> void: s._step_loads(dt), 30.0),
		"heat": _time(func() -> void:
			for c in s.compartments:
				var t := Ocean.temperature((s.xform * Vector3(0, c.level(), 0)).y)
				if c.ua > 0.0: c.add_heat((t - c.temp) * c.ua * dt), 30.0),
		"power": _time(func() -> void:
			for net in s.nets:
				if net.type == Defs.NET_POWER: net.step_power(dt), 30.0)}
	var by := {}
	for i in 20:
		for d: Device in s.devices.values():
			var t0 := Time.get_ticks_usec(); d.tick(dt); by[d.def_id] = by.get(d.def_id, 0.0) + Time.get_ticks_usec() - t0
	var dev := 0.0
	for k in by: by[k] /= 20.0; dev += by[k]
	parts["devices"] = dev
	var keys := by.keys(); keys.sort_custom(func(a, b): return by[a] > by[b])
	var out := PackedStringArray()
	for k in keys.slice(0, 10): out.append("%s %.3f" % [k, by[k] / 1000.0])
	print("PERF %s%d stages ms: flows %.3f, loads %.3f, heat %.3f, power %.3f, devices %.3f (%s)" % [s.kind, s.uid, parts.flows / 1000.0, parts.loads / 1000.0, parts.heat / 1000.0, parts.power / 1000.0, dev / 1000.0, ", ".join(out)])

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(120)
	var step_ms: float = await _step_parts("lander")
	for again in 2: if step_ms >= 2.0: step_ms = minf(step_ms, await _step_parts("lander"))
	for st: Structure in Sim.structures.values(): _structure_parts(st)
	T.check(step_ms < 2.0, "a simulation step at the lander stays under 2 ms (median %.2f)" % step_ms)
	var eye: Vector3 = Game.player.eye_pos()
	print("PERF Sim.sample %.1f us" % _time(func() -> void: Sim.sample(eye)))
	var fauna := Game.sys("fauna")
	if fauna:
		var at := Vector3(30, WorldGen.height(30, 330) + 4.0, 330)
		var costs := PackedStringArray(); var worst := 0.0
		for id: String in fauna.INFO:
			var best := INF; var first := 0.0
			for k in 3:                             # the first one loads its meshes; the best of three is what a spawn costs
				var t0 := Time.get_ticks_usec(); var c: Node = fauna.spawn(id, at + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
				var ms := float(Time.get_ticks_usec() - t0) / 1000.0
				if c == null: break
				if k == 0: first = ms
				best = minf(best, ms); fauna.creatures.erase(c); c.queue_free()
			if best == INF: continue
			costs.append("%s %.1f (first %.1f)" % [id, best, first]); worst = maxf(worst, best)
		print("PERF spawn ms: ", ", ".join(costs))
		T.check(worst < 8.0, "no creature takes more than 8 ms to appear (%.1f)" % worst)
	var t0 := Time.get_ticks_msec()
	var info: Dictionary = BigBase.build(Sim.base)
	print("PERF big base %s built in %d ms" % [info, Time.get_ticks_msec() - t0])
	await _frames(30)
	step_ms = await _step_parts("big base", 300)
	for again in 2: if step_ms >= 4.0: step_ms = minf(step_ms, await _step_parts("big base", 300))      # slow once may be the machine's other work
	_structure_parts(Sim.base)
	_device_spikes(Sim.base, 100)
	T.check(step_ms < 4.0, "a simulation step with a 300-plate base stays under 4 ms (median %.2f)" % step_ms)
	g.queue_free()
	await get_tree().process_frame
