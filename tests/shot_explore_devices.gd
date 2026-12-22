extends Node
## The exploration machines in the real game: the dock and the mast on the seabed beside the lander, the chamber in a room and from the
## inside, the ROV out on its tether, and its own picture of the dark with its lamps on.
## Usage: tools/gd shot tests/shot_explore_devices.gd   (SHOTS=dock|mast|chamber|rov|lost to pick)
const Mini := preload("res://tests/shot_gear.gd")
const OUT := "user://shots/explore_devices/%s.png"
var T
var p: Player
var o: Vector3                             ## seabed beside the lander where the machines stand
var bank: Device
var room_at := Vector3i(5, 1, 0)

func frames(n: int) -> void: for i in n: await get_tree().physics_frame
func face(to: Vector3) -> void: var d := to - p.eye_pos(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
func night() -> void: Sim.time = floorf(Sim.time / Defs.DAY_LENGTH + 1.0) * Defs.DAY_LENGTH + 0.67 * Defs.DAY_LENGTH
func noon() -> void: Sim.time = floorf(Sim.time / Defs.DAY_LENGTH + 1.0) * Defs.DAY_LENGTH + 0.17 * Defs.DAY_LENGTH
func side_cam(from: Vector3, at: Vector3, fov := 60.0) -> Camera3D: var cam := Camera3D.new(); add_child(cam); cam.fov = fov; cam.cull_mask &= ~Hands.LAYER; cam.global_position = from; cam.look_at(at); cam.make_current(); return cam
func hold(a: String, n: int) -> void: Input.action_press(a); await frames(n); Input.action_release(a)
func put(id: String, at: Vector3, yaw := 0.0) -> Device: return Sim.base.add_device(id, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Sim.base.to_local(at)))
func wire(a: Device, b: Device, type := "power") -> void:
	var s := Sim.base; var pa := -1; var pb := -1
	for i in a.ports().size(): if pa < 0 and a.port_type(i) == type: pa = i
	for i in b.ports().size(): if pb < 0 and b.port_type(i) == type: pb = i
	var from := s.port_local(a, pa); var to := s.port_local(b, pb); var pts := PackedVector3Array([from, to])
	if from.distance_to(to) > 6.0: for i in 10: var q := s.to_world(from.lerp(to, (i + 1) / 11.0)); q.y = WorldGen.height(q.x, q.z) + 0.05; pts.insert(i + 1, s.to_local(q))
	s.add_line(type, 1, {"dev": a.uid, "port": pa}, {"dev": b.uid, "port": pb}, pts)

func run() -> void:
	Game.seed_ = 1337; var g := Mini.MiniGame.new(); g.want = (Mini.MiniGame.NEEDS + ["subs"]) if OS.get_environment("SYS") == "" else Array(OS.get_environment("SYS").split(",")); add_child(g); await frames(120)
	p = Game.player; p.suit.helmet = true; var only := OS.get_environment("SHOTS"); var want := func(s: String) -> bool: return only == "" or only.contains(s)
	var s := Sim.base; o = s.to_world(Vector3(4.5, 0, 13.0)); o.y = WorldGen.height(o.x, o.z)
	for x in 2:                                              # a room for the bank and the chamber
		for d in Structure.DIRS:
			var c := room_at + Vector3i(x, 0, 0)
			if (x == 0 and d == Vector3i.RIGHT) or (x == 1 and d == Vector3i.LEFT): continue
			s.set_panel(Structure.face_key(c, d), "window" if d == Vector3i.BACK and x == 0 else "hull")
	Sim.step(0.001); var r: Compartment = s.cell_comp[room_at]; r.water = 0.0; r.temp = 294.0; r.mix = GasMix.at_pressure([35.0, 180.0], Ocean.pressure(s.to_world(Vector3(0, 3, 0)).y), r.volume, 294.0)
	var origin := s.to_world(Vector3(room_at) * Defs.CELL) + Vector3(0, 0.06, 0)
	bank = put("battery_bank", origin + Vector3(5.2, 0, 0.7)); bank.state.charge = 2.0e7
	if want.call("dock") or want.call("rov") or want.call("lost"): await _dock(want)
	if want.call("mast"): await _mast()
	if want.call("chamber"): await _chamber(origin)
	g.queue_free(); Game.player = null; if Game.has_node("Recorder"): Game.get_node("Recorder").queue_free()

