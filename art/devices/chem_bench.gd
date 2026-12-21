extends MachineVisual
## Wet bench: stirred glass reactor, a still, reagent shelf, all under a small hood.
var stir: Node3D
var liquid: MeshInstance3D
var flask: MeshInstance3D
var tube: MeshInstance3D
var lamp_light: OmniLight3D
var panel: DevScreen
const TINT := {"polymer": Color(0.95, 0.62, 0.10), "acrylic": Color(0.75, 0.85, 0.95), "soda_lime": Color(0.85, 0.35, 0.75), "sapphire_glass": Color(0.20, 0.45, 1.0), "composite": Color(0.25, 0.80, 0.45), "fuel_pellet": Color(0.65, 0.95, 0.15), "medkit": Color(0.90, 0.20, 0.15)}
var tint := TINT.polymer

func build() -> void:
	DevKit.add(self, "chem_bench", _model); stir = Node3D.new(); stir.position = Vector3(-0.50, 0, 0.08); add_child(stir); DevKit.add(stir, "chem_stir", _stir)
	liquid = DevKit.add(self, "chem_liquid", func(k: MeshKit) -> void: k.cyl(0.107, 0.235, Vector3(-0.50, 1.088, 0.08), DevGlow.mat(), Vector3.ZERO, 24, 0.012), Vector3.ZERO, Vector3.ZERO, false)
	flask = DevKit.add(self, "chem_flask", _boil, Vector3.ZERO, Vector3.ZERO, false); DevKit.add(self, "chem_glass", _glass, Vector3.ZERO, Vector3.ZERO, false)
	tube = DevKit.add(self, "chem_tube", func(k: MeshKit) -> void: k.box(Vector3(1.30, 0.012, 0.06), Vector3(0, 1.512, 0.02), DevGlow.mat(), 0.0), Vector3.ZERO, Vector3.ZERO, false)
	lamp_light = OmniLight3D.new(); lamp_light.position = Vector3(0, 1.40, 0.10); lamp_light.omni_range = 1.7; lamp_light.light_color = Color(1.0, 0.93, 0.80); lamp_light.distance_fade_enabled = true; lamp_light.distance_fade_begin = 16.0; lamp_light.distance_fade_length = 5.0; add_child(lamp_light)
	panel = screen(Vector2(0.24, 0.14), 14, 5, Vector3(0.575, 1.075, 0.0985), Vector3(-14, 0, 0)); dial(0.040, Vector3(0.712, 0.776, 0.355), Vector3.ZERO, "°C", 0.7).times(30); lamp(0.013, Vector3(0.630, 0.776, 0.355)); settle()

