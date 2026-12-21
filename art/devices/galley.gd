extends DeviceVisual
## Ship's galley in one unit: two hot plates, oven, sink board, extractor shelf with the good pan on a hook.
const B := preload("res://art/devices/lib_b.gd")
var _hot: StandardMaterial3D
var _oven: StandardMaterial3D
var _lamp: DevLamp
var _fan: B.Rotor

func build() -> void:
	B.parts(self, "galley", _make)
	_hot = B.own_glow(Color(1.0, 0.25, 0.05)); _hot.albedo_color = Color(0.05, 0.045, 0.045); _hot.emission_energy_multiplier = 1.6
	B.part(self, "galley_plates", func(k: MeshKit) -> void:
		for x in [-0.45, -0.13]:
			for r in [0.028, 0.055, 0.082]: k.ring(r, 0.007, Vector3(x, 0.925, 0.05), "black", Vector3.ZERO, 22, 6), Vector3.ZERO, Vector3.ZERO, false).material_override = _hot
	_oven = B.own_glow(Color(1.0, 0.55, 0.18)); _oven.albedo_color = Color(0.04, 0.03, 0.02); _oven.emission_energy_multiplier = 0.7
	B.part(self, "galley_window", func(k: MeshKit) -> void: k.quad(Vector2(0.34, 0.16), Vector3(-0.29, 0.43, 0.3325), "black"), Vector3.ZERO, Vector3.ZERO, false).material_override = _oven
	_lamp = B.lamp(self, Vector3(-0.04, 0.775, 0.331)); _fan = B.fan(self, Vector3(0.0, 1.385, 0.06), 0.085, Vector3(90, 0, 0))

