extends Node
## The handbook text: every link resolves, every machine, panel and gas has an article, BBCode is balanced, tables are whole,
## and the numbers that the text quotes still match the simulation.
var T
const DIR := "res://data/handbook/"
const CATS := ["First day", "Breathing", "Pressure", "Power", "Water and heat", "Building", "Machines", "Deep", "Submarines", "Logic", "Sea life", "Emergencies"]
const TAGS := ["b", "i", "u", "s", "code", "ul", "ol", "table", "cell", "color", "url", "bgcolor", "font_size", "center", "right", "indent"]
const Crank := preload("res://sim/devices/crank.gd")
const Battery := preload("res://sim/devices/battery.gd")
const Reactor := preload("res://sim/devices/reactor.gd")
const Electrolyzer := preload("res://sim/devices/electrolyzer.gd")
const Scrubber := preload("res://sim/devices/scrubber_lime.gd")
const Amine := preload("res://sim/devices/scrubber_amine.gd")
const ValveDev := preload("res://sim/devices/gas_valve.gd")
const Tank := preload("res://sim/devices/tank.gd")
const Bilge := preload("res://sim/devices/bilge_pump.gd")
const Desal := preload("res://sim/devices/desalinator.gd")
const Chiller := preload("res://sim/devices/chiller.gd")
const Door := preload("res://sim/devices/door_actuator.gd")
const Algae := preload("res://sim/devices/algae_tank.gd")
const Crafter := preload("res://sim/devices/crafter.gd")
const Miner := preload("res://sim/devices/auto_miner.gd")
const Ballast := preload("res://sim/devices/ballast.gd")
const Thruster := preload("res://sim/devices/thruster.gd")
const DockDev := preload("res://sim/devices/dock.gd")
const Keel := preload("res://sim/devices/sub_keel.gd")
const Drill := preload("res://sim/devices/drill_arm.gd")
const MADE_ELSEWHERE := ["program_words"]   ## the handbook window builds this one from LogicVM
const CONCEPTS := ["partial_pressure", "one_atm_vs_ambient", "moon_pools", "fd_first_room", "co2_first", "hydrogen", "narcosis", "oxygen_toxicity", "bends", "trimix",
	"heliox", "tides", "power_budget", "reading_networks", "em_not_working", "em_flooding", "airlocks", "logic_rules", "logic_chip_language", "sub_float"]

var _all := {}

func run() -> void:
	_load()
	T.check(_all.size() > 150, "handbook has %d articles" % _all.size())
	_shape()
	_coverage()
	_links()
	_markup()
	_voice()
	_numbers()
	_machines()
	_helm()
	_categories()

func _load() -> void:
	var files := Array(DirAccess.get_files_at(DIR))
	files.sort()
	for f: String in files:
		if not f.ends_with(".gd"): continue
		var s: Script = load(DIR + f)
		T.check(s != null and s.has_method("data"), "%s loads and has data()" % f)
		if s == null or not s.has_method("data"): continue
		var d: Dictionary = s.call("data")
		for id: String in d:
			T.check(not _all.has(id), "article id %s is not used twice (%s)" % [id, f])
			_all[id] = d[id]
			_all[id]["file"] = f

func _shape() -> void:
	for id: String in _all:
		var a: Dictionary = _all[id]
		for k in ["title", "cat", "body", "links", "order"]: T.check(a.has(k), "%s has %s" % [id, k])
		if not (a.has("title") and a.has("body") and a.has("links")): continue
		T.check(a.title is String and String(a.title).length() > 2, "%s title" % id)
		T.check(a.cat in CATS, "%s category %s is one of the twelve" % [id, a.cat])
		T.check(a.order is int, "%s order is an int" % id)
		T.check(a.links is Array and a.links.size() > 0, "%s has links" % id)
		T.check(String(a.body).length() > 80, "%s has a body" % id)
		if a.has("device"): T.check(Registry.devices.has(a.device), "%s names a real device" % id)

