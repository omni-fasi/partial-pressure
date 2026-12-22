extends Node
## How surfaces answer light, in the real game: a swatch board of the house materials at depth under the diver's lamp and under a
## raking work light, then the starter lander outside (day, and night under the lamp) and inside (day, and night at a window).
## PNGs go to user://shots/shading/<tag>_<view>.png with SHADING_TAG=before|after (default "after"); SHOT_ONLY=<part> renders
## matching views only (studio = the standalone board and glass check, game = every in-game view; perf, perf_studio and
## perf_diag measure GPU cost). Also checks what this GPU does with acos() just past 1.0, which the engine's bent-normal
## specular occlusion feeds it on flat walls seen head-on.
var T
const DIR := "user://shots/shading/"
const Kit := preload("res://build/panel_kit.gd")
const Glass := preload("res://build/window_glass.gd")
const BigBase := preload("res://tests/perf_base.gd")
const Probe := preload("res://tests/perf_probe.gd")
const TerrainScript := preload("res://world/terrain.gd")

var _tag := "after"
var _only := ""
var _board: Node3D

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

## Process memory, engine heap, GPU memory and pipelines built so far (SHADING_MEM=1): the runner is killed at about 2.1 GB.
func _mem() -> String:
	var rss := ""
	for l in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
		if l.begins_with("VmRSS") or l.begins_with("VmSwap"): rss += "%s %d MB, " % [l.get_slice(":", 0), int(l.get_slice(":", 1)) / 1024]
	var pipes := 0
	for k in 5: pipes += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + k)
	return "%sheap %d MB, video %d MB, pipelines %d" % [rss, OS.get_static_memory_usage() >> 20, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20, pipes]

func _want(k: String) -> bool: return _only == "" or k.contains(_only) or (_only == "game" and k != "studio")

func _shot(p: Node, k: String, pos: Vector3, look: Vector3, settle := 90) -> void:
	_view(p, pos, look)
	await _frames(settle)
	_view(p, pos, look)
	if Game.env and "_lens" in Game.env: Game.env.set("_lens", 0.0); Game.env.set("_was_wet", false)             # no water running off the lens after a move from wet to dry
	await T.shot(DIR + "%s_%s.png" % [_tag, k], 16)

