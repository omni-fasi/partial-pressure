extends Node3D
## Three bases as people build them, one game day each, with somebody careless at home who breathes all day and keeps the smelter and the
## fabricators busy half of the time. A shortage may stop the workshop. It may not stop the air, break a cable or come unannounced.
var T
var s: Structure
var said: Array[String] = []
const Starter := preload("res://main/starter_base.gd")
const Watch := preload("res://ui/widgets/power_watch.gd")
const DIRS: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 0, -1), Vector3i(-1, 0, 0)]
const BASES := [["first evening", 1, []], ["workshop and air", 2, ["set_workshop", "set_air"]], ["four rooms", 4, ["set_workshop", "set_air", "set_power", "set_room"]]]
const TURBINE_AT := 900.0          ## s into the game before a slow player has the first one turning

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Game.creative = false; Game.difficulty = "standard"; Game.flags = {}; seed(5)
	Events.toast.connect(_heard)
	for b: Array in BASES: _day(b)
	_first_line("the first hour", [], 0, func() -> void: pass, "battery")
	_first_line("too much for one turbine", ["set_air"], 1, _thirsty, "battery")
	_first_line("smelting on one turbine", ["set_workshop"], 1, func() -> void: for i in 2: of("smelter")[0].start("steel_plate", ore(), 50), "workshop")
	_first_line("last cartridge", ["set_workshop", "set_power"], 4, func() -> void: for d in of("scrubber_lime"): d.inventory().remove("soda_lime", d.inventory().count("soda_lime")); d.state.loaded = true; d.state.used = 80.0, "scrubber")
	_cable()
	Events.toast.disconnect(_heard); Forecast.clear(); Sim.reset(Vector3.ZERO)
func _heard(t: String, _k: String) -> void: said.append(t)

# ------------------------------------------------------------------------------------------------- the base
func base(sets: Array) -> void:
	Forecast.clear(); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; Starter.build(s)
	for id: String in sets:
		var best := []; var why := {}                               # a door into the base if there is a place for one, else just against it
		for c: Vector3i in s.cell_comp.keys(): for d in DIRS: for t in 4: for q: Vector3i in Sets.plan(id).cells:
			if s.cell_comp.has(c + d) or not best.is_empty() and best[2] == "base": continue
			var at := c + d - Sets.turned(q, Vector3i.ZERO, t); var v := Sets.survey(s, id, at, t); why[v.why] = int(why.get(v.why, 0)) + 1
			if v.why == "" and v.touch and (best.is_empty() or v.door == "base"): best = [at, t, v.door]
		T.check(not best.is_empty(), "%s stands against the base: %s" % [id, why])
		if best.is_empty(): continue
		var job := Sets.begin(s, id, best[0], best[1])
		while not Sets.step(job, 9): pass
		s.rebuild_compartments(); s.rebuild_nets(); _dry()
func _dry() -> void:
	for c in s.compartments:
		if not c.flooded(): continue
		var p := Ocean.pressure(s.to_world(Vector3(0, c.y_min * Defs.CELL, 0)).y); c.water = 0.0; c.temp = 292.0; c.mix = GasMix.at_pressure(Starter.mix_for(p), p, c.volume, 292.0)
func of(id: String) -> Array[Device]:
	var out: Array[Device] = []
	for d: Device in s.devices.values(): if d.def_id == id: out.append(d)
	return out
func turbine(i: int) -> void:
	var at := Vector3(-14.0 - 11.0 * i, 0, -6.0 + 9.0 * (i % 2)); at.y = s.to_local(Vector3(0, WorldGen.height(at.x, at.z), 0)).y
	var t := s.add_device("turbine_small", Transform3D(Basis.IDENTITY, at)); var bat := of("battery_small")[0]
	s.add_line("power", 0, {"dev": t.uid, "port": 0}, {"dev": bat.uid, "port": 0}, PackedVector3Array([s.port_local(t, 0), s.port_local(bat, 0)]))