func _coverage() -> void:
	for dev: String in Registry.devices:
		var id := "dev_" + dev
		T.check(_all.has(id), "article for device %s" % dev)
		if _all.has(id): T.check(_all[id].get("device", "") == dev, "%s points at its device" % id)
	for p: String in Registry.panels: T.check(_all.has("panel_" + p), "article for panel %s" % p)
	for g: String in Defs.GAS_NAMES: T.check(_all.has("gas_" + g.to_lower()), "article for gas %s" % g)
	for c: String in CONCEPTS: T.check(_all.has(c), "concept article %s" % c)
	# the categories come in the order of the brief, because the hubs come first
	var seen: Array[String] = []
	for id: String in _all: if not _all[id].cat in seen: seen.append(_all[id].cat)
	T.check(seen == CATS, "categories appear in order: %s" % [seen])
	for c: String in CATS:
		var n := 0
		for id: String in _all: if _all[id].cat == c: n += 1
		T.check(n >= 3, "category %s has %d articles" % [c, n])

func _links() -> void:
	var rx := RegEx.create_from_string("\\[url=([^\\]]+)\\]")
	for id: String in _all:
		var a: Dictionary = _all[id]
		for l: String in a.links:
			T.check(_all.has(l) or l in MADE_ELSEWHERE, "%s links to %s" % [id, l])
			T.check(l != id, "%s does not link to itself" % id)
		for m in rx.search_all(a.body):
			var to := m.get_string(1)
			T.check(_all.has(to) or to in MADE_ELSEWHERE, "%s body links to %s" % [id, to])
	# every article can be reached from some other one
	var linked := {}
	for id: String in _all:
		for l: String in _all[id].links: linked[l] = true
		for m in rx.search_all(_all[id].body): linked[m.get_string(1)] = true
	for id: String in _all: T.check(linked.has(id) or id.begins_with("ch_"), "%s is linked from somewhere" % id)   # the chapter pages are the index

func _markup() -> void:
	var tag := RegEx.create_from_string("\\[(/?)([a-z_]+)(?:[= ][^\\]]*)?\\]")
	var any := RegEx.create_from_string("\\[(/?)([a-z_0-9]+)")
	for id: String in _all:
		var body: String = _all[id].body
		var stack: Array[String] = []
		var ok := true
		for m in any.search_all(body):
			var name := m.get_string(2)
			if name == "lb" or name == "rb": continue
			if not name in TAGS: T.check(false, "%s has an unknown tag [%s]" % [id, name]); ok = false
		for m in tag.search_all(body):
			var name := m.get_string(2)
			if not name in TAGS: continue
			if m.get_string(1) == "":
				stack.append(name)
			elif stack.is_empty() or stack[stack.size() - 1] != name:
				T.check(false, "%s closes [/%s] while [%s] is open" % [id, name, stack[stack.size() - 1] if not stack.is_empty() else "nothing"]); ok = false; break
			else: stack.pop_back()
		if ok: T.check(stack.is_empty(), "%s leaves %s open" % [id, stack])
		_tables(id, body)
		for k in RegEx.create_from_string("\\{key:([a-z_0-9]+)\\}").search_all(body):
			T.check(InputActions.LIST.has(k.get_string(1)), "%s names the key action %s" % [id, k.get_string(1)])
		T.check(body.count("{") == body.count("}"), "%s braces match" % id)

## [table=N] holds a whole number of rows of N cells.
func _tables(id: String, body: String) -> void:
	var rx := RegEx.create_from_string("\\[table=(\\d+)\\](.*?)\\[/table\\]")
	var cells := RegEx.create_from_string("\\[cell\\]")
	for m in rx.search_all(body.replace("\n", " ")):
		var cols := int(m.get_string(1)); var n := cells.search_all(m.get_string(2)).size()
		T.check(cols > 0 and n > 0 and n % cols == 0, "%s table of %d columns has %d cells" % [id, cols, n])
		T.check(cols <= 7, "%s table has %d columns, which is wide" % [id, cols])

func _voice() -> void:
	for id: String in _all:
		var a: Dictionary = _all[id]
		var body: String = a.body
		T.check(not body.contains("!") and not String(a.title).contains("!"), "%s has no exclamation mark" % id)
		T.check(not body.contains("TODO") and not body.contains("lorem"), "%s has no placeholder" % id)
		var first := body.strip_edges().get_slice("\n", 0).strip_edges()
		T.check(first.length() >= 20 and not first.begins_with("["), "%s opens with a plain useful line: '%s'" % [id, first.left(40)])
		T.check(body.length() < 7000, "%s is %d characters, which is long" % [id, body.length()])
		T.check(not body.contains("  \n") and not body.contains("\t"), "%s has no stray whitespace" % id)

