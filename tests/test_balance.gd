extends Node
## Numbers that decide whether the game is fair: what things cost in ore and minutes, what can be got when, and how long a body
## lasts. Measured with the real recipes, the real ore field, the real suit and the real physiology.
var T
const Kit := preload("res://tests/balance_kit.gd")
const Progress := preload("res://data/items/progress.gd")
const Ore := preload("res://world/ore_node.gd")
const HANDS := 9.0                 ## s to aim and place one plate or machine: the one human guess in here
const FIT := 4.0                   ## s to take a part out of the tray, carry it over and push it in
const LOOK := 90.0                 ## s spent at a place once there
## The way through the first chapters: [name, {thing: count} to make or build, place to visit ("" none), blueprint it gives]
const WAY := [
	["turbine", {"turbine_small": 1, "copper_wire": 14}, "", ""],
	["first room", {"hull": 9, "door": 1, "hatch": 1, "bilge_pump": 1, "light_ceiling": 1, "copper_wire": 10, "pipe": 6}, "", ""],
	["scrubber", {"scrubber_lime": 1, "room_vent": 1}, "", ""],
	["electrolyser", {"electrolyzer": 1, "sea_vent": 1, "pipe": 10, "copper_wire": 6}, "", ""],
	["supply boat", {}, "supply_boat", ""],
	["chem bench and lime", {"chem_bench": 1, "soda_lime": 2}, "", ""],
	["the Sink", {}, "sink", "bp_scooter"],
	["fins", {"fins": 1}, "", ""],
	["scooter", {"scooter": 1}, "", ""],
	["reel", {"reel": 1}, "", ""],
	["survey camp", {}, "bp_detector", "bp_detector"],
	["research bench", {"research_bench": 1}, "", ""],
	["first tape", {}, "tape", "bp_twin_set"],
	["detector", {"detector": 1}, "", ""],
	["spare bottle", {"bottle_small": 1}, "", ""],
	["second turbine", {"turbine_small": 1, "copper_wire": 14}, "", ""],
	["deep room", {}, "cache", "bp_rebreather"],
	["rebreather", {"rebreather": 1}, "", ""],
	["titanium", {"titanium_plate": 4}, "", ""],
	["lander and barge", {}, "bp_pinger", "bp_pinger"],
	["boat", {"sub_keel": 1, "hull_ti": 10, "hatch_ti": 1, "helm": 1, "thruster": 2, "ballast_tank": 2, "battery_small": 1, "airlock_panel": 1, "door_ti": 1, "scrubber_lime": 1}, "", ""],
	["heated suit", {"suit_thermal": 1}, "tubes", "bp_thermal"],
]
var _w := {}

func run() -> void:
	Game.creative = false; Game.difficulty = "standard"; Game.seed_ = 1337; WorldGen.setup(1337); Progress.ensure_locks()
	_air(); _lungs(); _hazards(); _cold(); _bottles(); _locks(); _boat(); _deco(); _handbook_times()
	for sd: int in [1337, 7, 4242]: WorldGen.setup(sd); _tubes(sd)
	for sd: int in [1337, 7, 4242]: _w = Kit.world(sd, self); _pace(sd); _wreck_parts(sd); Kit.drop(_w)

# ------------------------------------------------------------------------------------------------- air
func _air() -> void:
	print("- minutes on one full 12 L bottle, swimming; water, then loop on the lander's gas")
	for d: float in [10.0, 25.0, 50.0, 90.0, 200.0]:
		var s := Kit.gear("issue"); var p := Ocean.pressure(-d)
		var l := Kit.gear("loop")
		var mins := s.minutes_at(p, Physiology.lpm_for(0.45)); var want: Vector2 = {10.0: Vector2(18, 40), 25.0: Vector2(12, 22), 50.0: Vector2(6, 13), 90.0: Vector2(4, 8), 200.0: Vector2(1.5, 4)}[d]
		T.check(mins >= want.x and mins <= want.y and l.minutes_at(p, Physiology.lpm_for(0.45)) > 40.0, "%.0f m: a bottle is %.1f min of swimming, the loop longer than any dive" % [d, mins])
		print("  %3.0f m: %.1f min swimming, %.1f resting, %.1f sprinting; loop %.0f" % [d, s.minutes_at(p, Physiology.lpm_for(0.45)), s.minutes_at(p, Physiology.lpm_for(0.0)), s.minutes_at(p, Physiology.lpm_for(0.95)), l.minutes_at(p, Physiology.lpm_for(0.45))])
	var b := Physiology.new(); var h := 0.0
	var m := _room(Kit.home_kpa(), Kit.Starter.mix_for(Kit.home_kpa()))
	while b.food > 20.0 and b.water > 20.0: b.step(0.5, _breath(m), m, 0.3, 0.4); h += 0.5
	print("  a body working at home is hungry or thirsty (20 of 100) after %.0f min: food %.0f water %.0f" % [h / 60.0, b.food, b.water])
	T.check(h > 1200.0, "a well fed body has twenty minutes before it complains (%.0f)" % (h / 60.0))
	var use: Dictionary = b.metabolism(); var tank: float = Kit.Starter.O2_TANK_KPA * 2.0 / (8.314 * 292.0) * 1000.0
	print("  lander oxygen lasts %.0f min, its lime %.0f min" % [tank / use.o2 / 60.0, Kit.Starter.LIME * 90.0 / use.co2 / 60.0])
	print("  cell of 15.6 m3: O2 from 35 to 10 kPa in %.0f min per diver, CO2 to 5 kPa in %.0f min with no scrubber (three cells: three times that)" % [25.0 * 15.6 / 8.314 / 292.0 * 1000.0 / use.o2 / 60.0, 5.0 * 15.6 / 8.314 / 292.0 * 1000.0 / use.co2 / 60.0])