func run() -> void:
	_tag = OS.get_environment("SHADING_TAG") if OS.get_environment("SHADING_TAG") != "" else "after"
	_only = OS.get_environment("SHOT_ONLY")
	DirAccess.make_dir_recursive_absolute(DIR)
	await _acos_probe()
	if _want("studio"): await _studio()
	if _only == "studio": return
	if _only == "perf" or _only == "perf_studio": await _studio_perf()
	if _only == "perf_studio": return
	if _only == "perf_diag": await _diag(); return
	Game.seed_ = 1337
	var t0 := Time.get_ticks_msec()
	if OS.get_environment("SHADING_OLD") == "1":
		var op := Shader.new(); op.code = OLD_PANEL
		var og := Shader.new(); og.code = OLD_TERRAIN
		_use(op, og, false)
	var g: Node = load("res://main/game.tscn").instantiate()
	# Ray-traced reflections are left out by default: this file judges the materials, not that pass (SHADING_SKIP=none for everything).
	var skip := (OS.get_environment("SHADING_SKIP") if OS.has_environment("SHADING_SKIP") else "rt").split(",", false)
	if skip.size() > 0:
		var gs := GDScript.new(); gs.source_code = (g.get_script() as GDScript).source_code
		for k in skip: gs.source_code = gs.source_code.replace('["%s", "res://' % k, '["%s", "res://none/' % k)
		gs.reload(); g.set_script(gs)
	add_child(g)
	print("  game added in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 30:
		await _frames(1)
		if OS.get_environment("SHADING_MEM") == "1": print("  frame %d, %d ms: %s" % [i + 1, Time.get_ticks_msec() - t0, _mem()])
	print("  game running after %d ms" % (Time.get_ticks_msec() - t0))
	var p: Node3D = Game.player
	if p == null or not p.has_method("teleport"):
		print("  the game did not boot (a system is broken right now): only the studio views were made")
		return
	if Game.ui: Game.ui.visible = false
	var hands: Node = p.get("hands")
	if hands is Node3D: (hands as Node3D).visible = false
	if p.get("suit"): p.suit.helmet = true
	if _only == "perf":
		await _perf(p)
		return
	var spawn := p.global_position
	var day_t := Sim.time
	var s: Structure = Sim.base
	var mid := s.to_world(Vector3(3.75, 3.75, 1.25))
	# ---- dry views first: the water-on-the-lens effect after a wet-to-dry move would smear them
	if _want("lander_in_day"): await _shot(p, "lander_in_day", spawn, spawn + Vector3(4, 0, 0), 60)
	Sim.time = day_t + Defs.DAY_LENGTH * fposmod(0.95 - Game.day_phase(), 1.0)          # night
	var win := _window(s)
	if not win.is_empty() and _want("window"):
		var c: Vector3 = win.center; var n: Vector3 = win.normal       # n points into the room
		var side := n.cross(Vector3.UP).normalized()
		await _shot(p, "window_head_on", c + n * 1.7 - Vector3(0, 0.2, 0), c, 240)
		await _shot(p, "window_grazing", c + n * 0.5 + side * 1.0 - Vector3(0, 0.2, 0), c - side * 0.55 + n * 0.05, 40)
	if _want("lander_in_night"): await _shot(p, "lander_in_night", spawn, spawn + Vector3(4, 0, 0), 40)
	# ---- the hull outside: under the lamp at night, then by day
	if _want("lander_out_lamp"):
		p.set_lamp(true)
		await _shot(p, "lander_out_lamp", mid + Vector3(2.4, 0.2, 4.2), mid + Vector3(0.6, -0.3, 0))
		p.set_lamp(false)
	Sim.time = day_t
	if _want("lander_out_day"): await _shot(p, "lander_out_day", mid + Vector3(3.0, 0.5, 5.2), mid + Vector3(0.5, -0.2, 0))
	# ---- the swatch board in open water at 190 m, well clear of the slope
	var at := _deep_spot(205.0) + Vector3(0, 13.0, 0)
	_board = _make_board()
	g.add_child(_board)
	_board.global_position = at
	var eye := at + Vector3(0, 0.12, 2.4)
	if _want("board_lamp"):
		p.set_lamp(true)
		await _shot(p, "board_lamp", at + Vector3(0, 0.12, 4.6), at + Vector3(0, -0.03, 0), 120)
		await _shot(p, "board_lamp_close", at + Vector3(0.3, -0.45, 2.2), at + Vector3(0.3, -0.45, 0), 30)
		p.set_lamp(false)
	if _want("board_rake"):
		var rake := OmniLight3D.new(); rake.omni_range = 7.0; rake.light_energy = 1.6; rake.shadow_enabled = true; rake.light_color = Color(1.0, 0.93, 0.82)
		rake.light_volumetric_fog_energy = 0.0
		_board.add_child(rake); rake.position = Vector3(-3.6, 0.3, 0.35)
		await _shot(p, "board_rake", eye, at + Vector3(0, -0.03, 0), 60)
		await _shot(p, "board_rake_close", at + Vector3(0.6, -0.3, 1.1), at + Vector3(0.6, -0.45, 0), 30)
		rake.queue_free()
	print("  board at ", at, ", lander mid ", mid, ", window ", win)

## The board on its own, before the game loads: a dark sea-coloured studio with the diver's lamp on the camera, then a raking
## work light. Independent of every other system, so it renders even while the game cannot boot.
func _studio() -> void:
	var root := Node3D.new(); root.name = "Studio"; add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.004, 0.012, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.30, 0.55, 0.62); env.ambient_light_energy = 0.02
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.10, 0.17, 0.19); sm.sky_horizon_color = Color(0.04, 0.07, 0.08); sm.ground_horizon_color = Color(0.02, 0.03, 0.035)
	sm.ground_bottom_color = Color(0.01, 0.01, 0.012); sm.sun_angle_max = 0.0; sm.energy_multiplier = 0.15
	var sky := Sky.new(); sky.sky_material = sm; env.sky = sky; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 5.0; env.tonemap_exposure = 1.4
	env.glow_enabled = true; env.glow_normalized = false; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.85; env.glow_hdr_scale = 2.0; env.glow_intensity = 0.3
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var cam := Camera3D.new(); cam.fov = 75.0; cam.near = 0.04; root.add_child(cam)
	var lamp := SpotLight3D.new(); lamp.spot_range = 40.0; lamp.spot_angle = 52.0; lamp.spot_angle_attenuation = 0.75; lamp.spot_attenuation = 0.85
	lamp.light_energy = 5.0; lamp.light_color = Color(1.0, 0.95, 0.86); lamp.shadow_enabled = true; lamp.shadow_bias = 0.06
	cam.add_child(lamp); lamp.position = Vector3(0.07, 0.17, -0.05)
	var board := _make_board(); root.add_child(board)
	# raking light: parallel, from the left, 70 degrees off the board's face, so every swatch gets the same angle
	var rake := DirectionalLight3D.new(); rake.light_energy = 2.0; rake.shadow_enabled = true; rake.light_color = Color(1.0, 0.93, 0.82)
	root.add_child(rake); rake.basis = Basis.looking_at(Vector3(1.0, -0.12, -0.36).normalized(), Vector3.UP)
	var stops := [["lamp", Vector3(0, 0.12, 2.4), Vector3(0, -0.03, 0)], ["lamp_close", Vector3(-0.95, 0.05, 1.25), Vector3(-0.95, -0.05, 0)],
		["lamp_ground", Vector3(0.1, -0.5, 1.25), Vector3(0.1, -0.56, 0)],
		["rake", Vector3(0, 0.12, 2.4), Vector3(0, -0.03, 0)], ["rake_ground", Vector3(0.1, -0.5, 1.25), Vector3(0.1, -0.56, 0)],
		["rake_hull", Vector3(-0.95, 0.05, 1.25), Vector3(-0.95, -0.05, 0)]]
	# this round's shaders, then the previous ones on the same board (palette as now) for a side-by-side
	var new_panel: Shader = Kit.material().shader; var new_ground: Shader = TerrainScript.material().shader
	var old_panel := Shader.new(); old_panel.code = OLD_PANEL
	var old_ground := Shader.new(); old_ground.code = OLD_TERRAIN
	for pass_: int in 2:
		if pass_ == 1: _use(old_panel, old_ground, true)
		for st: Array in stops:
			var raking := String(st[0]).begins_with("rake")
			lamp.visible = not raking; rake.visible = raking
			cam.position = st[1]; cam.look_at(st[2]); cam.current = true
			await T.shot(DIR + "%s_studio_%s.png" % [_tag if pass_ == 0 else "prev", st[0]], 24 if pass_ == 0 else 40)
	_use(new_panel, new_ground, true)
	# glass against a bright backdrop: head-on it lets nearly everything through, at a grazing angle it reflects the dark room
	board.visible = false; lamp.visible = false; rake.visible = false
	var back := MeshInstance3D.new(); var bq := QuadMesh.new(); bq.size = Vector2(4.0, 2.4); back.mesh = bq
	var bm := StandardMaterial3D.new(); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.albedo_color = Color(0.7, 0.7, 0.7); back.material_override = bm
	root.add_child(back); back.position = Vector3(0, 0, -1.4)
	var panes: Array[MeshInstance3D] = []
	cam.position = Vector3(0, 0, 1.9); cam.look_at(Vector3(0, 0, 0)); cam.current = true
	for i in 4:
		var pane := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.55, 0.55); pane.mesh = q
		pane.material_override = Glass.material() if i < 2 else Mats.get_mat("glass")
		root.add_child(pane); pane.position = Vector3(-0.9 + (i % 2) * 0.6 + (i / 2) * 0.9, 0.0, 0.0)
		var to_cam := cam.position - pane.position
		pane.rotation.y = atan2(to_cam.x, to_cam.z) + (0.0 if i % 2 == 0 else deg_to_rad(80.0))      # head-on, or seen at 80 degrees
		panes.append(pane)
	await _frames(20); await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(DIR + "%s_studio_glass.png" % _tag)
	var to_px := Vector2(img.get_size()) / get_viewport().get_visible_rect().size        # the canvas is stretched from 1920 x 1080
	var lum := func(at: Vector3) -> float:
		var px := Vector2i(cam.unproject_position(at) * to_px); var sum := 0.0
		for dy in range(-3, 4): for dx in range(-3, 4):
			var c := img.get_pixelv(px + Vector2i(dx, dy)); sum += c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
		return sum / 49.0
	var bg: float = lum.call(Vector3(0, 0.9, -1.4))
	for k in 2:
		var head: float = lum.call(panes[k * 2].position); var graze: float = lum.call(panes[k * 2 + 1].position)
		var what := "window glass" if k == 0 else "Mats glass"
		print("  %s: backdrop %.3f, through head-on %.3f, at 80 degrees %.3f" % [what, bg, head, graze])
		T.check(head > bg * 0.9, "%s lets the view through head-on (%.3f of %.3f)" % [what, head, bg])
		# smooth acrylic at 80 degrees reflects about 40 %: that much of the view behind goes (tone-mapped, so less than 40 % here)
		if k == 0: T.check(graze < head - 0.05, "%s gives way to its reflection at a grazing angle (%.3f against %.3f)" % [what, graze, head])
	back.queue_free()
	for pn in panes: pn.queue_free()
	root.queue_free()
	await _frames(3)