func _numbers() -> void:
	# the sea
	T.near(Ocean.pressure(-30.0), 403.0, 1.0, "30 m is 403 kPa")
	T.near(Ocean.pressure(-100.0), 1107.0, 1.5, "100 m is 1107 kPa")
	T.near(Ocean.pressure(-600.0), 6134.0, 2.0, "600 m is 6134 kPa")
	T.near(Defs.k_to_c(Ocean.temperature(-100.0)), 13.3, 0.3, "100 m is 13 C")
	T.near(Defs.k_to_c(Ocean.temperature(-330.0)), 5.4, 0.3, "330 m is 5.4 C")
	# plates: depth at one atmosphere
	var depth := func(p: String) -> float: return float(Registry.panels[p].rating) / Defs.RHO_G
	T.near(depth.call("hull"), 55.0, 1.0, "steel hull is 55 m")
	T.near(depth.call("hull_ti"), 263.0, 1.5, "titanium hull is 263 m")
	T.near(depth.call("window"), 45.0, 1.0, "window is 45 m")
	T.near(depth.call("door"), 89.0, 1.0, "door is 89 m")
	T.near(depth.call("hull_syn"), 1000.0, 20.0, "composite hull is about 1000 m")
	# a room, a person, a cartridge
	var rest := Physiology.REST_O2
	T.near(rest * 60.0, 0.67, 0.01, "a resting person burns 0.67 mol of oxygen a minute")
	T.near(rest * Physiology.RQ * 60.0, 0.57, 0.01, "and makes 0.57 mol of CO2")
	var kpa_per_mol := Defs.R * 288.15 / (4.0 * Defs.CELL_VOL)
	T.near(0.5 / kpa_per_mol / (rest * Physiology.RQ * 60.0), 23.0, 1.0, "four cells go stale in 23 minutes")
	T.near(Suit.LIME_MOL / (rest * Physiology.RQ * 60.0) / 60.0, 2.6, 0.1, "a cartridge is 2.6 hours of one person")
	T.near(Physiology.met(0.5), 3.0, 0.01, "swimming is three times resting")
	T.near(Defs.ATM / Defs.RHO_G, 10.08, 0.05, "ten metres is about an atmosphere")
	T.near(Suit.HARD_DEPTH, 600.0, 0.1, "the hard suit goes to 600 m")
	T.near(float(Registry.items.bottle_small.litres) * float(Registry.items.bottle_small.max_kpa) / Defs.ATM, 2724.0, 5.0, "a 12 L cylinder holds 2700 L")
	T.near(float(Registry.devices.battery_small.capacity), 3.6e6, 1.0, "a small battery is 1 kWh")
	T.near(float(Registry.devices.battery_bank.capacity) / 3.6e6, 8.0, 0.01, "a bank is 8 kWh")
	T.near(float(Registry.devices.turbine_small.rated), 1600.0, 0.1, "a small turbine is 1600 W")
	T.near(Ocean.light(-38.1), 0.5, 0.01, "light halves in 38 m")
	# the table of mixes
	var mixes := [[45, 22, 24, 68, 8], [60, 17, 40, 54, 6], [90, 12, 58, 38, 4], [120, 9, 68, 29, 3], [150, 7, 74, 24, 2], [200, 6, 80, 18, 2], [250, 5, 84, 14, 2], [330, 4, 87, 11, 2]]
	var tri: String = _all.trimix.body
	for r: Array in mixes:
		var p := Ocean.pressure(-float(r[0]))
		var o2 := float(r[1]); var he := float(r[2]); var n2 := 100.0 - o2 - he
		T.check(tri.contains("Trimix %d/%d" % [r[1], r[2]]), "table has Trimix %d/%d" % [r[1], r[2]])
		T.check(p * o2 / 100.0 >= 105.0 and p * o2 / 100.0 <= 140.0, "%d m mix has %.0f kPa of oxygen" % [r[0], p * o2 / 100.0])
		T.check(p * n2 / 100.0 <= 310.0, "%d m mix has %.0f kPa of nitrogen" % [r[0], p * n2 / 100.0])
		if r[0] >= 150: T.check(n2 >= 7.0, "%d m mix keeps 7%% nitrogen" % r[0])
		T.near(float(r[3]) * 0.21 + float(r[4]), o2, 1.2, "%d m shares give the oxygen" % r[0])
		T.near(float(r[3]) * 0.79, n2, 1.5, "%d m shares give the nitrogen" % r[0])
		T.near(float(r[3]) + float(r[4]) + he, 100.0, 1.0, "%d m shares add to 100" % r[0])
	# the bottle station agrees with the table about the shallow limit
	var Filler := preload("res://sim/devices/bottle_filler.gd")
	var m := GasMix.at_pressure([0.17, 0.43, 0.0, 0.40, 0.0], 20000.0, 0.012)
	var lim: Dictionary = Filler.limits(m)
	T.near(float(lim.max_m), 72.0, 2.0, "Trimix 17/40 is good to 72 m")
	T.near(float(lim.clear_m), 64.0, 2.0, "and clear headed to 64 m")
	# narcosis and oxygen: air at depth
	var n2_at := func(kpa: float) -> float: return (kpa / 0.79 - Defs.ATM) / Defs.RHO_G
	T.near(n2_at.call(240.0), 20.0, 0.5, "air narcosis starts at 20 m")
	T.near(n2_at.call(470.0), 49.0, 0.5, "air is impaired at 49 m")
	var o2_at := func(kpa: float) -> float: return (kpa / 0.21 - Defs.ATM) / Defs.RHO_G
	T.near(o2_at.call(140.0), 56.0, 0.7, "air reaches 140 kPa of oxygen at 56 m")

