extends MachineVisual
## Caged beacon over a klaxon. The reflector turns and throws a bar of light round the room.
var drum: Node3D
var dome: MeshInstance3D
var beam: SpotLight3D
var fill: OmniLight3D
var level := 0
var _on := 0.0

func build() -> void:
	redraw = 0.2; DevKit.add(self, "alarm", _model); dome = DevKit.add(self, "alarm_dome", func(k: MeshKit) -> void: k.lathe(PackedVector2Array([Vector2(0.050, 0), Vector2(0.050, 0.055), Vector2(0.040, 0.085), Vector2(0.020, 0.100), Vector2(0, 0.103)]), Vector3(0, 0.082, 0.125), DevGlow.mat(), Vector3.ZERO, 18, true), Vector3.ZERO, Vector3.ZERO, false)
	drum = Node3D.new(); drum.position = Vector3(0, 0.125, 0.125); add_child(drum); beam = SpotLight3D.new(); beam.spot_range = 9.0; beam.spot_angle = 34.0; beam.spot_attenuation = 0.8; beam.position = Vector3(0, 0, -0.06); drum.add_child(beam)
	fill = OmniLight3D.new(); fill.position = Vector3(0, 0.13, 0.26); fill.omni_range = 3.0; add_child(fill); for l: Light3D in [beam, fill]: l.light_specular = 0.05; l.distance_fade_enabled = true; l.distance_fade_begin = 26.0; l.distance_fade_length = 8.0; l.visible = false
	lamp(0.010, Vector3(0.095, -0.150, 0.077)); settle()

func _model(k: MeshKit) -> void:
	k.box(Vector3(0.25, 0.375, 0.016), Vector3(0, 0, 0.008), "steel_dark", 0.004); for s in [-1.0, 1.0]: for y in [-0.165, 0.165]: DevKit.bolt(k, 0.009, Vector3(s * 0.105, y, 0.016), "steel")
	k.box(Vector3(0.235, 0.24, 0.060), Vector3(0, -0.062, 0.046), "paint_red", 0.014); k.box(Vector3(0.14, 0.055, 0.16), Vector3(0, 0.052, 0.090), "paint_red", 0.012); k.cyl(0.062, 0.022, Vector3(0, 0.080, 0.125), "steel_dark", Vector3.ZERO, 20, 0.004)
	k.lathe(PackedVector2Array([Vector2(0.018, 0.0), Vector2(0.022, 0.05), Vector2(0.036, 0.085), Vector2(0.066, 0.115), Vector2(0.090, 0.130), Vector2(0.093, 0.136), Vector2(0.088, 0.138), Vector2(0.062, 0.120), Vector2(0.030, 0.090), Vector2(0.012, 0.050)]), Vector3(0, -0.060, 0.070), "steel", DevKit.UP, 28, true); k.cyl(0.026, 0.05, Vector3(0, -0.060, 0.125), "steel_dark", DevKit.UP, 14, 0.010)
	for i in 6: var a := TAU * i / 6.0; k.tube(PackedVector3Array([Vector3(cos(a) * 0.063, 0.088, 0.125 + sin(a) * 0.063), Vector3(cos(a) * 0.063, 0.160, 0.125 + sin(a) * 0.063), Vector3(cos(a) * 0.012, 0.194, 0.125 + sin(a) * 0.012)]), 0.0032, "steel", 5, 0.03)
	k.ring(0.063, 0.0032, Vector3(0, 0.130, 0.125), "steel", Vector3.ZERO, 20, 5); k.cyl(0.014, 0.006, Vector3(0, 0.194, 0.125), "steel", Vector3.ZERO, 10, 0.0); DevKit.text(k, "ALARM", Vector3(-0.045, -0.155, 0.076), Vector3.ZERO, 0.038, DevKit.CHALK); DevKit.ports(k, def, 0.03)

func draw() -> void: level = int(num("danger", 2))
func animate(dt: float) -> void:
	_on = move_toward(_on, 1.0 if level > 0 and has_power() else 0.0, dt * 3.0) if dt > 0.0 else (1.0 if level > 0 and has_power() else 0.0); drum.rotation.y = fposmod(drum.rotation.y + dt * (6.5 if level > 1 else 3.6), TAU)
	var c := Color(1.0, 0.07, 0.03) if level != 1 else Color(1.0, 0.45, 0.05); var sweep := 0.55 + 0.45 * cos(drum.rotation.y + PI)
	DevGlow.put(dome, c, (0.25 + 1.25 * sweep) * _on, 0.0, Color(0.32, 0.02, 0.015) if level != 1 else Color(0.36, 0.14, 0.02)); beam.visible = _on > 0.01; fill.visible = beam.visible
	if beam.visible: beam.light_color = c; fill.light_color = c; beam.light_energy = 5.0 * _on; fill.light_energy = 0.9 * _on * sweep
