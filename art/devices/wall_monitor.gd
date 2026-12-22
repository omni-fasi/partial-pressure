extends MachineVisual
## Cast instrument case with one small terminal: what the room is breathing, and what runs out first.
const SHORT := {"oxygen": "O2", "co2": "CO2", "scrubber": "SCRUB", "battery": "POWER", "water": "WATER", "food": "FOOD", "ballast": "BOAT"}
var panel: DevScreen
var row: Array[DevLamp] = []              ## one per thing that runs out, soonest first

func build() -> void:
	redraw = 0.4; DevKit.add(self, "wall_monitor", _model); panel = screen(Vector2(0.315, 0.245), 17, 8, Vector3(-0.055, 0.022, 0.093), Vector3.ZERO, DevScreen.GREEN)
	dial(0.038, Vector3(0.180, 0.095, 0.080), Vector3.ZERO, "bar", 0.9, true, "steel"); lamp(0.012, Vector3(0.180, 0.018, 0.080))
	for i in 3: row.append(DevLamp.make(self, 0.0065, Vector3(-0.095 + 0.04 * i, -0.135, 0.081)))
	settle()

func _model(k: MeshKit) -> void:
	k.box(Vector3(0.46, 0.355, 0.030), Vector3(0, 0.012, 0.015), "steel_dark", 0.006); for s in [-1.0, 1.0]: for y in [-0.145, 0.170]: DevKit.bolt(k, 0.009, Vector3(s * 0.213, y, 0.030), "steel")
	k.box(Vector3(0.485, 0.325, 0.062), Vector3(0, 0.012, 0.049), "paint_white", 0.018); k.box(Vector3(0.355, 0.285, 0.010), Vector3(-0.055, 0.022, 0.082), "rubber", 0.004); DevKit.frame(k, Vector2(0.355, 0.285), Vector3(-0.055, 0.022, 0.080), Vector3.ZERO, 0.020, 0.024, "black"); k.box(Vector3(0.375, 0.014, 0.036), Vector3(-0.055, 0.172, 0.098), "steel_dark", 0.004, Vector3(8, 0, 0))
	DevKit.knob(k, 0.016, Vector3(0.158, -0.050, 0.080)); DevKit.knob(k, 0.016, Vector3(0.204, -0.050, 0.080), Vector3.ZERO, "black", -60); DevKit.text(k, "AIR", Vector3(0.181, -0.092, 0.080), Vector3.ZERO, 0.040); DevKit.ports(k, def, 0.03)

func draw() -> void:
	var r: Compartment = device.room() if device else null; var p := num("pressure", 101.3); var o2 := num("o2", 21.2); var co2 := num("co2", 0.42); var wet := num("water", 0.0); var danger := int(num("danger", 0))
	panel.line(0, (r.name if r else ("OUTSIDE" if device else "MAIN ROOM")).left(17).to_upper(), DevScreen.INVERSE, 0); panel.pair(1, "PRESS", Fmt.bar(p), DevScreen.BRIGHT)
	panel.pair(2, "O2", Fmt.kpa(o2), DevScreen.C_RED if o2 < 16.0 or o2 > 50.0 else DevScreen.NORMAL); panel.bar(3, 0, 17, o2 / 50.0, DevScreen.NORMAL if o2 >= 16.0 and o2 <= 50.0 else DevScreen.C_RED); panel.pair(4, "CO2", "%.2f kPa" % co2, DevScreen.C_RED if co2 >= 2.0 else (DevScreen.C_AMBER if co2 >= 0.8 else DevScreen.NORMAL))
	panel.bar(5, 0, 17, co2 / 4.0, DevScreen.C_RED if co2 >= 2.0 else (DevScreen.C_AMBER if co2 >= 0.8 else DevScreen.NORMAL)); panel.pair(6, "TEMP" if wet < 1.0 else "WATER", "%d°C" % roundi(num("temp", 19.0)) if wet < 1.0 else "%d cm" % roundi(wet), DevScreen.NORMAL if wet < 1.0 else DevScreen.C_AMBER)
	var next: Array[Dictionary] = []
	if device and device.active: next = Forecast.base(device.structure)
	for i in row.size():
		var level: int = next[i].level if i < next.size() else -1
		var lit := device == null or device.active and (level >= 0 or next.is_empty())      # nothing running out: all three green
		row[i].set_state((DevKit.RED if level == 2 else (DevKit.AMBER if level == 1 else DevKit.GREEN)) if lit else DevKit.OFF, level == 2)
		row[i].step(redraw)
	if danger == 0 and not next.is_empty():
		var top: Dictionary = next[0]
		panel.pair(7, String(SHORT.get(top.id, top.label)), Fmt.time(top.eta), DevScreen.C_RED if top.level == 2 else (DevScreen.C_AMBER if top.level == 1 else DevScreen.DIM))
	else: panel.line(7, str(val("verdict", "Air is good")).left(17).to_upper(), DevScreen.C_RED if danger > 1 else (DevScreen.C_AMBER if danger == 1 else DevScreen.DIM))
	dials[0].show_kpa(p)
