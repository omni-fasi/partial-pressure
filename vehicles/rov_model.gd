extends RefCounted
## The little yellow vehicle: a foam block over a black tube frame, two thrusters aft and one through the middle, a camera behind a
## dome, two lamps, a claw and a wire basket. Shown in the cradle of its dock and out in the water. Nose is -Z, about 0.65 m long.
const B := preload("res://art/devices/lib_b.gd")
const LENS_LAYER := 1 << 14               ## glowing parts beside its own camera, which leaves them out

static func create() -> Node3D:
	var n := Node3D.new(); n.name = "RovModel"; B.parts(n, "rov", _make)
	for x: float in [-0.19, 0.19]: B.part(n, "rov_prop", _prop, Vector3(x, -0.02, 0.30), Vector3.ZERO, false).name = "prop%d" % int(x > 0.0)
	B.part(n, "rov_prop", _prop, Vector3(0, 0.17, 0.05), Vector3(-90, 0, 0), false).name = "prop2"
	for s: float in [-1.0, 1.0]: B.part(n, "rov_jaw%d" % int(s), _jaw.bind(s), Vector3(0.024 * s, -0.165, -0.46), Vector3.ZERO, false).name = "jaw%d" % int(s > 0.0)
	var glow := B.own_glow(Color(1.0, 0.92, 0.75)); glow.emission_energy_multiplier = 5.0
	var g := B.part(n, "rov_lenses", func(k: MeshKit) -> void: for x: float in [-0.2, 0.2]: k.cyl(0.036, 0.006, Vector3(x, 0.02, -0.327), "black", Vector3(90, 0, 0), 18, 0.0), Vector3.ZERO, Vector3.ZERO, false)
	g.material_override = glow; g.name = "lenses"
	var st := B.own_glow(Color(1.0, 0.62, 0.15)); var b := B.part(n, "rov_strobe", func(k: MeshKit) -> void: k.capsule(0.018, 0.06, Vector3.ZERO, "black", Vector3.ZERO, 12), Vector3(0.10, 0.235, 0.17), Vector3.ZERO, false)
	b.material_override = st; b.name = "strobe"
	g.layers = LENS_LAYER; b.layers = LENS_LAYER
	return n

static func animate(n: Node3D, drive: float, grip: float, dt: float) -> void:
	for i in 3:
		var p := n.get_node("prop%d" % i) as Node3D; p.rotate_object_local(Vector3.BACK, dt * (1.5 + 38.0 * drive))
	for i in 2:
		var j := n.get_node("jaw%d" % i) as Node3D; j.rotation.y = lerpf(j.rotation.y, (0.42 if i == 1 else -0.42) * (1.0 - grip) * -1.0, 1.0 - exp(-10.0 * dt))
