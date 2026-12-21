extends MachineVisual
## Pressure vessel in a shield ring. Blue light in the ports is the water, not the fuel.
const BLUE := Color(0.10, 0.42, 1.0)
var ports_glow: MeshInstance3D
var glow: OmniLight3D
var rods: Node3D
var panel: DevScreen
var beacon: DevLamp
var level := 0.0                      ## 0..1 of full reaction
var _shown := 0.0

func build() -> void:
	DevKit.add(self, "reactor", _model); DevKit.add(self, "reactor_fine", _fine, Vector3.ZERO, Vector3.ZERO, false).visibility_range_end = 18.0; ports_glow = DevKit.add(self, "reactor_glow", _windows, Vector3.ZERO, Vector3.ZERO, false); rods = Node3D.new(); add_child(rods); DevKit.add(rods, "reactor_rods", _rods)
	glow = OmniLight3D.new(); glow.position = Vector3(0, 1.0, 0.95); glow.omni_range = 3.2; glow.light_color = Color(0.30, 0.60, 1.0); glow.distance_fade_enabled = true; glow.distance_fade_begin = 25.0; glow.distance_fade_length = 8.0; add_child(glow)
	panel = screen(Vector2(0.30, 0.17), 14, 5, Vector3(-0.13, 0.735, 1.0365), Vector3(-20, 0, 0)); dial(0.062, Vector3(0.135, 0.735, 1.019), Vector3(-20, 0, 0), "°C", 0.72).times(120); dial(0.062, Vector3(0.295, 0.735, 1.019), Vector3(-20, 0, 0), "bar", 0.8).times(20)
	lamp(0.016, Vector3(0.215, 0.665, 1.044), Vector3(-20, 0, 0)); beacon = DevLamp.make(self, 0.05, Vector3(0, 2.165, -0.92), Vector3(-90, 0, 0), DevKit.AMBER); settle()

