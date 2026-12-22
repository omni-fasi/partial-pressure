extends Node
## Measures the real game at the tour stops and in a big built base, per graphics tier: frame time, script time per system, render
## CPU/GPU, draw calls, VRAM and process memory. Then swims into a place and lists every long frame with the scripts behind it.
##   PERF_STOPS=spawn,lander,pool,slope,poi,vents,sink,tubes,town,town_in,kestrel,base_in,base_out   picks stops (default: all)
##   PERF_LEVELS=medium,high,hybrid   tiers to measure at each stop (high = screen-space reflections, hybrid = ray traced)
##   PERF_SWIM=sink,town,poi          swim-ins from outside to the heart of a place (none by default)
##   PERF_SPLIT=1                     at each stop also shows what each system and effect costs (tier: the last one)
##   GD_RES=1920x1080 is the size the budget is written for.
var T
const DIR := "user://shots/perf/"
const Probe := preload("res://tests/perf_probe.gd")
const BigBase := preload("res://tests/perf_base.gd")
const EYE := Vector3(0, 1.62, 0)
var probe: Node
var p: Node3D
var results := []

## A diver who feels nothing: the tour jumps to 880 m on air, and a black screen would hide what is measured.
class Well extends Physiology:
	func step(dt: float, breath: Dictionary, medium: Medium, exertion := 0.0, insulation := 0.4) -> void: pass

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _aim(pos: Vector3, look: Vector3) -> void:
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _view(pos: Vector3, look: Vector3) -> void:
	p.teleport(pos); _aim(pos, look)

func _tier(level: String) -> void:
	Settings.set_preset("high" if level == "hybrid" else level)
	Settings.put("video/reflections", "hybrid" if level == "hybrid" else "screen")
	Settings.apply_picture(get_tree().root); Settings.apply_world()

## Waits until the streamers have nothing left to do (at most `limit` s).
func _settle(limit := 12.0) -> void:
	var t0 := Time.get_ticks_msec(); var calm := 0
	while Time.get_ticks_msec() - t0 < limit * 1000.0 and calm < 3:
		await _frames(20)
		var c := Game.sys("caves"); var st: Dictionary = c.stats() if c else {}
		calm = calm + 1 if int(st.get("queued", 0)) + int(st.get("jobs", 0)) == 0 else 0

func _stop(label: String, pos: Vector3, look: Vector3, lamp := true, helmet := true) -> void:
	_view(pos, look); p.set_lamp(lamp); p.suit.helmet = helmet
	await _settle(); await _frames(60)
	_view(pos, look)
	p.process_mode = Node.PROCESS_MODE_DISABLED                     # hold the pose
	for level: String in _levels():
		_tier(level); await _frames(50)
		probe.adopt(); await _frames(6)
		var r: Dictionary = await probe.measure("%s/%s" % [label, level], 60)
		probe.release(); results.append(r)
		await _long(r)
	if OS.get_environment("PERF_SPLIT") != "": await _split()
	await T.shot(DIR + "tour_%s.png" % label, 2)
	p.process_mode = Node.PROCESS_MODE_INHERIT

func _long(r: Dictionary) -> void:
	var rt := Game.sys("rt")
	if String(r.label).ends_with("hybrid") and rt: print("  rt: ", rt.stats())
	var pr := Game.sys("probes")
	if pr: print("  probes: ", pr.stats())
	var rd := RenderingServer.get_rendering_device()
	if rd: print("  device memory: %d MB (driver total), textures %d, buffers %d" % [rd.get_driver_total_memory() / 1048576, rd.get_memory_usage(RenderingDevice.MEMORY_TEXTURES) / 1048576, rd.get_memory_usage(RenderingDevice.MEMORY_BUFFERS) / 1048576])

func _levels() -> PackedStringArray:
	var l := OS.get_environment("PERF_LEVELS")
	return (l if l != "" else "medium,high,hybrid").split(",")