## GPU cost of this round's shading, full screen: the same scene twice in two 1920 x 1080 viewports drawn in the same frames, one
## with the new shaders and one with the previous ones, so GPU clock changes hit both alike; the drawing order is swapped halfway.
## A room of built plates under four lamps (two with shadows), then the sea floor under the diver's lamp. An upper bound for a
## real frame, where these surfaces cover less of the screen.
func _studio_perf() -> void:
	var old_panel := Shader.new(); old_panel.code = OLD_PANEL
	var old_ground := Shader.new(); old_ground.code = OLD_TERRAIN
	var new_set := [Kit.material(), TerrainScript.material()]
	var old_set := [_with(Kit.material(), old_panel), _with(TerrainScript.material(), old_ground)]
	for scene: String in ["room of plates, 4 lamps", "sea floor under the lamp"]:
		var cost := await _ab(scene, scene.begins_with("sea"), new_set, old_set)
		T.check(cost < 0.5, "full-screen %s: this round's surface shading costs under 0.5 ms GPU (%+.3f)" % [scene, cost])

## Which part of the new plate shading costs what: variants of the new shader against the old one, full screen.
func _diag() -> void:
	var src: String = Kit.material().shader.code
	var inc := '#include "res://art/shaders/lighting_light.gdshaderinc"'
	var vars := "varying float ls_cavity; varying float ls_f0; varying float ls_coat; varying vec3 ls_geo;"
	var bent := "BENT_NORMAL_MAP = ls_bent_geo(NORMAL_MAP);"
	var nmap := "NORMAL_MAP = ls_normal_encode(d, tt, bb); NORMAL_MAP_DEPTH = 1.0;"
	var frame := "NORMAL = g; TANGENT = tt; BINORMAL = bb;"
	var variants := {
		"old against old": OLD_PANEL, "new": src, "no light()": src.replace(inc, vars), "no bent": src.replace(bent, ""),
		"no coat": src.replace("CLEARCOAT = coat;", "").replace("ls_coat = coat;", "ls_coat = 0.0;"),
		"plain": src.replace(inc, vars).replace(bent, "").replace(nmap, "NORMAL = d;").replace(frame, ""),
	}
	var old := Shader.new(); old.code = OLD_PANEL
	for k: String in variants:
		var sh := Shader.new(); sh.code = variants[k]
		await _ab("diag " + k, false, [_with(Kit.material(), sh), TerrainScript.material()], [_with(Kit.material(), old), TerrainScript.material()])

static func _with(m: ShaderMaterial, sh: Shader) -> ShaderMaterial:
	var d: ShaderMaterial = m.duplicate(); d.shader = sh
	return d

func _ab(label: String, floor_: bool, set_a: Array, set_b: Array) -> float:
	var vps: Array[SubViewport] = []
	for set_: Array in [set_a, set_b]:
		var vp := SubViewport.new(); vp.size = Vector2i(1920, 1080); vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp); vp.add_child(_perf_scene(floor_, set_[0], set_[1]))
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		vps.append(vp)
	await _compiled()
	var t := [0.0, 0.0]; var n := 0
	for f in 360:
		if f == 180: move_child(vps[0], -1)                         # the other one draws first from here
		await RenderingServer.frame_post_draw
		if f < 10 or (f >= 180 and f < 200): continue
		for i in 2: t[i] += RenderingServer.viewport_get_measured_render_time_gpu(vps[i].get_viewport_rid())
		n += 1
	var cost: float = (t[0] - t[1]) / n
	print("PERF full-screen %s: %+.3f ms GPU (%.3f against %.3f, same frames)" % [label, cost, t[0] / n, t[1] / n])
	if not label.begins_with("diag"):
		vps[0].get_texture().get_image().save_png(DIR + "%s_perf_%s.png" % [_tag, "floor" if floor_ else "room"])
	for vp in vps: vp.queue_free()
	await _frames(3)
	return cost

## Waits until the engine has stopped building pipelines (it draws with a slow general shader meanwhile), at most 20 s.
func _compiled() -> void:
	var infos := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]
	var last := -1; var calm := 0; var t0 := Time.get_ticks_msec()
	while calm < 45 and Time.get_ticks_msec() - t0 < 20000:
		await RenderingServer.frame_post_draw
		var c := 0
		for i: int in infos: c += RenderingServer.get_rendering_info(i)
		calm = calm + 1 if c == last else 0
		last = c

