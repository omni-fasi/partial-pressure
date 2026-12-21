class_name ToolCutter
extends HeldTool
## Rock cutter and plasma cutter. Works anything with mine(work); chews slowly on creatures.

const RANGE := 3.4
var mk2 := false
var _beam: MeshInstance3D
var _core: MeshInstance3D
var _light: OmniLight3D
var _chips: GPUParticles3D
var _sparks: GPUParticles3D
var _tip: StandardMaterial3D
var _coils: Node3D
var _on := false
var _end := Vector3.ZERO
var _normal := Vector3.UP
var _bite := false                          ## the beam is on something it can cut
var _sting := 0.0
var _loop: AudioStreamPlayer3D
var _title := ""
var _t := 0.0
var _recoil := 0.0

static func shell(k: MeshKit, m: Callable, plasma: bool) -> void:
	var body: Material = m.call("paint_dark" if plasma else "paint_orange"); var y := 0.088
	k.box(Vector3(0.036, 0.115, 0.046), Vector3(0, -0.004, 0.004), m.call("rubber"), 0.010, Vector3(-9, 0, 0))
	k.box(Vector3(0.084, 0.086, 0.190), Vector3(0, y, -0.010), body, 0.016).box(Vector3(0.088, 0.020, 0.120), Vector3(0, y + 0.018, 0.000), m.call("paint_white"), 0.004)
	for i in 4: k.box(Vector3(0.050, 0.006, 0.006), Vector3(0, y - 0.024 + i * 0.014, 0.086), m.call("black"), 0.0)
	k.cyl(0.036, 0.040, Vector3(0, y, -0.120), m.call("steel_dark"), Vector3(90, 0, 0), 20, 0.005)
	k.cyl(0.026, 0.180, Vector3(0, y, -0.210), m.call("steel_dark"), Vector3(90, 0, 0), 20)
	if plasma:
		k.cyl(0.040, 0.022, Vector3(0, y, -0.300), m.call("brass"), Vector3(90, 0, 0), 24, 0.005)
		for i in 3:
			var a := i * TAU / 3.0 + PI / 2; k.box(Vector3(0.010, 0.010, 0.085), Vector3(cos(a) * 0.030, y + sin(a) * 0.030, -0.345), m.call("steel"), 0.003, Vector3(0, 0, rad_to_deg(a)))
		k.box(Vector3(0.030, 0.034, 0.120), Vector3(0.050, y + 0.010, -0.005), m.call("paint_yellow"), 0.006)
	else:
		for i in 5: k.ring(0.029, 0.0050, Vector3(0, y, -0.160 - i * 0.022), m.call("steel"), Vector3(90, 0, 0), 20, 6)
		k.cyl(0.030, 0.026, Vector3(0, y, -0.285), m.call("hazard"), Vector3(90, 0, 0), 20, 0.003)
		k.lathe(PackedVector2Array([Vector2(0.026, 0.0), Vector2(0.026, 0.020), Vector2(0.015, 0.062), Vector2(0.010, 0.074), Vector2(0.006, 0.074), Vector2(0.006, 0.05)]), Vector3(0, y, -0.296), m.call("copper"), Vector3(-90, 0, 0), 20)
	k.box(Vector3(0.030, 0.072, 0.034), Vector3(0, y - 0.066, -0.190), m.call("rubber"), 0.009, Vector3(6, 0, 0))
	k.cyl(0.021, 0.014, Vector3(0, y + 0.050, 0.044), m.call("brass"), Vector3(28, 0, 0), 18).cyl(0.0175, 0.003, Vector3(0, y + 0.0575, 0.048), m.call("paint_white"), Vector3(28, 0, 0), 18, 0.0).box(Vector3(0.002, 0.002, 0.014), Vector3(0.003, y + 0.0600, 0.045), m.call("paint_orange"), 0.0, Vector3(28, 30, 0))
	k.tube(PackedVector3Array([Vector3(-0.030, y - 0.010, 0.080), Vector3(-0.045, y - 0.040, 0.130), Vector3(-0.030, -0.080, 0.170), Vector3(0.020, -0.260, 0.200)]), 0.011, m.call("rubber" if plasma else "rubber_orange"), 9, 0.05)
	k.tube(PackedVector3Array([Vector3(0, 0.048, -0.050), Vector3(0, 0.016, -0.056), Vector3(0, 0.002, -0.028), Vector3(0, 0.008, -0.012)]), 0.0045, m.call("steel_dark"), 8, 0.012)

