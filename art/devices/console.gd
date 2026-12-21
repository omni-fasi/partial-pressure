extends MachineVisual
## The desk everything reports to: three tubes under a hood, keyboard, a mug somebody forgot.
var mid: DevScreen
var left: DevScreen
var right: DevScreen
var _made := PackedFloat32Array()
var _page := 0

func build() -> void:
	redraw = 0.5; DevKit.add(self, "console", _model)
	mid = screen(Vector2(0.60, 0.375), 35, 13, Vector3(0, 1.090, -0.0385), Vector3(-12, 0, 0)); left = screen(Vector2(0.345, 0.275), 18, 9, Vector3(-0.545, 1.075, 0.0275), Vector3(-12, 22, 0), DevScreen.GREEN); right = screen(Vector2(0.345, 0.275), 18, 9, Vector3(0.545, 1.075, 0.0275), Vector3(-12, -22, 0), DevScreen.GREEN)
	dial(0.036, Vector3(0.50, 0.795, 0.185), Vector3(-62, 0, 0), "V", 0.62, true, "steel").times(10); dial(0.036, Vector3(0.60, 0.795, 0.185), Vector3(-62, 0, 0), "bar", 0.9, true, "steel"); lamp(0.013, Vector3(0.70, 0.797, 0.185), Vector3(-62, 0, 0)); settle()

func _tube(k: MeshKit, w: float, h: float, pos: Vector3, rot: Vector3) -> void:            # one monitor housing, screen plane on z = 0
	var old := k.xf; k.xf = Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	k.box(Vector3(w + 0.09, h + 0.085, 0.20), Vector3(0, 0, -0.125), "paint_white", 0.022); k.box(Vector3(w + 0.03, h + 0.03, 0.02), Vector3(0, 0, -0.016), "black", 0.004); DevKit.frame(k, Vector2(w + 0.055, h + 0.055), Vector3(0, 0, -0.026), Vector3.ZERO, 0.026, 0.042, "black"); k.box(Vector3(w * 0.6, h * 0.6, 0.12), Vector3(0, 0, -0.26), "paint_white", 0.02); k.xf = old
