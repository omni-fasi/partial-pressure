extends Node3D
## The three things that go by: the drifting crate by day and by night, the night bloom with a wake drawn through it, and the whale
## going over on its road. PPSHOT=drifter,bloom,whale renders only those.
var T
var sys := {}
var cam: Camera3D
var lamp: SpotLight3D
var E: Node3D
const OUT := "user://shots/encounters/"
const Enc := preload("res://world/encounters/encounters.gd")

func run() -> void:
	Game.world = self; Game.seed_ = int(OS.get_environment("XSEED")) if OS.get_environment("XSEED") != "" else 1337; Game.difficulty = "standard"; WorldGen.setup(Game.seed_)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = 300.0; Sim.running = false
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 700; cam.fov = 70.0; add_child(cam); cam.make_current()
	lamp = SpotLight3D.new(); lamp.light_energy = 4.0; lamp.spot_range = 30.0; lamp.spot_angle = 34.0; lamp.spot_angle_attenuation = 0.75
	lamp.light_color = Color(1.0, 0.95, 0.86); cam.add_child(lamp); lamp.position = Vector3(0.25, -0.2, 0)
	for e in [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"], ["fauna", "res://world/fauna.gd"]]:
		var n: Node = load(e[1]).new(); sys[e[0]] = n; add_child(n)
		if e[0] == "env": Game.env = n
	E = Enc.new(); sys["encounters"] = E; add_child(E); E.set_process(false)
	for k in ["terrain", "env"]: if sys[k].has_method("start"): sys[k].start(true)
	Events.game_started.emit(true)
	var only := OS.get_environment("PPSHOT").split(",", false)
	if only.is_empty() or only.has("drifter"): await _drifter()
	if only.is_empty() or only.has("bloom"): await _bloom()
	if only.is_empty() or only.has("whale"): await _whale()
	Game.world = null

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _drifter() -> void:
	var d := Enc.drifter_plan(Game.seed_, 1)
	Sim.time = float(d.t0) + 220.0; E.tick()
	var at := E.drifter.global_position as Vector3
	cam.global_position = at + Vector3(2.6, 0.2, 3.4); cam.look_at(at + Vector3(0, 1.0, 0))
	await _frames(60); await T.shot(OUT + "drifter_day.png", 6)
	# the same crate from far off after dark
	lamp.visible = false
	Sim.time = 0.6 * Defs.DAY_LENGTH
	var night := Enc.drifter_plan(Game.seed_, 1); night.t0 = Sim.time - 240.0; E.drifter.set_meta(&"plan", night); E._move_drifter()
	at = E.drifter.global_position
	cam.global_position = at + Vector3(0, -3.0, 42.0); cam.look_at(at + Vector3(0, 0.0, 0))
	await _frames(120); await T.shot(OUT + "drifter_night.png", 6)
	E.drifter.queue_free(); E.drifter = null; lamp.visible = true

func _bloom() -> void:
	var day := 1
	while Enc.bloom_plan(Game.seed_, day).is_empty(): day += 1
	var b := Enc.bloom_plan(Game.seed_, day)
	Sim.time = float(b.t0) + 200.0; E.tick()
	var c: Vector3 = b.center; var along := Vector3(cos(float(b.yaw)), 0, sin(float(b.yaw))); var across := along.cross(Vector3.UP)
	lamp.visible = false
	var spine := func(u: float) -> Vector3:                  # the band's own middle line (bloom.gd)
		var h := float(b.length) * 0.5
		return c + along * u * h + across * sin(u * 3.4) * 7.0 + Vector3(0, sin(u * 5.0) * 1.6, 0)
	cam.global_position = spine.call(-0.55) + across * 11.0 + Vector3(0, 4.5, 0); cam.look_at(spine.call(-0.15))
	# a swimmer goes through it
	for i in 110:
		var u := i / 110.0
		E.bloom.stir("diver", (spine.call(-0.45 + 0.3 * u) as Vector3) + across * sin(u * 9.0) * 1.6)
		await get_tree().process_frame
	await T.shot(OUT + "bloom.png", 2)
	E.bloom.queue_free(); E.bloom = null; lamp.visible = true

func _whale() -> void:
	var day := 1
	while true:                                              # a pass by daylight
		var q := Enc.whale_pass(Game.seed_, day)
		if not q.is_empty() and fposmod(float(q.t0) + 90.0, Defs.DAY_LENGTH) > 80.0 and fposmod(float(q.t0) + 90.0, Defs.DAY_LENGTH) < 420.0: break
		day += 1
	var p := Enc.whale_pass(Game.seed_, day); var road := Enc.whale_road(Game.seed_)
	Sim.time = float(p.t0) + 90.0
	var here: Vector3 = road.from + road.dir * Enc.WHALE_SPEED * 90.0
	cam.global_position = here + Vector3(6.0, -6.0, -18.0); sys.fauna.eye = cam.global_position
	cam.global_position.y = maxf(cam.global_position.y, WorldGen.height(cam.global_position.x, cam.global_position.z) + 1.5)
	E.tick()
	if E.whale == null: push_error("no whale"); return
	for i in 240: await get_tree().process_frame
	var w: Node3D = E.whale
	cam.global_position = w.global_position + Vector3(7.0, -5.0, -17.0)
	cam.global_position.y = maxf(cam.global_position.y, WorldGen.height(cam.global_position.x, cam.global_position.z) + 1.5)
	cam.look_at(w.global_position + Vector3(-2.0, -0.5, 0))
	print("  whale ", w.global_position, " eye ", cam.global_position, " fade ", w.get("fade"), " day ", day)
	await T.shot(OUT + "whale.png", 4)
	lamp.visible = false
	cam.global_position = w.global_position + Vector3(10.0, -7.0, -24.0)
	cam.global_position.y = maxf(cam.global_position.y, WorldGen.height(cam.global_position.x, cam.global_position.z) + 1.0)
	cam.look_at(w.global_position)
	await T.shot(OUT + "whale_far.png", 4)
