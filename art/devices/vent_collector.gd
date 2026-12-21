extends DeviceVisual
## A riveted hood on legs over the vent, gas cooler on top, blower and trap on the side.
const B := preload("res://art/devices/lib_b.gd")
var _lamp: DevLamp
var _bar: DevDial
var _glass: B.Glass
var _fan: B.Rotor

func build() -> void:
	B.parts(self, "vent_collector", _make)
	_lamp = B.lamp(self, Vector3(-0.09, 0.93, 0.925), 0.02); _bar = B.dial(self, Vector3(0.05, 0.9, 0.925), 0.07, "bar")
	_glass = B.glass(self, Vector3(0.62, 1.34, 0.42), 0.045, 0.34, Color(0.5, 0.62, 0.42), {"cell": 0.02})
	_fan = B.fan(self, Vector3(0.0, 1.86, 0.206), 0.13, Vector3.ZERO, 6)

func refresh(dt: float) -> void:
	var e := B.effort(device); B.follow(_lamp, device, dt); _glass.put(0.45, e, dt); _fan.spin(24.0 * e, dt)
	if device: B.aim(_bar, B.press(device.net_named("gas"), 20000.0), dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	# hood: plates between ribs, rolled lip
	var hood := PackedVector2Array([Vector2(0.9, 0.62), Vector2(0.92, 0.66), Vector2(0.9, 0.72), Vector2(0.72, 0.98), Vector2(0.42, 1.28), Vector2(0.24, 1.44), Vector2(0.21, 1.56)])
	k.lathe(hood, Vector3.ZERO, "paint_white", Vector3.ZERO, 12)
	k.lathe(PackedVector2Array([Vector2(0.2, 1.5), Vector2(0.22, 1.42), Vector2(0.4, 1.25), Vector2(0.7, 0.95), Vector2(0.88, 0.66)]), Vector3.ZERO, "black", Vector3.ZERO, 12)
	k.ring(0.905, 0.034, Vector3(0, 0.64, 0), "paint_orange", Vector3.ZERO, 24, 7)
	for i in 12:
		var a := TAU * i / 12.0; var c := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([c * 0.9 + Vector3(0, 0.7, 0), c * 0.73 + Vector3(0, 0.98, 0), c * 0.43 + Vector3(0, 1.28, 0), c * 0.25 + Vector3(0, 1.44, 0)]), 0.014, "steel_dark", 6, 0.0)
	for r in [[0.812, 0.86], [0.57, 1.14]]: B.bolt_ring(d, Transform3D(Basis.IDENTITY, Vector3(0, r[1], 0)), r[0], 12, 0.014, "steel_dark", 0.25)
	# legs with spread feet
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0; var c := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([c * 1.16 + Vector3(0, 0.05, 0), c * 1.02 + Vector3(0, 0.55, 0), c * 0.86 + Vector3(0, 0.78, 0)]), 0.042, "paint_yellow", 8, 0.1)
		k.cyl(0.13, 0.04, c * 1.17 + Vector3(0, 0.02, 0), "steel_dark", Vector3.ZERO, 14, 0.01); k.sphere(0.06, c * 1.16 + Vector3(0, 0.07, 0), "steel", 10)
	for i in 4: var a := TAU * i / 4.0; var c := Vector3(cos(a), 0, sin(a)) * 0.77; var s := Vector3(-sin(a), 0, cos(a)) * 0.72; k.tube(PackedVector3Array([c - s + Vector3(0, 0.38, 0), c + s + Vector3(0, 0.38, 0)]), 0.018, "steel_dark", 6, 0.0)
	# throat flange, cooler with a visible fan
	k.cyl(0.29, 0.03, Vector3(0, 1.57, 0), "steel", Vector3.ZERO, 22, 0.0).cyl(0.29, 0.03, Vector3(0, 1.605, 0), "paint_white", Vector3.ZERO, 22, 0.006); B.bolt_ring(d, Transform3D(Basis.IDENTITY, Vector3(0, 1.62, 0)), 0.26, 12, 0.014)
	k.box(Vector3(0.52, 0.5, 0.34), Vector3(0, 1.86, 0), "paint_white", 0.03); k.cyl(0.155, 0.03, Vector3(0, 1.86, 0.18), "paint_dark", Vector3(90, 0, 0), 28, 0.004); k.cyl(0.14, 0.004, Vector3(0, 1.86, 0.195), "black", Vector3(90, 0, 0), 24, 0.0)
	B.guard(k, Vector3(0, 1.86, 0.236), 0.15, "steel", Vector3.ZERO, 3, 0.004); k.pipe_ring(0.158, 0.142, 0.05, Vector3(0, 1.86, 0.212), "paint_orange", Vector3(90, 0, 0), 28)
	for s in [-1.0, 1.0]: DevKit.fins(k, Vector2(0.3, 0.42), 0.06, 8, Vector3(0.26 * s, 1.86, 0), Vector3(0, 90.0 * s, 0), "steel")
	k.box(Vector3(0.56, 0.04, 0.38), Vector3(0, 2.13, 0), "paint_orange", 0.01); DevKit.eye(k, Vector3(0, 2.13, 0), Vector3(-90, 0, 0), 0.03)
	# gas line down to the port through a knock-out trap
	k.tube(PackedVector3Array([Vector3(0.26, 1.98, 0.0), Vector3(0.62, 1.98, 0.0), Vector3(0.62, 1.98, 0.42), Vector3(0.62, 1.56, 0.42)]), 0.04, "steel", 9, 0.12)
	B.glass_ends(k, Vector3(0.62, 1.34, 0.42), 0.045, 0.34, "steel", 4)
	k.tube(PackedVector3Array([Vector3(0.62, 1.12, 0.42), Vector3(0.62, 0.98, 0.42), Vector3(0.93, 0.86, 0.3), Vector3(0.95, 0.6, 0.12), Vector3(0.9, 0.6, 0.0), Vector3(0.97, 0.6, 0.0)]), 0.036, "steel", 9, 0.12)
	# control box on the front rib
	k.box(Vector3(0.34, 0.32, 0.12), Vector3(0, 0.86, 0.86), "paint_white", 0.015); k.box(Vector3(0.12, 0.2, 0.2), Vector3(0, 0.84, 0.74), "paint_dark", 0.01); B.plate(d, "VENT GAS", Vector3(0, 0.765, 0.921), 0.024)
	B.plate(d, "HOT", Vector3(0.115, 0.95, 0.921), 0.018, Vector3.ZERO, B.red())
	k.tube(PackedVector3Array([Vector3(0, 0.3, -0.96), Vector3(0, 0.3, -0.85), Vector3(0, 0.6, -0.95), Vector3(0, 0.9, -0.82), Vector3(0, 1.5, -0.3), Vector3(0, 1.75, -0.16)]), 0.016, "rubber", 6, 0.1)
	B.ports(k, def, {"power": 0.02, "gas": 0.02})