func _categories() -> void:
	# the generated data sheets must not shadow written ones: no two articles for one device
	var seen := {}
	for id: String in _all:
		var d: String = _all[id].get("device", "")
		if d == "": continue
		T.check(not seen.has(d), "one article for device %s (%s and %s)" % [d, seen.get(d, ""), id])
		seen[d] = id

## Numbers that the machine articles quote, read from the machines themselves.
func _machines() -> void:
	# the titanium door and hatch have their own pages and are as strong as the titanium plate
	for p: String in ["door_ti", "hatch_ti"]:
		T.check(_all.has("panel_" + p) and _all["panel_" + p].get("panel", "") == p, "article panel_%s points at its panel" % p)
		T.near(float(Registry.panels[p].rating) / Defs.RHO_G, 263.0, 1.5, "%s holds 263 m" % p)
		T.check(String(_all["panel_" + p].body).contains("2650 kPa"), "panel_%s quotes its rating" % p)
		T.check(String(_all.hull_ratings.body).contains("panel_" + p), "hull ratings table lists %s" % p)
	T.check(Registry.panels.door_ti.rating == Registry.panels.hull_ti.rating and Registry.panels.hatch_ti.rating == Registry.panels.hull_ti.rating, "titanium door and hatch match the titanium hull")
	# the lander: depth, scrubber and battery clock that fd_lander describes
	var Starter := preload("res://main/starter_base.gd")
	var depth := -WorldGen.height(0.0, 0.0)
	T.near(depth, 24.0, 1.0, "the lander sits at about 24 m")
	var kpa := Ocean.pressure(-depth + 1.0 + Starter.CELLS[0].y * Defs.CELL)      # the room's floor, where the pool is: main/game.gd stands the base 1 m over the seabed
	T.near(kpa, 307.0, 2.0, "the lander's room is at about 307 kPa")
	var mix: Array = Starter.mix_for(kpa)
	T.near(float(mix[0]) * kpa, 35.0, 0.5, "35 kPa of it oxygen")
	T.near(float(mix[1]) * kpa, 180.0, 0.5, "180 nitrogen")
	T.check(float(mix[3]) > 0.27 and float(mix[3]) < 0.333, "a little under a third helium (%.2f)" % float(mix[3]))
	T.near(kpa * 0.21, 65.0, 1.0, "plain air there would hold 65 kPa of oxygen")
	T.near(float(Starter.LIME) * Suit.LIME_MOL / (Physiology.REST_O2 * Physiology.RQ * 60.0) / 60.0, 7.9, 0.3, "three cartridges are about eight hours of one person")
	T.check(String(_all.fd_lander.body).contains("24 m") and String(_all.fd_lander.body).contains("307 kPa"), "the lander article quotes its depth and pressure")
	# power
	T.near(Crank.WATTS, 250.0, 0.1, "crank is 250 W")
	T.near(Battery.CHARGE_EFFICIENCY, 0.95, 0.001, "battery loses 5%")
	T.near(float(Registry.devices.battery_bank.rate), 12000.0, 0.1, "bank gives 12 kW")
	T.near(float(Registry.devices.battery_small.rate), 3000.0, 0.1, "small battery gives 3 kW")
	T.near(Reactor.T_HOLD, 480.0, 0.1, "reactor coolant flows at 480 K")
	T.near(Reactor.T_ALARM, 620.0, 0.1, "reactor alarm at 620 K")
	T.near(Reactor.T_SCRAM, 680.0, 0.1, "reactor scram at 680 K")
	T.near(Reactor.T_DAMAGE, 850.0, 0.1, "reactor damaged at 850 K")
	T.near(Reactor.T_RESET, 560.0, 0.1, "reactor resets under 560 K")
	var boil := float(Registry.devices.reactor.rated) * (Reactor.HEAT_PER_WATT - 1.0) / Reactor.BOIL * 1000.0 * 60.0   # heat that is not power, carried off by boiling
	T.near(boil, 6.0, 0.5, "a reactor boils about 6 L a minute at full power")
	T.near(float(Registry.devices.reactor.rated) * Reactor.HEAT_PER_WATT * 3600.0 / Reactor.PELLET, 1.0, 0.15, "a pellet is an hour")
	# gas
	T.near(Electrolyzer.gas_factor(0.4) * Electrolyzer.O2_PER_S, 0.048, 0.001, "electrolyser at 40% makes 0.048 mol a second")
	T.near(Scrubber.CAPACITY, 90.0, 0.1, "a lime cartridge holds 90 mol")
	T.near(Amine.MOST * 60.0, 7.2, 0.1, "an amine scrubber moves 7 mol a minute")
	T.near(ValveDev.AREA * 10000.0, 40.0, 0.1, "a valve is a 40 cm2 hole")
	T.near(Line.TIERS.gas[0].cap, 6000.0, 0.1, "plain pipe bursts at 6000 kPa")
	T.near(Line.TIERS.gas[1].cap, 30000.0, 0.1, "high-pressure pipe is 30000 kPa")
	T.near(Line.TIERS.power[0].cap, 5000.0, 0.1, "cable carries 5 kW")
	T.near(Line.TIERS.power[1].cap, 50000.0, 0.1, "heavy cable carries 50 kW")
	T.near(Tank.RATED, 20000.0, 0.1, "tanks are rated to 200 bar")
	T.near(float(Registry.devices.snorkel_buoy.max_depth), 45.0, 0.1, "the buoy hose is 45 m")
	T.near(Bilge.RATE_LIFT, 600.0, 0.1, "bilge pump halves at 600 kPa")
	T.near(float(Registry.devices.bilge_pump.rate_m3s), 0.09, 0.001, "bilge pump moves 90 L a second")
	T.near(Desal.RATE * 60000.0, 3.6, 0.01, "desalinator makes 3.6 L a minute")
	T.near(Chiller.DEAD, 0.75, 0.001, "heat pump deadband is 0.75 K")
	T.near(Door.SAFE_DP, 6.0, 0.001, "door interlock accepts 6 kPa")
	T.near(Door.REACH, 4.0, 0.001, "door actuator reach is 4 m")
	T.near(Algae.TRAY, 8.0, 0.001, "algae tank holds 8 bars")
	T.near(Crafter.TRAY, 12.0, 0.001, "a station tray is 12 slots")
	T.near(Miner.PERIOD, 9.0, 0.001, "the miner makes a lump every nine seconds")
	# submarines
	T.near(Ballast.FLOOD_RATE, 0.4, 0.001, "ballast floods at 0.4 m3 a second")
	T.near(Ballast.BLOW_RATE, 0.45, 0.001, "ballast blows at 0.45 m3 a second")
	T.near(Ballast.HEAD, 30.0, 0.001, "blowing needs 30 kPa over the sea")
	T.near(rad_to_deg(SubBody.TURN), 24.0, 0.1, "a boat turns 24 degrees a second")
	T.near(rad_to_deg(SubBody.TILT_MAX), 20.0, 0.1, "tilt stops at 20 degrees")
	T.near(SubBody.HEAVE, 1.6, 0.001, "depth control climbs at 1.6 m a second")
	T.near(SubBody.BUMP, 1.1, 0.001, "contact is free under 1.1 m/s")
	T.near(SubBody.MAGNETS, 7.0, 0.001, "collars feel each other at 7 m")
	T.near(SubBody.MACHINE_KG, 600.0, 0.001, "machines weigh 600 kg a m3")
	T.near(float(Registry.devices.thruster.thrust) * Thruster.SCALE / 1000.0, 13.0, 0.01, "a thruster gives 13 kN")
	T.near(float(Registry.devices.thruster_large.thrust) * Thruster.SCALE / 1000.0, 70.0, 0.01, "a main drive gives 70 kN")
	T.near(Thruster.ASTERN, 0.8, 0.001, "astern is 80%")
	T.near(DockDev.GENTLE, 45.0, 0.001, "collars equalise by themselves within 45 kPa")
	T.near(DockDev.CHARGE, 6000.0, 0.1, "a moored boat charges at 6 kW")
	T.near(DockDev.MAX_WATTS, 40000.0, 0.1, "a collar passes 40 kW")
	T.near(DockDev.RATED, 10500.0, 0.1, "a shut collar holds 10500 kPa")
	T.near(Keel.SHORE_WATTS, 3000.0, 0.1, "the marker gives 3 kW")
	T.near(Keel.OWN_CHARGE, 0.7, 0.001, "the marker charges a boat to 70% by itself"); T.check(String(_all.dev_sub_keel.body).contains("70%"), "and the article says so")
	T.near(Keel.CLEAR, 1.9, 0.001, "the clamps hold the hull 1.9 m up")
	T.near(Drill.POWER, 4.0, 0.001, "the drill arm is four hand cutters")
	T.near(Drill.REACH, 2.6, 0.001, "the drill reaches 2.6 m")
	T.near(Drill.DIG, 6.0, 0.001, "the drill digs a lump in six seconds")
	var blows := func(sea: float) -> float: return (10000.0 - sea) * 2.0 / (sea * 2.5)
	T.near(blows.call(Ocean.pressure(-30.0)), 19.0, 0.5, "30 m: 19 blows")
	T.near(blows.call(Ocean.pressure(-100.0)), 6.4, 0.3, "100 m: 6 blows")
	T.near(blows.call(Ocean.pressure(-300.0)), 1.8, 0.1, "300 m: 1.8 blows")
	T.near(blows.call(Ocean.pressure(-600.0)), 0.5, 0.1, "600 m: 0.5 blows")
	# the body
	T.near(Physiology.REST_O2 * 60.0 * 0.8, 0.54, 0.01, "asleep a person burns 0.54 mol a minute")
	T.near(Suit.new().insulation(), 0.4, 0.001, "the plain suit keeps 40% of your heat")
	var cold := func(water_c: float) -> float:
		var t := 310.15; var m := 0.0
		while t > 306.15 and m < 120.0:
			var net := 0.39 * 0.8 - 0.0375 * (t - Defs.c_to_k(water_c)) * 0.6
			if net >= 0.0: return INF
			t += net / 60.0; m += 1.0 / 60.0
		return m if m < 120.0 else INF
	T.near(cold.call(16.0), 37.0, 1.5, "16 C water: 37 minutes to hypothermia")
	T.near(cold.call(10.0), 16.0, 1.0, "10 C water: 16 minutes")
	T.near(cold.call(3.0), 10.0, 1.0, "3 C water: 10 minutes")
	T.check(cold.call(20.0) == INF, "20 C water never gets there in the plain suit")

