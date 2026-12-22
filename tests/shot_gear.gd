extends Node
## The exploration gear in the real game: a guide line laid round a pillar in a dark rock tunnel, light sticks on the seabed at night,
## a marker buoy on the compass, the sonar scope, a lift bag raising a crate, and each new tool in the hand.
## Usage: tools/gd shot tests/shot_gear.gd   (SHOTS=reel|sticks|buoy|pinger|lift|held to pick, HELD=ids, SYS=terrain,env,... to
## choose the systems)
## The sea, the starter base, the diver and the HUD: the parts of main/game.gd these pictures need. The whole game does not fit the
## memory limit of a test run.
class MiniGame extends Node3D:
	const NEEDS := ["terrain", "env", "resources", "structures", "fx", "player", "ui"]
	var want: Array = NEEDS
	var sys := {}
	func _ready() -> void:
		Game.world = self; Sim.running = false; WorldGen.setup(Game.seed_); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
		for e: Array in (load("res://main/game.gd") as GDScript).get_script_constant_map().SYSTEMS:
			if not want.has(e[0]): continue
			var n: Node = load(e[1]).new(); n.name = String(e[0]).capitalize(); sys[e[0]] = n
			match e[0]:
				"player": Game.player = n
				"ui": Game.ui = n
				"env": Game.env = n
			add_child(n)
		load("res://main/starter_base.gd").build(Sim.base)
		var rec: Node = load("res://main/recorder.gd").new(); rec.name = "Recorder"; Game.add_child(rec)      # Settings starts it in the real game
		for k: String in sys: if sys[k].has_method("start"): sys[k].start(true)
		Game.state = Game.State.PLAYING; Sim.running = true; Events.game_started.emit(true)

