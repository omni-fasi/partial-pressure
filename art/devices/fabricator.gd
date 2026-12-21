extends MachineVisual
## Bench mill under a gantry: the head walks over the table and a part appears under it.
var bridge: Node3D
var head: Node3D
var spindle: Node3D
var part: Node3D
var spark: MeshInstance3D
var flash: OmniLight3D
var panel: DevScreen
var progress := 0.6
var _t := randf() * 50.0

func build() -> void:
	DevKit.add(self, "fabricator", _model)
	bridge = Node3D.new(); bridge.position = Vector3(-0.28, 0, 0.02); add_child(bridge); DevKit.add(bridge, "fab_bridge", _bridge)
	head = Node3D.new(); head.position = Vector3(0, 1.30, 0); bridge.add_child(head); DevKit.add(head, "fab_head", _head)
	spindle = Node3D.new(); spindle.position = Vector3(0, -0.20, 0.10); head.add_child(spindle); DevKit.add(spindle, "fab_spindle", _spindle)
	spark = DevKit.add(spindle, "fab_spark", func(k: MeshKit) -> void: k.sphere(0.014, Vector3(0, -0.105, 0), DevGlow.mat(), 8), Vector3.ZERO, Vector3.ZERO, false)
	part = Node3D.new(); part.position = Vector3(-0.28, 0.862, 0.10); add_child(part); DevKit.add(part, "fab_part", _part)
	flash = OmniLight3D.new(); flash.position = Vector3(-0.28, 1.02, 0.14); flash.omni_range = 1.8; flash.light_color = Color(0.75, 0.86, 1.0); flash.distance_fade_enabled = true; flash.distance_fade_begin = 14.0; flash.distance_fade_length = 4.0; add_child(flash)
	panel = screen(Vector2(0.28, 0.20), 14, 7, Vector3(0.66, 1.285, 0.3835)); lamp(0.016, Vector3(0.785, 1.105, 0.362)); settle()