func _room(kpa: float, mix: Array) -> Medium:
	var c := Compartment.new(); var l: Array[Vector3i] = []
	for i in 400: l.append(Vector3i(i, 0, 0))
	c.setup(l); c.temp = 293.0; c.mix = GasMix.at_pressure(mix, kpa, c.volume, 293.0)
	var m := Medium.new(); m.wet = false; m.comp = c; m.pressure = c.pressure(); m.temp = 293.0
	return m
func _breath(m: Medium) -> Dictionary:
	var s := Suit.new(); s.helmet = false; return s.breath(m)

func _lungs() -> void:
	print("- living in a room of plain buoy air at the lander's depth")
	var m := _room(Kit.home_kpa(), [0.21, 0.79]); var b := Physiology.new(); var br := _breath(m); var t := 0.0; var warn := -1.0; var hurt := -1.0
	while t < 6.0 * 3600.0 and hurt < 0.0:
		b.food = 90.0; b.water = 90.0; b.step(0.5, br, m, 0.2, 0.4); t += 0.5
		if warn < 0.0 and b.warnings().any(func(x: Dictionary) -> bool: return x.id == "lung"): warn = t
		if b.health < 99.0: hurt = t
	print("  O2 %.0f kPa: first warning after %.0f min, first health lost after %.0f min, lung %.2f" % [br.o2, warn / 60.0, hurt / 60.0, b.lung])
	T.check(warn > 5400.0 and hurt < 0.0, "buoy air at the lander's depth warns after an hour and a half and never hurts in six")
	# a player who lives there but dives on lander gas half of the time
	b = Physiology.new(); var sea := Kit.sea(-24.0); var s := Kit.gear("shelf"); var top := 0.0
	for i in 4 * 3600 * 2:
		b.food = 90.0; b.water = 90.0; b.core_temp = Physiology.T_WELL
		if int(i / 1200.0) % 2 == 0: b.step(0.5, br, m, 0.2, 0.4)
		else: b.step(0.5, s.breath(sea), sea, 0.45, 0.9)
		top = maxf(top, b.lung)
	T.check(top < 0.3, "and nobody who also dives notices it (%.2f)" % top)
	print("  half the day outside on lander gas: worst lung %.2f in four hours" % top)

