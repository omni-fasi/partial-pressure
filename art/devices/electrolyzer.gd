extends DeviceVisual
## Filter-press cell stack at the bottom, two glass gas columns above it, rectifier cabinet behind.
const B := preload("res://art/devices/lib_b.gd")
const COL := 0.285
var _o2: B.Glass
var _h2: B.Glass
var _lamp: DevLamp
var _amps: DevDial
var _bar: DevDial

func build() -> void:
	B.parts(self, "electrolyzer", _make)
	_o2 = B.glass(self, Vector3(COL, 1.07, 0.16), 0.075, 0.56, Color(0.30, 0.66, 0.72), {"cell": 0.022})
	_h2 = B.glass(self, Vector3(-COL, 1.07, 0.16), 0.075, 0.56, Color(0.30, 0.66, 0.72), {"cell": 0.016})
	_h2.put(0.62, 1.0); _o2.put(0.78, 1.0)
	_amps = B.dial(self, Vector3(-0.085, 1.27, 0.096), 0.058, "A", 0.85, Vector3.ZERO, 0.62)
	_bar = B.dial(self, Vector3(0.085, 1.27, 0.096), 0.058, "bar")
	_lamp = B.lamp(self, Vector3(0, 1.42, 0.10), 0.02)

func refresh(dt: float) -> void:
	var e := B.effort(device) * (B.value(device, ["rate"], 100.0) * 0.01)
	_o2.put(0.78, e * 0.8, dt); _h2.put(0.62, e, dt)
	B.aim(_amps, e * 0.8, dt); B.follow(_lamp, device, dt)
	if device: B.aim(_bar, maxf(B.press(device.net_named("O2"), 20000.0), B.press(device.net_named("H2"), 20000.0)), dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	B.skid(k, 1.0, 0.7)
	# rectifier cabinet
	k.box(Vector3(0.94, 1.52, 0.26), Vector3(0, 0.88, -0.2), "paint_white", 0.025)
	k.box(Vector3(0.98, 0.05, 0.3), Vector3(0, 1.665, -0.2), "paint_orange", 0.012)
	B.louvres(k, Vector2(0.24, 0.3), 7, Vector3(0.472, 1.45, -0.2), "paint_white", Vector3(0, 90, 0))
	B.louvres(k, Vector2(0.24, 0.3), 7, Vector3(-0.472, 1.45, -0.2), "paint_white", Vector3(0, -90, 0))
	# cell stack: plates and gaskets clamped by four tie rods
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.5, 0.46), Vector3(0.4 * s, 0.375, 0.1), "paint_teal", 0.012)
	for i in 15:
		var x := -0.35 + 0.05 * i
		k.box(Vector3(0.03, 0.42, 0.38), Vector3(x, 0.375, 0.1), "steel", 0.004)
		if i < 14: k.box(Vector3(0.022, 0.4, 0.36), Vector3(x + 0.025, 0.375, 0.1), "rubber", 0.0)
	for y in [0.18, 0.57]: for z in [-0.09, 0.29]:
		k.cyl(0.013, 0.92, Vector3(0, y, z), "steel", Vector3(0, 0, 90), 8, 0.0)
		for s in [-1.0, 1.0]: d.cyl(0.026, 0.02, Vector3(0.436 * s, y, z), "steel_dark", Vector3(0, 0, 90), 6, 0.003)
	# copper bus bars into the cabinet
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.05, 0.12, 0.012), Vector3(0.4 * s, 0.66, 0.0), "copper", 0.002).box(Vector3(0.05, 0.012, 0.09), Vector3(0.4 * s, 0.714, -0.04), "copper", 0.002)
	# gas columns
	for s in [-1.0, 1.0]:
		var cap: Variant = B.gas_mat(Defs.Gas.O2) if s > 0.0 else B.red()
		var c := Vector3(COL * s, 0, 0.16)
		B.glass_ends(k, c + Vector3(0, 1.07, 0), 0.075, 0.56, "steel_dark", 4)
		k.cyl(0.112, 0.03, c + Vector3(0, 0.735, 0), "steel", Vector3.ZERO, 20, 0.005)
		k.cyl(0.05, 0.12, c + Vector3(0, 0.66, 0), "steel", Vector3.ZERO, 12, 0.0)
		k.lathe(PackedVector2Array([Vector2(0.112, 1.39), Vector2(0.112, 1.42), Vector2(0.09, 1.425), Vector2(0.082, 1.47), Vector2(0.05, 1.5), Vector2(0.0, 1.505)]), c, cap)
		B.bolt_ring(d, Transform3D(Basis.IDENTITY, c + Vector3(0, 1.42, 0)), 0.1, 8, 0.009)
		k.tube(PackedVector3Array([c + Vector3(0, 1.49, 0), c + Vector3(0, 1.56, 0), Vector3(0.42 * s, 1.56, 0.0), Vector3(0.42 * s, 1.2, 0), Vector3(0.45 * s, 1.2, 0)]), 0.022, "steel", 10, 0.06)
		k.cyl(0.036, 0.05, Vector3(0.42 * s, 1.36, 0), "brass", Vector3.ZERO, 8, 0.006)
		B.plate(d, "O2" if s > 0.0 else "H2", c + Vector3(0, 0.66, 0.06), 0.028, Vector3.ZERO, cap, B.CHALK if s < 0.0 else B.INK)
	# instrument box between the columns
	k.box(Vector3(0.34, 0.5, 0.17), Vector3(0, 1.24, 0.01), "paint_dark", 0.012)
	B.bolt_rect(d, Vector2(0.31, 0.47), 2, 3, Vector3(0, 1.24, 0.096), 0.007)
	B.plate(d, "ELECTROLYSER", Vector3(0, 1.17, 0.096), 0.019)
	for i in 3: d.cyl(0.013, 0.03, Vector3(-0.06 + 0.06 * i, 1.10, 0.105), "black", Vector3(90, 0, 0), 10, 0.003).box(Vector3(0.006, 0.02, 0.012), Vector3(-0.06 + 0.06 * i, 1.105, 0.122), "paint_white", 0.0)
	B.hose(k, PackedVector3Array([Vector3(0.12, 0.99, 0.02), Vector3(0.12, 0.8, 0.06), Vector3(0.12, 0.68, 0.06), Vector3(0.12, 0.58, 0.06)]), 0.012)
	B.hose(k, PackedVector3Array([Vector3(-0.12, 0.99, 0.02), Vector3(-0.12, 0.8, 0.06), Vector3(-0.12, 0.68, 0.06), Vector3(-0.12, 0.58, 0.06)]), 0.012)
	B.ports(k, def, {"O2": 0.05, "H2": 0.05, "power": 0.01})
