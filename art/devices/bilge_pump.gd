extends DeviceVisual
## Squat volute pump: strainer basket at the floor, motor standing on top, thick discharge hose.
const B := preload("res://art/devices/lib_b.gd")
var _lamp: DevLamp
var _shaft: B.Rotor
var _bar: DevDial

func build() -> void:
	B.parts(self, "bilge_pump", _make)
	_shaft = B.rotor(self, "bilge_coupling", func(k: MeshKit) -> void:
		k.cyl(0.05, 0.05, Vector3.ZERO, "steel", Vector3(90, 0, 0), 12, 0.006)
		for i in 4: k.cyl(0.009, 0.056, Vector3(cos(TAU * i / 4), sin(TAU * i / 4), 0) * 0.038, "paint_orange", Vector3(90, 0, 0), 6, 0.0), Vector3(-0.06, 0.352, 0.04), Vector3(-90, 0, 0))
	_lamp = B.lamp(self, Vector3(0.235, 0.505, 0.241), 0.015); _bar = B.dial(self, Vector3(0.235, 0.415, 0.241), 0.045, "head", 0.85)

func refresh(dt: float) -> void:
	var e := B.effort(device); _shaft.spin(40.0 * e, dt); B.follow(_lamp, device, dt); B.aim(_bar, 0.6 * e, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	var c := Vector3(-0.06, 0, 0.04)
	k.box(Vector3(0.68, 0.03, 0.62), Vector3(0, 0.015, 0.02), "paint_dark", 0.008); k.box(Vector3(0.5, 0.018, 0.008), Vector3(0, 0.015, 0.333), "hazard", 0.0)
	# strainer: slotted ring
	k.cyl(0.24, 0.02, c + Vector3(0, 0.04, 0), "steel", Vector3.ZERO, 28, 0.004).cyl(0.2, 0.09, c + Vector3(0, 0.085, 0), "black", Vector3.ZERO, 24, 0.0)
	for i in 24: var a := TAU * i / 24.0; k.box(Vector3(0.02, 0.09, 0.012), c + Vector3(cos(a) * 0.225, 0.09, sin(a) * 0.225), "steel", 0.0, Vector3(0, -rad_to_deg(a), 0))
	# volute: spiral drum with tangential outlet
	k.lathe(PackedVector2Array([Vector2(0.245, 0.135), Vector2(0.27, 0.15), Vector2(0.285, 0.2), Vector2(0.27, 0.255), Vector2(0.2, 0.28), Vector2(0.13, 0.29), Vector2(0.13, 0.32), Vector2(0.0, 0.32)]), c, "paint_teal", Vector3.ZERO, 32, true)
	k.tube(PackedVector3Array([c + Vector3(0.21, 0.2, 0.12), c + Vector3(0.21, 0.2, -0.16), c + Vector3(0.21, 0.32, -0.26), c + Vector3(0.21, 0.4, -0.26)]), 0.062, "paint_teal", 14, 0.12)
	k.cyl(0.095, 0.022, c + Vector3(0.21, 0.4, -0.26), "paint_teal", Vector3.ZERO, 20, 0.004).cyl(0.095, 0.022, c + Vector3(0.21, 0.424, -0.26), "steel", Vector3.ZERO, 20, 0.004); B.bolt_ring(d, Transform3D(Basis.IDENTITY, c + Vector3(0.21, 0.435, -0.26)), 0.078, 6, 0.01)
	k.tube(PackedVector3Array([c + Vector3(0.21, 0.43, -0.26), c + Vector3(0.21, 0.63, -0.26), c + Vector3(-0.2, 0.63, -0.28), c + Vector3(-0.2, 0.4, -0.3)]), 0.055, "rubber", 14, 0.14)
	for y in [0.47, 0.5]: k.pipe_ring(0.062, 0.054, 0.014, c + Vector3(0.21, y, -0.26), "steel", Vector3.ZERO, 16)
	B.bolt_ring(d, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.282, 0)), 0.2, 10, 0.012)
	# lantern and motor
	for i in 4: var a := TAU * (i + 0.5) / 4.0; k.box(Vector3(0.03, 0.09, 0.03), c + Vector3(cos(a) * 0.1, 0.355, sin(a) * 0.1), "paint_teal", 0.004)
	B.motor(k, d, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.4, 0)), 0.125, 0.27, "paint_orange", 18)
	DevKit.eye(k, c + Vector3(0, 0.665, 0), Vector3(-90, 0, 0), 0.02)
	# instrument post
	k.box(Vector3(0.035, 0.36, 0.035), Vector3(0.235, 0.21, 0.21), "paint_dark", 0.004); k.box(Vector3(0.13, 0.2, 0.06), Vector3(0.235, 0.455, 0.21), "paint_dark", 0.008)
	B.plate(d, "BILGE", Vector3(0.235, 0.05, 0.262), 0.018, Vector3(-60, 0, 0))
	k.tube(PackedVector3Array([Vector3(0.0, 0.6, -0.3), Vector3(0.0, 0.6, -0.24), Vector3(0.235, 0.58, -0.05), Vector3(0.235, 0.5, 0.18)]), 0.013, "rubber", 8, 0.08)
	B.ports(k, def, {"power": 0.02})
