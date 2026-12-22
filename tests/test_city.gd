extends Node
## Haldane: where it stands, what its rooms hold, the power puzzle from the well valve to the last breaker, the forward base in
## dormitory A, and that all of it survives a save.
var T
const Plan := preload("res://world/sites/city/plan.gd")
const Starter := preload("res://main/starter_base.gd")

class FakeWorld extends Node3D:
	var sys := {}
class Diver extends Node3D:
	var inventory := Inventory.new(24, "Diver")

func run() -> void:
	_placement()
	Game.seed_ = 1337; WorldGen.setup(1337); Game.difficulty = "standard"; Game.creative = false; Game.flags = {}; Game.known = {}
	var fw := FakeWorld.new(); add_child(fw); Game.world = fw
	await _town(fw)
	Game.world = null; fw.queue_free()
	await get_tree().process_frame

## Same spot every time for a seed, on the plain 220 to 300 m down, far from the lander, on ground level enough for plinths.
func _placement() -> void:
	for sd: int in [1337, 7, 90210, 4242]:
		WorldGen.setup(sd)
		var a: Node3D = load("res://world/sites/city.gd").new(); a.setup()
		var t0 := Time.get_ticks_usec(); a.locate(); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var b: Node3D = load("res://world/sites/city.gd").new(); b.setup(); b.locate()
		T.check(a.pos == b.pos and a.yaw == b.yaw and a.ground_floor == b.ground_floor, "seed %d: the town lands on the same spot twice" % sd)
		var depth := -float(a.ground_floor)
		T.check(depth >= 220.0 and depth <= 300.0, "seed %d: ground floor %.0f m down (220..300)" % [sd, depth])
		T.check(Vector2(a.pos.x, a.pos.z).length() >= 250.0, "seed %d: %.0f m from the start" % [sd, Vector2(a.pos.x, a.pos.z).length()])
		var e: Vector2 = a.footprint(a.pos, a.yaw)
		T.check(a.ground_floor >= e.y + 0.3, "seed %d: every floor clears the ground" % sd)
		T.check(e.y - e.x < 6.0, "seed %d: ground under the buildings varies %.1f m (plinths take up to 6)" % [sd, e.y - e.x])
		var near_vent := INF
		for v: Vector3 in WorldGen.vents(): near_vent = minf(near_vent, Vector2(v.x - a.pos.x, v.z - a.pos.z).length())
		T.check(near_vent > 40.0, "seed %d: clear of the vents (%.0f m)" % [sd, near_vent])
		T.check(ms < 250.0, "seed %d: placing it is quick (%.0f ms)" % [sd, ms])
		print("  seed %-6d town at (%.0f, %.0f), %.0f m down, ground range %.1f m, yaw %.0f deg, %.0f ms" % [sd, a.pos.x, a.pos.z, depth, e.y - e.x, rad_to_deg(a.yaw), ms])
		a.free(); b.free()

