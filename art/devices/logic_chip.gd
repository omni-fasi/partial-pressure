extends MachineVisual
## Open card cage: eight boards with pull tabs, a strip of address lamps that runs with the program, a two-line readout.
var strip: DevScreen
var panel: DevScreen
var _count := 0

func build() -> void:
	redraw = 0.14; DevKit.add(self, "logic_chip", _model); strip = screen(Vector2(0.325, 0.034), 16, 2, Vector3(-0.095, 0.158, 0.1645), Vector3.ZERO, Color(1.0, 0.16, 0.06)); panel = screen(Vector2(0.150, 0.150), 9, 6, Vector3(0.195, 0.090, 0.1705), Vector3.ZERO, DevScreen.GREEN); lamp(0.011, Vector3(0.252, -0.030, 0.156)); settle()

func _model(k: MeshKit) -> void:
	k.box(Vector3(0.58, 0.44, 0.016), Vector3(0, 0.005, 0.008), "steel_dark", 0.004); for s in [-1.0, 1.0]: for y in [-0.19, 0.20]: DevKit.bolt(k, 0.010, Vector3(s * 0.268, y, 0.016), "steel")
	# cage: open box around the boards
	k.box(Vector3(0.40, 0.022, 0.14), Vector3(-0.085, -0.170, 0.086), "paint_green", 0.004); k.box(Vector3(0.40, 0.062, 0.14), Vector3(-0.085, 0.160, 0.086), "paint_green", 0.006); k.box(Vector3(0.016, 0.34, 0.14), Vector3(-0.277, -0.01, 0.086), "paint_green", 0.004); k.box(Vector3(0.39, 0.29, 0.004), Vector3(-0.085, -0.015, 0.020), "black", 0.0)
	var tabs := ["paint_orange", "paint_white", "paint_yellow", "paint_teal", "paint_white", "paint_orange", "paint_red", "paint_white"]; var board := Mats.tint("paint_white", Color(0.05, 0.22, 0.12))
	for i in 8:
		var x := -0.250 + i * 0.0455; k.box(Vector3(0.0035, 0.280, 0.112), Vector3(x, -0.016, 0.080), board, 0.0); k.box(Vector3(0.028, 0.270, 0.004), Vector3(x + 0.010, -0.016, 0.137), "steel", 0.0); k.box(Vector3(0.022, 0.034, 0.014), Vector3(x + 0.010, 0.098, 0.144), tabs[i], 0.003); k.box(Vector3(0.022, 0.034, 0.014), Vector3(x + 0.010, -0.130, 0.144), tabs[i], 0.003)
		for j in 4: k.box(Vector3(0.012, 0.022, 0.006), Vector3(x + 0.010, 0.058 - j * 0.040, 0.141), "black" if (i * 3 + j) % 4 else "brass", 0.0)
	# control side
	k.box(Vector3(0.195, 0.395, 0.142), Vector3(0.197, 0.004, 0.085), "paint_white", 0.012); DevKit.frame(k, Vector2(0.178, 0.178), Vector3(0.195, 0.090, 0.156), Vector3.ZERO, 0.014, 0.020, "black"); k.box(Vector3(0.156, 0.156, 0.008), Vector3(0.195, 0.090, 0.158), "black", 0.0)
	DevKit.toggle(k, Vector3(0.140, -0.030, 0.156)); DevKit.toggle(k, Vector3(0.175, -0.030, 0.156), Vector3.ZERO, false); DevKit.text(k, "RUN  STEP", Vector3(0.158, -0.056, 0.156), Vector3.ZERO, 0.020); DevKit.knob(k, 0.024, Vector3(0.160, -0.110, 0.156)); DevKit.plate(k, "LOGIC", Vector3(0.236, -0.110, 0.156), Vector3.ZERO, 0.024); k.box(Vector3(0.341, 0.044, 0.006), Vector3(-0.095, 0.158, 0.158), "black", 0.0)
	k.tube(PackedVector3Array([Vector3(-0.22, -0.180, 0.10), Vector3(-0.22, -0.212, 0.10), Vector3(0.10, -0.212, 0.10), Vector3(0.10, -0.190, 0.10)]), 0.010, "rubber", 7, 0.02); DevKit.ports(k, def, 0.03)

func draw() -> void:
	var on := working(); if on: _count = (_count + 1) % 65536
	for i in 16: strip.put(0, i, char(7), DevScreen.BRIGHT if on and (_count >> (15 - i)) & 1 else DevScreen.DIM); strip.put(1, i, char(7), DevScreen.BRIGHT if on and (hash(_count / 3) >> i) & 1 else DevScreen.DIM)
	var rules: int = device.state.rules.size() if device and device.state.get("rules") is Array else 3; var watched: int = (device.call("data_devices") as Array).size() if device and _count % 8 == 0 and device.has_method("data_devices") else -1
	panel.line(0, "PROGRAM", DevScreen.INVERSE, 0); panel.line(1, "RUN" if on else "HALT", DevScreen.BRIGHT); panel.pair(2, "RULES", "%d" % rules); if watched >= 0 or device == null: panel.pair(3, "LINKS", "%d" % (watched if watched >= 0 else 7))
	panel.pair(4, "OUT", ("%.1f" % float(device.state.get("out", 0.0))).left(5) if device else "1.0"); panel.line(5, "" if DevKit.state_of(device) != DevKit.RED else "FAULT", DevScreen.C_RED)
