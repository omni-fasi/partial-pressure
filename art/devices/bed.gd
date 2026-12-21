extends DeviceVisual
## Steel bunk: drawers under it, wool blanket turned down, reading lamp at the head (-Z).
const B := preload("res://art/devices/lib_b.gd")
func build() -> void: B.parts(self, "bed", _make)
func _make(k: MeshKit, d: MeshKit) -> void:
	# base with two drawers per side
	k.box(Vector3(0.9, 0.3, 1.94), Vector3(0, 0.2, 0), "paint_white", 0.015); k.box(Vector3(0.84, 0.06, 1.88), Vector3(0, 0.03, 0), "paint_dark", 0.0)
	for s in [-1.0, 1.0]: for z in [-0.48, 0.48]:
		k.box(Vector3(0.016, 0.22, 0.88), Vector3(0.456 * s, 0.2, z), "paint_teal", 0.006); DevKit.handle(k, 0.14, Vector3(0.464 * s, 0.23, z), Vector3(0, 90.0 * s, 0), "steel", 0.007, 0.022)
	for s in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(0.475 * s, 0.38, -1.0), Vector3(0.475 * s, 0.38, 1.0)]), 0.018, "steel", 8, 0.0)
	# head and foot frames
	for e in [[-1.02, 0.96], [1.02, 0.7]]:
		k.tube(PackedVector3Array([Vector3(-0.475, 0.0, e[0]), Vector3(-0.475, e[1], e[0]), Vector3(0.475, e[1], e[0]), Vector3(0.475, 0.0, e[0])]), 0.022, "paint_orange", 10, 0.12)
		k.box(Vector3(0.88, e[1] - 0.44, 0.014), Vector3(0, (e[1] + 0.36) * 0.5, e[0]), "paint_white", 0.004)
		for s in [-1.0, 1.0]: k.cyl(0.032, 0.02, Vector3(0.475 * s, 0.01, e[0]), "rubber", Vector3.ZERO, 12, 0.003)
	# mattress, sheet, blanket with a turned-down fold and a tucked foot
	var wool := B.cloth(Color(0.62, 0.17, 0.05)); var linen := B.cloth(Color(0.80, 0.77, 0.68))
	k.box(Vector3(0.86, 0.16, 1.96), Vector3(0, 0.44, 0), linen, 0.045)
	k.box(Vector3(0.9, 0.17, 1.24), Vector3(0, 0.452, 0.36), wool, 0.05); k.box(Vector3(0.905, 0.05, 0.2), Vector3(0, 0.532, -0.27), linen, 0.022)
	k.box(Vector3(0.905, 0.012, 0.05), Vector3(0, 0.5365, 0.62), B.cloth(Color(0.70, 0.62, 0.45)), 0.004); k.box(Vector3(0.905, 0.012, 0.05), Vector3(0, 0.5365, 0.74), B.cloth(Color(0.70, 0.62, 0.45)), 0.004)
	B.prism(k, PackedVector2Array([Vector2(-0.29, -0.03), Vector2(-0.24, -0.06), Vector2(0.24, -0.06), Vector2(0.29, -0.03), Vector2(0.29, 0.02), Vector2(0.2, 0.065), Vector2(0.0, 0.05), Vector2(-0.2, 0.065), Vector2(-0.29, 0.02)]), 0.34, Vector3(0, 0.575, -0.72), linen, Vector3(-6, 0, 0), 0.05)
	# head end: shelf, book, reading lamp
	k.box(Vector3(0.36, 0.014, 0.1), Vector3(-0.22, 0.76, -0.96), "steel", 0.003)
	k.box(Vector3(0.022, 0.13, 0.08), Vector3(-0.34, 0.832, -0.965), B.red(), 0.003).box(Vector3(0.03, 0.11, 0.08), Vector3(-0.312, 0.822, -0.965), "paint_teal", 0.003).box(Vector3(0.018, 0.12, 0.08), Vector3(-0.284, 0.827, -0.965), "paint_yellow", 0.003, Vector3(0, 0, -8))
	k.tube(PackedVector3Array([Vector3(0.28, 0.8, -1.0), Vector3(0.28, 0.8, -0.92), Vector3(0.28, 0.88, -0.86)]), 0.008, "steel", 8, 0.03)
	k.lathe(PackedVector2Array([Vector2(0.012, 0.03), Vector2(0.026, 0.02), Vector2(0.045, -0.04), Vector2(0.04, -0.04), Vector2(0.02, 0.01)]), Vector3(0.28, 0.87, -0.84), "paint_orange", Vector3(-30, 0, 0), 18); k.cyl(0.034, 0.004, Vector3(0.28, 0.843, -0.824), Mats.glow(Color(1.0, 0.78, 0.45), 2.2), Vector3(-30, 0, 0), 14, 0.0)
	B.plate(d, "BERTH", Vector3(0.0, 0.62, 1.028), 0.022)
