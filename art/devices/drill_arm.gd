extends DeviceVisual
## Stub boom on a turntable: two rams, drill motor, stepped rock bit with carbide teeth.
const B := preload("res://art/devices/lib_b.gd")
var _bit: B.Rotor
var _lamp: DevLamp

func build() -> void:
	B.parts(self, "drill_arm", _make)
	_bit = B.rotor(self, "drill_arm_bit", _make_bit, Vector3(0, -0.06, 1.28), Vector3.ZERO, true); _lamp = B.lamp(self, Vector3(0.0, 0.245, 0.4), 0.02, Vector3(-90, 0, 0))

func refresh(dt: float) -> void: _bit.spin(-16.0 * B.effort(device), dt, 0.8); B.follow(_lamp, device, dt)

func _make_bit(k: MeshKit) -> void:
	var z_ := Vector3(90, 0, 0)
	k.lathe(PackedVector2Array([Vector2(0.12, -0.06), Vector2(0.2, -0.04), Vector2(0.26, 0.0), Vector2(0.26, 0.06), Vector2(0.21, 0.1), Vector2(0.19, 0.2), Vector2(0.15, 0.24), Vector2(0.12, 0.34), Vector2(0.075, 0.38), Vector2(0.045, 0.46), Vector2(0.0, 0.52)]), Vector3.ZERO, "steel_dark", z_, 24)
	for ring in [[0.262, 0.05, 12, 0.036], [0.2, 0.17, 10, 0.032], [0.135, 0.31, 8, 0.028], [0.06, 0.43, 5, 0.022]]:
		for i in int(ring[2]):                            # teeth lean into the cut
			var a: float = TAU * i / ring[2] + ring[1] * 3.0; var r: float = ring[0]; var s: float = ring[3]
			var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, a), Vector3(0, 0, ring[1])); k.lathe(PackedVector2Array([Vector2(s * 0.5, -s * 0.4), Vector2(s * 0.5, s * 0.6), Vector2(0.0, s * 1.7)]), Vector3(r, 0, 0), "brass", Vector3(38, 0, -52), 6); k.xf = o
	for i in 3:                                            # spiral ribs clear the cuttings
		var p := PackedVector3Array()
		for j in 13: var u := j / 12.0; var a := TAU * i / 3.0 + u * 2.6; var r := lerpf(0.262, 0.06, u); p.append(Vector3(cos(a) * r, sin(a) * r, 0.05 + 0.4 * u))
		k.tube(p, 0.016, "steel", 6, 0.0)

func _make(k: MeshKit, d: MeshKit) -> void:
	var z_ := Vector3(90, 0, 0)
	k.cyl(0.38, 0.05, Vector3(0, 0, 0.025), "steel_dark", z_, 32, 0.008); B.bolt_ring(d, B.along(Vector3(0, 0, 0.05), Vector3.BACK), 0.335, 14, 0.018); k.cyl(0.27, 0.07, Vector3(0, 0, 0.085), "paint_orange", z_, 32, 0.012); k.ring(0.275, 0.014, Vector3(0, 0, 0.06), "steel", z_, 32, 6)
	# clevis and boom
	for s in [-1.0, 1.0]: B.prism(k, PackedVector2Array([Vector2(0.1, -0.2), Vector2(0.1, 0.2), Vector2(0.3, 0.13), Vector2(0.38, 0.05), Vector2(0.38, -0.07), Vector2(0.3, -0.15)]), 0.05, Vector3(0.15 * s, 0, 0), "paint_orange", Vector3(0, -90, 0), 0.008); k.cyl(0.07, 0.03, Vector3(0.19 * s, 0, 0.3), "steel", Vector3(0, 0, 90), 20, 0.005)
	k.cyl(0.035, 0.42, Vector3(0, 0, 0.3), "steel", Vector3(0, 0, 90), 16, 0.004)
	B.prism(k, PackedVector2Array([Vector2(0.2, -0.1), Vector2(0.2, 0.12), Vector2(0.45, 0.16), Vector2(0.86, 0.07), Vector2(0.9, 0.02), Vector2(0.9, -0.16), Vector2(0.8, -0.17)]), 0.2, Vector3.ZERO, "paint_white", Vector3(0, -90, 0), 0.02)
	for s in [-1.0, 1.0]: DevKit.cover(k, Vector2(0.3, 0.12), Vector3(0.1 * s, 0.01, 0.6), Vector3(0, 90.0 * s, 0), "paint_white", 4, 2); B.plate(d, "DRILL", Vector3(0.12 * s, 0.01, 0.6), 0.03, Vector3(0, 90.0 * s, 0))
	k.box(Vector3(0.1, 0.014, 0.1), Vector3(0, 0.234, 0.4), "paint_dark", 0.003); k.box(Vector3(0.06, 0.1, 0.06), Vector3(0, 0.19, 0.4), "paint_dark", 0.004)
	# rams
	for s in [-1.0, 1.0]: k.cyl(0.036, 0.4, Vector3(0.235 * s, -0.17, 0.4), "paint_teal", Vector3(82, 0, 0), 14, 0.005); k.cyl(0.018, 0.34, Vector3(0.235 * s, -0.125, 0.72), "steel", Vector3(82, 0, 0), 12, 0.0); k.cyl(0.028, 0.08, Vector3(0.215 * s, -0.105, 0.88), "steel_dark", Vector3(0, 0, 90), 12, 0.004); k.box(Vector3(0.08, 0.08, 0.1), Vector3(0.235 * s, -0.19, 0.18), "steel_dark", 0.008)
	# drill motor and chuck
	var c := Vector3(0, -0.06, 0)
	k.lathe(PackedVector2Array([Vector2(0.0, 0.82), Vector2(0.12, 0.83), Vector2(0.17, 0.87), Vector2(0.17, 1.08), Vector2(0.185, 1.085), Vector2(0.185, 1.12), Vector2(0.14, 1.13), Vector2(0.13, 1.2), Vector2(0.1, 1.24)]), c, "paint_orange", z_, 28); B.bolt_ring(d, B.along(c + Vector3(0, 0, 1.12), Vector3.BACK), 0.165, 10, 0.011)
	for i in 14: var a := TAU * i / 14.0; k.box(Vector3(0.03, 0.012, 0.18), c + Vector3(cos(a) * 0.175, sin(a) * 0.175, 0.975), "paint_orange", 0.0, Vector3(0, 0, rad_to_deg(a)))
	k.pipe_ring(0.31, 0.295, 0.1, c + Vector3(0, 0, 1.2), "hazard", z_, 32); for i in 3: var a := TAU * (i + 0.25) / 3.0; k.box(Vector3(0.14, 0.03, 0.05), c + Vector3(cos(a) * 0.235, sin(a) * 0.235, 1.14), "steel_dark", 0.004, Vector3(0, 0, rad_to_deg(a)))
	for s in [-1.0, 1.0]: B.hose(k, PackedVector3Array([Vector3(0.08 * s, 0.17, 0.3), Vector3(0.08 * s, 0.27, 0.45), Vector3(0.09 * s, 0.24, 0.75), Vector3(0.09 * s, 0.1, 0.93)]), 0.016, "rubber", 0.12)
	B.hose(k, PackedVector3Array([Vector3(0, -0.3, 0.08), Vector3(0, -0.28, 0.2), Vector3(0, -0.2, 0.3), Vector3(0, -0.12, 0.36)]), 0.016); B.ports(k, def, {"power": 0.0})
