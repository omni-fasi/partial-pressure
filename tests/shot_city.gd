extends Node3D
## Haldane at night with the sea, the ground and the sites (no creatures, no player): the town from 60 m dark, the same with
## power, the lane between the modules, a diver's view of it, inside the power house and the workshop, the gassed rooms, the greenhouse, the dock, the tube. Also
## measures what the town costs to draw. SHOT_ONLY=town_dark,street,... renders only those; SHOT_DIAG=1 splits the draw calls by
## group; SHOT_SEED=7 renders another world's town. PNGs go to user://shots/city/<seed>/.
var T
var sys := {}
var cam: Camera3D
var lamp: SpotLight3D
const OUT := "user://shots/city/%d/%s.png"
const Plan := preload("res://world/sites/city/plan.gd")
const Starter := preload("res://main/starter_base.gd")

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func run() -> void:
	var sd := int(OS.get_environment("SHOT_SEED")) if OS.get_environment("SHOT_SEED") != "" else 1337
	Game.world = self; Game.seed_ = sd; Game.difficulty = "standard"; WorldGen.setup(sd)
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
	city.live(0.5)                                  # folds the hull together for drawing, as in the game
	var plan: Plan = city.plan; var land: RefCounted = city.seabed()
	var mid := s.to_world(Vector3(40.0, 2.0, 16.0))
	# seen against the vent glow, or from wherever the ground lets a diver look: the side with the fewest metres of hill between
	var dir := Vector3.ZERO; var best := INF
	for a in 12:
		var v := (s.xform.basis * Vector3(cos(a * TAU / 12.0), 0, sin(a * TAU / 12.0))).normalized(); var hill := 0.0
		for q in [15.0, 35.0, 62.0, 90.0, 140.0]: hill = maxf(hill, WorldGen.height(mid.x + v.x * q, mid.z + v.z * q) - mid.y - q * 0.12)
		if absf(v.dot(s.xform.basis.x)) > 0.8: hill += 6.0
		if hill < best - 0.5: best = hill; dir = v
	var far: Vector3 = mid + dir * 62.0; far.y = maxf(mid.y + 6.0, WorldGen.height(far.x, far.z) + 3.0)
	var eye := func(x: float, z: float, up := 1.6) -> Vector3: return s.to_world(land.on(x, z, up))
	var inn := func(id: String, p: Vector3) -> Vector3: return s.to_world(plan.origin(id) + p)
	var dc: Vector2 = plan.dome; var ba: Rect2 = plan.basin(); var cut: float = plan.cut * 2.5; var hulk: Dictionary = plan.hulks[0] if not plan.hulks.is_empty() else {"at": Vector2(40, 16)}
	var dark := {
		"town_dark": [far, mid, false],
		"eye_dark": [eye.call(cut + 13.0, 19.0), eye.call(cut - 14.0, 14.0, 1.5), true],
		"hulk_dark": [eye.call(hulk.at.x - 8.0, hulk.at.y + 3.0), eye.call(hulk.at.x, hulk.at.y, 0.8), true],
		"trapped_dark": [inn.call("dorm_b", Vector3(1.2, 4.55, 3.9)), inn.call("dorm_b", Vector3(8.0, 3.0, 2.0)), true],
	}
	for id: String in dark:
		if only.is_empty() or only.has(id): await _view(id, dark[id][0], dark[id][1], dark[id][2])
		if id == "town_dark" and (only.is_empty() or only.has("cost")): await _cost("town from 60 m, dark", city)
	# power on: the well, the repairs, the cable, every breaker
	city.set_bore(true)
	for st: String in ["bearing", "exciter", "windings"]: city.fixed[st] = true
	s.break_line(city.street_cable().uid, false)
	for bid: String in Plan.ORDER: city.breaker(bid).throw_switch(true)
	for i in 400: Sim.step(Defs.SIM_DT)
	for i in 4: city.live(0.5)
	for i in 90: await get_tree().process_frame
	print("  lit buildings: %d of %d, turbine %.0f W, %s" % [city.lit_count(), Plan.ORDER.size(), city.out_w, plan.signature()])
	var out_there: Vector3 = mid + dir * 150.0; out_there.y = maxf(mid.y + 22.0, WorldGen.height(out_there.x, out_there.z) + 5.0)
	var g := (plan.gap.x + 1.0) * 2.5
	var views := {
		"town_far": [out_there, mid, false],
		"town_lit": [far, mid, false],
		"town_lit_high": [mid + dir * 60.0 + Vector3(0, 30.0, 0), mid, false],
		"street": [eye.call(-3.0, 16.5, 2.2), eye.call(36.0, 15.0, 1.6), true],
		"street_east": [eye.call(80.0, 17.0, 3.0), eye.call(40.0, 15.5, 1.2), true],
		"eye_lit": [eye.call(cut + 13.0, 19.0), eye.call(cut - 14.0, 14.0, 1.5), true],
		"eye_power": [eye.call(56.0, 21.5), s.to_world(plan.origin("power") + Vector3(4.0, 2.5, 8.0)), true],
		"power_inside": [inn.call("power", Vector3(8.9, 2.9, 7.6)), inn.call("power", Vector3(2.5, 0.9, 5.0)), true],
		"workshop_inside": [inn.call("workshop", Vector3(3.6, 1.8, 9.2)), inn.call("workshop", Vector3(6.0, 0.8, 2.0)), true],
		"mess_inside": [inn.call("mess", Vector3(5.0, 1.75, 3.0)), inn.call("mess", Vector3(4.6, 0.6, 6.2)), true],
		"base_room": [inn.call("dorm_a", Vector3(5.5, 4.6, 4.3)), inn.call("dorm_a", Vector3(9.0, 3.5, 0.8)), true],
		"records_room": [inn.call("admin", Vector3(9.0, 4.4, 5.2)), inn.call("admin", Vector3(2.0, 3.2, 2.8)), true],
		"growth": [s.to_world(land.on(plan.rect("workshop").end.x + 2.2, 13.6, 1.4)), s.to_world(plan.origin("workshop") + Vector3(9.0, 1.6, 9.0)), true],
		"greenhouse": [eye.call(dc.x - 8.0, dc.y - 10.0, 2.6), eye.call(dc.x, dc.y, 2.0), true],
		"dock": [s.to_world(Vector3(ba.end.x + 1.0, land.at(ba.end.x, ba.position.y) + 5.5, ba.position.y - 2.0)), s.to_world(Vector3(ba.get_center().x, land.at(ba.position.x, ba.end.y) + 1.0, ba.get_center().y)), true],
		"tube": [s.to_world(Vector3(g - 9.0, 1.7, 1.25)), s.to_world(Vector3(g, 1.0, 1.25)), true],
	}
	for id: String in views:
		if not only.is_empty() and not only.has(id): continue
		await _view(id, views[id][0], views[id][1], views[id][2])
		if id in ["town_lit", "street", "eye_lit", "power_inside"] and (only.is_empty() or only.has("cost")): await _cost(id, city)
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

func _view(id: String, at: Vector3, to: Vector3, lit: bool) -> void:
	cam.global_position = at; cam.look_at(to)
	lamp.visible = lit
	for i in 50: await get_tree().process_frame
	await T.shot(OUT % [Game.seed_, id], 12)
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
