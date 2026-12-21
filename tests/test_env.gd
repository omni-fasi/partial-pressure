extends Node3D
## Logic of the sea environment without rendering: room cells on the GPU texture, lamp choice, light by depth, states, body effects;
## then the real game scene, where hazards (storms, silt), settings (quality, effect strength) and fx (haze) drive it.
var T
var env: Node
var cam: Camera3D

func run() -> void:
	WorldGen.setup(1337); Sim.reset(Vector3(0, -24, 0)); Sim.time = 0.17 * Defs.DAY_LENGTH      # noon
	env = load("res://world/sea_env.gd").new(); add_child(env)
	cam = Camera3D.new(); cam.position = Vector3(3.75, -22.7, 1.25); add_child(cam); cam.current = true
	_sea(); _deep(); _rooms(); _lamps(); _hull_moves(); _surface(); _look(); _bodies(); _stay_alive()
	env.queue_free(); await get_tree().process_frame
	T.check(not get_tree().node_added.is_connected(env._on_node_added) if is_instance_valid(env) else true, "lets go of the tree when freed")
	await _in_game()

func _tick(n := 1, dt := 0.05) -> void:
	for i in n: env._process(dt)
func _go(p: Vector3) -> void:
	env._slow_t = 0.0; cam.position = p; _tick(60)
func _build(cells: Array[Vector3i], s: Structure, pane := Vector4i(-99, 0, 0, 0)) -> void:
	for c in cells:
		for d in Structure.DIRS:
			if not cells.has(c + d):
				var k := Structure.face_key(c, d); s.set_panel(k, "window" if k == pane else "hull")
	s.rebuild_compartments()

## What the shader would read for a world point: x = water fill of the cell, y = 1 inside a room; (-1, -1) = no hull there.
func _texel(p: Vector3) -> Vector2:
	for i in env._hulls.size():
		var q := Vector3.ZERO
		for r in 3: var w: Vector4 = env._rows[i * 3 + r]; q[r] = w.x * p.x + w.y * p.y + w.z * p.z + w.w
		var dim: Vector4 = env._dims[i]
		if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= dim.x or q.y >= dim.y or q.z >= dim.z: continue
		var at := (int(dim.w) + int(q.x) + (int(q.y) + int(q.z) * int(dim.y)) * int(dim.x)) * 2
		if env._cells[at + 1] > 0.5: return Vector2(env._cells[at], env._cells[at + 1])
	return Vector2(-1, -1)

func _sea() -> void:
	_go(cam.position)
	T.check(env.underwater > 0.95 and env.indoors < 0.05, "open sea counts as under water")
	var bright: float = env.sun.light_energy; var red: float = env.sun.light_color.r
	T.check(bright > 0.3, "daylight on the shelf (%.2f)" % bright); T.check(red < env.sun.light_color.b, "red is gone first")
	T.check(env.daylight(Vector3(0, -150, 0)) < 0.01 and env.daylight(Vector3(0, -5, 0)) > 0.5, "dark below 150 m, bright near the top")
	_go(Vector3(0, -400, 1040)); T.check(env.sun.light_energy < 0.004 and not env.sun.visible, "no sun in the deep"); T.check(not env._surface.visible, "surface is not drawn from the deep")
	T.check(env._caustics.render_target_update_mode == SubViewport.UPDATE_DISABLED, "caustics rest in the deep")

