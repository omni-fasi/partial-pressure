extends Node
## Haldane: where it stands, what its rooms hold, the power puzzle from the well valve to the last breaker, the forward base in
## dormitory A, and that all of it survives a save. The town follows the world: every seed below gets its own layout, fitted to its
## own ground, and in every one the power can be brought back.
var T
const Plan := preload("res://world/sites/city/plan.gd")
const Starter := preload("res://main/starter_base.gd")
const SEEDS := [1337, 7, 4242, 90210, 31]
const Rooms := preload("res://world/sites/city/rooms.gd")

class FakeWorld extends Node3D:
	var sys := {}
class Diver extends Node3D:
	var inventory := Inventory.new(24, "Diver")

func run() -> void:
	_placement()
	for sd: int in SEEDS: await _another(sd)
	await _old_save()
	Game.seed_ = 1337; WorldGen.setup(1337); Game.difficulty = "standard"; Game.creative = false; Game.flags = {}; Game.known = {}
	var fw := FakeWorld.new(); add_child(fw); Game.world = fw
	await _town(fw)
	Game.world = null; fw.queue_free()
	await get_tree().process_frame

## Same spot every time for a seed, on the plain 220 to 300 m down, far from the lander, on ground level enough for plinths.
func _placement() -> void:
	var seen := {}
	for sd: int in SEEDS:
		Game.seed_ = sd; WorldGen.setup(sd)
		var a: Node3D = load("res://world/sites/city.gd").new(); a.setup()
		var t0 := Time.get_ticks_usec(); a.locate(); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var b: Node3D = load("res://world/sites/city.gd").new(); b.setup(); b.locate()
		T.check(a.pos == b.pos and a.yaw == b.yaw and a.ground_floor == b.ground_floor and a.plan.signature() == b.plan.signature(), "seed %d: the town lands on the same spot twice" % sd)
		var depth := -float(a.ground_floor)
		T.check(depth >= 220.0 and depth <= 300.0, "seed %d: ground floor %.0f m down (220..300)" % [sd, depth])
		T.check(Vector2(a.pos.x, a.pos.z).length() >= 250.0, "seed %d: %.0f m from the start" % [sd, Vector2(a.pos.x, a.pos.z).length()])
		var e: Vector2 = a.footprint(a.pos, a.yaw); _fits(a, sd)
		T.check(not seen.has(a.plan.signature()), "seed %d: no two worlds have the same town" % sd); seen[a.plan.signature()] = true
		var near_vent := INF
		for v: Vector3 in WorldGen.vents(): near_vent = minf(near_vent, Vector2(v.x - a.pos.x, v.z - a.pos.z).length())
		T.check(near_vent > 40.0, "seed %d: clear of the vents (%.0f m)" % [sd, near_vent])
		T.check(ms < 250.0, "seed %d: placing it is quick (%.0f ms)" % [sd, ms])
		var whale: Node3D = (load("res://world/sites/bones.gd") as GDScript).new(); whale.call("setup"); whale.call("locate"); var wp: Vector3 = whale.get("pos"); whale.free()
		print("  seed %d: whale fall lies %.0f m from the middle of the town" % [sd, Vector2(wp.x - a.pos.x, wp.z - a.pos.z).length()])
		print("  seed %-6d town at (%.0f, %.0f), %.0f m down, ground range %.1f m, yaw %.0f deg, %.0f ms" % [sd, a.pos.x, a.pos.z, depth, e.y - e.x, rad_to_deg(a.yaw), ms])
		a.free(); b.free()

