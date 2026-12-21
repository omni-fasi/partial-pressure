extends LampVisual
## Two sealed heads on a tripod mast, aimed at the ground in front.
func build() -> void:
	DevKit.add(self, "light_flood", _model); glow = DevKit.add(self, "light_flood_lens", func(k: MeshKit) -> void: for s in [-1.0, 1.0]: k.cyl(0.108, 0.012, _lens(s) * Vector3(0, 0, 0.076), DevGlow.mat(), _aim(s) + DevKit.UP, 22, 0.0), Vector3.ZERO, Vector3.ZERO, false)
	glow_level = 3.2
	for s in [-1.0, 1.0]: var l := SpotLight3D.new(); l.spot_range = 24.0; l.spot_angle = 42.0; l.spot_angle_attenuation = 0.8; l.spot_attenuation = 0.9; light(l, 5.5, _lens(s) * Vector3(0, 0, 0.14), Vector3(-_aim(s).x, _aim(s).y + 180.0, 0), 70.0); l.light_volumetric_fog_energy = 1.6
	settle()
static func _aim(s: float) -> Vector3: return Vector3(22, s * 20.0, 0)
static func _lens(s: float) -> Transform3D: return Transform3D(Basis.from_euler(_aim(s) * (PI / 180.0)), Vector3(s * 0.215, 2.20, 0.06))
func _model(k: MeshKit) -> void:
	for i in 3:
		var a := TAU * i / 3.0; var d := Vector3(sin(a), 0, cos(a)); k.tube(PackedVector3Array([Vector3(0, 0.86, 0) + d * 0.05, d * 0.335 + Vector3(0, 0.05, 0)]), 0.021, "paint_yellow", 9, 0.0); k.tube(PackedVector3Array([Vector3(0, 0.36, 0) + d * 0.04, d * 0.22 + Vector3(0, 0.40, 0)]), 0.010, "steel_dark", 6, 0.0); k.cyl(0.055, 0.04, d * 0.34 + Vector3(0, 0.02, 0), "concrete", Vector3.ZERO, 14, 0.008)
	k.cyl(0.035, 1.20, Vector3(0, 0.88, 0), "paint_yellow", Vector3.ZERO, 14, 0.0); k.cyl(0.026, 0.80, Vector3(0, 1.80, 0), "steel", Vector3.ZERO, 12, 0.0); k.cyl(0.050, 0.07, Vector3(0, 1.48, 0), "steel_dark", Vector3.ZERO, 14, 0.006); k.cyl(0.055, 0.05, Vector3(0, 0.88, 0), "steel_dark", Vector3.ZERO, 14, 0.006); k.cyl(0.010, 0.07, Vector3(0.05, 1.48, 0), "paint_red", Vector3(0, 0, 90), 8, 0.0)
	k.box(Vector3(0.52, 0.045, 0.05), Vector3(0, 2.02, 0), "steel_dark", 0.008); k.box(Vector3(0.18, 0.24, 0.11), Vector3(0, 1.20, 0.07), "paint_white", 0.012); DevKit.bolt_frame(k, Vector2(0.15, 0.21), 2, 2, Vector3(0, 1.20, 0.125), Vector3.ZERO, 0.007); DevKit.hazard(k, Vector2(0.13, 0.018), Vector3(0, 1.265, 0.125)); DevKit.text(k, "FLOOD", Vector3(0, 1.225, 0.125), Vector3.ZERO, 0.036); DevKit.toggle(k, Vector3(0, 1.165, 0.125))
	for s in [-1.0, 1.0]:
		var old := k.xf; k.xf = _lens(s)
		k.lathe(PackedVector2Array([Vector2(0, -0.135), Vector2(0.050, -0.130), Vector2(0.085, -0.085), Vector2(0.115, -0.020), Vector2(0.125, 0.020), Vector2(0.125, 0.075), Vector2(0.135, 0.080), Vector2(0.135, 0.100), Vector2(0.112, 0.100), Vector2(0.108, 0.070)]), Vector3.ZERO, "paint_yellow", DevKit.UP, 26); DevKit.fins(k, Vector2(0.13, 0.17), 0.035, 6, Vector3(0, 0, -0.105), Vector3(0, 180, 0), "steel_dark", 0.007); DevKit.bolt_circle(k, 0.1235, 8, Vector3(0, 0, 0.100), Vector3.ZERO, 0.007, "steel")
		for i in 2: k.box(Vector3(0.250, 0.006, 0.006), Vector3(0, 0, 0.112), "steel", 0.0, Vector3(0, 0, 45 + i * 90))
		k.xf = old; k.tube(PackedVector3Array([Vector3(s * 0.215, 2.03, 0.02), Vector3(s * 0.215, 2.07, 0.02)]), 0.016, "steel", 8, 0.0); k.tube(PackedVector3Array([_lens(s) * Vector3(0, -0.02, -0.13), Vector3(s * 0.14, 2.05, -0.06), Vector3(0.03 * s, 1.92, -0.03), Vector3(0.02 * s, 1.32, 0.04)]), 0.009, "rubber", 6, 0.06)
	k.tube(PackedVector3Array([Vector3(0, 1.08, 0.07), Vector3(0, 0.98, 0.07), Vector3(-0.045, 0.70, 0.0), Vector3(0, 0.20, -0.06), Vector3(0, 0.20, -0.24)]), 0.013, "rubber", 7, 0.06); DevKit.ports(k, def, 0.03)
