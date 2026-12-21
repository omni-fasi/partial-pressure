extends Node3D
## Pictures of the two yard boats: outside, inside, at the helm, moored to a base, and in the drydock. SHOTS=a,b renders only those.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/sub/"
const Plans := preload("res://vehicles/templates.gd")
var p: Player
var g: Node
var cam: Camera3D
var only := OS.get_environment("SHOTS").split(",", false)

func want(id: String) -> bool: return only.is_empty() or only.has(id)
func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func shot(id: String, settle := 10) -> void: await T.shot(OUT + id + ".png", settle)
## Exterior pictures show the boat alone: no HUD, no kelp in front of the lens.
func staged(on: bool) -> void:
	if Game.ui and "visible" in Game.ui: Game.ui.visible = not on
	if g.sys.has("flora") and "visible" in g.sys.flora: g.sys.flora.visible = false        # kelp does not know about hulls yet
func outside(s: Structure, from: Vector3, to: Vector3, fov := 62.0) -> void:
	staged(true); cam.make_current(); cam.fov = fov; cam.global_position = s.to_world(from); cam.look_at(s.to_world(to))
func boat(id: String, at: Vector3, yaw: float) -> SubBody:
	var s := Sim.add_structure("sub", id, Transform3D(Basis(Vector3.UP, yaw), at)); Plans.build(s, id); var b := SubBody.of(s); b.launch(); return b
