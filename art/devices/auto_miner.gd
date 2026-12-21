extends MachineVisual
## Drill rig: lattice derrick on four jacks, a travelling head that screws an auger into the seabed, a hopper on the side.
var head: Node3D
var auger: Node3D
var ore: MeshInstance3D
var panel: DevScreen
var _t := randf() * 40.0
var _spin := 0.0

func build() -> void:
	DevKit.add(self, "auto_miner", _model); head = Node3D.new(); add_child(head); DevKit.add(head, "miner_head", _head); auger = Node3D.new(); head.add_child(auger); DevKit.add(auger, "miner_auger", _auger)
	ore = DevKit.add(self, "miner_ore", _ore); panel = screen(Vector2(0.22, 0.13), 11, 4, Vector3(-0.60, 1.10, 0.9005), Vector3(-15, 0, 0)); lamp(0.017, Vector3(-0.42, 1.085, 0.888), Vector3(-15, 0, 0)); settle()

func _model(k: MeshKit) -> void:
	# jacks at the corners, box-section deck
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * 0.90, 0, sz * 0.90)
			k.cyl(0.17, 0.045, p + Vector3(0, 0.0225, 0), "steel_dark", Vector3.ZERO, 18, 0.012); k.cyl(0.042, 0.70, p + Vector3(0, 0.38, 0), "steel", Vector3.ZERO, 14, 0.0); k.cyl(0.085, 0.52, p + Vector3(0, 0.80, 0), "paint_yellow", Vector3.ZERO, 18, 0.010); k.cyl(0.098, 0.04, p + Vector3(0, 0.56, 0), "steel_dark", Vector3.ZERO, 18, 0.005); k.cyl(0.06, 0.035, p + Vector3(0, 1.075, 0), "steel_dark", Vector3.ZERO, 6, 0.0)
			k.box(Vector3(0.16, 0.10, 0.16), p + Vector3(-sx * 0.08, 0.76, -sz * 0.08), "paint_yellow", 0.010, Vector3(0, 45, 0))
	for s in [-1.0, 1.0]:
		k.box(Vector3(1.72, 0.15, 0.11), Vector3(0, 0.76, s * 0.90), "paint_yellow", 0.014); k.box(Vector3(0.11, 0.15, 1.72), Vector3(s * 0.90, 0.76, 0), "paint_yellow", 0.014); k.box(Vector3(1.70, 0.10, 0.09), Vector3(0, 0.76, s * 0.40), "paint_yellow", 0.010); DevKit.hazard(k, Vector2(1.40, 0.055), Vector3(0, 0.76, s * 0.956), Vector3(0, 0 if s > 0.0 else 180, 0))
	for s in [-1.0, 1.0]: k.box(Vector3(0.52, 0.018, 1.62), Vector3(s * 0.585, 0.842, 0), "grate", 0.0); k.box(Vector3(0.64, 0.018, 0.42), Vector3(0, 0.842, s * 0.60), "grate", 0.0)
	k.pipe_ring(0.31, 0.25, 0.16, Vector3(0, 0.80, 0), "steel_dark", Vector3.ZERO, 28); k.ring(0.31, 0.014, Vector3(0, 0.885, 0), "paint_red", Vector3.ZERO, 28, 6)
	# derrick
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(sx * 0.40, 0.84, sz * 0.40), Vector3(sx * 0.17, 2.40, sz * 0.17)]), 0.026, "paint_yellow", 8, 0.0)
	for i in 5:
		var t0 := i / 5.0; var t1 := (i + 1) / 5.0; var r0 := lerpf(0.40, 0.17, t0); var r1 := lerpf(0.40, 0.17, t1); var y0 := lerpf(0.84, 2.40, t0); var y1 := lerpf(0.84, 2.40, t1); var f := 1.0 if i % 2 else -1.0
		for q in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * q)
			if i > 0: k.tube(PackedVector3Array([b * Vector3(-r0, y0, r0), b * Vector3(r0, y0, r0)]), 0.012, "steel_dark", 6, 0.0)
			if q != 0 or i > 1: k.tube(PackedVector3Array([b * Vector3(-r0 * f, y0, r0), b * Vector3(r1 * f, y1, r1)]), 0.011, "steel_dark", 6, 0.0)
	k.box(Vector3(0.44, 0.09, 0.44), Vector3(0, 2.43, 0), "paint_yellow", 0.012); k.cyl(0.085, 0.10, Vector3(0, 2.52, 0), "steel_dark", Vector3(90, 0, 0), 18, 0.010); k.box(Vector3(0.16, 0.10, 0.03), Vector3(0, 2.50, 0.07), "steel", 0.004); k.box(Vector3(0.16, 0.10, 0.03), Vector3(0, 2.50, -0.07), "steel", 0.004)
	for s in [-1.0, 1.0]: k.cyl(0.016, 1.50, Vector3(s * 0.125, 1.64, 0), "steel", Vector3.ZERO, 8, 0.0)
	# spoil chute into the hopper on the right
	k.box(Vector3(0.36, 0.03, 0.20), Vector3(0.38, 0.985, 0), "steel_dark", 0.004, Vector3(0, 0, -14)); for s in [-1.0, 1.0]: k.box(Vector3(0.36, 0.09, 0.014), Vector3(0.38, 1.01, s * 0.10), "steel_dark", 0.0, Vector3(0, 0, -14)); k.box(Vector3(0.46, 0.40, 0.03), Vector3(0.80, 1.06, s * 0.36), "paint_orange", 0.008)
	for x in [0.575, 1.025]: k.box(Vector3(0.03, 0.40 if x > 0.6 else 0.10, 0.72), Vector3(x, 1.06 if x > 0.6 else 0.91, 0), "paint_orange", 0.008)
	k.box(Vector3(0.46, 0.03, 0.72), Vector3(0.80, 0.87, 0), "paint_orange", 0.006); for i in 3: k.box(Vector3(0.018, 0.40, 0.03), Vector3(1.045, 1.06, -0.25 + i * 0.25), "paint_orange", 0.004)
	DevKit.text(k, "ORE", Vector3(0.80, 1.06, 0.376), Vector3.ZERO, 0.16)
	k.ring(0.022, 0.006, Vector3(0.80, 1.28, 0.36), "steel", Vector3(90, 0, 0), 12, 5)
	# pump skid and panel on the left
	k.cyl(0.11, 0.40, Vector3(-0.66, 0.98, -0.20), "paint_teal", DevKit.UP, 20, 0.014); k.cyl(0.125, 0.04, Vector3(-0.66, 0.98, 0.0), "steel", DevKit.UP, 20, 0.006); DevKit.fins(k, Vector2(0.24, 0.20), 0.26, 2, Vector3(-0.66, 0.98, -0.33), Vector3.ZERO, "paint_teal", 0.012); k.box(Vector3(0.30, 0.07, 0.46), Vector3(-0.66, 0.875, -0.18), "steel_dark", 0.006); k.cyl(0.075, 0.16, Vector3(-0.66, 0.98, 0.09), "paint_grey", DevKit.UP, 16, 0.012)
	k.tube(PackedVector3Array([Vector3(-0.66, 1.06, 0.10), Vector3(-0.66, 1.24, 0.10), Vector3(-0.42, 1.34, 0.06), Vector3(-0.30, 1.60, 0.0)]), 0.020, "rubber", 8, 0.10)
	k.box(Vector3(0.44, 0.30, 0.12), Vector3(-0.56, 1.08, 0.83), "paint_white", 0.014, Vector3(-15, 0, 0)); k.box(Vector3(0.06, 0.22, 0.06), Vector3(-0.56, 0.93, 0.86), "steel_dark", 0.004)
	var old := k.xf; k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-15), 0, 0)), Vector3(-0.60, 1.10, 0.883)); DevKit.frame(k, Vector2(0.25, 0.16), Vector3.ZERO, Vector3.ZERO, 0.016, 0.022, "black"); DevKit.plate(k, "SEABED MINER", Vector3(0.04, -0.115, 0.0035), Vector3.ZERO, 0.034); k.xf = old
	k.tube(PackedVector3Array([Vector3(-0.56, 0.90, 0.80), Vector3(-0.56, 0.68, 0.76), Vector3(-0.80, 0.60, 0.40), Vector3(-0.80, 0.52, -0.80), Vector3(-0.10, 0.40, -0.90), Vector3(0, 0.40, -0.92)]), 0.024, "rubber", 8, 0.12); k.box(Vector3(0.16, 0.34, 0.08), Vector3(0, 0.55, -0.97), "paint_white", 0.010); DevKit.ports(k, def, 0.05)