func _model(k: MeshKit) -> void:
	# cabinet and worktop
	k.box(Vector3(1.54, 0.09, 0.66), Vector3(0, 0.045, -0.02), "steel_dark", 0.006); k.box(Vector3(1.56, 0.74, 0.72), Vector3(0, 0.46, -0.02), "paint_white", 0.016); k.box(Vector3(1.60, 0.045, 0.80), Vector3(0, 0.853, 0), "black", 0.010); k.box(Vector3(1.60, 0.03, 0.025), Vector3(0, 0.880, 0.385), "steel", 0.006)
	for i in 2:
		var x := -0.555 + i * 0.44
		k.box(Vector3(0.41, 0.48, 0.02), Vector3(x, 0.38, 0.345), "paint_green", 0.006); DevKit.handle(k, 0.14, Vector3(x + 0.16, 0.42, 0.355), Vector3(0, 0, 90), "steel", 0.007, 0.03); for y in [0.20, 0.56]: k.cyl(0.010, 0.05, Vector3(x - 0.205, y, 0.355), "steel", Vector3.ZERO, 8, 0.0)
	for i in 3: k.box(Vector3(0.50, 0.145, 0.02), Vector3(0.41, 0.215 + i * 0.165, 0.345), "paint_green", 0.006); DevKit.handle(k, 0.18, Vector3(0.41, 0.225 + i * 0.165, 0.355), Vector3.ZERO, "steel", 0.007, 0.03)
	k.box(Vector3(1.54, 0.10, 0.02), Vector3(0, 0.775, 0.345), "paint_dark", 0.004); DevKit.plate(k, "CHEMISTRY BENCH", Vector3(-0.55, 0.775, 0.355), Vector3.ZERO, 0.042); for i in 3: DevKit.knob(k, 0.020, Vector3(-0.10 + i * 0.09, 0.775, 0.355), Vector3.ZERO, "steel", i * 60.0 - 40.0)
	DevKit.text(k, "HEAT  STIR  GAS", Vector3(0.36, 0.775, 0.355), Vector3.ZERO, 0.034, DevKit.CHALK)
	# back board, reagent shelf, hood
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.72, 0.05), Vector3(s * 0.765, 1.22, -0.34), "steel", 0.006); k.box(Vector3(0.035, 0.035, 0.46), Vector3(s * 0.765, 1.555, -0.12), "steel", 0.004)
	k.box(Vector3(1.48, 0.62, 0.02), Vector3(0, 1.19, -0.350), "paint_teal", 0.004); k.box(Vector3(1.46, 0.022, 0.15), Vector3(0, 1.265, -0.265), "steel", 0.004); k.box(Vector3(1.46, 0.030, 0.010), Vector3(0, 1.295, -0.192), "steel", 0.0)
	k.box(Vector3(1.60, 0.065, 0.62), Vector3(0, 1.555, -0.06), "paint_white", 0.016); k.box(Vector3(1.56, 0.10, 0.012), Vector3(0, 1.535, 0.255), "paint_orange", 0.004); k.box(Vector3(1.36, 0.02, 0.12), Vector3(0, 1.52, 0.02), "steel_dark", 0.004); DevKit.text(k, "NO SMOKING", Vector3(0, 1.535, 0.262), Vector3.ZERO, 0.05)
	var caps := ["paint_red", "paint_orange", "black", "paint_teal", "paint_yellow", "black", "paint_red", "paint_white"]
	for i in 8:
		var x := -0.62 + i * 0.135; var h := 0.085 + 0.03 * (i % 3); k.cyl(0.036, h, Vector3(x, 1.278 + h * 0.5, -0.262), Mats.tint("glass", Color(0.45, 0.22, 0.06, 0.92)) if i % 2 else "paint_white", Vector3.ZERO, 14, 0.008); k.cyl(0.020, 0.028, Vector3(x, 1.290 + h, -0.262), caps[i], Vector3.ZERO, 10, 0.003); k.box(Vector3(0.040, 0.034, 0.003), Vector3(x, 1.278 + h * 0.45, -0.2255), "paint_white", 0.0)
	k.box(Vector3(0.24, 0.15, 0.09), Vector3(0.56, 1.36, -0.265), Mats.tint("paint_white", Color(0.05, 0.36, 0.16)), 0.012); k.box(Vector3(0.10, 0.028, 0.004), Vector3(0.56, 1.36, -0.219), "paint_white", 0.0); k.box(Vector3(0.028, 0.10, 0.004), Vector3(0.56, 1.36, -0.219), "paint_white", 0.0)
	# reactor: jacket flanges, tie rods, lid with motor
	k.cyl(0.155, 0.035, Vector3(-0.50, 0.905, 0.08), "steel", Vector3.ZERO, 26, 0.006); k.cyl(0.13, 0.03, Vector3(-0.50, 0.945, 0.08), "steel_dark", Vector3.ZERO, 24, 0.004); k.cyl(0.150, 0.026, Vector3(-0.50, 1.273, 0.08), "steel", Vector3.ZERO, 26, 0.005)
	for i in 4: var a := TAU * (i + 0.5) / 4.0; k.cyl(0.008, 0.36, Vector3(-0.50 + cos(a) * 0.138, 1.09, 0.08 + sin(a) * 0.138), "steel", Vector3.ZERO, 7, 0.0); k.cyl(0.014, 0.014, Vector3(-0.50 + cos(a) * 0.138, 1.292, 0.08 + sin(a) * 0.138), "brass", Vector3.ZERO, 6, 0.0)
	k.cyl(0.055, 0.12, Vector3(-0.50, 1.38, 0.08), "paint_orange", Vector3.ZERO, 16, 0.010); k.cyl(0.030, 0.05, Vector3(-0.50, 1.305, 0.08), "steel_dark", Vector3.ZERO, 12, 0.0); k.tube(PackedVector3Array([Vector3(-0.41, 1.286, 0.08), Vector3(-0.41, 1.34, 0.08), Vector3(-0.30, 1.34, 0.02), Vector3(-0.255, 1.31, -0.02)]), 0.010, "copper", 8, 0.03)
	# still: stand, mantle, clamp
	k.box(Vector3(0.22, 0.018, 0.20), Vector3(-0.05, 0.885, 0.02), "steel_dark", 0.004); k.cyl(0.009, 0.56, Vector3(-0.05, 1.16, -0.06), "steel", Vector3.ZERO, 8, 0.0); k.lathe(PackedVector2Array([Vector2(0.10, 0), Vector2(0.105, 0.01), Vector2(0.095, 0.075), Vector2(0.075, 0.085), Vector2(0.05, 0.03)]), Vector3(-0.05, 0.893, 0.05), "paint_grey", Vector3.ZERO, 22)
	k.box(Vector3(0.016, 0.016, 0.10), Vector3(-0.05, 1.14, -0.01), "steel", 0.0); k.box(Vector3(0.05, 0.03, 0.03), Vector3(-0.05, 1.14, -0.06), "steel_dark", 0.004); k.box(Vector3(0.014, 0.05, 0.12), Vector3(0.17, 1.075, 0.0), "steel_dark", 0.0); k.cyl(0.008, 0.18, Vector3(0.17, 0.97, -0.05), "steel", Vector3.ZERO, 7, 0.0); k.cyl(0.05, 0.012, Vector3(0.17, 0.882, -0.05), "steel_dark", Vector3.ZERO, 14, 0.0)
	# instrument box, notebook
	k.box(Vector3(0.32, 0.28, 0.18), Vector3(0.575, 1.02, -0.0), "paint_white", 0.014, Vector3(-14, 0, 0)); var old := k.xf; k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-14), 0, 0)), Vector3(0.575, 1.075, 0.074)); DevKit.frame(k, Vector2(0.27, 0.17), Vector3.ZERO, Vector3.ZERO, 0.016, 0.024, "black"); for i in 4: DevKit.toggle(k, Vector3(-0.10 + i * 0.045, -0.12, 0.0135), Vector3.ZERO, i != 2)
	k.xf = old; k.box(Vector3(0.17, 0.014, 0.12), Vector3(0.56, 0.885, 0.27), "paint_white", 0.002, Vector3(0, 12, 0)); k.box(Vector3(0.172, 0.006, 0.122), Vector3(0.56, 0.876, 0.27), "paint_red", 0.0, Vector3(0, 12, 0)); k.cyl(0.004, 0.13, Vector3(0.60, 0.896, 0.28), "paint_yellow", Vector3(0, 30, 90), 6, 0.0)
	k.box(Vector3(0.20, 0.12, 0.08), Vector3(0, 0.80, -0.35), "paint_white", 0.008); DevKit.ports(k, def, 0.04)
