extends MachineVisual
## Vacuum chamber with a manipulator inside, watched through a thick port. Gas bottles feed it, a rack runs it.
const C := Vector3(-0.36, 1.12, 0)
var arm: Node3D
var elbow: Node3D
var plat: Node3D
var part: Node3D
var beam: MeshInstance3D
var flash: OmniLight3D
var panel: DevScreen
var trace: DevScreen
var progress := 0.6
var _wave := PackedFloat32Array()
var _t := randf() * 50.0

func build() -> void:
	DevKit.add(self, "fabricator_mk2", _model); DevKit.add(self, "fab2_fine", _fine, Vector3.ZERO, Vector3.ZERO, false).visibility_range_end = 18.0; DevKit.add(self, "fab2_glass", func(k: MeshKit) -> void: k.cyl(0.385, 0.02, C + Vector3(0, 0, 0.462), "glass", DevKit.UP, 32, 0.0), Vector3.ZERO, Vector3.ZERO, false)
	plat = Node3D.new(); plat.position = C + Vector3(0, -0.30, 0.10); add_child(plat); DevKit.add(plat, "fab2_table", _table, Vector3.ZERO, Vector3.ZERO, false); part = Node3D.new(); part.position = Vector3(0, 0.03, 0); plat.add_child(part); DevKit.add(part, "fab2_part", _part, Vector3.ZERO, Vector3.ZERO, false)
	arm = Node3D.new(); arm.position = C + Vector3(-0.02, 0.36, 0.0); add_child(arm); DevKit.add(arm, "fab2_arm", _arm, Vector3.ZERO, Vector3.ZERO, false); elbow = Node3D.new(); elbow.position = Vector3(0.19, -0.13, 0.05); arm.add_child(elbow); DevKit.add(elbow, "fab2_fore", _fore, Vector3.ZERO, Vector3.ZERO, false)
	beam = DevKit.add(elbow, "fab2_beam", func(k: MeshKit) -> void: k.cyl(0.004, 0.10, Vector3(-0.19, -0.31, 0.03), DevGlow.mat(), Vector3.ZERO, 6, 0.0); k.sphere(0.013, Vector3(-0.19, -0.355, 0.03), DevGlow.mat(), 8), Vector3.ZERO, Vector3.ZERO, false)
	flash = OmniLight3D.new(); flash.position = C + Vector3(0, 0.05, 0.22); flash.omni_range = 1.6; flash.light_color = Color(1.0, 0.86, 0.66); flash.distance_fade_enabled = true; flash.distance_fade_begin = 16.0; flash.distance_fade_length = 4.0; add_child(flash)
	panel = screen(Vector2(0.44, 0.24), 20, 7, Vector3(0.655, 1.475, 0.4245)); trace = screen(Vector2(0.21, 0.13), 11, 4, Vector3(0.54, 1.225, 0.4245), Vector3.ZERO, DevScreen.GREEN); dial(0.052, Vector3(0.79, 1.225, 0.402), Vector3.ZERO, "Pa", 0.9, true).times(20); lamp(0.016, Vector3(0.69, 1.265, 0.402)); settle()


