extends DeviceVisual
## Two flow tubes, one blending drum. The pointer over the scale shows the set ratio.
const B := preload("res://art/devices/lib_b.gd")
var _float_a: MeshInstance3D
var _float_b: MeshInstance3D
var _pointer: MeshInstance3D
var _lamp: DevLamp
var _bar: DevDial
const TUBE_Y := 0.06

func build() -> void:
	B.parts(self, "gas_mixer", _make)
	var bead := func(k: MeshKit) -> void: k.lathe(PackedVector2Array([Vector2(0.0, -0.016), Vector2(0.012, 0.0), Vector2(0.016, 0.014), Vector2(0, 0.014)]), Vector3.ZERO, "paint_orange", Vector3.ZERO, 12)
	for x in [-0.19, -0.075]:
		B.glass(self, Vector3(x, TUBE_Y, 0.27), 0.024, 0.24, Color(0.75, 0.85, 0.86), {"empty": Color(0.62, 0.72, 0.73), "glow": 0.0}).put(0.0, 0.0)
	_float_a = B.part(self, "gas_mixer_bead", bead, Vector3(-0.19, 0.08, 0.284), Vector3.ZERO, false)
	_float_b = B.part(self, "gas_mixer_bead", bead, Vector3(-0.075, 0.02, 0.284), Vector3.ZERO, false)
	_pointer = B.part(self, "gas_mixer_pointer", func(k: MeshKit) -> void:
		k.box(Vector3(0.012, 0.03, 0.02), Vector3(0, 0, 0.01), "paint_orange", 0.003).box(Vector3(0.004, 0.05, 0.006), Vector3(0, 0.0, 0.004), "paint_orange", 0.0), Vector3(0.12, -0.215, 0.345), Vector3.ZERO, false)
	_lamp = B.lamp(self, Vector3(-0.27, -0.205, 0.33))
	_bar = B.dial(self, Vector3(0.18, 0.15, 0.33), 0.055, "out")

func refresh(dt: float) -> void:
	B.follow(_lamp, device, dt)
	var e := B.effort(device); var share := B.value(device, ["ratio"], 50.0) * 0.01
	var t := Time.get_ticks_msec() * 0.001; var ease_ := 1.0 - exp(-4.0 * dt)
	_float_a.position.y = lerpf(_float_a.position.y, TUBE_Y - 0.09 + e * (0.2 * share + 0.004 * sin(t * 9.0)), ease_)
	_float_b.position.y = lerpf(_float_b.position.y, TUBE_Y - 0.09 + e * (0.2 * (1.0 - share) + 0.004 * sin(t * 8.0 + 1.0)), ease_)
	_pointer.position.x = lerpf(_pointer.position.x, 0.0 + 0.24 * (1.0 - share), ease_)
	if device: B.aim(_bar, B.press(device.net_named("out"), 20000.0), dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.76, 0.58, 0.035), Vector3(0, 0, 0.018), "paint_dark", 0.01)
	B.bolt_rect(d, Vector2(0.7, 0.52), 3, 2, Vector3(0, 0, 0.035), 0.012)
	# flow tube frame, open so the wall shows through
	k.box(Vector3(0.27, 0.045, 0.1), Vector3(-0.133, TUBE_Y + 0.165, 0.26), "paint_white", 0.008).box(Vector3(0.27, 0.045, 0.1), Vector3(-0.133, TUBE_Y - 0.165, 0.26), "paint_white", 0.008)
	k.box(Vector3(0.27, 0.36, 0.012), Vector3(-0.133, TUBE_Y, 0.225), "paint_white", 0.003)
	for x in [-0.262, -0.004]: k.box(Vector3(0.016, 0.33, 0.08), Vector3(x, TUBE_Y, 0.262), "paint_white", 0.003)
	for x in [-0.19, -0.075]:
		for i in 9: d.box(Vector3(0.022 if i % 2 == 0 else 0.014, 0.0025, 0.002), Vector3(x + 0.042, TUBE_Y - 0.1 + 0.025 * i, 0.232), "black", 0.0)
	B.text(d, "A", Vector3(-0.19, TUBE_Y + 0.165, 0.3105), 0.026); B.text(d, "B", Vector3(-0.075, TUBE_Y + 0.165, 0.3105), 0.026)
	# inlets
	k.tube(PackedVector3Array([Vector3(-0.36, 0.1, 0.2), Vector3(-0.31, 0.1, 0.2), Vector3(-0.31, -0.06, 0.19), Vector3(-0.19, -0.06, 0.19), Vector3(-0.19, -0.1, 0.25)]), 0.02, "steel", 10, 0.04)
	k.tube(PackedVector3Array([Vector3(-0.36, -0.15, 0.2), Vector3(-0.075, -0.15, 0.2), Vector3(-0.075, -0.115, 0.25)]), 0.02, "steel", 10, 0.04)
	# drum
	k.lathe(PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.06, -0.165), Vector2(0.1, -0.135), Vector2(0.105, -0.12), Vector2(0.105, 0.12), Vector2(0.1, 0.135), Vector2(0.06, 0.165), Vector2(0.0, 0.17)]), Vector3(0.2, -0.02, 0.19), "paint_teal", Vector3(0, 0, 90), 28)
	for x in [0.09, 0.31]: k.pipe_ring(0.112, 0.1, 0.024, Vector3(x, -0.02, 0.19), "steel", Vector3(0, 0, 90), 28); k.box(Vector3(0.03, 0.2, 0.1), Vector3(x, -0.04, 0.09), "steel_dark", 0.004)
	k.tube(PackedVector3Array([Vector3(-0.133, 0.245, 0.24), Vector3(-0.133, 0.265, 0.18), Vector3(0.06, 0.2, 0.17), Vector3(0.06, 0.05, 0.17)]), 0.02, "steel", 10, 0.05)
	k.box(Vector3(0.15, 0.15, 0.13), Vector3(0.18, 0.15, 0.265), "paint_dark", 0.012); k.cyl(0.02, 0.08, Vector3(0.18, 0.09, 0.22), "brass", Vector3.ZERO, 8, 0.0)
	# ratio scale
	k.box(Vector3(0.62, 0.1, 0.14), Vector3(0.0, -0.215, 0.26), "paint_white", 0.012)
	k.box(Vector3(0.3, 0.008, 0.004), Vector3(0.12, -0.215, 0.331), "black", 0.0)
	for i in 11: d.box(Vector3(0.003, 0.022 if i % 5 == 0 else 0.012, 0.002), Vector3(0.024 * i, -0.243, 0.331), "black", 0.0)
	B.text(d, "A", Vector3(-0.03, -0.215, 0.3305), 0.022); B.text(d, "B", Vector3(0.275, -0.215, 0.3305), 0.022)
	B.plate(d, "GAS MIXER", Vector3(-0.155, -0.215, 0.331), 0.02)
	B.ports(k, def, {"a": 0.02, "b": 0.02, "out": 0.05, "power": 0.03})
