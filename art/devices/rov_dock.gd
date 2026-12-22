extends MachineVisual
## ROV dock, 1970s survey-ship gear: a grated deck with a tubular launch frame and cradle on the left, a hydraulic winch with yellow tether
## on its drum behind it, and a pilot's desk with a hooded tube and two sticks on the right. The vehicle hangs in the cradle when home.
const B := preload("res://art/devices/lib_b.gd")
const Model := preload("res://vehicles/rov_model.gd")
const Dock := preload("res://sim/devices/rov_dock.gd")
const DESK := Vector3(0.62, 0, 0.0)
var craft: Node3D
var drum: B.Rotor
var tube: DevScreen
var battery: DevDial
var line_out: DevDial
var _out := 0.0

func build() -> void:
	B.parts(self, "rov_dock", _model)
	drum = B.rotor(self, "rov_dock_drum", _drum, Vector3(Dock.SPOOL.x, 0.98, -0.44), Vector3(0, 90, 0), true)
	craft = Model.create(); craft.position = Dock.CRADLE; craft.rotation_degrees.y = 180.0; add_child(craft); Model.lights(craft, false); Model.strobe(craft, false)
	tube = screen(Vector2(0.40, 0.29), 18, 8, DESK + Vector3(0, 1.325, 0.262), Vector3(-8, 0, 0), DevScreen.GREEN)
	battery = dial(0.045, DESK + Vector3(-0.27, 1.02, 0.172), Vector3(-30, 0, 0), "%", 1.0); line_out = dial(0.045, DESK + Vector3(0.27, 1.02, 0.172), Vector3(-30, 0, 0), "m", 0.85)
	lamp(0.013, DESK + Vector3(0.0, 1.022, 0.176), Vector3(-30, 0, 0))
	settle()

func colliders() -> Array:
	return [[Vector3(2.2, 0.14, 1.5), Vector3(0, 0.07, 0)], [Vector3(0.80, 0.95, 0.62), DESK + Vector3(0, 0.475, 0.03)], [Vector3(0.62, 0.55, 0.42), DESK + Vector3(0, 1.28, 0.05)], [Vector3(1.0, 0.65, 0.95), Vector3(-0.42, 0.82, 0.10)], [Vector3(1.06, 1.1, 0.42), Vector3(-0.42, 0.7, -0.50)], [Vector3(1.06, 0.1, 0.5), Vector3(-0.42, 1.82, -0.35)]]

static func _drum(k: MeshKit) -> void:
	k.cyl(0.10, 0.52, Vector3.ZERO, "steel_dark", Vector3(90, 0, 0), 24, 0.0)
	for z: float in [-0.27, 0.27]:
		k.cyl(0.255, 0.018, Vector3(0, 0, z), "paint_white", Vector3(90, 0, 0), 36, 0.004)
		for a in 6: k.cyl(0.028, 0.022, Vector3(cos(a * TAU / 6.0) * 0.165, sin(a * TAU / 6.0) * 0.165, z), "paint_dark", Vector3(90, 0, 0), 12, 0.0)
	var p := PackedVector2Array(); var n := 22                # tether, turn beside turn
	for i in n: var y := -0.255 + 0.51 * (i + 0.5) / n; p.append(Vector2(0.196, y - 0.0112)); p.append(Vector2(0.207, y - 0.005)); p.append(Vector2(0.207, y + 0.005)); p.append(Vector2(0.196, y + 0.0112))
	k.lathe(p, Vector3.ZERO, "paint_yellow", Vector3(90, 0, 0), 32, true)

