extends Node
## Room reflection probes in the real game, rendered on the GPU. Pictures go to user://shots/probes/:
##   lander_*      the starter lander from inside: probes on and off, its lamp off, the diver's lamp kept out of the probe
##   rooms_*       a two-room base beside it, one lamp on and one off, seen through the door, probes on and off
##   pool_*        the moon pool from the lander
##   perf          GPU ms per quality tier in the big base (prints PERF lines)
##   costs, split  what each option costs, where the frame goes
## PP_PROBE_SHOTS="lander,rooms,pool,perf" picks parts; PP_SKIP="rt,pois" leaves systems out.
var T
const DIR := "user://shots/probes/"
const Probe := preload("res://tests/perf_probe.gd")
const BigBase := preload("res://tests/perf_base.gd")
const V := preload("res://build/structure_view.gd")
var probes: Node
var env: Node
var p: Node3D
var g: Node
var _skip: PackedStringArray

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(pos: Vector3, look: Vector3) -> void:
	p.teleport(pos - Vector3(0, 1.62, 0))
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

## Mean linear brightness of a part of the screen (fractions of width and height).
func _mean(r: Rect2) -> float:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width(); var h := img.get_height(); var sum := 0.0; var n := 0
	for y in range(int(r.position.y * h), int(r.end.y * h), 4):
		for x in range(int(r.position.x * w), int(r.end.x * w), 4):
			var c := img.get_pixel(x, y); sum += c.r * 0.3 + c.g * 0.59 + c.b * 0.11; n += 1
	return sum / maxf(n, 1.0)

func _settle(n := 90) -> void:
	await _frames(n)

func _snap(name_: String) -> void:
	await T.shot(DIR + name_ + ".png", 4)

func _strip(n: Node) -> void:
	if n.get_parent() == g and String(n.name).to_lower() in _skip: n.set_script(null)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	Game.seed_ = 1337
	_skip = OS.get_environment("PP_SKIP").split(",", false)          # systems to leave out, e.g. rt: the test runner's memory cap is tight
	if not _skip.is_empty(): get_tree().node_added.connect(_strip)
	g = load("res://main/game.tscn").instantiate(); add_child(g)
	if get_tree().node_added.is_connected(_strip): get_tree().node_added.disconnect(_strip)
	await _frames(60)
	probes = Game.sys("probes"); env = Game.env; p = Game.player
	T.check(probes != null and env != null and p != null, "the game has probes, a sea and a diver")
	if probes == null or env == null or p == null: g.queue_free(); return
	var ui := Game.sys("ui")
	if ui and "visible" in ui: ui.set("visible", false)
	Sim.time = (0.45 - 0.33) * Defs.DAY_LENGTH                                  # late morning
	Settings.put("video/quality", "high"); Settings.set_preset("high"); Settings.apply_world(); Settings.apply_video()
	p.set_lamp(false)
	var want := OS.get_environment("PP_PROBE_SHOTS")
	for n in ["lander", "rooms", "pool", "perf", "costs", "split", "shadows", "page"]:
		if want != "" and not n in want.split(","): continue
		await call("_" + n)
	g.queue_free(); await _frames(3)

