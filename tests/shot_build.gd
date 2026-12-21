extends Node3D
## Pictures of a six-cell base from inside and outside. PPSHOT=name,name renders only those.
var T
var sys := {}
var cam: Camera3D
var s: Structure
var out := "/tmp/claude-1000/s/906258323848/scratchpad/build/"
const V := preload("res://build/structure_view.gd")

func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func dev(id: String, key: Vector4i, side: int, u := 0.0, v := 0.0, turns := 0) -> Device: return s.add_device(id, V.mount(key, side, u, v, turns))
func lamp(at: Vector3, col := Color(1.0, 0.86, 0.66), e := 1.5, r := 6.0, sh := true) -> void:
	var l := OmniLight3D.new(); l.position = s.to_world(at); l.light_color = col; l.light_energy = e; l.omni_range = r; l.shadow_enabled = sh; l.light_size = 0.1; l.shadow_bias = 0.05; add_child(l)
func look(from: Vector3, to: Vector3, fov := 78.0) -> void:
	cam.position = s.to_world(from); cam.look_at(s.to_world(to)); cam.fov = fov
func link(type: String, a: Device, ap: int, b: Device, bp: int, tier := 0) -> void:
	var r := preload("res://build/line_router.gd").new()
	var pts := r.route(s, s.port_local(a, ap), s.port_dir(a, ap), s.port_local(b, bp), s.port_dir(b, bp), 0.04)
	s.add_line(type, tier, {"dev": a.uid, "port": ap}, {"dev": b.uid, "port": bp}, pts)

