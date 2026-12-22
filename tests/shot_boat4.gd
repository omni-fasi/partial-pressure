extends Node3D
## Pictures of round 4's boat: the yard board, the dark helm, the start, the started helm with the trial, the name on the bow. SHOTS=a,b picks some.
var T
const OUT := "user://shots/boat4/"
const Plans := preload("res://vehicles/templates.gd")
const Start := preload("res://vehicles/boat_start.gd")
var p: Player
var g: Node
var cam: Camera3D
var only := OS.get_environment("SHOTS").split(",", false)
func want(id: String) -> bool: return only.is_empty() or only.has(id)
func frames(n: int) -> void: for i in n: await get_tree().physics_frame
func shot(id: String, settle := 10) -> void: await T.shot(OUT + id + ".png", settle)
func view(on: bool) -> void:
	if Game.ui: Game.ui.visible = not on
	if g.sys.has("flora"): g.sys.flora.visible = false
func outside(from: Vector3, to: Vector3, fov := 62.0) -> void: view(true); cam.make_current(); cam.fov = fov; cam.global_position = from; cam.look_at(to)

func run() -> void:
	Game.seed_ = 1337; Game.creative = true
	g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(20)
	p = Game.player; cam = Camera3D.new(); cam.near = 0.05; cam.far = 400.0; add_child(cam); Sim.time = (0.45 - 0.33) * Defs.DAY_LENGTH
	var at := Vector3(20, 0, -16); at.y = WorldGen.height(at.x, at.z); var k := Sim.base.add_device("sub_keel", Transform3D(Basis(Vector3.UP, 0.5), Sim.base.to_local(at)))
	await frames(10); k.set_control("design", "MINNOW"); k.set_control("build", true)
	var w: Transform3D = Sim.base.xform * k.xform
	p.teleport(w * Vector3(5, 1, 9)); await frames(5); while k.busy(): await get_tree().physics_frame
	var b: SubBody = k.boat(); b.helm.set_control("name", "Otter"); await frames(60)
	if want("yard"):
		for d: Device in b.structure.devices.values(): if d.def_id == "ballast_tank": Assembly.begin(d)
		await frames(50); outside(w * Vector3(0.6, 1.5, 6.5), w * Vector3(0, 1.4, 0), 75.0); await shot("yard_board", 30)
		outside(w * Vector3(0.9, 1.4, 2.6), w * Vector3(0, 1.1, 0.5), 62.0); await shot("yard_board_near", 20)
		for d: Device in b.structure.devices.values(): if d.def_id == "ballast_tank": Assembly.finish(d, false)
		await frames(60)
	k.set_control("launch", true); var s := b.structure
	s.xform.origin.y += 4.0; b.global_place(); b._read_pose()
	if want("bow"):
		b._slower = 0.0; await frames(30); outside(s.to_world(Vector3(-4.6, 2.6, -3.2)), s.to_world(Vector3(1.25, 1.4, 2.0))); await shot("bow_orange", 20)
		b.helm.set_control("paint", "Blue"); await frames(160); outside(s.to_world(Vector3(6.6, 2.4, -1.5)), s.to_world(Vector3(1.25, 1.2, 2.6))); await shot("bow_blue", 20); b.helm.set_control("paint", "Orange")
	view(false); p.camera.make_current(); p.teleport(s.to_world(Vector3(1.25, 0.2, 2.0))); await frames(20)
	b.helm.on_use(p, "interact"); await frames(30); await shot("helm_dark", 20)
	Input.action_press("primary"); await frames(60); await shot("helm_hold", 2); await frames(60); Input.action_release("primary")
	while b.starter.running() and b.starter.share() < 0.42: await get_tree().physics_frame
	await shot("helm_starting", 1)
	while b.starter.running(): await get_tree().physics_frame
	await frames(60); await shot("helm_started", 2)
	Input.action_press("move_forward"); await frames(420); Input.action_release("move_forward"); Input.action_press("move_right"); await frames(200); Input.action_release("move_right"); b.ping(); await frames(60); await shot("trial", 2)
	b.helm.state.trial.done.ahead = {"ok": false, "text": "Pulls to starboard. Thrust sits off the centre line. Fit a thruster to starboard too."}; b.helm.state.trial.done.turn = {"ok": true, "text": "Half a circle in 9 s."}; await shot("trial_bad", 6)
	p._pitch = -0.45; await shot("helm_console", 20); p.end_control()
	print("  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
