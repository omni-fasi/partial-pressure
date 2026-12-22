extends "res://tests/test_assembly_play.gd"
## All twelve machines, each the whole way with a real diver: frame, parts, weld, run, swap, take apart. By hand, whole, quick, with full
## pockets, over a save; what is in the pockets, in the machine and on the floor together never changes.
const TWELVE := ["electrolyzer", "smelter", "fabricator", "fabricator_mk2", "battery_bank", "reactor", "turbine_small", "turbine_large", "helm", "thruster", "thruster_large", "ballast_tank"]
const BETTER := {"motor": "part_motor_winch", "gearbox": "part_gearbox_trawler", "propeller": "part_propeller_brass", "rotor": "part_rotor_aircraft", "pump": "part_pump_dive", "cells": "part_cells_lander"}
const LineArt := preload("res://build/line_art.gd")
var boat: Structure

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Game.world = self; Sim.running = false; Game.creative = false; Game.flags = {}; Sim.reset(Vector3(0, -30, 0)); var knew: Dictionary = Game.known.duplicate(true)
	Engine.physics_ticks_per_second = 240; Engine.time_scale = 4.0; Engine.max_physics_steps_per_frame = 32
	man = load("res://build/structure_manager.gd").new(); sys["structures"] = man; add_child(man)
	p = Player.new(); add_child(p); Game.player = p; sys["player"] = p; b = load("res://build/builder.gd").new(); sys["builder"] = b; add_child(b)
	Events.toast.connect(_heard); p.start(true)
	for id: String in TWELVE: await _all_the_way(id)
	await fresh(); await _whole_all(); await fresh(); await _treasure(); await fresh(); await _queue(); await fresh(); await _yard()
	for a: String in InputActions.LIST: Input.action_release(a)
	Events.toast.disconnect(_heard); b.cancel(); Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0; Engine.max_physics_steps_per_frame = 8
	Game.known = knew; Game.player = null; Game.world = null; Game.flags = {}; Sim.reset(Vector3.ZERO)

## Everything there is: pockets, floor, machines.
func total() -> Dictionary:
	var out := all_items()
	for o in get_tree().get_nodes_in_group("item_drop"): if not o.is_queued_for_deletion(): out[o.item] = int(out.get(o.item, 0)) + int(o.count)
	for q: Structure in Sim.structures.values(): for d: Device in q.devices.values(): if Assembly.is_assembly(d.def_id): var r := Assembly.refund(d); for i: String in r: out[i] = int(out.get(i, 0)) + int(r[i])
	for q: Structure in Sim.structures.values(): for l: Line in q.lines.values(): var c := LineArt.cost(l.type, l.tier, l.length); for i: String in c: out[i] = int(out.get(i, 0)) + int(c[i])
	return out
func same(a: Dictionary, c: Dictionary) -> bool: return a.size() == c.size() and a.keys().all(func(i: String) -> bool: return int(a[i]) == int(c.get(i, 0)))
func hold_until(d: Device, ok: Callable, most := 900) -> int:
	hold("primary"); var n := 0
	while not ok.call(d) and n < most: await ticks(1); n += 1
	hold("primary", false); await ticks(4); return n
func learnt(id: String) -> void: var bp := Registry.blueprint_of(id); if bp != "": Game.known[bp] = {}
## [structure, spot of the machine, feet of the diver, point to look at]
func place(id: String) -> Array:
	var def := Registry.device(id); var size: Vector3 = def.size
	if def.mount == "seabed": var g := s.to_local(Vector3(14, WorldGen.height(14, 12), 12)); return [s, Transform3D(Basis.IDENTITY, g), g + Vector3(0, 1.0 if id == "turbine_small" else 2.6, 3.0), g + Vector3(0, 1.6 if id == "turbine_small" else 3.4, 0)]
	if not def.get("sub_only", false) and def.mount == "floor": return [s, Transform3D(Basis.IDENTITY, FRAME_AT), EYE + Vector3(0, 0, 0.8 if id == "reactor" else 0.0), MID]
	boat = Sim.add_structure("sub", "Test boat", Transform3D(Basis(Vector3.UP, 0.7), s.to_world(Vector3(-16, 7, -16)))); shell(boat, Vector3i(3, 1, 2)); await get_tree().process_frame; boat.body.flush(); await ticks(3)
	if def.mount == "floor": return [boat, Transform3D(Basis.IDENTITY, FRAME_AT), EYE, MID]
	var xf := V.mount(face(Vector3i(1, 0, 1), Vector3i(0, 0, 1)), 1); return [boat, xf, xf * Vector3(0.3, -0.9, size.z + 1.6), xf * Vector3(0, 0, size.z * 0.5)]

