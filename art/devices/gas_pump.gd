extends DeviceVisual
## Two-stage compressor: finned motor, spoked flywheel, finned cylinder heads.
const B := preload("res://art/devices/lib_b.gd")
var _fly: B.Rotor
var _in: DevDial
var _out: DevDial
var _lamp: DevLamp

func build() -> void:
	B.parts(self, "gas_pump", _make)
	_fly = B.rotor(self, "gas_pump_wheel", func(k: MeshKit) -> void:
		k.pipe_ring(0.14, 0.118, 0.035, Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 28)
		k.cyl(0.032, 0.05, Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 12, 0.004)
		for i in 5: k.box(Vector3(0.1, 0.022, 0.014), Vector3(cos(TAU * i / 5), sin(TAU * i / 5), 0) * 0.075, "paint_orange", 0.003, Vector3(0, 0, 72.0 * i)), Vector3(0.005, -0.075, 0.23), Vector3(0, 90, 0))
	_in = B.dial(self, Vector3(-0.25, 0.135, 0.165), 0.042, "in", 1.0)
	_out = B.dial(self, Vector3(-0.14, 0.135, 0.165), 0.042, "out", 0.85, Vector3.ZERO, 0.65)
	_lamp = B.lamp(self, Vector3(-0.05, 0.135, 0.17), 0.016)

func refresh(dt: float) -> void:
	_fly.spin(30.0 * B.effort(device), dt); B.follow(_lamp, device, dt)
	if device: B.aim(_in, B.press(device.net_named("in"), 20000.0), dt); B.aim(_out, B.press(device.net_named("out"), 20000.0), dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.66, 0.48, 0.035), Vector3(0, 0, 0.018), "paint_dark", 0.01)
	B.bolt_rect(d, Vector2(0.6, 0.42), 3, 2, Vector3(0, 0, 0.035), 0.012)
	k.box(Vector3(0.62, 0.03, 0.3), Vector3(0, -0.235, 0.18), "paint_dark", 0.006)
	k.box(Vector3(0.62, 0.028, 0.008), Vector3(0, -0.235, 0.332), "hazard", 0.0)
	# motor on the left, crankcase in the middle
	B.motor(k, d, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(-0.03, -0.12, 0.22)) * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 0.085, 0.27, "paint_teal", 16)
	for x in [-0.24, -0.1]: k.box(Vector3(0.03, 0.05, 0.13), Vector3(x, -0.205, 0.22), "steel_dark", 0.004)
	B.prism(k, PackedVector2Array([Vector2(-0.1, -0.1), Vector2(0.1, -0.1), Vector2(0.115, -0.02), Vector2(0.09, 0.07), Vector2(-0.09, 0.07), Vector2(-0.115, -0.02)]), 0.2, Vector3(0.16, -0.12, 0.21), "paint_white", Vector3(0, 90, 0), 0.012)
	k.cyl(0.075, 0.02, Vector3(0.268, -0.12, 0.21), "paint_white", Vector3(0, 0, 90), 20, 0.004)
	B.bolt_ring(d, B.along(Vector3(0.278, -0.12, 0.21), Vector3.RIGHT), 0.062, 6, 0.007)
	# cylinders
	for x in [0.105, 0.225]:
		var r := 0.05 if x < 0.2 else 0.042
		k.cyl(r * 0.8, 0.2, Vector3(x, 0.03, 0.21), "steel_dark", Vector3.ZERO, 16, 0.0)
		for i in 7: k.cyl(r * 1.15, 0.007, Vector3(x, -0.03 + 0.02 * i, 0.21), "steel", Vector3.ZERO, 18, 0.0)
		k.lathe(PackedVector2Array([Vector2(r * 1.2, 0.108), Vector2(r * 1.2, 0.128), Vector2(r * 0.9, 0.15), Vector2(0, 0.155)]), Vector3(x, 0, 0.21), "paint_orange", Vector3.ZERO, 18)
		B.bolt_ring(d, Transform3D(Basis.IDENTITY, Vector3(x, 0.128, 0.21)), r * 1.03, 6, 0.006)
	k.tube(PackedVector3Array([Vector3(0.105, 0.15, 0.21), Vector3(0.105, 0.195, 0.21), Vector3(0.225, 0.195, 0.21), Vector3(0.225, 0.15, 0.21)]), 0.013, "copper", 8, 0.03)
	# pipework
	k.tube(PackedVector3Array([Vector3(-0.3, 0, 0.2), Vector3(-0.2, 0.0, 0.2), Vector3(-0.2, 0.02, 0.1), Vector3(0.105, 0.02, 0.1), Vector3(0.105, 0.05, 0.17)]), 0.024, "steel", 10, 0.05)
	k.tube(PackedVector3Array([Vector3(0.26, 0.09, 0.21), Vector3(0.305, 0.09, 0.21), Vector3(0.305, 0.0, 0.2), Vector3(0.33, 0.0, 0.2)]), 0.018, "steel", 10, 0.03)
	# gauge box
	k.box(Vector3(0.32, 0.13, 0.13), Vector3(-0.17, 0.135, 0.1), "paint_white", 0.014)
	d.tube(PackedVector3Array([Vector3(-0.14, 0.2, 0.1), Vector3(-0.14, 0.225, 0.1), Vector3(0.05, 0.225, 0.12), Vector3(0.2, 0.2, 0.19)]), 0.005, "copper", 6, 0.02)
	B.plate(d, "GAS PUMP", Vector3(-0.19, 0.046, 0.115), 0.014, Vector3(-20, 0, 0))
	B.ports(k, def, {"in": 0.03, "out": 0.02, "power": 0.05})