func _model(k: MeshKit) -> void:
	# shield ring in eight cast blocks
	k.lathe(PackedVector2Array([Vector2(1.04, 0.0), Vector2(1.06, 0.02), Vector2(1.06, 0.10), Vector2(0.98, 0.13), Vector2(0.98, 0.46), Vector2(0.94, 0.50), Vector2(0.70, 0.50)]), Vector3.ZERO, "concrete", Vector3.ZERO, 40); k.lathe(PackedVector2Array([Vector2(0.984, 0.40), Vector2(0.984, 0.455)]), Vector3.ZERO, "hazard", Vector3.ZERO, 40)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0; k.box(Vector3(0.03, 0.34, 0.02), Vector3(sin(a) * 0.978, 0.29, cos(a) * 0.978), "steel_dark", 0.0, Vector3(0, rad_to_deg(a), 0))
		if i % 2 == 0: DevKit.eye(k, Vector3(sin(a) * 0.86, 0.50, cos(a) * 0.86), Vector3(-90, rad_to_deg(a), 0), 0.03)
	# vessel
	k.lathe(PackedVector2Array([Vector2(0.60, 0.42), Vector2(0.655, 0.52), Vector2(0.66, 0.60), Vector2(0.66, 1.34)]), Vector3.ZERO, "paint_white", Vector3.ZERO, 40)
	for y in [0.62, 0.80, 1.20]: k.ring(0.662, 0.013, Vector3(0, y, 0), "steel", Vector3.ZERO, 36, 5)
	k.cyl(0.78, 0.085, Vector3(0, 1.385, 0), "steel_dark", Vector3.ZERO, 40, 0.012); k.cyl(0.78, 0.085, Vector3(0, 1.478, 0), "steel_dark", Vector3.ZERO, 40, 0.012); k.cyl(0.765, 0.012, Vector3(0, 1.4315, 0), "copper", Vector3.ZERO, 36, 0.0)
	k.lathe(PackedVector2Array([Vector2(0.66, 1.52), Vector2(0.635, 1.62), Vector2(0.55, 1.74), Vector2(0.42, 1.82), Vector2(0.36, 1.84)]), Vector3.ZERO, "paint_white", Vector3.ZERO, 40, true); k.cyl(0.36, 0.05, Vector3(0, 1.85, 0), "steel_dark", Vector3.ZERO, 28, 0.008)
	# window castings around the water jacket
	# rod drives: seven housings in a cage
	k.cyl(0.055, 0.30, Vector3(0, 2.02, 0), "paint_teal", Vector3.ZERO, 16, 0.008)
	for i in 6: var a := TAU * i / 6.0; var p := Vector3(sin(a) * 0.205, 0, cos(a) * 0.205); k.cyl(0.050, 0.24, p + Vector3(0, 1.99, 0), "paint_teal", Vector3.ZERO, 14, 0.008); k.cyl(0.062, 0.022, p + Vector3(0, 1.89, 0), "steel", Vector3.ZERO, 14, 0.0)
	for i in 6: var a := TAU * (i + 0.5) / 6.0; k.cyl(0.012, 0.50, Vector3(sin(a) * 0.33, 2.12, cos(a) * 0.33), "steel", Vector3.ZERO, 7, 0.0)
	k.ring(0.33, 0.016, Vector3(0, 2.37, 0), "paint_yellow", Vector3.ZERO, 24, 6); k.ring(0.33, 0.010, Vector3(0, 2.12, 0), "steel", Vector3.ZERO, 24, 5)
	# coolant loops
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.45, 1.70, -0.30), Vector3(s * 0.88, 1.70, -0.46), Vector3(s * 0.88, 0.76, -0.46), Vector3(s * 0.60, 0.66, -0.30)]), 0.070, "insulation", 14, 0.16)
		for y in [1.45, 0.98]: k.cyl(0.082, 0.022, Vector3(s * 0.88, y, -0.46), "steel", Vector3.ZERO, 16, 0.0)
		k.cyl(0.13, 0.05, Vector3(s * 0.88, 1.20, -0.46), "paint_teal", Vector3.ZERO, 20, 0.008); DevKit.wheel(k, 0.09, Vector3(s * 0.95, 1.20, -0.46), Vector3(0, s * 90, 0), "paint_red", 5, 0.05)
	k.tube(PackedVector3Array([Vector3(0.62, 0.70, 0.10), Vector3(0.92, 0.70, 0.10), Vector3(0.92, 0.40, 0.0), Vector3(1.05, 0.40, 0.0)]), 0.050, "steel", 12, 0.10); k.box(Vector3(0.14, 0.14, 0.24), Vector3(1.0, 0.40, 0.0), "paint_teal", 0.02)
	# trunk to the power gland, warning beacon
	k.box(Vector3(0.24, 0.28, 0.28), Vector3(0, 2.0, -0.92), "paint_white", 0.018); k.box(Vector3(0.10, 1.72, 0.10), Vector3(0, 1.10, -0.94), "paint_white", 0.012); k.tube(PackedVector3Array([Vector3(0, 2.05, -0.80), Vector3(0, 2.05, -0.36)]), 0.030, "rubber", 9, 0.0); DevKit.hazard(k, Vector2(0.20, 0.03), Vector3(0, 1.92, -0.780))
	k.cyl(0.07, 0.03, Vector3(0, 2.15, -0.92), "steel_dark", Vector3.ZERO, 14, 0.004)
	# control desk
	k.box(Vector3(0.80, 0.30, 0.16), Vector3(0, 0.735, 0.940), "paint_green", 0.016, Vector3(-20, 0, 0)); for s in [-1.0, 1.0]: k.box(Vector3(0.06, 0.60, 0.10), Vector3(s * 0.33, 0.33, 1.00), "steel_dark", 0.008); k.box(Vector3(0.05, 0.05, 0.30), Vector3(s * 0.33, 0.76, 0.76), "steel_dark", 0.0)
	var old := k.xf; k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20), 0, 0)), Vector3(0, 0.762, 1.015))
	DevKit.frame(k, Vector2(0.34, 0.21), Vector3(-0.13, -0.022, 0.0), Vector3.ZERO, 0.02, 0.028, "black"); DevKit.bolt_frame(k, Vector2(0.76, 0.26), 4, 2, Vector3(0, -0.028, 0.0), Vector3.ZERO, 0.007); DevKit.text(k, "SCRAM", Vector3(-0.345, 0.045, 0), Vector3.ZERO, 0.030, DevKit.CHALK)
	k.cyl(0.034, 0.02, Vector3(-0.345, -0.03, 0.01), "steel", DevKit.UP, 18, 0.004); k.cyl(0.028, 0.03, Vector3(-0.345, -0.03, 0.03), "paint_red", DevKit.UP, 16, 0.008); k.xf = old
	DevKit.plate(k, "SEABED REACTOR  25 kW", Vector3(0, 0.235, 0.986), Vector3.ZERO, 0.052); DevKit.ports(k, def, 0.05)