func _model(k: MeshKit) -> void:
	# pedestals, desk, sloped panel
	k.box(Vector3(1.50, 0.07, 0.56), Vector3(0, 0.035, -0.06), "steel_dark", 0.006)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.42, 0.60, 0.62), Vector3(s * 0.56, 0.37, -0.06), "paint_green", 0.016); DevKit.cover(k, Vector2(0.34, 0.46), Vector3(s * 0.56, 0.36, 0.251), Vector3.ZERO, "paint_white", 3, 4) if s < 0.0 else DevKit.grille(k, Vector2(0.34, 0.46), Vector3(s * 0.56, 0.36, 0.250), Vector3.ZERO, 12)
	k.box(Vector3(0.72, 0.50, 0.03), Vector3(0, 0.38, -0.30), "paint_green", 0.006); k.box(Vector3(1.58, 0.045, 0.78), Vector3(0, 0.695, 0), "paint_white", 0.014); k.box(Vector3(1.59, 0.025, 0.03), Vector3(0, 0.700, 0.385), "rubber", 0.008)
	k.box(Vector3(1.56, 0.03, 0.26), Vector3(0, 0.775, 0.155), "paint_dark", 0.006, Vector3(28, 0, 0)); k.box(Vector3(1.56, 0.17, 0.36), Vector3(0, 0.800, -0.18), "paint_white", 0.012); for s in [-1.0, 1.0]: k.box(Vector3(0.02, 0.10, 0.26), Vector3(s * 0.77, 0.765, 0.13), "paint_white", 0.004)
	_tube(k, 0.60, 0.375, Vector3(0, 1.090, -0.040), Vector3(-12, 0, 0)); _tube(k, 0.345, 0.275, Vector3(-0.545, 1.075, 0.026), Vector3(-12, 22, 0)); _tube(k, 0.345, 0.275, Vector3(0.545, 1.075, 0.026), Vector3(-12, -22, 0))
	k.box(Vector3(0.72, 0.030, 0.24), Vector3(0, 1.335, -0.055), "paint_orange", 0.010, Vector3(6, 0, 0)); DevKit.plate(k, "STATION CONSOLE", Vector3(0, 1.3355, 0.0655), Vector3(6, 0, 0), 0.020); k.cyl(0.03, 0.22, Vector3(-0.545, 0.95, -0.12), "steel_dark", Vector3.ZERO, 10, 0.0); k.cyl(0.03, 0.22, Vector3(0.545, 0.95, -0.12), "steel_dark", Vector3.ZERO, 10, 0.0)
	# panel hardware on the slope
	var old := k.xf; k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-62), 0, 0)), Vector3(0, 0.7895, 0.162))
	for i in 10: DevKit.toggle(k, Vector3(-0.72 + i * 0.045, 0.045, 0.0), Vector3.ZERO, i % 4 != 2)
	for i in 5: DevKit.knob(k, 0.018, Vector3(-0.70 + i * 0.085, -0.035, 0.0), Vector3.ZERO, "black", i * 47.0 - 90.0)
	for i in 12: k.box(Vector3(0.026, 0.026, 0.012), Vector3(-0.20 + (i % 6) * 0.036, 0.040 - (i / 6) * 0.036, 0.006), ["paint_white", "paint_orange", "paint_white", "paint_yellow", "paint_white", "paint_red"][(i * 5) % 6], 0.004)
	DevKit.text(k, "ROOMS   CIRCUITS   TANKS", Vector3(-0.11, -0.036, 0.0), Vector3.ZERO, 0.024, DevKit.CHALK); DevKit.text(k, "HAIL", Vector3(0.24, 0.05, 0.0), Vector3.ZERO, 0.024, DevKit.CHALK); DevKit.grille(k, Vector2(0.16, 0.09), Vector3(0.24, -0.015, 0.0), Vector3.ZERO, 5); k.xf = old
	# keyboard, mug, clipboard
	k.box(Vector3(0.46, 0.022, 0.15), Vector3(-0.02, 0.728, 0.305), "paint_dark", 0.006, Vector3(4, 0, 0)); for r in 4: for i in 13: k.box(Vector3(0.026, 0.010, 0.024), Vector3(-0.215 + i * 0.0325, 0.743 - r * 0.0021, 0.255 + r * 0.031), "paint_white" if i > 0 and i < 12 else "paint_orange", 0.0, Vector3(4, 0, 0))
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.036, 0), Vector2(0.038, 0.004), Vector2(0.038, 0.088), Vector2(0.034, 0.088), Vector2(0.033, 0.070), Vector2(0, 0.070)]), Vector3(0.40, 0.718, 0.315), "paint_orange", Vector3.ZERO, 18); k.cyl(0.0325, 0.002, Vector3(0.40, 0.788, 0.315), Mats.tint("black", Color(0.07, 0.03, 0.01)), Vector3.ZERO, 14, 0.0); k.ring(0.022, 0.006, Vector3(0.440, 0.762, 0.315), "paint_orange", Vector3(90, 0, 0), 14, 6)
	k.box(Vector3(0.17, 0.008, 0.13), Vector3(-0.53, 0.722, 0.315), "rust", 0.002, Vector3(0, 14, 0)); k.box(Vector3(0.15, 0.004, 0.115), Vector3(-0.53, 0.728, 0.318), "paint_white", 0.0, Vector3(0, 14, 0)); k.box(Vector3(0.05, 0.010, 0.016), Vector3(-0.5445, 0.732, 0.258), "steel", 0.002, Vector3(0, 14, 0))
	k.box(Vector3(0.20, 0.13, 0.06), Vector3(0, 0.80, -0.345), "paint_white", 0.008); DevKit.ports(k, def, 0.04)

