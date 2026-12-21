extends MachineVisual
## A stack of bipolar plates squeezed between two end castings by tie rods: hydrogen on the left, oxygen on the right.
var panel: DevScreen

func build() -> void:
	DevKit.add(self, "fuel_cell", _model)
	panel = screen(Vector2(0.24, 0.125), 13, 4, Vector3(-0.20, 1.045, 0.2935)); dial(0.050, Vector3(0.06, 1.045, 0.272), Vector3.ZERO, "V", 0.75).times(10); dial(0.050, Vector3(0.21, 1.045, 0.272), Vector3.ZERO, "A", 0.6).times(50); lamp(0.014, Vector3(0.345, 1.065, 0.272)); settle()

func _model(k: MeshKit) -> void:
	DevKit.feet(k, 0.96, 0.62, 0.06); k.box(Vector3(0.92, 0.20, 0.58), Vector3(0, 0.155, 0), "paint_white", 0.02); DevKit.grille(k, Vector2(0.34, 0.12), Vector3(-0.22, 0.16, 0.291), Vector3.ZERO, 5); DevKit.cover(k, Vector2(0.34, 0.14), Vector3(0.22, 0.16, 0.291))
	# the stack
	for i in 25: k.box(Vector3(0.013, 0.46 if i % 6 else 0.49, 0.42 if i % 6 else 0.45), Vector3(-0.264 + i * 0.022, 0.57, 0.02), "graphite" if i % 6 else "copper", 0.0)
	k.box(Vector3(0.54, 0.44, 0.40), Vector3(0, 0.57, 0.02), "rubber", 0.0)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.055, 0.56, 0.52), Vector3(s * 0.305, 0.57, 0.02), "paint_green", 0.014)
		for z in [-0.12, 0.02, 0.16]: k.box(Vector3(0.030, 0.48, 0.030), Vector3(s * 0.342, 0.57, z), "paint_green", 0.006)
		k.box(Vector3(0.05, 0.05, 0.54), Vector3(s * 0.31, 0.275, 0.02), "steel_dark", 0.006)
		k.cyl(0.07, 0.05, Vector3(s * 0.352, 0.45, 0.02), "steel", Vector3(0, 0, 90), 18, 0.006)
	for y in [0.335, 0.805]: for z in [-0.20, -0.05, 0.09, 0.24]:
		k.cyl(0.009, 0.72, Vector3(0, y, z), "steel", Vector3(0, 0, 90), 7, 0.0)
		for s in [-1.0, 1.0]: k.cyl(0.018, 0.016, Vector3(s * 0.342, y, z), "brass", Vector3(0, 0, 90), 6, 0.0)
	# gas manifolds, colour-banded
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.37, 0.45, 0.02), Vector3(s * 0.415, 0.45, 0.02), Vector3(s * 0.415, 0.40, 0.0), Vector3(s * 0.46, 0.40, 0.0)]), 0.030, "steel", 12, 0.02)
	k.tube(PackedVector3Array([Vector3(0.33, 0.33, -0.20), Vector3(0.40, 0.33, -0.20), Vector3(0.40, 0.15, -0.20), Vector3(0.40, 0.15, 0.0)]), 0.022, "copper", 10, 0.05)
	DevKit.plate(k, "H2", Vector3(-0.305, 0.72, 0.280), Vector3.ZERO, 0.032, "paint_red"); DevKit.plate(k, "O2", Vector3(0.305, 0.72, 0.280), Vector3.ZERO, 0.032, Mats.tint("paint_white", DevKit.PORT_COLOR.gas))
	# instrument head on posts
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.13, 0.05), Vector3(s * 0.30, 0.90, -0.05), "steel_dark", 0.006)
	k.box(Vector3(0.92, 0.26, 0.54), Vector3(0, 1.055, 0.0), "paint_white", 0.022); DevKit.frame(k, Vector2(0.28, 0.165), Vector3(-0.20, 1.045, 0.270), Vector3.ZERO, 0.02, 0.026, "black"); DevKit.bolt_frame(k, Vector2(0.86, 0.20), 4, 2, Vector3(0, 1.055, 0.270), Vector3.ZERO, 0.007)
	DevKit.text(k, "RUN", Vector3(0.345, 1.022, 0.270), Vector3.ZERO, 0.026); DevKit.plate(k, "FUEL CELL  3 kW", Vector3(0.0, 0.945, 0.270), Vector3.ZERO, 0.024); DevKit.hazard(k, Vector2(0.86, 0.022), Vector3(0, 0.075, 0.291))
	for s in [-1.0, 1.0]: DevKit.handle(k, 0.16, Vector3(s * 0.46, 1.06, 0), Vector3(0, s * 90, 0), "steel", 0.008, 0.035)
	k.tube(PackedVector3Array([Vector3(0.26, 0.80, -0.16), Vector3(0.26, 0.93, -0.16)]), 0.022, Mats.tint("rubber", Color(0.5, 0.03, 0.02)), 8); k.tube(PackedVector3Array([Vector3(-0.26, 0.80, -0.16), Vector3(-0.26, 0.93, -0.16)]), 0.022, "rubber", 8)
	DevKit.ports(k, def, 0.06)

func draw() -> void:
	var rated: float = def.get("rated", 3000.0); var out := num("output", 2100.0); var f := clampf(out / rated, 0.0, 1.0)
	dials[0].value = (30.0 - 6.0 * f) / 50.0 if working() else 0.0; dials[1].value = out / 24.0 / 250.0
	panel.line(0, "OUTPUT", DevScreen.DIM); panel.line(1, Fmt.watts(out), DevScreen.BRIGHT); panel.bar(2, 0, 13, f); var s := status_text(); panel.line(3, s.left(13).to_upper() if s != "" else "STACK OK", DevScreen.C_RED if s != "" else DevScreen.DIM)
