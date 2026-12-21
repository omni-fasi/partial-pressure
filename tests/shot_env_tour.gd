extends Node
## The sea in the real game scene: the tour stops of tests/shot_game.gd plus a few views the water owner needs, and GPU frame
## time per stop. Environment: ENV_STOP="vents,kestrel" (parts of stop names), ENV_HUD=0 hides the HUD, ENV_LAMP=0 keeps the lamp off,
## ENV_PERF=1 measures every stop on medium and high, ENV_TAG=x is appended to file names, ENV_RAW=1 adds the same view without the sea pass (bare materials),
## ENV_BODY=1 keeps the diver's narcosis and the like (off by default: they blur what the water does).
var T
var _calm := true

## Runs before the sea (priority 100) every frame, after the player handed over its body effects.
func _process(_dt: float) -> void:
	if _calm and Game.env: Game.env.set_effects({})
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/sea_env/tour_%s.png"

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

## Every viewport that draws this frame, so that the caustics and any camera screens are counted too.
func _viewports() -> Array[Viewport]:
	var out: Array[Viewport] = [get_viewport()]
	for n in get_tree().root.find_children("*", "SubViewport", true, false):
		out.append(n as Viewport)
	return out

## Average ms per frame over `n` frames: x = GPU of all drawing viewports, y = CPU spent submitting them, z = scripts and physics.
## Wall-clock time is no use here: the headless compositor keeps vsync on.
func _measure(n := 90) -> Vector3:
	var vps := _viewports()
	for v in vps: RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	await _frames(20)
	var gpu := 0.0; var cpu := 0.0; var code := 0.0
	for i in n:
		await get_tree().process_frame
		code += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		for v in vps:
			if v is SubViewport and (v as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED: continue
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid())
	return Vector3(gpu, cpu, code) / n

## Main-thread ms of scripts and physics, then again with each system paused in turn: what is left over is that system's share.
func _cpu_by_system(g: Node, report: PackedStringArray, k: String) -> void:
	await _measure(30)                                       # the screenshot itself lands in the first frames
	var base: Vector3 = await _measure(60)
	var parts := PackedStringArray()
	for id: String in g.sys:
		var n: Node = g.sys[id]
		n.process_mode = Node.PROCESS_MODE_DISABLED
		var m: Vector3 = await _measure(60)
		n.process_mode = Node.PROCESS_MODE_INHERIT
		parts.append("%s %.1f" % [id, base.z - m.z])
	report.append("%s cpu: scripts+physics %.1f ms; paused one at a time saves: %s" % [k, base.z, ", ".join(parts)])

