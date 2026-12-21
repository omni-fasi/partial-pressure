extends Node3D
## Contact sheets of the sea life. PP_SHOT picks a set: animals | big | plants | sea (default animals).
var T
const DIR := "/tmp/claude-1000/s/906258323848/scratchpad/life/"
const Models := preload("res://world/creatures/animal_models.gd")
var cam: Camera3D
var _sheet: Image
var _n := 0
var _cols := 2
var _rows := 2

func _studio(bg := Color(0.10, 0.22, 0.26), sun := 1.3, amb := 0.75) -> void:
	cam = Camera3D.new(); cam.fov = 40; cam.far = 400; add_child(cam); cam.current = true
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-55, 30, 0); l.shadow_enabled = true; l.light_energy = sun; l.light_color = Color(0.9, 1.0, 0.98); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.45, 0.62, 0.66); e.ambient_light_energy = amb; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true; we.environment = e; add_child(we)
func _begin(cols := 2, rows := 2) -> void: _cols = cols; _rows = rows; _n = 0; _sheet = Image.create(1600, 900 * 2 / cols * rows / 2 * 1, false, Image.FORMAT_RGB8)
func _snap() -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var w := 1600 / _cols; var h := w * 9 / 16; im.resize(w, h, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(_n % _cols * w, _n / _cols * h)); _n += 1
func _save(name_: String) -> void: _sheet.save_png(DIR + name_ + ".png"); print("SHOT ", DIR + name_ + ".png")
func _look(from: Vector3, at: Vector3) -> void: cam.global_position = from; cam.look_at(at, Vector3.UP if absf((at - from).normalized().y) < 0.98 else Vector3.BACK)

func _make(id: String, pos := Vector3.ZERO, jaw := 0.0, bend := 0.0, amp := 0.05, phase := 0.8) -> MeshInstance3D:
	var d := Models.get_model(id); var m := MeshInstance3D.new(); m.mesh = d.mesh; m.material_override = d.mat; m.position = pos; add_child(m)
	m.set_instance_shader_parameter("motion", Vector4(phase, amp * d.len, bend, jaw)); m.set_instance_shader_parameter("show", Vector4(1, 1, 0, 0))
	m.custom_aabb = AABB(Vector3.ONE * -80, Vector3.ONE * 160)
	return m
func _spine(id: String, curl: float) -> void:
	var d := Models.get_model(id); var p := PackedVector3Array(); var q := Vector3.ZERO; var a := 0.0; var st: float = d.len / 23.0
	for i in 24: p.append(q); a += curl * sin(i * 0.33); q += Vector3(sin(a), sin(i * 0.4) * 0.12, cos(a)) * st
	d.mat.set_shader_parameter("spine", p)

func run() -> void:
	match OS.get_environment("PP_SHOT"):
		"big": await _big()
		"plants": await _plants()
		"sea": await _sea()
		"all": await _animals(); await _big()
		_: await _animals()