func _model(k: MeshKit) -> void:
	k.box(Vector3(1.96, 0.10, 0.90), Vector3(0, 0.05, 0), "steel_dark", 0.012)
	# chamber: barrel on a saddle, flanged mouth, dark lining
	k.lathe(PackedVector2Array([Vector2(0.0, -0.40), Vector2(0.30, -0.39), Vector2(0.44, -0.34), Vector2(0.515, -0.24), Vector2(0.53, -0.12), Vector2(0.53, 0.36)]), C, "paint_white", DevKit.UP, 40, true)
	k.lathe(PackedVector2Array([Vector2(0.53, 0.34), Vector2(0.60, 0.34), Vector2(0.605, 0.345), Vector2(0.605, 0.395), Vector2(0.60, 0.40), Vector2(0.46, 0.40)]), C, "steel_dark", DevKit.UP, 40)
	k.lathe(PackedVector2Array([Vector2(0.57, 0.405), Vector2(0.575, 0.41), Vector2(0.575, 0.45), Vector2(0.54, 0.485), Vector2(0.42, 0.49), Vector2(0.385, 0.475), Vector2(0.385, 0.40)]), C, "paint_orange", DevKit.UP, 40)
	k.lathe(PackedVector2Array([Vector2(0.40, 0.40), Vector2(0.48, 0.30), Vector2(0.48, -0.22), Vector2(0.0, -0.30)]), C, "paint_grey", DevKit.UP, 32); DevKit.bolt_circle(k, 0.48, 16, C + Vector3(0, 0, 0.488), Vector3.ZERO, 0.014, "steel")
	for i in 6:                                               # swing clamps on the door ring
		var a := TAU * i / 6.0 + 0.52; var d := Vector3(cos(a), sin(a), 0); k.box(Vector3(0.11, 0.045, 0.10), C + d * 0.595 + Vector3(0, 0, 0.42), "steel", 0.008, Vector3(0, 0, rad_to_deg(a)))
	for z in [-0.20, 0.10]: k.ring(0.533, 0.014, C + Vector3(0, 0, z), "steel", DevKit.UP, 36, 6)
	for s in [-1.0, 1.0]: k.box(Vector3(0.10, 0.56, 0.60), C + Vector3(s * 0.36, -0.75, 0), "paint_teal", 0.014)
	k.box(Vector3(1.10, 0.46, 0.70), C + Vector3(0, -0.80, -0.02), "paint_teal", 0.018); DevKit.cover(k, Vector2(0.44, 0.34), C + Vector3(-0.26, -0.79, 0.332), Vector3.ZERO, "paint_white"); DevKit.grille(k, Vector2(0.42, 0.34), C + Vector3(0.26, -0.79, 0.332), Vector3.ZERO, 8)
	k.box(Vector3(0.05, 0.16, 0.06), C + Vector3(-0.60, 0, 0.40), "steel_dark", 0.008)
	# turbo pump and exhaust on top
	k.cyl(0.13, 0.05, C + Vector3(0.10, 0.545, -0.10), "steel", Vector3.ZERO, 22, 0.008); k.cyl(0.10, 0.18, C + Vector3(0.10, 0.65, -0.10), "paint_grey", Vector3.ZERO, 20, 0.010); k.cyl(0.115, 0.03, C + Vector3(0.10, 0.755, -0.10), "steel", Vector3.ZERO, 22, 0.006); k.cyl(0.055, 0.08, C + Vector3(0.10, 0.805, -0.10), "steel_dark", Vector3.ZERO, 14, 0.006)
	k.tube(PackedVector3Array([C + Vector3(0.18, 0.66, -0.10), C + Vector3(0.40, 0.66, -0.10), C + Vector3(0.60, 0.66, -0.16)]), 0.032, "steel", 10, 0.06); DevKit.fins(k, Vector2(0.17, 0.12), 0.02, 8, C + Vector3(0.10, 0.65, 0.0), Vector3.ZERO, "paint_grey")
	# two process bottles at the left
	for i in 2:
		k.capsule(0.065, 0.46, Vector3(-0.90, 0.40, -0.26 + i * 0.17), "paint_orange" if i else "paint_yellow", Vector3.ZERO, 16); k.cyl(0.022, 0.06, Vector3(-0.90, 0.645, -0.26 + i * 0.17), "brass", Vector3.ZERO, 10, 0.004)
		k.tube(PackedVector3Array([Vector3(-0.90, 0.67, -0.26 + i * 0.17), Vector3(-0.90, 0.76, -0.26 + i * 0.17), Vector3(-0.84, 0.90 + i * 0.05, -0.26 + i * 0.17)]), 0.008, "copper", 6, 0.03)
	k.box(Vector3(0.17, 0.03, 0.42), Vector3(-0.90, 0.30, -0.175), "steel_dark", 0.004)
	# control rack
	k.box(Vector3(0.60, 1.72, 0.76), Vector3(0.66, 0.96, 0.0), "paint_white", 0.022); k.box(Vector3(0.54, 0.70, 0.016), Vector3(0.66, 1.40, 0.392), "paint_dark", 0.003); k.box(Vector3(0.54, 0.30, 0.016), Vector3(0.66, 0.88, 0.392), "paint_green", 0.004); k.box(Vector3(0.54, 0.44, 0.016), Vector3(0.66, 0.48, 0.392), "paint_green", 0.004)
	DevKit.frame(k, Vector2(0.48, 0.28), Vector3(0.655, 1.475, 0.400), Vector3.ZERO, 0.02, 0.03, "black"); DevKit.frame(k, Vector2(0.25, 0.17), Vector3(0.54, 1.225, 0.400), Vector3.ZERO, 0.02, 0.03, "black")
	DevKit.plate(k, "PRECISION FABRICATOR", Vector3(0.66, 1.70, 0.400), Vector3.ZERO, 0.042); k.box(Vector3(0.62, 0.05, 0.78), Vector3(0.66, 1.84, 0.0), "paint_orange", 0.01); k.box(Vector3(0.30, 0.09, 0.30), Vector3(0.66, 1.905, -0.05), "paint_white", 0.012)
	k.box(Vector3(0.76, 0.12, 0.10), Vector3(0.24, 1.88, -0.41), "paint_white", 0.012); DevKit.hazard(k, Vector2(1.92, 0.05), Vector3(0, 0.05, 0.451))
	DevKit.ports(k, def, 0.05)
