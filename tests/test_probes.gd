extends Node3D
## Room reflection probes without rendering: one box per room (or a few for an odd room), boxes follow the rooms when they change,
## the cap of live probes near the camera (nearest first), captures again on lamps, machines and water, probes riding on a sub;
## the graphics settings round trip; and the sea's graphics API: tiers, reflections with and without a ray tracer, caves.
var T
var probes: Node
var man: Node
var cam: Camera3D
var s: Structure
const CFG := "user://test_probes_settings.cfg"

func run() -> void:
	WorldGen.setup(1337); Sim.reset(Vector3(0, -30, 0))
	man = load("res://build/structure_manager.gd").new(); add_child(man)
	probes = load("res://art/reflection_probes.gd").new(); add_child(probes)
	cam = Camera3D.new(); add_child(cam); cam.current = true; cam.position = Vector3(2.5, -28.5, 2.5)
	s = Sim.base
	await _rooms()
	await _cap()
	await _changes()
	await _sub()
	_settings()
	await _env()
	probes.queue_free(); man.queue_free(); cam.queue_free()
	await get_tree().process_frame
	Sim.reset(Vector3(0, -24, 0))

func _tick(n := 3) -> void:
	for i in n:
		for q: Structure in Sim.structures.values(): if q.body: q.body.flush()
		probes._slow_t = 0.0; probes._process(0.3)
	await get_tree().process_frame

## Seals a set of cells with hull plates (doors between `cells` and `door_to`), fills them with air.
func _room(st: Structure, cells: Array[Vector3i], door_to: Array[Vector3i] = []) -> void:
	for c in cells:
		for d in Structure.DIRS:
			if cells.has(c + d): continue
			var k := Structure.face_key(c, d)
			if st.panels.has(k): continue
			st.set_panel(k, "door" if door_to.has(c + d) and d.y == 0 else "hull")
	st.rebuild_compartments()
	for comp in st.compartments: comp.water = 0.0

static func _cells(lo: Vector3i, hi: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1): out.append(Vector3i(x, y, z))
	return out

func _rooms() -> void:
	var a := _cells(Vector3i(0, 0, 0), Vector3i(1, 0, 1)); var b := _cells(Vector3i(2, 0, 0), Vector3i(3, 0, 1))
	_room(s, a, b); _room(s, b, a)
	var l: Array[Vector3i] = [Vector3i(0, 0, 4), Vector3i(1, 0, 4), Vector3i(2, 0, 4), Vector3i(0, 0, 5), Vector3i(0, 0, 6)]     # an L
	_room(s, l)
	await _tick()
	T.check(s.compartments.size() == 3, "three rooms (%d)" % s.compartments.size())
	var boxes: Array = probes.boxes_of(s)
	T.check(boxes.size() == 4, "two square rooms get a box each, the L gets two (%d)" % boxes.size())
	var room_a: Compartment = s.cell_comp[Vector3i(0, 0, 0)]
	for bx in boxes:
		if bx.comp == room_a:
			T.check(bx.lo.is_equal_approx(Vector3.ONE * -probes.PAD) and bx.hi.is_equal_approx(Vector3(5, 2.5, 5) + Vector3.ONE * probes.PAD), "box of room A fits its cells (%s..%s)" % [bx.lo, bx.hi])
	var cover := 0
	for bx in boxes:
		if bx.comp == s.cell_comp[Vector3i(0, 0, 4)]: cover += bx.cells
	T.check(cover == 5, "the L is covered cell for cell (%d)" % cover)
	for bx in boxes:
		for c: Vector3i in s.cell_comp:
			if s.cell_comp[c] != bx.comp and bx.contains(Structure.cell_center(c)): T.check(false, "a box reaches into another room at %s" % c)
	for i in 30: await _tick(1)
	var st: Dictionary = probes.stats()
	T.check(st.live == 4 and st.queued == 0, "all four probes made, staggered over a few frames (%s)" % str(st))
	var list: Array = probes.probes_of(s)
	var ok := list.size() == 4
	for pr: ReflectionProbe in list:
		ok = ok and pr.interior and pr.box_projection and pr.update_mode == ReflectionProbe.UPDATE_ONCE and pr.ambient_mode == ReflectionProbe.AMBIENT_ENVIRONMENT
		ok = ok and pr.cull_mask & probes.CAMERA_ONLY == 0 and pr.cull_mask & Defs.R_LIFE == 0 and pr.get_parent() == s.body
	T.check(ok, "probes are interior, box-projected, captured once, light the room, never see the camera-only layer or life, and sit on the view")
	T.check(probes.covered(s.to_world(Vector3(1.0, 1.0, 1.0))) and not probes.covered(s.to_world(Vector3(1.0, 1.0, -3.0))), "covered() knows inside from outside")

