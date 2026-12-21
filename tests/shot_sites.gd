extends Node3D
## Pictures of the lander and the ten sites, the log card and the ending. PPSHOT=name,name renders only those.
var T
var sys := {}
var cam: Camera3D
var lamp: SpotLight3D
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/story/"
const Starter := preload("res://main/starter_base.gd")

func run() -> void:
	Game.world = self; Game.seed_ = 1337; Game.difficulty = "standard"; WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = 300.0; Sim.running = false
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 700; cam.fov = 62.0; add_child(cam); cam.make_current()
	lamp = SpotLight3D.new(); lamp.light_energy = 5.0; lamp.spot_range = 30.0; lamp.spot_angle = 34.0; lamp.spot_angle_attenuation = 0.75; lamp.light_color = Color(1.0, 0.95, 0.86); lamp.shadow_enabled = true; cam.add_child(lamp); lamp.position = Vector3(0.25, -0.2, 0)
	for e in [["env", "res://world/sea_env.gd"], ["terrain", "res://world/terrain.gd"]]:
		if ResourceLoader.exists(e[1]): var n: Node = load(e[1]).new(); sys[e[0]] = n; add_child(n); if e[0] == "env": Game.env = n
	var man: Node = load("res://build/structure_manager.gd").new(); sys["structures"] = man; add_child(man)
	var sites: Node = load("res://world/sites.gd").new(); sys["sites"] = sites; add_child(sites)
	var story: Node = load("res://main/story.gd").new(); sys["story"] = story; add_child(story)
	Starter.build(Sim.base)
	sites.start(true)
	if man.has_method("start"): man.start(true)
	if sys.has("env") and sys.env.has_method("start"): sys.env.start(true)
	if sys.has("terrain") and sys.terrain.has_method("start"): sys.terrain.start(true)
	Events.game_started.emit(true)
	story.start(true)
	var only := OS.get_environment("PPSHOT").split(",", false)
	var s := Sim.base
	var views := {
		"lander_in": [s.to_world(Vector3(4.8, 4.1, 1.15)), s.to_world(Vector3(0.4, 3.0, 1.0)), true],
		"lander_in2": [s.to_world(Vector3(0.7, 4.1, 2.1)), s.to_world(Vector3(5.8, 3.3, 0.5)), true],
		"lander_out": [s.to_world(Vector3(-7.0, 2.6, 10.0)), s.to_world(Vector3(3.6, 3.6, 1.2)), false],
	}
	for id: String in sites.IDS:
		var site: Node3D = sites.site(id)
		var at: Array = _frame(id, site)
		views[id] = [site.to_global(at[0]), site.to_global(at[1]), false]
	var k: Node3D = sites.site("kestrel")
	views["kestrel_console"] = [k.structure.to_world(Vector3(4.3, 1.7, 1.8)), k.structure.to_world(Vector3(1.3, 1.0, 0.3)), false]
	views["kestrel_pot"] = [k.structure.to_world(Vector3(3.1, 1.55, 1.9)), k.structure.to_world(Vector3(3.6, 1.0, 4.4)), true]
	var lark: Node3D = sites.site("lark")
	views["lark_in"] = [lark.structure.to_world(Vector3(3.6, 1.6, 1.5)), lark.structure.to_world(Vector3(3.8, 0.9, 5.6)), true]
	for id: String in views:
		if not only.is_empty() and not only.has(id): continue
		await _view(id, views[id][0], views[id][1], views[id][2])
	if only.is_empty() or only.has("card"):
		story.show_log("kestrel_ruth"); await _view("card", s.to_world(Vector3(6.9, 4.1, 2.2)), s.to_world(Vector3(1.2, 3.4, 0.4)), true)
		story._card.visible = false
	if only.is_empty() or only.has("ending"):
		story._show_end("open")
		for i in 260: await get_tree().process_frame
		await T.shot(OUT + "ending.png", 4)
		story._close_end()
	Game.world = null

## Where to stand for each site, in the site's own frame: [eye, target].
func _frame(id: String, site: Node3D) -> Array:
	var f := {
		"container": [Vector3(-9, 2.6, 5), Vector3(-1, 1.0, 0)],
		"supply_boat": [Vector3(13, 5.5, 10), Vector3(0, 1.5, 0)],
		"lark": [Vector3(11, 3.5, 9), Vector3(2.5, 2.2, 2.5)],
		"junction": [Vector3(6, 2.2, 5.5), Vector3(0, 0.9, 0)],
		"bell": [Vector3(5.5, 2.2, 4.5), Vector3(0, 1.4, 0)],
		"rig": [Vector3(-4, 5.0, 8), Vector3(4, 1.2, 0)],
		"bones": [Vector3(4, 6.0, 9), Vector3(-5, 0.3, 0)],
		"wren": [Vector3(6.5, 2.2, 5), Vector3(0, 1.2, 0)],
		"post": [Vector3(5, 2.2, 5), Vector3(0, 2.0, 0)],
		"kestrel": [Vector3(-1, 5.5, -15), Vector3(2, 2.2, -2)],
	}
	var v: Array = f.get(id, [Vector3(10, 4, 10), Vector3.ZERO])
	var want: Vector3 = v[0]; var to: Vector3 = v[1]
	# swing round the site until nothing solid stands between the eye and the wreck
	for i in 16:
		var a := (i / 2 + 1) * (0.4 if i % 2 else -0.4) if i > 0 else 0.0
		var off := Basis(Vector3.UP, a) * (want - Vector3(to.x, 0, to.z)) + Vector3(to.x, 0, to.z)
		var g := site.to_global(off)
		off.y = maxf(off.y, WorldGen.height(g.x, g.z) + 1.4 - site.global_position.y); g = site.to_global(off)
		if _clear(g, site.to_global(to)): return [off, to]
	return [want, to]

## No rock formation and no ground between two points.
func _clear(a: Vector3, b: Vector3) -> bool:
	for j in 9:
		var p := a.lerp(b, j / 8.0)
		if WorldGen.height(p.x, p.z) > p.y - 0.2 and j < 8: return false
	var t := WorldGen.FORM_TILE
	for tx in range(floori(minf(a.x, b.x) / t) - 1, floori(maxf(a.x, b.x) / t) + 2):
		for tz in range(floori(minf(a.z, b.z) / t) - 1, floori(maxf(a.z, b.z) / t) + 2):
			for f: Dictionary in WorldGen.formations(tx, tz):
				var o: Vector3 = (f.xf as Transform3D).origin; var r := float(f.r)
				if sys.has("terrain") and sys.terrain.is_occupied(o, r): continue
				var q := Geometry3D.get_closest_point_to_segment(o, a, b)
				if q.distance_to(o) < r * 2.2: return false
	return true

func _view(id: String, at: Vector3, to: Vector3, inside: bool) -> void:
	cam.global_position = at; cam.look_at(to)
	lamp.visible = not inside
	for i in 50: await get_tree().process_frame
	await T.shot(OUT + id + ".png", 12)
	print("  %s depth %.0f m, draws %d, prims %dk" % [id, -at.y, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
