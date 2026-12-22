extends Node3D
## A store room: labelled lockers, a labelled cargo rack, a full parts rack and the air monitor's lamp row (docs/ROUND4.md 4D and 4E).
const V := preload("res://build/structure_view.gd")
const DIR := "user://shots/base4/"
var T

func run() -> void:
	Game.world = self; WorldGen.setup(1337); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 2.4, 0)); var s := Sim.base
	var cam := Camera3D.new(); cam.near = 0.04; cam.far = 400; add_child(cam); cam.make_current()
	var env: Node = load("res://world/sea_env.gd").new(); var ground: Node = load("res://world/terrain.gd").new(); var man: Node = load("res://build/structure_manager.gd").new()
	Game.env = env; add_child(ground); add_child(env); add_child(man)
	for x in 3:
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, 0) + d
			if q.x < 0 or q.x > 2 or q.y != 0 or q.z != 0: s.set_panel(Structure.face_key(Vector3i(x, 0, 0), d), "hull")
	s.rebuild_compartments()
	var room: Compartment = s.cell_comp[Vector3i.ZERO]; room.water = 0.0; var kpa := Ocean.pressure(s.xform.origin.y); room.temp = 293.0
	room.mix = GasMix.at_pressure([35.0 / kpa, 180.0 / kpa, 0.0, 1.0 - 215.0 / kpa, 0.0], kpa, room.volume, 293.0)
	var north := Vector3i(0, 0, -1)
	var at := func(id: String, x: int, dir: Vector3i, u: float, v: float, turns := 0) -> Device: return s.add_device(id, V.mount(Structure.face_key(Vector3i(x, 0, 0), dir), -(dir.x + dir.y + dir.z), u, v, turns))
	var words := ["Metal", "Electrics", "Food"]
	for i in 3: var l: Device = at.call("locker", 0, Vector3i.DOWN, -0.72 + 0.85 * i, 0.85); l.settings.keep = words[i]; l.inventory().add("steel_plate", 3)
	var rack: Device = at.call("parts_rack", 1, north, 0.55, 0.2)
	var hung := ["part_motor", "part_gearbox", "part_propeller", "part_pump_dive", "part_board", "part_cells_lander"]
	for i in 6: rack.inventory().add(hung[i], 3 if i == 0 else 1)
	var mon: Device = at.call("wall_monitor", 2, north, -0.45, 0.25)
	var bat: Device = at.call("battery_small", 2, Vector3i.DOWN, -0.45, -0.9); bat.state.charge = 0.05e6
	var sc: Device = at.call("scrubber_lime", 2, north, 0.65, 0.0); sc.state.loaded = true; sc.state.used = 70.0
	for d in [mon, sc]: s.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": d.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(d, 0)]))
	var cargo: Device = at.call("locker_large", 2, Vector3i.DOWN, 0.2, -0.75, 2); cargo.settings.keep = "Spare"; cargo.inventory().add("glass", 900)
	s.rebuild_nets()
	for n: Node in [man, env, ground]: if n.has_method("start"): n.start(true)
	for p in [Vector3(1.25, 2.2, 1.6), Vector3(3.8, 2.2, 1.6), Vector3(6.2, 2.2, 1.6)]:
		var l := OmniLight3D.new(); l.position = s.to_world(p); l.light_color = Color(1.0, 0.86, 0.66); l.light_energy = 1.1; l.omni_range = 5.0; add_child(l)
	for i in 40: await get_tree().physics_frame
	Sim.running = true
	for i in 10: Sim.step(0.1)
	Sim.running = false; Sim.set_physics_process(false); Forecast.clear()
	var board := Forecast.base(s); print(board)
	T.check(not board.is_empty(), "the monitor has something to show")
	for i in 30: await get_tree().process_frame
	var shots := {"lockers": [Vector3(1.3, 1.5, 2.3), Vector3(1.25, 1.0, 0.0)], "parts_rack": [Vector3(3.95, 1.55, 1.75), Vector3(3.8, 1.4, 0.0)],
		"monitor": [Vector3(5.8, 1.55, 0.95), Vector3(5.8, 1.5, 0.0)], "cargo": [Vector3(5.7, 1.7, 0.3), Vector3(6.45, 1.2, 2.4)], "room": [Vector3(7.0, 1.8, 2.2), Vector3(1.5, 0.9, 0.4)]}
	for id: String in shots: cam.position = s.to_world(shots[id][0]); cam.look_at(s.to_world(shots[id][1])); cam.fov = 70.0; await T.shot(DIR + id + ".png", 16)
