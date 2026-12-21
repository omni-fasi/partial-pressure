extends Node3D
## Pictures of the sea at several depths, from outside and from inside a small base. Pass a scene name after the file is not possible,
## so set PP_ENV_SHOTS="shelf,deep" to render only some of them.
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/sea_env/"
var T
var env: Node
var cam: Camera3D
var suit: SpotLight3D
var set_: Node3D
var ground: StandardMaterial3D

func run() -> void:
	WorldGen.setup(1337); DirAccess.make_dir_recursive_absolute(OUT)
	ground = StandardMaterial3D.new(); ground.albedo_texture = load("res://assets/textures/sand_albedo.jpg"); ground.normal_enabled = true
	ground.normal_texture = load("res://assets/textures/sand_normal.jpg"); ground.uv1_triplanar = true; ground.uv1_world_triplanar = true; ground.uv1_scale = Vector3.ONE * 0.3
	env = load("res://world/sea_env.gd").new(); add_child(env)
	cam = Camera3D.new(); cam.fov = 75; cam.near = 0.05; cam.far = 1500; add_child(cam); cam.current = true
	suit = SpotLight3D.new(); suit.spot_range = 32; suit.spot_angle = 26; suit.light_energy = 7.0; suit.light_color = Color(1.0, 0.94, 0.84); suit.position = Vector3(0.28, -0.22, 0.05)
	suit.spot_attenuation = 0.9; suit.shadow_enabled = true; cam.add_child(suit)
	var want := OS.get_environment("PP_ENV_SHOTS")
	for n in ["shelf", "up", "slope", "deep", "trench", "room", "room_day", "flooded", "moonpool", "above", "split", "night", "storm", "body", "lens", "line", "low", "perf", "game"]:
		if want != "" and not n in want.split(","): continue
		await call("_" + n)

# ------------------------------------------------------------------------------------------------- stage
func _place(depth: float) -> Vector3:
	var z := -100.0
	while -WorldGen.height(0, z) < depth and z < 1880.0: z += 4.0
	# the flattest spot nearby
	var best := Vector3(0, WorldGen.height(0, z), z); var flat := INF
	for i in 400:
		var q := Vector3((i % 20 - 10) * 9.0, 0, z + (i / 20 - 10) * 3.0); q.y = WorldGen.height(q.x, q.z)
		if absf(-q.y - depth) > depth * 0.12: continue
		var f := 0.0
		for d in [Vector2(8, 0), Vector2(-8, 0), Vector2(0, 8), Vector2(0, -8), Vector2(5, 14), Vector2(-5, 14)]: f = maxf(f, absf(WorldGen.height(q.x + d.x, q.z + d.y) - q.y))
		if f < flat: flat = f; best = q
	return best

func _stage(depth: float, noon := true, hour := 0.42) -> Vector3:
	if set_: set_.queue_free()
	set_ = Node3D.new(); add_child(set_)
	var p := Vector3(0, WorldGen.height(0, 0), 0) if depth < 30.0 else _place(depth)
	var top := p.y
	for x in range(-5, 10): for z in range(-3, 4): top = maxf(top, WorldGen.height(p.x + x, p.z + z))
	p.y = top - 0.2
	Sim.reset(Vector3(p.x, p.y + 0.9, p.z) - Vector3(3.75, 0, 2.5))
	Sim.time = ((hour if noon else 0.98) - 0.33) * Defs.DAY_LENGTH
	_terrain(p); _base(); _props(p)
	env.start(true)
	return p

func _terrain(c: Vector3) -> void:
	var n := 150; var cell := 1.0; var o := Vector3(c.x - n * cell * 0.5, 0, c.z - n * cell * 0.5)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in n: for x in n:
		var p := o + Vector3(x, 0, z) * cell; p.y = WorldGen.height(p.x, p.z) + 0.25 * sin(p.x * 0.9) * cos(p.z * 0.7)
		st.set_uv(Vector2(x, z)); st.add_vertex(p)
	for z in n - 1: for x in n - 1:
		var a := z * n + x
		for i in [a, a + 1, a + n, a + 1, a + n + 1, a + n]: st.add_index(i)
	st.generate_normals(); st.generate_tangents()
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = ground; set_.add_child(m)