func _dock(want: Callable) -> void:
	noon(); var at := o + Vector3(-3.0, 0.02, 0); at.y = WorldGen.height(at.x, at.z) + 0.05; var d := put("rov_dock", at); d.state.charge = 360000.0; wire(bank, d)
	p.teleport(at + Vector3(0.6, 0.6, 2.6)); await frames(120)
	if want.call("dock"):
		var cam := side_cam(at + Vector3(2.4, 1.7, 3.3), at + Vector3(0, 0.95, 0), 50.0); p.visible = false; await frames(30); await T.shot(OUT % "dock_day", 4)
		cam.global_position = at + Vector3(-2.2, 1.9, 2.0); cam.look_at(at + Vector3(-0.3, 0.9, 0)); await T.shot(OUT % "dock_cradle", 4); cam.queue_free(); p.visible = true; p.camera.make_current()
		face(at + Vector3(0.62, 1.2, 0)); await frames(20); await T.shot(OUT % "dock_prompt", 4)
	if not (want.call("rov") or want.call("lost")): return
	night(); await frames(60); d.on_use(p, "interact"); await frames(30); var v: Node3D = d.node
	T.check(v != null, "the vehicle is out")
	await hold("jump", 40); await hold("move_forward", 420); v.steer({"look": Vector2(0.5, 0.12)}, 0.0); await frames(60); await T.shot(OUT % "rov_view_night", 4)
	var front := v.camera.global_position - v.camera.global_basis.z * 1.25 as Vector3; front.y = maxf(front.y - 0.1, WorldGen.height(front.x, front.z) + 0.15)
	var it := ItemDrop.spawn("data_tape", 1, front); it.freeze = true; for i in 3: var q := front + Vector3(-1.2 + i * 1.3, 0, -1.8 - i * 0.5); q.y = WorldGen.height(q.x, q.z) + 0.1; ItemDrop.spawn(["salvage", "glass", "battery_cell"][i], 2, q)
	await frames(30); await T.shot(OUT % "rov_claw", 4); await hold("primary", 60); await frames(10); await T.shot(OUT % "rov_caught", 2)
	var cam2 := side_cam(v.global_position + v.global_basis * Vector3(1.3, 0.55, -1.7), v.global_position + Vector3(0, 0, 0), 55.0); v._hud.visible = false; await frames(20); await T.shot(OUT % "rov_outside_night", 4)
	noon(); await frames(60); await T.shot(OUT % "rov_outside_day", 4)
	cam2.global_position = v.global_position + v.global_basis * Vector3(2.2, 1.2, -2.0); cam2.look_at(v.global_position + v.global_basis * Vector3(0, -0.2, 3.0)); await T.shot(OUT % "rov_tether", 4)
	if want.call("lost"):
		night(); v._part(); await frames(200); p.teleport(v.global_position + Vector3(1.0, 0.4, 2.2)); cam2.queue_free(); p.camera.make_current(); await frames(60); face(v.global_position); await frames(10); await T.shot(OUT % "rov_lost", 2)
	elif is_instance_valid(cam2): cam2.queue_free(); p.end_control(); await frames(10)

func _mast() -> void:
	noon(); var at := o + Vector3(6.0, 0, 4.0); at.y = WorldGen.height(at.x, at.z); var m := put("sonar_mast", at); wire(bank, m)
	p.teleport(at + Vector3(0.0, 0.5, 2.6)); await frames(120); face(at + Vector3(0, 1.5, 0.4)); await frames(20); await T.shot(OUT % "mast_console", 4)
	var cam := side_cam(at + Vector3(6.0, 1.6, 8.5), at + Vector3(-1.5, 3.4, 0), 60.0); p.visible = false; await frames(30); await T.shot(OUT % "mast_day", 4)
	cam.global_position = at + Vector3(1.4, 5.4, 2.4); cam.look_at(at + Vector3(0, 6.2, 0)); await T.shot(OUT % "mast_head", 4)
	night(); cam.global_position = at + Vector3(5.0, 1.4, 6.5); cam.look_at(at + Vector3(-0.5, 3.6, 0)); await frames(60)
	var lamp: OmniLight3D = null
	for l: OmniLight3D in get_tree().root.find_children("*", "OmniLight3D", true, false): if l.get_parent().get("scope") is DevScope and l.omni_range == 9.0: lamp = l
	T.check(lamp != null, "the mast has a beacon")
	for i in 400: await get_tree().process_frame; if lamp and lamp.light_energy > 0.5: break
	await T.shot(OUT % "mast_night", 1); cam.queue_free(); p.visible = true; p.camera.make_current()

func _chamber(origin: Vector3) -> void:
	noon(); var at := origin + Vector3(2.3, 0, 0.95); var c := put("recompression_chamber", at); var tank := put("tank_gas", origin + Vector3(0.6, 0, 0.6)); wire(bank, c); wire(tank, c, "gas")
	var lamp := Sim.base.add_device("light_ceiling", Transform3D(Basis.IDENTITY, Sim.base.to_local(origin + Vector3(3.0, 2.86, 1.6)))); if lamp: wire(bank, lamp)
	await frames(30); var n: Net = c.supply_net(); n.mix = GasMix.at_pressure([0.21, 0.79], 2500.0, n.volume, 294.0)
	p.teleport(origin + Vector3(2.4, 0.05, 2.35)); await frames(90); p.physio.saturate(560.0, 0.79); p.physio.tissues[2] = {"n2": 330.0, "he": 0.0}; p.physio.bends = 0.35
	face(at + Vector3(0, 1.0, 0)); await frames(20); await T.shot(OUT % "chamber_front", 4)
	var cam := side_cam(origin + Vector3(4.7, 1.8, 2.25), at + Vector3(0.1, 0.8, 0), 68.0); p.visible = false; await frames(10); await T.shot(OUT % "chamber_side", 4); cam.queue_free(); p.visible = true; p.camera.make_current()
	c.on_use(p, "interact"); T.check(c.patient == p, "lies down: %s" % c.status); await frames(200); await T.shot(OUT % "chamber_inside", 4)
	p.rotation.y -= 0.9; p._pitch = -0.1; await hold("primary", 60); await frames(4); await T.shot(OUT % "chamber_dozed", 4)
	p.end_control(); await frames(10)
