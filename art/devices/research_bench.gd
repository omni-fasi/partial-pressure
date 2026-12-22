extends MachineVisual
## Research bench: a 1970s tape drive in an enamel cabinet beside a desk with a terminal. Two reels behind smoked glass turn while
## a tape is read; the terminal shows the block count, the time left and what the last tape held. 1.4 x 1.6 x 0.8 m, front +Z.
var reel_a: Node3D
var reel_b: Node3D
var panel: DevScreen
var read_lamp: DevLamp
var lamp_light: OmniLight3D
var _spin := 0.0

const DRIVE_X := -0.43                    ## centre of the drive cabinet
const REEL_Y := 1.22
const FRONT := 0.33                       ## front face of the cabinets

func build() -> void:
	DevKit.add(self, "research_bench", _model)
	reel_a = _reel_node(Vector3(DRIVE_X - 0.125, REEL_Y, FRONT + 0.03)); reel_b = _reel_node(Vector3(DRIVE_X + 0.125, REEL_Y, FRONT + 0.03))
	DevKit.add(self, "research_bench_glass", _glass, Vector3.ZERO, Vector3.ZERO, false)
	panel = screen(Vector2(0.30, 0.21), 16, 6, Vector3(0.27, 1.113, 0.090), Vector3(-12, 0, 0))
	lamp(0.014, Vector3(DRIVE_X - 0.17, 0.835, FRONT + 0.012)); read_lamp = DevLamp.make(self, 0.014, Vector3(DRIVE_X - 0.125, 0.835, FRONT + 0.012))      # its own: lit while a tape runs
	lamp_light = OmniLight3D.new(); lamp_light.position = Vector3(0.27, 1.50, 0.18); lamp_light.omni_range = 1.5; lamp_light.light_energy = 0.0; lamp_light.light_color = Color(1.0, 0.86, 0.66)
	lamp_light.distance_fade_enabled = true; lamp_light.distance_fade_begin = 14.0; lamp_light.distance_fade_length = 4.0; lamp_light.shadow_enabled = false; add_child(lamp_light)
	settle()

