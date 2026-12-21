extends DeviceVisual
## Ribbed teal drum with a full-height level glass.
const B := preload("res://art/devices/lib_b.gd")
var _level: B.Glass
func build() -> void:
	B.parts(self, "tank_water", _make)
	_level = B.glass(self, Vector3(0.0, 0.86, 0.425), 0.022, 1.0, Color(0.32, 0.68, 0.88), {"glow": 0.2}); _level.put(0.7, 0.0)
func refresh(dt: float) -> void:
	if device: var n := device.net(0); _level.put(n.fill() if n else 0.0, 0.0, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	var p := PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.36, 0.1), Vector2(0.385, 0.12)])
	for i in 4:                                       # rolled ribs
		var y := 0.32 + 0.33 * i; p.append_array([Vector2(0.385, y - 0.035), Vector2(0.402, y - 0.018), Vector2(0.402, y + 0.018), Vector2(0.385, y + 0.035)])
	p.append_array([Vector2(0.385, 1.46), Vector2(0.36, 1.53), Vector2(0.26, 1.58), Vector2(0.17, 1.6)])
	k.lathe(p, Vector3.ZERO, B.teal(), Vector3.ZERO, 40)
	k.pipe_ring(0.37, 0.33, 0.1, Vector3(0, 0.05, 0), "paint_dark", Vector3.ZERO, 32)
	for i in 4: var a := TAU * (i + 0.5) / 4.0; k.box(Vector3(0.1, 0.03, 0.1), Vector3(cos(a) * 0.38, 0.015, sin(a) * 0.38), "paint_dark", 0.005, Vector3(0, -rad_to_deg(a), 0)); d.cyl(0.018, 0.02, Vector3(cos(a) * 0.4, 0.04, sin(a) * 0.4), "steel", Vector3.ZERO, 6, 0.003)
	# hatch with clamp dogs
	k.cyl(0.19, 0.03, Vector3(0, 1.605, 0), "steel", Vector3.ZERO, 28, 0.005).lathe(PackedVector2Array([Vector2(0.2, 1.622), Vector2(0.2, 1.64), Vector2(0.14, 1.655), Vector2(0.0, 1.66)]), Vector3.ZERO, "paint_white", Vector3.ZERO, 28)
	for i in 4: var a := TAU * i / 4.0; k.box(Vector3(0.05, 0.03, 0.03), Vector3(cos(a) * 0.195, 1.645, sin(a) * 0.195), "steel_dark", 0.005, Vector3(0, -rad_to_deg(a), 0)); k.cyl(0.012, 0.03, Vector3(cos(a) * 0.21, 1.665, sin(a) * 0.21), "paint_orange", Vector3.ZERO, 8, 0.003)
	DevKit.handle(k, 0.14, Vector3(0, 1.655, 0), Vector3(-90, 0, 0), "steel", 0.008, 0.035)
	# level glass: end cocks, guard, scale
	k.box(Vector3(0.1, 1.12, 0.012), Vector3(0, 0.86, 0.396), "paint_white", 0.003)
	for y in [0.33, 1.39]: k.box(Vector3(0.055, 0.06, 0.06), Vector3(0, y, 0.415), "brass", 0.006); k.cyl(0.008, 0.06, Vector3(0.045, y, 0.42), "steel", Vector3(0, 0, 90), 8, 0.0); k.cyl(0.02, 0.014, Vector3(0.075, y, 0.42), "paint_orange", Vector3(0, 0, 90), 10, 0.003)
	for x in [-0.03, 0.03]: k.cyl(0.004, 1.02, Vector3(x, 0.86, 0.434), "steel", Vector3.ZERO, 6, 0.0)
	for i in 16: d.box(Vector3(0.022 if i % 5 == 0 else 0.012, 0.004, 0.002), Vector3(0.036 + (0.0 if i % 5 == 0 else 0.004), 0.36 + i / 15.0, 0.4035), "black", 0.0)
	for i in 4: B.text(d, str(i * 5), Vector3(-0.036, 0.36 + i / 3.0, 0.4035), 0.016)
	B.text(d, "WATER", Vector3(0.21, 1.16, 0.33), 0.05, Vector3(0, 32.5, 0), DevKit.CHALK); B.text(d, "1500 L", Vector3(0.21, 1.08, 0.33), 0.026, Vector3(0, 32.5, 0), DevKit.CHALK)
	k.tube(PackedVector3Array([Vector3(0, 0.3, -0.34), Vector3(0, 0.3, -0.42)]), 0.05, "steel", 12, 0.0)
	B.ports(k, def, {"water": 0.0})