func _table(k: MeshKit) -> void: k.cyl(0.20, 0.03, Vector3.ZERO, "steel_dark", Vector3.ZERO, 26, 0.006); k.cyl(0.05, 0.12, Vector3(0, -0.07, 0), "steel", Vector3.ZERO, 14, 0.0); for i in 4: var a := TAU * i / 4.0; k.box(Vector3(0.05, 0.02, 0.03), Vector3(cos(a) * 0.15, 0.022, sin(a) * 0.15), "brass", 0.004, Vector3(0, -rad_to_deg(a), 0))
func _part(k: MeshKit) -> void:                              # a turbine wheel
	k.lathe(PackedVector2Array([Vector2(0, -0.01), Vector2(0.115, -0.01), Vector2(0.115, 0.01), Vector2(0.05, 0.05), Vector2(0.035, 0.11), Vector2(0, 0.115)]), Vector3.ZERO, "brass", Vector3.ZERO, 22); for i in 10: k.box(Vector3(0.09, 0.05, 0.006), Vector3(0.065, 0.045, 0).rotated(Vector3.UP, TAU * i / 10.0), "steel", 0.0, Vector3(0, 36.0 * i, -28))
func _arm(k: MeshKit) -> void:
	k.cyl(0.075, 0.05, Vector3(0, 0.07, 0), "steel_dark", Vector3.ZERO, 16, 0.005); k.cyl(0.045, 0.10, Vector3(0, 0.02, 0), "paint_orange", Vector3.ZERO, 14, 0.006); k.tube(PackedVector3Array([Vector3(0, 0, 0.0), Vector3(0.19, -0.13, 0.05)]), 0.030, "paint_orange", 10, 0.0); k.cyl(0.040, 0.075, Vector3(0.19, -0.13, 0.05), "steel_dark", Vector3(90, 0, 0), 14, 0.005)
func _fore(k: MeshKit) -> void:
	k.tube(PackedVector3Array([Vector3.ZERO, Vector3(-0.19, -0.12, 0.03)]), 0.023, "paint_orange", 10, 0.0); k.cyl(0.032, 0.06, Vector3(-0.19, -0.12, 0.03), "steel_dark", Vector3(90, 0, 0), 12, 0.004); k.cyl(0.026, 0.09, Vector3(-0.19, -0.18, 0.03), "steel", Vector3.ZERO, 12, 0.004, 0.030); k.cyl(0.009, 0.05, Vector3(-0.19, -0.245, 0.03), "copper", Vector3.ZERO, 8, 0.0, 0.020)

