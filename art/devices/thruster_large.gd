extends DeviceVisual
## Main drive: ribbed nozzle on twin pylons, five-bladed bronze screw, stators and anodes.
const B := preload("res://art/devices/lib_b.gd")
var _prop: B.Rotor
var _lamp: DevLamp
var _cowl: MeshInstance3D
var _look := ""
const Small := preload("res://art/devices/thruster.gd")

func build() -> void:
	B.parts(self, "thruster_large", _make)
	_cowl = B.part(self, "thruster_large_cowl", func(k: MeshKit) -> void:
		k.lathe(PackedVector2Array([Vector2(0.80, 1.0), Vector2(0.86, 1.03), Vector2(0.895, 1.12), Vector2(0.89, 1.35), Vector2(0.84, 1.66), Vector2(0.785, 1.9), Vector2(0.765, 1.9), Vector2(0.735, 1.62), Vector2(0.72, 1.4), Vector2(0.735, 1.16), Vector2(0.77, 1.04), Vector2(0.80, 1.0)]), Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 48, true)
		for z in [1.36, 1.58]: k.ring(0.885 if z < 1.4 else 0.85, 0.014, Vector3(0, 0, z), "paint_orange", Vector3(90, 0, 0), 44, 6))
	_prop = B.rotor(self, "thruster_large_prop", func(k: MeshKit) -> void:
		B.blades_on(k, 5, 0.16, 0.70, 0.30, 0.40, 54.0, 25.0, 0.024, "brass", 0.55)
		k.lathe(PackedVector2Array([Vector2(0.2, -0.14), Vector2(0.2, 0.1), Vector2(0.16, 0.24), Vector2(0.08, 0.34), Vector2(0, 0.36)]), Vector3.ZERO, "brass", Vector3(90, 0, 0), 28)
		for i in 5: k.cyl(0.018, 0.02, Vector3(cos(TAU * i / 5), sin(TAU * i / 5), 0) * 0.17 + Vector3(0, 0, 0.17), "steel", Vector3(60, 0, 0), 6, 0.0), Vector3(0, 0, 1.42), Vector3.ZERO, true)
	_lamp = B.lamp(self, Vector3(0, 0.34, 0.62), 0.028, Vector3(-90, 0, 0))

func refresh(dt: float) -> void:
	B.follow(_lamp, device, dt)
	if device == null: return
	_look = Small.dress(device, _look, _cowl, _prop)
	_prop.spin(20.0 * B.value(device, ["throttle", "level", "output"], 0.0) * (1.0 if device.powered > 0.05 else 0.0), dt, 1.1)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(1.0, 1.7, 0.05), Vector3(0, 0, 0.025), "steel_dark", 0.015); B.bolt_rect(d, Vector2(0.9, 1.58), 4, 7, Vector3(0, 0, 0.05), 0.022)
	# twin pylons, foil-shaped
	for s in [-1.0, 1.0]:
		B.prism(k, PackedVector2Array([Vector2(0.04, -0.62), Vector2(0.04, 0.62), Vector2(0.30, 0.48), Vector2(0.62, 0.30), Vector2(1.0, 0.22), Vector2(1.0, -0.22), Vector2(0.62, -0.30), Vector2(0.30, -0.48)]), 0.07, Vector3(0.2 * s, 0, 0), "paint_white", Vector3(0, -90, 0), 0.02)
	# motor pod
	k.lathe(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.16, 0.12), Vector2(0.26, 0.2), Vector2(0.31, 0.34), Vector2(0.32, 0.5), Vector2(0.32, 0.95), Vector2(0.29, 1.1), Vector2(0.23, 1.22), Vector2(0.2, 1.28)]), Vector3.ZERO, "paint_white", Vector3(90, 0, 0), 36, true)
	for z in [0.46, 0.92]: k.pipe_ring(0.34, 0.31, 0.05, Vector3(0, 0, z), "steel_dark", Vector3(90, 0, 0), 36); B.bolt_ring(d, B.along(Vector3(0, 0, z + 0.025), Vector3.BACK), 0.328, 16, 0.011)
	for i in 16: if i % 8 > 1: var a := TAU * (i - 0.5) / 16.0; k.box(Vector3(0.05, 0.014, 0.36), Vector3(cos(a) * 0.33, sin(a) * 0.33, 0.69), "paint_white", 0.0, Vector3(0, 0, rad_to_deg(a)))
	# nozzle with stiffener rings
	k.pipe_ring(0.9, 0.87, 0.09, Vector3(0, 0, 1.18), "hazard", Vector3(90, 0, 0), 48)
	for i in 6:
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, TAU * (i + 0.5) / 6.0), Vector3.ZERO)
		B.prism(k, PackedVector2Array([Vector2(0.28, 0.78), Vector2(0.8, 1.02), Vector2(0.8, 1.2), Vector2(0.28, 1.08)]), 0.034, Vector3.ZERO, "paint_white", Vector3(90, 0, 0), 0.008); k.xf = o
	# rear guard: bars, not a cage, so the screw stays visible
	for r in [0.38, 0.66]: k.ring(r, 0.012, Vector3(0, 0, 1.94), "steel_dark", Vector3(90, 0, 0), 32, 6)
	for i in 6: var a := TAU * i / 6.0; k.tube(PackedVector3Array([Vector3(cos(a) * 0.38, sin(a) * 0.38, 1.94), Vector3(cos(a) * 0.7, sin(a) * 0.7, 1.94), Vector3(cos(a) * 0.775, sin(a) * 0.775, 1.88)]), 0.012, "steel_dark", 6, 0.03)
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.09, 0.3), Vector3(0.895 * s, 0, 1.4), "steel", 0.015); k.box(Vector3(0.09, 0.05, 0.3), Vector3(0, 0.86 * s, 1.52), "steel", 0.015)
	for x in [-0.07, 0.07]: B.hose(k, PackedVector3Array([Vector3(x, -0.72, 0.1), Vector3(x, -0.6, 0.24), Vector3(x, -0.4, 0.5), Vector3(x, -0.3, 0.56)]), 0.026, "rubber", 0.14)
	k.box(Vector3(0.3, 0.16, 0.12), Vector3(0, -0.74, 0.1), "paint_yellow", 0.015); B.plate(d, "7 kW", Vector3(0, -0.72, 0.16), 0.03)
	B.plate(d, "KEEP CLEAR", Vector3(0, 0.322, 0.76), 0.04, Vector3(-90, 0, 0), B.red())
	B.ports(k, def, {"power": 0.0})
