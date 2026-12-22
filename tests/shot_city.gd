extends Node3D
## Haldane at night with the sea, the ground and the sites (no creatures, no player): the town from 60 m dark, the same with
## power, the street, inside the power house and the workshop, the gassed rooms, the greenhouse, the dock, the tube. Also
## measures what the town costs to draw. SHOT_ONLY=town_dark,street,... renders only those; SHOT_DIAG=1 splits the draw calls by
## group. PNGs go to user://shots/city/.
var T
var sys := {}
var cam: Camera3D
var lamp: SpotLight3D
const OUT := "user://shots/city/%s.png"
const Plan := preload("res://world/sites/city/plan.gd")
const Starter := preload("res://main/starter_base.gd")

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func run() -> void:
	Game.world = self; Game.seed_ = 1337; Game.difficulty = "standard"; WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = Defs.DAY_LENGTH * 0.72; Sim.running = false
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 700; cam.fov = 62.0; add_child(cam); cam.make_current()
	lamp = SpotLight3D.new(); lamp.light_energy = 5.0; lamp.spot_range = 30.0; lamp.spot_angle = 34.0; lamp.spot_angle_attenuation = 0.75
	lamp.light_color = Color(1.0, 0.95, 0.86); lamp.shadow_enabled = true; cam.add_child(lamp); lamp.position = Vector3(0.25, -0.2, 0)
	for e in [["env", "res://world/sea_env.gd"], ["terrain", "res://world/terrain.gd"]]:
		if ResourceLoader.exists(e[1]): var n: Node = load(e[1]).new(); sys[e[0]] = n; add_child(n); if e[0] == "env": Game.env = n
	var man: Node = load("res://build/structure_manager.gd").new(); sys["structures"] = man; add_child(man)
	var sites: Node = load("res://world/sites.gd").new(); sys["sites"] = sites; add_child(sites)
	Starter.build(Sim.base)
	sites.start(true)
	if man.has_method("start"): man.start(true)
	if sys.has("env") and sys.env.has_method("start"): sys.env.start(true)
	if sys.has("terrain") and sys.terrain.has_method("start"): sys.terrain.start(true)
	Events.game_started.emit(true)
	var only := OS.get_environment("SHOT_ONLY").split(",", false)
	var city: Node3D = sites.site("city")
	var s: Structure = city.structure
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var mid := s.to_world(Vector3(40.0, 2.0, 16.0))
	var west := s.to_world(Vector3(-30.0, 0.0, 40.0))
	var dir: Vector3 = west - mid; dir.y = 0.0; dir = dir.normalized()
	var far: Vector3 = mid + dir * 62.0; far.y = maxf(mid.y + 12.0, WorldGen.height(far.x, far.z) + 4.0)
	if only.is_empty() or only.has("town_dark"):
		await _view("town_dark", far, mid, false)
		await _cost("town from 60 m, dark", city)
	if only.is_empty() or only.has("trapped_dark"):
		await _view("trapped_dark", s.to_world(Vector3(1.2, 4.6, 6.6)), s.to_world(Vector3(6.0, 3.2, 3.2)), false)
	# power on: the well, the repairs, the cable, every breaker
	city.set_bore(true)
	for st: String in ["bearing", "exciter", "windings"]: city.fixed[st] = true
	s.break_line(city.street_cable().uid, false)
	for bid: String in Plan.ORDER: city.breaker(bid).throw_switch(true)
	for i in 400: Sim.step(Defs.SIM_DT)
	for i in 4: city.live(0.5)
	print("  lit buildings: %d of %d, turbine %.0f W" % [city.lit_count(), Plan.ORDER.size(), city.out_w])
	var views := {
		"town_lit": [far, mid, false],
		"town_lit_high": [mid + dir * 70.0 + Vector3(0, 30.0, 0), mid, false],
		"street": [s.to_world(Vector3(-2.0, 2.2, 16.5)), s.to_world(Vector3(40.0, 1.6, 15.0)), false],
		"street_east": [s.to_world(Vector3(78.0, 3.0, 16.5)), s.to_world(Vector3(30.0, 1.2, 15.5)), false],
		"power_inside": [s.to_world(Vector3(68.9, 2.9, 11.8)), s.to_world(Vector3(63.5, 0.9, 6.5)), true],
		"workshop_inside": [s.to_world(Vector3(54.0, 1.8, 11.8)), s.to_world(Vector3(47.0, 0.8, 4.0)), true],
		"base_room": [s.to_world(Vector3(20.6, 4.6, 7.0)), s.to_world(Vector3(24.0, 3.6, 3.2)), true],
		"records_room": [s.to_world(Vector3(6.0, 4.4, 26.8)), s.to_world(Vector3(12.0, 3.4, 21.0)), false],
		"greenhouse": [s.to_world(Vector3(45.0, 5.0, 19.5)), s.to_world(Vector3(45.0, 1.5, 36.0)), false],
		"dock": [s.to_world(Vector3(57.0, 6.0, 30.0)), s.to_world(Vector3(69.0, 1.0, 42.0)), false],
		"tube": [s.to_world(Vector3(26.0, 1.7, 1.25)), s.to_world(Vector3(42.0, 0.9, 1.25)), false],
	}
	for id: String in views:
		if not only.is_empty() and not only.has(id): continue
		await _view(id, views[id][0], views[id][1], views[id][2])
		if id in ["town_lit", "street", "power_inside"]: await _cost(id, city)
		if OS.get_environment("SHOT_DIAG") != "" and id in ["street", "power_inside"]: await _diag(city)
	Game.world = null