var T
const OUT := "user://shots/gear/%s.png"
var p: Player
var rock_mat: StandardMaterial3D

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func face(to: Vector3) -> void:
	var d := to - p.eye_pos(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
func take(id: String, n := 1) -> void:
	p.inventory.slots[0] = {"id": id, "count": n}; p.held_slot = 0; p.inventory.changed.emit(); await frames(40)
func glide(to: Vector3, step := 0.2) -> void:
	var from := p.global_position; var n := maxi(1, ceili(from.distance_to(to) / step))
	for i in n: p.teleport(from.lerp(to, float(i + 1) / n)); p.velocity = Vector3.ZERO; await frames(3)
func night() -> void: Sim.time = floorf(Sim.time / Defs.DAY_LENGTH + 1.0) * Defs.DAY_LENGTH + 0.67 * Defs.DAY_LENGTH
func noon() -> void: Sim.time = floorf(Sim.time / Defs.DAY_LENGTH + 1.0) * Defs.DAY_LENGTH + 0.17 * Defs.DAY_LENGTH
## A slab of dark rock (collision and mesh) between two corners, turned `yaw` degrees.
func slab(lo: Vector3, hi: Vector3, yaw := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = Defs.L_TERRAIN; b.collision_mask = 0
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = hi - lo; c.shape = s; b.add_child(c)
	var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = hi - lo; m.mesh = bm; m.material_override = rock_mat; b.add_child(m)
	b.position = (lo + hi) * 0.5; b.rotation_degrees.y = yaw; add_child(b)
	return b
## Somewhere on the seabed between `lo` and `hi` metres deep, nearest the base.
func seabed_at(lo: float, hi: float) -> Vector3:
	var o := Sim.base.xform.origin
	for r in range(30, 2400, 30):
		for k in 16:
			var x := o.x + cos(TAU * k / 16.0) * r; var z := o.z + sin(TAU * k / 16.0) * r; var h := WorldGen.height(x, z)
			if h < -lo and h > -hi and WorldGen.normal(x, z).y > 0.9: return Vector3(x, h, z)
	return Vector3(o.x + 20.0, WorldGen.height(o.x + 20.0, o.z), o.z)
func side_cam(from: Vector3, at: Vector3, fov := 60.0) -> Camera3D:
	var cam := Camera3D.new(); add_child(cam); cam.fov = fov; cam.cull_mask &= ~Hands.LAYER; cam.global_position = from; cam.look_at(at); cam.make_current()
	return cam

func run() -> void:
	Game.seed_ = 1337
	var g := MiniGame.new(); g.want = Array(OS.get_environment("SYS").split(",", false)) if OS.get_environment("SYS") != "" else MiniGame.NEEDS; add_child(g)
	await frames(120)
	p = Game.player; var only := OS.get_environment("SHOTS")
	rock_mat = StandardMaterial3D.new(); rock_mat.albedo_color = Color(0.30, 0.28, 0.25); rock_mat.roughness = 0.95
	p.suit.helmet = true
	if only == "" or only.contains("reel"): await _reel()
	if only == "" or only.contains("sticks"): await _sticks()
	if only == "" or only.contains("buoy"): await _buoy()
	if only == "" or only.contains("pinger"): await _pinger()
	if only == "" or only.contains("lift"): await _lift()
	if only == "" or only.contains("held"): await _held()
	g.queue_free(); Game.player = null; if Game.has_node("Recorder"): Game.get_node("Recorder").queue_free()

## A rock tunnel 7 m wide, 5 m high, 34 m long, deep and at night, with a pillar in it. Tie off at the mouth, go round the pillar.
func _reel() -> void:
	night()
	var c := seabed_at(30.0, 45.0); var y0 := -INF
	for x in range(-5, 6): for z in range(-36, 5): y0 = maxf(y0, WorldGen.height(c.x + x, c.z + z))
	y0 += 0.3                                                                # the tunnel floor covers the seabed under it
	var t := Vector3(c.x, y0, c.z)
	slab(t + Vector3(-5, -8, -34), t + Vector3(5, 0, 4))                    # floor
	slab(t + Vector3(-5, 5, -34), t + Vector3(5, 7, 4))                     # roof
	slab(t + Vector3(-5, 0, -34), t + Vector3(-3.5, 5, 4)); slab(t + Vector3(3.5, 0, -34), t + Vector3(5, 5, 4))
	slab(t + Vector3(-5, 0, -36), t + Vector3(5, 5, -34))                   # the far end
	slab(t + Vector3(-0.9, 0, -13), t + Vector3(0.9, 5, -11), 20.0)          # the pillar
	slab(t + Vector3(-3.4, 0, -6), t + Vector3(-2.2, 1.1, -4.5), 35.0); slab(t + Vector3(2.0, 0, -24), t + Vector3(3.4, 1.6, -21), -15.0)
	p.teleport(t + Vector3(-1.8, 1.0, 1.5)); p.set_lamp(true); await frames(60)
	await take("reel")
	face(t + Vector3(-3.5, 1.4, 1.0)); await frames(6)
	Input.action_press("primary"); await frames(3); Input.action_release("primary"); await frames(3)
	await glide(t + Vector3(2.2, 1.2, -8)); await glide(t + Vector3(2.2, 1.4, -16)); await glide(t + Vector3(-1.5, 1.4, -19)); await glide(t + Vector3(-1.2, 1.6, -26))
	for e: Array in [[Vector3(2.4, 0.4, -9.0), 0], [Vector3(1.6, 0.4, -15.5), 1], [Vector3(-2.2, 0.4, -18.5), 0], [Vector3(-2.6, 0.4, -2.0), 0]]:
		ChemLight.throw(t + (e[0] as Vector3), Vector3.ZERO, int(e[1]))      # sticks left along the way, the way a diver marks a cave
	face(t + Vector3(0.0, 1.0, -12)); await frames(90)
	await T.shot(OUT % "reel_line", 4)
	var l: GuideLine = (p.hands.tool as ToolReel).line if p.hands.tool is ToolReel else null
	var cam := side_cam(t + Vector3(3.0, 4.4, -21.0), t + Vector3(0.0, 1.0, -12.5), 72.0)
	await T.shot(OUT % "reel_side", 4)
	cam.global_position = t + Vector3(3.0, 2.4, -8.6); cam.look_at(t + Vector3(1.2, 1.3, -11.4)); await T.shot(OUT % "reel_bend", 4)
	p.camera.make_current(); cam.queue_free()
	if l: await take("cutter")                                               # clip the line off and leave it: follow mode prompt
	p.teleport(t + Vector3(-0.4, 1.2, -4.0)); face(t + Vector3(-1.2, 1.4, 2.0)); await frames(30)
	var f: GearWorld = p.hands.finds
	T.check(f != null and f.is_inside_tree() and f.near_line != null and not f.prompt().is_empty(), "the follow prompt is up: %.2f m off, diver %s, line %s to %s" % [f.near_dist if f else -1.0, str(p.global_position - t), str(Array(l.points).map(func(q: Vector3) -> Vector3: return (q - t).snappedf(0.1))) if l else "-", str((l.end - t).snappedf(0.1)) if l else "-"])
	await T.shot(OUT % "reel_follow", 4)

## Light sticks thrown down onto the seabed, at night, 60 m down.
func _sticks() -> void:
	night()
	var c := seabed_at(50.0, 80.0)
	p.teleport(c + Vector3(0, 2.4, 0)); p.set_lamp(false); await frames(60)
	await take("chem_light", 10)
	var tool := p.hands.tool as ToolChemLight
	for i in 3:
		face(c + Vector3(-3.0 + i * 3.0, 0, -6.0 - i * 2.0)); tool.colour = i % 2
		Input.action_press("primary"); await frames(3); Input.action_release("primary"); await frames(50)
	for i in 4: ChemLight.throw(c + Vector3(-6.0 + i * 4.0, WorldGen.height(c.x - 6.0 + i * 4.0, c.z - 16.0 - i * 3.0) - c.y + 0.4, -16.0 - i * 3.0), Vector3.ZERO, 0 if i % 3 else 1)
	await frames(120)
	face(c + Vector3(0, 0, -10)); await frames(20)
	await T.shot(OUT % "chem_lights", 4)

## A buoy set three metres off, looked at from eight: the blinking lamp, the float and the compass mark.
func _buoy() -> void:
	noon()
	var c := seabed_at(25.0, 40.0)
	p.teleport(c + Vector3(0, 1.4, 0)); await frames(60)
	await take("marker_buoy", 3)
	face(c + Vector3(0, 0, -2.5)); await frames(6)
	Input.action_press("primary"); await frames(3); Input.action_release("primary"); await frames(10)
	p.teleport(c + Vector3(1.2, 1.9, 1.6)); face(c + Vector3(0, 1.3, -2.5)); await frames(30)
	await T.shot(OUT % "buoy", 4)
	face(c + Vector3(4, 0, 1.0)); await frames(6)                            # a second one, named: the box comes up and the game holds still
	Input.action_press("secondary"); await frames(3); Input.action_release("secondary"); await frames(6)
	var box: GearNameBox = null
	for n in get_tree().root.get_children(): if n is GearNameBox: box = n
	T.check(box != null and get_tree().paused, "naming a buoy brings up the name box and pauses the game")
	await T.shot(OUT % "buoy_name", 2)
	if box: box._edit.text = "North cave"; box._close(true)
	await frames(10)
	T.check(not get_tree().paused and GearMarkers.list().any(func(e: Dictionary) -> bool: return e.name == "North cave"), "the name sticks and the game goes on")
	p.teleport(c + Vector3(1.0, 2.2, 13.0)); face(c + Vector3(2.0, 1.2, -1.0)); await frames(40)   # back off: both on the compass
	await T.shot(OUT % "buoy_compass", 2)
	if Game.ui and Game.ui.has_method("open"):                               # and on the map
		Game.ui.open("map"); await frames(90); await T.shot(OUT % "buoy_map", 4); Game.ui.close_all()

## One ping by the starter base: the scope fills in over the sweep.
func _pinger() -> void:
	noon()
	var at := Sim.base.to_world(Vector3(-8.0, 0.0, 16.0)); at.y = WorldGen.height(at.x, at.z) + 2.0
	p.teleport(at); await frames(60); face(Sim.base.to_world(Vector3(2.5, 2.0, 2.5))); await frames(10)
	await take("pinger")
	Input.action_press("primary"); await frames(3); Input.action_release("primary")
	await frames(70)
	await T.shot(OUT % "pinger", 2)

## A crate on the bottom, a lift bag filled from the diver's bottle, the crate up off the seabed, then towed.
func _lift() -> void:
	noon()
	var c := seabed_at(25.0, 40.0) + Vector3(12, 0, 0); c.y = WorldGen.height(c.x, c.z)
	var crate := HeavyCrate.place(Game.world, c, {"salvage": 4, "data_tape": 1}, "shot_crate", "Survey crate")
	p.teleport(c + Vector3(0.4, 1.3, 2.4)); await frames(60)
	await take("lift_bag", 2)
	face(crate.global_position); await frames(8)
	var cam := side_cam(c + Vector3(3.2, 1.6, 3.0), c + Vector3(0, 0.6, 0))
	await T.shot(OUT % "crate_rest", 2)
	Input.action_press("primary"); await frames(int(ToolLiftBag.FILL * 60.0) + 10); Input.action_release("primary")
	await frames(300)
	cam.global_position = c + Vector3(4.0, 2.4, 3.6); cam.look_at(crate.global_position)
	await T.shot(OUT % "crate_lifted", 2)
	p.camera.make_current(); cam.queue_free(); p.teleport(c + Vector3(0.8, 1.6, 4.6)); face(crate.global_position + Vector3(0, 0.5, 0)); await frames(20)
	await T.shot(OUT % "crate_lifted_view", 2)
	crate.tow(p); face(p.eye_pos() + Vector3(0, 0, -20)); p._pitch = -0.05
	Input.action_press("move_forward"); await frames(240)
	var cam2 := side_cam(p.global_position + Vector3(4.5, 1.6, 2.0), (p.global_position + crate.global_position) * 0.5)
	await T.shot(OUT % "crate_tow", 2)
	Input.action_release("move_forward"); p.camera.make_current(); cam2.queue_free()

## Each new tool in the hand, against open water.
func _held() -> void:
	noon()
	var c := seabed_at(20.0, 35.0)
	p.teleport(c + Vector3(0, 2.0, 0)); await frames(60); face(c + Vector3(0, 1.0, -12)); p.set_lamp(false)
	for id: String in OS.get_environment("HELD").split(",", false) if OS.get_environment("HELD") != "" else ["reel", "chem_light", "marker_buoy", "pinger", "detector", "lift_bag", "scooter_mk2"]:
		await take(id, 3 if id == "chem_light" else 1)
		await T.shot(OUT % ("held_" + id), 4)
