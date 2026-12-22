extends Node3D
## Putting machines together, as the diver sees it: ghost, frame, a part on its way in, half fitted, welding, finished, swap, taking apart.
## Usage: GD_TIMEOUT=170 tools/gd shot tests/shot_assembly.gd    SHOTS=turbine,fabricator,thruster,reactor,tool renders some of them.
var T
const OUT := "user://shots/assembly/"
const V := preload("res://build/structure_view.gd")
var g: Node
var p: Player
var b: Structure
var bl: Node

var _keep: Array = []                             ## [feet, point] in the sea: the diver stays put for the picture
func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		if not _keep.is_empty(): p.global_position = _keep[0]; p.velocity = Vector3.ZERO; look(_keep[1], _keep[2])
func shot(id: String, n := 2) -> void: await T.shot(OUT + id + ".png", n)
func want(k: String) -> bool: var only := OS.get_environment("SHOTS"); return only == "" or only.contains(k)
func look(to: Vector3, st: Structure = null) -> void:
	var d := ((st if st else b).to_world(to) - p.eye_pos()).normalized(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = asin(clampf(d.y, -1.0, 1.0))
func stand(at: Vector3, to: Vector3, st: Structure = null) -> void:
	p.teleport((st if st else b).to_world(at)); await frames(3); p.velocity = Vector3.ZERO; look(to, st)
func pockets(d: Dictionary) -> void:
	for i in p.inventory.slots.size(): p.inventory.slots[i] = {}
	for i: String in d: p.inventory.add(i, d[i])
	p.inventory.changed.emit(); p.select_slot(0); await frames(24)
func press(a: String, n: int) -> void: Input.action_press(a); await frames(n); Input.action_release(a)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT); Game.seed_ = 1337; Game.creative = false; Game.flags = {}; Game.difficulty = "relaxed"
	g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(90)
	p = Game.player; b = Sim.base; bl = Game.sys("builder"); Sim.time = 0.17 * Defs.DAY_LENGTH; Events.objective_changed.emit({})
	Game.env.set_quality("high")
	var lo := Vector3i(5, 1, 0)
	for x in 3: for z in 2:
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, z) + d
			if q.x < 0 or q.y != 0 or q.z < 0 or q.x >= 3 or q.z >= 2: b.set_panel(Structure.face_key(lo + Vector3i(x, 0, z), d), "hull")
	b.rebuild_compartments(); var c: Compartment = b.cell_comp.get(lo)
	if c: c.water = 0.0; c.mix = GasMix.air(b.compartments[0].pressure(), c.volume); c.temp = 293.0
	for x: float in [14.0, 18.5]:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.84, 0.64); l.omni_range = 7.0; l.light_energy = 1.7; l.shadow_enabled = true; add_child(l); l.global_position = b.to_world(Vector3(x, 4.7, 2.7))
	await frames(10)
	if want("fabricator"): await _room("fabricator", {"part_motor": 1, "part_gearbox": 1, "part_board": 1}, Vector3(14.0, 2.57, 0.75), 1.75)
	if want("reactor"): await _room("reactor", {"part_pump": 2, "part_board": 1, "part_gauges": 1}, Vector3(17.7, 2.57, 1.3), 2.5)
	if want("tool"): await _tool()
	if want("twelve"): await _twelve()
	if want("thruster"): await _boat()
	_keep = []
	if want("turbine"): await _sea()
	Input.action_release("primary"); T.check(true, "pictures"); g.queue_free(); Game.player = null; Game.ui = null; await frames(4)

func _sequence(id: String, d: Device, mid: Vector3, st: Structure = null) -> void:
	var n := (d.fit.size()); look(mid, st); await frames(26); await shot(id + "_1_frame", 4)
	Input.action_press("primary"); await frames(5); await shot(id + "_2_sliding", 0); Input.action_release("primary"); await frames(40)
	if n > 2: await press("primary", 3); await frames(40)
	await shot(id + "_3_half")
	for i in n:
		if Assembly.missing(d).is_empty(): break
		await press("primary", 3); await frames(40)
	await shot(id + "_4_full"); Input.action_press("primary"); await frames(70); await shot(id + "_5_welding", 1)
	for i in 200: if not d.finished(): await frames(1)
	Input.action_release("primary"); await frames(5); await shot(id + "_6_shut", 1); await frames(110); await shot(id + "_7_finished")
	T.check(d.finished(), "%s finished" % id)

func _room(id: String, parts: Dictionary, at: Vector3, back: float) -> void:
	var d := b.add_device(id, Transform3D(Basis.IDENTITY, at)); Assembly.begin(d); parts["welder"] = 1; await pockets(parts)
	var mid := at + Vector3(0, (d.def.size as Vector3).y * 0.52, 0); await stand(at + Vector3(0.35, 0.05, back), mid); await _sequence(id, d, mid)
	if id == "fabricator":
		await pockets({"part_motor_winch": 1}); look(mid); await frames(20); Input.action_press("primary"); await frames(45); await shot("fabricator_8_swap", 1); await frames(40); Input.action_release("primary")
		await pockets({"part_propeller_brass": 1}); await frames(20); await shot("hand_brass")
	b.remove_device(d.uid)

func _tool() -> void:
	var all := Assembly.full_cost("fabricator"); all["builder"] = 1; await pockets(all); var at := Vector3(14.0, 2.57, 0.9); await stand(at + Vector3(0.4, 0.05, 2.6), at); bl.select("device", "fabricator"); await frames(40); await shot("tool_1_ghost", 6)
	Input.action_press("primary"); await frames(34); await shot("tool_2_hold", 1); await frames(38); await shot("tool_3_rising", 1); await frames(24); await shot("tool_4_rising", 1); Input.action_release("primary"); await frames(90); await shot("tool_5_whole")
	bl.select("remove", ""); look(at + Vector3(0, 0.9, 0)); await frames(20); Input.action_press("primary"); await frames(26); await shot("tool_6_apart", 1); await frames(50); Input.action_release("primary"); await frames(5); await shot("tool_7_back", 1)

