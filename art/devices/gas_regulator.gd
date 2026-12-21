extends DeviceVisual
## Big bolted diaphragm dome with a T-screw. The left gauge reads the inlet, the right one the outlet.
const B := preload("res://art/devices/lib_b.gd")
var _in: DevDial
var _out: DevDial
var _screw: MeshInstance3D

func build() -> void:
	B.parts(self, "gas_regulator", _make)
	_in = B.dial(self, Vector3(-0.115, 0.155, 0.14), 0.056, "in", 1.0, Vector3.ZERO, 0.75)
	_out = B.dial(self, Vector3(0.115, 0.155, 0.14), 0.056, "out", 0.85, Vector3.ZERO, 0.35)
	_screw = B.part(self, "gas_regulator_screw", func(k: MeshKit) -> void:
		k.cyl(0.011, 0.05, Vector3(0, 0, 0.0), "steel", Vector3(90, 0, 0), 10, 0.0).cyl(0.009, 0.13, Vector3(0, 0, 0.02), "steel", Vector3(0, 0, 90), 8, 0.002)
		for s in [-1.0, 1.0]: k.sphere(0.014, Vector3(0.066 * s, 0, 0.02), "paint_orange", 10), Vector3(0, -0.05, 0.268), Vector3(0, 0, 25), false)

func refresh(dt: float) -> void:
	if device == null: return
	B.aim(_in, B.press(device.net_named("in"), 20000.0), dt); B.aim(_out, B.press(device.net_named("out"), 20000.0), dt)
	var want := deg_to_rad(25.0 + 720.0 * sqrt(clampf(B.value(device, ["target", "target_kpa", "pressure", "set"], 0.0) / 20000.0, 0.0, 1.0)))
	_screw.rotation.z = lerpf(_screw.rotation.z, want, 1.0 - exp(-4.0 * dt))

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.26, 0.42, 0.018), Vector3(0, 0, 0.009), "paint_dark", 0.005)
	B.bolt_rect(d, Vector2(0.21, 0.37), 2, 2, Vector3(0, 0, 0.018), 0.011)
	# casting: barrel across, boss forward
	k.cyl(0.062, 0.3, Vector3(0, 0, 0.12), "paint_white", Vector3(0, 0, 90), 24, 0.01)
	k.lathe(PackedVector2Array([Vector2(0.07, 0.03), Vector2(0.085, 0.09), Vector2(0.09, 0.15), Vector2(0.128, 0.165), Vector2(0.128, 0.18)]), Vector3(0, -0.05, 0), "paint_white", Vector3(90, 0, 0), 32)
	k.lathe(PackedVector2Array([Vector2(0.128, 0.184), Vector2(0.128, 0.199), Vector2(0.1, 0.205), Vector2(0.07, 0.225), Vector2(0.045, 0.232), Vector2(0.036, 0.258), Vector2(0.018, 0.262)]), Vector3(0, -0.05, 0), "paint_orange", Vector3(90, 0, 0), 32)
	k.cyl(0.122, 0.006, Vector3(0, -0.05, 0.182), "rubber", Vector3(90, 0, 0), 28, 0.0)
	B.bolt_ring(d, B.along(Vector3(0, -0.05, 0.199), Vector3.BACK), 0.114, 10, 0.009)
	# gauges on stubs with a shared manifold
	k.box(Vector3(0.3, 0.05, 0.05), Vector3(0, 0.085, 0.1), "brass", 0.008)
	for s in [-1.0, 1.0]: k.cyl(0.014, 0.06, Vector3(0.115 * s, 0.12, 0.115), "brass", Vector3.ZERO, 8, 0.0); k.cyl(0.052, 0.03, Vector3(0.115 * s, 0.155, 0.13), "steel_dark", Vector3(90, 0, 0), 20, 0.004)
	k.tube(PackedVector3Array([Vector3(0.0, 0.11, 0.1), Vector3(0, 0.135, 0.12), Vector3(0, 0.135, 0.17), Vector3(0, 0.05, 0.19)]), 0.006, "copper", 6, 0.03)
	B.plate(d, "REGULATOR", Vector3(0, -0.198, 0.019), 0.013)
	for x in [-1.0, 1.0]: d.box(Vector3(0.05, 0.012, 0.003), Vector3(x * 0.115, 0.0, 0.182), "paint_dark", 0.0); d.box(Vector3(0.018, 0.018, 0.003), Vector3(x * 0.115 + 0.022, 0.0, 0.182), "paint_dark", 0.0, Vector3(0, 0, 45))
	B.ports(k, def, {"in": 0.05, "out": 0.05})
