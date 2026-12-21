extends LampVisual
## Twin tubes in a pressed tray with a wire guard. The only lamp that casts shadows, and only near the player.
func build() -> void:
	DevKit.add(self, "light_ceiling", _model); glow = DevKit.add(self, "light_ceiling_tubes", func(k: MeshKit) -> void: for z in [-0.065, 0.065]: k.cyl(0.0165, 0.98, Vector3(0, -0.092, z), DevGlow.mat(), Vector3(0, 0, 90), 12, 0.0), Vector3.ZERO, Vector3.ZERO, false)
	glow_level = 2.2; shadow_range = 7.5; var o := OmniLight3D.new(); o.omni_range = 8.5; o.omni_attenuation = 1.0; o.light_size = 0.12; o.shadow_bias = 0.06; light(o, 2.1, Vector3(0, -0.34, 0)); o.light_specular = 0.0; settle()   # any highlight becomes a white streak on the ceiling
func _model(k: MeshKit) -> void:
	k.box(Vector3(1.16, 0.045, 0.20), Vector3(0, -0.0225, 0), "paint_white", 0.008); for s in [-1.0, 1.0]: k.box(Vector3(1.16, 0.010, 0.095), Vector3(0, -0.062, s * 0.100), "paint_white", 0.0, Vector3(s * 28, 0, 0)); k.box(Vector3(0.05, 0.075, 0.21), Vector3(s * 0.535, -0.075, 0), "paint_white", 0.010); k.box(Vector3(0.012, 0.03, 0.19), Vector3(s * 0.505, -0.092, 0), "black", 0.0)
	for z in [-0.065, 0.065]: for s in [-1.0, 1.0]: k.cyl(0.018, 0.02, Vector3(s * 0.495, -0.092, z), "steel", Vector3(0, 0, 90), 12, 0.0)
	for i in 7: k.tube(PackedVector3Array([Vector3(-0.42 + i * 0.14, -0.060, -0.135), Vector3(-0.42 + i * 0.14, -0.136, -0.115), Vector3(-0.42 + i * 0.14, -0.136, 0.115), Vector3(-0.42 + i * 0.14, -0.060, 0.135)]), 0.0030, "steel", 5, 0.03)
	for z in [-0.09, 0.0, 0.09]: k.cyl(0.0030, 1.04, Vector3(0, -0.139, z), "steel", Vector3(0, 0, 90), 5, 0.0)
	DevKit.ports(k, def, 0.02)
