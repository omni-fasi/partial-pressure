extends MachineVisual
## Three broad blades on a braced monopile. Seen from far away as a slow, very large hand.
const HUB := Vector3(0, 3.82, 0.42)
var rotor: Node3D
var speed := 0.0
var wheel: MeshInstance3D
var _wheel := ""
const Small := preload("res://art/devices/turbine_small.gd")
var beacon: DevLamp
var _t := randf() * 3.0

func build() -> void:
	DevKit.add(self, "turbine_large", _model); rotor = Node3D.new(); rotor.position = HUB + Vector3(0, 0, 0.18); add_child(rotor); wheel = DevKit.add(rotor, "turbine_large_rotor", _rotor)
	beacon = DevLamp.make(self, 0.045, Vector3(0, 4.27, -0.42), Vector3(-90, 0, 0), DevKit.AMBER)
	lamp(0.022, Vector3(0.12, 1.36, 0.305)); dial(0.07, Vector3(-0.08, 1.33, 0.305), Vector3.ZERO, "kW", 0.8).times(2); settle(); rotor.rotation.z = randf() * TAU

func _model(k: MeshKit) -> void:
	# foundation: a ring frame on four piles
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.16, 0.18, 1.70), Vector3(sx * 0.92, 0.17, 0), "paint_dark", 0.02)
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * 0.92, 0, sz * 0.72)
			k.cyl(0.15, 0.40, p + Vector3(0, 0.20, 0), "steel_dark", Vector3.ZERO, 18, 0.012); k.cyl(0.115, 0.62, p + Vector3(0, 0.31, 0), "steel", Vector3.ZERO, 16, 0.012); k.cyl(0.20, 0.05, p + Vector3(0, 0.025, 0), "concrete", Vector3.ZERO, 18, 0.01)
			k.tube(PackedVector3Array([p + Vector3(-sx * 0.05, 0.28, 0), Vector3(sx * 0.14, 1.75, sz * 0.10)]), 0.055, "paint_yellow", 12, 0.0)
	for sz in [-1.0, 1.0]: k.box(Vector3(1.70, 0.16, 0.14), Vector3(0, 0.17, sz * 0.72), "paint_dark", 0.02)
	k.box(Vector3(1.70, 0.10, 0.30), Vector3(0, 0.15, 0), "paint_dark", 0.015)
	# monopile, flanges, ladder
	k.lathe(PackedVector2Array([Vector2(0.30, 0.10), Vector2(0.30, 0.16), Vector2(0.235, 0.19), Vector2(0.225, 1.85), Vector2(0.27, 1.86), Vector2(0.27, 1.94), Vector2(0.205, 1.95), Vector2(0.18, 3.36), Vector2(0.25, 3.40), Vector2(0.25, 3.50), Vector2(0, 3.50)]), Vector3.ZERO, "paint_yellow", Vector3.ZERO, 28)
	k.lathe(PackedVector2Array([Vector2(0.215, 2.30), Vector2(0.213, 2.62)]), Vector3.ZERO, "black", Vector3.ZERO, 28); k.lathe(PackedVector2Array([Vector2(0.205, 2.86), Vector2(0.200, 3.18)]), Vector3.ZERO, "black", Vector3.ZERO, 28)
	for i in 12: var a := TAU * i / 12.0; k.cyl(0.016, 0.13, Vector3(cos(a) * 0.248, 1.90, sin(a) * 0.248), "steel", Vector3.ZERO, 6, 0.0)
	for s in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(s * 0.13, 0.35, -0.38), Vector3(s * 0.13, 3.38, -0.34)]), 0.014, "steel", 7, 0.0)
	for i in 11: k.cyl(0.010, 0.26, Vector3(0, 0.55 + i * 0.27, -0.377 + i * 0.0036), "steel", Vector3(0, 0, 90), 6, 0.0)
	# nacelle on a yaw bearing
	k.cyl(0.235, 0.09, Vector3(0, 3.53, 0), "steel", Vector3.ZERO, 24, 0.012)
	k.lathe(PackedVector2Array([Vector2(0, -1.28), Vector2(0.08, -1.27), Vector2(0.18, -1.18), Vector2(0.27, -0.95), Vector2(0.315, -0.60), Vector2(0.315, 0.02), Vector2(0.285, 0.07), Vector2(0, 0.07)]), HUB, "paint_white", DevKit.UP, 32, true)
	for z in [-0.72, -0.02]: k.ring(0.318, 0.014, HUB + Vector3(0, 0, z), "steel", DevKit.UP, 32, 6)
	k.lathe(PackedVector2Array([Vector2(0.3175, -0.60), Vector2(0.3175, -0.46)]), HUB, "paint_orange", DevKit.UP, 32)
	k.box(Vector3(0.34, 0.16, 0.62), Vector3(0, 3.62, 0.02), "paint_white", 0.03)
	for s in [-1.0, 1.0]:
		DevKit.grille(k, Vector2(0.34, 0.15), HUB + Vector3(s * 0.312, 0.02, -0.24), Vector3(0, s * 90, 0), 5); DevKit.text(k, "TIDAL 7", HUB + Vector3(s * 0.318, -0.13, -0.24), Vector3(s * 24, s * 90, 0), 0.12)
	_fin(k)
	k.cyl(0.05, 0.10, HUB + Vector3(0, 0.36, -0.84), "steel_dark", Vector3.ZERO, 12, 0.006); DevKit.eye(k, HUB + Vector3(0, 0.30, -0.10), Vector3(-90, 0, 0), 0.05)
	# switchgear box on the mast, cable down to the gland
	k.box(Vector3(0.42, 0.56, 0.16), Vector3(0, 1.24, 0.22), "paint_white", 0.02); DevKit.bolt_frame(k, Vector2(0.37, 0.51), 3, 4, Vector3(0, 1.24, 0.30), Vector3.ZERO, 0.009)
	DevKit.plate(k, "TIDAL TURBINE\n7000 W", Vector3(0, 1.17, 0.30), Vector3.ZERO, 0.042); DevKit.hazard(k, Vector2(0.33, 0.035), Vector3(0, 1.055, 0.30)); DevKit.text(k, "KEEP CLEAR", Vector3(0, 1.445, 0.30), Vector3.ZERO, 0.045)
	k.tube(PackedVector3Array([Vector3(0.20, 1.52, 0.18), Vector3(0.20, 1.62, 0.18), Vector3(0.235, 2.0, 0.06), Vector3(0.20, 3.45, 0.06)]), 0.018, "rubber", 8, 0.08)
	k.tube(PackedVector3Array([Vector3(-0.12, 0.98, 0.24), Vector3(-0.12, 0.62, 0.26), Vector3(-0.27, 0.42, 0.10), Vector3(-0.27, 0.30, -0.30), Vector3(0, 0.30, -0.45), Vector3(0, 0.30, -0.84)]), 0.028, "rubber", 8, 0.12)
	k.box(Vector3(0.16, 0.13, 0.10), Vector3(0, 0.30, -0.77), "paint_white", 0.012); DevKit.ports(k, def, 0.05)