func _deep() -> void:
	_go(Vector3(0, -12, 0)); var top: float = env.environment.tonemap_exposure
	_go(Vector3(0, -400, 1040)); var low: float = env.environment.tonemap_exposure
	T.check(top < 1.2 and low > 2.0, "the eye opens as the daylight goes (%.2f near the top, %.2f deep)" % [top, low])
	T.check(env.visibility() > 55.0, "deep water is clear, darkness is what limits sight (%.0f m)" % env.visibility())
	var v: Vector3 = WorldGen.vents()[0]
	_go(v + Vector3(42, 12, 42))
	var glowing := false
	for i in env._lamp_n: glowing = glowing or is_equal_approx((env._lamp_pos[i] as Vector4).w, env.VENT_REACH)
	T.check(env._glow_vents.has(v) and glowing, "a vent 60 m off glows into the water")
	_go(v + Vector3(160, 12, 0)); T.check(not env._glow_vents.has(v), "but not from 160 m")
	var clear: float = env.visibility(); var blue: float = env._tint.x / env._tint.z; env.set_murk(1.0); _tick(200)
	T.check(env.visibility() < clear * 0.45, "silt cuts the sight (%.0f m, clear %.0f m)" % [env.visibility(), clear])
	T.check(env._tint.x / env._tint.z > blue * 4.0, "and turns the water grey-brown (%s)" % env._tint)
	env.set_murk(0.0); _tick(300); T.check(env.visibility() > clear * 0.9, "and settles again")

func _rooms() -> void:
	var b := Sim.base; _build([Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(1, 1, 0)], b, Vector4i(0, 0, 0, 2))
	var room: Compartment = b.compartments[0]; var inside := b.to_world(Vector3(1.25, 1.2, 1.25))
	_go(inside); T.near(_texel(inside).x, 1.0, 0.01, "a new room is full of sea"); T.check(env.underwater > 0.95, "flooded room is under water")
	room.water = 0.0; _tick(90); T.near(_texel(inside).x, 0.0, 0.01, "drained room reads dry"); T.check(env.indoors > 0.95 and env.underwater < 0.05, "standing in air")
	room.water = Defs.CELL_VOL; _tick(90)                    # two cells wide at the bottom: half a cell deep
	T.near(_texel(inside).x, 0.5, 0.02, "half-full cell reads half"); T.near(_texel(b.to_world(Vector3(3.7, 3.7, 1.2))).x, 0.0, 0.01, "upper cell stays dry")
	T.check(_texel(b.to_world(Vector3(1.2, -0.6, 1.2))) == Vector2(-1, -1), "outside the hull is sea"); T.check(env._flood_near, "caustics wake up for standing water")
	T.check(env._panes.size() == 1 and env._panes[0].out.is_equal_approx(Vector3(0, 0, 1)), "the window faces the sea")
	room.water = 0.0; _tick(90)

func _lamps() -> void:
	var b := Sim.base
	var o := OmniLight3D.new(); o.omni_range = 6; o.light_energy = 1.5; o.light_color = Color(1, 0.8, 0.6); add_child(o); o.global_position = b.to_world(Vector3(2.5, 2.0, 1.25))
	_go(b.to_world(Vector3(1.25, 1.6, 1.25))); _tick(60)
	T.check(env._room_lit > 0.4, "a lit room is lit (%.2f)" % env._room_lit); T.near(env._lamp_fx[0].x, 0.0, 0.001, "a lamp in the air does not light the water through walls")
	var lit: float = env.environment.ambient_light_energy
	_go(b.to_world(Vector3(1.25, 1.6, 7.0))); T.check(env._near.is_empty() and env._lit_panes.size() == 1 and env._lamp_n == 1, "from outside only the window glows")
	_go(b.to_world(Vector3(1.25, 1.6, 70.0))); T.check(env._lit_panes.size() == 1, "a lit window shows from 70 m")
	o.visible = false; _go(b.to_world(Vector3(1.25, 1.6, 1.25))); _tick(60); T.check(env._room_lit < 0.05 and env.environment.ambient_light_energy < lit * 0.6, "lamp off, room dark")
	var many: Array[Light3D] = []
	for i in 40:
		var s := SpotLight3D.new(); s.light_energy = 1.0 + (i % 7); s.spot_range = 20; add_child(s); s.global_position = b.to_world(Vector3(i, 3, 9)); many.append(s)
	_go(b.to_world(Vector3(2, 3, 7))); T.check(env._near.size() == env.QUALITY["medium"].lamps and env._lamp_n <= env.MAX_LAMPS, "never more lamps than the budget (%d)" % env._lamp_n)
	for i in env._near.size() - 1: T.check(env._score[i] >= env._score[i + 1], "best lamps first")
	for s in many: s.free()
	o.free(); _tick(); T.check(env._lights.is_empty() and env._near.is_empty(), "freed lamps are forgotten"); _tick(10)