func _animals() -> void:
	if cam == null: _studio()
	var t0 := Time.get_ticks_msec()
	for id in ["shiner", "chromis", "lampfish", "bass", "perch", "rattail", "ray", "crab", "vent_crab", "bell_jelly", "crown_jelly", "sitter"]: var d := Models.get_model(id); print("  ", id, " tris ", d.tris, " at ", Time.get_ticks_msec() - t0, " ms")
	_begin(2, 3)
	var x := _make("bass", Vector3.ZERO, 0.12, 0.15); _look(Vector3(0.62, 0.16, -0.62), Vector3(0, 0, 0.05)); await _snap(); x.queue_free()
	x = _make("perch", Vector3.ZERO, 0.05, -0.1); _look(Vector3(0.52, 0.05, -0.12), Vector3(0, 0, 0.02)); await _snap(); x.queue_free()
	x = _make("rattail", Vector3.ZERO, 0.2, 0.1); _look(Vector3(0.95, 0.15, -0.55), Vector3(0, 0, 0.06)); await _snap(); x.queue_free()
	x = _make("ray", Vector3.ZERO); x.set_instance_shader_parameter("show", Vector4(1, 1, 0.3, 0)); _look(Vector3(1.6, 1.5, -2.2), Vector3(0, 0, 0.35)); await _snap(); x.queue_free()
	x = _make("crab"); _look(Vector3(0.45, 0.38, -0.75), Vector3(0, 0.06, 0)); await _snap(); x.queue_free()
	x = _make("sitter", Vector3.ZERO, 0.35); _look(Vector3(1.0, 0.25, -1.2), Vector3(0, 0.05, -0.05)); await _snap(); x.queue_free()
	_save("animals1"); _begin(2, 3)
	x = _make("bell_jelly"); x.set_instance_shader_parameter("motion", Vector4(1.0, 1.0, 0.1, 0.1)); _look(Vector3(0.9, 0.1, -2.0), Vector3(0, -0.4, 0)); await _snap(); x.queue_free()
	x = _make("crown_jelly"); x.set_instance_shader_parameter("motion", Vector4(3.0, 1.0, 0.1, 0.1)); _look(Vector3(0.9, -0.2, -3.4), Vector3(0, -0.8, 0)); await _snap(); x.queue_free()
	for id in ["shiner", "chromis", "lampfish"]:
		var d := Models.get_model(id); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = d.mesh; mm.instance_count = 90
		for i in 90: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = d.mat; mi.custom_aabb = AABB(Vector3.ONE * -9, Vector3.ONE * 18); d.mat.set_shader_parameter("extent", Vector3(1.6, 0.7, 1.4)); d.mat.set_shader_parameter("drift", Vector3(-1, 0.1, 0.3)); d.mat.set_shader_parameter("drift_old", Vector3(-0.8, 0.0, -0.6)); add_child(mi)
		_look(Vector3(0, 0.1, -2.6), Vector3.ZERO); await _snap(); mi.queue_free()
	x = _make("crab"); _look(Vector3(0.05, 0.55, -0.62), Vector3(0, 0.05, 0)); await _snap(); x.queue_free()
	_save("animals2")

func _big() -> void:
	if cam == null: _studio()
	for id in ["courser", "harker", "tenant", "drover"]: print("  ", id, " tris ", Models.get_model(id).tris)
	_begin(2, 3)
	var x := _make("courser", Vector3.ZERO, 0.0, 0.08, 0.03); _look(Vector3(3.6, 0.7, -3.0), Vector3(0, 0.05, 0.2)); await _snap(); x.queue_free()
	x = _make("courser", Vector3.ZERO, 0.42, 0.0, 0.03); _look(Vector3(0.75, 0.05, -2.9), Vector3(0, 0, -0.9)); await _snap(); x.queue_free()
	_spine("harker", 0.09); x = _make("harker", Vector3.ZERO, 0.0, 0.0, 0.02); _look(Vector3(6.0, 1.6, -3.0), Vector3(0.2, 0, 3.0)); await _snap(); x.queue_free()
	_spine("harker", 0.05); x = _make("harker", Vector3.ZERO, 0.55, 0.0, 0.02); _look(Vector3(1.7, 0.25, -1.2), Vector3(0, 0, 0.75)); await _snap(); x.queue_free()
	x = _make("drover", Vector3.ZERO, 0.0, 0.03, 0.02); _look(Vector3(20, 5, -20), Vector3(0, 0, 0)); await _snap(); x.queue_free()
	x = _make("drover", Vector3.ZERO, 0.12, 0.0, 0.02); _look(Vector3(8, 0.5, -15), Vector3(0, 0, -8)); await _snap(); x.queue_free()
	_save("big1"); _begin(2, 3)
	_spine("tenant", 0.10); x = _make("tenant", Vector3.ZERO, 0.0, 0.0, 0.02); _look(Vector3(38, 12, -14), Vector3(4, 0, 22)); await _snap(); x.queue_free()
	_spine("tenant", 0.04); x = _make("tenant", Vector3.ZERO, 0.10, 0.0, 0.02); _look(Vector3(9.5, 1.6, -5.5), Vector3(0, 0, 3.5)); await _snap(); x.queue_free()
	x = _make("tenant", Vector3.ZERO, 0.75, 0.0, 0.02); _look(Vector3(2.2, -1.8, -8.5), Vector3(0, 0, 0)); await _snap(); x.queue_free()
	x = _make("tenant", Vector3.ZERO, 0.05, 0.0, 0.02); _look(Vector3(11, -1, 9), Vector3(0, 0, 10)); await _snap(); x.queue_free()
	x = _make("courser", Vector3.ZERO, 0.0, 0.0, 0.03); _look(Vector3(1.2, -2.2, -3.6), Vector3(0, 0, 0)); await _snap(); x.queue_free()
	x = _make("drover", Vector3.ZERO, 0.0, 0.03, 0.02); _look(Vector3(10, -16, -16), Vector3(0, 0, 0)); await _snap(); x.queue_free()
	_save("big2")

