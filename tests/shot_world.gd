extends Node3D
## Looks at the seabed. Uses the game's own water (sea_env) when it exists; PP_CLEAR=1 shows bare geometry in flat daylight.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/world/"
var cam: Camera3D
var lamp: SpotLight3D
var terrain: Node3D
var res: Node3D

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.reset(Vector3(0, -23, 0)); Sim.time = 240.0; Sim.running = false
	var clear := OS.has_environment("PP_CLEAR")
	cam = Camera3D.new(); cam.fov = 75.0; cam.far = 900.0; add_child(cam); cam.current = true
	lamp = SpotLight3D.new(); lamp.light_energy = 5.0; lamp.spot_range = 34.0; lamp.spot_angle = 33.0; lamp.spot_angle_attenuation = 0.75; lamp.spot_attenuation = 0.85; lamp.light_color = Color(1.0, 0.95, 0.86); lamp.shadow_enabled = true; lamp.position = Vector3(0.07, 0.17, -0.05); cam.add_child(lamp)
	if clear:
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 40, 0); sun.light_energy = 1.3; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 160.0; add_child(sun)
		var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.6, 0.68); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.6, 0.72, 0.8); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.fog_enabled = true; e.fog_density = 0.0035; e.fog_light_color = Color(0.45, 0.6, 0.68); we.environment = e; add_child(we)
		lamp.visible = false
	elif ResourceLoader.exists("res://world/sea_env.gd"):
		var env: Node = load("res://world/sea_env.gd").new(); Game.env = env; add_child(env)
		if env.has_method("start"): env.start(true)
	terrain = load("res://world/terrain.gd").new(); terrain.name = "Terrain"; add_child(terrain)
	if ResourceLoader.exists("res://world/resource_field.gd"): res = load("res://world/resource_field.gd").new(); add_child(res)
	var tag := "c_" if clear else "w_"
	var h := WorldGen._home
	var c300 := WorldGen.canyon(300.0); var c900 := WorldGen.canyon(900.0)
	var v := WorldGen.vents()[_near_vent()]
	var views := {
		"start": [Vector3(3, 2.2, 6), Vector3(h.x, 2.5, h.y)],
		"reef": [Vector3(h.x * 0.55, 3.0, h.y * 0.55), Vector3(h.x, 0.5, h.y)],
		"canyon": [Vector3(c300.x - 45.0, 6.0, 250), Vector3(c300.x + 5, -20.0, 300)],
		"slope": [Vector3(-160, 14.0, 330), Vector3(-230, 10, 300)],
		"vent": [Vector3(v.x + 13, 3.0, v.z + 9), Vector3(v.x, 1.8, v.z)],
		"gorge": [Vector3(c900.x, 25.0, 900), Vector3(c900.x + 60, 60, 830)],
		"wall": [Vector3(-300, 12.0, 1180), Vector3(-330, 45, 1120)],
		"gorge2": [Vector3(c900.x + 16, 3.0, 905), Vector3(c900.x + 34, 9.0, 895)],
		"wall2": [Vector3(-330, 4.0, 1132), Vector3(-334, 6.0, 1118)],
		"slope2": [Vector3(-160, 3.0, 318), Vector3(-166, 6.0, 306)],
		"reef2": [Vector3(h.x * 0.95 + 9, 2.5, h.y * 0.95 + 6), Vector3(h.x * 1.1, 0.8, h.y * 1.1)],
		"trench": [Vector3(300, 1.6, 1600), Vector3(312, 0.2, 1612)],
	}
	views["ores"] = [Vector3(0.0, 1.9, 4.6), Vector3(0, 0.25, 0)]; views["ores2"] = [Vector3(0.0, 1.5, 2.6), Vector3(0, 0.35, 0)]
	var ore: GDScript = load("res://world/ore_node.gd"); var i := 0
	for id: String in ore.DEF:
		var n: Node3D = ore.new(); var x := (i % 5 - 2) * 1.75 + (0.85 if i > 4 else 0.0); var z := -float(i / 5) * 2.0 + 0.8
		n.setup({"item": id, "pos": Vector3(x, WorldGen.height(x, z) - 0.05, z), "basis": Basis(), "scale": 1.0, "variant": 0, "n": 5}, Vector3i.ZERO, 5); add_child(n); i += 1
	if res: res.start(true)
	terrain.start(true)
	var only := OS.get_environment("PP_VIEWS").split(",", false)
	for id: String in views:
		if not only.is_empty() and not only.has(id): continue
		await _view(id, tag, views[id][0], views[id][1])
	if only.is_empty() or only.has("fly"): await _fly()

## Main-thread cost of streaming with everything visible, at submarine speed.
func _fly() -> void:
	var all: Array[int] = []; terrain.set_process(false); var parts := {}
	if res: res.set_process(false)
	var note := func(k: String, t0: int) -> void:
		var e: Array = parts.get(k, []); e.append(Time.get_ticks_usec() - t0); parts[k] = e
	for i in 600:
		var z := i * 0.45; cam.position = Vector3(WorldGen.canyon(z + 60.0).x * minf(1.0, i / 150.0), 0, z); cam.position.y = WorldGen.height(cam.position.x, z) + 8.0
		if i == 0: terrain._process(0.016)
		var u := Time.get_ticks_usec(); var v := u
		if i % 12 == 0:
			terrain._eye = cam.position
			for f: String in ["_select", "_select_scatter", "_select_bodies"]: v = Time.get_ticks_usec(); terrain.call(f); note.call(f, v)
		var spent := 0                                                              # the body of terrain._collect, timed piece by piece
		while spent < terrain.COMMIT_USEC and not terrain._done.is_empty():
			terrain._mx.lock(); var d: Array = terrain._done.pop_front(); terrain._mx.unlock()
			WorkerThreadPool.wait_for_task_completion(terrain._tasks[[d[0], d[1]]]); terrain._tasks.erase([d[0], d[1]])
			v = Time.get_ticks_usec(); terrain._commit(d[0], d[1], d[2]); spent += Time.get_ticks_usec() - v; note.call(String(d[0]), v)
			if d[0] == &"tile": v = Time.get_ticks_usec(); terrain._settle(); note.call("settle", v)
		v = Time.get_ticks_usec(); terrain._pump(); note.call("pump", v)
		if res: v = Time.get_ticks_usec(); res._process(1.0 / 60.0); note.call("ore", v)
		if i > 5: all.append(Time.get_ticks_usec() - u)
		await get_tree().process_frame
	parts["whole frame"] = all
	for k: String in parts: var e: Array = parts[k]; e.sort(); print("    %-15s n %4d  median %6.2f  95%% %6.2f  worst %6.2f ms" % [k, e.size(), e[e.size() / 2] / 1000.0, e[e.size() * 95 / 100] / 1000.0, e[-1] / 1000.0])

## Positions are x, metres above the ground, z.
func _view(id: String, tag: String, at: Vector3, look: Vector3) -> void:
	at.y += WorldGen.height(at.x, at.z); look.y += WorldGen.height(look.x, look.z)
	cam.global_position = at; cam.look_at(look)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for i in 40: await get_tree().process_frame
	await T.shot(OUT + tag + id + ".png", 10)
	print("  %s depth %d, draw calls %d, tris %dk, vram %d MB, gpu %.1f ms" % [id, -at.y, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])

func _near_vent() -> int:
	var best := 0
	for i in WorldGen.vents().size():
		if absf(WorldGen.vents()[i].x) < absf(WorldGen.vents()[best].x): best = i
	return best
