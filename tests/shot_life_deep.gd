extends Node
## The deep in the real game: vents and KESTREL with the lamp on and off, and what 30 animals near the diver cost.
##   SHOT_ONLY=<part of a stop name>   PERF=1 measures fauna CPU and GPU time at the trench stop.   DARK=1 adds lamp-off views.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/life/deep_%s.png"

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _census(f: Node) -> String:
	var parts: Array[String] = []
	for c in f.creatures: parts.append("%s %.0fm" % [c.creature_id, c.dist])
	return "%d animals: %s" % [f.creatures.size(), ", ".join(parts)]

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	await _frames(160)
	var p: Node3D = Game.player; var f: Node = Game.sys("fauna")
	var only: String = OS.get_environment("SHOT_ONLY")
	var stops := {}
	var v: Vector3 = WorldGen.vents()[0]
	stops["vents"] = [v + Vector3(14, 7, 14), v + Vector3(0, 3, 0)]
	if Game.sys("sites"):
		for s in Game.sys("sites").list():
			if String(s.id).to_lower().contains("kestrel"): stops["kestrel"] = [s.pos + Vector3(22, 10, 22), s.pos + Vector3(0, 4, 0)]
	var wall := Vector3(60, 0, 1000); wall.y = WorldGen.height(wall.x, wall.z) + 8.0
	stops["trench"] = [wall, wall + Vector3(-20, -2, 30)]
	for k: String in stops:
		if only != "" and not k.contains(only): continue
		_view(p, stops[k][0], stops[k][1]); p.set_lamp(true)
		if p.get("suit"): p.suit.helmet = true
		await _frames(150)
		_view(p, stops[k][0], stops[k][1])
		await T.shot(OUT % k, 20)
		print("  ", k, " depth ", int(-p.global_position.y), " ", _census(f))
		if OS.get_environment("DARK") != "":
			p.set_lamp(false); await _frames(30); _view(p, stops[k][0], stops[k][1])
			var cam := get_viewport().get_camera_3d(); var fw := -cam.global_basis.z; var side := cam.global_basis.x; var e := cam.global_position
			f.light.show_far(2, e + fw * 38.0 + Vector3.UP * 4.0 - side * 6.0); await _frames(280)
			f.light.show_far(1, e + fw * 15.0 + side * 5.0 + Vector3.UP * 1.0); await _frames(40); f.light.show_far(0, e + fw * 30.0 - side * 14.0 + Vector3.UP * 3.0)
			var fish: Node = f.spawn("bass", e + fw * 4.0 - side * 2.0); fish.fade = 1.0; fish.startle(e + fw * 4.0 - side * 4.0)
			for i in 40:                                                           # the diver swims ahead and stirs the water
				p.velocity = fw * 1.8; await get_tree().physics_frame
			await T.shot(OUT % (k + "_dark"), 1)
			if k == "kestrel":                                                     # the tenant going past, as a diver would first see it
				var t: Node = f.spawn("tenant", e + fw * 55.0 + side * 30.0 + Vector3.UP * 6.0)
				if t: t.lay(t.global_position, -side); t.fade = 1.0; await _frames(150); await T.shot(OUT % "tenant", 1); t.leaving = true
			p.set_lamp(true)
			print("  dark %.2f" % f.light.dark)
	if OS.get_environment("PERF") != "": await _perf(p, f)

func _measure(n: int) -> Vector4:
	var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	await _frames(10)
	var cpu := 0.0; var gpu := 0.0; var phys := 0.0; var proc := 0.0
	for i in n:
		await RenderingServer.frame_post_draw
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid); gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0; proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return Vector4(cpu, gpu, phys, proc) / n

## 30 animals within 25 m, then the same view without them.
func _perf(p: Node3D, f: Node) -> void:
	var at: Vector3 = p.global_position; var ids := ["lampfish", "crown_jelly", "rattail", "sitter", "vent_crab", "bell_jelly", "harker", "bass", "ray", "chromis"]
	var i := 0
	while f.creatures.size() < 30 and i < 200:
		var id: String = ids[i % ids.size()]; i += 1
		var a := randf() * TAU; var r := randf_range(5.0, 24.0); var q := at + Vector3(cos(a) * r, randf_range(-3.0, 4.0), sin(a) * r)
		q.y = maxf(q.y, WorldGen.height(q.x, q.z) + 1.5)
		var c: Node = f.spawn(id, q)
		if c: c.fade = 1.0
	Game.creative = true                                               # nothing bites while we time it
	await _frames(30)
	print("  perf ", _census(f))
	await T.shot(OUT % "perf_30", 2)
	var on := Vector4.ZERO; var off := Vector4.ZERO; var cost_on := 0.0
	for round in 3:                                                            # alternate, so that whatever else runs on the machine evens out
		f.visible = true; f.process_mode = Node.PROCESS_MODE_INHERIT; await _frames(10)
		var a := await _measure(90); on += a / 3.0; cost_on += f.cost_usec / 3.0; var calls_on := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		f.visible = false; f.process_mode = Node.PROCESS_MODE_DISABLED; await _frames(10)
		var b := await _measure(90); off += b / 3.0; var calls_off := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		print("  round %d: with gpu %.2f physics %.2f (%d draws), without gpu %.2f physics %.2f ms (%d draws)" % [round, a.y, a.z, calls_on, b.y, b.z, calls_off])
	f.visible = true; f.process_mode = Node.PROCESS_MODE_INHERIT
	print("  fauna think %.2f ms per frame (cost_usec %.0f), living light %.3f ms" % [cost_on / 1000.0, cost_on, f.light.cost_usec / 1000.0])
	print("  with 30 animals: render cpu %.2f gpu %.2f physics %.2f ms" % [on.x, on.y, on.z])
	print("  without animals: render cpu %.2f gpu %.2f physics %.2f ms" % [off.x, off.y, off.z])
	print("  animals cost: render cpu %.2f gpu %.2f physics %.2f ms" % [on.x - off.x, on.y - off.y, on.z - off.z])
	Game.creative = false
