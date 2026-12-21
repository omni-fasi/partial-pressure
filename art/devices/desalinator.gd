extends DeviceVisual
## Rack of white membrane tubes over a high-pressure pump, with a product water sight glass.
const B := preload("res://art/devices/lib_b.gd")
var _lamp: DevLamp
var _bar: DevDial
var _salt: DevDial
var _water: B.Glass
var _fly: B.Rotor

func build() -> void:
	B.parts(self, "desalinator", _make)
	_bar = B.dial(self, Vector3(0.2, 0.71, 0.268), 0.056, "bar", 0.85, Vector3.ZERO, 0.7); _salt = B.dial(self, Vector3(0.33, 0.71, 0.268), 0.056, "salt", 0.5, Vector3.ZERO, 0.15)
	_lamp = B.lamp(self, Vector3(0.11, 0.745, 0.268))
	_water = B.glass(self, Vector3(-0.38, 0.45, 0.27), 0.038, 0.3, Color(0.30, 0.66, 0.85), {"cell": 0.016})
	_fly = B.rotor(self, "desal_wheel", func(k: MeshKit) -> void:
		k.pipe_ring(0.105, 0.085, 0.03, Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 24); k.cyl(0.025, 0.04, Vector3.ZERO, "steel", Vector3(90, 0, 0), 10, 0.003)
		for i in 4: k.box(Vector3(0.075, 0.018, 0.012), Vector3(cos(TAU * i / 4), sin(TAU * i / 4), 0) * 0.055, "paint_orange", 0.0, Vector3(0, 0, 90.0 * i)), Vector3(-0.02, 0.29, 0.12), Vector3(0, 90, 0))

func refresh(dt: float) -> void:
	var e := B.effort(device); B.follow(_lamp, device, dt); _fly.spin(24.0 * e, dt); B.aim(_bar, 0.72 * e, dt); B.aim(_salt, 0.12 + 0.25 * (1.0 - e), dt)
	var n: Net = device.net_named("water") if device else null
	_water.put(n.fill() if n else 0.7, e, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	B.skid(k, 1.0, 0.7)
	for x in [-0.46, 0.46]: for z in [-0.29, 0.2]: k.box(Vector3(0.05, 1.48, 0.05), Vector3(x, 0.84, z), "paint_dark", 0.005)
	for y in [0.62, 1.56]: for z in [-0.29, 0.2]: k.box(Vector3(0.9, 0.045, 0.045), Vector3(0, y, z), "paint_dark", 0.005)
	k.box(Vector3(0.9, 0.9, 0.02), Vector3(0, 1.08, -0.27), "paint_white", 0.004)
	# membrane tubes, 2 x 3, plumbed in series
	var rows := [0.88, 1.13, 1.38]
	for y in rows: for z in [-0.12, 0.13]:
		k.cyl(0.092, 0.74, Vector3(0, y, z), "paint_white", Vector3(0, 0, 90), 16, 0.0)
		for s in [-1.0, 1.0]:
			k.cyl(0.104, 0.07, Vector3(0.365 * s, y, z), B.teal(), Vector3(0, 0, 90), 16, 0.006); k.cyl(0.03, 0.06, Vector3(0.42 * s, y, z), "steel", Vector3(0, 0, 90), 8, 0.0)
		if z > 0.0:
			for x in [-0.2, 0.2]: k.pipe_ring(0.096, 0.09, 0.022, Vector3(x, y, z), "steel", Vector3(0, 0, 90), 16)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0; k.tube(PackedVector3Array([Vector3(0.44 * s, rows[i], 0.13), Vector3(0.475 * s, rows[i], 0.13), Vector3(0.475 * s, rows[i + 1], 0.13), Vector3(0.44 * s, rows[i + 1], 0.13)]), 0.016, "steel", 6, 0.03)
	B.text(d, "FRESH WATER", Vector3(0, 1.38, 0.2225), 0.036, Vector3.ZERO, Color(0.02, 0.3, 0.33))
	B.text(d, "RO 1", Vector3(0, 1.13, 0.2225), 0.024); B.text(d, "RO 2", Vector3(0, 0.88, 0.2225), 0.024)
	# pump set
	B.motor(k, d, Transform3D(Basis(Vector3.BACK, deg_to_rad(90.0)), Vector3(-0.05, 0.29, 0.12)), 0.1, 0.26, "paint_teal", 10)
	k.box(Vector3(0.24, 0.24, 0.2), Vector3(0.16, 0.27, 0.12), "paint_white", 0.02)
	for i in 3: k.cyl(0.027, 0.07, Vector3(0.09 + 0.07 * i, 0.42, 0.12), "steel", Vector3.ZERO, 12, 0.005); k.cyl(0.032, 0.02, Vector3(0.09 + 0.07 * i, 0.462, 0.12), "brass", Vector3.ZERO, 6, 0.004)
	k.box(Vector3(0.24, 0.035, 0.05), Vector3(0.16, 0.5, 0.12), "brass", 0.006)
	k.tube(PackedVector3Array([Vector3(0.28, 0.5, 0.12), Vector3(0.4, 0.5, 0.12), Vector3(0.4, 0.75, 0.13), Vector3(0.475, 0.88, 0.13), Vector3(0.44, 0.88, 0.13)]), 0.016, "steel", 6, 0.05)
	DevKit.round_cover(k, 0.075, Vector3(0.16, 0.25, 0.22), Vector3.ZERO, "paint_white", 6)
	# front board
	k.box(Vector3(0.44, 0.17, 0.05), Vector3(0.22, 0.715, 0.243), "paint_dark", 0.008); B.plate(d, "DESALINATOR", Vector3(-0.17, 0.715, 0.235), 0.022); k.box(Vector3(0.36, 0.1, 0.02), Vector3(-0.17, 0.715, 0.225), "paint_dark", 0.004)
	# product water: from the top membranes through the glass to the port
	B.glass_ends(k, Vector3(-0.38, 0.45, 0.27), 0.038, 0.3, "steel")
	k.tube(PackedVector3Array([Vector3(-0.44, 1.38, 0.13), Vector3(-0.475, 1.38, 0.13), Vector3(-0.475, 0.8, 0.2), Vector3(-0.38, 0.72, 0.27), Vector3(-0.38, 0.63, 0.27)]), 0.014, B.teal(), 6, 0.05)
	k.tube(PackedVector3Array([Vector3(-0.38, 0.26, 0.27), Vector3(-0.38, 0.16, 0.27), Vector3(0.38, 0.16, 0.27), Vector3(0.38, 0.4, 0.1), Vector3(0.42, 0.4, 0.0), Vector3(0.45, 0.4, 0.0)]), 0.016, B.teal(), 6, 0.06)
	B.ports(k, def, {"power": 0.0, "water": 0.02})