func _reel_node(at: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = at; add_child(n); DevKit.add(n, "research_bench_reel", _reel)
	return n

func _model(k: MeshKit) -> void:
	# drive cabinet: off-white enamel, dark plinth, top cap
	k.box(Vector3(0.54, 0.06, 0.66), Vector3(DRIVE_X, 0.03, -0.02), "paint_dark", 0.006)
	k.box(Vector3(0.54, 1.50, 0.70), Vector3(DRIVE_X, 0.81, -0.02), "paint_white", 0.018)
	k.box(Vector3(0.56, 0.04, 0.72), Vector3(DRIVE_X, 1.575, -0.02), "steel_dark", 0.008)
	# glazed door standing proud of the cabinet, black back panel, reels and the head behind the glass
	DevKit.frame(k, Vector2(0.50, 0.56), Vector3(DRIVE_X, 1.17, FRONT + 0.035), Vector3.ZERO, 0.025, 0.07, "steel")
	k.box(Vector3(0.46, 0.52, 0.006), Vector3(DRIVE_X, 1.17, FRONT + 0.003), "black", 0.0)
	# head block between the reels, tape path guides
	k.box(Vector3(0.09, 0.07, 0.04), Vector3(DRIVE_X, 1.02, FRONT + 0.026), "steel", 0.006)
	for sx in [-1.0, 1.0]: k.cyl(0.014, 0.04, Vector3(DRIVE_X + sx * 0.075, 1.02, FRONT + 0.026), "steel", DevKit.UP, 10, 0.0)
	k.box(Vector3(0.30, 0.006, 0.012), Vector3(DRIVE_X, 1.055, FRONT + 0.03), Mats.tint("rubber", Color(0.25, 0.16, 0.08)), 0.0)
	# vacuum columns: two dark slots with a tape loop showing
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.09, 0.30, 0.02), Vector3(DRIVE_X + sx * 0.12, 0.62, FRONT + 0.0), "black", 0.004)
		DevKit.frame(k, Vector2(0.11, 0.32), Vector3(DRIVE_X + sx * 0.12, 0.62, FRONT), Vector3.ZERO, 0.01, 0.01, "steel_dark")
		k.box(Vector3(0.07, 0.006, 0.006), Vector3(DRIVE_X + sx * 0.12, 0.55 + sx * 0.04, FRONT + 0.012), Mats.tint("rubber", Color(0.25, 0.16, 0.08)), 0.0)
	# control strip: lamps, push buttons, a toggle, the name plate
	k.box(Vector3(0.50, 0.08, 0.02), Vector3(DRIVE_X, 0.835, FRONT + 0.001), "paint_dark", 0.004)
	for i in 4: k.box(Vector3(0.04, 0.03, 0.016), Vector3(DRIVE_X - 0.04 + i * 0.055, 0.835, FRONT + 0.012), ["paint_white", "paint_white", "paint_orange", "paint_red"][i], 0.004)
	DevKit.toggle(k, Vector3(DRIVE_X + 0.205, 0.835, FRONT + 0.011), Vector3.ZERO, true)
	DevKit.plate(k, "TAPE READER", Vector3(DRIVE_X, 0.34, FRONT + 0.0), Vector3.ZERO, 0.036)
	DevKit.grille(k, Vector2(0.40, 0.16), Vector3(DRIVE_X, 0.15, FRONT), Vector3.ZERO, 6, "steel_dark")
	DevKit.handle(k, 0.12, Vector3(DRIVE_X + 0.20, 1.17, FRONT + 0.072), Vector3(0, 0, 90), "steel", 0.007, 0.03)
	# desk: enamel pedestal with drawers, black top, orange edge
	k.box(Vector3(0.46, 0.72, 0.64), Vector3(0.43, 0.38, -0.04), "paint_white", 0.014)
	for i in 3:
		k.box(Vector3(0.42, 0.20, 0.02), Vector3(0.43, 0.15 + i * 0.225, 0.285), "paint_green", 0.006); DevKit.handle(k, 0.14, Vector3(0.43, 0.20 + i * 0.225, 0.295), Vector3.ZERO, "steel", 0.006, 0.025)
	k.box(Vector3(0.05, 0.72, 0.60), Vector3(-0.13, 0.38, -0.04), "paint_white", 0.01)
	k.box(Vector3(0.88, 0.04, 0.74), Vector3(0.24, 0.76, -0.02), "black", 0.008)
	k.box(Vector3(0.88, 0.035, 0.016), Vector3(0.24, 0.762, 0.352), "paint_orange", 0.004)
	k.box(Vector3(0.38, 0.03, 0.56), Vector3(0.10, 0.07, -0.06), "paint_dark", 0.004)                 # footrest
	# terminal: enamel case, tilted face, keyboard
	k.box(Vector3(0.40, 0.32, 0.36), Vector3(0.27, 0.95, -0.08), "paint_white", 0.03)
	k.box(Vector3(0.40, 0.30, 0.06), Vector3(0.27, 1.105, 0.055), "paint_white", 0.02, Vector3(-12, 0, 0))
	var old := k.xf; k.xf = old * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-12), 0, 0)), Vector3(0.27, 1.111, 0.086))
	DevKit.frame(k, Vector2(0.34, 0.25), Vector3.ZERO, Vector3.ZERO, 0.02, 0.012, "black")
	k.xf = old
	k.box(Vector3(0.34, 0.035, 0.15), Vector3(0.27, 0.795, 0.21), "paint_grey", 0.01, Vector3(6, 0, 0))
	for r in 3: for c in 10: k.box(Vector3(0.022, 0.012, 0.022), Vector3(0.27 - 0.135 + c * 0.03, 0.818 - r * 0.004, 0.17 + r * 0.032), "black" if (r + c) % 5 else "paint_orange", 0.002, Vector3(6, 0, 0))
	# printout tray and a stack of tape cans on the desk
	k.box(Vector3(0.18, 0.012, 0.22), Vector3(0.58, 0.786, 0.10), "paint_white", 0.002, Vector3(0, -8, 0)); k.box(Vector3(0.16, 0.004, 0.20), Vector3(0.58, 0.794, 0.10), Mats.tint("paint_white", Color(0.93, 0.93, 0.85)), 0.0, Vector3(0, -8, 0))
	for i in 3: k.cyl(0.13, 0.03, Vector3(0.56, 0.795 + i * 0.032, -0.22), ["paint_grey", "steel_dark", "paint_grey"][i], Vector3.ZERO, 22, 0.005)
	DevKit.text(k, "RESEARCH", Vector3(0.43, 0.70, 0.297), Vector3.ZERO, 0.03, DevKit.INK)
	# lamp arm over the desk
	k.cyl(0.012, 0.80, Vector3(0.62, 1.18, -0.32), "steel", Vector3.ZERO, 8, 0.0); k.tube(PackedVector3Array([Vector3(0.62, 1.58, -0.32), Vector3(0.50, 1.60, -0.05), Vector3(0.30, 1.56, 0.14)]), 0.010, "steel", 8, 0.06)
	k.lathe(PackedVector2Array([Vector2(0.015, 0.0), Vector2(0.07, -0.06), Vector2(0.075, -0.075)]), Vector3(0.28, 1.57, 0.16), "paint_orange", Vector3.ZERO, 18)
	DevKit.ports(k, def, 0.05)