func _wall(k: MeshKit, key: Vector4i, window: bool) -> void:
	var c := Structure.face_center(key); var rot := [Vector3(0, 90, 0), Vector3(90, 0, 0), Vector3.ZERO][key.w] as Vector3
	k.xf = Transform3D(Basis.from_euler(rot * PI / 180.0), c)
	if window:
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.45, 2.5, 0.16), Vector3(s * 1.025, 0, 0), "paint_white", 0.03); k.box(Vector3(1.6, 0.45, 0.16), Vector3(0, s * 1.025, 0), "paint_white", 0.03)
		k.box(Vector3(1.6, 1.6, 0.03), Vector3.ZERO, "glass", 0.0); k.bolts(Vector2(1.85, 1.85), Vector3(0, 0, 0.08))
	else:
		k.box(Vector3(2.5, 2.5, 0.12), Vector3.ZERO, "paint_white" if key.w != 1 else "steel", 0.02)
		for s in [-1.0, 1.0]: k.box(Vector3(0.12, 2.5, 0.2), Vector3(s * 0.8, 0, 0), "paint_orange" if key.w != 1 else "steel_dark", 0.02)
	k.xf = Transform3D.IDENTITY

func _base() -> void:
	var b := Sim.base; var k := MeshKit.new()
	var rooms := [[], []]
	for x in 3: for z in 2: rooms[0].append(Vector3i(x, 0, z))
	for x in 2: for z in 2: rooms[1].append(Vector3i(3 + x, 0, z))
	for r in rooms:
		for c: Vector3i in r:
			for d in Structure.DIRS:
				if r.has(c + d): continue
				var key := Structure.face_key(c, d)
				if b.panels.has(key): continue
				var win := (d.z == 1 and c.x in [0, 1, 4]) or (d.x == 1 and c.x == 2)
				var pool := d.y == -1 and c == Vector3i(0, 0, 0)
				b.set_panel(key, "window" if win else ("moonpool" if pool else "hull"))
				if not pool: _wall(k, key, win)
	b.rebuild_compartments()
	for c in b.compartments: c.water = 0.0; c.mix = GasMix.air(Defs.ATM, c.volume, 293.0)
	k.box(Vector3(1.4, 0.9, 0.6), Vector3(5.6, 0.5, 0.5), "paint_teal", 0.04).box(Vector3(1.2, 0.5, 0.04), Vector3(5.6, 0.65, 0.81), "black").quad(Vector2(0.9, 0.3), Vector3(5.6, 0.65, 0.832), Mats.glow(Color(1, 0.6, 0.2), 1.6))
	k.cyl(0.35, 1.5, Vector3(3.2, 0.85, 0.6), "paint_orange").box(Vector3(0.8, 0.6, 0.8), Vector3(10.2, 0.4, 1.0), "paint_yellow", 0.03)
	var mi := k.node(); mi.transform = b.xform; set_.add_child(mi)
	for x in [2.5, 5.5, 10.0]:
		var strip := MeshKit.new(); strip.box(Vector3(0.9, 0.05, 0.16), Vector3.ZERO, Mats.glow(Color(1.0, 0.82, 0.58), 5.0)); var s := strip.node(false); s.position = b.xform * Vector3(x, 2.38, 2.5); set_.add_child(s)
		var o := OmniLight3D.new(); o.position = b.xform * Vector3(x, 2.1, 2.5); o.omni_range = 6.5; o.light_energy = 1.7; o.light_color = Color(1.0, 0.84, 0.62); o.shadow_enabled = x < 6.0; set_.add_child(o)