const Plants := preload("res://world/creatures/plant_models.gd")
func _plant(id: String, pos := Vector3.ZERO, far := false) -> MultiMeshInstance3D:
	var d := Plants.get_plant(id); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = d.far if far and d.far else d.mesh; mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY); mm.set_instance_custom_data(0, Color(0.4, 0.3 + 0.4 * randf(), 1.0, d.height))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = d.mat; mi.position = pos; mi.custom_aabb = AABB(Vector3.ONE * -20, Vector3.ONE * 40); add_child(mi); d.mat.set_shader_parameter("flow", Vector3(0.6, 0, 0.25)); return mi
func _plants() -> void:
	_studio(); var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); fl.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.36, 0.36, 0.30); fl.material_override = fm; add_child(fl)
	var t0 := Time.get_ticks_msec()
	for id in Plants.INFO: var d := Plants.get_plant(id); print("  ", id, " tris ", d.tris, " far ", d.far_tris, " at ", Time.get_ticks_msec() - t0)
	_begin(3, 6)
	for id in Plants.INFO:
		var x := _plant(id); var h: float = Plants.get_plant(id).height; var e := h * 0.62 + 0.25
		_look(Vector3(e * 1.3, h * 0.62 + 0.15, -e * 2.0), Vector3(0.1 * h, h * 0.46, 0)); await _snap(); x.queue_free()
	_save("plants")

# ------------------------------------------------------------------------------------------------- in the real sea
var sys := {}
var lamp: SpotLight3D
var flora: Node3D
var fauna: Node3D
func _go(pos: Vector3, at: Vector3, light := false, frames := 45) -> void:
	_look(pos, at); lamp.visible = light
	for i in frames: await get_tree().process_frame
func _on(x: float, z: float, up: float) -> Vector3: return Vector3(x, WorldGen.height(x, z) + up, z)
func _deep(want: float, x := 60.0) -> Vector3:
	for z in range(0, 1890, 6):
		if -WorldGen.height(x, z) >= want: return _on(x, z, 2.0)
	return _on(x, 1880, 2.0)
func _calm() -> void:
	for c in fauna.creatures: c.queue_free()
	fauna.creatures.clear()
func _sea() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Game.world = self; Game.state = Game.State.PLAYING; Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = 250.0; Sim.running = false
	cam = Camera3D.new(); cam.fov = 75; cam.far = 600; add_child(cam); cam.current = true; cam.position = _on(0, 0, 2.0)
	lamp = SpotLight3D.new(); lamp.spot_range = 42.0; lamp.spot_angle = 34.0; lamp.light_energy = 5.0; lamp.light_color = Color(1.0, 0.95, 0.86); lamp.position = Vector3(0.15, -0.12, 0); cam.add_child(lamp); lamp.visible = false
	for e in [["terrain", "res://world/terrain.gd"], ["env", "res://world/sea_env.gd"], ["flora", "res://world/flora.gd"], ["fauna", "res://world/fauna.gd"]]:
		var n: Node = load(e[1]).new(); n.name = e[0]; sys[e[0]] = n
		if e[0] == "env": Game.env = n
		add_child(n)
	for k in sys: if sys[k].has_method("start"): sys[k].start(true)
	flora = sys.flora; fauna = sys.fauna
	match OS.get_environment("PP_PART"):
		"b": await _deep_sea()
		"c": await _portraits()
		_: await _shelf()
	Game.world = null; Game.env = null

func _find(id: String, from: Vector3, r := 90.0) -> Vector3:
	var best := Vector3.INF
	for p in flora._patches.values():
		if p.kinds.has(id):
			var e: Dictionary = p.kinds[id]
			for i: int in e.n: if e.pos[i].distance_to(from) < r and (best == Vector3.INF or e.pos[i].distance_to(from) < best.distance_to(from)): best = e.pos[i]
	return best