func _hull_moves() -> void:
	var s := Sim.add_structure("sub", "Test", Transform3D(Basis(Vector3.UP, 0.7).rotated(Vector3.RIGHT, 0.2), Vector3(9, -20, 6)))
	_build([Vector3i(0, 0, 0), Vector3i(0, 0, 1)], s); s.compartments[0].water = 0.0
	_go(Vector3(9, -20, 12)); T.check(env._hulls.size() == 2, "base and sub both known")
	var p := Vector3(1.25, 1.25, 3.0); T.near(_texel(s.to_world(p)).x, 0.0, 0.01, "tilted sub is dry inside")
	s.xform.origin += Vector3(4, 1, 0); _tick(); T.near(_texel(s.to_world(p)).x, 0.0, 0.01, "and stays dry after moving"); T.check(_texel(s.to_world(p) - Vector3(4, 1, 0)).x < 0.0, "the sea closes behind it")
	Sim.remove_structure(s); _go(cam.position); T.check(env._hulls.size() == 1, "removed sub is dropped")
	# a base far bigger than the texture must be cropped around the camera, not dropped
	var big := Sim.add_structure("base", "Big", Transform3D(Basis.IDENTITY, Vector3(-300, -40, 0)))
	var cells: Array[Vector3i] = []
	for x in range(0, 60, 2): for z in range(0, 60, 6): cells.append(Vector3i(x, (x + z) % 16, z))
	_build(cells, big)
	for c in big.compartments: c.water = 0.0
	var in_big := big.to_world(Structure.cell_center(Vector3i(30, 14, 0) if cells.has(Vector3i(30, 14, 0)) else cells[cells.size() / 2]))
	_go(in_big); T.check(env._hulls.any(func(h): return h.s == big and h.cropped), "huge hull is cropped"); T.near(_texel(in_big).x, 0.0, 0.01, "and still right around the camera")
	Sim.remove_structure(big); _go(Vector3(3.75, -22.7, 6))

func _surface() -> void:
	var lo := INF; var hi := -INF
	for i in 400: var h: float = env.surface_height(Vector3(i * 1.7, 0, i * 0.9)); lo = minf(lo, h); hi = maxf(hi, h)
	T.check(hi < 0.5 and lo > -0.5 and hi - lo > 0.15, "calm waves (%.2f to %.2f)" % [lo, hi])
	env.set_storm(1.0); _tick(400); lo = INF; hi = -INF
	for i in 400: var h: float = env.surface_height(Vector3(i * 1.7, 0, i * 0.9)); lo = minf(lo, h); hi = maxf(hi, h)
	T.check(hi > 0.8 and hi < 3.0, "storm waves (%.2f to %.2f)" % [lo, hi]); var murky: float = env.visibility()
	env.set_storm(0.0); _tick(600); T.check(env.visibility() > murky * 1.2, "a storm costs visibility (%.0f m, calm %.0f m)" % [murky, env.visibility()])
	_go(Vector3(0, -1.5, 0)); _go(Vector3(0, 2.0, 0)); T.check(env.underwater < 0.05, "head above water")
	_go(Vector3(0, -2, 0)); cam.position.y = 2.0; _tick(); T.check(env._lens > 0.9 and env._post.visible, "water runs off the lens after surfacing"); _tick(80); T.check(env._lens <= 0.01, "and dries")