func draw() -> void:
	progress = num("progress", 60.0) * 0.01; var s := status_text(); var on := working()
	panel.line(0, " PRECISION CELL ", DevScreen.INVERSE, 0); panel.line(1, str(val("making", "Advanced electronics")).left(20).to_upper() if on else "TABLE CLEAR", DevScreen.BRIGHT); panel.bar(2, 0, 20, progress if on else 0.0); panel.pair(3, "DONE", "%d%%" % roundi(progress * 100.0) if on else "-"); panel.pair(4, "QUEUE", "%d" % int(num("queued", 1))); panel.pair(5, "ALL DONE IN", Fmt.time(num("time_left", 96.0)) if on else "-")
	panel.line(6, s.left(20).to_upper() if s != "" else ("BEAM ON" if on else "READY"), DevScreen.C_RED if DevKit.state_of(device) == DevKit.RED else DevScreen.DIM)
	if _wave.size() < 48: for i in 48: _wave.append(0.2)
	_wave.remove_at(0); _wave.append(0.12 + act * (0.45 + 0.35 * randf()) if fmod(_t, 1.4) > 0.3 else 0.12); trace.line(0, "BEAM mA", DevScreen.DIM); trace.plot(_wave, Rect2i(0, 1, 11, 3)); dials[0].value = 0.9 - 0.75 * act
func animate(dt: float) -> void:
	_t = fmod(_t + dt, 1000.0); arm.rotation.y = sin(_t * 0.8) * 0.12 * act; elbow.rotation.z = sin(_t * 1.3) * 0.05 * act + (1.0 - act) * 0.55; plat.rotation.y = fposmod(plat.rotation.y + act * 0.9 * dt, TAU)
	part.scale = Vector3.ONE * (0.25 + 0.75 * progress) if act > 0.05 else Vector3.ONE * 0.001; var f := act * (0.7 + 0.3 * sin(_t * 47.0)) if fmod(_t, 1.4) > 0.3 else 0.0
	DevGlow.put(beam, Color(0.7, 0.85, 1.0), 7.0 * f, 0.0, Color(0.02, 0.02, 0.02)); flash.light_energy = 0.55 * (1.0 if has_power() else 0.0) + 0.7 * f; flash.visible = flash.light_energy > 0.02
## Small hardware that is only worth drawing close up.
func _fine(k: MeshKit) -> void:
	k.box(Vector3(0.50, 0.035, 0.14), Vector3(0.66, 1.075, 0.44), "steel_dark", 0.006); for r in 3: for i in 9: k.box(Vector3(0.030, 0.012, 0.024), Vector3(0.485 + i * 0.044, 1.098, 0.405 + r * 0.032), "paint_white" if (i + r) % 7 else "paint_orange", 0.0)
	for i in 4: DevKit.knob(k, 0.022, Vector3(0.49 + i * 0.075, 0.95, 0.400), Vector3.ZERO, "black", i * 50.0 - 70.0)
	for i in 6: DevKit.toggle(k, Vector3(0.48 + i * 0.05, 0.84, 0.400), Vector3.ZERO, i % 3 != 1)
	DevKit.text(k, "FEED   RAPID   Z   BEAM", Vector3(0.60, 0.905, 0.400), Vector3.ZERO, 0.024, DevKit.CHALK); DevKit.grille(k, Vector2(0.46, 0.30), Vector3(0.66, 0.49, 0.400), Vector3.ZERO, 8); DevKit.handle(k, 0.30, Vector3(0.915, 1.0, 0.400), Vector3(0, 0, 90), "steel", 0.008, 0.035)
