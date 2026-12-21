extends MachineVisual
## Oil-filled tank with cooling tubes and three porcelain bushings.
func build() -> void:
	DevKit.add(self, "transformer", _model); dial(0.050, Vector3(-0.10, 0.02, 0.246), Vector3.ZERO, "A", 0.85).times(50); dial(0.050, Vector3(0.06, 0.02, 0.246), Vector3.ZERO, "V", 0.62).times(10); lamp(0.013, Vector3(0.155, 0.045, 0.246)); settle()

func _model(k: MeshKit) -> void:
	for y in [-0.27, 0.13]: k.box(Vector3(0.56, 0.045, 0.03), Vector3(0, y, 0.015), "steel_dark", 0.004); for s in [-1.0, 1.0]: DevKit.bolt(k, 0.013, Vector3(s * 0.25, y, 0.03))
	k.box(Vector3(0.42, 0.50, 0.21), Vector3(0, -0.07, 0.135), "paint_green", 0.02); k.box(Vector3(0.46, 0.030, 0.25), Vector3(0, 0.185, 0.137), "paint_green", 0.006); k.box(Vector3(0.46, 0.030, 0.25), Vector3(0, 0.218, 0.137), "paint_green", 0.006); k.box(Vector3(0.45, 0.006, 0.24), Vector3(0, 0.2015, 0.137), "rubber", 0.0)
	for i in 6: for s in [-1.0, 1.0]: k.cyl(0.010, 0.074, Vector3(-0.19 + i * 0.076, 0.2, 0.137 + s * 0.108), "steel", Vector3.ZERO, 6, 0.0)
	for s in [-1.0, 1.0]:                                     # radiator tubes down the sides
		for i in 4: k.tube(PackedVector3Array([Vector3(s * 0.20, 0.10, 0.055 + i * 0.05), Vector3(s * 0.262, 0.10, 0.055 + i * 0.05), Vector3(s * 0.262, -0.25, 0.055 + i * 0.05), Vector3(s * 0.20, -0.25, 0.055 + i * 0.05)]), 0.015, "paint_green", 8, 0.04)
	for i in 3:                                               # bushings
		k.lathe(PackedVector2Array([Vector2(0.040, 0), Vector2(0.040, 0.012), Vector2(0.022, 0.018), Vector2(0.042, 0.034), Vector2(0.021, 0.044), Vector2(0.038, 0.060), Vector2(0.019, 0.070), Vector2(0.033, 0.086), Vector2(0.015, 0.098), Vector2(0.012, 0.115), Vector2(0, 0.115)]), Vector3(-0.13 + i * 0.13, 0.232, 0.14), "ceramic", Vector3.ZERO, 16)
		k.cyl(0.011, 0.034, Vector3(-0.13 + i * 0.13, 0.36, 0.14), "brass", Vector3.ZERO, 8, 0.002)
	k.tube(PackedVector3Array([Vector3(-0.13, 0.368, 0.14), Vector3(-0.13, 0.385, 0.14), Vector3(0.0, 0.385, 0.14), Vector3(0.0, 0.368, 0.14)]), 0.006, "copper", 6, 0.01)
	k.cyl(0.016, 0.07, Vector3(0.18, 0.262, 0.20), "steel", Vector3.ZERO, 10, 0.003); k.box(Vector3(0.36, 0.135, 0.012), Vector3(0, 0.025, 0.240), "paint_white", 0.004)
	DevKit.plate(k, "TRANSFORMER\nOIL 14 L", Vector3(0, -0.13, 0.240), Vector3.ZERO, 0.036); DevKit.hazard(k, Vector2(0.38, 0.028), Vector3(0, -0.285, 0.240)); DevKit.text(k, "IN", Vector3(-0.17, 0.125, 0.240), Vector3.ZERO, 0.032, DevKit.CHALK); DevKit.text(k, "OUT", Vector3(0.165, 0.125, 0.240), Vector3.ZERO, 0.032, DevKit.CHALK)
	k.cyl(0.018, 0.04, Vector3(-0.15, -0.325, 0.19), "brass", Vector3.ZERO, 8, 0.004); DevKit.ports(k, def, 0.05)

func draw() -> void:
	dials[0].value = num("flow", 2600.0) / 24.0 / 250.0; dials[1].value = 24.0 / 50.0 * num("in_load", 100.0) * 0.01 if has_power() else 0.0