# ------------------------------------------------------------------------------------------------- the lander
func _lander() -> void:
	var s := Sim.base
	var eye := s.to_world(Structure.cell_center(Vector3i(2, 1, 0)) + Vector3(0.75, 0.35, 0.45))
	var look := s.to_world(Structure.cell_center(Vector3i(0, 1, 0)) + Vector3(-0.6, -0.25, -0.35))
	_view(eye, look); await _settle(150)
	var st: Dictionary = probes.stats()
	T.check(st.live >= 1 and st.boxes >= 1, "the lander has a probe (%s)" % str(st))
	var list: Array = probes.probes_of(s)
	T.check(list.size() == 1 and list[0].interior and list[0].box_projection, "one interior, box-projected probe for the one room")
	if list.size() > 0:
		var pr: ReflectionProbe = list[0]
		T.near(pr.size.x, 7.5 + 2 * probes.PAD, 0.01, "the box fits the three cells")
		T.check(pr.get_parent() == s.body, "the probe rides on the structure's view")
	await _snap("lander_probes_on")
	var on_wall := _mean(Rect2(0.05, 0.15, 0.25, 0.5))
	probes.set_enabled(false); await _settle(20); await _snap("lander_probes_off")
	var off_wall := _mean(Rect2(0.05, 0.15, 0.25, 0.5))
	print("PROBE lander wall brightness: probes on %.3f, off %.3f" % [on_wall, off_wall])
	T.check(absf(on_wall - off_wall) > 0.005, "the probe changes how the room is lit (%.3f vs %.3f)" % [on_wall, off_wall])
	probes.set_enabled(true); await _settle(120)
	# the room's own lamp: the probe is captured again when it switches
	var lamp: Device = null
	for d: Device in s.devices.values():
		if d.def_id == "light_ceiling": lamp = d
	T.check(lamp != null, "the lander has its lamp")
	if lamp == null: return
	var before: int = probes.captures
	probes.set_process(false); lamp.on = false; await _settle(40)            # stale: the probe still remembers the lamp
	await _snap("lander_lamp_off_stale")
	var stale := _mean(Rect2(0.3, 0.05, 0.4, 0.3))
	probes.set_process(true); await _settle(120)
	await _snap("lander_lamp_off")
	var fresh := _mean(Rect2(0.3, 0.05, 0.4, 0.3))
	print("PROBE lamp off: stale probe %.4f, captured again %.4f, captures %d -> %d" % [stale, fresh, before, probes.captures])
	T.check(probes.captures > before, "switching the lamp captures the probe again")
	T.check(fresh < stale * 0.97, "and the dark room loses the lamp's bounce (%.4f -> %.4f)" % [stale, fresh])
	lamp.on = true; await _settle(120)
	# the diver's lamp is on a layer the probes do not see: a capture with it on equals one with it off
	var lamp_ref: Light3D = p.get("lamp")
	T.check(lamp_ref != null and lamp_ref.layers & probes.CAMERA_ONLY != 0, "the diver's lamp is kept out of the probes")
	probes.refresh(s); await _settle(120)
	var plain := _mean(Rect2(0.3, 0.05, 0.4, 0.3))
	p.set_lamp(true); probes.refresh(s); await _settle(120); p.set_lamp(false); await _settle(6)
	var after := _mean(Rect2(0.3, 0.05, 0.4, 0.3))
	print("PROBE diver lamp during capture: without %.4f, with %.4f" % [plain, after])
	T.check(absf(after - plain) < maxf(plain * 0.05, 0.004), "a capture with the diver's lamp on looks like one without it (%.4f vs %.4f)" % [plain, after])

# ------------------------------------------------------------------------------------------------- two rooms
func _rooms() -> void:
	var at := Sim.base.to_world(Vector3(18.0, 0, -4.0))
	at.y = WorldGen.height(at.x, at.z) + 0.6
	var s := Sim.add_structure("base", "Probe test", Transform3D(Basis.IDENTITY, at))
	var a: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1)]
	var b: Array[Vector3i] = [Vector3i(2, 0, 0), Vector3i(3, 0, 0), Vector3i(2, 0, 1), Vector3i(3, 0, 1)]
	for room: Array[Vector3i] in [a, b]:
		for c in room:
			for d in Structure.DIRS:
				var n := c + d
				if room.has(n): continue
				var k := Structure.face_key(c, d)
				if s.panels.has(k): continue
				var t := "hull"
				if a.has(n) or b.has(n): t = "door" if c.z == 0 else "hull"
				elif d.z == 1 and c.x in [0, 3]: t = "window"
				s.set_panel(k, t)
	s.rebuild_compartments()
	for c in s.compartments: c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(at.y), c.volume, 293.0)
	var door := Structure.face_key(Vector3i(1, 0, 0), Vector3i(1, 0, 0)); s.set_open(door, true)
	var bat_a := BigBase._dev(s, "battery_small", Structure.face_key(Vector3i(0, 0, 0), Vector3i.DOWN), 1, -0.6, 0.9)
	var bat_b := BigBase._dev(s, "battery_small", Structure.face_key(Vector3i(3, 0, 0), Vector3i.DOWN), 1, -0.6, 0.9)
	var lamp_a := BigBase._dev(s, "light_ceiling", Structure.face_key(Vector3i(0, 0, 1), Vector3i.UP), -1, 0.0, 0.0)
	var lamp_b := BigBase._dev(s, "light_ceiling", Structure.face_key(Vector3i(3, 0, 1), Vector3i.UP), -1, 0.0, 0.0)
	BigBase._dev(s, "locker", Structure.face_key(Vector3i(1, 0, 1), Vector3i.DOWN), 1, 0.5, 0.6)
	BigBase._dev(s, "fabricator", Structure.face_key(Vector3i(2, 0, 1), Vector3i.DOWN), 1, 0.0, 0.2)
	BigBase._dev(s, "tank_gas", Structure.face_key(Vector3i(3, 0, 0), Vector3i.DOWN), 1, 0.5, -0.4)
	T.check(bat_a != null and lamp_a != null and lamp_b != null, "the test rooms have batteries and lamps")
	if lamp_a == null or lamp_b == null: return
	for e: Array in [[bat_a, lamp_a], [bat_b, lamp_b]]:
		(e[0] as Device).state.charge = 3.0e6; BigBase._link(s, "power", e[0], 0, e[1], 0)
	s.rebuild_nets()
	await _settle(30)
	var boxes: Array = probes.boxes_of(s)
	T.check(boxes.size() == 2, "two rooms, two probe boxes (%d)" % boxes.size())
	for bx in boxes:
		T.check(bx.hi.x - bx.lo.x < 5.0 + 2 * probes.PAD + 0.01, "each box keeps to its own room")
	var eye := s.to_world(Vector3(0.9, 1.55, 3.6)); var look := s.to_world(Vector3(8.2, 1.0, 1.0))
	_view(eye, look); await _settle(200)
	await _snap("rooms_both_on")
	lamp_b.on = false; await _settle(200)
	await _snap("rooms_a_on_b_off")
	var b_dark := _mean(Rect2(0.62, 0.2, 0.25, 0.45))
	probes.set_enabled(false); await _settle(20); await _snap("rooms_a_on_b_off_noprobes")
	probes.set_enabled(true); await _settle(160)
	lamp_b.on = true; lamp_a.on = false; await _settle(200)
	await _snap("rooms_a_off_b_on")
	var a_dark := _mean(Rect2(0.0, 0.2, 0.25, 0.45))
	print("PROBE rooms: B dark %.4f, A dark %.4f" % [b_dark, a_dark])
	# from inside B, looking back through the door: no seam on the floor at the door
	_view(s.to_world(Vector3(9.2, 1.55, 1.4)), s.to_world(Vector3(2.0, 0.3, 2.6))); lamp_a.on = true; await _settle(200)
	await _snap("rooms_back_through_door")
	# a change of shape: a third cell on room B cuts it again
	var n0: int = probes.boxes_of(s).size()
	s.set_panel(Structure.face_key(Vector3i(3, 0, 0), Vector3i(1, 0, 0)), "hull")
	s.rebuild_compartments(); await _settle(10)
	T.check(probes.boxes_of(s).size() == n0, "the rooms are cut again when they change (%d boxes)" % probes.boxes_of(s).size())
	Sim.remove_structure(s); await _settle(10)
	T.check(probes.boxes_of(s).is_empty(), "a removed structure loses its probes")

