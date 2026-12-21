extends MachineVisual
## Two sealed cells strapped in a steel crate, terminals up, copper link between them.
var gauge: DevScreen

func build() -> void:
	DevKit.add(self, "battery_small", _model)
	gauge = screen(Vector2(0.20, 0.10), 9, 3, Vector3(0, 0.335, 0.2275))
	dial(0.047, Vector3(-0.21, 0.335, 0.212), Vector3.ZERO, "V", 0.62).times(10)
	lamp(0.012, Vector3(0.205, 0.365, 0.214)); settle()

func _model(k: MeshKit) -> void:
	DevKit.skid(k, 0.70, 0.46, 0.07)
	k.box(Vector3(0.66, 0.03, 0.42), Vector3(0, 0.085, 0), "steel_dark", 0.006)
	for s in [-1.0, 1.0]:                                     # the two cells
		var x: float = s * 0.158
		k.box(Vector3(0.29, 0.40, 0.35), Vector3(x, 0.30, 0), "paint_dark", 0.025)
		for i in 5: k.box(Vector3(0.022, 0.28, 0.372), Vector3(x + (i - 2) * 0.055, 0.33 if i != 2 else 0.33, -0.004), "paint_dark", 0.006)
		k.box(Vector3(0.302, 0.07, 0.362), Vector3(x, 0.525, 0), "paint_orange", 0.018)
		for z in [-0.10, 0.0, 0.10]: k.cyl(0.021, 0.016, Vector3(x + s * 0.09, 0.566, z), "rubber", Vector3.ZERO, 10, 0.004)
		k.cyl(0.026, 0.045, Vector3(x - s * 0.02, 0.578, 0.05), "brass", Vector3.ZERO, 12, 0.004); k.cyl(0.013, 0.03, Vector3(x - s * 0.02, 0.61, 0.05), "steel", Vector3.ZERO, 6, 0.0)
	k.box(Vector3(0.36, 0.010, 0.040), Vector3(0, 0.605, 0.05), "copper", 0.003)
	k.box(Vector3(0.17, 0.014, 0.062), Vector3(0, 0.617, 0.05), "rubber", 0.004)
	# frame with carrying bars
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.022, 0.46, 0.05), Vector3(s * 0.328, 0.32, 0.12), "steel", 0.004); k.box(Vector3(0.022, 0.46, 0.05), Vector3(s * 0.328, 0.32, -0.12), "steel", 0.004)
		k.tube(PackedVector3Array([Vector3(s * 0.328, 0.52, 0.12), Vector3(s * 0.328, 0.745, 0.12), Vector3(s * 0.328, 0.745, -0.12), Vector3(s * 0.328, 0.52, -0.12)]), 0.014, "steel", 8, 0.06)
		k.capsule(0.020, 0.15, Vector3(s * 0.328, 0.745, 0), "rubber", Vector3(90, 0, 0), 10)
	k.box(Vector3(0.674, 0.028, 0.012), Vector3(0, 0.445, 0.186), "steel", 0.003); k.box(Vector3(0.674, 0.028, 0.012), Vector3(0, 0.17, 0.186), "steel", 0.003)
	# instrument plate
	k.box(Vector3(0.56, 0.17, 0.028), Vector3(0, 0.335, 0.198), "paint_white", 0.008); DevKit.bolt_frame(k, Vector2(0.53, 0.14), 2, 2, Vector3(0, 0.335, 0.212), Vector3.ZERO, 0.007)
	DevKit.frame(k, Vector2(0.224, 0.122), Vector3(0, 0.335, 0.212), Vector3.ZERO, 0.014, 0.018, "black")
	DevKit.text(k, "CHARGE", Vector3(0.205, 0.31, 0.212), Vector3.ZERO, 0.026)
	DevKit.plate(k, "BATTERY  1 kWh", Vector3(0.0, 0.135, 0.186), Vector3.ZERO, 0.028)
	DevKit.text(k, "+", Vector3(0.158, 0.525, 0.181), Vector3.ZERO, 0.075, DevKit.INK); DevKit.text(k, "-", Vector3(-0.158, 0.525, 0.181), Vector3.ZERO, 0.075, DevKit.INK)
	# junction box feeding the power gland
	k.box(Vector3(0.17, 0.13, 0.10), Vector3(0, 0.685, -0.125), "paint_white", 0.012); DevKit.bolt_frame(k, Vector2(0.14, 0.10), 2, 2, Vector3(0, 0.685, -0.075), Vector3.ZERO, 0.006)
	k.box(Vector3(0.05, 0.05, 0.10), Vector3(0, 0.60, -0.125), "steel_dark", 0.004)
	k.tube(PackedVector3Array([Vector3(0.14, 0.61, 0.05), Vector3(0.14, 0.69, 0.05), Vector3(0.14, 0.70, -0.12), Vector3(0.08, 0.70, -0.12)]), 0.012, Mats.tint("rubber", Color(0.5, 0.03, 0.02)), 8, 0.05)
	k.tube(PackedVector3Array([Vector3(-0.14, 0.61, 0.05), Vector3(-0.14, 0.69, 0.05), Vector3(-0.14, 0.70, -0.12), Vector3(-0.08, 0.70, -0.12)]), 0.012, "rubber", 8, 0.05)
	DevKit.ports(k, def, 0.06)

func draw() -> void:
	var cap: float = def.get("capacity", 3.6e6); var f := clampf(float(device.state.charge) / cap, 0.0, 1.0) if device else 0.72
	gauge.line(0, "%d%%" % roundi(f * 100.0), DevScreen.BRIGHT if f > 0.15 else DevScreen.C_RED, 0); gauge.bar(1, 0, 9, f, DevScreen.NORMAL if f > 0.15 else DevScreen.C_RED)
	gauge.line(2, "%.2f kWh" % (f * cap / 3.6e6), DevScreen.DIM, 0); dials[0].value = 0.0 if f <= 0.0 else (22.0 + 4.0 * f) / 50.0
func has_power() -> bool: return device == null or float(device.state.charge) > 1.0