## Nothing overlaps, every module clears the ground and stands within reach of its legs, the ways in are open.
func _fits(a: Node3D, sd: int) -> void:
	var p: Plan = a.plan; var cells := {}; var twice := 0
	for id: String in Plan.ORDER: for c: Vector3i in p.building_cells(id): twice += int(cells.has(c) or (c.z <= 0)); cells[c] = id
	T.check(twice == 0, "seed %d: no two modules share a cell" % sd)
	var ground := func(x: float, z: float) -> float: return a.gy(x, z)
	for id: String in Plan.ORDER:
		var e: Vector2 = Plan.span(ground, p.rect(id)); var y: float = p.origin(id).y
		T.check(y - e.y > 0.05, "seed %d: %s clears the ground (%.2f m)" % [sd, id, y - e.y]); T.check(y - e.x < 9.0, "seed %d: %s's legs reach the ground (%.1f m)" % [sd, id, y - e.x])
	for u: Dictionary in p.hulks:
		for id: String in Plan.ORDER: T.check(not p.rect(id).grow(1.0).has_point(u.at), "seed %d: the loose module %d lies clear of %s" % [sd, u.no, id])
	T.check(p.hulks.size() >= 2 and p.hulks.any(func(u: Dictionary) -> bool: return u.kind == "imploded"), "seed %d: loose modules lie round it (%d)" % [sd, p.hulks.size()])
	var land: RefCounted = a.seabed()
	for id: String in Plan.ORDER:
		var d: Array = p.door(id); var q: Vector3 = d[0] + d[1] * 0.8
		T.check(land.at(q.x, q.z) < q.y + 0.3, "seed %d: no silt across the way into %s" % [sd, id])
		var b: Array = p.b[id].breaker; var w := (Vector3(b[0]) + Vector3(0.5, 0.5, 0.5)) * 2.5 + Vector3(b[1]) * 2.2
		T.check(land.at(w.x, w.z) < p.origin(id).y + 0.7, "seed %d: the breaker of %s is not buried" % [sd, id])

## Another world's town as the game makes it: everything stands on something, and the power comes back.
func _another(sd: int) -> void:
	Game.seed_ = sd; WorldGen.setup(sd); Game.difficulty = "standard"; Game.creative = false; Game.flags = {}; Game.known = {}
	var fw := FakeWorld.new(); add_child(fw); Game.world = fw
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base)
	var man: Node = load("res://build/structure_manager.gd").new(); fw.add_child(man); man.start(true)
	var sites: Node = load("res://world/sites.gd").new(); fw.sys["sites"] = sites; fw.add_child(sites); sites.start(true)
	var city: Node3D = sites.site("city"); var s: Structure = city.structure
	T.check(s.panels.size() <= 700, "seed %d: at most 700 plates (%d)" % [sd, s.panels.size()])
	T.check(city._matches(s), "seed %d: a town of today is recognised as one" % sd)
	for bid: String in Plan.ORDER: T.check(city.breaker(bid) != null and city.ref_lamp(bid) != null, "seed %d: %s has its breaker and a lamp" % [sd, bid])
	for tid: String in city.plan.trapped: T.check(city.trapped(tid) != null and not city.trapped(tid).flooded(), "seed %d: %s holds gas" % [sd, tid])
	T.check(city.plans.size() == 3 and city.loot.size() >= 7 and city.scrap.size() == 3, "seed %d: drawings, stores and scrap are all there" % sd)
	for i in 4: await get_tree().physics_frame
	_grounded(city, sd); _reachable(city, sd)
	city.set_bore(true)
	for st: String in city.STAGES: city.fixed[st] = true
	for bid: String in Plan.ORDER: city.breaker(bid).throw_switch(true)
	_run(city, 40.0)
	for bid: String in Plan.ORDER: T.check(city.is_lit(bid) == city.plan.fed(bid), "seed %d: with the cable cut %s is %s" % [sd, bid, "lit" if city.plan.fed(bid) else "dark"])
	T.check(city.street_cable() != null and city.street_cable().broken, "seed %d: the main cable is cut" % sd)
	s.break_line(city.street_cable().uid, false); _run(city, 6.0)
	T.check(city.lit_count() == Plan.ORDER.size() and not (s.panels[city.lab_door()] as Panel3).locked, "seed %d: a welded cable lights all of it and frees the lab" % sd)
	Game.world = null; fw.queue_free(); await get_tree().process_frame