func _shelf() -> void:
	_begin(2, 4); await _go(_on(0, 0, 2.0), _on(30, 0, 3.0)); await _snap()                      # the first look around
	var k := _find("kelp", Vector3(40, -24, 0)); await _go(k + Vector3(-9, 2.5, 3), k + Vector3(6, 6, 0), false, 60); await _snap()
	await _go(k + Vector3(2, 1.6, 6), k + Vector3(4, 9.5, -7)); await _snap()
	var c := _find("stag", k, 200.0); if c == Vector3.INF: c = _find("fan", k, 200.0)
	await _go(c + Vector3(-3.4, 1.9, 2.4), c + Vector3(1, 0.3, 0), false, 60); await _snap()
	var g := _find("grass", Vector3(20, -24, 20)); await _go(g + Vector3(-3, 1.0, 0), g + Vector3(6, 0.4, 2), false, 60); await _snap()
	var s: Node3D = null
	for q in fauna.creatures: if q.creature_id in ["shiner", "chromis"]: s = q
	if s == null: s = fauna.spawn("chromis", c + Vector3(2, 3, 0))
	s.fade = 1.0; await _go(s.global_position + Vector3(-3.4, -0.4, 1.6), s.global_position, false, 10); await _snap()
	_calm(); var o := _on(-40, 34, 3.0); await _go(o, o + Vector3(6, 0, 0), false, 60); var b: Node3D = fauna.spawn("courser", o + Vector3(4.2, 0.1, -1.6)); b.fade = 1.0; b.fwd = Vector3(0.25, 0, 1.0).normalized(); b.want_dir = b.fwd; b.speed = 2.0; await _go(o, o + Vector3(4, 0, 0), false, 12); _look(o, b.global_position); await _snap()
	var w := _deep(66.0); await _go(w + Vector3(0, 4, 0), w + Vector3(20, 9, 0), false, 60); _calm(); var d: Node3D = fauna.spawn("drover", w + Vector3(15, 8, 9)); d.fade = 1.0; d.fwd = Vector3(-0.55, 0, -0.8).normalized(); d._line = d.fwd; d.want_dir = d.fwd; await _go(w + Vector3(0, 4, 0), w + Vector3(15, 8, 3), false, 30); _look(cam.global_position, d.global_position + d.fwd * 3.0); await _snap()
	_save("sea_shelf")
func _deep_sea() -> void:
	_begin(2, 4); var v: Vector3 = WorldGen.vents()[0]; await _go(v + Vector3(-1, 3, 2), v + Vector3(8, 1, -4), true, 70); var w := _find("worms", v)
	await _go(w + (v - w).normalized() * 4.6 + Vector3(0, 1.9, 0), w + Vector3(0, 0.9, 0), true, 40); await _snap()
	var cr: Node3D = fauna.spawn("vent_crab", w + (v - w).normalized() * 2.6); cr.fade = 1.0; await _go(cr.global_position + Vector3(0.9, 0.7, 0.9), cr.global_position, true, 6); await _snap()
	var p := _deep(236.0, 240.0); await _go(p + Vector3(0, 0, 0), p + Vector3(10, -1, 4), true, 70); var n := _find("pen", p, 120.0); if n == Vector3.INF: n = _find("lily", p, 120.0)
	await _go(n + Vector3(-3, 1.6, 1.5), n + Vector3(1, 0.6, 0), false, 50); await _snap(); await _go(n + Vector3(-2.4, 1.3, 1.2), n + Vector3(1, 0.5, 0), true, 6); await _snap()
	_calm(); var s: Node3D = fauna.spawn("sitter", n + Vector3(2.6, 0, 0)); s.fade = 1.0; s.glow = 1.0; s.fwd = Vector3(-0.8, 0, 0.5).normalized(); var at: Vector3 = s.global_position; await _go(at + Vector3(-2.7, 0.6, 1.2), at + Vector3(0, 0.1, 0), false, 8); await _snap()
	_calm(); var e0 := n + Vector3(-3.8, 2.4, 2.4); var h: Node3D = fauna.spawn("harker", n + Vector3(-1.2, 2.5, 0.6)); h.lay(n + Vector3(-2.4, 2.4, -1.2), Vector3(-0.75, 0.0, 0.35).normalized()); h.fade = 1.0; await _go(e0, h.global_position, true, 6); _look(e0, h.global_position - h.fwd * 1.6); await _snap()
	var t := _deep(885.0); await _go(t + Vector3(0, 1, 0), t + Vector3(10, 3, 6), false, 80); await _snap()
	_calm(); var e: Node3D = fauna.spawn("tenant", t + Vector3(34, 14, -10)); e.lay(t + Vector3(16, 11, 22), Vector3(-0.25, 0, 0.95).normalized()); e.fade = 1.0; await _go(t + Vector3(0, 4, 0), t + Vector3(20, 11, 0), true, 14); await _snap()
	_save("sea_deep")
func _portraits() -> void: pass
