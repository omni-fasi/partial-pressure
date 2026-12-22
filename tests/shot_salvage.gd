extends Node3D
## Each salvage part on its wreck, from a diver's reach and from the swim up to it, and one going home under a lift bag.
## PPSHOT=part,part renders only those (the word after "part_").
var T
var sys := {}
var cam: Camera3D
var P: Node3D
const OUT := "user://shots/salvage/"
const Part := preload("res://world/finds/salvage_part.gd")

func run() -> void:
	Game.world = self; Game.seed_ = 1337; Game.difficulty = "standard"; WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = 300.0; Sim.running = false
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 700; cam.fov = 66.0; add_child(cam); cam.make_current()
	var lamp := SpotLight3D.new(); lamp.light_energy = 5.0; lamp.spot_range = 30.0; lamp.spot_angle = 34.0; lamp.spot_angle_attenuation = 0.75
	lamp.light_color = Color(1.0, 0.95, 0.86); lamp.shadow_enabled = true; cam.add_child(lamp); lamp.position = Vector3(0.25, -0.2, 0)
	for e in [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"], ["sites", "res://world/sites.gd"], ["pois", "res://world/pois/pois.gd"]]:
		var n: Node = load(e[1]).new(); sys[e[0]] = n; add_child(n)
		if e[0] == "env": Game.env = n
	P = sys.pois; P.streaming = false
	for k in ["terrain", "env", "pois"]: if sys[k].has_method("start"): sys[k].start(true)
	Events.game_started.emit(true)
	var only := OS.get_environment("PPSHOT").split(",", false)
	for item: String in P.salvage:
		var short := item.trim_prefix("part_")
		if not only.is_empty() and not only.has(short): continue
		var id: String = P.salvage[item]
		var n: Node3D = P.build_now(id); var part: Node3D = P._parts[item]
		for i in 4: await get_tree().physics_frame
		var to := part.global_position
		await _view(to, _eye(part, 2.3, 0.45), to, short + "_near")
		await _view(to, _eye(part, 8.0, 0.4), to + Vector3(0, -0.4, 0), short + "_swim")
		if item == "part_propeller_brass" and (only.is_empty() or only.has(short)): await _tow(item, part)
		P._drop(id)
	Game.world = null

## A clear spot to look from: the side of the part with the longest open view, at this distance.
func _eye(part: Node3D, dist: float, el: float) -> Vector3:
	var space := get_world_3d().direct_space_state; var to := part.global_position
	var prefer: Vector3 = (to - (part.get_parent() as Node3D).global_position); prefer.y = 0.0
	var base := atan2(prefer.z, prefer.x)
	for e: float in [el, el + 0.3, el + 0.6]:
		for i in 16:
			var a := base + (i + 1) / 2 * 0.39 * (1.0 if i % 2 else -1.0)
			var eye := to + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * dist
			if eye.y < WorldGen.height(eye.x, eye.z) + 0.6: continue
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, Interactor.MASK))
			if not h.is_empty() and h.collider == part: return eye
	return to + Vector3(0, dist, 0.1)

func _view(at: Vector3, eye: Vector3, to: Vector3, name_: String) -> void:
	cam.global_position = eye; cam.look_at(to)
	for i in 50: await get_tree().process_frame
	await T.shot(OUT + name_ + ".png", 10)

func _tow(item: String, part: Node3D) -> void:
	P.unbolt(item)
	var c: HeavyCrate = P._crates["salvage:%s:%s" % [item, P.salvage[item]]]
	await _view(part.global_position, _eye_free(c.global_position, 3.2), c.global_position, "propeller_loose")
	c.hanging = false; c.state = HeavyCrate.LIFTED; c.bag_mol = HeavyCrate.neutral_mol(c.global_position.y) * 1.02; c._show(); c._wake()
	var hand := Node3D.new(); add_child(hand)
	var away := (c.global_position - (part.get_parent() as Node3D).global_position); away.y = 0.0; away = away.normalized()
	hand.global_position = c.global_position + away * 9.0 + Vector3(0, 3.0, 0)
	c.tow(hand)
	for i in 240: await get_tree().physics_frame
	var at := c.global_position + Vector3(0, 0.5, 0)
	await _view(at, at + away.rotated(Vector3.UP, 0.45) * 3.2 + Vector3(0, 0.5, 0), at, "propeller_bag")
func _eye_free(to: Vector3, dist: float) -> Vector3:
	var away := (to - cam.global_position); away.y = 0.0
	return to - away.normalized() * dist + Vector3(0, 1.0, 0)