func run() -> void:
	Game.world = self; WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; s.xform.origin.y += 1.4
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 600; add_child(cam); cam.make_current()
	for e in [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"]]:
		if ResourceLoader.exists(e[1]): var n: Node = load(e[1]).new(); sys[e[0]] = n; if e[0] == "env": Game.env = n
		if sys.has(e[0]): add_child(sys[e[0]])
	var man: Node = load("res://build/structure_manager.gd").new(); sys["structures"] = man; add_child(man)
	var size := Vector3i(3, 1, 2)
	for x in size.x: for z in size.z:
		var c := Vector3i(x, 0, z)
		for d in Structure.DIRS:
			var q := c + d
			if q.x < 0 or q.y != 0 or q.z < 0 or q.x >= size.x or q.z >= size.z: s.set_panel(face(c, d), "hull")
	s.set_panel(face(Vector3i(0, 0, 0), Vector3i(0, -1, 0)), "moonpool")
	s.set_panel(face(Vector3i(1, 0, 1), Vector3i(0, 0, 1)), "window")
	s.set_panel(face(Vector3i(2, 0, 1), Vector3i(1, 0, 0)), "window")
	s.set_panel(face(Vector3i(2, 0, 0), Vector3i(1, 0, 0)), "window_ti")
	s.set_panel(face(Vector3i(1, 0, 0), Vector3i(1, 0, 0)), "door"); s.set_panel(face(Vector3i(1, 0, 1), Vector3i(1, 0, 0)), "hull")
	s.set_panel(face(Vector3i(2, 0, 0), Vector3i(0, 0, -1)), "hull_ti"); s.set_panel(face(Vector3i(1, 0, 0), Vector3i(0, 0, -1)), "hull_syn")
	s.set_panel(face(Vector3i(2, 0, 1), Vector3i(0, 1, 0)), "hatch")
	s.set_panel(face(Vector3i(0, 0, 0), Vector3i(-1, 0, 0)), "door")
	s.rebuild_compartments()
	for c in s.compartments: c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(s.xform.origin.y), c.volume); c.temp = 293.0
	var e1 := dev("electrolyzer", face(Vector3i(1, 0, 0), Vector3i(0, -1, 0)), 1, 0.0, 0.62)
	var tank := dev("tank_gas", face(Vector3i(0, 0, 1), Vector3i(0, -1, 0)), 1, -0.6, -0.55, 2)
	var bat := dev("battery_small", face(Vector3i(2, 0, 0), Vector3i(0, -1, 0)), 1, 0.4, 0.75)
	var scr := dev("scrubber_lime", face(Vector3i(0, 0, 1), Vector3i(-1, 0, 0)), 1, 0.0, 0.1)
	var pump := dev("gas_pump", face(Vector3i(0, 0, 0), Vector3i(0, 0, -1)), 1, 0.2, 0.3)
	var tur := s.add_device("turbine_small", Transform3D(Basis(Vector3.UP, 0.5), s.to_local(Vector3(11.0, WorldGen.height(11.0, -4.0), -4.0))))
	link("gas", e1, 1, tank, 0); link("power", bat, 0, e1, 0); link("power", bat, 0, scr, 0); link("gas", pump, 1, tank, 0); link("power", tur, 0, bat, 0)
	s.rebuild_nets(); man.flush() if man.has_method("flush") else man.start(true)
	if sys.has("env") and sys.env.has_method("start"): sys.env.start(true)
	if sys.has("terrain") and sys.terrain.has_method("start"): sys.terrain.start(true)
	for p in [Vector3(1.25, 2.2, 1.6), Vector3(3.9, 2.2, 3.6), Vector3(6.25, 2.2, 1.8)]: lamp(p)
	var only := OS.get_environment("PPSHOT").split(",", false)
	var shots := {
		"in_a": [Vector3(3.3, 1.65, 4.5), Vector3(0.9, 1.0, 0.3)], "in_b": [Vector3(1.6, 1.65, 4.7), Vector3(4.6, 1.1, 0.6)], "doorclose": [Vector3(3.4, 1.55, 1.3), Vector3(5.0, 1.15, 1.2)], "in_c": [Vector3(5.5, 1.65, 0.6), Vector3(7.0, 1.2, 4.4)],
		"window": [Vector3(3.6, 1.6, 3.2), Vector3(3.9, 1.35, 5.2)], "pool": [Vector3(2.5, 1.7, 2.6), Vector3(0.9, 0.0, 0.8)], "ceil": [Vector3(1.0, 1.2, 4.4), Vector3(3.6, 2.4, 2.6)],
		"out_a": [Vector3(12.5, 3.6, 9.5), Vector3(3.4, 0.9, 2.2)], "out_b": [Vector3(-3.2, 1.0, -4.2), Vector3(2.4, 0.9, 1.4)], "hatch_top": [Vector3(5.6, 4.6, 5.6), Vector3(6.3, 2.5, 3.6)], "hatch_in": [Vector3(5.4, 1.3, 2.9), Vector3(6.4, 2.5, 3.9)], "under": [Vector3(-2.2, -1.3, 6.2), Vector3(3.0, 0.1, 1.4)],
	}
	for i in 60: await get_tree().physics_frame
	if "water" in only: look(Vector3(4.3, 1.65, 0.8), Vector3(1.2, 0.7, 4.6)); await T.shot(out + "dry.png", 160)      # let the faceplate dry
	for id in shots:
		if only.size() > 0 and not id in only: continue
		look(shots[id][0], shots[id][1]); await T.shot(out + id + ".png", 20)
	if only.is_empty() or "ghosts" in only: await _ghosts()
	if only.is_empty() or "water" in only:
		var c := s.comp_at_local(Vector3(1, 1, 4)); c.water = c.volume * 0.3; s.damage_panel(face(Vector3i(1, 0, 1), Vector3i(0, 0, 1)), 0.55); s.damage_panel(face(Vector3i(0, 0, 1), Vector3i(0, 0, 1)), 0.6)
		look(Vector3(4.3, 1.65, 0.8), Vector3(1.2, 0.7, 4.6)); await T.shot(out + "water.png", 40)
		look(Vector3(4.3, 0.45, 0.8), Vector3(1.2, 0.9, 4.6)); await T.shot(out + "water_under.png", 20)
	if only.is_empty() or "torn" in only:
		s.damage_panel(face(Vector3i(0, 0, 1), Vector3i(0, 0, 1)), 2.0); s.set_open(face(Vector3i(1, 0, 0), Vector3i(1, 0, 0)), true); s.set_open(face(Vector3i(2, 0, 1), Vector3i(0, 1, 0)), true)
		look(Vector3(3.2, 1.7, 0.8), Vector3(0.9, 1.0, 5.0)); await T.shot(out + "torn.png", 90)
		look(Vector3(3.1, 1.6, 1.1), Vector3(6.4, 1.1, 1.6)); await T.shot(out + "door.png", 20)
	print("  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " vram MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6)
	Game.world = null