func _model(k: MeshKit, d: MeshKit) -> void:
	# deck
	k.box(Vector3(2.16, 0.05, 1.44), Vector3(0, 0.095, 0), "grate", 0.0)
	for z: float in [-0.70, 0.70]: k.box(Vector3(2.2, 0.12, 0.06), Vector3(0, 0.07, z), "paint_dark", 0.008)
	for x: float in [-1.07, 0.0, 1.07]: k.box(Vector3(0.06, 0.12, 1.40), Vector3(x, 0.07, 0), "paint_dark", 0.008)
	DevKit.hazard(d, Vector2(2.1, 0.07), Vector3(0, 0.07, 0.7315)); DevKit.bolt_frame(d, Vector2(2.06, 1.32), 5, 3, Vector3(0, 0.126, 0), Vector3(-90, 0, 0), 0.012)
	# launch frame: two bent tubes and a cross bar with the sheave
	for x: float in [-0.94, 0.10]:
		k.tube(PackedVector3Array([Vector3(x, 0.10, 0.60), Vector3(x, 1.10, 0.46), Vector3(x, 1.80, 0.02), Vector3(x, 1.80, -0.44), Vector3(x, 0.10, -0.68)]), 0.035, "paint_orange", 14, 0.16)
		k.tube(PackedVector3Array([Vector3(x, 0.72, 0.51), Vector3(x, 0.72, -0.57)]), 0.022, "paint_orange", 10, 0.0)
		for z: float in [0.60, -0.68]: k.cyl(0.062, 0.022, Vector3(x, 0.13, z), "paint_dark", Vector3.ZERO, 18, 0.004); DevKit.bolt_circle(d, 0.048, 4, Vector3(x, 0.142, z), Vector3(-90, 0, 0), 0.008)
	k.tube(PackedVector3Array([Vector3(-0.94, 1.80, -0.35), Vector3(0.10, 1.80, -0.35)]), 0.032, "paint_orange", 14, 0.0); k.tube(PackedVector3Array([Vector3(-0.94, 1.80, 0.0), Vector3(0.10, 1.80, 0.0)]), 0.026, "paint_orange", 12, 0.0)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.010, 0.22, 0.13), Vector3(-0.42 + s * 0.032, 1.70, -0.35), "steel_dark", 0.003)
	k.lathe(PackedVector2Array([Vector2(0.02, -0.022), Vector2(0.085, -0.022), Vector2(0.066, -0.006), Vector2(0.066, 0.006), Vector2(0.085, 0.022), Vector2(0.02, 0.022)]), Vector3(-0.42, 1.66, -0.35), "brass", Vector3(0, 0, 90), 26)
	k.tube(PackedVector3Array([Vector3(-0.42, 1.10, -0.29), Vector3(-0.42, 1.66, -0.28)]), 0.008, "paint_yellow", 8, 0.0)
	# cradle: two padded rails the skids sit on
	for x: float in [-0.21, 0.21]:
		k.box(Vector3(0.07, 0.03, 0.80), Vector3(-0.42 + x, 0.535, 0.12), "steel_dark", 0.006); k.box(Vector3(0.075, 0.022, 0.74), Vector3(-0.42 + x, 0.556, 0.12), "rubber", 0.006)
		for s: float in [-1.0, 1.0]: k.box(Vector3(0.012, 0.07, 0.10), Vector3(-0.42 + x + 0.042 * s, 0.585, 0.44), "paint_orange", 0.003, Vector3(0, 0, -14.0 * s))
	for z: float in [-0.16, 0.38]: k.box(Vector3(1.0, 0.05, 0.05), Vector3(-0.42, 0.50, z), "steel_dark", 0.006)
	for x: float in [-0.94, 0.10]: k.box(Vector3(0.05, 0.26, 0.05), Vector3(x, 0.61, 0.38), "steel_dark", 0.005); k.box(Vector3(0.05, 0.26, 0.05), Vector3(x, 0.61, -0.16), "steel_dark", 0.005)
	DevKit.hazard(d, Vector2(0.92, 0.045), Vector3(-0.42, 0.50, 0.4055))
	B.hose(k, PackedVector3Array([Vector3(0.03, 0.42, -0.42), Vector3(0.06, 0.60, -0.28), Vector3(-0.06, 0.93, -0.18), Vector3(-0.26, 0.92, -0.14)]), 0.013, B.rubber(Color(0.55, 0.30, 0.05)))       # charging lead
	# winch: side plates, motor, brake lever, level-wind bar
	for x: float in [-0.755, -0.085]: k.box(Vector3(0.024, 0.52, 0.30), Vector3(x, 0.92, -0.46), "paint_teal", 0.006); k.box(Vector3(0.05, 0.56, 0.10), Vector3(x, 0.40, -0.50), "paint_teal", 0.008); k.cyl(0.06, 0.04, Vector3(x, 0.98, -0.44), "steel_dark", Vector3(0, 0, 90), 20, 0.004)
	k.box(Vector3(0.72, 0.05, 0.30), Vector3(-0.42, 0.62, -0.50), "paint_teal", 0.006)
	B.motor(k, d, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.895, 0.98, -0.44)), 0.085, 0.22, "paint_teal", 12)
	k.tube(PackedVector3Array([Vector3(-0.75, 1.13, -0.30), Vector3(-0.09, 1.13, -0.30)]), 0.010, "steel", 8, 0.0); k.box(Vector3(0.05, 0.06, 0.05), Vector3(-0.42, 1.13, -0.30), "brass", 0.006)
	k.tube(PackedVector3Array([Vector3(-0.06, 0.98, -0.44), Vector3(-0.035, 1.20, -0.36), Vector3(-0.035, 1.28, -0.30)]), 0.011, "steel", 8, 0.03); k.sphere(0.026, Vector3(-0.035, 1.29, -0.29), "black", 14)
	k.box(Vector3(0.40, 0.20, 0.12), Vector3(-0.42, 0.36, -0.60), "paint_white", 0.012); DevKit.grille(d, Vector2(0.32, 0.13), Vector3(-0.42, 0.36, -0.537), Vector3.ZERO, 6)
	# desk
	var old := k.xf; var od := d.xf; k.xf = Transform3D(Basis.IDENTITY, DESK); d.xf = k.xf
	k.box(Vector3(0.72, 0.10, 0.50), Vector3(0, 0.17, 0.0), "steel_dark", 0.006); k.box(Vector3(0.78, 0.72, 0.52), Vector3(0, 0.57, -0.02), "paint_white", 0.018); DevKit.cover(d, Vector2(0.62, 0.52), Vector3(0, 0.55, 0.2415), Vector3.ZERO, "paint_white", 4, 3); DevKit.grille(d, Vector2(0.40, 0.12), Vector3(0, 0.41, 0.256), Vector3.ZERO, 6)
	B.text(d, "SURVEY VEHICLE", Vector3(0, 0.70, 0.2575), 0.030)
	B.prism(k, PackedVector2Array([Vector2(-0.24, 0.93), Vector2(0.34, 0.93), Vector2(0.34, 0.965), Vector2(0.20, 0.985), Vector2(0.14, 1.09), Vector2(-0.24, 1.09)]), 0.80, Vector3.ZERO, "paint_teal", Vector3(0, -90, 0), 0.004)      # sloped deck; side profile in (z, y)
	k.box(Vector3(0.80, 0.03, 0.04), Vector3(0, 0.945, 0.35), "rubber", 0.012)
	for x: float in [-0.17, 0.17]:                               # sticks in rubber boots
		k.lathe(PackedVector2Array([Vector2(0.050, 0), Vector2(0.048, 0.010), Vector2(0.036, 0.016), Vector2(0.038, 0.026), Vector2(0.026, 0.032), Vector2(0.028, 0.041), Vector2(0.012, 0.050), Vector2(0, 0.052)]), Vector3(x, 0.975, 0.272), "rubber", Vector3(6, 0, 0), 18)
		k.cyl(0.007, 0.09, Vector3(x, 1.05, 0.278), "steel", Vector3(6, 0, 0), 10, 0.0); k.capsule(0.017, 0.062, Vector3(x, 1.105, 0.283), "black" if x < 0.0 else "paint_orange", Vector3(6, 0, 0), 14)
	for i in 4: DevKit.toggle(d, Vector3(-0.06 + i * 0.04, 0.992, 0.225), Vector3(-80, 0, 0), i != 2)
	for x: float in [-0.27, 0.27]: B.text(d, "BATTERY" if x < 0.0 else "TETHER", Vector3(x, 0.99, 0.235), 0.013, Vector3(-80, 0, 0), DevKit.CHALK)
	# monitor in a cowl
	k.box(Vector3(0.62, 0.47, 0.40), Vector3(0, 1.325, 0.03), "paint_white", 0.03, Vector3(-8, 0, 0)); k.box(Vector3(0.54, 0.40, 0.02), Vector3(0, 1.328, 0.236), "paint_dark", 0.008, Vector3(-8, 0, 0))
	DevKit.frame(k, Vector2(0.45, 0.34), Vector3(0, 1.326, 0.25), Vector3(-8, 0, 0), 0.028, 0.05, "black")
	k.box(Vector3(0.62, 0.014, 0.15), Vector3(0, 1.575, 0.27), "rubber", 0.005, Vector3(4, 0, 0)); for x: float in [-1.0, 1.0]: k.box(Vector3(0.012, 0.30, 0.10), Vector3(0.306 * x, 1.42, 0.27), "rubber", 0.004, Vector3(-8, 0, 0))
	B.plate(d, "ROV CONTROL", Vector3(0, 1.135, 0.200), 0.022, Vector3(-8, 0, 0))
	B.louvres(d, Vector2(0.26, 0.20), 6, Vector3(0.316, 1.33, 0.0), "steel_dark", Vector3(0, 90, 0))
	B.hose(k, PackedVector3Array([Vector3(-0.2, 1.30, -0.17), Vector3(-0.24, 1.10, -0.32), Vector3(-0.30, 0.6, -0.34), Vector3(-0.42, 0.22, -0.40), Vector3(-0.7, 0.16, -0.45)]), 0.016)
	k.xf = old; d.xf = od
	B.hose(k, PackedVector3Array([Vector3(-0.75, 0.35, -0.60), Vector3(-0.74, 0.30, -0.45), Vector3(-0.60, 0.20, -0.40)]), 0.02)
	B.ports(k, def)