## Every loose solid thing and every growth touches the ground, the silt or a hull: nothing hangs in the water, nothing is swallowed.
func _grounded(city: Node3D, sd: int) -> void:
	var land: RefCounted = city.seabed(); var g: Transform3D = city._grid(); var bad := 0; var worst := ""
	var over := func(p: Vector3) -> bool:
		for id: String in Plan.ORDER: if city.plan.rect(id).grow(0.8).has_point(Vector2(p.x, p.z)): return true
		return city.plan.tube_rect().grow(0.8).has_point(Vector2(p.x, p.z)) or city.plan.basin().grow(2.5).has_point(Vector2(p.x, p.z))
	for name_: String in ["rubble", "growth", "whips"]:
		var mi: MultiMeshInstance3D = city.get_node_or_null(name_)
		T.check(mi != null, "seed %d: there is %s" % [sd, name_])
		if mi == null: continue
		for i in mi.multimesh.instance_count:
			var p: Vector3 = mi.multimesh.get_instance_transform(i).origin
			if over.call(p) or city.plan.hulks.any(func(u: Dictionary) -> bool: return (u.at as Vector2).distance_to(Vector2(p.x, p.z)) < 6.0): continue
			var d: float = p.y - land.at(p.x, p.z)
			if d < -0.4 or d > 0.7: bad += 1; worst = "%s at %s, %.1f m off" % [name_, p, d]
	T.check(bad == 0, "seed %d: %d loose things do not touch the ground (%s)" % [sd, bad, worst])
	var solid: Node3D = city.get_node("town_solid"); var box: AABB = (solid.get_child(0) as MeshInstance3D).mesh.get_aabb(); T.check(box.size.x < 125.0 and box.size.z < 110.0 and box.size.y < 45.0, "seed %d: the town keeps to its ground (%s)" % [sd, box])
	for n: Node3D in city.loot.values() + city.scrap.values() + city.plans.values():
		var p: Vector3 = g.affine_inverse() * n.position
		if city.plan.owner_of(Vector3i((p / 2.5).floor())) == "" and not city.plan.basin().grow(1.0).has_point(Vector2(p.x, p.z)): T.check(absf(p.y - land.at(p.x, p.z)) < 0.8, "seed %d: %s lies on the ground" % [sd, n.name])

## A diver can swim from the lane to everything he may use, past whatever fell over: a search through the water with his own width.
func _reachable(city: Node3D, sd: int) -> void:
	var space := city.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); var ball := SphereShape3D.new(); ball.radius = 0.36; q.shape = ball
	var plan: Plan = city.plan; const STEP := 0.3
	q.collision_mask = Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE
	for id: String in Plan.ORDER:
		if id == "lab": continue                                    # shut until its actuator has power
		var d: Array = plan.door(id); var zero: Vector3 = plan.origin(id)      # the grid runs through the middle of the floor hatch, a tight fit
		for tid: String in plan.trapped: if plan.trapped[tid]["in"] == id: zero = (Vector3(plan.trapped[tid].hatch) + Vector3(0.5, 0.0, 0.5)) * 2.5
		var start: Vector3 = ((d[0] + d[1] * 0.9 + Vector3.UP * 0.9 - zero) / STEP).round()
		var want := {}
		for e: Array in Rooms.spots(plan): if e[1] == id: want[e[0]] = plan.origin(id) + (e[3] as Vector3) + Vector3(0, 0.4, 0)
		var lo: Vector3 = plan.origin(id) - Vector3.ONE * 1.4; var hi: Vector3 = plan.origin(id) + Vector3(plan.b[id].size) * 2.5 + Vector3.ONE * 1.4
		var todo: Array[Vector3] = [start]; var been := {start: true}; var head := 0
		while head < todo.size() and head < 90000 and not want.is_empty():
			var at := todo[head]; head += 1; var here := zero + at * STEP
			for k: String in want.keys(): if here.distance_to(want[k]) < 1.5: want.erase(k)
			for v: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
				var n := at + v; var w := zero + n * STEP
				if been.has(n) or w.x < lo.x or w.y < lo.y or w.z < lo.z or w.x > hi.x or w.y > hi.y or w.z > hi.z: continue
				been[n] = true; q.transform = Transform3D(Basis.IDENTITY, city.grid_to_world(w))
				if space.intersect_shape(q, 1).is_empty(): todo.append(n)
		T.check(want.is_empty(), "seed %d: everything in %s can be reached (not %s)" % [sd, id, want.keys()])

## A save made when every world had the same town keeps that town.
func _old_save() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base)
	var fw := FakeWorld.new(); add_child(fw); Game.world = fw
	var a: Node3D = load("res://world/sites/city.gd").new(); a.setup(); a.locate(); a.plan = Plan.legacy(1337, Vector2.RIGHT, a.ground_floor); a.land = null; a.make_structure()
	var s: Structure = a.structure; s.set_panel(Structure.face_key(Vector3i(1, 0, 2), Vector3i(0, 0, 1)), "window"); a.breaker("power").label = "Breaker, street lights"; a.structure = null; a.free()
	var data := {"sim": Sim.to_data()}; Sim.from_data(data.sim)
	var sites: Node = load("res://world/sites.gd").new(); fw.sys["sites"] = sites; fw.add_child(sites); sites.start(false)
	var c: Node = sites.site("city")
	T.check(c.structure != null and c.plan.fixed_layout, "an older save keeps the town it was built with")
	for bid: String in Plan.ORDER: T.check(c.breaker(bid) != null and c.ref_lamp(bid) != null, "older save: %s still has its breaker and lamp" % bid)
	_old_ms = _median(c.structure)
	c.set_bore(true)
	for st: String in c.STAGES: c.fixed[st] = true
	for bid: String in Plan.ORDER: c.breaker(bid).throw_switch(true)
	c.structure.break_line(c.street_cable().uid, false); _run(c, 45.0)
	T.check(c.lit_count() == Plan.ORDER.size(), "older save: the power still comes back (%d)" % c.lit_count())
	Game.world = null; fw.queue_free(); await get_tree().process_frame