## Seconds from the first warning to death when the player does nothing.
func _hazards() -> void:
	print("- first warning to death, doing nothing")
	var air := [0.21, 0.79]
	for c: Array in [["empty bottle, 24 m", "none", -24.0], ["air at 60 m", "air", -60.0], ["air at 90 m", "air", -90.0], ["pure O2 at 24 m", "o2", -24.0], ["lander mix at 130 m", "room", -130.0], ["found bottle at 230 m", "deep", -230.0],
			["plain suit at 230 m on loop, deep gas", "loop", -230.0], ["CO2 5 kPa in a room", "co2", -24.0], ["CO2 12 kPa in a room", "co2b", -24.0], ["O2 8 kPa in a room", "thin", -24.0]]:
		var s := Kit.gear("deep" if c[1] == "loop" else "issue"); var m := Kit.sea(c[2]); var b := Kit.body(); s.gear.tank2 = s.gear.tank2 if c[1] == "loop" else {}
		match c[1]:
			"none": s.gear.tank = Suit.filled("bottle_small", air, 100.0)
			"air": s.gear.tank = Suit.filled("bottle_small", air, 20000.0)
			"o2": s.gear.tank = Suit.filled("bottle_small", [1.0], 20000.0)
			"room": s.gear.tank = Suit.filled("bottle_small", Kit.Starter.mix_for(Kit.home_kpa()), 20000.0)
			"deep": s.gear.tank = Suit.filled("bottle_small", load("res://world/pois/loot.gd").mix_for(230.0), 17000.0)
			"co2": m = _room(344.0, [35.0 / 344, 180.0 / 344, 5.0 / 344, 124.0 / 344]); s.helmet = false
			"co2b": m = _room(344.0, [35.0 / 344, 180.0 / 344, 12.0 / 344, 117.0 / 344]); s.helmet = false
			"thin": m = _room(344.0, [8.0 / 344, 180.0 / 344, 0.0, 156.0 / 344]); s.helmet = false
		var warn := -1.0; var first := ""; var t := 0.0; var full: bool = c[1] in ["air", "room", "deep"]; var tank: Dictionary = (s.gear.tank as Dictionary).duplicate(true)
		while t < 3600.0 and not b.dead:
			var br := s.breath(m); b.step(0.5, br, m, 0.45, s.insulation()); s.consume(0.5, b.breathing_lpm(), m); t += 0.5
			if full: s.gear.tank = tank.duplicate(true)
			if warn < 0.0:
				var l := b.warnings().filter(func(x: Dictionary) -> bool: return not x.id in ["ceiling"])
				if not l.is_empty(): warn = t; first = l[0].text
		var id := String(c[1])
		if id != "none" and id != "co2b" and id != "thin": T.check(warn >= 0.0 and warn < 60.0 and (not b.dead or t - warn > 120.0), "%s: warned within a minute, two minutes to act (%.0f s)" % [c[0], t - warn])
		else: T.check(warn >= 0.0 and t - warn > 40.0, "%s: warned, %.0f s to act" % [c[0], t - warn])
		if id == "deep": T.check(b.cause_id != "cns", "a bottle found deep does not poison its finder")
		print("  %-40s warned at %4.0f s (%s), %s" % [c[0], warn, first, "dead at %.0f s: %s" % [t, b.cause] if b.dead else "alive after an hour, health %.0f" % b.health])

## The plain suit in vent water on helium: the first cold warning comes early enough to swim back.
func _cold() -> void:
	var b := Kit.body(); var s := Kit.gear("deep"); var m := Kit.sea(-230.0); var t := 0.0; var warn := -1.0; var hypo := -1.0
	while not b.dead and t < 1800.0:
		b.step(0.5, s.breath(m), m, 0.45, s.insulation()); s.consume(0.5, b.breathing_lpm(), m); t += 0.5
		if warn < 0.0 and b.warnings().any(func(x: Dictionary) -> bool: return x.id == "cold"): warn = t
		if hypo < 0.0 and b.core_temp < 306.15: hypo = t
	print("- cold at 230 m, plain suit, helium: warned at %.0f s, hypothermia at %.0f s, dead at %.0f s" % [warn, hypo, t])
	T.check(warn < 90.0 and hypo - warn > 120.0 and t - hypo > 180.0, "cold warns early: %.0f s to hypothermia, %.0f s more to death" % [hypo - warn, t - hypo])

# ------------------------------------------------------------------------------------------------- blood
## `b` at `kpa` for `s` seconds on `mix` ([o2, n2, co2, he]; loop: oxygen held at 70 kPa). Only its blood matters here.
func _hold(b: Physiology, kpa: float, mix: Array, s: float, loop := false) -> void:
	var m := Medium.new(); m.wet = true; m.pressure = kpa; m.temp = 305.0; var o2: float = 70.0 if loop else kpa * float(mix[0]); var k: float = (kpa - o2) / (float(mix[1]) + float(mix[3])); var t := 0.0
	var br := {"source": "tank", "o2": o2, "n2": k * mix[1], "he": k * mix[3], "co2": 0.0, "h2": 0.0, "pressure": kpa}
	while t < s and not b.dead: b.food = 90.0; b.water = 90.0; b.lung = 0.0; b.cns = 0.0; b.core_temp = Physiology.T_WELL; b.step(0.5, br, m, 0.1, 0.9); t += 0.5
## Seconds to swim up to `to` at 1 m/s, waiting under the ceiling.
func _rise(b: Physiology, from: float, to: float, mix: Array) -> float:
	var p := from; var t := 0.0
	while p > to + 0.01 and t < 20000.0: p = maxf(to, maxf(b.ceiling_kpa() * Physiology.EASE, p - Defs.RHO_G)); _hold(b, p, mix, 1.0); t += 1.0
	return t