## The build tool at work: what it looks like while aiming, dragging and connecting.
func _ghosts() -> void:
	var b: Node = load("res://build/builder.gd").new(); add_child(b); b.set_physics_process(false); Game.creative = true
	var act := func(from: Vector3, to: Vector3, input := {}, fov := 78.0) -> void:
		look(from, to, fov); b.aim_override = [cam.global_position, -cam.global_basis.z]
		for i in 3: b.step(0.05, input); await get_tree().physics_frame
	var pick := func(kind: String, id: String, tier := 0) -> void: b.select(kind, id, tier); b.set_physics_process(false); b.step(0.05, {})
	b.aim_override = [Vector3(0, 300, 0), Vector3.UP]
	pick.call("panel", "hull"); await act.call(Vector3(9.8, 1.9, 7.5), Vector3(8.7, 0.1, 3.4)); print("  ", b.hint); await T.shot(out + "g_plate.png", 30)
	await act.call(Vector3(9.8, 1.9, 7.5), Vector3(8.7, 0.1, 3.4), {"primary": true, "just": true}); await act.call(Vector3(9.8, 2.6, 8.5), Vector3(14.7, 0.1, 3.4), {"primary": true}); print("  ", b.hint); await T.shot(out + "g_row.png", 4)
	b.step(0.05, {"back": true}); b.step(0.05, {}); b.step(0.05, {"alt": true})
	var gy := func(x: float, z: float) -> float: var w := s.to_world(Vector3(x, 0, z)); return s.to_local(Vector3(w.x, WorldGen.height(w.x, w.z), w.z)).y
	await act.call(Vector3(6.5, 2.8, 10.5), Vector3(4.2, gy.call(4.2, 8.0), 8.0)); await act.call(Vector3(6.5, 2.8, 10.5), Vector3(4.2, gy.call(4.2, 8.0), 8.0), {"primary": true, "just": true})
	b.step(0.05, {"rotate": true, "primary": true}); await act.call(Vector3(14.5, 7.0, 19.0), Vector3(9.4, gy.call(9.4, 10.6), 10.6), {"primary": true}); print("  ", b.hint); await T.shot(out + "g_room.png", 4)
	b.step(0.05, {"back": true})
	pick.call("device", "scrubber_lime"); await act.call(Vector3(3.6, 1.65, 3.2), Vector3(4.95, 1.3, 4.1)); print("  ", b.hint); await T.shot(out + "g_device.png", 170)
	pick.call("device", "battery_small"); await act.call(Vector3(3.9, 1.65, 4.4), Vector3(3.6, 0.1, 0.7)); print("  ", b.hint); await T.shot(out + "g_device_bad.png", 12)
	var scr: Device; var bat: Device
	for d: Device in s.devices.values(): if d.def_id == "scrubber_lime": scr = d
	for d: Device in s.devices.values(): if d.def_id == "electrolyzer": bat = d
	s.add_device("battery_small", V.mount(face(Vector3i(1, 0, 1), Vector3i(0, -1, 0)), 1, -0.9, -0.5, 1)); await get_tree().process_frame
	pick.call("line", "power"); var pp := s.port_local(scr, 0); await act.call(Vector3(4.6, 1.75, 4.4), pp); b._tool._scan = 0.0; await act.call(Vector3(4.6, 1.75, 4.4), pp); print("  ", b.hint, " marks ", b._tool._marks.multimesh.instance_count, " ", b._tool._marks.multimesh.get_instance_transform(0).origin, " ", b._tool._marks.multimesh.get_instance_color(0)); await T.shot(out + "g_port.png", 4)
	await act.call(Vector3(3.0, 1.7, 3.6), pp, {"primary": true, "just": true}); b.step(0.05, {})
	for i in 30: await act.call(Vector3(4.6, 1.75, 4.4), Vector3(2.4, 0.0, 1.6))
	print("  ", b.hint); await T.shot(out + "g_line.png", 4)
	pick.call("remove", ""); await act.call(Vector3(3.6, 1.65, 3.2), Vector3(3.8, 1.3, 5.0)); print("  ", b.hint); await T.shot(out + "g_remove.png", 12)
	b.cancel(); Game.creative = false; b.queue_free()