func _windows(k: MeshKit) -> void:
	for i in 8: var a := TAU * i / 8.0; k.cyl(0.090, 0.016, Vector3(sin(a) * 0.670, 1.0, cos(a) * 0.670), DevGlow.mat(), Vector3(90, rad_to_deg(a), 0), 18, 0.0)
func _rods(k: MeshKit) -> void:
	k.cyl(0.018, 0.34, Vector3(0, 2.18, 0), "steel", Vector3.ZERO, 8, 0.0); for i in 6: var a := TAU * i / 6.0; k.cyl(0.016, 0.28, Vector3(sin(a) * 0.205, 2.10, cos(a) * 0.205), "steel", Vector3.ZERO, 8, 0.0); k.cyl(0.030, 0.03, Vector3(sin(a) * 0.205, 2.245, cos(a) * 0.205), "paint_red", Vector3.ZERO, 10, 0.004)
	k.cyl(0.034, 0.03, Vector3(0, 2.355, 0), "paint_red", Vector3.ZERO, 10, 0.004)

func draw() -> void:
	var out := num("output", 17000.0); var temp := num("temp", 312.0); var s := status_text(); var bad := DevKit.state_of(device) == DevKit.RED
	level = clampf(num("level", 68.0) * 0.01, 0.0, 1.0); dials[0].value = temp / 600.0; dials[1].value = clampf((temp - 60.0) / 520.0, 0.0, 1.0)
	panel.pair(0, "OUTPUT", Fmt.watts(out), DevScreen.BRIGHT); panel.bar(1, 0, 14, out / float(def.get("rated", 25000.0))); panel.pair(2, "CORE", "%d°C" % roundi(temp), DevScreen.C_RED if temp > 420.0 else DevScreen.NORMAL); panel.pair(3, "FUEL", "%d%%" % roundi(num("fuel", 81.0)))
	panel.line(4, s.left(14).to_upper() if s != "" else "CRITICAL", DevScreen.C_RED if bad else DevScreen.C_GREEN)
	beacon.set_state(DevKit.RED if bad else (DevKit.AMBER if level > 0.02 else DevKit.OFF), bad)
func animate(dt: float) -> void:
	_shown = level if dt == 0.0 else DevKit.ease_to(_shown, level, 2.0, dt); var f := sqrt(_shown)
	DevGlow.put(ports_glow, BLUE, 2.3 * f, 0.35, Color(0.02, 0.05, 0.08)); glow.light_energy = f * 1.5; glow.visible = f > 0.01; rods.position.y = -0.10 + 0.12 * f; beacon.step(dt)
## Small hardware that is only worth drawing close up.
func _fine(k: MeshKit) -> void:
	for i in 24: var a := TAU * i / 24.0; k.cyl(0.026, 0.060, Vector3(sin(a) * 0.722, 1.548, cos(a) * 0.722), "steel", Vector3.ZERO, 6, 0.0); k.cyl(0.013, 0.04, Vector3(sin(a) * 0.722, 1.59, cos(a) * 0.722), "steel", Vector3.ZERO, 6, 0.0)
	for i in 8:
		var a := TAU * i / 8.0
		var old := k.xf; k.xf = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * 0.655 + Vector3(0, 1.0, 0))
		k.lathe(PackedVector2Array([Vector2(0.135, 0.0), Vector2(0.135, 0.028), Vector2(0.125, 0.038), Vector2(0.092, 0.038), Vector2(0.082, 0.014)]), Vector3.ZERO, "paint_orange", DevKit.UP, 18); DevKit.bolt_circle(k, 0.112, 6, Vector3(0, 0, 0.038), Vector3.ZERO, 0.010); k.xf = old
	DevKit.trefoil(k, 0.12, Vector3(sin(0.785) * 0.985, 0.255, cos(0.785) * 0.985), Vector3(0, 45, 0)); DevKit.trefoil(k, 0.12, Vector3(-sin(0.785) * 0.985, 0.255, cos(0.785) * 0.985), Vector3(0, -45, 0))