func _fin(k: MeshKit) -> void:                               # tail fin that keeps the nacelle into the stream
	var sec := []
	for i in 4:
		var t := i / 3.0; var row := PackedVector3Array(); var y := lerpf(0.10, 0.46, t); var z0 := lerpf(-0.66, -0.98, t); var c := lerpf(0.54, 0.26, t)
		for q in [[0.0, 0.0], [0.25, 0.5], [0.7, 0.3], [1.0, 0.0], [0.7, -0.3], [0.25, -0.5]]: row.append(HUB + Vector3(q[1] * 0.05, y, z0 - q[0] * c))
		sec.append(row)
	DevKit.loft(k, sec, "paint_orange")
func _rotor(k: MeshKit) -> void:
	for i in 3:
		var old := k.xf; k.xf = Transform3D(Basis(Vector3.BACK, TAU * i / 3.0), Vector3.ZERO)
		k.cyl(0.095, 0.20, Vector3(0, 0.26, 0), "steel_dark", Vector3.ZERO, 16, 0.008); k.cyl(0.13, 0.03, Vector3(0, 0.35, 0), "steel", Vector3.ZERO, 16, 0.006)
		DevKit.blade(k, 0.34, 0.62, 0.26, 0.56, 50.0, 40.0, "paint_white", 3, 0.24, 1.0); DevKit.blade(k, 0.62, 1.55, 0.56, 0.46, 40.0, 18.0, "paint_white", 6, 0.16, 1.0); DevKit.blade(k, 1.55, 1.72, 0.46, 0.43, 18.0, 17.0, "paint_orange", 1, 0.112, 1.0); DevKit.blade(k, 1.72, 2.10, 0.43, 0.30, 17.0, 14.0, "paint_white", 4, 0.112, 0.55); k.xf = old
	k.lathe(PackedVector2Array([Vector2(0.245, -0.13), Vector2(0.25, 0.10), Vector2(0.225, 0.22), Vector2(0.15, 0.34), Vector2(0.06, 0.40), Vector2(0, 0.41)]), Vector3.ZERO, "paint_orange", DevKit.UP, 28, true)
	DevKit.bolt_circle(k, 0.252, 3, Vector3(0, 0, 0.0), Vector3.ZERO, 0.02)

func draw() -> void: dials[0].value = num("output", 4300.0) / 10000.0
func animate(dt: float) -> void:
	_t = fmod(_t + dt, 3.0); beacon.set_state(DevKit.AMBER if device == null or (_t < 0.25 and device.hp > 0.0) else DevKit.OFF)
	if device == null: return
	_wheel = Small.screw(device, wheel, _wheel)
	var c := Ocean.current(device.world_pos(), Sim.time); var way := -1.0 if c.x + c.z < 0.0 else 1.0
	speed = DevKit.ease_to(speed, way * 2.8 * float(device.state.spin), 1.5, dt); rotor.rotation.z = fposmod(rotor.rotation.z - speed * dt, TAU)
