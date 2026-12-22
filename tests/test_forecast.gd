extends Node
## What runs out first and the power page, against what the simulation then really does (docs/ROUND4.md 4E, 4L).
var T
var s: Structure

func run() -> void:
	Sim.running = false; Game.creative = false; Game.flags = {}; Game.difficulty = "standard"
	_empty(); _drain(); _tide(); _cartridge(); _order(); _needs(); _power_page(); _cost(); _power_cut()
	Forecast.clear(); Sim.reset(Vector3.ZERO)

## A dry room of `cells` cells in a row, 40 m down, with plain air at sea level pressure.
func room(cells := 3) -> void:
	Forecast.clear(); Sim.reset(Vector3(0, -40, 0)); s = Sim.base
	for x in cells:
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, 0) + d
			if q.x < 0 or q.x >= cells or q.y != 0 or q.z != 0: s.set_panel(Structure.face_key(Vector3i(x, 0, 0), d), "hull")
	s.rebuild_compartments()
	var r: Compartment = s.cell_comp[Vector3i.ZERO]; r.water = 0.0; r.temp = 292.0; r.mix = GasMix.air(101.3, r.volume, 292.0)
func add(id: String, x := 1.25, z := 1.25, y := 0.05) -> Device: return s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
func wire(a: Device, b: Device, type := "power", ap := 0, bp := 0) -> void:
	s.add_line(type, 0, {"dev": a.uid, "port": ap}, {"dev": b.uid, "port": bp}, PackedVector3Array([s.port_local(a, ap), s.port_local(b, bp)]))
func find(list: Array, id: String) -> Dictionary:
	for e: Dictionary in list: if e.id == id: return e
	return {}
## Steps the real simulation until `done` says so. Seconds taken, INF after `most`.
func until(done: Callable, most := 4000.0) -> float:
	var t := 0.0
	while t < most:
		Sim.step(0.1); t += 0.1
		if done.call(): return t
	return INF
func within(said: float, real: float, what: String) -> void:
	T.check(real < INF and said > real * 0.8 and said < real * 1.2, "%s: said %.0f s, took %.0f s" % [what, said, real])

func _empty() -> void:
	Forecast.clear(); Sim.reset(Vector3(0, -40, 0))
	T.check(Forecast.base(Sim.base).is_empty() and Forecast.power(Sim.base).eta == INF and Forecast.base(null).is_empty(), "nothing built, nothing runs out")

## A battery and four floodlights: the battery decides. (A heater is a thermostat and nobody can say what it will do.)
func _drain() -> void:
	room(); var bat := add("battery_small"); bat.state.charge = 0.6e6
	for x in 4: var l := add("light_flood", 20.0 + 2.0 * x, 20.0); wire(bat, l)
	for i in 30: Sim.step(0.1)
	Forecast.clear(); var line := find(Forecast.base(s), "battery"); var p := Forecast.power(s)
	T.check(not line.is_empty() and line.label == "Battery", "the battery is on the board: %s" % line)
	T.check(p.used > 0.0 and p.made == 0.0 and p.stored > 0.0 and p.stored_max > p.stored and p.eta < 0.0, "draining: %.0f W, eta %.0f" % [p.used, p.eta])
	var said: float = line.get("eta", INF)
	T.near(-p.eta, said, 1.0, "the needle and the board agree")
	within(said, until(func() -> bool: return bat.state.charge <= 1.0), "battery flat")

## A turbine and a battery against a load bigger than the slack tide allows.
func _tide() -> void:
	room(); var bat := add("battery_small"); bat.state.charge = 1.2e6
	var turb := add("turbine_small", 30.0, 30.0); wire(bat, turb)
	for x in 11: var l := add("light_flood", 20.0 + 2.0 * x, 20.0); wire(bat, l)
	for i in 100: Sim.step(0.1)
	Forecast.clear(); var line := find(Forecast.base(s), "battery")
	var p := Forecast.power(s)
	T.check(p.makers.size() == 1 and p.makers[0].device == turb, "the turbine is a maker")
	if line.is_empty(): T.check(false, "a load of %.0f W against %.0f W shows" % [p.used, p.made]); return
	print("  tide: ", line)
	within(line.eta, until(func() -> bool: return bat.state.charge <= 1.0), "flat through the tide")