## Hides one thing at a time and prints what the frame loses.
func _split() -> void:
	var env: Node = Game.env; var e: Environment = env.environment
	await _frames(20)
	var ref: float = (await _quick()).x
	var steps := {}
	for k: String in ["terrain", "caves", "flora", "fauna", "sites", "pois", "structures", "subs", "fx"]:
		var n: Node = Game.sys(k)
		if n and "visible" in n: steps["no " + k] = func(on: bool) -> void: n.set("visible", not on)
	var ground: Node = Game.sys("terrain")
	if ground and OS.get_environment("PERF_SPLIT") == "2":                  # which part of the seabed
		var tiles: Array = ground.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D); var many: Array = ground.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D)
		steps["no ground tiles (%d)" % tiles.size()] = func(on: bool) -> void: for n: Node3D in tiles: n.visible = not on
		steps["no rocks, stones (%d)" % many.size()] = func(on: bool) -> void: for n: Node3D in many: n.visible = not on
		steps["plain ground"] = func(on: bool) -> void: for n: GeometryInstance3D in tiles + many: n.material_overlay = null; n.material_override = StandardMaterial3D.new() if on else null
	steps["no sea pass"] = func(on: bool) -> void: env.get("_pass").visible = not on
	steps["no snow"] = func(on: bool) -> void: env.get("_snow").visible = not on
	steps["no caustics view"] = func(on: bool) -> void: (env.get("_caustics") as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	steps["no sun"] = func(on: bool) -> void: env.sun.visible = not on
	steps["no SSR"] = func(on: bool) -> void: e.ssr_enabled = not on
	steps["no SSAO"] = func(on: bool) -> void: e.ssao_enabled = not on
	steps["no glow"] = func(on: bool) -> void: e.glow_enabled = not on
	steps["no UI"] = func(on: bool) -> void: Game.sys("ui").set("visible", not on)
	var lamps: Array[Light3D] = []
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		if not l is DirectionalLight3D and (l as Light3D).shadow_enabled: lamps.append(l)
	steps["no lamp shadows (%d)" % lamps.size()] = func(on: bool) -> void:
		for l in lamps: if is_instance_valid(l): l.shadow_enabled = not on
	for k: String in steps:
		(steps[k] as Callable).call(true); await _frames(10)
		var r := await _quick()
		(steps[k] as Callable).call(false); await _frames(4)
		print("  SPLIT %-24s gpu %+.2f ms, %5d draws, %5dk prims" % [k, r.x - ref, r.y, r.z])

func _quick() -> Vector3:
	var v := get_viewport().get_viewport_rid(); var t := 0.0
	await _frames(6)
	for i in 24: await get_tree().process_frame; t += RenderingServer.viewport_get_measured_render_time_gpu(v)
	return Vector3(t / 24.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)

## Swims along the points at `speed` m/s and reports every frame longer than the probe's limit.
func _swim(label: String, pts: PackedVector3Array, speed := 5.0) -> void:
	_view(pts[0], pts[1]); p.set_lamp(true); p.suit.helmet = true
	await _settle(); await _frames(60)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	probe.adopt(); await _frames(4); probe.watch(true)
	Engine.max_fps = 60
	var i := 0; var at := pts[0]; var t0 := Time.get_ticks_usec(); var started := t0; var where := {}
	while i < pts.size() - 1 and Time.get_ticks_usec() - started < 60000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); var step := minf((now - t0) / 1000000.0, 0.1) * speed; t0 = now
		var to := pts[i + 1]; var left := at.distance_to(to)
		at = to if left <= step else at.move_toward(to, step)
		if left <= step: i += 1
		p.global_position = at
		if left > 0.5: _aim(at, to)
		if not where.has(probe.hitches.size()): where[probe.hitches.size()] = at
	probe.watch(false); Engine.max_fps = 0; probe.release()
	var w: Array = Array(probe.walls); w.sort()
	var over: int = probe.hitches.filter(func(h: Array) -> bool: return h[0] - h[5] > 50.0).size()
	print("SWIM %s: %d frames, median %.1f ms, p99 %.1f, worst %.1f, over 40 ms: %d, over 50 ms without the waiting: %d" % [label, w.size(), w[w.size() / 2], w[int(w.size() * 0.99)], w[-1], probe.hitches.size(), over])
	var gl: Array = Array(probe.gpus); gl.sort()
	print("SWIM %s: gpu median %.1f ms, p95 %.1f, p99 %.1f, worst %.1f" % [label, gl[gl.size() / 2], gl[int(gl.size() * 0.95)], gl[int(gl.size() * 0.99)], gl[-1]])
	T.check(gl[int(gl.size() * 0.99)] < 16.6, "%s: 99 of 100 frames under 16.6 ms of GPU on the way in" % label)
	for h: Array in probe.hitches.slice(0, 14): print("  HITCH %.0f ms (main %.0f, render cpu %.0f, waiting for a core %.0f, pipelines %d, gpu %.0f): %s" % [h[0], h[2], h[3], h[5], h[6], h[7], h[1]])
	T.check(over == 0, "%s: no frame over 50 ms on the way in (%d)" % [label, over])
	await T.shot(DIR + "swim_%s.png" % label, 2)
	p.process_mode = Node.PROCESS_MODE_INHERIT

