extends DeviceVisual
## Soft tank on a bracket: open flood slots underneath, vent valve on top, blow bottle strapped alongside, level glass.
const B := preload("res://art/devices/lib_b.gd")
var _level: B.Glass
var _lamp: DevLamp
var _vent: MeshInstance3D

func build() -> void:
	B.parts(self, "ballast_tank", _make)
	_level = B.glass(self, Vector3(0.415, 0.0, 1.15), 0.024, 0.46, Color(0.12, 0.42, 0.46), {"cell": 0.014, "glow": 0.25}); _level.put(0.5, 0.0); _lamp = B.lamp(self, Vector3(0, 0.462, 0.34), 0.02, Vector3(-90, 0, 0))
	_vent = B.part(self, "ballast_vent", func(k: MeshKit) -> void: k.lathe(PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.08, 0.012), Vector2(0.05, 0.026), Vector2(0.0, 0.03)]), Vector3.ZERO, "paint_orange", Vector3.ZERO, 20), Vector3(0, 0.468, 1.75), Vector3.ZERO, false)

func refresh(dt: float) -> void:
	B.follow(_lamp, device, dt)
	if device == null: return
	var f := B.value(device, ["fill", "water", "level", "flood"], 0.5)
	if f > 1.0: f /= float(device.def.get("ballast", 2.5))
	_level.put(f, 1.0 if device.active else 0.0, dt); _vent.position.y = lerpf(_vent.position.y, 0.49 if device.active else 0.468, 1.0 - exp(-8.0 * dt))

func _make(k: MeshKit, d: MeshKit) -> void:
	var z_ := Vector3(90, 0, 0)
	k.box(Vector3(0.86, 0.86, 0.03), Vector3(0, 0, 0.015), "steel_dark", 0.01); B.bolt_rect(d, Vector2(0.78, 0.78), 4, 4, Vector3(0, 0, 0.03), 0.016)
	for i in 8:                                       # gussets between plate and tank
		var o := k.xf; k.xf = o * Transform3D(Basis(Vector3.BACK, TAU * (i + 0.5) / 8.0), Vector3.ZERO); B.prism(k, PackedVector2Array([Vector2(0.2, 0.02), Vector2(0.44, 0.02), Vector2(0.4, 0.26), Vector2(0.28, 0.2)]), 0.02, Vector3.ZERO, "steel_dark", Vector3(90, 0, 0), 0.003); k.xf = o
	var p := PackedVector2Array([Vector2(0.0, 0.13)])
	for i in range(1, 6): var a := -PI / 2 + PI / 2 * i / 5.0; p.append(Vector2(cos(a) * 0.42, 0.33 + sin(a) * 0.2))
	for i in 6: var a := PI / 2 * i / 5.0; p.append(Vector2(cos(a) * 0.42, 1.92 + sin(a) * 0.26))
	k.lathe(p, Vector3.ZERO, "paint_orange", z_, 36, true)
	for z in [0.4, 0.94, 1.48, 1.9]: k.pipe_ring(0.435, 0.415, 0.035, Vector3(0, 0, z), "paint_white", z_, 36)
	# draught marks and names on both sides
	for s in [-1.0, 1.0]:
		for i in 5: d.box(Vector3(0.003, 0.012, 0.09 if i % 2 == 0 else 0.05), Vector3(0.4225 * s * cos(asin((i - 2) * 0.1 / 0.42)), (i - 2) * 0.1, 0.62), "paint_white", 0.0)
	B.text(d, "BALLAST", Vector3(-0.4235, 0.02, 1.2), 0.12, Vector3(0, -90, 0), DevKit.CHALK)
	# flood slots below, vent above
	for i in 5: k.box(Vector3(0.24, 0.012, 0.1), Vector3(0, -0.414, 0.66 + 0.26 * i), "black", 0.0); k.box(Vector3(0.28, 0.02, 0.014), Vector3(0, -0.414, 0.79 + 0.26 * i), "steel_dark", 0.0)
	k.cyl(0.085, 0.06, Vector3(0, 0.435, 1.75), "steel", Vector3.ZERO, 20, 0.006); k.cyl(0.05, 0.06, Vector3(0, 0.43, 1.45), "steel", Vector3.ZERO, 16, 0.006)
	for i in 3: var a := TAU * i / 3.0; k.cyl(0.006, 0.05, Vector3(cos(a) * 0.09, 0.47, 1.75 + sin(a) * 0.09), "steel", Vector3.ZERO, 6, 0.0)
	k.box(Vector3(0.18, 0.05, 0.2), Vector3(0, 0.435, 0.3), "paint_dark", 0.01)
	# level glass on the right flank
	B.glass_ends(k, Vector3(0.415, 0.0, 1.15), 0.024, 0.46, "brass"); for y in [-0.24, 0.24]: k.tube(PackedVector3Array([Vector3(0.415, y, 1.15), Vector3(0.33, y, 1.15)]), 0.014, "brass", 8, 0.0)
	# blow bottle and its line from the air port
	k.capsule(0.09, 0.9, Vector3(-0.3, -0.38, 1.05), "paint_white", z_, 20); for z in [0.8, 1.3]: k.pipe_ring(0.096, 0.088, 0.03, Vector3(-0.3, -0.38, z), "steel_dark", z_, 20); k.box(Vector3(0.05, 0.1, 0.03), Vector3(-0.27, -0.29, z), "steel_dark", 0.0)
	k.tube(PackedVector3Array([Vector3(0, -0.43, 0.1), Vector3(0, -0.4, 0.1), Vector3(0.0, -0.4, 0.22), Vector3(-0.3, -0.38, 0.36), Vector3(-0.3, -0.38, 0.62)]), 0.018, "steel", 8, 0.08); k.box(Vector3(0.05, 0.05, 0.06), Vector3(-0.3, -0.38, 0.58), "brass", 0.006)
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.03, 0.3), Vector3(0.3 * s, 0.3, 1.0), "steel", 0.01, Vector3(0, 0, -45.0 * s))
	DevKit.eye(k, Vector3(0, 0.41, 1.1), Vector3(-90, 0, 0), 0.032); B.ports(k, def, {"power": 0.0, "air": 0.0})