func _props(p: Vector3) -> void:
	var k := MeshKit.new()
	for q in [Vector3(-7, 0, 6), Vector3(-8.2, 0, 7.4), Vector3(3, 0, 11), Vector3(9, 0, 14)]:
		var y := WorldGen.height(p.x + q.x, p.z + q.z) - p.y
		k.box(Vector3.ONE * 1.1, q + Vector3(0, y + 0.45, 0), "paint_yellow" if q.x < 0 else "steel", 0.05, Vector3(6, q.x * 20.0, 4))
	var py := WorldGen.height(p.x - 9, p.z + 1) - p.y
	k.cyl(0.08, 5.0, Vector3(-9, py + 2.5, 1), "steel_dark").box(Vector3(0.5, 0.35, 0.4), Vector3(-9, py + 5.0, 1.1), "paint_orange", 0.03, Vector3(-30, 0, 0))
	k.quad(Vector2(0.4, 0.26), Vector3(-9, py + 4.9, 1.34), Mats.glow(Color(0.95, 0.97, 1.0), 14.0), Vector3(30, 0, 0))
	var m := k.node(); m.position = p; set_.add_child(m)
	# see-through things in front of, inside and far beyond the haze
	var bm := StandardMaterial3D.new(); bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.albedo_color = Color(0.7, 0.9, 0.95, 0.22); bm.roughness = 0.05; bm.rim_enabled = true; env.haze_fade(bm)
	var bk := MeshKit.new()
	for i in 60:
		var g := [Vector3(1.5, 0.6, 11.5), Vector3(6.5, 1.0, 4.0), Vector3(16, 1, -22)][i % 3] as Vector3
		bk.sphere(0.03 + 0.05 * fposmod(i * 0.37, 1.0), g + Vector3(0.4 * sin(i * 2.1), i * 0.09, 0.4 * cos(i * 1.3)), bm, 10)
	var bn := bk.node(false); bn.position = p; set_.add_child(bn)
	var s := SpotLight3D.new(); s.position = p + Vector3(-9, py + 4.9, 1.4); s.rotation_degrees = Vector3(-36, 200, 0); s.spot_range = 26; s.spot_angle = 30; s.light_energy = 14.0
	s.light_color = Color(0.92, 0.97, 1.0); s.shadow_enabled = true; s.spot_attenuation = 1.0; set_.add_child(s)

func _look(from: Vector3, to: Vector3, lamp := false) -> void:
	cam.position = from; cam.look_at(to); suit.visible = lamp
func _snap(name_: String) -> void:
	for i in 26: await get_tree().process_frame
	await T.shot(OUT + name_ + ".png", 2)

# ------------------------------------------------------------------------------------------------- views
func _shelf() -> void:
	var p := _stage(24)
	_look(p + Vector3(-5, 3.4, 15), p + Vector3(1, 1.6, 0)); await _snap("shelf")
	_look(p + Vector3(-14, 2.0, -9), p + Vector3(-4, 1.5, 2)); await _snap("shelf_b")
func _up() -> void:
	var p := _stage(24)
	_look(p + Vector3(-4, 4, 10), p + Vector3(6, 19, -4)); await _snap("up")
	_look(Vector3(p.x, -5, p.z + 10), Vector3(p.x + 10, -3.4, p.z - 4)); await _snap("near_top")
func _slope() -> void:
	var p := _stage(60)
	_look(p + Vector3(-4, 3.4, 14), p + Vector3(1, 1.6, 0), true); await _snap("slope")
func _deep() -> void:
	var p := _stage(180)
	_look(p + Vector3(-3, 3.2, 15), p + Vector3(-1, 1.6, 0)); await _snap("deep")
	_look(p + Vector3(8, 2.2, 13), p + Vector3(-7, 0.8, 6), true); await _snap("deep_lamp")
func _trench() -> void:
	var p := _stage(800)
	_look(p + Vector3(-13, 4.5, 14), p + Vector3(0, 1.4, 1)); await _snap("trench")
	_look(p + Vector3(12, 2.0, 22), p + Vector3(6, 1.0, 12), true); await _snap("trench_lamp")
func _room() -> void:
	var p := _stage(180)
	_look(p + Vector3(2.9, 2.5, -1.5), p + Vector3(-2.2, 1.7, 3)); await _snap("room")
func _room_day() -> void:
	var p := _stage(24)
	_look(p + Vector3(2.9, 2.5, -1.5), p + Vector3(-2.2, 1.9, 3)); await _snap("room_day")