func _town(fw: FakeWorld) -> void:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base)
	var sites: Node = load("res://world/sites.gd").new(); fw.sys["sites"] = sites; fw.add_child(sites)
	sites.start(true)
	var city: Node = sites.site("city")
	T.check(city != null and city.structure != null and city.structure.name == "Haldane", "Haldane is a real structure")
	if city == null or city.structure == null: return
	var s: Structure = city.structure
	T.check(sites.owns(s), "the town is a site, not the player's base")
	T.check(s.panels.size() <= 700, "at most 700 plates (%d)" % s.panels.size())
	var e: Dictionary = {}
	for x: Dictionary in sites.list(): if x.id == "city": e = x
	T.check(e.get("kind", "") == "town" and e.get("name", "") == "Large metal echo" and not e.get("heard", true), "on the map as an unknown echo")
	sites.hear("city")
	for x: Dictionary in sites.list(): if x.id == "city": e = x
	T.check(e.get("heard", false) and e.get("name", "") == "Haldane", "heard of: the map gives its name")
	# the rooms
	for bid: String in ["mess", "workshop", "power", "lab", "dock"]:
		var r: Compartment = city.room(Plan.B[bid].lo)
		T.check(r != null and r.flooded(), "%s is flooded" % bid)
	T.check(city.room(Vector3i(3, 0, 0)) == null, "the tram tube is open to the sea through its fallen roof")
	for tid: String in Plan.TRAPPED:
		var r: Compartment = city.trapped(tid)
		T.check(r != null and not r.flooded(), "%s holds gas" % tid)
		if r == null: continue
		var bad := r.partial(Defs.Gas.O2) < 16.0 or r.partial(Defs.Gas.CO2) > 2.0
		T.check(bad, "%s air is not fit to breathe: O2 %.1f CO2 %.1f kPa" % [tid, r.partial(Defs.Gas.O2), r.partial(Defs.Gas.CO2)])
		var c := Structure.cell_center(Plan.TRAPPED[tid].lo)
		var m := Sim.sample(s.to_world(Vector3(c.x, Defs.CELL * 2.0 - 0.15, c.z)))
		T.check(m.comp == r and not m.wet, "%s: a head under its ceiling is in gas the HUD can read" % tid)
		var m2 := Sim.sample(s.to_world(Vector3(c.x, Defs.CELL + 0.2, c.z)))
		T.check(m2.wet, "%s: its floor is under water" % tid)
	var dorm: Compartment = city.base_room()
	var level0 := dorm.level()
	# the step cost and that nothing drifts on its own
	var times: Array[float] = []
	for i in 600:
		var t0 := Time.get_ticks_usec(); s.step(Defs.SIM_DT); times.append((Time.get_ticks_usec() - t0) / 1000.0)
		Sim.time += Defs.SIM_DT; Sim.stepped.emit(Defs.SIM_DT)
	times.sort()
	print("  Haldane step: median %.3f ms, p95 %.3f ms, %d plates, %d rooms, %d machines, %d lines" % [times[300], times[570], s.panels.size(), s.compartments.size(), s.devices.size(), s.lines.size()])
	T.check(times[300] < 1.5, "a town step costs little (median %.3f ms)" % times[300])
	T.check(absf(dorm.level() - level0) < 0.25, "dormitory A's bubble holds still (%.2f -> %.2f m)" % [level0, dorm.level()])
	for tid: String in Plan.TRAPPED: T.check(not city.trapped(tid).flooded(), "%s still holds gas after a minute" % tid)
	T.check(city.room(Plan.B.mess.lo).flooded() and city.room(Plan.B.power.lo).flooded(), "flooded rooms stay flooded")
	# dark to begin with
	T.check(city.lit_count() == 0 and not city.generator_on(), "the town starts dark")
	T.check((s.panels[city.lab_door()] as Panel3).locked and (s.panels[city.lab_door()] as Panel3).get_meta("lock_reason", "") != "", "the lab is shut and says why")
	T.check(city.street_cable() != null and city.street_cable().broken, "the street cable is cut")
	# the power puzzle: well valve, three repairs, breakers, the cable
	var diver := Diver.new(); add_child(diver)
	T.check(not city.mend(diver), "nothing to mend with empty hands")
	city.bore_valve.interact(diver, "interact")
	T.check(city.bore_open, "the well valve opens")
	diver.inventory.add("mechanical_parts", 4); diver.inventory.add("electronics", 2); diver.inventory.add("copper_wire", 6)
	var info: Dictionary = city.turbine.interact_info(diver)
	T.check((info.actions as Array).size() == 1, "the turbine set offers a repair")
	for i in 3: city.turbine.interact(diver, "interact")
	T.check(city.repaired() and diver.inventory.count("copper_wire") == 0 and diver.inventory.count("mechanical_parts") == 0, "three repairs take the parts")
	_run(city, 40.0)
	T.check(city.generator_on() and city.out_w > 6000.0, "the turbine set runs (%.0f W)" % city.out_w)
	T.check(city.is_lit("power"), "the power house lights come on first")
	T.check(not city.is_lit("mess"), "the mess stays dark with its breaker open")
	for bid: String in Plan.ORDER: city.breaker(bid).throw_switch(true)
	_run(city, 6.0)
	T.check(city.is_lit("workshop") and city.is_lit("dock") and city.is_lit("street"), "east of the cut: the workshop, the dock and the street light up")
	T.check(not city.is_lit("mess") and not city.is_lit("admin"), "west of the cut stays dark")
	s.break_line(city.street_cable().uid, false)
	_run(city, 6.0)
	T.check(city.lit_count() == Plan.ORDER.size(), "a welded cable lights every building (%d of %d)" % [city.lit_count(), Plan.ORDER.size()])
	city._show_power()
	T.check(city._glow["mess"].visible and city._glow["lab"].visible, "the windows glow")
	_run(city, 6.0)
	var lab: Panel3 = s.panels[city.lab_door()]
	T.check(not lab.locked and lab.open, "the lab's actuator lets go and opens its door")
	var b: Device = city.bank()
	print("  plant battery %.0f%%, turbine %.0f W" % [float(b.state.charge) / b.battery_capacity() * 100.0, city.out_w])
	# drawings
	city.plans["bp_rov"].interact(diver, "interact")
	T.check(Game.knows("bp_rov") or Game.known.has("bp_rov"), "the workshop drawings teach the remote vehicle")
	T.check(city.plans["bp_rov"].taken, "and the chest is empty after")
	# dormitory A: the vents lose gas through the torn window, then blow the room dry once it is welded
	_run(city, 30.0)
	var vent: Device = city.dev("room_vent")
	T.check(vent != null and vent.status.contains("escaping"), "with the window torn the vent says the gas is escaping (%s)" % (vent.status if vent else "none"))
	s.repair_panel(Structure.face_key(Plan.DA_WINDOW[0], Plan.DA_WINDOW[1]), 1.0)
	var t := 0.0
	while t < 1500.0 and not city.base_claimed:
		_run(city, 5.0); t += 5.0
	var r: Compartment = city.base_room()
	print("  dormitory A after %.0f s: water %.2f m3, O2 %.1f N2 %.0f CO2 %.2f He %.0f kPa, total %.0f kPa" % [t, r.water, r.partial(Defs.Gas.O2), r.partial(Defs.Gas.N2), r.partial(Defs.Gas.CO2), r.partial(Defs.Gas.HE), r.pressure()])
	T.check(city.base_claimed and t < 1200.0, "dormitory A blown dry and breathable within 20 minutes (%.0f s)" % t)
	T.check(r.partial(Defs.Gas.O2) >= 16.0 and r.partial(Defs.Gas.O2) <= 60.0 and r.partial(Defs.Gas.N2) < 320.0, "its air keeps a diver")
	# take something, then save and load
	var drawer: Node = city.loot["city_mess_drawer"]
	drawer.inv.remove("data_tape", 1)
	var data := {"sim": Sim.to_data()}; Events.game_saving.emit(data)
	T.check(data.has("sites"), "sites save their state")
	fw.sys.erase("sites"); sites.queue_free(); await get_tree().process_frame
	Sim.from_data(data.sim)
	var again: Node = load("res://world/sites.gd").new(); fw.sys["sites"] = again; fw.add_child(again)
	again.start(false); Events.game_loading.emit(data)
	var c2: Node = again.site("city")
	T.check(c2.structure != null and c2.structure.name == "Haldane" and Sim.structures.size() == 4, "Haldane adopted after loading, not duplicated")
	T.check(c2.bore_open and c2.repaired(), "valve and repairs remembered")
	T.check(c2.plans["bp_rov"].taken and not c2.plans["bp_reactor"].taken, "drawings taken stay taken")
	T.check(c2.loot["city_mess_drawer"].inv.count("data_tape") == 0, "a searched drawer stays searched")
	T.check(c2.base_claimed, "the base is remembered")
	var br_on := 0
	for bid: String in Plan.ORDER: if c2.breaker(bid) and c2.breaker(bid).on: br_on += 1
	T.check(br_on == Plan.ORDER.size(), "breakers stay closed (%d)" % br_on)
	T.check(c2.street_cable() != null and not c2.street_cable().broken, "the welded cable stays welded")
	var jam: Panel3 = c2.structure.panels[Structure.face_key(Plan.B.power.front[0], Plan.B.power.front[1])]
	T.check(jam.type == "frame", "the power house doorway is still an empty frame")
	_run(c2, 6.0)
	T.check(c2.lit_count() == Plan.ORDER.size() and c2.generator_on(), "the town comes back lit")
	diver.queue_free()

## Steps the sim for `secs` and gives the town its half-second calls.
func _run(city: Node, secs: float) -> void:
	var t := 0.0; var half := 0.0
	while t < secs:
		Sim.step(Defs.SIM_DT); t += Defs.SIM_DT; half += Defs.SIM_DT
		if half >= 0.5: half = 0.0; city.live(0.5)
