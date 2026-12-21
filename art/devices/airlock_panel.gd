extends MachineVisual
## Lock keeper's panel: two pressures side by side, five step lamps, one big green button and a guarded release.
var panel: DevScreen
var steps: Array[DevLamp] = []
var button: MeshInstance3D
const NAMES := ["READY", "DOORS", "FLOOD", "DRAIN", "FREE"]

func build() -> void:
	redraw = 0.2; DevKit.add(self, "airlock_panel", _model); panel = screen(Vector2(0.355, 0.155), 20, 5, Vector3(0, 0.222, 0.093))
	dial(0.066, Vector3(-0.115, 0.052, 0.080), Vector3.ZERO, "bar", 0.9); dial(0.066, Vector3(0.115, 0.052, 0.080), Vector3.ZERO, "bar", 0.9)
	for i in 5: steps.append(DevLamp.make(self, 0.010, Vector3(-0.160 + i * 0.080, -0.082, 0.080)))
	button = DevKit.add(self, "airlock_button", func(k: MeshKit) -> void: k.cyl(0.040, 0.022, Vector3(-0.095, -0.215, 0.099), DevGlow.mat(), DevKit.UP, 24, 0.007), Vector3.ZERO, Vector3.ZERO, false); lamp(0.011, Vector3(0.205, 0.318, 0.080)); settle()

func _model(k: MeshKit) -> void:
	k.box(Vector3(0.47, 0.67, 0.022), Vector3(0, 0, 0.011), "steel_dark", 0.005); k.box(Vector3(0.48, 0.665, 0.060), Vector3(0, 0.004, 0.050), "paint_white", 0.018); DevKit.bolt_frame(k, Vector2(0.445, 0.63), 2, 4, Vector3(0, 0.004, 0.080), Vector3.ZERO, 0.007)
	DevKit.frame(k, Vector2(0.395, 0.195), Vector3(0, 0.222, 0.080), Vector3.ZERO, 0.020, 0.024, "black"); k.box(Vector3(0.37, 0.17, 0.008), Vector3(0, 0.222, 0.082), "black", 0.0)
	DevKit.text(k, "IN HERE", Vector3(-0.115, -0.043, 0.080), Vector3.ZERO, 0.028); DevKit.text(k, "OTHER SIDE", Vector3(0.115, -0.043, 0.080), Vector3.ZERO, 0.028)
	k.box(Vector3(0.40, 0.056, 0.004), Vector3(0, -0.091, 0.0805), "paint_dark", 0.0)
	for i in 5: DevKit.text(k, NAMES[i], Vector3(-0.160 + i * 0.080, -0.107, 0.0825), Vector3.ZERO, 0.022, DevKit.CHALK)
	k.cyl(0.054, 0.012, Vector3(-0.095, -0.215, 0.085), "steel", DevKit.UP, 26, 0.004); DevKit.text(k, "CYCLE", Vector3(-0.095, -0.286, 0.080), Vector3.ZERO, 0.036)
	k.cyl(0.030, 0.034, Vector3(0.115, -0.215, 0.097), "paint_red", DevKit.UP, 20, 0.008); DevKit.frame(k, Vector2(0.105, 0.105), Vector3(0.115, -0.215, 0.080), Vector3.ZERO, 0.014, 0.030, "paint_yellow"); DevKit.hazard(k, Vector2(0.15, 0.016), Vector3(0.115, -0.152, 0.080)); DevKit.text(k, "RELEASE", Vector3(0.115, -0.286, 0.080), Vector3.ZERO, 0.036)
	DevKit.ports(k, def, 0.03)

func draw() -> void:
	var here := num("pressure", 101.3); var there := num("beyond", 342.0); var s := status_text(); var phase := int(num("phase", 2)); var busy := working()
	dials[0].show_kpa(here, there); dials[1].show_kpa(there, here); panel.line(0, " %s " % str(val("step", "Flooding")).to_upper(), DevScreen.INVERSE, 0); panel.pair(1, "IN HERE", Fmt.bar(here), DevScreen.BRIGHT); panel.pair(2, "OTHER SIDE", Fmt.bar(there), DevScreen.BRIGHT)
	panel.bar(3, 0, 20, num("progress", 58.0) * 0.01 if busy else 0.0); panel.line(4, s.left(20).to_upper() if s != "" else ("KEEP CLEAR OF DOORS" if busy else ("OPEN TO THE SEA" if num("side", 0) > 0.5 else "OPEN TO THE BASE")), DevScreen.C_RED if DevKit.state_of(device) == DevKit.RED else DevScreen.DIM)
	for i in 5: steps[i].set_state((DevKit.GREEN if i == 0 else (DevKit.RED if i == 4 else DevKit.AMBER)) if i == phase and has_power() else DevKit.OFF, busy and i == phase)
	DevGlow.put(button, Color(0.10, 0.95, 0.25), (0.25 if busy else 0.9) if has_power() else 0.0, 0.0, Color(0.03, 0.22, 0.07))
func animate(dt: float) -> void:
	for l in steps: l.step(dt)