## Decompression stays a decision: minutes, more for deeper and longer, less on better gas, and coming up fast still hurts.
func _deco() -> void:
	var air := [0.21, 0.79, 0.0, 0.0]; var home := Kit.home_kpa(); var room: Array = Kit.Starter.mix_for(home); var debt := {}
	print("- minutes from a dive out of the lander to one atmosphere, all stops")
	for d: float in [30.0, 45.0, 60.0, 90.0, 130.0]:
		for mins: float in [5.0, 15.0]:
			var b := Kit.body(); _hold(b, Ocean.pressure(-d), room, mins * 60.0, true); var a := _rise(b, Ocean.pressure(-d), home, room); debt[[d, mins]] = a + _rise(b, home, 101.4, room)
			print("  %3.0f m for %2.0f min: %.1f to the lander, %.1f in all" % [d, mins, a / 60.0, debt[[d, mins]] / 60.0])
			T.check(debt[[d, mins]] < 300.0 + maxf(0.0, d - 90.0) * 8.0 and b.bends < 0.001, "%.0f m for %.0f min owes at most about five minutes" % [d, mins])
	for mins: float in [5.0, 15.0]: T.check(debt[[30.0, mins]] < debt[[60.0, mins]] and debt[[60.0, mins]] < debt[[130.0, mins]], "deeper costs more")
	for d: float in [30.0, 60.0, 130.0]: T.check(debt[[d, 15.0]] > debt[[d, 5.0]], "longer costs more at %.0f m (%.0f s, %.0f s)" % [d, debt[[d, 5.0]], debt[[d, 15.0]]])
	var gas := {}
	for g: Array in [["air", air], ["nitrox", [0.5, 0.5, 0.0, 0.0]]]:
		var b := Physiology.new(); b.saturate(Ocean.pressure(-20.0)); gas[g[0]] = _rise(b, Ocean.pressure(-20.0), 101.4, g[1])
	T.check(gas.nitrox < gas.air * 0.75, "oxygen-rich gas pays off a fifth or more sooner (%.0f s against %.0f)" % [gas.nitrox, gas.air])
	# skipping the stops
	var b := Kit.body(); var t := 0.0; _hold(b, 101.3, air, 60.0); var sick := b.bends; var cost := b.wait_until_safe(101.3)
	while not b.dead and t < 900.0: _hold(b, 101.3, air, 1.0); t += 1.0
	T.check(sick > 0.3 and b.dead and t < 420.0, "straight from the lander to one atmosphere: bent in a minute (%.2f), dead in %.0f s" % [sick, t + 60.0])
	b = Kit.body(); _hold(b, Ocean.pressure(-60.0), room, 900.0, true); _hold(b, 101.3, air, 90.0); T.check(b.bends > 0.4, "skipping the stops after 60 m hurts (%.2f)" % b.bends); print("  skipped: bends %.2f after a minute, %.0f min to clear with the bubbles in" % [sick, cost / 60.0])
	T.check(cost > 600.0, "with bubbles in the blood the gas is stuck: waiting it out takes %.0f min, so a chamber is worth having" % (cost / 60.0))
	var Chamber := load("res://sim/devices/recompression_chamber.gd"); var sum := 0.0; b = Kit.body(); _hold(b, 101.3, air, 60.0)
	for e: Array in Chamber.plan(b.tissues, b.bends, 101.3, 400.0, 101.3, PackedFloat64Array([21.0, 80.0, 0.0]), PackedFloat64Array([0.21, 0.79, 0.0])): sum += float(e[1])
	print("  the chamber treats that in %.1f min" % (sum / 60.0)); T.check(sum < 600.0 and sum < cost, "and it cures in minutes (%.0f s)" % sum)
	# the time shown is the time it takes
	b = Physiology.new(); b.saturate(Ocean.pressure(-20.0)); _hold(b, Ocean.pressure(-9.0), air, 1.0); var said := b.wait_until_safe(); t = 0.0
	while not b.safe_at(Defs.ATM) and t < 3000.0: _hold(b, Ocean.pressure(-9.0), air, 0.5); t += 0.5
	T.near(t, said, 3.0, "Clear in %s is true" % Fmt.time(said))
	b = Physiology.new(); b.saturate(Ocean.pressure(-20.0)); _hold(b, Ocean.pressure(-5.0), air, 1.0); said = b.wait_until_safe(); t = 0.0; T.check(b.supersaturation() > 1.0, "bubbling")
	while said > 0.0 and not b.safe_at(Defs.ATM) and t < 3000.0: _hold(b, Ocean.pressure(-5.0), air, 0.5); t += 0.5
	T.near(t, maxf(said, 0.0), 6.0, "and with bubbles too (%s)" % Fmt.time(said))

