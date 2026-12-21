extends DeviceVisual
## Upright pressure cylinder. The painted band takes the colour of the gas that dominates inside.
const B := preload("res://art/devices/lib_b.gd")
var _needle: DevDial
var _band: MeshInstance3D
var _gas := -2

func build() -> void:
	B.parts(self, "tank_gas", _make)
	_needle = B.dial(self, Vector3(0, 0.86, 0.415), 0.075, "bar", 0.86, Vector3.ZERO, 0.6)
	_band = B.part(self, "tank_gas_band", func(k: MeshKit) -> void: k.lathe(PackedVector2Array([Vector2(0.404, -0.06), Vector2(0.404, 0.06)]), Vector3.ZERO, "paint_white", Vector3.ZERO, 36), Vector3(0, 1.36, 0), Vector3.ZERO, false)
	_show(-1)

func _show(gas: int) -> void:
	if gas != _gas: _gas = gas; _band.material_override = B.gas_mat(gas) if gas >= 0 else B.grey()

func refresh(dt: float) -> void:
	if device == null: return
	var n := device.net(0)
	B.aim(_needle, B.press(n, 20000.0), dt)
	_show(B.main_gas(n))

func _make(k: MeshKit, d: MeshKit) -> void:
	# skirt with feet
	k.lathe(PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.43, 0.0), Vector2(0.43, 0.02), Vector2(0.375, 0.03), Vector2(0.375, 0.24), Vector2(0.36, 0.24)]), Vector3.ZERO, "paint_dark", Vector3.ZERO, 32)
	B.bolt_ring(d, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), 0.402, 12, 0.012)
	# shell with real dished ends
	var p := PackedVector2Array([Vector2(0.0, 0.12)])
	for i in range(1, 8): var a := -PI / 2 + PI / 2 * i / 7.0; p.append(Vector2(cos(a) * 0.4, 0.34 + sin(a) * 0.22))
	for i in 8: var a := PI / 2 * i / 7.0; p.append(Vector2(cos(a) * 0.4, 1.5 + sin(a) * 0.22))
	k.lathe(p, Vector3.ZERO, "paint_white", Vector3.ZERO, 36, true)
	for y in [0.34, 0.92, 1.5]: k.ring(0.401, 0.007, Vector3(0, y, 0), "paint_white", Vector3.ZERO, 36, 6)      # weld seams
	for y in [0.55, 1.17]:
		k.pipe_ring(0.412, 0.4, 0.05, Vector3(0, y, 0), "steel_dark", Vector3.ZERO, 36)
		k.box(Vector3(0.1, 0.07, 0.03), Vector3(0.0, y, 0.415), "steel_dark", 0.005)
		d.cyl(0.01, 0.15, Vector3(0, y, 0.436), "steel", Vector3(0, 0, 90), 8, 0.0)
	# neck: valve, relief, lifting eyes
	k.cyl(0.09, 0.05, Vector3(0, 1.73, 0), "steel", Vector3.ZERO, 20, 0.008).cyl(0.045, 0.09, Vector3(0, 1.79, 0), "brass", Vector3.ZERO, 8, 0.006)
	B.bolt_ring(d, Transform3D(Basis.IDENTITY, Vector3(0, 1.755, 0)), 0.072, 8, 0.009)
	k.cyl(0.02, 0.13, Vector3(0.07, 1.8, 0), "brass", Vector3(0, 0, 90), 10, 0.004).cyl(0.026, 0.05, Vector3(0.14, 1.815, 0), "paint_orange", Vector3.ZERO, 12, 0.006)
	DevKit.wheel(k, 0.062, Vector3(0, 1.83, 0), Vector3(-90, 0, 0), "paint_orange", 5, 0.04)
	for s in [-1.0, 1.0]: k.ring(0.035, 0.009, Vector3(0.25 * s, 1.7, 0), "steel_dark", Vector3(90, 0, 0), 16, 6)
	# gauge line down the front
	k.tube(PackedVector3Array([Vector3(0, 1.77, 0.04), Vector3(0, 1.77, 0.12), Vector3(0.12, 1.66, 0.29), Vector3(0.12, 1.45, 0.42), Vector3(0.12, 0.95, 0.42), Vector3(0.05, 0.86, 0.415)]), 0.007, "copper", 8, 0.06)
	k.box(Vector3(0.2, 0.2, 0.03), Vector3(0, 0.86, 0.4), "paint_dark", 0.008)
	B.plate(d, "2 m3  200 BAR", Vector3(0, 0.735, 0.406), 0.018)
	# foot valve and the pipe to the back port
	k.tube(PackedVector3Array([Vector3(0, 0.15, 0.0), Vector3(0, 0.08, 0.0), Vector3(0, 0.08, -0.3), Vector3(0, 0.35, -0.41)]), 0.03, "steel", 10, 0.06)
	B.ports(k, def, {"gas": 0.03})