static func _perf_scene(floor_: bool, panel: Material, ground: Material) -> Node3D:
	var root := Node3D.new()
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.004, 0.012, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.75, 0.65); env.ambient_light_energy = 0.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var cam := Camera3D.new(); cam.fov = 75.0; cam.current = true
	if floor_:
		root.add_child(_box(Vector3(60.0, 0.2, 60.0), Color(0.5, 0.2, 0, 1), ground, Vector3(0, -1.0, 0)))
		for i in 24: root.add_child(_ball(0.4 + (i % 5) * 0.25, Color(1, 0.3 * (i % 3), 0, 1), ground, Vector3(-6.0 + (i % 6) * 2.4, -0.8, -2.0 - (i / 6) * 2.5)))
		var lamp := SpotLight3D.new(); lamp.spot_range = 40.0; lamp.spot_angle = 33.0; lamp.light_energy = 5.0; lamp.shadow_enabled = true
		cam.add_child(lamp); lamp.position = Vector3(0.07, 0.17, -0.05)
		cam.transform = Transform3D.IDENTITY.looking_at(Vector3(0, -0.9, -4.0)).translated(Vector3(0, 0.3, 0))
	else:
		for f in [[Vector3(0, 0, -2.5), Vector3.ZERO], [Vector3(0, 0, 2.5), Vector3(0, PI, 0)], [Vector3(-2.5, 0, 0), Vector3(0, PI * 0.5, 0)],
				[Vector3(2.5, 0, 0), Vector3(0, -PI * 0.5, 0)], [Vector3(0, -1.25, 0), Vector3(-PI * 0.5, 0, 0)], [Vector3(0, 1.25, 0), Vector3(PI * 0.5, 0, 0)]]:
			var c := Kit.color("enamel") * Color(1, 1, 1, 0) if f[0].y == 0.0 else Kit.color("tread") * Color(1, 1, 1, 0) + Color(0, 0, 0, 4.0 / 7.0)
			var wall := _box(Vector3(5.0, 5.0, 0.05), c, panel, f[0]); wall.rotation = f[1]; root.add_child(wall)
		for i in 4:
			var l := OmniLight3D.new(); l.omni_range = 6.0; l.light_energy = 1.2; l.shadow_enabled = i < 2; root.add_child(l)
			l.position = Vector3(-1.5 + (i % 2) * 3.0, 1.0, -1.2 + (i / 2) * 2.4)
		cam.transform = Transform3D.IDENTITY.looking_at(Vector3(-0.8, -0.3, -4.1)).translated(Vector3(0.3, 0.1, 1.6))
	root.add_child(cam)
	return root

## The first window of the lander: its centre and the normal pointing into the room.
func _window(s: Structure) -> Dictionary:
	for k: Vector4i in s.panels:
		var pn: Panel3 = s.panels[k]
		if not pn.type.begins_with("window"): continue
		var cells := Structure.face_cells(k)
		var inside := Vector3.ZERO; var found := false
		for c: Vector3i in cells:
			if s.comp_at_local(Structure.cell_center(c)) != null: inside = Structure.cell_center(c); found = true
		if not found: continue
		var fc := Structure.face_center(k)
		var n := (inside - fc).normalized()
		return {"center": s.to_world(fc), "normal": (s.xform.basis * n).normalized()}
	return {}

## SHOT_ONLY=perf: the big base of tests/shot_perf_base.gd, GPU time with this round's surface shading against the previous
## shaders (kept below), alternating four times; the median of the pairs is printed. Frame-to-frame GPU timings in the live game
## wander by a millisecond or more on this laptop (clocks, other agents' runs), so the hard 0.5 ms check is the same-frame
## full-screen comparison in _studio_perf(); this is the reading in the real scene.
func _perf(p: Node3D) -> void:
	BigBase.build(Sim.base)
	var s := Sim.base
	var room := BigBase.LO + Vector3i(2, 0, 0)
	var views := [
		["machine room", s.to_world(Structure.cell_center(room) + Vector3(0.6, -1.2, 1.6)), s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0))), false],
		["base outside under the lamp", s.to_world(Structure.cell_center(BigBase.LO + Vector3i(-3, 1, -3))), s.to_world(Structure.cell_center(BigBase.LO + Vector3i(4, 0, 3))), true],
	]
	var probe: Node = Probe.new(); add_child(probe)
	var new_panel: Shader = Kit.material().shader; var new_ground: Shader = TerrainScript.material().shader
	var old_panel := Shader.new(); old_panel.code = OLD_PANEL
	var old_ground := Shader.new(); old_ground.code = OLD_TERRAIN
	var day_t := Sim.time
	for v: Array in views:
		Sim.time = day_t + (Defs.DAY_LENGTH * fposmod(0.95 - Game.day_phase(), 1.0) if v[3] else 0.0)     # the lamp view is at night
		_view(p, v[1], v[2]); p.set_lamp(v[3])
		await _frames(90); _view(p, v[1], v[2])
		var diffs: Array[float] = []
		for i in 4:
			_use(new_panel, new_ground, true); await _compiled()
			var a: Dictionary = await probe.measure(v[0] + ", this round", 90)
			_use(old_panel, old_ground, false); await _compiled()
			var b: Dictionary = await probe.measure(v[0] + ", previous shading", 90)
			diffs.append(float(a.render_gpu) - float(b.render_gpu))
		_use(new_panel, new_ground, true)
		diffs.sort()
		print("PERF in the game, %s: %+.2f ms GPU (median of four new/old pairs %s)" % [v[0], (diffs[1] + diffs[2]) * 0.5, str(diffs)])
	await _frames(30)
	await T.shot(DIR + "%s_perf_base.png" % _tag, 2)

## Puts the shaders (and the paint clear coats) of one round or the other on every built surface and the ground.
static func _use(panel: Shader, ground: Shader, coats: bool) -> void:
	Kit.material().shader = panel
	TerrainScript.material().shader = ground
	var stones: ShaderMaterial = TerrainScript._stone_material
	if stones: stones.shader = ground
	for n in ["paint_white", "paint_orange", "paint_yellow", "paint_teal", "paint_dark", "paint_green", "paint_grey", "paint_red", "hazard"]:
		Mats.get_mat(n).clearcoat_enabled = coats

## A floor point at about this depth on the open slope south of the lander.
func _deep_spot(depth: float) -> Vector3:
	for z in range(60, 2000, 6):
		var h := WorldGen.height(24.0, float(z))
		if h < -depth: return Vector3(24.0, h + 1.5, float(z))
	return Vector3(24.0, WorldGen.height(24.0, 400.0) + 1.5, 400.0)