func _model(k: MeshKit) -> void:
	DevKit.feet(k, 1.72, 0.80, 0.07, 0.045)
	# cast bed with drawers
	k.box(Vector3(1.74, 0.62, 0.74), Vector3(0, 0.38, -0.02), "paint_green", 0.02); k.box(Vector3(1.80, 0.06, 0.84), Vector3(0, 0.72, 0), "steel_dark", 0.012)
	for i in 3:
		k.box(Vector3(0.50, 0.155, 0.02), Vector3(-0.55, 0.19 + i * 0.175, 0.355), "paint_white", 0.006); DevKit.handle(k, 0.20, Vector3(-0.55, 0.20 + i * 0.175, 0.365), Vector3.ZERO, "steel", 0.007, 0.03)
	DevKit.cover(k, Vector2(0.46, 0.50), Vector3(0.02, 0.375, 0.350), Vector3.ZERO, "paint_white", 3, 4); DevKit.grille(k, Vector2(0.40, 0.42), Vector3(0.56, 0.38, 0.350), Vector3.ZERO, 9); DevKit.text(k, "STOCK", Vector3(-0.55, 0.60, 0.367), Vector3.ZERO, 0.034)
	# T-slot table
	k.box(Vector3(1.02, 0.07, 0.56), Vector3(-0.28, 0.785, 0.06), "steel", 0.006); for i in 5: k.box(Vector3(1.021, 0.012, 0.016), Vector3(-0.28, 0.8175, -0.14 + i * 0.10), "black", 0.0)
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.05, 0.10), Vector3(-0.28 + s * 0.20, 0.845, 0.10), "steel_dark", 0.006); k.cyl(0.010, 0.05, Vector3(-0.28 + s * 0.20, 0.885, 0.10), "steel", Vector3.ZERO, 6, 0.0)
	k.box(Vector3(1.06, 0.03, 0.05), Vector3(-0.28, 0.765, 0.37), "steel_dark", 0.006)
	# columns, back wall, head beam
	for x in [-0.84, 0.28]: k.box(Vector3(0.11, 0.86, 0.34), Vector3(x, 1.18, -0.16), "paint_white", 0.018)
	k.box(Vector3(1.04, 0.82, 0.03), Vector3(-0.28, 1.17, -0.33), "paint_dark", 0.004); for i in 4: k.box(Vector3(0.94, 0.010, 0.012), Vector3(-0.28, 0.90 + i * 0.10, -0.31), "steel_dark", 0.0)
	k.box(Vector3(1.26, 0.20, 0.50), Vector3(-0.28, 1.66, -0.10), "paint_white", 0.022); k.box(Vector3(1.20, 0.03, 0.012), Vector3(-0.28, 1.585, 0.152), "paint_orange", 0.0); DevKit.plate(k, "FABRICATOR", Vector3(-0.62, 1.67, 0.15), Vector3.ZERO, 0.055); DevKit.grille(k, Vector2(0.36, 0.11), Vector3(0.08, 1.67, 0.15), Vector3.ZERO, 5)
	for z in [-0.20, -0.02]: k.cyl(0.018, 1.02, Vector3(-0.28, 1.42, z), "steel", Vector3(0, 0, 90), 12, 0.0)
	k.box(Vector3(0.88, 0.022, 0.12), Vector3(-0.28, 1.552, 0.06), "glass_dark", 0.004)
	k.box(Vector3(0.22, 0.16, 0.16), Vector3(0, 1.70, -0.36), "paint_white", 0.012)
	# control post
	k.box(Vector3(0.40, 0.30, 0.30), Vector3(0.66, 0.90, 0.02), "paint_green", 0.014); k.box(Vector3(0.38, 0.60, 0.42), Vector3(0.66, 1.30, 0.15), "paint_white", 0.022); k.box(Vector3(0.34, 0.55, 0.008), Vector3(0.66, 1.30, 0.358), "paint_dark", 0.0)
	DevKit.frame(k, Vector2(0.32, 0.24), Vector3(0.66, 1.285, 0.362), Vector3.ZERO, 0.02, 0.028, "black"); DevKit.bolt_frame(k, Vector2(0.35, 0.57), 2, 3, Vector3(0.66, 1.30, 0.360), Vector3.ZERO, 0.007)
	for i in 4: k.box(Vector3(0.036, 0.028, 0.014), Vector3(0.545 + i * 0.046, 1.105, 0.367), "paint_white" if i else "paint_orange", 0.004)
	k.cyl(0.026, 0.02, Vector3(0.56, 1.495, 0.37), "paint_yellow", DevKit.UP, 16, 0.003); k.cyl(0.020, 0.034, Vector3(0.56, 1.495, 0.385), "paint_red", DevKit.UP, 14, 0.006); DevKit.text(k, "STOP", Vector3(0.64, 1.495, 0.362), Vector3.ZERO, 0.032, DevKit.CHALK); DevKit.knob(k, 0.020, Vector3(0.76, 1.495, 0.362))
	k.tube(PackedVector3Array([Vector3(0.60, 1.60, 0.10), Vector3(0.60, 1.69, 0.10), Vector3(0.40, 1.69, -0.05), Vector3(0.32, 1.69, -0.05)]), 0.018, "rubber", 8, 0.06); DevKit.hazard(k, Vector2(1.02, 0.024), Vector3(-0.28, 0.722, 0.420)); DevKit.ports(k, def, 0.05)
func _bridge(k: MeshKit) -> void:
	k.box(Vector3(0.22, 0.10, 0.28), Vector3(0, 1.42, -0.10), "steel_dark", 0.012); k.box(Vector3(0.16, 0.30, 0.06), Vector3(0, 1.36, 0.06), "paint_orange", 0.010); for s in [-1.0, 1.0]: k.cyl(0.010, 0.26, Vector3(s * 0.05, 1.36, 0.10), "steel", Vector3.ZERO, 8, 0.0)
	k.tube(PackedVector3Array([Vector3(0.06, 1.46, -0.16), Vector3(0.12, 1.54, -0.20), Vector3(0.18, 1.56, -0.26)]), 0.014, "rubber", 7, 0.05)