func _reel(k: MeshKit) -> void:
	# a 10.5-inch reel seen face on: flanges, three windows, the tape pack and the hub
	k.cyl(0.115, 0.004, Vector3(0, 0, 0.012), "steel", DevKit.UP, 32, 0.0); k.cyl(0.115, 0.004, Vector3(0, 0, -0.012), "steel", DevKit.UP, 32, 0.0)
	k.cyl(0.085, 0.02, Vector3.ZERO, Mats.tint("rubber", Color(0.22, 0.14, 0.07)), DevKit.UP, 28, 0.0)
	for i in 3:
		var a := TAU * i / 3.0
		k.cyl(0.03, 0.006, Vector3(cos(a), sin(a), 0) * 0.07 + Vector3(0, 0, 0.0145), "black", DevKit.UP, 14, 0.0)
	k.cyl(0.03, 0.03, Vector3.ZERO, "paint_orange", DevKit.UP, 14, 0.004); k.cyl(0.012, 0.034, Vector3.ZERO, "steel", DevKit.UP, 10, 0.0)
	k.box(Vector3(0.006, 0.05, 0.004), Vector3(0, 0, 0.018), "steel", 0.0)

func _glass(k: MeshKit) -> void:
	k.box(Vector3(0.46, 0.52, 0.006), Vector3(DRIVE_X, 1.17, FRONT + 0.062), "glass", 0.0)

func draw() -> void:
	var on := working(); var p := num("progress", 40.0) * 0.01; var s := status_text()
	if device == null: panel.line(0, "TAPE 3", DevScreen.BRIGHT); panel.bar(1, 0, 16, 0.4); panel.pair(2, "BLOCK", "0412"); panel.pair(3, "LEFT", "1:48"); panel.line(4, "READING", DevScreen.DIM); return
	var last := String(val("last", "")).to_upper()
	panel.line(0, ("READING " + String(val("reading", "")).to_upper()).left(16) if on else "READER IDLE", DevScreen.BRIGHT if on else DevScreen.NORMAL)
	panel.bar(1, 0, 16, p if on else 0.0)
	panel.pair(2, "BLOCK", "%04d" % int(p * 1024.0) if on else "----")
	panel.pair(3, "LEFT", Fmt.time(num("time_left", 0.0)) if on else "-")
	panel.pair(4, "RACK", str(int(num("tapes", 0.0))))
	panel.line(5, (last if last != "" and s == "" else s.to_upper()).left(16), DevScreen.C_RED if DevKit.state_of(device) == DevKit.RED else DevScreen.DIM)
	read_lamp.set_state(DevKit.AMBER if on else DevKit.OFF, on)
	var lit := 1.0 if has_power() else 0.0; lamp_light.light_energy = 0.7 * lit; lamp_light.visible = lit > 0.0

func animate(dt: float) -> void:
	_spin += act * dt * 5.0                 # supply reel turns faster than the take-up reel as the pack moves across
	reel_a.rotation.z = -_spin * 1.15; reel_b.rotation.z = -_spin * 0.85
	read_lamp.step(dt)