## The helm article names the keys that the helm really uses, and no others.
func _helm() -> void:
	var b: String = _all.dev_helm.body
	for k: String in ["interact", "move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "sprint", "primary", "secondary", "alt_interact"]:
		T.check(b.contains("{key:%s}" % k), "helm article names {key:%s}" % k)
	T.check(not b.contains("Sideways"), "the helm article does not promise sideways thrust")
	T.check(b.contains("does not steer"), "the helm article says the mouse does not steer")
	# the code agrees: the boat takes strafe as a turn, sprint as boost, the right button as the ping
	var hud := FileAccess.get_file_as_string("res://vehicles/helm_hud.gd")
	T.check(hud.contains('key_name("secondary")') and hud.contains('key_name("primary")') and hud.contains('key_name("alt_interact")') and hud.contains('key_name("interact")'), "the helm screen lists the same four keys")
	var body := FileAccess.get_file_as_string("res://vehicles/sub_body.gd")
	T.check(body.contains("var want := -stick.x * TURN"), "left and right steer the heading")
	T.check(body.contains('input.get("secondary", false): ping()') and body.contains('input.get("primary", false)') and body.contains('input.get("boost", false)'), "secondary pings, primary drills, sprint boosts")
	T.check(not FileAccess.get_file_as_string("res://sim/devices/helm.gd").contains("uses_look"), "the helm does not take the mouse")