static func lights(n: Node3D, on: bool) -> void: ((n.get_node("lenses") as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 5.0 if on else 0.0
static func strobe(n: Node3D, on: bool) -> void: ((n.get_node("strobe") as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 9.0 if on else 0.05

static func _prop(k: MeshKit) -> void:
	B.blades_on(k, 3, 0.012, 0.052, 0.028, 0.034, 40.0, 20.0, 0.16, "brass"); k.cyl(0.014, 0.03, Vector3.ZERO, "brass", Vector3(90, 0, 0), 12, 0.004)
static func _jaw(k: MeshKit, s: float) -> void:
	k.tube(PackedVector3Array([Vector3(0, 0, 0.0), Vector3(0.035 * s, 0, -0.05), Vector3(0.028 * s, 0, -0.10), Vector3(0.002 * s, 0, -0.13)]), 0.009, "steel", 8, 0.02)
	k.box(Vector3(0.008, 0.03, 0.03), Vector3(0.006 * s, 0, -0.118), "rubber", 0.002, Vector3(0, -30 * s, 0))

static func _make(k: MeshKit, d: MeshKit) -> void:
	# foam: a rounded block with a well for the vertical thruster
	for x: float in [-1.0, 1.0]: k.box(Vector3(0.17, 0.13, 0.56), Vector3(0.145 * x, 0.15, 0.01), "paint_yellow", 0.035)
	k.box(Vector3(0.18, 0.13, 0.19), Vector3(0, 0.15, -0.175), "paint_yellow", 0.03); k.box(Vector3(0.18, 0.13, 0.13), Vector3(0, 0.15, 0.225), "paint_yellow", 0.03)
	k.pipe_ring(0.075, 0.062, 0.135, Vector3(0, 0.15, 0.05), "black", Vector3.ZERO, 26)
	k.box(Vector3(0.468, 0.03, 0.03), Vector3(0, 0.14, -0.262), "paint_dark", 0.008)
	for x: float in [-1.0, 1.0]: d.box(Vector3(0.003, 0.05, 0.36), Vector3(0.2312 * x, 0.15, 0.0), "paint_dark", 0.001); B.text(d, "ROV 1", Vector3(0.233 * x, 0.152, 0.02), 0.034, Vector3(0, 90.0 * x, 0), DevKit.CHALK)
	DevKit.handle(k, 0.16, Vector3(0, 0.215, 0.20), Vector3(-90, 0, 0), "steel", 0.008, 0.045)
	# frame: two skids and four posts
	for x: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(0.2 * x, 0.09, -0.24), Vector3(0.21 * x, -0.2, -0.27), Vector3(0.21 * x, -0.2, 0.27), Vector3(0.2 * x, 0.09, 0.24)]), 0.013, "paint_dark", 10, 0.06)
		k.tube(PackedVector3Array([Vector3(0.21 * x, -0.2, -0.27), Vector3(0.21 * x, -0.2, 0.27)]), 0.017, "rubber", 10, 0.0)
	for z: float in [-0.16, 0.20]: k.tube(PackedVector3Array([Vector3(-0.21, -0.19, z), Vector3(0.21, -0.19, z)]), 0.010, "paint_dark", 8, 0.0)
	# electronics bottle and camera bottle
	k.capsule(0.068, 0.42, Vector3(0, -0.02, 0.03), "paint_white", Vector3(90, 0, 0), 24); k.cyl(0.073, 0.02, Vector3(0, -0.02, -0.12), "steel_dark", Vector3(90, 0, 0), 24, 0.004)
	k.cyl(0.074, 0.05, Vector3(0, -0.02, -0.215), "steel_dark", Vector3(90, 0, 0), 26, 0.006); k.ring(0.062, 0.012, Vector3(0, -0.02, -0.245), "brass", Vector3(90, 0, 0), 28, 8)
	k.capsule(0.055, 0.11, Vector3(0, -0.02, -0.245), "glass_dark", Vector3(90, 0, 0), 22); k.cyl(0.022, 0.05, Vector3(0, -0.02, -0.255), "black", Vector3(90, 0, 0), 16, 0.004)
	DevKit.bolt_circle(d, 0.068, 8, Vector3(0, -0.02, -0.242), Vector3(0, 180, 0), 0.005, "steel")
	# lamps on a bar
	k.tube(PackedVector3Array([Vector3(-0.2, 0.055, -0.27), Vector3(0.2, 0.055, -0.27)]), 0.009, "steel", 8, 0.0)
	for x: float in [-0.2, 0.2]:
		k.lathe(PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.024, -0.046), Vector2(0.036, -0.015), Vector2(0.043, 0.022), Vector2(0.043, 0.032), Vector2(0.036, 0.032), Vector2(0.034, 0.02)]), Vector3(x, 0.02, -0.298), "steel_dark", Vector3(-90, 0, 0), 20)
	# thrusters aft in shrouds
	for x: float in [-0.19, 0.19]:
		k.pipe_ring(0.066, 0.057, 0.07, Vector3(x, -0.02, 0.30), "paint_dark", Vector3(90, 0, 0), 26); k.capsule(0.026, 0.13, Vector3(x, -0.02, 0.225), "steel_dark", Vector3(90, 0, 0), 14)
		for a in 3: k.box(Vector3(0.006, 0.06, 0.02), Vector3(x, -0.02, 0.272) + Basis(Vector3.BACK, TAU * a / 3.0) * Vector3(0, 0.03, 0), "paint_dark", 0.0, Vector3(0, 0, 120.0 * a))
		k.tube(PackedVector3Array([Vector3(x, 0.0, 0.22), Vector3(x * 0.95, 0.09, 0.2)]), 0.010, "paint_dark", 8, 0.0)
	# claw arm and wire basket under the nose
	k.tube(PackedVector3Array([Vector3(0.09, -0.12, -0.06), Vector3(0.05, -0.15, -0.2), Vector3(0, -0.165, -0.42)]), 0.014, "steel", 10, 0.05); k.cyl(0.02, 0.05, Vector3(0, -0.165, -0.435), "paint_orange", Vector3(90, 0, 0), 14, 0.004)
	for z in 5: d.tube(PackedVector3Array([Vector3(-0.16, -0.10, -0.12 + z * 0.06), Vector3(-0.16, -0.185, -0.12 + z * 0.06), Vector3(0.16, -0.185, -0.12 + z * 0.06), Vector3(0.16, -0.10, -0.12 + z * 0.06)]), 0.0035, "steel", 5, 0.01)
	for y: float in [-0.10, -0.145]: for x: float in [-0.16, 0.16]: d.tube(PackedVector3Array([Vector3(x, y, -0.13), Vector3(x, y, 0.13)]), 0.0035, "steel", 5, 0.0)
	for y: float in [-0.10, -0.145]: for z: float in [-0.13, 0.13]: d.tube(PackedVector3Array([Vector3(-0.16, y, z), Vector3(0.16, y, z)]), 0.0035, "steel", 5, 0.0)
	# tether tail: strain relief
	k.cyl(0.018, 0.06, Vector3(0, 0.08, 0.31), "rubber", Vector3(90, 0, 0), 14, 0.004, 0.010); k.cyl(0.024, 0.02, Vector3(0, 0.08, 0.285), "brass", Vector3(90, 0, 0), 14, 0.003)
	k.cyl(0.012, 0.03, Vector3(0.10, 0.215, 0.17), "steel_dark", Vector3.ZERO, 12, 0.0)