# ------------------------------------------------------------------------------------------------- the moon pool
func _pool() -> void:
	var s := Sim.base
	var eye := s.to_world(Structure.cell_center(Vector3i(0, 1, 0)) + Vector3(1.05, 0.45, 0.95))
	var look := s.to_world(Structure.cell_center(Vector3i(0, 1, 0)) + Vector3(-0.5, -1.25, -0.45))
	_view(eye, look); await _frames(8)
	p.process_mode = Node.PROCESS_MODE_DISABLED                 # stand still at the rim instead of dropping into the pool
	await _settle(150)
	await _snap("pool_from_lander")
	probes.set_enabled(false); await _settle(20); await _snap("pool_from_lander_noprobes"); probes.set_enabled(true); await _settle(60)
	p.process_mode = Node.PROCESS_MODE_INHERIT

# ------------------------------------------------------------------------------------------------- what each tier costs
func _perf() -> void:
	var probe: Node = Probe.new(); add_child(probe)
	BigBase.build(Sim.base)
	var s := Sim.base
	var room := BigBase.LO + Vector3i(2, 0, 0)
	var at := s.to_world(Structure.cell_center(room) + Vector3(0.6, 0.4, 1.6))
	var look := s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0)) + Vector3(0, -1.2, 0))
	_view(at, look); await _settle(200); _view(at, look)
	probe.adopt(); await _frames(10)
	var rt := Game.sys("rt")
	var tiers := [["low", "off"], ["medium", "screen"], ["high", "screen"], ["ultra", "screen"]]
	if rt and env.rt_ready(): tiers.append(["high", "hybrid"]); tiers.append(["ultra", "hybrid"])
	for e: Array in tiers:
		Settings.set_preset(e[0]); Settings.put("video/reflections", e[1]); Settings.apply_video(); Settings.apply_world()
		await _frames(90)
		var r: Dictionary = await probe.measure("tier %s, reflections %s" % [e[0], e[1]], 120)
		print("PERF tier %s/%s: gpu %.2f ms, cpu %.2f ms, probes %s, graphics %s" % [e[0], e[1], r.render_gpu, r.cpu_avg, str(probes.stats()), str(env.graphics())])
		if e[0] == "medium": T.check(r.render_gpu < 10.0, "medium stays under 10 ms of GPU in the big base (%.2f)" % r.render_gpu)
		if e[0] == "high": T.check(r.render_gpu < 16.6, "high with %s reflections stays under 16.6 ms (%.2f)" % [e[1], r.render_gpu])
		await _snap("perf_%s_%s" % e)
	Settings.set_preset("high"); Settings.put("video/reflections", "screen"); Settings.apply_video(); Settings.apply_world()
	probes.set_enabled(false); await _frames(60)
	var r0: Dictionary = await probe.measure("high, probes off", 120)
	probes.set_enabled(true); await _frames(60)
	print("PERF probes off: gpu %.2f ms" % r0.render_gpu)
	probe.release()
	Settings.set_preset("high"); Settings.apply_world()