func _style(level: int) -> int: return DevScreen.C_RED if level > 1 else (DevScreen.C_AMBER if level == 1 else DevScreen.NORMAL)
func draw() -> void:
	if device and not has_power(): return
	var rooms: Array = device.call("rooms") if device and device.has_method("rooms") else [{"name": "Main room", "level": 0, "pressure": 101.3, "o2": 21.2, "co2": 0.42, "temp": 292.0}, {"name": "Workshop", "level": 1, "pressure": 101.1, "o2": 20.4, "co2": 1.12, "temp": 297.0}, {"name": "Lock", "level": 0, "pressure": 342.0, "o2": 41.0, "co2": 0.10, "temp": 285.0}, {"name": "Greenhouse", "level": 0, "pressure": 101.2, "o2": 23.8, "co2": 0.21, "temp": 295.0}]
	var nets: Array = device.call("circuits") if device and device.has_method("circuits") else [{"name": "Circuit 1", "supply": 6400.0, "demand": 4900.0, "stored": 1.9e7, "stored_max": 2.88e7, "satisfaction": 1.0, "battery": -1500.0}]
	var faults: Array = device.call("faults") if device and device.has_method("faults") else [{"name": "Lime scrubber", "text": "Cartridge spent"}]
	_page += 1; mid.line(0, " ROOMS %24s " % ("DAY %d  %s" % [Game.day(), Fmt.time(Sim.time)] if device else "DAY 12"), DevScreen.INVERSE, 0); mid.line(1, "NAME          BAR    O2   CO2  TEMP", DevScreen.DIM)
	var from := (_page / 12 * 10) % maxi(rooms.size(), 1) if rooms.size() > 10 else 0
	for i in 10:
		if from + i >= rooms.size(): mid.line(2 + i, ""); continue
		var r: Dictionary = rooms[from + i]; mid.line(2 + i, "%-11s %5.2f %5.1f %5.2f %4d°" % [str(r.name).left(11).to_upper(), r.pressure / 100.0, r.o2, r.co2, roundi(Defs.k_to_c(r.temp))], _style(r.level))
	mid.line(12, "%d ROOMS   %d %s" % [rooms.size(), faults.size(), "FAULT" if faults.size() == 1 else "FAULTS"] if faults.size() > 0 else "%d ROOMS  NO FAULTS" % rooms.size(), DevScreen.C_AMBER if faults.size() > 0 else DevScreen.DIM)
	var made := 0.0; var want := 0.0; var stored := 0.0; var most := 0.0
	for c: Dictionary in nets: made += c.supply; want += c.demand; stored += c.stored; most += c.stored_max
	var f := stored / most if most > 0.0 else 0.0; left.line(0, " POWER ", DevScreen.INVERSE, 0); left.pair(1, "MADE", Fmt.watts(made), DevScreen.BRIGHT); left.pair(2, "USED", Fmt.watts(want), DevScreen.C_RED if want > made and f < 0.05 else DevScreen.BRIGHT); left.pair(3, "STORED", "%d%%" % roundi(f * 100.0)); left.bar(4, 0, 18, f, DevScreen.NORMAL if f > 0.15 else DevScreen.C_RED)
	if _made.is_empty(): _made.resize(64); _made.fill(-1.0); if device == null: for i in 64: _made[i] = 5000.0 + 1800.0 * sin(i * 0.13)
	if device and _page % 4 == 0: _made.remove_at(0); _made.append(made)
	var peak := 100.0; for v in _made: peak = maxf(peak, v)
	var curve := PackedFloat32Array(); for v in _made: curve.append(maxf(v, 0.0) / peak * 0.92)
	left.plot(curve, Rect2i(0, 5, 18, 4)); right.line(0, " FAULTS " if faults.size() > 0 else " ALL MACHINES ", DevScreen.INVERSE, 0)
	for i in 4:
		if i < faults.size(): right.line(1 + i * 2, str(faults[i].name).left(18).to_upper(), DevScreen.C_AMBER); right.line(2 + i * 2, str(faults[i].text).left(18), DevScreen.DIM)
		else: right.line(1 + i * 2, "RUNNING NORMALLY" if i == 0 else "", DevScreen.NORMAL); right.line(2 + i * 2, "")
	dials[0].value = 24.0 / 50.0 if want <= made or f > 0.02 else 17.0 / 50.0; dials[1].show_kpa(float(rooms[0].pressure) if rooms.size() > 0 else 0.0)