func refresh(dt: float) -> void:
	var e := B.effort(device); B.follow(_lamp, device, dt); _fan.spin(20.0 * e, dt); var s := 1.0 - exp(-0.8 * dt)
	_hot.emission_energy_multiplier = lerpf(_hot.emission_energy_multiplier, 2.6 * e, s); _oven.emission_energy_multiplier = lerpf(_oven.emission_energy_multiplier, 1.3 * e, s)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(1.34, 0.08, 0.6), Vector3(0, 0.04, -0.02), "paint_dark", 0.0); k.box(Vector3(1.4, 0.8, 0.66), Vector3(0, 0.48, -0.01), "paint_white", 0.015); k.box(Vector3(1.4, 0.035, 0.7), Vector3(0, 0.9, 0), "steel", 0.008)
	# oven left: door, window frame, bar handle, knobs
	k.box(Vector3(0.56, 0.42, 0.012), Vector3(-0.29, 0.42, 0.325), "paint_orange", 0.006); DevKit.frame(k, Vector2(0.4, 0.22), Vector3(-0.29, 0.43, 0.329), Vector3.ZERO, 0.03, 0.01, "steel_dark"); DevKit.handle(k, 0.44, Vector3(-0.29, 0.59, 0.33), Vector3.ZERO, "steel", 0.009, 0.018)
	k.box(Vector3(0.62, 0.13, 0.012), Vector3(-0.29, 0.775, 0.325), "paint_dark", 0.004)
	for i in 3: DevKit.knob(k, 0.021, Vector3(-0.52 + 0.13 * i, 0.775, 0.331), Vector3.ZERO, "steel_dark", [-60.0, 20.0, 80.0][i])
	# drawers and cupboard right
	for i in 3: k.box(Vector3(0.3, 0.17, 0.014), Vector3(0.2, 0.75 - 0.2 * i, 0.326), "paint_teal", 0.005); DevKit.handle(k, 0.11, Vector3(0.2, 0.79 - 0.2 * i, 0.333), Vector3.ZERO, "steel", 0.007, 0.016)
	k.box(Vector3(0.27, 0.57, 0.014), Vector3(0.52, 0.55, 0.326), "paint_teal", 0.005); DevKit.handle(k, 0.11, Vector3(0.42, 0.62, 0.333), Vector3(0, 0, 90), "steel", 0.007, 0.016); B.plate(d, "GALLEY", Vector3(0.52, 0.76, 0.333), 0.02)
	# top: plate tray, fiddle rail so nothing slides off
	k.box(Vector3(0.64, 0.01, 0.42), Vector3(-0.29, 0.919, 0.04), "black", 0.003); k.tube(PackedVector3Array([Vector3(-0.68, 0.9, 0.33), Vector3(-0.68, 0.96, 0.33), Vector3(0.68, 0.96, 0.33), Vector3(0.68, 0.9, 0.33)]), 0.008, "steel", 8, 0.03)
	# pot on the left plate, kettle on the right one
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.095, 0.0), Vector2(0.1, 0.01), Vector2(0.1, 0.13), Vector2(0.106, 0.133), Vector2(0.106, 0.14), Vector2(0.08, 0.158), Vector2(0.015, 0.166), Vector2(0.015, 0.18), Vector2(0.022, 0.186), Vector2(0.0, 0.196)]), Vector3(-0.45, 0.933, 0.05), "steel", Vector3.ZERO, 24)
	for s in [-1.0, 1.0]: DevKit.handle(k, 0.06, Vector3(-0.45 + 0.099 * s, 1.035, 0.05), Vector3(0, 90.0 * s, 0), "rubber", 0.007, 0.025)
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.08, 0.0), Vector2(0.088, 0.02), Vector2(0.08, 0.08), Vector2(0.05, 0.12), Vector2(0.02, 0.13), Vector2(0.012, 0.145), Vector2(0.0, 0.15)]), Vector3(-0.13, 0.933, 0.05), "paint_orange", Vector3.ZERO, 22, true)
	k.tube(PackedVector3Array([Vector3(-0.07, 0.99, 0.08), Vector3(-0.03, 1.0, 0.1), Vector3(-0.01, 1.055, 0.112)]), 0.012, "paint_orange", 8, 0.03); k.tube(PackedVector3Array([Vector3(-0.18, 1.03, 0.03), Vector3(-0.2, 1.12, 0.02), Vector3(-0.06, 1.12, 0.08), Vector3(-0.08, 1.03, 0.07)]), 0.007, "rubber", 8, 0.05)
	# board with a loaf-shaped fish tin, sink
	k.box(Vector3(0.24, 0.02, 0.32), Vector3(0.2, 0.928, 0.06), B.paint(Color(0.55, 0.33, 0.15)), 0.005); k.box(Vector3(0.012, 0.004, 0.2), Vector3(0.25, 0.941, 0.05), "steel", 0.0, Vector3(0, 12, 0)); k.box(Vector3(0.022, 0.014, 0.1), Vector3(0.272, 0.946, 0.19), "rubber", 0.003, Vector3(0, 12, 0))
	k.box(Vector3(0.26, 0.004, 0.34), Vector3(0.5, 0.919, 0.05), "steel_dark", 0.0); DevKit.frame(k, Vector2(0.3, 0.38), Vector3(0.5, 0.918, 0.05), Vector3(-90, 0, 0), 0.02, 0.008, "steel"); k.tube(PackedVector3Array([Vector3(0.5, 0.92, -0.18), Vector3(0.5, 1.12, -0.18), Vector3(0.5, 1.12, 0.0), Vector3(0.5, 1.07, 0.0)]), 0.011, "steel", 8, 0.05)
	# splashback, hood, hanging things
	k.box(Vector3(1.4, 0.5, 0.05), Vector3(0, 1.17, -0.315), "steel", 0.004)
	B.prism(k, PackedVector2Array([Vector2(-0.335, 1.28), Vector2(-0.335, 1.5), Vector2(-0.02, 1.5), Vector2(0.2, 1.4), Vector2(0.2, 1.37), Vector2(-0.02, 1.37), Vector2(-0.02, 1.28)]), 1.4, Vector3.ZERO, "paint_white", Vector3(0, -90, 0), 0.01)
	k.cyl(0.1, 0.006, Vector3(0.0, 1.367, 0.09), "black", Vector3.ZERO, 20, 0.0); k.tube(PackedVector3Array([Vector3(-0.6, 1.2, -0.29), Vector3(0.62, 1.2, -0.29)]), 0.006, "steel", 6, 0.0)
	for i in 4:
		var x: float = [0.08, 0.17, 0.26, -0.3][i]; k.box(Vector3(0.012, 0.13, 0.004), Vector3(x, 1.13, -0.285), "steel", 0.0)
		if i < 2: k.sphere(0.024, Vector3(x, 1.06, -0.28), "steel", 10)
		else: k.cyl(0.075 if i == 3 else 0.03, 0.016, Vector3(x, 1.02 if i == 3 else 1.05, -0.285), "black" if i == 3 else "steel", Vector3(90, 0, 0), 18, 0.004)
	B.ports(k, def, {"power": 0.0})
