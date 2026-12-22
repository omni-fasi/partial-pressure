extends Node3D
## The boat a player builds in tests/test_boat_build.gd, from outside, at the pilot's seat, in the yard window; and the ROV's console.
var T
const OUT := "user://shots/boat4/"
var p: Player
var g: Node
var cam: Camera3D
var only := OS.get_environment("SHOTS").split(",", false)
func want(id: String) -> bool: return only.is_empty() or only.has(id)
func frames(n: int) -> void: for i in n: await get_tree().physics_frame
func outside(from: Vector3, to: Vector3, fov := 62.0) -> void: Game.ui.visible = false; cam.make_current(); cam.fov = fov; cam.global_position = from; cam.look_at(to)

func run() -> void:
	Game.seed_ = 1337; Game.creative = true; g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(20)
	p = Game.player; cam = Camera3D.new(); cam.near = 0.05; cam.far = 400.0; add_child(cam); Sim.time = (0.45 - 0.33) * Defs.DAY_LENGTH
	var at := Vector3(20, 0, -16); at.y = WorldGen.height(at.x, at.z); var k := Sim.base.add_device("sub_keel", Transform3D(Basis(Vector3.UP, 0.5), Sim.base.to_local(at))); await frames(10)
	var w: Transform3D = Sim.base.xform * k.xform; p.teleport(w * Vector3(5, 1, 9)); var h: Structure = k.hull(); var uid := {}
	for z in 2: for d in Structure.DIRS:
		var c := Vector3i(0, 0, z); var q := c + d
		if q != Vector3i.ZERO and q != Vector3i(0, 0, 1): h.set_panel(Structure.face_key(c, d), "window" if d == Vector3i(0, 0, -1) else ("hatch" if d == Vector3i(0, -1, 0) and z == 1 else "hull"))
	h.rebuild_compartments()
	var wall := func(x: Vector3, n: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), x)
	for e: Array in [["t1", "thruster", wall.call(Vector3(0.5, 1.25, 5.07), Vector3.BACK)], ["t2", "thruster", wall.call(Vector3(2.0, 1.25, 5.07), Vector3.BACK)], ["b1", "ballast_tank", wall.call(Vector3(2.57, 0.75, 2.5), Vector3.RIGHT)], ["b2", "ballast_tank", wall.call(Vector3(-0.07, 0.75, 2.5), Vector3.LEFT)],
		["lamp", "sub_lamp", wall.call(Vector3(0.5, 2.25, -0.07), Vector3.FORWARD)], ["helm", "helm", Transform3D(Basis.IDENTITY, Vector3(1.25, 0.07, 0.75))], ["bat", "battery_small", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.45, 0.07, 2.0))], ["tank", "tank_gas", Transform3D(Basis.IDENTITY, Vector3(1.25, 2.57, 3.5))],
		["locker", "locker", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.32, 0.07, 4.25))], ["light", "light_ceiling", Transform3D(Basis.IDENTITY, Vector3(1.25, 2.43, 2.75))]]: uid[e[0]] = h.add_device(e[1], e[2]).uid
	var plans := preload("res://vehicles/templates.gd")
	for e: Array in [["t1", 0], ["t2", 0], ["b1", 0], ["b2", 0], ["lamp", 0], ["helm", 0], ["light", 0]]: plans._run(h, ["line", "power", 0, "bat", 0, e[0], e[1], 1.0], uid)
	for e: Array in [["b1", 1], ["b2", 1]]: plans._run(h, ["line", "gas", 0, "tank", 0, e[0], e[1], 1.0], uid)
	await frames(200); var b: SubBody = k.boat(); b.helm.set_control("name", "Otter")
	if want("window"): Game.ui.visible = true; p.teleport(w * Vector3(0, 0.6, 2.6)); await frames(10); Game.ui.open_device(k); await frames(20); await T.shot(OUT + "own_window.png", 10); Game.ui.close_all()
	Sim.running = false
	for i in 2600: Sim.step(0.1)
	Sim.running = true; await frames(5); print("  ", k.status, " ", b.launch_check().map(func(e: Dictionary) -> String: return e.text)); b._slower = 0.0
	if want("own"):
		await frames(140); outside(h.to_world(Vector3(-5.4, 3.2, -4.2)), h.to_world(Vector3(1.25, 0.9, 2.4))); await T.shot(OUT + "own_bow.png", 20); outside(h.to_world(Vector3(6.4, 2.6, 9.0)), h.to_world(Vector3(1.25, 1.0, 2.6))); await T.shot(OUT + "own_stern.png", 20)
	k.set_control("launch", true); k.set_control("launch", true); h.xform.origin.y += 3.0; b.global_place(); b._read_pose()
	if want("helm"):
		Game.ui.visible = true; p.camera.make_current(); p.teleport(h.to_world(Vector3(1.25, 0.2, 2.6))); await frames(20); b.helm.on_use(p, "interact"); await frames(20); Input.action_press("primary"); await frames(110); Input.action_release("primary")
		for i in 4: await frames(38); await T.shot(OUT + "own_start_%d.png" % i, 1)
		while b.starter.running(): await get_tree().physics_frame
		await frames(120); await T.shot(OUT + "own_helm.png", 2); Game.ui.open_device(b.helm); await frames(10); await T.shot(OUT + "own_helm_window.png", 6); Game.ui.close_all(); p.end_control()
	if want("rov"):
		var dk := Sim.base.add_device("rov_dock", Transform3D(Basis.IDENTITY, Sim.base.to_local(at + Vector3(-12, 0.1, 0)))); p.teleport(at + Vector3(-12, 1.5, 3)); await frames(20); var hud: CanvasLayer = preload("res://vehicles/rov_hud.gd").new(); var r := FakeRov.new(); r.dock = dk; add_child(r); r.global_position = at + Vector3(-8, 3, 0); hud.rov = r; Game.ui.visible = true; add_child(hud); await frames(20); await T.shot(OUT + "rov_hud.png", 10)

## Only the numbers the console reads.
class FakeRov extends Node3D:
	const SONAR := 30.0
	var dock: Device
	var sonar := PackedFloat32Array()
	var target := {"title": "Copper ore", "claw": true, "scan": true, "why": ""}
	var progress := 0.4
	var strain := 0.0
	var reeling := false
	var said_for := 0.0
	var said := ""
	func _init() -> void: for i in 24: sonar.append(4.0 + absf(i - 9) * 2.2)
	func altitude() -> float: return 3.0
	func tether_out() -> float: return 46.0
	func heading() -> float: return 212.0
	func home_bearing() -> float: return 260.0