func _cap() -> void:
	probes.set_quality("low")
	var cap: int = probes.QUALITY["low"].cap
	for i in 8: _room(s, _cells(Vector3i(10 + i * 2, 0, 0), Vector3i(10 + i * 2, 0, 0)))      # a row of single-cell rooms going east
	for i in 40: await _tick(1)
	var st: Dictionary = probes.stats()
	T.check(st.live == cap and st.boxes == 12, "never more live probes than the cap (%s)" % str(st))
	var far := 0.0; var live_far := 0.0
	for bx in probes.boxes_of(s):
		if bx.node: live_far = maxf(live_far, bx.d2)
		else: far = maxf(far, bx.d2)
	T.check(live_far <= far, "the nearest rooms hold the probes (%.0f <= %.0f)" % [live_far, far])
	var home = null
	for bx in probes.boxes_of(s):
		if bx.contains(Vector3(1, 1, 1)): home = bx
	T.check(home != null and home.node != null, "the room the camera is in holds a probe")
	cam.position = s.to_world(Vector3(60, 1.5, 1.25))                                  # walk to the far end of the row
	for i in 40: await _tick(1)
	var east := 0
	for bx in probes.boxes_of(s):
		if bx.node and bx.lo.x > 30.0: east += 1
	T.check(east >= 4 and probes.stats().live == cap, "walking away gives the slots to the rooms ahead (%d east)" % east)
	T.check(home != null and home.node == null, "the room left behind gave its slot up")
	cam.position = Vector3(2.5, -28.5, 2.5)
	probes.set_quality("high")
	for i in 40: await _tick(1)