## The tables of the handbook (h03_pressure.gd) against the body.
func _handbook_times() -> void:
	var air := [0.21, 0.79, 0.0, 0.0]; var t60 := [0.17, 0.43, 0.0, 0.40]; var t90 := [0.12, 0.30, 0.0, 0.58]; var text := ""
	for a: Dictionary in load("res://data/handbook/h03_pressure.gd").data().values(): text += str(a.body)
	print("- handbook, minutes of ascent")
	for e: Array in [["Air, 30 m", air, 30.0, 20], ["Air, 40 m", air, 40.0, 15], ["Air, 40 m", air, 40.0, 30], ["Trimix 17/40, 60 m", t60, 60.0, 10], ["Trimix 17/40, 60 m", t60, 60.0, 30], ["Trimix 12/58, 90 m", t90, 90.0, 10], ["Trimix 12/58, 90 m", t90, 90.0, 20]]:
		var b := Physiology.new(); b.saturate(101.3); _hold(b, Ocean.pressure(-e[2]), e[1], e[3] * 60.0); var m := _rise(b, Ocean.pressure(-e[2]), 101.4, e[1]) / 60.0
		var row := "[cell]%s   [/cell][cell]%d min   [/cell][cell]%s min[/cell]" % [e[0], e[3], String.num(m, 1)]; T.check(text.contains(row), "handbook says so: " + row)
	for d: float in [15.0, 20.0, 30.0, 40.0]:
		var b := Physiology.new(); b.saturate(Ocean.pressure(-d)); var c := b.ceiling_depth(); var m := _rise(b, Ocean.pressure(-d), 101.4, air) / 60.0
		var row := "[cell]%d m   [/cell][cell]%d m   [/cell][cell]%s min[/cell]" % [int(d), roundi(c), String.num(m, 1)]; T.check(text.contains(row), "handbook says so: " + row)

## The dive to the heated suit's drawings, from a boat at the mouth: a good swim, a scooter, a slow and slightly lost one, and one
## who never finds warm water and turns round a minute after the first cold warning.
func _tubes(sd: int) -> void:
	var c := WorldGen.cave("tubes"); _warm_water(c, sd); var way := PackedVector3Array([(c.pos as Vector3) - (c.spots.into as Vector3) * 14.0 + Vector3(0, 2, 0), c.pos]); way.append_array(c.route); print("- the tubes from a boat, seed %d" % sd)
	for e: Array in [["swim", {}], ["scooter", {"scooter": true}], ["swim, cabin at 5 bar", {"cabin": 500.0}], ["swim, cabin at 1 atm", {"cabin": 101.3}], ["scooter, cabin at 1 atm", {"cabin": 101.3, "scooter": true}], ["slow and lost for 90 s", {"slow": 0.7, "lost": 90.0}], ["the same, no warm water", {"slow": 0.7, "lost": 90.0, "cold": true}]]:
		var r := Kit.from_boat("deep", way, 120.0, e[1])
		print("  %-24s wet %3.0f s, back at %.1f C, lock %3.0f s, coldest %.1f C, then %.1f min aboard, health %.0f, gas low %.0f min %s" % [e[0], r.wet_s, r.back - 273.15, r.lock_s, r.cold - 273.15, r.stop_s / 60.0, r.health, r.low, r.cause])
		if e[1].get("cold", false): continue                                 # for the record: what it was like
		T.check(not r.dead and r.health > 99.0 and r.cold > (307.15 if not e[1].has("lost") else 306.65), "seed %d, %s: warm enough all the way, lock included (%.1f C)" % [sd, e[0], r.cold - 273.15])
		T.check(r.lock_s + r.stop_s < 600.0, "seed %d, %s: owes %.1f min in all" % [sd, e[0], (r.lock_s + r.stop_s) / 60.0])
		if not e[1].has("lost"): T.check(r.lock_s <= (150.0 if e[1].get("cabin", 344.0) > 200.0 else 300.0), "seed %d, %s: %.0f s of it in the lock" % [sd, e[0], r.lock_s])
	# never finds the warm: swims in slowly, and a minute after the warning turns back
	var b := Kit.body(); var s := Kit.gear("deep"); var t := 0.0; var warn := -1.0; var turn := -1.0; var home := -1.0; var m := Kit.sea(-250.0); var low := 400.0
	while not b.dead and t < 900.0 and (home < 0.0 or t < home):
		b.step(0.5, s.breath(m), m, 0.45, s.insulation()); s.consume(0.5, b.breathing_lpm(), m); t += 0.5; low = minf(low, b.core_temp)
		if warn < 0.0 and b.warnings().any(func(x: Dictionary) -> bool: return x.id == "cold"): warn = t
		if turn < 0.0 and warn >= 0.0 and t >= warn + 60.0: turn = t; home = t * 2.0
	print("  never warm: warned at %.0f s, turned at %.0f s, aboard at %.0f s with %.1f C" % [warn, turn, home, low - 273.15])
	T.check(not b.dead and low > 306.15, "seed %d: who turns back a minute after the warning is aboard before hypothermia (%.1f C)" % [sd, low - 273.15])