func breathe(dt: float) -> void:
	var r: Compartment = s.cell_comp[Starter.CELLS[1]]; var use := Physiology.REST_O2 * Physiology.met(0.3)
	r.mix.add(Defs.Gas.CO2, r.mix.remove(Defs.Gas.O2, use * dt) * Physiology.RQ, r.temp)
func stored() -> float:
	var j := 0.0
	for d: Device in s.devices.values(): if d.is_battery(0): j += d.battery_stored()
	return j
func ore() -> Inventory: var v := Inventory.new(8); v.add("ore_iron", 100); v.add("steel_plate", 50); v.add("copper_wire", 50); return v

# ------------------------------------------------------------------------------------------------- a day
func _day(b: Array) -> void:
	base(b[2]); said.clear(); var watch := Watch.new(); var up := 0
	if b[2].size() > 0: for d in of("battery_small"): d.state.charge = 0.5 * d.battery_capacity()
	var t := 0.0
	var r := {"flat": 0.0, "dark": 0.0, "air": 0.0, "air_run": 0.0, "work": 0.0, "wait": 0.0, "co2": 0.0, "o2": 99.0, "warned": -1.0, "short": -1.0}; var run_ := 0.0; var idle_ := 0.0; var made := 0
	while t < Defs.DAY_LENGTH:
		if up < int(b[1]) and t >= TURBINE_AT * (0.0 if b[2].size() > 0 else 1.0): turbine(up); up += 1
		if fmod(t, 120.0) < 0.05:                                                            # a minute of work for every machine, every two minutes
			for d: Device in of("smelter") + of("fabricator"):
				for i in d.inventory().slots.size(): d.inventory().slots[i] = {}
				if d.queue.is_empty(): d.start("steel_plate" if d.def_id == "smelter" else "mechanical_parts", ore(), 12); made += 12
			for d in of("scrubber_lime"): if d.inventory().count("soda_lime") == 0: d.inventory().add("soda_lime", 1)
		breathe(0.1); Sim.step(0.1); t += 0.1; watch.step(0.1, null)
		var life := 1.0; var work := false; var wait := false
		for d: Device in s.devices.values():
			if d.priority == 0 and d.demand(0) > 0.0 and d.def.get("watts", 0.0) > 0.0: life = minf(life, d.powered)
			elif d.priority == 2 and d.demand(0) > 100.0: work = true; wait = wait or d.powered < 0.5
		if stored() < 1.0: r.flat += 0.1
		if life < 0.5: r.air += 0.1; run_ += 0.1; r.air_run = maxf(r.air_run, run_)
		else: run_ = 0.0
		if work: r.work += 0.1
		idle_ = idle_ + 0.1 if wait else 0.0
		if wait: r.wait += 0.1
		if idle_ > 10.0 and r.short < 0.0: r.short = t
		if r.warned < 0.0 and not said.is_empty(): r.warned = t
		var room: Compartment = s.cell_comp[Starter.CELLS[1]]; r.co2 = maxf(r.co2, room.partial(Defs.Gas.CO2)); r.o2 = minf(r.o2, room.partial(Defs.Gas.O2))
	var burnt := s.lines.values().filter(func(l: Line) -> bool: return l.broken).size()
	print("  %-18s battery empty %4.0f s, life support short %4.0f s (longest %3.0f), workshop asked %4.0f s and waited %4.0f, cables burnt %d, CO2 to %.1f kPa, O2 from %.1f, first word %.0f s, first wait %.0f s" % [b[0], r.flat, r.air, r.air_run, r.work, r.wait, burnt, r.co2, r.o2, r.warned, r.short])
	print("      said: ", said)
	T.check(burnt == 0, "%s: no cable burns (%d)" % [b[0], burnt])
	T.check(r.co2 < 4.0 and r.o2 > 16.0, "%s: the air stays good (CO2 %.1f, O2 %.1f)" % [b[0], r.co2, r.o2])
	T.check(r.air_run < 600.0, "%s: life support is never out for ten minutes on end (%.0f s)" % [b[0], r.air_run])
	T.check(r.short < 0.0 or r.warned >= 0.0 and r.warned <= r.short + 5.0, "%s: said before anything waits (%.0f s, %.0f s)" % [b[0], r.warned, r.short])
	T.check(said.size() <= 12, "%s: and not said all day long (%d)" % [b[0], said.size()])