func _head(k: MeshKit) -> void:                               # origin: top of travel
	k.box(Vector3(0.32, 0.07, 0.15), Vector3(0, 2.02, 0), "steel_dark", 0.010); k.cyl(0.095, 0.24, Vector3(0, 2.16, 0), "paint_orange", Vector3.ZERO, 20, 0.012); k.cyl(0.06, 0.05, Vector3(0, 2.30, 0), "steel_dark", Vector3.ZERO, 14, 0.006); k.box(Vector3(0.19, 0.08, 0.19), Vector3(0, 1.955, 0), "paint_grey", 0.012); k.cyl(0.010, 0.10, Vector3(0, 2.36, 0), "steel", Vector3.ZERO, 6, 0.0)
	for i in 8: var a := TAU * i / 8.0; k.box(Vector3(0.010, 0.17, 0.022), Vector3(cos(a) * 0.10, 2.16, sin(a) * 0.10), "paint_orange", 0.0, Vector3(0, 90.0 - rad_to_deg(a), 0))
func _auger(k: MeshKit) -> void:
	k.cyl(0.048, 1.45, Vector3(0, 1.20, 0), "steel", Vector3.ZERO, 14, 0.0); DevKit.helix(k, 0.045, 0.20, 0.20, 0.50, 1.40, 4.5, Vector3.ZERO, "steel_dark", 0.016, 16); k.cyl(0.075, 0.07, Vector3(0, 1.88, 0), "steel_dark", Vector3.ZERO, 6, 0.0); k.cyl(0.0, 0.18, Vector3(0, 0.40, 0), "steel", Vector3.ZERO, 12, 0.0, 0.10)
	for i in 3: var a := TAU * i / 3.0; k.box(Vector3(0.10, 0.10, 0.03), Vector3(cos(a) * 0.12, 0.46, sin(a) * 0.12), "steel", 0.006, Vector3(0, -rad_to_deg(a), 20))