func _flooded() -> void:
	var p := _stage(60)
	Sim.base.compartments[0].water = Sim.base.compartments[0].volume * 0.42; env._mark_hulls(); env._levels.clear()
	_look(p + Vector3(2.9, 2.6, -1.5), p + Vector3(-2.2, 1.5, 3)); await _snap("room_half")
	Sim.base.compartments[0].water = Sim.base.compartments[0].volume; env._mark_hulls(); env._levels.clear()
	_look(p + Vector3(2.9, 2.4, -1.5), p + Vector3(-2.2, 1.7, 3)); await _snap("room_full")
	_look(p + Vector3(-3, 3.2, 9), p + Vector3(1, 1.8, 0)); await _snap("room_full_outside")
func _moonpool() -> void:
	var p := _stage(60)
	_look(p + Vector3(0.6, 2.7, 0.6), p + Vector3(-2.6, 0.7, -1.4)); await _snap("moonpool")
func _above() -> void:
	_stage(24)
	_look(Vector3(0, 1.7, 30), Vector3(-20, 0.6, 0)); await _snap("above")
	_stage(24, true, 0.262); _look(Vector3(0, 1.7, 30), Vector3(22, 1.9, 40)); await _snap("above_dawn")
func _split() -> void:
	var p := _stage(24)
	var q := Vector3(p.x, 0, p.z + 14); q.y = env.surface_height(q) + 0.004
	_look(q, q + Vector3(3, -0.4, -8)); await _snap("split")
	q.y = -0.6; _look(q, q + Vector3(3, 0.1, -8)); await _snap("just_under")
func _night() -> void:
	var p := _stage(24, false)
	_look(p + Vector3(-5, 3.4, 15), p + Vector3(1, 1.6, 0)); await _snap("night")
func _storm() -> void:
	env.set_storm(1.0); var p := _stage(24)
	_look(p + Vector3(-5, 3.4, 15), p + Vector3(1, 1.6, 0)); await _snap("storm")
	_look(Vector3(0, 3.2, 30), Vector3(-20, 1.0, 0)); await _snap("storm_above")
	env.set_storm(0.0)
func _body() -> void:
	var p := _stage(60)
	_look(p + Vector3(-4, 3.4, 14), p + Vector3(1, 1.6, 0), true)
	for e in ["narcosis", "hypoxia", "co2", "cns", "cold", "pain", "blackout"]:
		env.set_effects({e: 0.75}); await get_tree().create_timer(1.0).timeout; await _snap("fx_" + e)
	env.set_effects({}); await get_tree().create_timer(1.6).timeout
func _lens() -> void:
	var p := _stage(60)
	_look(p + Vector3(2.9, 2.5, -1.5), p + Vector3(-2.2, 1.7, 3)); await _snap("room60")
	env._lens = 1.0; await T.shot(OUT + "fx_lens.png", 10)

func _line() -> void:
	var p := _stage(24); var c := Sim.base.compartments[0]; c.water = c.volume * 0.5; env._mark_hulls(); env._levels.clear()
	var y := Sim.base.to_world(Vector3(0, c.level(), 0)).y
	_look(Vector3(p.x + 2.6, y + 0.006, p.z - 1.2), Vector3(p.x - 2.2, y - 0.1, p.z + 2.4)); await _snap("line_room")
	var q := Vector3(p.x, 0, p.z + 14); q.y = env.surface_height(q)
	_look(q, q + Vector3(3, -0.2, -8))
	for i in 40:                                             # ride the wave so that the line crosses the lens
		cam.position.y = env.surface_height(cam.position) + 0.006; await get_tree().process_frame
	await T.shot(OUT + "line_sea.png", 1)
func _low() -> void:
	env.set_quality("low"); var p := _stage(24); _look(p + Vector3(-5, 3.4, 15), p + Vector3(1, 1.6, 0)); await _snap("low_shelf"); env.set_quality("medium")