func _changes() -> void:
	var room_a: Compartment = s.cell_comp[Vector3i(0, 0, 0)]
	# solid plates hide what is behind them, doors and holes do not
	var solid := func() -> int: return ((probes._walls[s] as OccluderInstance3D).occluder as ArrayOccluder3D).vertices.size() / 4
	var plates := 0
	for q: Panel3 in s.panels.values(): if q.type == "hull": plates += 1
	T.check(probes._walls.has(s) and solid.call() == plates, "every hull plate hides what is behind it, no door does (%d)" % plates)
	var hole := Structure.face_key(Vector3i(0, 0, 0), Vector3i(0, 0, -1)); s.damage_panel(hole, 0.7); await _tick(1)
	T.check(solid.call() == plates - 1, "a plate with a leak lets the eye through")
	s.panels[hole].hp = 1.0; s.panel_changed.emit(hole); await _tick(1)
	T.check(solid.call() == plates, "a mended one does not")
	# a lamp in room A: under the view, so it counts; switching it captures the room again
	var o := OmniLight3D.new(); o.light_energy = 1.5; o.omni_range = 6.0; s.body.add_child(o); o.position = Vector3(2.5, 2.2, 2.5)
	await _tick(2)
	var box_a = null
	for bx in probes.boxes_of(s):
		if bx.comp == room_a: box_a = bx
	T.check(box_a != null and box_a.lights.has(o), "a lamp under the view belongs to its room's box")
	var loose := OmniLight3D.new(); add_child(loose); loose.global_position = s.to_world(Vector3(2.5, 2.0, 2.0)); await _tick(2)
	T.check(not box_a.lights.has(loose), "a loose light (a flare, the diver) does not")
	for i in 10: await _tick(1)
	var n0: int = probes.captures
	box_a.at = -100.0; o.visible = false
	for i in 12: await _tick(1)
	T.check(probes.captures > n0, "switching a lamp off captures the room again (%d -> %d)" % [n0, probes.captures])
	n0 = probes.captures; box_a.at = -100.0; o.visible = true; o.light_energy = 1.6
	for i in 12: await _tick(1)
	n0 = probes.captures; box_a.at = -100.0; o.light_energy = 0.3
	for i in 12: await _tick(1)
	T.check(probes.captures > n0, "a lamp dimming a lot does too")
	n0 = probes.captures; o.light_energy = 0.31
	for i in 12: await _tick(1)
	T.check(probes.captures == n0, "a flicker of a few percent does not")
	# room lamps: the nearest few cast shadows, or they would shine through their walls
	var row: Array[OmniLight3D] = []
	for i in 9:
		var r := OmniLight3D.new(); r.omni_range = 8.5; r.light_energy = 1.0; r.set_meta(&"room_lamp", true); s.body.add_child(r); r.position = Vector3(2.5 + i, 2.2, 2.5); row.append(r)
	await _tick(2)
	var cast := row.filter(func(r: OmniLight3D) -> bool: return r.shadow_enabled)
	T.check(cast.size() == probes.QUALITY["high"].lamps and cast[0] == row[0] and not row[8].shadow_enabled, "the nearest room lamps cast shadows, up to the cap (%d)" % cast.size())
	T.check(not o.shadow_enabled, "a lamp that is not a room lamp is left alone")
	for r in row: r.queue_free()
	for i in 12: await _tick(1)
	# water
	n0 = probes.captures; box_a.at = -100.0; room_a.water = room_a.volume * 0.5
	for i in 12: await _tick(1)
	T.check(probes.captures > n0, "flooding half way captures it again")
	n0 = probes.captures; room_a.water = room_a.volume * 0.52
	for i in 12: await _tick(1)
	T.check(probes.captures == n0, "a little more water does not")
	room_a.water = 0.0
	# too soon: a second change waits for the minimum gap
	n0 = probes.captures; box_a.at = probes._clock; o.visible = false; await _tick(2)
	T.check(probes.captures == n0, "a probe is not captured twice in a row")
	for i in 12: await _tick(1)
	T.check(probes.captures > n0, "but the change is not forgotten")
	# shape: room A grows by a cell, its box grows, the old probe goes
	var old_node: ReflectionProbe = box_a.node
	for x in 2:
		for i in 2: s.remove_panel(Structure.face_key(Vector3i(x, 0, 1), Vector3i(0, 0, 1)))     # the wall goes (a frame first, then nothing)
	_room(s, _cells(Vector3i(0, 0, 0), Vector3i(1, 0, 2)))
	for i in 30: await _tick(1)
	var grown := false
	for bx in probes.boxes_of(s):
		if bx.comp == s.cell_comp.get(Vector3i(0, 0, 0)) and is_equal_approx(bx.hi.z, 7.5 + probes.PAD): grown = bx.node != null
	T.check(grown, "a room that grows gets a box that fits")
	T.check(not is_instance_valid(old_node) or old_node.is_queued_for_deletion() or old_node.size.z > 7.0, "the old probe is gone")
	# a machine in a room captures it again
	n0 = probes.captures
	for bx in probes.boxes_of(s): bx.at = -100.0
	s.add_device("locker", load("res://build/structure_view.gd").mount(Structure.face_key(Vector3i(2, 0, 0), Vector3i.DOWN), 1, 0.0, 0.0))
	for i in 12: await _tick(1)
	T.check(probes.captures > n0, "a new machine captures its room again")
	o.queue_free(); loose.queue_free()
	probes.set_enabled(false); await _tick(2)
	T.check(probes.stats().live == 0, "switched off: no probes")
	probes.set_enabled(true)
	for i in 40: await _tick(1)
	T.check(probes.stats().live > 0, "switched on again: probes come back")

func _sub() -> void:
	var sub := Sim.add_structure("sub", "Probe sub", Transform3D(Basis(Vector3.UP, 0.6), Vector3(6, -27, 14)))
	_room(sub, _cells(Vector3i(0, 0, 0), Vector3i(1, 0, 0)))
	cam.position = sub.to_world(Vector3(2.5, 1.2, 1.25))
	for i in 40: await _tick(1)
	var list: Array = probes.probes_of(sub)
	T.check(list.size() == 1 and list[0].get_parent() == sub.body, "a sub's room has a probe on the sub's view")
	if list.size() == 1:
		var pr: ReflectionProbe = list[0]
		var was := pr.global_position
		sub.xform.origin += Vector3(5, 0, 0); sub.body.transform = sub.xform
		T.check(pr.global_position.distance_to(was + Vector3(5, 0, 0)) < 0.01, "and moves with it")
		T.check(pr.global_basis.z.is_equal_approx(sub.xform.basis.z), "turned the way the sub is")
	Sim.remove_structure(sub)
	for i in 4: await _tick(1)
	T.check(probes.boxes_of(sub).is_empty() and probes.probes_of(sub).is_empty(), "a removed sub takes its probes along")
	Sim.reset(Vector3(0, -30, 0)); await _tick(3)
	T.check(probes.stats().boxes == 0, "a new world forgets the old rooms")

