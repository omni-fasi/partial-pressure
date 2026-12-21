extends DeviceVisual
## Clump weight with compressor and hose reel. In the world the hose really runs up to a float on the surface.
const B := preload("res://art/devices/lib_b.gd")
const REST := Vector3(0, 1.18, 0.1)
var _float: MeshInstance3D
var _hose: MeshInstance3D
var _beacon: StandardMaterial3D
var _lamp: DevLamp
var _bar: DevDial
var _fly: B.Rotor
var _t := 0.0
var _up := 0.0

func build() -> void:
	B.parts(self, "snorkel_buoy", _make)
	_float = B.part(self, "snorkel_buoy_float", _make_float, REST)
	_beacon = B.own_glow(Color(1.0, 0.75, 0.3))
	B.part(_float, "snorkel_buoy_beacon", func(k: MeshKit) -> void: k.capsule(0.03, 0.09, Vector3.ZERO, "black", Vector3.ZERO, 10), Vector3(0.0, 0.33, 0.0), Vector3.ZERO, false).material_override = _beacon
	_lamp = B.lamp(self, Vector3(-0.28, 0.52, 0.462), 0.02)
	_bar = B.dial(self, Vector3(-0.42, 0.5, 0.455), 0.065, "bar", 0.9)
	_fly = B.rotor(self, "snorkel_fly", func(k: MeshKit) -> void:
		k.pipe_ring(0.12, 0.1, 0.03, Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 20)
		for i in 3: k.box(Vector3(0.21, 0.02, 0.012), Vector3.ZERO, "paint_orange", 0.0, Vector3(0, 0, 60.0 * i)), Vector3(0.45, 0.42, 0.475))
	if device and device.structure:
		_up = -device.world_pos().y - REST.y
		if _up > 2.0:                                # hose follows a slack curve up to the float
			_hose = MeshInstance3D.new(); var k := MeshKit.new(); var pts := PackedVector3Array(); var n := 14
			for i in n + 1:
				var u := float(i) / n; pts.append(Vector3(sin(u * PI) * _up * 0.05, 0.74 + u * (_up + REST.y - 0.86), 0.1 + sin(u * PI * 1.6) * _up * 0.03))
			k.tube(pts, 0.028, "paint_yellow", 6, 0.0); _hose.mesh = k.mesh(); add_child(_hose)
			_float.position = Vector3(0, _up + REST.y, 0.1); _float.visibility_range_end = 0.0

func refresh(dt: float) -> void:
	_t = fmod(_t + dt, 600.0)
	var e := B.effort(device); _fly.spin(26.0 * e, dt); B.follow(_lamp, device, dt)
	_beacon.emission_energy_multiplier = 5.0 if fmod(_t, 2.4) < 0.18 else 0.05
	if _hose: _float.position.y = _up + REST.y + 0.12 * sin(_t * 1.1); _float.rotation = Vector3(0.09 * sin(_t * 0.9), 0, 0.11 * sin(_t * 1.3))
	if device: B.aim(_bar, B.press(device.net_named("air"), 5000.0), dt)

func _make_float(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.0, -0.13), Vector2(0.2, -0.13), Vector2(0.29, -0.09), Vector2(0.33, 0.0), Vector2(0.29, 0.09), Vector2(0.2, 0.13), Vector2(0.0, 0.13)]), Vector3.ZERO, "paint_orange", Vector3.ZERO, 32, true)
	k.lathe(PackedVector2Array([Vector2(0.333, -0.03), Vector2(0.336, 0.0), Vector2(0.333, 0.03)]), Vector3.ZERO, "paint_white", Vector3.ZERO, 32)
	k.cyl(0.05, 0.08, Vector3(0, -0.16, 0), "steel_dark", Vector3.ZERO, 12, 0.006).cyl(0.09, 0.05, Vector3(0, 0.15, 0), "steel_dark", Vector3.ZERO, 16, 0.008)
	k.cyl(0.02, 0.16, Vector3(0, 0.24, 0), "steel", Vector3.ZERO, 8, 0.0)
	k.tube(PackedVector3Array([Vector3(0.05, 0.16, 0), Vector3(0.05, 0.36, 0), Vector3(0.13, 0.36, 0), Vector3(0.13, 0.28, 0)]), 0.028, "paint_white", 10, 0.05)     # intake gooseneck
	for i in 3: var a := TAU * i / 3.0; k.tube(PackedVector3Array([Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), Vector3(cos(a) * 0.37, 0.0, sin(a) * 0.37), Vector3(cos(a + 0.5) * 0.37, 0.0, sin(a + 0.5) * 0.37), Vector3(cos(a + 0.5) * 0.3, 0.0, sin(a + 0.5) * 0.3)]), 0.012, "rubber", 6, 0.03)