# ------------------------------------------------------------------------------------------------- the board
## Row 1: house materials (Mats). Row 2: built surfaces (panel shader, one class per ball). Row 3: the sea floor (terrain shader).
## Behind them a slab of enamel hull and a slab of tread plate; a window pane at the right end.
func _make_board() -> Node3D:
	var b := Node3D.new(); b.name = "SwatchBoard"
	var mats := ["steel", "steel_dark", "brass", "copper", "paint_white", "paint_orange", "rubber", "black", "glass"]
	for i in mats.size():
		var m := Mats.get_mat(mats[i])
		b.add_child(_ball(0.19, Color.WHITE, m, Vector3(-1.92 + i * 0.48, 0.55, 0)))
	var pan := [["enamel", 0], ["orange", 0], ["steel", 1], ["brass", 1], ["pad", 2], ["rubber", 3], ["tread", 4], ["grid", 5], ["hazard", 7]]
	for i in pan.size():
		var c := Kit.color(pan[i][0]); c.a = float(pan[i][1]) / 7.0
		b.add_child(_ball(0.19, c, Kit.material(), Vector3(-1.92 + i * 0.48, 0.0, 0)))
	var tm: Material = load("res://world/terrain.gd").material()
	var ground := [Color(1, 0, 0, 1), Color(1, 1, 0, 1), Color(0, 0, 0, 1), Color(1, 0, 0, 0.55), Color(0.6, 0.3, 0, 1)]
	for i in ground.size():
		b.add_child(_ball(0.21, ground[i], tm, Vector3(-1.92 + i * 0.48, -0.56, 0)))
	var slab := _box(Vector3(0.95, 0.5, 0.06), Color(1, 0, 0, 1), tm, Vector3(1.05, -0.56, -0.1)); b.add_child(slab)
	var hull := _box(Vector3(4.6, 0.36, 0.05), Kit.color("white") * Color(1, 1, 1, 0), Kit.material(), Vector3(0, 0.28, -0.32)); b.add_child(hull)
	var tread := _box(Vector3(4.6, 0.3, 0.05), Kit.color("tread") * Color(1, 1, 1, 0) + Color(0, 0, 0, 4.0 / 7.0), Kit.material(), Vector3(0, -0.28, -0.32)); b.add_child(tread)
	var pane := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.7, 0.7); pane.mesh = q
	pane.material_override = Glass.material(); pane.position = Vector3(2.3, -0.5, 0.25); pane.rotation.y = -1.1
	b.add_child(pane)
	return b