func _thirsty() -> void:
	of("electrolyzer")[0].settings.rate = 100.0; var bat := of("battery_small")[0]
	for i in 3:
		var l := s.add_device("light_flood", Transform3D(Basis.IDENTITY, Vector3(-8.0 - 3.0 * i, 3, 8)))
		s.add_line("power", 0, {"dev": l.uid, "port": 0}, {"dev": bat.uid, "port": 0}, PackedVector3Array([s.port_local(l, 0), s.port_local(bat, 0)]))
## Then nobody touches anything: the first line of the board against what really goes first.
func _first_line(what: String, sets: Array, turbines: int, prepare: Callable, want: String) -> void:
	base(sets)
	for i in turbines: turbine(i)
	if turbines > 0: for d in of("battery_small"): d.state.charge = 0.25 * d.battery_capacity()
	prepare.call()
	for i in 100: breathe(0.1); Sim.step(0.1)
	Forecast.clear(); var list := Forecast.base(s); T.check(not list.is_empty(), "%s: the board has something to say" % what)
	if list.is_empty(): return
	var first: Dictionary = list[0]; var t := 0.0; var got := ""; var use := Forecast._use(); var r: Compartment = s.cell_comp[Starter.CELLS[1]]
	while t < 4500.0 and got == "":
		r.mix.add(Defs.Gas.CO2, r.mix.remove(Defs.Gas.O2, use * 0.1) * Physiology.RQ, r.temp); Sim.step(0.1); t += 0.1          # breathes as the forecast expects
		if stored() < 1.0: got = "battery"
		elif of("smelter").any(func(d: Device) -> bool: return not d.queue.is_empty() and d.powered < 0.7): got = "workshop"
		elif of("scrubber_lime").all(func(d: Device) -> bool: return float(d.call("left")) <= 0.05 and d.inventory().count("soda_lime") == 0): got = "scrubber"
		elif r.partial(Defs.Gas.O2) < 16.0: got = "oxygen"
	print("  %-26s board: %s" % [what, list.map(func(e: Dictionary) -> String: return "%s, %.0f s, %s" % [e.label, e.eta, e.advice])], " then: ", got, " after %.0f s" % t)
	T.check(got == want and first.id == ("battery" if want == "workshop" else want), "%s: %s goes first, and the board says so (%s, %s)" % [what, want, got, first.id])
	T.check(absf(t - first.eta) < first.eta * 0.25 + 30.0, "%s: in about the time it says (%.0f s, was %.0f)" % [what, first.eta, t])

## Everything on at once next to the lander's machines, on its thin cable, with more power than the cable can carry.
func _cable() -> void:
	base(["set_workshop", "set_air"]); said.clear(); var watch := Watch.new()
	for i in 4: turbine(i)
	of("battery_small")[0].state.charge = 3.0e6; Sim.time = 175.0
	for d: Device in of("smelter") + of("fabricator"): d.start("steel_plate" if d.def_id == "smelter" else "mechanical_parts", ore(), 40)
	var worst := 1.0; var n := of("battery_small")[0].net(0); var most := 0.0
	for i in 1500:
		breathe(0.1); Sim.step(0.1); watch.step(0.1, null); n = of("battery_small")[0].net(0); most = maxf(most, n.demand)
		for d in of("scrubber_lime") + of("light_ceiling") + of("room_vent"): if d.demand(0) > 0.0 and i > 5: worst = minf(worst, d.powered)
	var gone := s.lines.values().filter(func(l: Line) -> bool: return l.broken).size()
	print("  thin cable: asked for %.0f W of %.0f, life support at least %.2f, burnt %d, said %s" % [most, n.capacity(), worst, gone, said])
	T.check(most > 5000.0 and gone == 0 and worst > 0.95, "the thin cable carries what it can, air first, and does not burn (%.0f W, %d, %.2f)" % [most, gone, worst])
	T.check(said.any(func(t: String) -> bool: return t.contains("cable")), "and the player is told: %s" % [said])