func _make(k: MeshKit, d: MeshKit) -> void:
	B.prism(k, PackedVector2Array([Vector2(-0.68, 0.0), Vector2(0.68, 0.0), Vector2(0.68, 0.1), Vector2(0.6, 0.2), Vector2(-0.6, 0.2), Vector2(-0.68, 0.1)]), 1.3, Vector3.ZERO, "concrete", Vector3.ZERO, 0.02)
	k.box(Vector3(1.0, 0.05, 0.012), Vector3(0, 0.05, 0.652), "hazard", 0.0)
	for x in [-0.55, 0.55]: for z in [-0.5, 0.5]: DevKit.eye(k, Vector3(x, 0.19, z), Vector3(-90, 0, 0), 0.04, "steel_dark")
	# hose reel under the float
	for x in [-0.33, 0.33]:
		k.cyl(0.33, 0.025, Vector3(x, 0.58, 0.08), "paint_yellow", Vector3(0, 0, 90), 28, 0.006)
		B.prism(k, PackedVector2Array([Vector2(-0.2, 0.0), Vector2(0.2, 0.0), Vector2(0.05, 0.42), Vector2(-0.05, 0.42)]), 0.03, Vector3(x * 1.14, 0.2, 0.08), "paint_dark", Vector3(0, 90, 0), 0.004)
		k.cyl(0.05, 0.05, Vector3(x * 1.16, 0.58, 0.08), "steel", Vector3(0, 0, 90), 12, 0.006)
	k.cyl(0.14, 0.62, Vector3(0, 0.58, 0.08), "steel_dark", Vector3(0, 0, 90), 18, 0.0)
	for i in 11: k.ring(0.235, 0.028, Vector3(-0.28 + 0.056 * i, 0.58, 0.08), "paint_yellow", Vector3(0, 0, 90), 16, 5)
	# cradle for the float
	for a in 4: var t := TAU * (a + 0.5) / 4.0; k.tube(PackedVector3Array([Vector3(cos(t) * 0.5, 0.2, 0.1 + sin(t) * 0.4), Vector3(cos(t) * 0.42, 0.95, 0.1 + sin(t) * 0.36), Vector3(cos(t) * 0.31, 1.06, 0.1 + sin(t) * 0.31)]), 0.018, "steel", 6, 0.08)
	k.ring(0.31, 0.016, Vector3(0, 1.06, 0.1), "steel", Vector3.ZERO, 22, 5)
	# compressor set on the right, control box on the left
	k.box(Vector3(0.24, 0.32, 0.5), Vector3(0.52, 0.37, 0.2), "paint_white", 0.02); k.cyl(0.03, 0.06, Vector3(0.45, 0.42, 0.45), "steel", Vector3(90, 0, 0), 10, 0.0)
	DevKit.fins(k, Vector2(0.18, 0.12), 0.05, 7, Vector3(0.52, 0.53, 0.2), Vector3(-90, 0, 0), "steel")
	k.box(Vector3(0.36, 0.34, 0.12), Vector3(-0.42, 0.45, 0.39), "paint_white", 0.015); B.plate(d, "SURFACE AIR", Vector3(-0.41, 0.35, 0.451), 0.022)
	k.box(Vector3(0.1, 0.1, 0.1), Vector3(-0.42, 0.24, 0.39), "paint_dark", 0.006)
	k.tube(PackedVector3Array([Vector3(0.4, 0.58, 0.08), Vector3(0.52, 0.64, 0.08), Vector3(0.52, 0.64, -0.1), Vector3(0.52, 0.42, -0.1)]), 0.024, "steel", 8, 0.06)
	k.tube(PackedVector3Array([Vector3(0.52, 0.4, 0.0), Vector3(0.66, 0.4, 0.0)]), 0.03, "steel", 10, 0.0)
	k.tube(PackedVector3Array([Vector3(0, 0.3, -0.66), Vector3(0, 0.3, -0.4), Vector3(-0.42, 0.3, -0.3), Vector3(-0.42, 0.42, 0.34)]), 0.016, "rubber", 6, 0.12)
	B.ports(k, def, {"power": 0.02, "air": 0.02})
