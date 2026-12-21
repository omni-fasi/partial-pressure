extends LampVisual
## Bulkhead lamp: cast body, ribbed glass, bar guard.
func build() -> void:
	DevKit.add(self, "light_wall", _model); glow = DevKit.add(self, "light_wall_glass", func(k: MeshKit) -> void: k.capsule(0.046, 0.35, Vector3(0, 0, 0.066), DevGlow.mat(), Vector3(0, 0, 90), 14), Vector3.ZERO, Vector3.ZERO, false)
	glow_level = 1.7; var o := OmniLight3D.new(); o.omni_range = 7.0; o.omni_attenuation = 1.1; light(o, 1.3, Vector3(0, 0, 0.36)); o.light_specular = 0.25; settle()
func _model(k: MeshKit) -> void:
	k.box(Vector3(0.48, 0.165, 0.030), Vector3(0, 0, 0.015), "paint_white", 0.012); k.box(Vector3(0.42, 0.125, 0.030), Vector3(0, 0, 0.040), "paint_grey", 0.014); DevKit.bolt_frame(k, Vector2(0.445, 0.130), 2, 2, Vector3(0, 0, 0.030), Vector3.ZERO, 0.009, "steel")
	for i in 5: k.tube(PackedVector3Array([Vector3(-0.15 + i * 0.075, -0.056, 0.050), Vector3(-0.15 + i * 0.075, -0.056, 0.128), Vector3(-0.15 + i * 0.075, 0.056, 0.128), Vector3(-0.15 + i * 0.075, 0.056, 0.050)]), 0.0045, "steel", 6, 0.035)
	k.tube(PackedVector3Array([Vector3(-0.185, 0, 0.055), Vector3(-0.185, 0, 0.130), Vector3(0.185, 0, 0.130), Vector3(0.185, 0, 0.055)]), 0.0045, "steel", 6, 0.03); k.box(Vector3(0.07, 0.04, 0.045), Vector3(0, 0.075, 0.035), "paint_white", 0.006); DevKit.ports(k, def, 0.02)