func _town_on(city: Node) -> void:
	city.live(0.5)
	if city.has_method("set_bore"): city.set_bore(true)
	for st: String in ["bearing", "exciter", "windings"]: city.fixed[st] = true
	if city.street_cable(): city.structure.break_line(city.street_cable().uid, false)
	for d: Device in city.structure.devices.values():
		if d.def_id.contains("breaker") and d.has_method("throw_switch"): d.throw_switch(true)
	for i in 400: Sim.step(Defs.SIM_DT)
	for i in 4: city.live(0.5)
	print("PERF Haldane: %s buildings lit" % str(city.lit_count()))

func _pick(k: String) -> bool:
	var want := OS.get_environment("PERF_STOPS")
	return want == "" or k in want.split(",")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	Game.seed_ = 1337
	var t_load := Time.get_ticks_msec()
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	print("PERF game scene ready in %d ms" % (Time.get_ticks_msec() - t_load))
	probe = Probe.new(); add_child(probe)
	p = Game.player; p.physio = Well.new()
	await _frames(10); print("PERF 10 frames in at %d ms" % (Time.get_ticks_msec() - t_load))
	_tier("hybrid"); await _frames(140)
	print("PERF boot rss %d MB" % Probe.rss_mb())
	var lander := Vector3(Sim.base.xform.origin.x + 3.0, Sim.base.xform.origin.y + 2.0, Sim.base.xform.origin.z + 3.0)
	var v: Vector3 = WorldGen.vents()[0]
	if _pick("spawn"): await _stop("spawn", p.global_position, p.global_position - p.global_basis.z, false, false)
	if _pick("pool"):
		var c := Structure.cell_center(Vector3i(0, 1, 0))
		await _stop("pool", Sim.base.to_world(c + Vector3(1.05, 0.45, 0.95)) - EYE, Sim.base.to_world(c + Vector3(-0.5, -1.25, -0.45)) - EYE, false, false)
		print("  planar: ", load("res://render/planar/planar_reflector.gd").stats())
	if _pick("lander"): await _stop("lander", lander + Vector3(9, 2, 12), lander)
	if _pick("slope"): await _stop("slope", Vector3(30, WorldGen.height(30, 330) + 6.0, 330), Vector3(40, WorldGen.height(40, 380) + 2.0, 380))
	if _pick("vents"): await _stop("vents", v + Vector3(14, 7, 14), v + Vector3(0, 3, 0))
	if _pick("poi") and Game.sys("pois"):
		var list: Array = Game.sys("pois").list(); var best: Dictionary = list[0]; var most := -1        # the find with the most finds round it
		for a: Dictionary in list:
			var n := list.filter(func(b: Dictionary) -> bool: return (a.pos as Vector3).distance_to(b.pos) < 150.0).size()
			if n > most: most = n; best = a
		print("PERF poi field: %s with %d finds within 150 m" % [best.id, most])
		await _stop("poi", best.pos + Vector3(11, 6, 11), best.pos + Vector3(0, 1, 0))
		var ship: Dictionary = Game.sys("pois").find("dive_ship_0")
		if not ship.is_empty(): await _stop("poi_ship", ship.pos + Vector3(18, 9, 18), ship.pos + Vector3(0, 2, 0))
	var sink := WorldGen.cave("sink"); var tubes := WorldGen.cave("tubes")
	var r: PackedVector3Array = sink.route; var dm: Vector3 = sink.spots.line_dir
	if _pick("sink"):
		await _stop("sink_shaft", sink.pos - dm * 2.0 + Vector3(0, 4, 0), sink.pos + dm * 2.0 + Vector3(0, -40, 0))
		await _stop("sink_gallery", r[6] + Vector3(0, 0.6, 0) - EYE, r[8] - EYE)
	if _pick("tubes"): await _stop("tubes", (tubes.route as PackedVector3Array)[5] - EYE, (tubes.route as PackedVector3Array)[6] - EYE)
	var sites := Game.sys("sites")
	if sites and sites.has_method("list"):
		for s in sites.list():
			if String(s.id).to_lower().contains("kestrel") and _pick("kestrel"): await _stop("kestrel", s.pos + Vector3(22, 10, 22), s.pos + Vector3(0, 4, 0))
	var city: Node = sites.site("city") if sites and sites.has_method("site") else null
	if city and (_pick("town") or _pick("town_in")):
		var st: Structure = city.structure
		_town_on(city)
		var box := AABB(st.to_world(Structure.cell_center(st.cell_comp.keys()[0])), Vector3.ZERO)
		for c: Vector3i in st.cell_comp: box = box.expand(st.to_world(Structure.cell_center(c)))
		var mid := box.get_center(); var west := mid + Vector3(-(box.size.x * 0.5 + 25.0), 0, box.size.z * 0.4); west.y = maxf(mid.y + 9.0, WorldGen.height(west.x, west.z) + 5.0)
		if _pick("town"): await _stop("town", west, mid)
		if _pick("town_in"):
			await _stop("town_mid", mid + Vector3(0, 7.0, 0), mid + Vector3(30, 0, 4))
			await _stop("town_street", mid + Vector3(-6.0, 3.0, 0), mid + Vector3(30, 1, 4))
	for k in OS.get_environment("PERF_SWIM").split(",", false):
		_tier("hybrid"); await _frames(20)
		match k:
			"pool":                                                           # up through the lander's moon pool and round the room
				var c := Structure.cell_center(Vector3i(0, 1, 0)); var b0 := Sim.base
				await _swim("pool", PackedVector3Array([b0.to_world(c + Vector3(-9, -3.4, 8)), b0.to_world(c + Vector3(0, -3.6, 0)), b0.to_world(c + Vector3(0, -1.6, 0)), b0.to_world(c + Vector3(3, -1.2, 0))]), 2.0)
			"sink":
				var pts := PackedVector3Array([sink.pos - dm * 45.0 + Vector3(0, 14, 0), sink.pos - dm * 8.0 + Vector3(0, 6, 0), sink.pos + Vector3(0, -4, 0)])
				for q in mini(r.size(), 9): if r[q].y < sink.pos.y - 5.0: pts.append(r[q])
				await _swim("sink", pts)
			"town":
				if city == null: continue
				var m2: Vector3 = city.pos
				_town_on(city)                                                # lit, the dearest it gets
				await _swim("town", PackedVector3Array([m2 + Vector3(-190, 30, 40), m2 + Vector3(-45, 12, 10), m2 + Vector3(0, 9, 0), m2 + Vector3(30, 8, 0)]), 7.0)
			"poi":
				var e: Dictionary = Game.sys("pois").find("dive_ship_0"); var q0: Vector3 = e.pos
				var from := q0 + Vector3(-150, 0, -60); from.y = WorldGen.height(from.x, from.z) + 8.0; from.y = maxf(from.y, q0.y + 8.0)
				await _swim("poi", PackedVector3Array([from, q0 + Vector3(-12, 8, -8), q0 + Vector3(16, 9, 12)]), 7.0)
			"shelf":                                                          # along the seabed from the lander, nothing special there
				var a := Sim.base.xform.origin + Vector3(10, 4, 10); var b := Vector3(40, WorldGen.height(40, 160) + 5.0, 160); var c2 := Vector3(30, WorldGen.height(30, 300) + 5.0, 300)
				await _swim("shelf", PackedVector3Array([a, b, c2]), 7.0)
	if _pick("base_in") or _pick("base_out"):
		var t0 := Time.get_ticks_msec()
		var info: Dictionary = BigBase.build(Sim.base)
		print("PERF base built in %d ms: %s" % [Time.get_ticks_msec() - t0, info])
		t0 = Time.get_ticks_msec(); await _frames(1)
		print("PERF first frame after building %d ms" % (Time.get_ticks_msec() - t0))
		var s := Sim.base
		var room := BigBase.LO + Vector3i(2, 0, 0)
		if _pick("base_in"): await _stop("base_in", s.to_world(Structure.cell_center(room) + Vector3(0.6, 0.4, 1.6)) - EYE, s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0)) + Vector3(0, -1.2, 0)) - EYE, false, false)
		if _pick("base_out"): await _stop("base_out", s.to_world(Structure.cell_center(BigBase.LO + Vector3i(5, 1, 12))), s.to_world(Structure.cell_center(BigBase.LO + Vector3i(5, 0, 3))))
	var steps := 0; var t1 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t1 < 300000: Sim.step(Defs.SIM_DT); steps += 1
	print("PERF Sim.step: %.3f ms" % ((Time.get_ticks_usec() - t1) / 1000.0 / steps))
	print("TABLE stop/tier           gpu    max    cpu    draws   prims  vram   rss")
	for o: Dictionary in results:
		print("TABLE %-22s %5.1f  %5.1f  %5.1f  %6d  %5dk  %4d  %4d" % [o.label, o.render_gpu, o.gpu_max, o.cpu_avg, o.draws, o.prims / 1000.0, o.vram_mb, o.rss_mb])
		var most := 10.0 if String(o.label).ends_with("medium") else 16.6
		T.check(o.render_gpu < most, "%s: %.1f ms of GPU, under %.1f" % [o.label, o.render_gpu, most])
		T.check(o.vram_mb < 3000.0, "%s: %d MB of VRAM, under 3000" % [o.label, o.vram_mb])