## The seeps warm the water round them, smoothly, and nothing else: pressure stays, the open sea stays cold.
func _warm_water(c: Dictionary, sd: int) -> void:
	Sim.reset(Vector3(0, -30, 0)); var case: Vector3 = c.spots.case; var m := Sim.sample(case); var jump := 0.0; var was := Sim.sample(case).temp
	T.check(m.wet and m.comp == null and m.temp > 300.0 and absf(m.pressure - Ocean.pressure(case.y)) < 0.01, "seed %d: the warm room is warm (%.0f C)" % [sd, m.temp - 273.15])
	for i in 400:
		var p := case + Vector3(i * 0.05, 0, 0); var t := Sim.sample(p).temp; jump = maxf(jump, absf(t - was)); was = t
	T.check(jump < 0.6, "no step at its edge (%.2f K in 5 cm at most)" % jump); T.near(was, Ocean.temperature(case.y), 0.01, "and cold again beyond it")
	T.near(Sim.sample(c.pos).temp, Ocean.temperature((c.pos as Vector3).y), 0.01, "the mouth is as cold as the sea")

## Bottles lying about: fit to breathe where they lie, and the card on them tells the truth.
func _bottles() -> void:
	var Loot := load("res://world/pois/loot.gd"); var Items := load("res://ui/widgets/items.gd"); var worst := Vector2(INF, 0.0); var n2 := 0.0
	for staged: bool in [false, true]:
		for d in range(20, 900, 10):
			var mix: Array = Loot.mix_for(float(d), staged); var p := Ocean.pressure(-float(d)); worst = Vector2(minf(worst.x, p * mix[0]), maxf(worst.y, p * mix[0])); n2 = maxf(n2, p * mix[1])
			T.near(float(mix[0]) + float(mix[1]) + float(mix[3]), 1.0, 0.001, "fractions add up at %d m" % d)
			var g := GasMix.at_pressure(mix, 20000.0, 0.012, 290.0); var ok: Vector2 = Items.breathing_range(g)
			T.check(ok.x <= d and ok.y >= d, "the card on a bottle from %d m says it is good there (%s)" % [d, ok])
	print("- found bottles, 20 to 900 m: O2 %.0f to %.0f kPa where they lie, N2 at most %.0f" % [worst.x, worst.y, n2])
	T.check(worst.x >= 40.0 and worst.y <= 140.0 and n2 < 330.0, "found gas neither starves, poisons nor stuns where it lies")
	var lean: Vector2 = Items.breathing_range(GasMix.at_pressure(Loot.mix_for(45.0, true), 20000.0, 0.012, 290.0)); print("  cave divers' gas from 45 m: good from %.0f to %.0f m" % [lean.x, lean.y])

## The boat that the story asks for before the vents needs nothing that only the vents or anything later gives.
func _boat() -> void:
	var raw := {}; var work := {}; var late := []
	for step: Array in WAY:
		if step[0] != "boat": continue
		for id: String in step[1]:
			if Registry.blueprint_of(id) != "": late.append(id)
			T.check(not _def(id).is_empty(), "%s exists and has a price" % id)
			_need(id, int(step[1][id]), {}, raw, work)
	for id: String in ["sulfide_chunk", "nodule", "rare_earth", "calcite_spar", "ore_uranium", "lithium_clay"]: if raw.has(id): late.append(id)
	print("- boat from nothing: %s, %.0f s at the machines" % [raw, work.craft])
	T.check(late.is_empty(), "the boat needs no plan and nothing from the vents or below: %s" % [late])
	var tubes: Vector3 = WorldGen.cave("tubes").pos
	T.check(Ocean.pressure(tubes.y) - Kit.home_kpa() < float(Registry.panels.hull_ti.rating), "titanium holds the lander's pressure at the tubes (%.0f of %.0f kPa)" % [Ocean.pressure(tubes.y) - Kit.home_kpa(), float(Registry.panels.hull_ti.rating)])
	var story: Node = load("res://main/story.gd").new()
	var ids: Array = (story.call("_deeper") as Array).map(func(o: Dictionary) -> String: return o.id)
	story.free()
	T.check(ids.find("titanium") < ids.find("hull") and ids.find("trial") >= 0 and ids.find("trial") < ids.find("vents") and ids.find("vents") < ids.find("tubes"), "titanium, a boat, the vents, the tubes, in that order: %s" % [ids])

## Machine parts lying in crates and lockers a diver without a boat can reach.
func _wreck_parts(sd: int) -> void:
	var Build := load("res://world/pois/build.gd"); var Loot := load("res://world/pois/loot.gd"); var got := {}; var n := 0; var crates := 0
	for e: Dictionary in _w.pois:
		if float(e.depth) > 90.0: continue
		for p: Dictionary in (Build.build(e) as Dictionary).props:
			if str(p.type) != "loot": continue
			crates += 1
			for id: String in Loot.roll(str(p.table), float(e.depth), hash("%s/%s/%d" % [e.id, p.key, int(e.seed)])):
				if Assembly.part_type(id) != "": got[id] = int(got.get(id, 0)) + 1; n += 1
	print("- machine parts in %d crates above 90 m, seed %d: %d, %s" % [crates, sd, n, got])
	T.check(n >= 4 and n <= 20, "seed %d: a few ready parts lie about, never so many that nobody makes one (%d)" % [sd, n])