func build() -> void:
	two_handed = true; rest = Vector3(0.185, -0.245, -0.430); tilt = Vector3(3, 7, 0); muzzle = Vector3(0, 0.088, -0.385 if mk2 else -0.370)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m, mk2)
	ToolShapes.fist(k, Transform3D.IDENTITY, 1.0, m, sleeve, true)
	ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(0.10, 0.35, 0.12)), Vector3(0, 0.020, -0.190)), -1.0, m, sleeve, false, 0.017, Vector3(0.55, -0.42, 0.74))
	add_model(k)
	var hue := Color(0.80, 0.72, 1.0) if mk2 else Color(1.0, 0.62, 0.28)
	_tip = ToolShapes.view("glow:%s:1.0" % hue.to_html(false)).duplicate(); _tip.emission_energy_multiplier = 0.0
	var g := MeshKit.new(); g.cyl(0.0085, 0.030, Vector3(0, 0.088, muzzle.z + 0.026), _tip, Vector3(90, 0, 0), 12, 0.003)
	_coils = Node3D.new(); add_child(_coils)
	if mk2:
		for i in 3: g.ring(0.0275, 0.0035, Vector3(0, 0.088, -0.165 - i * 0.030), _tip, Vector3(90, 0, 0), 20, 6)
	add_model(g, _coils)
	_beam = ray_node(hue, 1.6, 0.020); _core = ray_node(Color(1.0, 0.96, 0.90), 4.0, 0.0040)
	_light = glint(hue, 5.0)
	_chips = particles(26, 0.9, _chip_mesh(), 2.6, -1.6, 60.0); _sparks = particles(40, 0.35, spark_mesh(hue, 5.0), 3.6, -1.0, 50.0)

static func _chip_mesh() -> Mesh:
	var b := BoxMesh.new(); b.size = Vector3(0.015, 0.011, 0.014); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.42, 0.38, 0.33); m.roughness = 0.95; b.material = m
	return b

func use(dt: float, primary: bool, _secondary: bool, _just: bool, _just2: bool) -> void:
	_on = primary; eased(primary, dt); effort = 0.18 * working; loud = 0.75 * working; _title = ""; _bite = false
	_sting = maxf(0.0, _sting - dt)
	if primary and _loop == null: _loop = Sfx.attach_loop("cutter_loop", self)
	elif not primary and _loop: _loop.queue_free(); _loop = null
	if not primary: return
	var h := player.interactor.hit
	if h.is_empty() or player.interactor.distance > RANGE:
		_end = player.eye_pos() + player.look_dir() * RANGE; _normal = -player.look_dir(); return
	_end = h.position; _normal = h.normal
	var rock := owner_with(h.collider, "mine")
	if rock:
		_bite = true
		var got: Variant = rock.call("mine", float(Registry.item(item_id).get("power", 1.0)) * dt * lerpf(0.5, 1.0, player.physio.speed_factor()))
		if got is Dictionary:
			for id: String in got:
				if int(got[id]) <= 0: continue
				player.give(id, got[id]); Sfx.play("pickup", _end); _recoil = 1.0
				var fx := Game.sys("fx")
				if fx and fx.has_method("burst"): fx.burst("chips", _end, _normal, 1.0)
		return
	var beast := owner_with(h.collider, "hit")
	if beast:
		_bite = true
		if _sting <= 0.0: _sting = 0.25; beast.call("hit", 4.0 if not mk2 else 9.0, player)

func animate(dt: float) -> void:
	_t += dt; _recoil = maxf(0.0, _recoil - dt * 4.0)
	var f := 0.8 + 0.2 * sin(_t * 71.0) * sin(_t * 43.0)
	_tip.emission_energy_multiplier = working * working * 7.0 * f + (0.25 if mk2 else 0.0)
	position += Vector3(sin(_t * 90.0), sin(_t * 77.0), 0.0) * 0.0012 * working + Vector3(0, 0, _recoil * 0.02)
	if working > 0.05 and _on:
		var a := muzzle_world()
		stretch(_beam, a, _end, (0.7 + 0.5 * f) * working); stretch(_core, a, _end, f * working)
	else: _beam.visible = false; _core.visible = false
	var hot := _on and player.interactor.distance <= RANGE
	_light.visible = working > 0.05 and hot
	if _light.visible: _light.global_position = _end + _normal * 0.18; _light.light_energy = 1.5 * working * f
	for p: GPUParticles3D in [_chips, _sparks]:
		p.emitting = hot and (p == _sparks or _bite)
		if p.emitting: p.global_transform = Transform3D(_facing(_normal), _end + _normal * 0.02)

static func _facing(n: Vector3) -> Basis: return Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT)

func stow() -> void:
	_on = false; working = 0.0; _beam.visible = false; _core.visible = false; _light.visible = false; _chips.emitting = false; _sparks.emitting = false
	if _loop: _loop.queue_free(); _loop = null

func info() -> Dictionary: return {"title": "", "lines": [], "actions": [act("primary", "Cut")], "progress": 0.0} if player.interactor.distance <= RANGE and owner_with(player.interactor.hit.get("collider"), "mine") else {}