func _stir(k: MeshKit) -> void:
	k.cyl(0.007, 0.32, Vector3(0, 1.13, 0), "steel", Vector3.ZERO, 7, 0.0); for y in [1.00, 1.12]: for i in 3: k.box(Vector3(0.075, 0.022, 0.006), Vector3(0.042, y, 0).rotated(Vector3.UP, TAU * i / 3.0 + y * 5.0), "steel", 0.0, Vector3(35, rad_to_deg(TAU * i / 3.0 + y * 5.0), 0))
func _boil(k: MeshKit) -> void: k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.045, 0.008), Vector2(0.072, 0.035), Vector2(0.078, 0.062), Vector2(0, 0.064)]), Vector3(-0.05, 0.925, 0.05), DevGlow.mat(), Vector3.ZERO, 18, false); k.cyl(0.036, 0.05, Vector3(0.335, 0.912, 0.05), DevGlow.mat(), Vector3.ZERO, 14, 0.004)
func _glass(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.121, 0.955), Vector2(0.121, 1.262)]), Vector3(-0.50, 0, 0.08), "glass", Vector3.ZERO, 26, true)
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.008), Vector2(0.080, 0.036), Vector2(0.088, 0.078), Vector2(0.072, 0.122), Vector2(0.030, 0.150), Vector2(0.022, 0.175), Vector2(0.022, 0.30)]), Vector3(-0.05, 0.918, 0.05), "glass", Vector3.ZERO, 20, true)
	k.tube(PackedVector3Array([Vector3(-0.05, 1.215, 0.05), Vector3(-0.05, 1.245, 0.05), Vector3(0.01, 1.235, 0.05), Vector3(0.335, 0.985, 0.05), Vector3(0.335, 0.95, 0.05)]), 0.012, "glass", 9, 0.03); k.tube(PackedVector3Array([Vector3(0.05, 1.205, 0.05), Vector3(0.28, 1.028, 0.05)]), 0.027, "glass", 14, 0.0)
	k.lathe(PackedVector2Array([Vector2(0.042, 0.0), Vector2(0.042, 0.085), Vector2(0.046, 0.090)]), Vector3(0.335, 0.880, 0.05), "glass", Vector3.ZERO, 16, true)

func draw() -> void:
	var s := status_text(); var on := working(); var p := num("progress", 60.0) * 0.01
	if device and device.get("queue") is Array and not (device.get("queue") as Array).is_empty(): tint = TINT.get(device.get("queue")[0].id, TINT.polymer)
	panel.line(0, str(val("making", "Polymer")).left(14).to_upper() if on else "BENCH IDLE", DevScreen.BRIGHT); panel.bar(1, 0, 14, p if on else 0.0); panel.pair(2, "BATH", "%d°C" % roundi(18.0 + 64.0 * act)); panel.pair(3, "LEFT", Fmt.time(num("time_left", 24.0)) if on else "-"); panel.line(4, s.left(14).to_upper(), DevScreen.C_RED if DevKit.state_of(device) == DevKit.RED else DevScreen.DIM); dials[0].value = (18.0 + 64.0 * act) / 150.0
	var lit := 1.0 if has_power() else 0.0; DevGlow.put(tube, Color(1.0, 0.94, 0.82), 2.6 * lit); lamp_light.light_energy = 0.9 * lit; lamp_light.visible = lit > 0.0
func animate(dt: float) -> void:
	stir.rotation.y = fposmod(stir.rotation.y + act * 7.0 * dt, TAU); DevGlow.put(liquid, tint, 0.10 + 0.16 * act, 0.55 * act, tint * 0.6); DevGlow.put(flask, tint, 0.08 + 0.22 * act, act, tint * 0.6)