func _head(k: MeshKit) -> void:
	k.box(Vector3(0.14, 0.15, 0.09), Vector3(0, 0, 0.125), "paint_white", 0.012); k.cyl(0.045, 0.24, Vector3(0, -0.03, 0.10), "steel_dark", Vector3.ZERO, 16, 0.006); k.cyl(0.050, 0.05, Vector3(0, 0.09, 0.10), "paint_orange", Vector3.ZERO, 16, 0.006); DevKit.bolt_frame(k, Vector2(0.11, 0.11), 2, 2, Vector3(0, 0, 0.170), Vector3.ZERO, 0.007)
	k.tube(PackedVector3Array([Vector3(0.05, -0.05, 0.16), Vector3(0.06, -0.16, 0.17), Vector3(0.025, -0.25, 0.12)]), 0.006, "copper", 6, 0.03)
func _spindle(k: MeshKit) -> void:
	k.cyl(0.030, 0.05, Vector3(0, 0.02, 0), "steel", Vector3.ZERO, 8, 0.004); k.cyl(0.016, 0.05, Vector3(0, -0.03, 0), "brass", Vector3.ZERO, 8, 0.0); k.cyl(0.007, 0.06, Vector3(0, -0.075, 0), "steel", Vector3.ZERO, 6, 0.0)
	k.box(Vector3(0.012, 0.014, 0.066), Vector3(0, 0.02, 0), "steel_dark", 0.0)
func _part(k: MeshKit) -> void:                              # a flanged gear blank, seen from bottom to top as it is made
	k.box(Vector3(0.30, 0.03, 0.22), Vector3(0, 0.0, 0), "steel", 0.004); k.cyl(0.085, 0.05, Vector3(0, 0.04, 0), "steel", Vector3.ZERO, 24, 0.005); k.cyl(0.045, 0.06, Vector3(0, 0.09, 0), "steel", Vector3.ZERO, 18, 0.005); k.cyl(0.022, 0.004, Vector3(0, 0.121, 0), "black", Vector3.ZERO, 12, 0.0)
	for i in 16: var a := TAU * i / 16.0; k.box(Vector3(0.016, 0.044, 0.016), Vector3(cos(a) * 0.09, 0.04, sin(a) * 0.09), "steel", 0.0, Vector3(0, -rad_to_deg(a), 0))

func draw() -> void:
	progress = num("progress", 60.0) * 0.01; var s := status_text(); var on := working()
	panel.line(0, " FABRICATOR ", DevScreen.INVERSE, 0); panel.line(1, str(val("making", "Electronics")).left(14).to_upper() if on else "", DevScreen.BRIGHT); panel.bar(2, 0, 14, progress if on else 0.0); panel.pair(3, "DONE", "%d%%" % roundi(progress * 100.0) if on else "-"); panel.pair(4, "QUEUE", "%d" % int(num("queued", 2)))
	panel.pair(5, "LEFT", Fmt.time(num("time_left", 74.0)) if on else "-"); panel.line(6, s.left(14).to_upper() if s != "" else ("RUNNING" if on else "READY"), DevScreen.C_RED if DevKit.state_of(device) == DevKit.RED else DevScreen.DIM)
func animate(dt: float) -> void:
	_t = fmod(_t + dt * act, 1000.0); var x := sin(_t * 0.9) * 0.10 + sin(_t * 0.37) * 0.05; bridge.position.x = -0.28 + x * act; bridge.position.z = 0.02 + sin(_t * 1.7) * 0.05 * act
	var top := lerpf(0.02, 0.13, progress); head.position.y = lerpf(1.36, 0.862 + top + 0.305, act); spindle.rotation.y = fposmod(spindle.rotation.y + act * 38.0 * dt, TAU)
	part.scale = Vector3(1, clampf(0.12 + 0.88 * progress, 0.12, 1.0), 1) if act > 0.05 else Vector3(1, 0.12, 1)
	var f := act * (0.55 + 0.45 * sin(_t * 61.0) * sin(_t * 43.0)); DevGlow.put(spark, Color(0.75, 0.88, 1.0), 6.0 * f, 0.0, Color(0.1, 0.1, 0.1)); flash.light_energy = 0.9 * f; flash.visible = act > 0.05
