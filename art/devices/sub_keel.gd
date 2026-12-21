extends DeviceVisual
## Drydock marker: concrete pad, two timber keel blocks and a striped pole with a strobe.
const B := preload("res://art/devices/lib_b.gd")
var _strobe: StandardMaterial3D
var _t := 0.0

func build() -> void:
	B.parts(self, "sub_keel", _make)
	_strobe = B.own_glow(Color(1.0, 0.62, 0.15)); _strobe.emission_energy_multiplier = 3.0
	B.part(self, "sub_keel_strobe", func(k: MeshKit) -> void: k.capsule(0.034, 0.1, Vector3.ZERO, "black", Vector3.ZERO, 12), Vector3(-0.36, 0.925, -0.36), Vector3.ZERO, false).material_override = _strobe
func refresh(dt: float) -> void:
	_t = fmod(_t + dt, 1.6); _strobe.emission_energy_multiplier = 6.0 if _t < 0.12 or (_t > 0.24 and _t < 0.36) else 0.15

func _make(k: MeshKit, d: MeshKit) -> void:
	var wood := B.paint(Color(0.36, 0.23, 0.11))
	B.prism(k, PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]), 0.14, Vector3(0, 0.07, 0), "concrete", Vector3(90, 0, 0), 0.03)
	for z in [-0.22, 0.24]:
		k.box(Vector3(0.62, 0.13, 0.16), Vector3(0.06, 0.205, z), wood, 0.012)
		for s in [-1.0, 1.0]: B.prism(k, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.27, 0.2), Vector2(0.0, 0.05)]), 0.14, Vector3(0.06 + 0.04 * s, 0.27, z), wood, Vector3(0, 0 if s > 0.0 else 180, 0), 0.008)
		for x in [-0.2, 0.32]: k.box(Vector3(0.03, 0.15, 0.175), Vector3(x, 0.205, z), "steel_dark", 0.003)
	k.box(Vector3(0.012, 0.004, 0.9), Vector3(0.06, 0.1425, 0.0), "paint_orange", 0.0)                             # centre line
	for x in [-0.42, 0.42]: for z in [-0.42, 0.42]: if x > 0.0 or z > 0.0: DevKit.eye(k, Vector3(x, 0.14, z), Vector3(-90, 0, 0), 0.028, "steel")
	for i in 6: k.cyl(0.022, 0.115, Vector3(-0.36, 0.2 + 0.115 * i, -0.36), "paint_orange" if i % 2 == 0 else "paint_white", Vector3.ZERO, 12, 0.0)
	k.cyl(0.06, 0.03, Vector3(-0.36, 0.155, -0.36), "steel_dark", Vector3.ZERO, 14, 0.005); k.cyl(0.045, 0.02, Vector3(-0.36, 0.87, -0.36), "steel_dark", Vector3.ZERO, 14, 0.004)
	for i in 4: var a := TAU * i / 4.0; k.tube(PackedVector3Array([Vector3(-0.36 + cos(a) * 0.045, 0.87, -0.36 + sin(a) * 0.045), Vector3(-0.36 + cos(a) * 0.045, 0.97, -0.36 + sin(a) * 0.045), Vector3(-0.36, 0.992, -0.36)]), 0.005, "steel", 6, 0.02)
	k.box(Vector3(0.28, 0.2, 0.014), Vector3(-0.2, 0.62, -0.36), "paint_yellow", 0.004); B.text(d, "DRYDOCK", Vector3(-0.19, 0.65, -0.352), 0.04); B.text(d, "KEEP 5 m CLEAR", Vector3(-0.19, 0.585, -0.352), 0.021)
	k.box(Vector3(0.8, 0.05, 0.004), Vector3(0, 0.07, 0.5), "hazard", 0.0)
	# shore box: the cable and air pipe that feed a boat in the clamps
	k.box(Vector3(0.44, 0.26, 0.075), Vector3(0.1, 0.27, -0.3425), "paint_white", 0.012); k.box(Vector3(0.48, 0.022, 0.1), Vector3(0.1, 0.411, -0.345), "paint_orange", 0.005)
	DevKit.port(k, "power", Vector3(0.22, 0.32, -0.42), Vector3.FORWARD, 0.03); DevKit.port(k, "gas", Vector3(-0.02, 0.32, -0.42), Vector3.FORWARD, 0.03)
	B.plate(d, "SHORE FEED", Vector3(0.1, 0.18, -0.381), 0.02, Vector3(0, 180, 0))