var _old_ms := 0.0
func _median(s: Structure) -> float:
	var times: Array[float] = []
	for i in 600:
		var t0 := Time.get_ticks_usec(); s.step(Defs.SIM_DT); times.append((Time.get_ticks_usec() - t0) / 1000.0); Sim.time += Defs.SIM_DT
	times.sort(); return times[300]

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
		var r: Compartment = city.room(city.plan.b[bid].lo)
		T.check(r != null and r.flooded(), "%s is flooded" % bid)
	T.check(city.room(Vector3i(3, 0, 0)) == null, "the tram tube is open to the sea through its fallen roof")
	for tid: String in city.plan.trapped:
		var r: Compartment = city.trapped(tid)
		T.check(r != null and not r.flooded(), "%s holds gas" % tid)
		if r == null: continue
		var bad := r.partial(Defs.Gas.O2) < 16.0 or r.partial(Defs.Gas.CO2) > 2.0
		T.check(bad, "%s air is not fit to breathe: O2 %.1f CO2 %.1f kPa" % [tid, r.partial(Defs.Gas.O2), r.partial(Defs.Gas.CO2)])
		var c := Structure.cell_center(city.plan.trapped[tid].lo)
		var m := Sim.sample(s.to_world(Vector3(c.x, c.y + Defs.CELL * 0.5 - 0.15, c.z)))
		T.check(m.comp == r and not m.wet, "%s: a head under its ceiling is in gas the HUD can read" % tid)
		var m2 := Sim.sample(s.to_world(Vector3(c.x, c.y - Defs.CELL * 0.5 + 0.2, c.z)))
		T.check(m2.wet, "%s: its floor is under water" % tid)
	var dorm: Compartment = city.base_room()
	var level0 := dorm.level()
	# the step cost and that nothing drifts on its own
	var times: Array[float] = []
	for attempt in 3:                                # a busy machine slows one run; the limit is about the code, so the best of three counts
		var run_: Array[float] = []
		for i in 600:
			var t0 := Time.get_ticks_usec(); s.step(Defs.SIM_DT); run_.append((Time.get_ticks_usec() - t0) / 1000.0)
			Sim.time += Defs.SIM_DT; Sim.stepped.emit(Defs.SIM_DT)
		run_.sort()
		if times.is_empty() or run_[300] < times[300]: times = run_
		if times[300] < maxf(_old_ms * 1.35, 0.9): break
	print("  Haldane step: median %.3f ms, p95 %.3f ms, %d plates, %d rooms, %d machines, %d lines" % [times[300], times[570], s.panels.size(), s.compartments.size(), s.devices.size(), s.lines.size()])
	print("  the fixed town of older saves: median %.3f ms" % _old_ms)
	T.check(times[300] < maxf(_old_ms * 1.35, 0.9), "a town step stays under 0.9 ms or 1.35 times the older fixed town (%.3f, older %.3f ms)" % [times[300], _old_ms])
	T.check(times[300] < 1.5, "a town step costs little (median %.3f ms)" % times[300])
	T.check(absf(dorm.level() - level0) < 0.25, "dormitory A's bubble holds still (%.2f -> %.2f m)" % [level0, dorm.level()])
	for tid: String in city.plan.trapped: T.check(not city.trapped(tid).flooded(), "%s still holds gas after a minute" % tid)
	T.check(city.room(city.plan.b.mess.lo).flooded() and city.room(city.plan.b.power.lo).flooded(), "flooded rooms stay flooded")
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
	T.check(city.is_lit("street"), "the outside lamps have power")
	for bid: String in Plan.ORDER: T.check(city.is_lit(bid) == city.plan.fed(bid), "with the cable cut, %s is %s" % [bid, "lit" if city.plan.fed(bid) else "dark"])
	s.break_line(city.street_cable().uid, false)
	_run(city, 6.0)
	T.check(city.lit_count() == Plan.ORDER.size(), "a welded cable lights every building (%d of %d)" % [city.lit_count(), Plan.ORDER.size()])
	city._show_power()
	await get_tree().create_timer(3.2).timeout                                  # the arcs stutter before they catch
	T.check(city._power[Plan.ORDER.find("mess")].w > 0.9 and city._power[Plan.ORDER.find("lab")].w > 0.9, "what is left of the windows glows")
	var glow: Array = city.plan.panes.filter(func(e: Dictionary) -> bool: return e.lit > 0.0 and not e.broken)
	T.check(glow.size() * 2 < city.plan.panes.size(), "and most of them stay black (%d of %d show light)" % [glow.size(), city.plan.panes.size()])
	T.check(city.said.has("all_lit") and is_equal_approx(city.lit_share(), 1.0), "lighting the last building is marked")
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
	s.repair_panel(Structure.face_key(city.plan.da_window[0], city.plan.da_window[1]), 1.0)
	var t := 0.0
	while t < 1500.0 and not city.base_claimed:
		_run(city, 5.0); t += 5.0
	var r: Compartment = city.base_room()
	print("  dormitory A after %.0f s: water %.2f m3, O2 %.1f N2 %.0f CO2 %.2f He %.0f kPa, total %.0f kPa" % [t, r.water, r.partial(Defs.Gas.O2), r.partial(Defs.Gas.N2), r.partial(Defs.Gas.CO2), r.partial(Defs.Gas.HE), r.pressure()])
	T.check(city.base_claimed and t < 1200.0, "dormitory A blown dry and breathable within 20 minutes (%.0f s)" % t)
	T.check(r.partial(Defs.Gas.O2) >= 16.0 and r.partial(Defs.Gas.O2) <= 60.0 and r.partial(Defs.Gas.N2) < 320.0, "its air keeps a diver")
	# take something, then save and load
	var mine: String = city.plan.signature()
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
	T.check(c2.plan.signature() == mine, "the same town after loading")
	var jam: Panel3 = c2.structure.panels[Structure.face_key(c2.plan.b.power.front[0], c2.plan.b.power.front[1])]
	T.check(jam.type == "frame", "the power house doorway is still an empty frame")
	_run(c2, 6.0)
	T.check(c2.lit_count() == Plan.ORDER.size() and c2.generator_on(), "the town comes back lit")
	_cheap(c2)
	diver.queue_free()