func ground(x: float, z: float) -> float:
	var top := -INF
	for i in 5: for j in 5: top = maxf(top, WorldGen.height(x - 6 + i * 3, z - 6 + j * 3))
	return top

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	Game.seed_ = 1337; Game.creative = true
	g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(20)
	p = Game.player; cam = Camera3D.new(); cam.near = 0.05; cam.far = 400.0; add_child(cam)
	Sim.time = (0.45 - 0.33) * Defs.DAY_LENGTH
	var mx := 16.0; var mz := -14.0; var minnow := boat("MINNOW", Vector3(mx, ground(mx, mz) + 5.0, mz), 0.5)
	var hx := -16.0; var hz := -16.0; var herring := boat("HERRING", Vector3(hx, ground(hx, hz) + 5.5, hz), -0.4)
	for b: SubBody in [minnow, herring]: b.helm.set_control("park", true)
	p.teleport(Sim.base.to_world(Vector3(0, 0.2, 12))); await frames(40); var t0 := Sim.time; var d0 := Vector2(minnow.depth(), herring.depth())
	if want("minnow"):
		outside(minnow.structure, Vector3(-4.5, 2.6, -5.2), Vector3(1.25, 1.1, 2.2)); await shot("minnow_bow", 30)
		outside(minnow.structure, Vector3(5.8, 3.4, 9.6), Vector3(1.25, 0.9, 3.0)); await shot("minnow_stern")
	if want("herring"):
		outside(herring.structure, Vector3(-5.0, 3.6, -7.5), Vector3(2.5, 1.0, 3.0)); await shot("herring_bow", 30)
		outside(herring.structure, Vector3(9.0, 4.4, 12.5), Vector3(2.5, 0.8, 4.0)); await shot("herring_stern")
		outside(herring.structure, Vector3(7.5, -1.6, 4.2), Vector3(3.2, 0.2, 5.5)); await shot("herring_under")
	if want("inside"):
		staged(false); p.teleport(herring.structure.to_world(Vector3(2.6, 0.15, 1.2))); p.rotation.y = herring.structure.xform.basis.get_euler().y + PI; p._pitch = -0.12; p.camera.make_current(); await frames(200); await shot("herring_cabin", 20)
		var wet := Structure.face_key(Vector3i(1, 0, 1), Vector3i(0, 0, 1)); herring.structure.set_open(wet, true)
		p.teleport(herring.structure.to_world(Vector3(3.75, 0.15, 3.7))); p.rotation.y = herring.structure.xform.basis.get_euler().y + PI; p._pitch = -0.42; await frames(40); await shot("herring_pool")
		herring.structure.set_open(wet, false)
		p.teleport(minnow.structure.to_world(Vector3(1.25, 0.15, 4.3))); p.rotation.y = minnow.structure.xform.basis.get_euler().y; p._pitch = -0.08; await frames(20); await shot("minnow_cabin", 20)
	if want("helm"):
		staged(false); var h := minnow.helm; p.teleport(minnow.structure.to_world(Vector3(1.25, 0.2, 2.0))); await frames(10); h.on_use(p, "interact"); p.camera.make_current()
		Input.action_press("move_forward"); Input.action_press("move_right"); await frames(150); Input.action_release("move_right"); await frames(60)
		minnow.ping(); await frames(100); await shot("helm", 4); Input.action_release("move_forward")
		p.end_control()
	print("  depths after %.0f s: MINNOW %.2f, HERRING %.2f (started %.2f, %.2f)" % [Sim.time - t0, minnow.depth(), herring.depth(), d0.x, d0.y])
	if want("dock"): await _dock()
	if want("yard"): await _yard()
	print("  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

## A one-room harbour on the base with a collar, and the MINNOW moored to it.
func _dock() -> void:
	var s := Sim.base; var c0 := Vector3i(3, 0, 0)
	for d in Structure.DIRS: s.set_panel(Structure.face_key(c0, d), "door" if d == Vector3i(1, 0, 0) else ("window" if d == Vector3i(0, 0, -1) else "hull"))
	s.rebuild_compartments(); var room: Compartment = s.cell_comp[c0]; room.water = 0.0; room.mix = GasMix.air(Ocean.pressure(s.to_world(Vector3(0, 0, 0)).y), room.volume, 292.0); room.name = "Harbour"
	var col := s.add_device("dock_collar", StructureView.mount(Structure.face_key(c0, Vector3i(1, 0, 0)), 1)); var lamp := s.add_device("light_ceiling", Transform3D(Basis.IDENTITY, Structure.cell_center(c0) + Vector3(0, 1.18, 0)))
	var bank := s.add_device("battery_bank", Transform3D(Basis(Vector3.UP, PI * 0.5), Structure.cell_center(c0) + Vector3(-0.85, -1.18, 0.3))); bank.state.charge = 2.0e7
	for d: Device in [col, lamp]: s.add_line("power", 1, {"dev": bank.uid, "port": 0}, {"dev": d.uid, "port": 0}, preload("res://build/line_router.gd").new().route(s, s.port_local(bank, 0), s.port_dir(bank, 0), s.port_local(d, 0), s.port_dir(d, 0), 0.03))
	var b: SubBody = null
	for x: SubBody in g.sys.subs.list(): if x.structure.name == "MINNOW": b = x
	var mine: Device = null
	for d: Device in b.structure.devices.values(): if d.def_id == "dock_collar": mine = d
	await frames(5); b.structure.xform = SubBody.mating_pose(mine as Object, col as Object, 2.5); b.global_place(); b._read_pose(); b.velocity = Vector3.ZERO
	for i in 900:
		await get_tree().physics_frame
		if mine.state.get("phase", 0) == 1 and String(mine.status).ends_with("from the collar"): mine.set_control("equalise", true)
		if mine.state.get("phase", 0) == 2: break
	print("  collar: ", mine.status, " phase ", mine.state.phase)
	await frames(30)
	var w: Transform3D = s.xform * col.call("face"); staged(true); cam.make_current(); cam.fov = 64; cam.global_position = w.origin + w.basis * Vector3(-7.5, 2.6, 6.5); cam.look_at(w.origin + w.basis * Vector3(0, -0.4, 2.0)); await shot("dock_out", 30)
	p.teleport(s.to_world(Structure.cell_center(c0) + Vector3(-0.9, -1.15, 0.0))); p.rotation.y = -PI * 0.5; p._pitch = -0.05; staged(false); p.camera.make_current(); await frames(200); await shot("dock_in", 20)

## The drydock assembling a HERRING.
func _yard() -> void:
	var at := Vector3(-30, 0, 14); at.y = WorldGen.height(at.x, at.z); var k := Sim.base.add_device("sub_keel", Transform3D(Basis(Vector3.UP, 0.6), Sim.base.to_local(at)))
	await frames(10); k.set_control("design", "HERRING"); k.set_control("build", true)
	for i in 125: await get_tree().physics_frame
	print("  yard at part ", k.state.step, " ", k.status)
	var s: Structure = k.hull(); staged(true); cam.make_current(); cam.fov = 66; cam.global_position = s.to_world(Vector3(-7.5, 3.5, -5.0)); cam.look_at(s.to_world(Vector3(2.5, 0.0, 3.5))); await shot("yard_building", 4)
	for i in 900:
		await get_tree().physics_frame
		if not k.busy(): break
	await shot("yard_done", 20)