static func _coloured(a: Array, col: Color) -> ArrayMesh:
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray(); cols.resize(n); cols.fill(col)
	a[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return am

static func _ball(r: float, col: Color, m: Material, at: Vector3) -> MeshInstance3D:
	var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 48; sm.rings = 24
	var mi := MeshInstance3D.new(); mi.mesh = _coloured(sm.get_mesh_arrays(), col); mi.material_override = m; mi.position = at
	return mi

static func _box(size: Vector3, col: Color, m: Material, at: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = size
	var mi := MeshInstance3D.new(); mi.mesh = _coloured(bm.get_mesh_arrays(), col); mi.material_override = m; mi.position = at
	return mi

# ------------------------------------------------------------------------------------------------- GPU behaviour
## acos(x) for x a hair above 1: NaN there would poison the bloom chain through the engine's cone specular occlusion.
func _acos_probe() -> void:
	var layer := CanvasLayer.new(); layer.layer = 100; add_child(layer)
	var r := ColorRect.new(); r.size = Vector2(64, 64); layer.add_child(r)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float eps = 0.0;\nvoid fragment() { float x = 1.0 + eps * (1.0 + UV.x * 4.0); float a = acos(x);\n" \
		+ "float c = clamp((a - 0.1) / 2.0, 0.0, 1.0); float s = smoothstep(0.0, 1.0, 1.0 - c);\n" \
		+ "COLOR = vec4(isnan(a) ? 1.0 : 0.0, isnan(s) ? 1.0 : 0.0, a > 0.001 ? 1.0 : 0.0, 1.0); }"
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("eps", 3e-7); r.material = m
	await _frames(3); await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var px := img.get_pixel(48, 32)
	print("  acos(1+1e-6) on this GPU: nan %s, after clamp+smoothstep nan %s, nonzero %s" % [px.r > 0.5, px.g > 0.5, px.b > 0.5])
	T.check(px.g < 0.5, "the clamped cone overlap stays a number even when acos is fed a hair over 1")
	layer.queue_free()

# ------------------------------------------------------------------------------------------------- the previous shaders, for the A/B
const OLD_PANEL := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D paint_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paint_r : hint_roughness_g, repeat_enable, filter_linear_mipmap;
uniform sampler2D bare_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fabric_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plate_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rust_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D crack_t : repeat_enable, filter_linear_mipmap;
instance uniform vec4 extra = vec4(0.0);
varying vec3 lp;
varying vec3 ln;
varying vec4 cu;
varying flat vec3 up_l;
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;
void vertex() {
	lp = VERTEX; ln = NORMAL; cu = INSTANCE_CUSTOM + extra;
	mat3 m = mat3(MODELVIEW_MATRIX);
	ax = normalize(m[0]); ay = normalize(m[1]); az = normalize(m[2]);
	up_l = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}
void fragment() {
	vec3 an = abs(normalize(ln));
	vec2 uv; vec3 t; vec3 b;
	if (an.z >= an.x && an.z >= an.y) { uv = vec2(lp.x, -lp.y); t = ax; b = ay; }
	else if (an.y >= an.x) { uv = vec2(lp.x, lp.z); t = ax; b = -az; }
	else { uv = vec2(lp.z, -lp.y); t = az; b = ay; }
	int k = int(COLOR.a * 7.0 + 0.5);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec2 so = vec2(cu.x * 7.31, cu.x * 3.77);
	float n1 = texture(noise_t, uv * 0.31 + so).r;
	float n2 = texture(noise_t, uv * 1.9 + so.yx).r;
	float hgt = dot(lp, up_l);
	float facing_up = dot(normalize(ln), up_l);
	float wall = 1.0 - abs(facing_up);
	float edge = smoothstep(0.08, 0.28, 1.0 - max(an.x, max(an.y, an.z)));
	float rough = 0.55; float metal = 0.0; float ao = 1.0;
	vec2 nm = vec2(0.0);
	vec3 bare = texture(bare_a, uv * 0.8).rgb;
	float low = step(0.99, cu.w);
	float foul = cu.w - low;
	float outside = step(0.001, cu.w);
	vec3 rust = texture(rust_a, uv * 0.9).rgb;
	if (k == 0 || k == 7) {
		if (k == 7) c = mix(vec3(0.015), vec3(0.86, 0.45, 0.03), step(0.5, fract((lp.x + lp.y + lp.z) * 7.0)));
		nm = (texture(paint_n, uv * 0.8).xy * 2.0 - 1.0) * mix(0.55, 0.22, outside);
		rough = mix(0.34 + texture(paint_r, uv * 0.8).g * 0.42, 0.58 + n1 * 0.2, outside);
		float boot = low * wall * (k == 0 ? 1.0 : 0.0) * (1.0 - smoothstep(-0.865, -0.855, hgt));
		c = mix(c, vec3(0.11, 0.032, 0.022), boot);
		float chip = smoothstep(0.605, 0.675, n2 * 0.62 + edge * 0.19 + n1 * 0.10 + foul * 0.06 - outside * (0.05 - edge * 0.05));
		c *= 0.86 + 0.24 * n1;
		c = mix(c, mix(bare * 0.55, rust * 0.7, outside), chip * 0.7); metal = chip * 0.4 * (1.0 - outside); rough = mix(rough, 0.5 + outside * 0.3, chip);
	} else if (k == 1) {
		c *= bare * 1.7; metal = 0.55; rough = 0.34 + n1 * 0.26; c *= 0.82 + 0.3 * n2;
	} else if (k == 2) {
		float fine = clamp(1.0 - length(fwidth(uv)) * 260.0, 0.0, 1.0);
		nm = (texture(fabric_n, uv * 1.6).xy * 2.0 - 1.0) * 0.55 * fine;
		c *= 0.80 + 0.34 * n1; rough = 0.82; c *= mix(1.0, 0.55, edge);
	} else if (k == 3) {
		nm = (texture(fabric_n, uv * 1.7).xy * 2.0 - 1.0) * 0.25; rough = 0.72 + 0.2 * n2; c *= 0.8 + 0.5 * n1;
	} else if (k == 4) {
		vec3 pn = texture(plate_n, uv * 1.2).xyz * 2.0 - 1.0; nm = pn.xy * 1.1;
		float raised = smoothstep(0.02, 0.35, length(pn.xy));
		float worn = smoothstep(0.42, 0.72, n1 * 0.7 + n2 * 0.35);
		c = mix(c * (0.75 + 0.4 * n1), bare * 0.55, clamp(worn * 0.55 + raised * worn * 0.6 + edge * 0.5, 0.0, 0.9));
		metal = 0.35 * worn; rough = 0.62 - 0.22 * worn;
	} else if (k == 5) {
		vec2 g = vec2(uv.x / 0.055, uv.y / 0.16); vec2 f = abs(fract(g) - 0.5);
		vec2 w = fwidth(g);
		float bar = max(smoothstep(0.34 - w.x, 0.34 + w.x, f.x), smoothstep(0.42 - w.y, 0.42 + w.y, f.y));
		bar = mix(bar, 0.42, clamp(max(w.x, w.y) * 1.6 - 0.4, 0.0, 1.0));
		c = mix(vec3(0.006, 0.008, 0.009), c * bare * 1.7, bar); metal = 0.45 * bar; rough = mix(0.95, 0.45, bar); ao = mix(0.25, 1.0, bar);
	} else if (k == 6) {
		EMISSION = c * 2.4; c *= 0.2; rough = 0.4;
	}
	if (k != 6) {
		float streak = texture(noise_t, vec2(uv.x * 2.3 + so.y, uv.y * 0.16 + so.x)).r;
		float runs = wall * smoothstep(0.50, 0.78, streak * 0.75 + n1 * 0.3);
		float tide = wall * smoothstep(-0.7, -1.3, hgt) * (0.5 + n1);
		float dirt = mix(runs * 0.34 + tide * 0.30, tide * 0.42 + low * wall * smoothstep(0.2, -1.2, hgt) * 0.25, outside);
		dirt += (1.0 - wall) * smoothstep(0.45, 0.8, n1) * mix(0.22, 0.12, outside);
		c = mix(c, mix(vec3(0.055, 0.045, 0.032), vec3(0.085, 0.072, 0.050), outside), clamp(dirt, 0.0, 0.7)); rough = mix(rough, 0.85, dirt * 0.8);
		float weep = outside * runs * smoothstep(0.70, 0.86, streak) * smoothstep(0.45, 0.7, n2) * 0.4;
		c = mix(c, rust * vec3(0.55, 0.42, 0.32), weep); rough = mix(rough, 0.9, weep);
		float settle = outside * smoothstep(0.55, 0.9, facing_up) * smoothstep(0.35, 0.7, n1 * 0.9 + n2 * 0.2);
		c = mix(c, vec3(0.30, 0.28, 0.22), settle * 0.6); rough = mix(rough, 0.95, settle);
		float grow = (foul + 0.3 * low * smoothstep(-0.5, -1.2, hgt)) * smoothstep(0.62, 0.30, n1 * 0.8 + n2 * 0.25 - 0.22 * max(facing_up, 0.0) - 0.10 * wall * smoothstep(0.3, -1.2, hgt));
		c = mix(c, mix(vec3(0.050, 0.062, 0.030), vec3(0.17, 0.155, 0.10), smoothstep(0.55, 0.7, n2)), clamp(grow, 0.0, 0.85));
		rough = mix(rough, 0.95, grow); metal *= 1.0 - grow;
		float strain = smoothstep(0.75, 1.15, cu.z);
		if (strain > 0.0 && k <= 1) {
			float band = abs(fract((uv.x + uv.y + (n1 - 0.5) * 0.22) * 9.0) - 0.5);
			float craze = smoothstep(0.10, 0.02, band) * smoothstep(0.42, 0.66, n1 + 0.15);
			c = mix(c, vec3(0.42, 0.40, 0.36), craze * strain * 0.75); rough = mix(rough, 0.9, craze * strain);
		}
		if (cu.y > 0.02) {
			float cr = texture(crack_t, uv * 0.55 + so).r + (n2 - 0.5) * 0.06;
			float spread = smoothstep(0.75, 0.25, n1 - cu.y * 0.35);
			float line = smoothstep(0.030 + 0.075 * cu.y, 0.0, cr) * spread;
			float halo = smoothstep(0.22 + 0.2 * cu.y, 0.0, cr) * spread * clamp(cu.y * 1.6, 0.0, 1.0);
			c = mix(c, texture(rust_a, uv * 0.9).rgb * 0.55, halo * 0.8); c = mix(c, vec3(0.004), line);
			rough = mix(rough, 0.95, halo); metal *= 1.0 - halo;
		}
	}
	NORMAL = normalize(NORMAL + (t * nm.x + b * nm.y) * 0.8);
	ALBEDO = c; ROUGHNESS = clamp(rough, 0.05, 1.0); METALLIC = metal; SPECULAR = 0.45; AO = ao; AO_LIGHT_AFFECT = 0.4;
}"""

const OLD_TERRAIN := """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray tex_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray tex_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray tex_ra : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;
uniform float shrink_from = 1e6;
uniform float shrink_to = 1.1e6;
uniform float glow = 5.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX *= 1.0 - smoothstep(shrink_from, shrink_to, distance(o, CAMERA_POSITION_WORLD));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
const float TILE[4] = float[](0.40, 0.27, 0.21, 0.50);
const float BUMP[4] = float[](0.85, 1.15, 1.1, 1.5);
vec2 hash2(float n) { return fract(sin(vec2(n * 127.1, n * 311.7)) * 43758.5453); }
void tap(int layer, vec2 p, vec2 dx, vec2 dy, vec2 oa, vec2 ob, float f, float w, inout vec3 alb, inout vec2 nr, inout vec2 ra) {
	float s = TILE[layer]; float l = float(layer);
	dx *= s; dy *= s;
	if (layer > 0) {
		vec3 c = vec3(p * s, l); vec3 g = vec3(p * s * 0.23 + 0.37, l); vec2 gx = dx * 0.23; vec2 gy = dy * 0.23;
		vec3 big = textureGrad(tex_albedo, g, gx, gy).rgb;
		alb += w * mix(textureGrad(tex_albedo, c, dx, dy).rgb, big, 0.42);
		nr += w * ((textureGrad(tex_normal, c, dx, dy).rg * 2.0 - 1.0) * 0.8 + (textureGrad(tex_normal, g, gx, gy).rg * 2.0 - 1.0) * 1.1) * BUMP[layer];
		vec2 r1 = textureGrad(tex_ra, c, dx, dy).rg; vec2 r2 = textureGrad(tex_ra, g, gx, gy).rg;
		ra += w * vec2(mix(r1.x, r2.x, 0.4), r1.y * r2.y);
		return;
	}
	vec3 a = vec3(p * s + oa, l); vec3 b = vec3(p * s + ob, l);
	vec3 ca = textureGrad(tex_albedo, a, dx, dy).rgb; vec3 cb = textureGrad(tex_albedo, b, dx, dy).rgb;
	float m = smoothstep(0.25, 0.75, f - 0.25 * dot(ca - cb, vec3(1.0)));
	alb += w * mix(ca, cb, m);
	nr += w * (mix(textureGrad(tex_normal, a, dx, dy).rg, textureGrad(tex_normal, b, dx, dy).rg, m) * 2.0 - 1.0) * BUMP[layer];
	ra += w * mix(textureGrad(tex_ra, a, dx, dy).rg, textureGrad(tex_ra, b, dx, dy).rg, m);
}
void layer_at(int layer, vec3 dpx, vec3 dpy, vec3 pw, vec2 oa, vec2 ob, float f, out vec3 alb, out vec3 nw, out vec2 ra) {
	alb = vec3(0.0); ra = vec2(0.0); nw = wnrm;
	vec2 n;
	if (pw.y > 0.0) { n = vec2(0.0); tap(layer, wpos.xz, dpx.xz, dpy.xz, oa, ob, f, pw.y, alb, n, ra); nw.x += n.x; nw.z -= n.y; }
	if (pw.x > 0.0) { n = vec2(0.0); tap(layer, wpos.zy, dpx.zy, dpy.zy, oa, ob, f, pw.x, alb, n, ra); nw.z += n.x; nw.y -= n.y; }
	if (pw.z > 0.0) { n = vec2(0.0); tap(layer, wpos.xy, dpx.xy, dpy.xy, oa, ob, f, pw.z, alb, n, ra); nw.x += n.x; nw.y -= n.y; }
}
void fragment() {
	vec3 up = normalize(wnrm); vec3 dpx = dFdx(wpos); vec3 dpy = dFdy(wpos);
	float depth = -wpos.y;
	vec2 q = wpos.xz; vec2 qs = vec2(wpos.x * 0.8 + wpos.z * 0.6, wpos.y);
	float steep = smoothstep(0.85, 0.62, abs(up.y));
	vec4 n_far = texture(tex_noise, q * 0.0043);
	vec4 n_mid = mix(texture(tex_noise, q * 0.031 + 0.37), texture(tex_noise, qs * 0.033 + 0.71), steep);
	vec4 n_near = mix(texture(tex_noise, q * 0.19 + 0.11), texture(tex_noise, qs * 0.17 + 0.53), steep);
	float rock = smoothstep(0.30, 0.70, COLOR.r + (n_mid.g - 0.5) * 0.55 + (n_near.b - 0.5) * 0.35);
	float silt = smoothstep(0.70, 0.98, up.y + (n_mid.b - 0.5) * 0.6 + (n_near.g - 0.5) * 0.3);
	float shelf = 1.0 - smoothstep(58.0, 82.0, depth);
	float coral = COLOR.b * shelf;
	rock *= 1.0 - silt * mix(0.85, 0.30, coral);
	float w[4] = float[](1.0 - rock, rock * (1.0 - coral) * (1.0 - COLOR.g), rock * (1.0 - coral) * COLOR.g, rock * coral);
	int i1 = 0; int i2 = 1;
	if (w[1] > w[0]) { i1 = 1; i2 = 0; }
	if (w[2] > w[i1]) { i2 = i1; i1 = 2; } else if (w[2] > w[i2]) { i2 = 2; }
	if (w[3] > w[i1]) { i2 = i1; i1 = 3; } else if (w[3] > w[i2]) { i2 = 3; }
	vec3 pw = pow(abs(up), vec3(5.0)); pw /= pw.x + pw.y + pw.z;
	pw = max(pw - max(min(pw.x, min(pw.y, pw.z)), 0.06), 0.0); pw /= pw.x + pw.y + pw.z;
	float k = n_mid.r * 9.0; float ki = floor(k); float kf = k - ki;
	vec2 oa = hash2(ki); vec2 ob = hash2(ki + 1.0);
	vec3 alb; vec3 nw; vec2 ra;
	layer_at(i1, dpx, dpy, pw, oa, ob, kf, alb, nw, ra);
	float t2 = w[i2] / max(w[i1] + w[i2], 1e-4);
	float l1 = dot(alb, vec3(0.3, 0.6, 0.1));
	int layers[2] = int[](i1, i2);
	vec3 cols[2]; cols[0] = alb;
	if (t2 > 0.02) {
		vec3 a2; vec3 n2; vec2 r2;
		layer_at(i2, dpx, dpy, pw, oa, ob, kf, a2, n2, r2);
		cols[1] = a2;
		float h = i1 == 0 ? r2.g : (i2 == 0 ? 1.0 - ra.g : 0.5);
		t2 = smoothstep(0.22, 0.78, t2 + (h - 0.62) * 0.5);
		nw = mix(nw, n2, t2); ra = mix(ra, r2, t2);
	} else { t2 = 0.0; cols[1] = vec3(0.0); }
	vec3 res[2];
	for (int i = 0; i < 2; i++) {
		vec3 c = cols[i]; float l = dot(c, vec3(0.3, 0.6, 0.1));
		if (layers[i] == 0) {
			vec3 pale = mix(vec3(l), c, 0.42) * vec3(0.92, 0.90, 0.84);
			vec3 slope = l * vec3(0.52, 0.53, 0.46);
			vec3 ooze = l * vec3(0.44, 0.37, 0.30);
			c = mix(mix(pale, slope, smoothstep(45.0, 130.0, depth)), ooze, smoothstep(230.0, 420.0, depth));
			c *= mix(0.74, 1.10, smoothstep(0.25, 0.75, n_far.g * 0.6 + n_mid.a * 0.4));
			c = mix(c, l * vec3(0.46, 0.48, 0.31), shelf * 0.6 * smoothstep(0.60, 0.80, n_mid.g));
		} else if (layers[i] == 3) {
			c = l * vec3(1.02, 0.96, 0.86);
			float a = n_near.r * 0.55 + n_mid.b * 0.45;
			c = mix(c, l * vec3(1.02, 0.50, 0.60), 0.85 * smoothstep(0.52, 0.66, a));
			c = mix(c, l * vec3(0.52, 0.56, 0.26), 0.85 * smoothstep(0.53, 0.68, n_near.g * 0.5 + n_mid.a * 0.5));
			c = mix(c, l * vec3(0.46, 0.34, 0.52), 0.7 * smoothstep(0.58, 0.72, n_mid.r * 0.5 + n_near.a * 0.5));
			c *= 0.9;
		} else {
			c *= layers[i] == 1 ? vec3(1.55, 1.5, 1.42) : vec3(4.4, 3.8, 3.35);
			float band = texture(tex_noise, vec2(wpos.y * 0.055 + n_mid.r * 0.10, 0.23)).b;
			c *= mix(1.0, 0.55 + 0.95 * band, 0.75 * (1.0 - smoothstep(0.55, 0.9, up.y)));
			c = mix(c, l * vec3(1.0, 0.62, 0.66) * 1.5, shelf * 0.45 * smoothstep(0.60, 0.74, n_near.r * 0.6 + n_mid.g * 0.4) * smoothstep(-0.2, 0.5, up.y));
			c = mix(c, c * vec3(0.55, 0.62, 0.40) * 1.5, shelf * 0.6 * smoothstep(0.52, 0.68, n_mid.a) * smoothstep(0.0, 0.6, up.y));
		}
		res[i] = c;
	}
	vec3 col = mix(res[0], res[1], t2);
	float sul = COLOR.b * smoothstep(120.0, 170.0, depth);
	if (sul > 0.01) {
		float a = n_near.g * 0.5 + n_mid.b * 0.5;
		float l = dot(col, vec3(0.33)) + 0.06;
		float m = smoothstep(0.62, 0.40, a - (sul - 0.6) * 0.45) * sul;
		vec3 c = mix(vec3(0.33, 0.14, 0.045), vec3(0.46, 0.32, 0.09), smoothstep(0.35, 0.62, n_near.r));
		col = mix(col, c * (0.55 + 1.6 * l), 0.8 * m);
		col = mix(col, vec3(0.44, 0.45, 0.40) * (0.5 + 1.5 * l), 0.75 * sul * smoothstep(0.60, 0.72, n_near.a * 0.6 + n_mid.g * 0.4));
		col = mix(col, vec3(0.56, 0.46, 0.12) * (0.6 + 1.4 * l), 0.7 * smoothstep(0.86, 0.99, sul) * smoothstep(0.52, 0.66, n_near.b));
	}
	float stack = UV2.y;
	if (stack > 0.0) {
		float band = texture(tex_noise, vec2(wpos.y * 0.42 + n_near.r * 0.35, 0.61)).g;
		vec3 foot = mix(vec3(0.055, 0.05, 0.047), vec3(0.24, 0.10, 0.04), smoothstep(0.55, 0.75, n_near.g));
		vec3 mid = mix(vec3(0.30, 0.13, 0.045), vec3(0.46, 0.30, 0.10), smoothstep(0.40, 0.68, band));
		vec3 top = mix(vec3(0.48, 0.47, 0.43), vec3(0.58, 0.48, 0.15), smoothstep(0.55, 0.75, n_near.b));
		vec3 c = mix(foot, mid, smoothstep(0.25, 0.55, stack + (band - 0.5) * 0.35));
		c = mix(c, top, smoothstep(0.78, 0.95, stack + (n_mid.r - 0.5) * 0.2));
		col = mix(c, vec3(0.045, 0.04, 0.035), smoothstep(0.25, 0.7, UV2.x)) * mix(0.75, 1.15, n_near.a);
	}
	col *= mix(0.72, 1.24, n_far.r) * mix(0.86, 1.12, n_mid.g);
	col *= mix(vec3(1.05, 1.0, 0.93), vec3(0.94, 1.0, 1.05), n_far.b);
	float wet = smoothstep(0.55, 0.8, n_mid.a) * rock;
	ALBEDO = col * mix(0.35, 1.0, COLOR.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nw), 0.0)).xyz);
	ROUGHNESS = clamp(ra.r * mix(1.0, 0.74, wet), 0.3, 1.0);
	SPECULAR = mix(0.18, 0.36, rock);
	AO = ra.g * COLOR.a; AO_LIGHT_AFFECT = 0.45;
	float heat = UV2.x * UV2.x;
	if (heat > 0.0) {
		float breathe = 0.78 + 0.22 * sin(TIME * 2.1 + wpos.x * 1.7 + wpos.z * 1.3) * sin(TIME * 3.3 + wpos.y * 2.3);
		EMISSION = vec3(1.0, 0.30, 0.06) * heat * breathe * glow;
	}
}"""