## One lime scrubber with little left in it.
func _cartridge() -> void:
	room(); var bat := add("battery_small"); bat.state.charge = 3.5e6
	var sc := add("scrubber_lime", 1.25, 0.1, 1.2); wire(bat, sc); sc.state.loaded = true; sc.state.used = 65.0
	var c: Compartment = s.cell_comp[Vector3i.ZERO]; c.mix.add(Defs.Gas.CO2, 3.0, c.temp)
	for i in 30: Sim.step(0.1)
	Forecast.clear(); var line := find(Forecast.base(s), "scrubber")
	T.check(not line.is_empty() and line.advice == "Bake coral lime into soda lime.", "the cartridge is on the board: %s" % line)
	var use := Physiology.REST_O2 * Physiology.met(Forecast.EXERTION)
	within(line.get("eta", INF), until(func() -> bool:
		c.mix.add(Defs.Gas.CO2, use * Physiology.RQ * 0.1, c.temp); c.mix.remove(Defs.Gas.O2, use * 0.1)
		return sc.call("left") <= 0.05), "cartridge spent")
	var lock := add("locker", 6.0, 1.0); lock.inventory().add("soda_lime", 2); sc.state.used = 80.0; Forecast.clear()
	T.check(find(Forecast.base(s), "scrubber").get("advice", "") == "Load a spare from the lockers.", "a spare in the locker is pointed at")

## The board's first line is what really goes first, in three bases.
func _order() -> void:
	# 1: nearly empty battery before a nearly spent cartridge
	room(); var bat := add("battery_small"); bat.state.charge = 0.05e6
	var sc := add("scrubber_lime", 1.25, 0.1, 1.2); wire(bat, sc); sc.state.loaded = true; sc.state.used = 80.0
	var h := add("light_flood", 20.0, 20.0); wire(bat, h)
	for i in 30: Sim.step(0.1)
	Forecast.clear(); var list := Forecast.base(s)
	T.check(list[0].id == "battery" and list[0].level >= 1, "a flat battery comes first: %s" % [list])
	# 2: a full battery and the same cartridge
	bat.state.charge = 3.5e6; h.on = false; sc.state.used = 88.0; Sim.step(0.1); Forecast.clear(); list = Forecast.base(s)
	T.check(not list.is_empty() and list[0].id == "scrubber" and list[0].level == 2, "then the cartridge: %s" % [list])
	for i in range(1, list.size()): T.check(list[i].eta >= list[i - 1].eta, "soonest first")
	# 3: no power at all and too little oxygen
	room(); var c: Compartment = s.cell_comp[Vector3i.ZERO]; c.mix = GasMix.at_pressure([0.17, 0.83, 0.0, 0.0, 0.0], 101.3, c.volume, c.temp); Forecast.clear(); list = Forecast.base(s)
	T.check(not list.is_empty() and list[0].id == "oxygen" and list[0].advice == "Build an electrolyser.", "thin air comes first: %s" % [list])
	var use := Physiology.REST_O2 * Physiology.met(Forecast.EXERTION)
	within(list[0].eta, until(func() -> bool:
		c.mix.remove(Defs.Gas.O2, use * 0.1); return c.partial(Defs.Gas.O2) <= 16.0), "oxygen")

## Somebody with a body and pockets.
class Diver extends Node3D:
	var physio := {"water": 40.0, "food": 50.0}
	var inventory := Inventory.new(32)

func _needs() -> void:
	room(); var who := Diver.new(); Game.player = who
	var lock := add("locker", 3.0, 1.0); lock.inventory().add("water_bottle", 1); who.inventory.add("ration", 1); Forecast.clear()
	var water := find(Forecast.base(s), "water"); var food := find(Forecast.base(s), "food")
	T.near(water.get("eta", 0.0), 80.0 / (2.4 / 60.0 * 0.825), 2.0, "water: the diver and one bottle")
	T.near(food.get("eta", 0.0), 95.0 / (1.7 / 60.0 * 0.825), 5.0, "food: the diver and one ration")
	lock.inventory().add("water_bottle", 40); lock.inventory().add("ration", 10); Forecast.clear()
	T.check(find(Forecast.base(s), "water").is_empty() and find(Forecast.base(s), "food").is_empty(), "days away is not news")
	Game.creative = true; Forecast.clear(); T.check(Forecast.base(s).is_empty(), "nobody starves in creative"); Game.creative = false
	Game.player = null; who.free()