## What each option of the Graphics page costs on top of High (screen-space reflections), in the machine room of the big base.
func _costs() -> void:
	var probe: Node = Probe.new(); add_child(probe)
	if Sim.base and Sim.base.compartments.size() < 4: BigBase.build(Sim.base)
	var s := Sim.base
	var room := BigBase.LO + Vector3i(2, 0, 0)
	var at := s.to_world(Structure.cell_center(room) + Vector3(0.6, 0.4, 1.6))
	var look := s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0)) + Vector3(0, -1.2, 0))
	_view(at, look); await _settle(200); _view(at, look)
	probe.adopt(); await _frames(10)
	var base := {"video/reflections": "screen"}
	var cases := [["high at 100%", {"video/scale": 1.0}], ["high, reflections off", {"video/reflections": "off", "video/scale": 1.0}],
		["high, ao off", {"video/ao": "off", "video/scale": 1.0}], ["high, ao low", {"video/ao": "low", "video/scale": 1.0}], ["high, indirect on", {"video/indirect": true, "video/scale": 1.0}],
		["fsr1 77%", {"video/upscale": "fsr1", "video/scale": 0.77}], ["fsr1 67%", {"video/upscale": "fsr1", "video/scale": 0.67}],
		["fsr2 77%", {"video/upscale": "fsr2", "video/scale": 0.77}], ["fsr2 67%", {"video/upscale": "fsr2", "video/scale": 0.67}],
		["fsr2 50%", {"video/upscale": "fsr2", "video/scale": 0.5}]]
	if env.rt_ready(): cases.append_array([["hybrid 100%", {"video/reflections": "hybrid", "video/scale": 1.0}], ["hybrid fsr1 77%", {"video/reflections": "hybrid", "video/scale": 0.77}], ["hybrid fsr2 67%", {"video/reflections": "hybrid", "video/upscale": "fsr2", "video/scale": 0.67}]])
	var ref := 0.0
	for e: Array in cases:
		Settings.set_preset("high")
		for k: String in base: Settings.put(k, base[k])
		for k: String in e[1]: Settings.put(k, e[1][k])
		Settings.apply_video(); Settings.apply_world()
		await _frames(45)
		var r: Dictionary = await probe.measure(e[0], 90)
		if ref == 0.0: ref = r.render_gpu
		print("COST %s: gpu %.2f ms (%+.2f against the first)" % [e[0], r.render_gpu, r.render_gpu - ref])
		if OS.get_environment("PP_PROBE_PICS") == "1": await _snap("cost_" + String(e[0]).replace(" ", "_").replace(",", "").replace("%", ""))
	probe.release()
	Settings.set_preset("high"); Settings.apply_video(); Settings.apply_world()