# ------------------------------------------------------------------------------------------------- recipes
func _def(id: String) -> Dictionary:
	if Assembly.is_assembly(id):                           # by hand: the frame, and every part as a thing to make
		var c := Assembly.frame_cost(id)
		for p: String in Assembly.standard_fit(id): c[p] = int(c.get(p, 0)) + 1
		return c
	for t: Dictionary in [Registry.devices, Registry.panels]: if t.has(id): return t[id].get("cost", {})
	return {}
func _recipe(id: String) -> Dictionary:
	if Registry.recipes.has(id): return Registry.recipes[id]
	for r: Dictionary in Registry.recipes.values(): if (r.get("out", {}) as Dictionary).has(id): return r
	return {}
func _is_raw(id: String) -> bool: return _recipe(id).is_empty()
## Raw needs and craft seconds of `n` of `id`, taking from `stock` first. Leftovers of a batch go back into stock.
func _need(id: String, n: int, stock: Dictionary, raw: Dictionary, work: Dictionary) -> void:
	var have := mini(n, int(stock.get(id, 0)))
	if have > 0: stock[id] = int(stock[id]) - have; n -= have
	if n <= 0: return
	var cost := _def(id)
	if not cost.is_empty():
		work.hands = float(work.get("hands", 0.0)) + (HANDS + FIT * Assembly.slots(id).size() + (Assembly.WELD_TIME if Assembly.is_assembly(id) else 0.0)) * n
		for k: String in cost: _need(k, int(cost[k]) * n, stock, raw, work)
		return
	var r := _recipe(id)
	if r.is_empty(): raw[id] = int(raw.get(id, 0)) + n; return
	var per := int(r.out[id]); var runs := ceili(float(n) / per)
	work.craft = float(work.get("craft", 0.0)) + float(r.time) * runs
	for k: String in r["in"]: _need(k, int(r["in"][k]) * runs, stock, raw, work)
	for k: String in r.out: stock[k] = int(stock.get(k, 0)) + int(r.out[k]) * runs
	stock[id] = int(stock[id]) - n

## Shallowest depth at which each raw thing is found, from what the ore table and the finds really give; then what each plan needs.
func _locks() -> void:
	print("- what each plan needs that comes from deeper than the plan itself")
	var depth := {"kelp_fiber": 17.0, "raw_fish": 10.0, "salvage": 20.0, "data_tape": 22.0, "calcite_spar": 60.0, "rare_earth": 205.0}
	for d in range(12, 900, 4):
		var z := 0.0
		for zz in range(-450, 1850, 8): if absf(-WorldGen.height(40.0, zz) - d) < 6.0: z = zz; break
		if absf(-WorldGen.height(40.0, z) - d) > 8.0: continue
		var tab: Dictionary = WorldGen.ore_table(40.0, z)
		for id: String in tab: if float(tab[id]) > 0.03 and not depth.has(id): depth[id] = float(d)
	print("  shallowest, m: %s" % depth)
	var at := {"bp_scooter": 35.0, "bp_rebreather": 90.0, "bp_detector": 35.0, "bp_pinger": 95.0, "bp_lift_bag": 60.0, "bp_sonar_mast": 240.0, "bp_chamber": 150.0, "bp_thermal": 250.0, "bp_rov": 260.0, "bp_reactor": 260.0, "bp_composite": 260.0, "bp_hardsuit": 640.0,
		"bp_twin_set": 45.0, "bp_cargo_rack": 45.0, "bp_battery_bank": 45.0, "bp_plasma_cutter": 90.0, "bp_amine": 90.0, "bp_seabed_miner": 90.0, "bp_scooter2": 250.0, "bp_drill_arm": 250.0}
	for bp: String in Registry.blueprints():
		for id: String in Registry.blueprints()[bp]:
			var raw := {}; var work := {}; _need(id, 1, {}, raw, work); var worst := 0.0; var what := ""
			for k: String in raw: if float(depth.get(k, 9999.0)) > worst: worst = depth.get(k, 9999.0); what = k
			print("  %-16s %-22s plan at %3.0f m, hardest raw %s at %.0f m%s   raw %s craft %.0f s" % [bp, id, at.get(bp, -1.0), what, worst, "   LATER" if worst > float(at.get(bp, 0.0)) + 30.0 else "", raw, work.get("craft", 0.0)])
			if bp in ["bp_scooter", "bp_twin_set", "bp_detector", "bp_rebreather", "bp_battery_bank", "bp_cargo_rack", "bp_lift_bag", "bp_pinger", "bp_thermal"]: T.check(worst <= float(at[bp]) + 5.0, "%s: nothing in it from deeper than its plan (%s, %.0f m)" % [id, what, worst])
	print("  everything else, raw and craft time:")
	for t: Dictionary in [Registry.devices, Registry.panels, Registry.items]:
		for id: String in t:
			if Registry.blueprint_of(id) != "" or (t == Registry.items and _is_raw(id)): continue
			var raw := {}; var work := {}; _need(id, 1, {}, raw, work); var n := 0
			for k: String in raw: n += int(raw[k])
			if n == 0 or n >= 14: print("    %-20s %3d raw %s craft %.0f s" % [id, n, raw, work.get("craft", 0.0)])