## GPU milliseconds of the whole look (haze, lamps, shafts, caustics, surface, snow, SSAO, glow, body effects) against a bare environment.
func _gpu(frames := 50) -> float:
	var v := get_viewport().get_viewport_rid(); var c: RID = env._caustics.get_viewport_rid(); var t := 0.0
	for i in 25: await get_tree().process_frame
	for i in frames:
		await get_tree().process_frame
		t += RenderingServer.viewport_get_measured_render_time_gpu(v) + (RenderingServer.viewport_get_measured_render_time_gpu(c) if env._caustics.render_target_update_mode == SubViewport.UPDATE_ALWAYS else 0.0)
	return t / frames
func _bare(on: bool) -> void:
	env.set_process(not on)
	for n in [env._pass, env._surface, env._snow]: n.visible = not on
	env.environment.glow_enabled = not on
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); RenderingServer.viewport_set_measure_render_time(env._caustics.get_viewport_rid(), true)
	print("  size ", get_viewport().get_visible_rect().size, " window ", DisplayServer.window_get_size())
	for depth in [24.0, 180.0]:
		var p := _stage(depth); _look(p + Vector3(-5, 3.4, 15), p + Vector3(1, 1.6, 0), true)
		env.set_quality("medium"); _bare(true); var bare: float = await _gpu(); _bare(false)
		for q in ["low", "medium", "high"]:
			env.set_quality(q); var full: float = await _gpu()
			env.set_effects({"narcosis": 0.5, "co2": 0.5}); await get_tree().create_timer(0.8).timeout; var fx: float = await _gpu(); env.set_effects({}); await get_tree().create_timer(1.5).timeout
			var t0 := Time.get_ticks_usec()
			for i in 200: env._process(0.0)
			print("  %d m %s: bare %.2f ms, with sea %.2f ms (+%.2f), body effects +%.2f, script %.2f ms" % [int(depth), q, bare, full, full - bare, fx - full, (Time.get_ticks_usec() - t0) / 200000.0])
			if q == "medium": T.check(fx - bare < 5.0, "medium look with body effects stays under 5 ms GPU at %d m (%.2f)" % [int(depth), fx - bare])
	env.set_quality("medium"); _bare(false)

## The real game scene with whatever systems exist.
func _game() -> void:
	if set_: set_.queue_free()
	cam.current = false; env.queue_free(); await get_tree().process_frame
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); env = Game.env
	var b := Sim.base; var rooms: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(2, 1, 0), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	for c in rooms:
		for d in Structure.DIRS:
			if not rooms.has(c + d): b.set_panel(Structure.face_key(c, d), "moonpool" if d.y == -1 and c == Vector3i(0, 1, 0) else ("window" if d.z == 1 else "hull"))
	b.rebuild_compartments()
	for c in b.compartments: c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(b.xform.origin.y + 2.5), c.volume, 293.0)
	for x in [1.25, 5.0]:
		var o := OmniLight3D.new(); o.omni_range = 6; o.light_energy = 1.6; o.light_color = Color(1.0, 0.86, 0.66); o.shadow_enabled = true; g.add_child(o); o.global_position = b.to_world(Vector3(x, 4.6, 2.0))
	for i in 90: await get_tree().process_frame
	print("  systems ", g.sys.keys(), " lights ", env._lights.size(), " hulls ", env._hulls.size(), " panes ", env._panes.size())
	await T.shot(OUT + "game_player.png")
	cam.current = true; suit.visible = false
	if Game.ui and "visible" in Game.ui: Game.ui.set("visible", false)
	var o := Sim.base.xform.origin
	for v in [["game_out", Vector3(-10, 4, 16), 0.42], ["game_out_night", Vector3(12, 3, 12), 0.98], ["game_far", Vector3(-26, 7, 24), 0.42]]:
		Sim.time = (float(v[2]) - 0.33 + 1.0) * Defs.DAY_LENGTH
		_look(o + v[1], o + Vector3(2.5, 2.5, 2.5)); await _snap(v[0])
	_look(o + Vector3(6.6, 4.3, 0.8), o + Vector3(0.4, 3.0, 2.8)); await _snap("game_in")
	Sim.time = (0.42 - 0.33 + 1.0) * Defs.DAY_LENGTH; _look(o + Vector3(3.6, 4.3, 3.8), o + Vector3(0.6, 2.6, 1.0)); await _snap("game_pool")
	g.queue_free()