## Where the draw calls go: hides one group at a time.
func _diag(city: Node3D) -> void:
	var body: Node3D = city.structure.body as Node3D
	var by_y := {}; var ids := {}
	for bk: String in body.get("_batches"):
		var parts := bk.split("|"); var yb := parts[0].split(",")[1]
		by_y[yb] = by_y.get(yb, 0) + 1; ids[parts[1]] = ids.get(parts[1], 0) + 1
	print("  DIAG batches by block y: %s, %d mesh ids: %s" % [str(by_y), ids.size(), str(ids)])
	var all := (await _measure()).x
	var groups := {}
	for c: Node in city.get_children():
		var key := c.get_class()
		if c.name.begins_with("inside_"): key = "interiors"
		elif c.name.begins_with("glow_"): key = "glow"
		elif c.get("pattern") != null: key = "beacons"
		elif c is StaticBody3D and c.get_child_count() > 0 and c.get_child(0) is MeshInstance3D and not ("site" in c): key = "kits " + String(c.name)
		elif "site" in c: key = "props"
		if not groups.has(key): groups[key] = []
		groups[key].append(c)
	for key: String in groups:
		for c: Node3D in groups[key]: c.visible = false
		var d := (await _measure()).x
		for c: Node3D in groups[key]: c.visible = true
		print("  DIAG site %-28s %3d nodes: %5.0f draw calls" % [key, groups[key].size(), all - d])
	var kinds := {}
	for c: Node in body.get_children():
		var key2 := c.get_class() + (" " + String(c.get_script().resource_path.get_file()) if c.get_script() else "")
		if not kinds.has(key2): kinds[key2] = []
		kinds[key2].append(c)
	for key2: String in kinds:
		for c: Node in kinds[key2]: if c is Node3D: (c as Node3D).visible = false
		var d2 := (await _measure()).x
		for c: Node in kinds[key2]: if c is Node3D: (c as Node3D).visible = true
		print("  DIAG body %-40s %3d nodes: %5.0f draw calls" % [key2, kinds[key2].size(), all - d2])

func _view(id: String, at: Vector3, to: Vector3, inside: bool) -> void:
	cam.global_position = at; cam.look_at(to)
	lamp.visible = not inside
	for i in 50: await get_tree().process_frame
	await T.shot(OUT % id, 12)
	print("  %s depth %.0f m, draws %d, prims %dk" % [id, -at.y, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])

## Draw calls and GPU time with the town shown and hidden.
func _cost(what: String, city: Node3D) -> void:
	var on := await _measure()
	var body: Node3D = city.structure.body as Node3D if city.structure else null
	city.visible = false
	if body: body.visible = false
	var off := await _measure()
	city.visible = true
	if body: body.visible = true
	await _frames(4)
	print("  COST %s: %d draw calls (%d without the town), GPU %.2f ms (%.2f without)" % [what, on.x, off.x, on.y, off.y])

func _measure() -> Vector2:
	await _frames(12)
	var dc := 0.0; var gpu := 0.0; var n := 0
	var rid := get_viewport().get_viewport_rid()
	for i in 20:
		await RenderingServer.frame_post_draw
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid); n += 1
	return Vector2(dc / n, gpu / n)