func _all_the_way(id: String) -> void:
	await fresh(); learnt(id); var at: Array = await place(id); var st: Structure = at[0]; var have := Assembly.frame_cost(id); var better := ""
	for t: String in Assembly.slots(id): have[Assembly.standard(t)] = int(have.get(Assembly.standard(t), 0)) + 1; if better == "": better = BETTER.get(t, "")
	have["welder"] = 1; have["builder"] = 1; if better != "": have[better] = 1
	# the good part waits in the hotbar where it is not the next to come to hand: it is swapped in later
	var spare := better; have.erase(better); await pockets(have); await stand(at[2], at[3], st); p.velocity = Vector3.ZERO
	var was := total(); b.select("device", id); await ticks(4); T.check(b.active, "%s is in the build tool" % id); b._tool.call("_stand", st, at[1], Assembly.frame_cost(id), [] as Array[String])
	var d: Device = st.devices.values().back(); T.check(not d.finished() and d.fit.all(func(x: String) -> bool: return x == "") and same(total(), was), "%s: a paid frame" % id); await ticks(30); look(at[3], st)
	T.check(_wired(st, d), "%s: a cable goes to the frame" % id); was = total(); d.structure.rebuild_nets(); for i in 3: Sim.step(0.1)
	T.check(not d.active and d.powered == 0.0 and d.status.begins_with("Needs "), "%s: which does nothing: %s" % [id, d.status])
	# half of it, then a save and a load of the machine itself
	await hold_until(d, func(x: Device) -> bool: return Assembly.missing(x).size() < x.fit.size(), 300); T.check(Assembly.missing(d).size() < d.fit.size(), "%s: the first part goes in: %s" % [id, p.focus]); T.check(same(total(), was), "%s: nothing lost with one in" % id)
	var x := bytes_to_var(var_to_bytes(d.to_data())) as Dictionary; var fit := d.fit.duplicate(); d.from_data(x); T.check(d.fit == fit and not d.finished(), "%s: saved and loaded half built" % id); await ticks(40)
	var n: int = await hold_until(d, func(q: Device) -> bool: return q.finished()); T.check(d.finished(), "%s: finished with the button down, %.1f s: %s %s" % [id, n / 60.0, d.fit, p.focus]); T.check(same(total(), was), "%s: nothing lost or won: %s / %s" % [id, was, total()])
	if not d.finished(): return
	for i in 20: Sim.step(0.1)
	T.check(d.status != "" or d.active or d.powered > 0.5, "%s: it is alive: %s" % [id, d.status]); T.check(not d.status.begins_with("Needs") and not d.status.begins_with("Weld"), "%s: and no frame any more: %s" % [id, d.status])
	if spare != "":
		p.inventory.add(spare, 1); was[spare] = 1; p.hands.bring(spare); await ticks(40); look(at[3], st); await ticks(6)
		await hold_until(d, func(q: Device) -> bool: return q.fit.has(spare), 200); T.check(d.fit.has(spare) and d.finished(), "%s: %s swapped in: %s %s" % [id, spare, d.fit, p.focus]); T.check(same(total(), was), "%s: the old part is there: %s" % [id, total()])
	# apart, with pockets that hold nothing more
	b.select("remove", ""); for i in 32: if p.inventory.slots[i].is_empty(): p.inventory.slots[i] = {"id": "ration", "count": 1}
	was = total(); await ticks(30); look(at[3], st); await ticks(6); hold("primary"); await ticks(65); hold("primary", false); await ticks(5)
	T.check(not st.devices.has(d.uid), "%s: taken apart: %s" % [id, b.hint]); T.check(same(total(), was), "%s: all of it on the floor or in the pockets: %s / %s" % [id, was, total()])
	for o in get_tree().get_nodes_in_group("item_drop"): o.queue_free()
	if boat: p.teleport(s.to_world(EYE)); await ticks(5); Sim.remove_structure(boat); boat = null; await ticks(3)

func _wired(st: Structure, d: Device) -> bool:
	for i in d.ports().size():
		if d.port_type(i) != Defs.NET_POWER: continue
		var bat := st.add_device("battery_small", Transform3D(Basis.IDENTITY, Vector3(0.6, 0.07, 4.2))); bat.state.charge = 1.0e6
		return st.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": d.uid, "port": i}, PackedVector3Array([st.port_local(bat, 0), st.port_local(d, i)])) != null
	return false