func _look() -> void:
	for q in ["low", "high", "nonsense", "medium"]: env.set_quality(q); _tick()
	T.check(env.quality == "medium", "unknown quality falls back")
	T.check(env._snow.mesh.get_surface_count() == 1, "snow mesh exists")
	var m := ShaderMaterial.new(); m.shader = load("res://art/shaders/underwater_snow.gdshader"); env.feed(m); env.feed(m); _tick()
	T.check((m.get_shader_parameter("ext") as Vector3).y > 0.01 and env._fed.count(m) == 1, "foreign materials get the water"); env.unfeed(m)
	var glass := StandardMaterial3D.new(); env.haze_fade(glass); T.check(glass.distance_fade_min_distance > glass.distance_fade_max_distance, "glass fades out with distance")

func _bodies() -> void:
	_go(Vector3(3.75, -22.7, 6)); _tick(80); T.check(not env._post.visible, "healthy diver pays nothing for effects")
	env.set_effects({"narcosis": 0.8, "blackout": 0.6, "unknown": 1.0}); _tick(60); T.check(env._post.visible, "effects show")
	T.near(env._post_mat.get_shader_parameter("narcosis"), 0.8, 0.03, "narcosis arrives")
	env.effect_strength = 0.0; _tick(); T.near(env._post_mat.get_shader_parameter("narcosis"), 0.0, 0.001, "accessibility switches distortion off"); T.near(env._post_mat.get_shader_parameter("blackout"), 0.6, 0.03, "but going dark still shows")
	env.effect_strength = 1.0; env.set_effects({}); _tick(120); T.check(not env._post.visible, "and they leave")
	env.flash(Color(1, 0, 0), 0.7); _tick(); T.check(env._post.visible and env._flash.a > 0.4, "flash"); env.flash(Color.WHITE, 0.1); T.check(env._flash.r > 0.9 and env._flash.g < 0.1, "a weak flash does not cut a strong one"); _tick(60); T.check(env._flash.a < 0.01, "flash fades")

func _stay_alive() -> void:
	cam.current = false; cam.free(); _tick(3)
	Sim.reset(Vector3(0, -24, 0)); cam = Camera3D.new(); add_child(cam); cam.current = true; cam.position = Vector3(0, -10, 0); env._slow_t = 0.0; _tick(5)
	T.check(env._hulls.is_empty(), "survives a new world")

func _in_game() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().physics_frame
	var sea: Node = Game.env
	T.check(sea != null and sea.has_method("set_storm"), "the game has a sea")
	if sea == null: g.queue_free(); return
	var calm: float = sea.visibility()
	T.check(calm > 40.0 and calm < 90.0, "clear water on the shelf (%.0f m)" % calm)
	var hz: Node = Game.sys("hazards")
	T.check(hz != null, "the game has hazards")
	if hz:
		var s: Array = hz.storms[0]
		Sim.time = float(s[0]) + float(s[1]) * 0.5
		for i in 6: await get_tree().physics_frame
		T.check(sea._storm_to > 0.5, "a storm from the schedule reaches the water (%.2f)" % sea._storm_to)
		hz.quake_now(0.8)
		T.check(sea._murk_to > 0.5, "a tremor stirs up silt (%.2f)" % sea._murk_to)
		for i in 40: sea._process(0.25)
		var murky: float = sea.visibility()
		T.check(murky < calm * 0.6, "silt and storm cut the visibility (%.0f m, calm %.0f m)" % [murky, calm])
		var fx: Node = Game.sys("fx")
		if fx and fx.has_method("_refresh_env"):
			fx._refresh_env()
			T.near(fx.blasts.fog_k, 1.8 / maxf(murky, 5.0), 0.001, "fx particles fade with the water")
	var q: Variant = Settings.value("video/quality"); var e: Variant = Settings.value("comfort/effects")
	Settings.put("video/quality", "high"); Settings.put("comfort/effects", 0.4); Settings.apply_world()
	T.check(sea.quality == "high" and is_equal_approx(sea.effect_strength, 0.4), "the options reach the water")
	Settings.put("video/quality", q); Settings.put("comfort/effects", e); Settings.apply_world()
	T.check(sea.quality == q, "and go back")
	g.queue_free()
	await get_tree().process_frame
