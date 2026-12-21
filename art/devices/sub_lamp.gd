extends DeviceVisual
## Caged forward lamp on a trunnion. The light is real.
const B := preload("res://art/devices/lib_b.gd")
var _lens: StandardMaterial3D
var _beam: SpotLight3D
var _now := 1.0

func build() -> void:
	B.parts(self, "sub_lamp", _make)
	_lens = B.own_glow(Color(1.0, 0.93, 0.78)); _lens.albedo_color = Color(0.55, 0.58, 0.58); _lens.emission_energy_multiplier = 4.0
	B.part(self, "sub_lamp_lens", func(k: MeshKit) -> void: k.lathe(PackedVector2Array([Vector2(0.132, 0.0), Vector2(0.11, 0.018), Vector2(0.06, 0.03), Vector2(0.0, 0.034)]), Vector3.ZERO, "black", Vector3(90, 0, 0), 24, true), Vector3(0, 0.0, 0.325), Vector3.ZERO, false).material_override = _lens
	if device == null: return                        # no light for icons and ghosts
	_beam = SpotLight3D.new(); _beam.position = Vector3(0, 0, 0.42); _beam.rotation_degrees = Vector3(-2, 180, 0); _beam.light_color = Color(1.0, 0.95, 0.84); _beam.spot_angle = 30.0; _beam.spot_angle_attenuation = 0.8; _beam.spot_attenuation = 0.7
	_beam.spot_range = 55.0; _beam.shadow_enabled = true; _beam.light_volumetric_fog_energy = 1.6; _beam.light_specular = 0.4; _beam.light_energy = 0.0
	_beam.distance_fade_enabled = true; _beam.distance_fade_begin = 90.0; _beam.distance_fade_shadow = 35.0; _beam.distance_fade_length = 20.0; add_child(_beam); _now = 0.0

func refresh(dt: float) -> void:
	if device == null: return
	var want: float = device.call("level") if device.has_method("level") else (device.powered if device.active else 0.0)
	_now = lerpf(_now, want, 1.0 - exp(-9.0 * dt)); _lens.emission_energy_multiplier = 6.0 * _now; _beam.light_energy = _now * float(device.def.get("lumens", 7.0)) * 1.6; _beam.visible = _now > 0.02

func _make(k: MeshKit, d: MeshKit) -> void:
	var z_ := Vector3(90, 0, 0)
	k.box(Vector3(0.2, 0.36, 0.022), Vector3(0, 0.0, 0.011), "steel_dark", 0.005); B.bolt_rect(d, Vector2(0.15, 0.31), 2, 2, Vector3(0, 0.0, 0.022), 0.012); k.cyl(0.045, 0.05, Vector3(0, 0, 0.045), "steel_dark", z_, 16, 0.005)
	k.box(Vector3(0.38, 0.05, 0.016), Vector3(0, 0, 0.075), "paint_orange", 0.003); for s in [-1.0, 1.0]: k.box(Vector3(0.012, 0.05, 0.17), Vector3(0.186 * s, 0, 0.15), "paint_orange", 0.003); k.cyl(0.03, 0.022, Vector3(0.186 * s, 0, 0.21), "steel", Vector3(0, 0, 90), 6, 0.003); k.cyl(0.016, 0.04, Vector3(0.17 * s, 0, 0.21), "steel", Vector3(0, 0, 90), 10, 0.0)
	# finned drum, reflector rim
	k.lathe(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.075, 0.105), Vector2(0.1, 0.13), Vector2(0.13, 0.2), Vector2(0.152, 0.27), Vector2(0.158, 0.3), Vector2(0.158, 0.33), Vector2(0.135, 0.335), Vector2(0.132, 0.322), Vector2(0.0, 0.322)]), Vector3.ZERO, "paint_white", z_, 32)
	for i in 5: k.cyl(0.096 + 0.014 * i, 0.007, Vector3(0, 0, 0.13 + 0.022 * i), "paint_white", z_, 26, 0.0)
	k.pipe_ring(0.166, 0.15, 0.02, Vector3(0, 0, 0.326), "brass", z_, 32); B.bolt_ring(d, B.along(Vector3(0, 0, 0.336), Vector3.BACK), 0.157, 8, 0.007)
	# cage
	for i in 3: var x := (i - 1) * 0.08; var h := sqrt(0.158 * 0.158 - x * x); k.tube(PackedVector3Array([Vector3(x, -h, 0.325), Vector3(x, -h * 0.9, 0.385), Vector3(x, h * 0.9, 0.385), Vector3(x, h, 0.325)]), 0.006, "steel_dark", 6, 0.04)
	k.tube(PackedVector3Array([Vector3(-0.158, 0, 0.325), Vector3(-0.142, 0, 0.391), Vector3(0.142, 0, 0.391), Vector3(0.158, 0, 0.325)]), 0.006, "steel_dark", 6, 0.04)
	B.hose(k, PackedVector3Array([Vector3(0, -0.13, 0.05), Vector3(0, -0.11, 0.09), Vector3(0, -0.07, 0.115)]), 0.011); B.ports(k, def, {"power": 0.0})
