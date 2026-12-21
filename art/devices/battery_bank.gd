extends MachineVisual
## Ten cells in an open rack: two shelves of five, copper bus along the top, instruments in the head.
var gauge: DevScreen
var cells: Array[DevLamp] = []

func build() -> void:
	DevKit.add(self, "battery_bank", _model)
	gauge = screen(Vector2(0.44, 0.17), 18, 5, Vector3(-0.30, 1.60, 0.330))
	dial(0.068, Vector3(0.15, 1.60, 0.312), Vector3.ZERO, "V", 0.62).times(10); dial(0.068, Vector3(0.36, 1.60, 0.312), Vector3.ZERO, "A", 0.9).times(110)
	lamp(0.016, Vector3(0.60, 1.645, 0.312))
	for i in 10: cells.append(DevLamp.make(self, 0.011, Vector3(-0.60 + (i % 5) * 0.30, 0.545 if i < 5 else 1.185, 0.298)))
	settle()

func _model(k: MeshKit) -> void:
	DevKit.skid(k, 1.60, 0.66, 0.09)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: k.box(Vector3(0.055, 1.66, 0.055), Vector3(sx * 0.772, 0.90, sz * 0.27), "paint_white", 0.008)
		k.box(Vector3(0.02, 0.60, 0.42), Vector3(sx * 0.775, 0.42, 0), "paint_white", 0.005); k.box(Vector3(0.02, 0.60, 0.42), Vector3(sx * 0.775, 1.06, 0), "paint_white", 0.005)
		DevKit.grille(k, Vector2(0.30, 0.22), Vector3(sx * 0.786, 0.45, 0), Vector3(0, sx * 90, 0), 6); DevKit.grille(k, Vector2(0.30, 0.22), Vector3(sx * 0.786, 1.09, 0), Vector3(0, sx * 90, 0), 6)
		DevKit.eye(k, Vector3(sx * 0.70, 1.755, 0.0), Vector3(-90, 0, 0), 0.026)
	for y in [0.12, 0.76]:                                     # shelves
		k.box(Vector3(1.54, 0.04, 0.60), Vector3(0, y, 0), "steel_dark", 0.006); k.box(Vector3(1.50, 0.05, 0.014), Vector3(0, y + 0.02, 0.306), "paint_white", 0.004)
		k.box(Vector3(1.50, 0.022, 0.012), Vector3(0, y + 0.23, 0.292), "steel", 0.003)
		for i in 5:
			var x := -0.60 + i * 0.30
			k.box(Vector3(0.262, 0.34, 0.50), Vector3(x, y + 0.20, 0.01), "paint_dark", 0.02)
			k.box(Vector3(0.268, 0.105, 0.51), Vector3(x, y + 0.415, 0.02), "paint_orange", 0.016)
			for j in 3: k.box(Vector3(0.018, 0.24, 0.52), Vector3(x + (j - 1) * 0.07, y + 0.18, 0.012), "paint_dark", 0.0)
			for s in [-1.0, 1.0]:
				k.cyl(0.018, 0.035, Vector3(x + s * 0.07, y + 0.482, 0.12), "brass", Vector3.ZERO, 8, 0.0); k.cyl(0.024, 0.014, Vector3(x + s * 0.035, y + 0.473, -0.10), "rubber", Vector3.ZERO, 8, 0.0)
			DevKit.text(k, "%d" % (i + 1 + (5 if y > 0.5 else 0)), Vector3(x - 0.09, y + 0.415, 0.276), Vector3.ZERO, 0.06)
			if i < 4: k.box(Vector3(0.20, 0.010, 0.032), Vector3(x + 0.15, y + 0.503, 0.12), "copper", 0.0)
	k.box(Vector3(0.032, 0.66, 0.010), Vector3(0.70, 1.03, 0.12), "copper", 0.0); k.box(Vector3(0.05, 0.10, 0.03), Vector3(0.70, 0.95, 0.12), "rubber", 0.004)
	# instrument head
	k.box(Vector3(1.60, 0.36, 0.60), Vector3(0, 1.58, 0), "paint_white", 0.02); k.box(Vector3(1.50, 0.27, 0.012), Vector3(0, 1.59, 0.304), "paint_green", 0.004)
	DevKit.bolt_frame(k, Vector2(1.46, 0.235), 5, 2, Vector3(0, 1.59, 0.310), Vector3.ZERO, 0.008)
	DevKit.frame(k, Vector2(0.48, 0.205), Vector3(-0.30, 1.60, 0.310), Vector3.ZERO, 0.02, 0.024, "black")
	DevKit.toggle(k, Vector3(0.55, 1.565, 0.310)); DevKit.toggle(k, Vector3(0.60, 1.565, 0.310)); DevKit.toggle(k, Vector3(0.65, 1.565, 0.310), Vector3.ZERO, false)
	DevKit.text(k, "BUS A  B  TIE", Vector3(0.60, 1.53, 0.310), Vector3.ZERO, 0.024, DevKit.CHALK); DevKit.text(k, "FAULT", Vector3(0.60, 1.612, 0.310), Vector3.ZERO, 0.022, DevKit.CHALK)
	DevKit.plate(k, "BATTERY BANK\n8 kWh  12 kW", Vector3(-0.655, 1.60, 0.310), Vector3.ZERO, 0.030)
	DevKit.hazard(k, Vector2(1.48, 0.030), Vector3(0, 1.425, 0.300))
	for x in [-0.5, 0.5]: DevKit.cover(k, Vector2(0.44, 0.24), Vector3(x, 1.76, 0), Vector3(-90, 0, 0), "paint_white", 3, 2)
	k.box(Vector3(1.50, 1.24, 0.012), Vector3(0, 0.78, -0.275), "paint_grey", 0.004)
	for y in [0.42, 1.08]: DevKit.cover(k, Vector2(1.30, 0.44), Vector3(0, y, -0.281), Vector3(0, 180, 0), "paint_white", 6, 3, 0.010)
	DevKit.text(k, "BATTERY BANK  ISOLATE BEFORE OPENING", Vector3(0, 1.08, -0.296), Vector3(0, 180, 0), 0.05)
	DevKit.ports(k, def, 0.06)

func draw() -> void:
	var cap: float = def.get("capacity", 2.88e7); var f := clampf(float(device.state.charge) / cap, 0.0, 1.0) if device else 0.66
	var flow := -num("flow", 3400.0)
	gauge.pair(0, "CHARGE", "%d %%" % roundi(f * 100.0), DevScreen.BRIGHT); gauge.bar(1, 0, 18, f, DevScreen.NORMAL if f > 0.15 else DevScreen.C_RED)
	gauge.pair(2, "STORED", Fmt.energy(f * cap)); gauge.pair(3, "SUPPLYING" if flow > 0.0 else "CHARGING", Fmt.watts(absf(flow)))
	var left := "IDLE"
	if flow > 1.0: left = "%s LEFT" % Fmt.time(f * cap / flow)
	elif flow < -1.0: left = "FULL IN %s" % Fmt.time((1.0 - f) * cap / -flow)
	gauge.line(4, left, DevScreen.DIM); dials[0].value = 0.0 if f <= 0.0 else (22.0 + 4.0 * f) / 50.0; dials[1].value = absf(flow) / 24.0 / 550.0
	for i in 10: cells[i].set_state(DevKit.GREEN if f * 10.0 > i + 0.5 else (DevKit.AMBER if f * 10.0 > i + 0.05 else DevKit.OFF))
func has_power() -> bool: return device == null or float(device.state.charge) > 1.0