func _settings() -> void:
	var keep := Settings.path
	Settings.path = CFG; DirAccess.remove_absolute(CFG); Settings.load()
	T.check(Settings.value("video/quality") == "high" and Settings.value("video/reflections") == "auto", "defaults: high, automatic reflections")
	T.check(Settings.preset_matches(), "the defaults are the high preset")
	Settings.set_preset("ultra")
	T.check(Settings.value("video/indirect") == true and Settings.preset_matches(), "ultra turns indirect light on")
	Settings.put("video/reflections", "screen"); Settings.put("video/aa", "taa"); Settings.put("video/upscale", "fsr2"); Settings.put("video/scale", 0.75)
	T.check(not Settings.preset_matches(), "a changed detail no longer matches the preset")
	T.check(Settings.save(), "settings write")
	Settings.load()
	T.check(Settings.value("video/quality") == "ultra" and Settings.value("video/reflections") == "screen" and Settings.value("video/aa") == "taa" and Settings.value("video/upscale") == "fsr2", "graphics settings come back")
	T.near(float(Settings.value("video/scale")), 0.75, 0.001, "render scale comes back")
	var vp := SubViewport.new(); add_child(vp)
	Settings.apply_picture(vp)
	T.check(vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and not vp.use_taa and vp.msaa_3d == Viewport.MSAA_DISABLED, "FSR 2 does its own smoothing")
	Settings.put("video/upscale", "off"); Settings.put("video/aa", "msaa4"); Settings.apply_picture(vp)
	T.check(vp.msaa_3d == Viewport.MSAA_4X and vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "MSAA without upscaling")
	Settings.put("video/aa", "smaa"); Settings.apply_picture(vp)
	T.check(vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA and vp.msaa_3d == Viewport.MSAA_DISABLED, "SMAA")
	vp.queue_free()
	Settings.reset("graphics")
	T.check(Settings.value("video/quality") == "high" and Settings.value("video/aa") == "smaa" and Settings.preset_matches(), "back to defaults")
	# an old file wrote medium without anybody choosing it; a new one keeps what was chosen
	var c := ConfigFile.new(); c.set_value("video", "quality", "medium"); c.save(CFG); Settings.load()
	T.check(Settings.value("video/quality") == "high", "an old file's medium becomes the new default")
	T.near(float(Settings.value("video/scale")), Settings.PRESETS["high"]["video/scale"], 0.001, "and takes that preset's render scale")
	c.set_value("video", "graphics", 3); c.set_value("video", "reflections", "sideways"); c.save(CFG); Settings.load()
	T.check(Settings.value("video/quality") == "medium" and Settings.value("video/reflections") == "auto", "a chosen medium stays, nonsense falls back")
	T.check(Settings.rt_reason() != "" or Settings.rt_supported(), "ray tracing is either available or says why not (%s)" % Settings.rt_reason())
	DirAccess.remove_absolute(CFG); Settings.path = keep; Settings.load()