## Built whole: the same material as by hand, a moment later finished; with Quick building at once. (Creative is in test_assembly_play.)
func _whole_all() -> void:
	for id: String in TWELVE: for quick: bool in [false, true]:
		Settings.put("game/quick_build", quick); var cost := Assembly.full_cost(id); cost["builder"] = 1; await pockets(cost); var free := 0
		var w: Dictionary = b.whole(id); T.check(same(w.pay, Assembly.full_cost(id)), "%s whole costs frame and parts" % id); var pay := w.pay as Dictionary; b.pay(pay)
		var d: Device = b.stand(s, id, Transform3D(Basis.IDENTITY, FRAME_AT), w.parts); T.check(d.finished() == quick, "%s: %s" % [id, "at once" if quick else "in a moment"])
		if not quick: await ticks(90)
		T.check(d.finished() and d.fit == Assembly.standard_fit(id) and same(all_items(), {"builder": 1}), "%s whole: finished and paid: %s" % [id, all_items()]); s.remove_device(d.uid); free += 1; await ticks(1)
	Settings.put("game/quick_build", false)

## A part from a wreck is never used up behind the player's back.
func _treasure() -> void:
	var l := s.add_device("locker", V.mount(face(Vector3i(0, 0, 1), Vector3i(-1, 0, 0)), 1)); l.inventory().add("part_motor_winch", 1); var cost := Assembly.full_cost("fabricator"); cost["builder"] = 1; cost["part_gearbox_trawler"] = 1
	await pockets(cost); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3)); await pick("fabricator"); T.check(str(b.hint.lines).contains("stays out of it"), "says that it stays: %s" % [b.hint.lines]); hold("primary"); await ticks(60); hold("primary", false); await ticks(100)
	var d: Device = s.devices.values().back(); T.check(d.def_id == "fabricator" and d.fit == Assembly.standard_fit("fabricator") and l.inventory().count("part_motor_winch") == 1 and p.inventory.count("part_gearbox_trawler") == 1, "neither from the locker nor from the pockets: %s" % [d.fit])

## What a fabricator was paid for and has not made yet comes back with it.
func _queue() -> void:
	var d := frame("fabricator"); Assembly.finish(d); var need: Dictionary = Registry.recipes.part_motor["in"]; await pockets({"builder": 1, "steel_plate": 10, "copper_wire": 40, "mechanical_parts": 10}); var was := total(); d.call("start", "part_motor", p.inventory, 3)
	T.check(p.inventory.count("copper_wire") == 40 - 3 * int(need.copper_wire), "three motors paid"); await stand(EYE, MID); b.select("remove", ""); await ticks(40); hold("primary"); await ticks(60); hold("primary", false); await ticks(4)
	T.check(s.devices.is_empty() and same(total(), was) and p.inventory.count("copper_wire") == 40 + int(Assembly.frame_cost("fabricator").get("copper_wire", 0)), "the wire is back: %s" % [all_items()])

## Beside a hull in the clamps, and aboard it, the build tool counts the lockers the yard counts.
func _yard() -> void:
	var l := s.add_device("locker", Transform3D(Basis.IDENTITY, Vector3(1, 0.07, 1))); l.inventory().add("glass", 7); var keel := s.add_device("sub_keel", Transform3D(Basis.IDENTITY, Vector3(40, 0, 0)))
	var m: Node3D = load("res://vehicles/sub_manager.gd").new(); sys["subs"] = m; add_child(m); m.set_physics_process(false); m.start(true)
	var q := Sim.add_structure("sub", "New", Transform3D(Basis.IDENTITY, s.to_world(Vector3(40, 3, 0)))); shell(q, Vector3i(2, 1, 1)); await ticks(2); var body := SubBody.of(q); T.check(body != null, "a boat body")
	if body: body.clamped = true; body.keel = keel.uid; keel.state.sub = q.uid
	T.check(Stores.count(null, Stores.near(q.to_world(Vector3(1, 1, 5))), "glass") == 7, "beside the hull"); T.check(Stores.count(null, Stores.near(q.to_world(Vector3(1, 1, 1))), "glass") == 7, "inside it")
	if body: body.clamped = false; T.check(Stores.count(null, Stores.near(q.to_world(Vector3(1, 1, 1))), "glass") == 0, "not once it is loose")
	Sim.remove_structure(q); m.queue_free(); sys.erase("subs"); await ticks(3)