## The hull folded together for drawing: far fewer batches, every plate still answers to the cutter and the welder.
func _cheap(city: Node) -> void:
	var man: Node = load("res://build/structure_manager.gd").new(); add_child(man); man.start(false)
	var s: Structure = city.structure; var v := s.body as StructureView
	var before := {}; for b: Object in v._batches.values(): before[b] = true
	var plates := _pieces(v)
	city.live(0.5)
	var after := {}; for b: Object in v._batches.values(): after[b] = true
	T.check(after.size() < 130 and after.size() * 3 < before.size(), "the town's hull is folded together for drawing (%d batches, was %d)" % [after.size(), before.size()])
	T.check(_pieces(v) == plates and plates > 400, "with every piece of it still there (%d)" % plates)
	var k: Vector4i = Structure.face_key(city.plan.b.lab.lo + Vector3i(1, 0, 1), Vector3i.UP)
	s.remove_panel(k); v.flush()
	T.check(not v._slots.has(k), "a plate cut out of the folded hull disappears")
	s.set_panel(k, "hull"); v.flush()
	T.check(v._slots.has(k) and _pieces(v) == plates, "and one put back is drawn again")
	man.queue_free()
func _pieces(v: StructureView) -> int:
	var n := 0; var seen := {}
	for b: Object in v._batches.values(): if not seen.has(b): seen[b] = true; n += int(b.call("size"))
	return n

## Steps the sim for `secs` and gives the town its half-second calls.
func _run(city: Node, secs: float) -> void:
	var t := 0.0; var half := 0.0
	while t < secs:
		Sim.step(Defs.SIM_DT); t += Defs.SIM_DT; half += Defs.SIM_DT
		if half >= 0.5: half = 0.0; city.live(0.5)