func _wanted(k: String, only: String) -> bool:
	for w in only.split(","):
		if k.contains(w): return true
	return false

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	await _frames(200)
	var p: Node3D = Game.player
	var only := OS.get_environment("ENV_STOP"); var tag := OS.get_environment("ENV_TAG")
	var perf := OS.get_environment("ENV_PERF") == "1"
	if OS.get_environment("ENV_HUD") == "0" and Game.ui: Game.ui.visible = false
	_calm = OS.get_environment("ENV_BODY") != "1"
	var raw := OS.get_environment("ENV_RAW") == "1"
	if perf: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	var lander := Vector3(Sim.base.xform.origin.x + 3.0, Sim.base.xform.origin.y + 2.0, Sim.base.xform.origin.z + 3.0)
	var stops := {
		"1_spawn": [],
		"2_lander": [lander + Vector3(9, 2, 12), lander],
		"2b_hull": [lander + Vector3(-11, 1, 9), lander],
		"2c_hull_near": [lander + Vector3(-3, 0.5, 7), lander + Vector3(2, 0, 0)],
		"3_slope": [Vector3(30, WorldGen.height(30, 330) + 6.0, 330), Vector3(40, WorldGen.height(40, 380) + 2.0, 380)],
		"3b_slope_nolamp": [Vector3(30, WorldGen.height(30, 330) + 6.0, 330), Vector3(40, WorldGen.height(40, 380) + 2.0, 380)],
		"3c_slope_nolamp_up": [Vector3(30, WorldGen.height(30, 330) + 3.0, 330), Vector3(40, WorldGen.height(30, 330) + 22.0, 370)],
	}
	var v: Vector3 = WorldGen.vents()[0]
	stops["4_vents"] = [v + Vector3(14, 7, 14), v + Vector3(0, 3, 0)]
	stops["4b_vents_far"] = [v + Vector3(45, 14, 45), v + Vector3(0, 3, 0)]
	stops["4c_vents_low"] = [v + Vector3(22, WorldGen.height(v.x + 22, v.z + 22) - v.y + 1.7, 22), v + Vector3(0, 0.5, 0)]
	if Game.sys("sites"):
		for s in Game.sys("sites").list():
			if String(s.id).to_lower().contains("kestrel"):
				stops["5_kestrel"] = [s.pos + Vector3(22, 10, 22), s.pos + Vector3(0, 4, 0)]
				stops["5b_kestrel_far"] = [s.pos + Vector3(50, 16, 50), s.pos + Vector3(0, 4, 0)]
				stops["5c_kestrel_near"] = [s.pos + Vector3(11, 4, 11), s.pos + Vector3(0, 3, 0)]
	stops["6_base_night"] = [lander + Vector3(0, 12, 46), lander]
	stops["6b_base_night"] = [lander + Vector3(38, 7, -26), lander]
	stops["6c_base_night"] = [lander + Vector3(-44, 6, -8), lander]
	stops["7_murk"] = [lander + Vector3(9, 2, 12), lander]
	stops["7b_storm"] = [lander + Vector3(10, 12, 14), lander + Vector3(-6, 22, -8)]
	var report := PackedStringArray()
	for k: String in stops:
		if only != "" and not _wanted(k, only): continue
		var at: Array = stops[k]
		if not at.is_empty():
			_view(p, at[0], at[1])
			if k.begins_with("6"): Sim.time = (0.97 - 0.33 + 1.0) * Defs.DAY_LENGTH        # the next night
			var hz: Node = Game.sys("hazards")
			if k == "7_murk" and hz: Sim.time = (0.45 - 0.33 + 1.0) * Defs.DAY_LENGTH; hz.quake_now(0.85)
			if k == "7b_storm" and hz: Sim.time = float(hz.storms[0][0]) + float(hz.storms[0][1]) * 0.5
			p.set_lamp(OS.get_environment("ENV_LAMP") != "0" and not k.begins_with("2") and not k.contains("nolamp"))
			if p.get("suit"): p.suit.helmet = true
			await _frames(450 if k == "7_murk" else 150)                                  # silt takes a few seconds to build up
			_view(p, at[0], at[1])
		await T.shot(OUT % (k + tag), 20)
		var e: Node = Game.env
		print("  %s: lights %d, lamps drawn %d, lit rooms %d, lit windows %d, vents %d, exposure %.2f, visibility %.0f m, murk %.2f to %.2f, storm %.2f" % [k, e._lights.size(), e._lamp_n, e._room_light.size(), e._lit_panes.size(), e._glow_vents.size(), e.environment.tonemap_exposure, e.visibility(), e._murk, e._murk_to, e.storm])
		if raw:
			Game.env._pass.visible = false
			await T.shot(OUT % (k + tag + "_raw"), 4)
			Game.env._pass.visible = true
		if perf:
			for q in ["medium", "high"]:
				Game.env.set_quality(q); await _frames(10)
				if not at.is_empty(): _view(p, at[0], at[1])
				var m: Vector3 = await _measure()
				var t0 := Time.get_ticks_usec()
				for i in 100: Game.env._process(0.0)
				var sea := (Time.get_ticks_usec() - t0) / 100000.0
				report.append("%s %s: gpu %.2f ms, render cpu %.2f ms, scripts+physics %.2f ms (sea %.2f ms), draw calls %d" % [k, q, m.x, m.y, m.z, sea, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			Game.env.set_quality("medium")
		if OS.get_environment("ENV_CPU") == "1": await _cpu_by_system(g, report, k)
	for r in report: print("  ", r)
	print("  vram MB ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