## The sea's graphics API, with a stand-in game world so that Game.sys finds a ray tracer and a cave.
func _env() -> void:
	var env: Node = load("res://world/sea_env.gd").new(); add_child(env)
	for q in ["low", "medium", "high", "ultra"]:
		env.set_quality(q); env._process(0.05)
		T.check(env.quality == q and env.environment.ssr_max_steps == env.QUALITY[q].ssr, "%s sets its SSR steps" % q)
	T.check(env.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "ultra has four shadow splits")
	T.check(env._pass.layers == env.CAMERA_ONLY and env.sun.layers == env.CAMERA_ONLY and env._snow.layers == env.CAMERA_ONLY, "the sea pass, the snow and the sun are camera-only")
	env.set_ao("low"); T.check(env.environment.ssao_enabled, "low is a light SSAO")
	env.set_ao("off"); T.check(not env.environment.ssao_enabled, "off is off")
	env.set_ao("high"); T.check(env.environment.ssao_enabled, "high is on")
	var bulb := OmniLight3D.new(); bulb.light_size = 0.12; bulb.shadow_enabled = true; add_child(bulb)
	env.set_quality("high"); env._slow_t = 0.0; env._process(0.05); T.check(bulb.light_size == 0.0, "high does not pay for soft lamp shadows")
	env.set_quality("ultra"); env._slow_t = 0.0; env._process(0.05); T.near(bulb.light_size, 0.12, 0.001, "ultra gives them back")
	bulb.queue_free()
	env.set_indirect(true); T.check(env.environment.ssil_enabled, "indirect light is SSIL")
	env.set_volumetric("low"); T.check(int(env._sea.get_shader_parameter("shaft_steps")) == 0, "low volumetric light has no sunbeams")
	env.set_volumetric("high"); T.check(int(env._sea.get_shader_parameter("lamp_steps")) == 8, "high has eight steps a beam")
	# no ray tracer: hybrid runs as screen space
	env.set_reflections("hybrid"); T.check(env.reflections_now == "screen", "hybrid without a ray tracer runs as screen space")
	env.set_reflections("nonsense"); T.check(env.reflections == "screen", "unknown mode falls back")
	# a stand-in world with a ray tracer and a cave
	var world := _stub("extends Node3D\nvar sys := {}\n")
	var rt := _stub("extends Node\nvar mode := -1\nvar ok := true\nfunc supported() -> bool: return ok\nfunc set_mode(m: int) -> void: mode = m\n")
	var caves := _stub("extends Node\nvar on := false\nfunc inside(p: Vector3) -> bool: return on and p.y < -40.0\n")
	world.set("sys", {"rt": rt, "caves": caves}); add_child(world)
	var was_world := Game.world; Game.world = world
	env.set_reflections("hybrid")
	T.check(env.reflections_now == "hybrid" and rt.get("mode") == 1, "hybrid switches the ray tracer on")
	env.set_reflections("off")
	T.check(env.reflections_now == "off" and rt.get("mode") == 0 and not env.environment.ssr_enabled, "off switches everything off")
	rt.set("ok", false); env.set_reflections("auto")
	T.check(env.reflections_now == "screen" and rt.get("mode") == 0, "auto without a working ray tracer is screen space")
	rt.set("ok", true); env.set_reflections("auto")
	T.check(env.reflections_now == "hybrid" and env._watch_t > 0.0, "auto with one runs hybrid and watches the frame time")
	env._watch_t = 0.5; env._watch_ms = 22.0 * 40; env._watch_n = 40; env._watch_budget(1.0)
	T.check(env.reflections_now == "screen" and rt.get("mode") == 0, "a frame over budget gives ray tracing up")
	# SSR rests far from any hull
	env._hull_near = 100.0; env._apply_light(); env.set_reflections("screen")
	T.check(not env.environment.ssr_enabled, "no SSR out in open water")
	env._hull_near = 5.0; env._apply_light()
	T.check(env.environment.ssr_enabled, "SSR near a hull")
	# caves: daylight goes, lamps stay
	Sim.time = 0.17 * Defs.DAY_LENGTH
	cam.position = Vector3(0, -45, 0); env._slow_t = 0.0
	for i in 40: env._process(0.1)
	var sun_open: float = env.sun.light_energy; var amb_open: float = env.environment.ambient_light_energy
	var exp_open: float = env.environment.tonemap_exposure
	caves.set("on", true); env._slow_t = 0.0
	for i in 60: env._process(0.1)
	T.check(env.cave > 0.95, "inside the cave (%.2f)" % env.cave)
	T.check(sun_open > 0.05 and env.sun.light_energy < sun_open * 0.05, "the sun is gone in a cave (%.3f, outside %.3f)" % [env.sun.light_energy, sun_open])
	T.check(env.environment.ambient_light_energy < amb_open * 0.1, "and so is the blue ambient (%.4f, outside %.4f)" % [env.environment.ambient_light_energy, amb_open])
	T.check(float(env._sea.get_shader_parameter("shafts")) == 0.0 and float(env._sea.get_shader_parameter("caustic")) == 0.0 and not env._surface.visible, "no sunbeams, caustics or sea surface in a cave")
	T.check(env.environment.tonemap_exposure >= exp_open, "the eye opens in the dark (%.2f, outside %.2f)" % [env.environment.tonemap_exposure, exp_open])
	caves.set("on", false); env._slow_t = 0.0
	for i in 60: env._process(0.1)
	T.check(env.cave < 0.05 and env.sun.light_energy > sun_open * 0.8, "out of the cave, daylight comes back")
	Game.world = was_world if is_instance_valid(was_world) else null
	env.queue_free(); world.queue_free()
	await get_tree().process_frame

func _stub(code: String) -> Node:
	var gs := GDScript.new(); gs.source_code = code; gs.reload()
	return gs.new()