func draw() -> void:
	var dock := device as Dock; var out := dock != null and dock.rov() != null; var c := dock.charge() if dock else 0.86; var away: float = dock.rov().tether_out() if out else 0.0
	battery.value = c; line_out.value = away / Dock.TETHER; tube.line(0, " SURVEY VEHICLE 1 ", DevScreen.INVERSE, 0)
	var word: String = {"docked": "IN CRADLE", "out": "IN THE WATER", "adrift": "TETHER PARTED", "none": "NO VEHICLE"}[dock.state.rov if dock else "docked"]
	tube.line(2, word, DevScreen.C_RED if word.begins_with("TETHER") else DevScreen.NORMAL, 0)
	tube.pair(4, "BATTERY", "%d%%" % int(c * 100.0)); tube.bar(5, 0, 18, c, DevScreen.DIM); tube.pair(6, "TETHER", "%d M" % int(away)); tube.pair(7, "DEPTH", "%d M" % int(maxf(0.0, -dock.rov().global_position.y)) if out else "--")

func animate(dt: float) -> void:
	var dock := device as Dock; var state: String = dock.state.rov if dock else "docked"; craft.visible = state == "docked"
	if dock == null or dt <= 0.0: return
	var away: float = dock.rov().tether_out() if state == "out" and dock.rov() else 0.0; var speed := clampf((away - _out) / dt, -4.0, 4.0); _out = away
	drum.spin(speed / 0.2, dt, 0.3)