## Where the frame goes in the machine room of the big base: High, then things taken away.
func _split() -> void:
	var probe: Node = Probe.new(); add_child(probe)
	if Sim.base and Sim.base.compartments.size() < 4: BigBase.build(Sim.base)
	var s := Sim.base
	var room := BigBase.LO + Vector3i(2, 0, 0)
	var at := s.to_world(Structure.cell_center(room) + Vector3(0.6, 0.4, 1.6))
	var look := s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0)) + Vector3(0, -1.2, 0))
	Settings.set_preset("high"); Settings.put("video/reflections", "screen"); Settings.apply_video(); Settings.apply_world()
	_view(at, look); await _settle(200); _view(at, look)
	probe.adopt(); await _frames(10)
	var ref: float = (await probe.measure("high", 60)).render_gpu
	print("SPLIT high: gpu %.2f ms" % ref)
	var e: Environment = env.environment
	var lamps: Array[Light3D] = []
	for l: Node in Game.sys("structures").find_children("*", "Light3D", true, false):
		if (l as Light3D).shadow_enabled: lamps.append(l)
	var steps := [
		["no lamp shadows", func(on: bool) -> void:
			for l in lamps: l.shadow_enabled = not on],
		["lamp shadow filter very low", func(on: bool) -> void: RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)],
		["lamp shadow filter hard", func(on: bool) -> void: RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if on else RenderingServer.SHADOW_QUALITY_SOFT_LOW)],
		["no sun shadow", func(on: bool) -> void: env.sun.shadow_enabled = not on],
		["no sun", func(on: bool) -> void: env.sun.visible = not on],
		["no SSR", func(on: bool) -> void: e.ssr_enabled = not on],
		["no SSAO", func(on: bool) -> void: e.ssao_enabled = not on],
		["no glow", func(on: bool) -> void: e.glow_enabled = not on],
		["no SMAA", func(on: bool) -> void: get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if on else Viewport.SCREEN_SPACE_AA_SMAA],
		["no sea pass", func(on: bool) -> void: env.get("_pass").visible = not on],
		["no terrain, flora, caves, sites", func(on: bool) -> void:
			for k: String in ["terrain", "flora", "caves", "sites", "pois"]:
				var n: Node = Game.sys(k)
				if n and "visible" in n: n.set("visible", not on)],
		["no water agent surfaces", func(on: bool) -> void:
			for n: Node in get_tree().root.find_children("*Water*", "MeshInstance3D", true, false): (n as Node3D).visible = not on],
		["coarse mesh detail", func(on: bool) -> void: get_viewport().mesh_lod_threshold = 4.0 if on else 1.0],
		["plain materials", func(on: bool) -> void: get_viewport().debug_draw = Viewport.DEBUG_DRAW_UNSHADED if on else Viewport.DEBUG_DRAW_DISABLED],
		["three quarter resolution", func(on: bool) -> void: get_viewport().scaling_3d_scale = 0.77 if on else 1.0],
		["no wall culling", func(on: bool) -> void: get_viewport().use_occlusion_culling = not on],
		["nothing", func(_on: bool) -> void: pass],
	]
	for st: Array in steps:
		(st[1] as Callable).call(true); await _frames(30)
		var r: Dictionary = await probe.measure(st[0], 60)
		(st[1] as Callable).call(false); await _frames(10)
		print("SPLIT %s: gpu %.2f ms (%+.2f), prims %dk, draws %d" % [st[0], r.render_gpu, r.render_gpu - ref, r.prims / 1000.0, r.draws])
	probe.release()

## Lamp shadows must stay cached: triangles drawn with different numbers of casting lamps, and what moves in their reach.
func _shadows() -> void:
	var probe: Node = Probe.new(); add_child(probe)
	if Sim.base and Sim.base.compartments.size() < 4: BigBase.build(Sim.base)
	var s := Sim.base
	var room := BigBase.LO + Vector3i(2, 0, 0)
	var at := s.to_world(Structure.cell_center(room) + Vector3(0.6, 0.4, 1.6))
	var look := s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0)) + Vector3(0, -1.2, 0))
	_view(at, look); await _settle(200); _view(at, look)
	probe.adopt(); await _frames(10)
	Settings.set_preset("high"); Settings.put("video/reflections", "screen"); Settings.apply_video(); Settings.apply_world(); await _frames(60)
	for q: String in ["low", "medium", "high", "ultra"]:
		probes.quality = q; await _frames(40)
		var r: Dictionary = await probe.measure(q, 60)
		print("SHADOW %d lamps cast: %dk triangles, %d draws, gpu %.2f ms" % [probes._casting.size(), r.prims / 1000.0, r.draws, r.render_gpu])
	probe.release()
	var m: Node = load("res://tests/shot_perf_base.gd").new(); add_child(m)
	m._movers(); await _frames(10); m._movers(); m.queue_free()

## The graphics page of the settings, and the lander from the sea for the outdoor side of the same options.
func _page() -> void:
	var s := Sim.base
	_view(s.to_world(Vector3(-7.0, 3.0, 9.0)), s.to_world(Vector3(3.5, 2.5, 1.2))); p.process_mode = Node.PROCESS_MODE_DISABLED
	await _settle(150); await _snap("outside"); p.process_mode = Node.PROCESS_MODE_INHERIT
	var ui := Game.sys("ui"); ui.set("visible", true)
	ui.call("open", "settings", {"page": "graphics"}); await _settle(60); await _snap("settings_graphics")
	var sc := ui.find_children("*", "ScrollContainer", true, false)
	for c: ScrollContainer in sc: c.scroll_vertical = 9999
	await _settle(10); await _snap("settings_graphics_2"); ui.call("close_all"); ui.set("visible", false)