func _ore(k: MeshKit) -> void:                                # heap; slides up as the hopper fills
	var r := RandomNumberGenerator.new(); r.seed = 5; for i in 34: k.box(Vector3.ONE * r.randf_range(0.07, 0.14), Vector3(0.80 + r.randf_range(-0.15, 0.15), 1.10 + r.randf_range(-0.05, 0.05), r.randf_range(-0.28, 0.28)), "rust" if i % 3 else "concrete", 0.02, Vector3(r.randf() * 360.0, r.randf() * 360.0, r.randf() * 360.0))

func draw() -> void:
	var fill := num("hopper", 55.0) * 0.01; ore.visible = fill > 0.01; ore.position.y = lerpf(-0.20, 0.10, clampf(fill, 0.0, 1.0)); var s := status_text()
	panel.pair(0, "HOPPER", "%d%%" % roundi(fill * 100.0), DevScreen.BRIGHT); panel.bar(1, 0, 11, fill, DevScreen.C_RED if fill > 0.98 else DevScreen.NORMAL); panel.pair(2, "RATE", "%.0f/min" % num("rate", 6.0)); panel.line(3, s.left(11).to_upper() if s != "" else "DRILLING", DevScreen.C_RED if DevKit.state_of(device) == DevKit.RED else DevScreen.DIM)
func animate(dt: float) -> void:
	_t = fmod(_t + dt * act, 24.0); _spin = DevKit.ease_to(_spin, 5.0 * act, 1.5, dt); auger.rotation.y = fposmod(auger.rotation.y - _spin * dt, TAU); head.position.y = -0.02 - 0.46 * (0.5 - 0.5 * cos(_t / 24.0 * TAU)) if act > 0.0 or device else -0.25