func _power_page() -> void:
	room(); var bat := add("battery_small"); bat.state.charge = 1.0e6
	var turb := add("turbine_small", 30.0, 30.0); var fab := add("fabricator", 3.0, 1.0); var sc := add("scrubber_lime", 1.25, 0.1, 1.2); sc.state.loaded = true
	for d in [turb, fab, sc]: wire(bat, d)
	fab.call("start", "steel_plate" if Registry.recipes.has("steel_plate") else fab.call("recipes")[0], _purse(), 1)
	var frame := add("smelter", 6.0, 1.0); Assembly.begin(frame); wire(bat, frame)
	for i in 30: Sim.step(0.1)
	Forecast.clear(); var p := Forecast.power(s)
	T.check(p.users.size() == 2 and p.users[0].device == sc and p.users[0].priority == 0 and p.users[1].priority == 2, "life support first, a frame is nobody: %d" % p.users.size())
	bat.state.charge = 0.0; turb.on = false; Sim.step(0.1); Forecast.clear(); p = Forecast.power(s)
	T.check(p.users[0].shed and p.users[1].shed and Forecast.dark(s), "dark: everything waits for power")
	var line := find(Forecast.base(s), "battery")
	T.check(line.get("eta", 9.0) == 0.0 and line.level == 2 and line.advice.begins_with("Nothing is charging"), "and the board says why: %s" % line)
	# a better rotor, better cells
	var was := float(turb.call("rated")); var room_was := bat.battery_capacity()
	turb.set_fit(["part_rotor_aircraft", "part_motor"] as Array[String]); T.near(turb.call("rated"), was * 1.3, 0.1, "aircraft propeller")
	var bank := add("battery_bank", 7.0, 1.0); var full := bank.battery_capacity(); bank.set_fit(["part_cells_lander", "part_cells", "part_board"] as Array[String])
	T.near(bank.battery_capacity(), full * 1.5, 1.0, "lander cells"); T.near(bat.battery_capacity(), room_was, 1.0, "a plain battery has no sockets")
	var t0 := float(fab.call("duration", fab.call("recipes")[0])); var w0 := float(fab.call("watts"))
	fab.set_fit(["part_motor_winch", "part_gearbox_trawler", "part_board"] as Array[String])
	T.near(fab.call("duration", fab.call("recipes")[0]), t0 / 1.3, 0.01, "winch motor is faster"); T.near(fab.call("watts"), w0 * 1.1 * 0.8, 0.1, "and the gearbox saves")
	var el := add("electrolyzer", 5.0, 1.8); wire(bat, el); bat.state.charge = 3.0e6; turb.on = true
	for i in 20: Sim.step(0.1)
	var o0 := float(el.get("o2_rate")); el.set_fit(["part_board", "part_pump_dive"] as Array[String]); Sim.step(0.1)
	T.near(el.get("o2_rate"), o0 * 1.5, o0 * 0.1, "dive ship pump makes half as much again")

func _purse() -> Inventory:
	var v := Inventory.new(32)
	for id in ["ore_iron", "ore_copper", "steel_plate", "copper_wire", "mechanical_parts"]: if Registry.items.has(id): v.add(id, 20)
	return v

## A big base: one look a second, so it may take a few milliseconds and no more.
func _cost() -> void:
	room(); var bat := add("battery_bank"); bat.state.charge = 2.0e7
	for i in 6: var t := add("turbine_small", 40.0 + 6.0 * i, 40.0); wire(bat, t)
	for i in 40: var l := add("light_wall", 0.5 + 0.15 * i, 0.1, 1.5); wire(bat, l)
	for i in 10: Sim.step(0.1)
	var t0 := Time.get_ticks_usec()
	for i in 20: Forecast.clear(); Forecast.base(s); Forecast.power(s)
	var ms := (Time.get_ticks_usec() - t0) / 20000.0
	print("  forecast on 47 wired machines: %.1f ms" % ms); T.check(ms < 12.0, "cheap enough: %.1f ms" % ms)

## 4L1: with every circuit dead the lander stays breathable for twenty minutes with someone living in it.
func _power_cut() -> void:
	Forecast.clear(); WorldGen.setup(1337); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base
	load("res://main/starter_base.gd").build(s)
	for d: Device in s.devices.values(): if d.def_id == "battery_small": d.state.charge = 0.0
	Sim.step(0.1); Forecast.clear()
	var c: Compartment = s.compartments[0]; var use := Physiology.REST_O2 * Physiology.met(0.25)
	T.check(Forecast.dark(s), "the power really is out"); T.check(Forecast.air(s) > 1200.0, "and the air is said to last %.0f s" % Forecast.air(s))
	var worst := 0
	var Monitor := load("res://sim/devices/monitor.gd")
	for i in 12000:
		Sim.step(0.1); c.mix.remove(Defs.Gas.O2, use * 0.1); c.mix.add(Defs.Gas.CO2, use * Physiology.RQ * 0.1, c.temp)
		if i % 100 == 0: worst = maxi(worst, Monitor.judge(c)[0])
	T.check(worst < 2, "twenty minutes later it is still breathable: %s" % [Monitor.judge(c)])
	T.check(s.devices.values().any(func(d: Device) -> bool: return d.def_id == "crank"), "the crank is there")
	var first := {}
	for d: Device in s.devices.values(): first[d.def_id] = d.priority
	T.check(first.smelter == 2 and first.fabricator == 2 and first.scrubber_lime == 0 and first.room_vent == 0, "who goes dark first: %s" % [first])
