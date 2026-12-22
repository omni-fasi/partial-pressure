extends Node
## Where a town step spends its time: PP_SEED=n tools/gd test tests/perf_town.gd
var T
func run() -> void:
	Game.seed_ = int(OS.get_environment("PP_SEED")) if OS.get_environment("PP_SEED") != "" else 1337
	WorldGen.setup(Game.seed_); Sim.reset(Vector3.ZERO)
	var city: Node3D = load("res://world/sites/city.gd").new(); city.setup(); city.locate(); add_child(city); city.make_structure()
	var s: Structure = city.structure
	for i in 100: s.step(Defs.SIM_DT)
	var acc := {}
	var tick := func(k: String, f: Callable) -> void: var t0 := Time.get_ticks_usec(); f.call(); acc[k] = acc.get(k, 0) + Time.get_ticks_usec() - t0
	for i in 300:
		tick.call("flows", func() -> void: s._step_flows(Defs.SIM_DT))
		tick.call("loads", func() -> void: s._step_loads(Defs.SIM_DT))
		for n: Net in s.nets: tick.call("nets", func() -> void: n.step_power(Defs.SIM_DT) if n.type == "power" else null)
		for d: Device in s.devices.values(): tick.call("dev " + d.def_id, func() -> void: d.tick(Defs.SIM_DT))
		tick.call("whole step", func() -> void: s.step(Defs.SIM_DT))
	var keys := acc.keys(); keys.sort_custom(func(a, b) -> bool: return acc[a] > acc[b])
	for k: String in keys.slice(0, 14): print("  %-28s %.3f ms" % [k, acc[k] / 300000.0])
	T.check(true, "measured")