func _boat() -> void:
	var w := b.to_world(Vector3(8, 0, 14)); w.y = WorldGen.height(w.x, w.z) + 2.0; var sub := Sim.add_structure("sub", "Marigold", Transform3D(Basis(Vector3.UP, 0.4), w))
	for x in 2: for d in Structure.DIRS: if not (x + d.x in [0, 1] and d.x != 0): sub.set_panel(Structure.face_key(Vector3i(x, 0, 0), d), "hull")
	await frames(5); var key := Structure.face_key(Vector3i(1, 0, 0), Vector3i(0, 0, 1)); var xf := V.mount(key, 1); var d := sub.add_device("thruster", xf); Assembly.begin(d); p.suit.helmet = true
	await pockets({"part_motor": 1, "part_gearbox": 1, "part_propeller": 1, "welder": 1}); var mid := xf * Vector3(0, 0, 0.55); await stand(xf * Vector3(1.3, -0.6, 2.3), mid, sub); p.set_lamp(true); _keep = [p.global_position, mid, sub]; await _sequence("thruster", d, mid, sub); Sim.remove_structure(sub)

func _sea() -> void:
	var w := b.to_world(Vector3(4.0, 0, 12.0)); w.y = WorldGen.height(w.x, w.z); var at := b.to_local(w); var d := b.add_device("turbine_small", Transform3D(Basis(Vector3.UP, 0.3), at)); Assembly.begin(d); p.suit.helmet = true
	await pockets({"part_rotor": 1, "part_motor": 1, "welder": 1}); var mid := at + Vector3(0, 1.5, 0); await stand(at + Vector3(0.9, 0.5, 3.2), mid); p.set_lamp(true); _keep = [p.global_position, mid, b]; await _sequence("turbine", d, mid); _keep = []

## Every one of the twelve at eye height: the empty frame, everything in it, the finished machine with a part from a wreck inside.
const BETTER := {"motor": "part_motor_winch", "gearbox": "part_gearbox_trawler", "propeller": "part_propeller_brass", "rotor": "part_rotor_aircraft", "pump": "part_pump_dive", "cells": "part_cells_lander"}
func _twelve() -> void:
	var sub: Structure = null; p.suit.helmet = true
	for id: String in Assembly.SPECS:
		if OS.get_environment("ONLY") != "" and not OS.get_environment("ONLY").split(",").has(id): continue
		var def := Registry.device(id); var size: Vector3 = def.size; var st := b; var xf: Transform3D; var eye: Vector3; var mid: Vector3; _keep = []
		if def.mount == "seabed":
			var w := b.to_world(Vector3(4.0, 0, 14.0)); w.y = WorldGen.height(w.x, w.z); xf = Transform3D(Basis(Vector3.UP, 0.4), b.to_local(w)); mid = xf.origin + Vector3(0, size.y * 0.55, 0); eye = xf * Vector3(0.8, size.y * 0.3, size.y * 1.05)
		elif def.mount == "floor" and not def.get("sub_only", false): xf = Transform3D(Basis.IDENTITY, Vector3(17.0, 2.57, 1.2)); mid = xf.origin + Vector3(0, size.y * 0.5, 0); eye = xf.origin + Vector3(0.5, 0.05, size.z * 0.5 + 1.6)
		else:
			if sub == null:
				var w := b.to_world(Vector3(8, 0, 14)); w.y = WorldGen.height(w.x, w.z) + 2.0; sub = Sim.add_structure("sub", "Marigold", Transform3D(Basis(Vector3.UP, 0.4), w))
				for x in 2: for d in Structure.DIRS: if not (x + d.x in [0, 1] and d.x != 0): sub.set_panel(Structure.face_key(Vector3i(x, 0, 0), d), "hull")
				sub.rebuild_compartments(); for c in sub.compartments: c.water = 0.0; c.mix = GasMix.air(300.0, c.volume); c.temp = 293.0
				var l := OmniLight3D.new(); l.omni_range = 6.0; l.light_color = Color(1.0, 0.84, 0.64); l.light_energy = 1.5; add_child(l); l.global_position = sub.to_world(Vector3(2.5, 2.2, 1.6)); await frames(5)
			st = sub
			if def.mount == "floor": xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.7, 0.07, 1.25)); mid = xf.origin + Vector3(0, 0.65, 0); eye = Vector3(3.1, 0.1, 1.5)
			else: xf = V.mount(Structure.face_key(Vector3i(1, 0, 0), Vector3i(0, 0, 1)), 1); mid = xf * Vector3(0, 0, size.z * 0.5); eye = xf * Vector3(size.x * 0.8 + 0.8, -0.6, size.z + 1.2)
		var d := st.add_device(id, xf); Assembly.begin(d); await pockets({}); await stand(eye, mid, st); p.set_lamp(def.mount != "floor"); if def.mount != "floor": _keep = [p.global_position, mid, st]
		await frames(20); await shot("all_%s_1" % id); for t: String in Assembly.slots(id): Assembly.fit(d, Assembly.standard(t))
		await frames(6); await shot("all_%s_2" % id); Assembly.finish(d); for t: String in Assembly.slots(id): if BETTER.has(t): Assembly.swap(d, BETTER[t])
		await frames(90); await shot("all_%s_3" % id); _keep = []; p.set_lamp(false); st.remove_device(d.uid)
	if sub: p.teleport(b.to_world(Vector3(14, 2.6, 2))); await frames(5); Sim.remove_structure(sub)