# ------------------------------------------------------------------------------------------------- pace
func _place(w: Dictionary, what: String) -> Vector3:
	match what:
		"sink": return WorldGen.cave("sink").spots.remains
		"cache": return WorldGen.cave("sink").spots.cache
		"tubes": return WorldGen.cave("tubes").spots.case
		"tape":
			for e: Dictionary in w.pois: if e.id == "survey_camp_0": return e.pos
	if what.begins_with("bp_"): return Kit.poi_with(w, what).pos
	return Kit.site(w, what)
func _pace(sd: int) -> void:
	print("- pace, seed %d" % sd)
	var stock := (Kit.Starter.LOCKER as Dictionary).duplicate(); stock.erase("ration"); stock.erase("water_bottle")
	var worst := 0.0; var gone := {}; var now := 0.0; var speed: float = Kit.PlayerS.SWIM; var power := 1.0
	for step: Array in WAY:
		var raw := {}; var work := {}; var line := ""
		var hidden: Array = []
		for id: String in step[1]:
			if _def(id).is_empty() and _is_raw(id): hidden.append(id); continue
			_need(id, int(step[1][id]), stock, raw, work)
		var got := _gather(raw, gone, speed, power)
		var t: float = got[0] + float(work.get("craft", 0.0)) + float(work.get("hands", 0.0))
		if step[2] != "":
			t += Kit.flat(_place(_w, step[2]), Vector3.ZERO) * 2.0 / speed + LOOK
			if step[2] == "tape": t = 180.0
			elif step[2] == "supply_boat": for k: Array in [["polymer", 6], ["steel_plate", 6], ["glass", 2]]: stock[k[0]] = int(stock.get(k[0], 0)) + int(k[1])
		now += t; worst = maxf(worst, t)
		T.check((got[2] as Array).is_empty() and hidden.is_empty(), "seed %d: %s can be had (%s %s)" % [sd, step[0], got[2], hidden])
		print("  %3.0f min (+%4.1f) %-20s dives %d, gather %4.0f s, craft %3.0f s, raw %s%s%s" % [now / 60.0, t / 60.0, step[0], got[1], got[0], work.get("craft", 0.0), raw, " MISSING " + str(got[2]) if not (got[2] as Array).is_empty() else "", " UNKNOWN " + str(hidden) if not hidden.is_empty() else ""])
		if step[0] == "fins": speed *= 1.18
		if step[0] == "scooter": speed *= 1.7
	T.check(worst < 1080.0 and now > 2700.0, "seed %d: the longest step is %.0f min of flawless play, the lot %.0f min" % [sd, worst / 60.0, now / 60.0])
## Seconds and dives to bring home `raw`, nearest first, home again after 15 minutes out or 30 full slots. Kelp: from the plants themselves.
func _gather(raw: Dictionary, gone: Dictionary, speed: float, power: float) -> Array:
	var t := 0.0; var at := Vector3(0, Kit.HOME_Y, 0); var dives := 0; var out := 0.0; var missing: Array = []
	for id: String in raw:
		var left := int(raw[id])
		if id == "kelp_fiber":
			t += left * 1.0 + 2.0 * 45.0 / speed; dives += 1; continue
		var list: Array = []; var r := 120.0
		if not Ore.DEF.has(id): missing.append("%s x%d" % [id, left]); continue
		while r < 700.0:
			list = _w.ores.outcrops(Vector3(0, Kit.HOME_Y, 0), r, id).filter(func(e: Dictionary) -> bool: return not gone.has(e.pos))
			var n := 0
			for e: Dictionary in list: n += int(e.left)
			if n >= left: break
			r *= 1.5
		if list.is_empty(): missing.append("%s x%d" % [id, left]); continue
		while left > 0 and not list.is_empty():
			var best := {}; var bd := INF
			for e: Dictionary in list: var d := at.distance_to(e.pos); if d < bd: bd = d; best = e
			list.erase(best); gone[best.pos] = true; var take := mini(left, int(best.left)); left -= take
			if out == 0.0: dives += 1
			var s: float = bd / speed + take * float(Ore.DEF[id].hard) / power + 3.0; t += s; out += s; at = best.pos
			if out > 900.0: t += at.distance_to(Vector3(0, Kit.HOME_Y, 0)) / speed; at = Vector3(0, Kit.HOME_Y, 0); out = 0.0
	t += at.distance_to(Vector3(0, Kit.HOME_Y, 0)) / speed
	return [t, dives, missing]
