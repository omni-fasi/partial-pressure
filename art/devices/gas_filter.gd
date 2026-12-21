extends DeviceVisual
## Twin membrane vessels on a skid. The collar on the right vessel takes the colour of the gas being kept.
const B := preload("res://art/devices/lib_b.gd")
var _lamp: DevLamp
var _collar: MeshInstance3D
var _sel := -1
var _dials: Array[DevDial] = []

func build() -> void:
	B.parts(self, "gas_filter", _make)
	_dials = [B.dial(self, Vector3(-0.18, 0.44, 0.27), 0.046, "in", 1.0, Vector3.ZERO, 0.6), B.dial(self, Vector3(0.02, 0.44, 0.27), 0.046, "gas", 1.0, Vector3.ZERO, 0.3)]
	_lamp = B.lamp(self, Vector3(0.13, 0.47, 0.27))
	_collar = B.part(self, "gas_filter_collar", func(k: MeshKit) -> void: k.pipe_ring(0.158, 0.148, 0.09, Vector3.ZERO, "paint_white", Vector3.ZERO, 32), Vector3(0.2, 1.02, 0), Vector3.ZERO, false)
	_pick(Defs.Gas.HE)

func _pick(gas: int) -> void:
	if gas != _sel: _sel = gas; _collar.material_override = B.gas_mat(gas)

func refresh(dt: float) -> void:
	B.follow(_lamp, device, dt)
	if device == null: return
	B.aim(_dials[0], B.press(device.net_named("in"), 20000.0), dt); B.aim(_dials[1], B.press(device.net_named("filtered"), 20000.0), dt)
	var g: Variant = device.settings.get("gas", device.settings.get("target", 0))
	_pick(clampi(Defs.GAS_NAMES.find(g) if g is String else int(g), 0, Defs.GAS_COUNT - 1))

func _make(k: MeshKit, d: MeshKit) -> void:
	B.skid(k, 0.9, 0.6)
	for x in [-0.2, 0.2]:
		var c := Vector3(x, 0, 0)
		k.lathe(PackedVector2Array([Vector2(0.0, 0.52), Vector2(0.06, 0.525), Vector2(0.12, 0.56), Vector2(0.148, 0.62), Vector2(0.148, 1.16), Vector2(0.18, 1.165), Vector2(0.18, 1.19)]), c, "paint_white", Vector3.ZERO, 32)
		k.lathe(PackedVector2Array([Vector2(0.18, 1.195), Vector2(0.18, 1.22), Vector2(0.14, 1.23), Vector2(0.11, 1.28), Vector2(0.05, 1.31), Vector2(0.0, 1.315)]), c, "paint_teal", Vector3.ZERO, 32)
		B.bolt_ring(d, Transform3D(Basis.IDENTITY, c + Vector3(0, 1.22, 0)), 0.163, 12, 0.011)
		k.cyl(0.03, 0.05, c + Vector3(0, 1.335, 0), "brass", Vector3.ZERO, 8, 0.004)
		k.cyl(0.04, 0.1, c + Vector3(0, 0.48, 0), "steel", Vector3.ZERO, 14, 0.0)
		for y in [0.66, 0.9]: k.pipe_ring(0.156, 0.146, 0.025, c + Vector3(0, y, 0), "steel_dark", Vector3.ZERO, 32)
	k.tube(PackedVector3Array([Vector3(-0.2, 1.35, 0), Vector3(-0.2, 1.385, 0), Vector3(0.2, 1.385, 0), Vector3(0.2, 1.35, 0)]), 0.016, "steel", 8, 0.03)
	# frame
	for x in [-0.4, 0.4]: k.box(Vector3(0.045, 1.24, 0.045), Vector3(x, 0.72, -0.2), "paint_dark", 0.004)
	for y in [0.62, 1.3]: k.box(Vector3(0.84, 0.045, 0.045), Vector3(0, y, -0.2), "paint_dark", 0.004)
	for x in [-0.2, 0.2]: k.box(Vector3(0.08, 0.05, 0.08), Vector3(x, 0.9, -0.17), "paint_dark", 0.004)
	# compressor and cabinet in the skid
	k.box(Vector3(0.62, 0.34, 0.42), Vector3(-0.08, 0.3, 0.05), "paint_white", 0.02)
	B.louvres(k, Vector2(0.26, 0.2), 6, Vector3(-0.391, 0.28, 0.05), "steel_dark", Vector3(0, -90, 0))
	DevKit.cover(k, Vector2(0.3, 0.13), Vector3(-0.2, 0.23, 0.258), Vector3.ZERO, "paint_white", 3, 2)
	B.plate(d, "GAS FILTER", Vector3(-0.2, 0.23, 0.279), 0.02)
	k.box(Vector3(0.52, 0.12, 0.02), Vector3(-0.08, 0.44, 0.26), "paint_dark", 0.004)
	DevKit.knob(k, 0.026, Vector3(0.09, 0.245, 0.262), Vector3.ZERO, "black", -40.0)
	for i in 5: B.text(d, Defs.GAS_NAMES[i], Vector3(0.09, 0.245, 0.2605) + Vector3(sin(deg_to_rad(-80 + 40 * i)), cos(deg_to_rad(-80 + 40 * i)), 0) * 0.052, 0.011)
	# pipework: in to the left vessel, kept gas high right, the rest low right
	k.tube(PackedVector3Array([Vector3(-0.42, 0.9, 0), Vector3(-0.34, 0.9, 0)]), 0.034, "steel", 12, 0.0)
	k.tube(PackedVector3Array([Vector3(0.34, 0.9, 0), Vector3(0.42, 0.9, 0)]), 0.034, "steel", 12, 0.0)
	k.tube(PackedVector3Array([Vector3(0.2, 0.48, 0), Vector3(0.2, 0.4, 0.0), Vector3(0.42, 0.4, 0)]), 0.03, "steel", 12, 0.05)
	k.box(Vector3(0.08, 0.08, 0.08), Vector3(0.32, 0.4, 0), "brass", 0.01); k.cyl(0.018, 0.09, Vector3(0.32, 0.4, 0.07), "steel", Vector3(90, 0, 0), 8, 0.0); DevKit.wheel(k, 0.045, Vector3(0.32, 0.4, 0.09), Vector3.ZERO, "paint_orange", 4, 0.02)
	B.ports(k, def, {"power": 0.03, "in": 0.02, "filtered": 0.02, "rest": 0.02})
