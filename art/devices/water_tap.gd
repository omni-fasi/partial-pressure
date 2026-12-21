extends DeviceVisual
## Small pressed-steel basin, gooseneck tap, tin mug on a hook.
const B := preload("res://art/devices/lib_b.gd")
var _handle: MeshInstance3D
var _stream: MeshInstance3D
var _t := 0.0

func build() -> void:
	B.parts(self, "water_tap", _make)
	_handle = B.part(self, "water_tap_handle", func(k: MeshKit) -> void: k.cyl(0.014, 0.02, Vector3.ZERO, "steel", Vector3.ZERO, 8, 0.002); k.box(Vector3(0.075, 0.012, 0.014), Vector3(0, 0.014, 0), B.blue(), 0.004), Vector3(0.0, 0.175, 0.07), Vector3.ZERO, false)
	_stream = B.part(self, "water_tap_stream", func(k: MeshKit) -> void: k.cyl(0.006, 0.15, Vector3.ZERO, Mats.tint("glass", Color(0.7, 0.92, 1.0, 0.5)), Vector3.ZERO, 8, 0.0), Vector3(0, 0.005, 0.2), Vector3.ZERO, false)
	_stream.visible = false

func refresh(dt: float) -> void:
	var open := device != null and device.active
	_stream.visible = open; _t = clampf(_t + (dt if open else -dt) * 5.0, 0.0, 1.0); _handle.rotation.y = _t * 1.4

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.38, 0.56, 0.018), Vector3(0, 0.02, 0.009), "paint_white", 0.005); B.bolt_rect(d, Vector2(0.34, 0.51), 2, 3, Vector3(0, 0.02, 0.018), 0.008)
	# basin: sloped front, open top
	for s in [-1.0, 1.0]: B.prism(k, PackedVector2Array([Vector2(-0.018, -0.05), Vector2(-0.018, -0.2), Vector2(-0.2, -0.2), Vector2(-0.325, -0.06), Vector2(-0.325, -0.05)]), 0.008, Vector3(0.18 * s, 0, 0), "steel", Vector3(0, 90, 0), 0.0)
	k.box(Vector3(0.36, 0.008, 0.19), Vector3(0, -0.196, 0.11), "steel", 0.0); k.box(Vector3(0.36, 0.008, 0.188), Vector3(0, -0.13, 0.262), "steel", 0.0, Vector3(-48.2, 0, 0))
	k.tube(PackedVector3Array([Vector3(-0.182, -0.05, 0.02), Vector3(-0.182, -0.05, 0.328), Vector3(0.182, -0.05, 0.328), Vector3(0.182, -0.05, 0.02)]), 0.011, "steel", 8, 0.03)
	k.cyl(0.028, 0.004, Vector3(0, -0.19, 0.13), "black", Vector3.ZERO, 14, 0.0); k.ring(0.03, 0.004, Vector3(0, -0.19, 0.13), "brass", Vector3.ZERO, 16, 5)
	# tap
	k.box(Vector3(0.14, 0.05, 0.05), Vector3(0, 0.1, 0.045), "brass", 0.01); k.cyl(0.02, 0.09, Vector3(0, 0.13, 0.07), "brass", Vector3.ZERO, 12, 0.004)
	k.tube(PackedVector3Array([Vector3(0, 0.1, 0.06), Vector3(0, 0.1, 0.11), Vector3(0, 0.22, 0.13), Vector3(0, 0.22, 0.2), Vector3(0, 0.09, 0.2)]), 0.013, "steel", 10, 0.06); k.cyl(0.017, 0.022, Vector3(0, 0.085, 0.2), "brass", Vector3.ZERO, 10, 0.003)
	for s in [-1.0, 1.0]: k.cyl(0.018, 0.03, Vector3(0.055 * s, 0.1, 0.025), "brass", Vector3(90, 0, 0), 6, 0.003)
	# mug
	k.tube(PackedVector3Array([Vector3(0.135, 0.2, 0.018), Vector3(0.135, 0.2, 0.05), Vector3(0.135, 0.215, 0.055)]), 0.004, "steel", 6, 0.01)
	k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.034, 0.07), Vector2(0.036, 0.072), Vector2(0.031, 0.07), Vector2(0.028, 0.006), Vector2(0.0, 0.006)]), Vector3(0.135, 0.125, 0.062), "paint_orange", Vector3(0, 0, 0), 18); k.tube(PackedVector3Array([Vector3(0.135, 0.185, 0.095), Vector3(0.135, 0.19, 0.12), Vector3(0.135, 0.145, 0.12), Vector3(0.135, 0.14, 0.095)]), 0.004, "paint_orange", 6, 0.012)
	B.plate(d, "DRINKING WATER", Vector3(-0.055, 0.255, 0.019), 0.015, Vector3.ZERO, B.teal())
	# trap and supply underneath
	k.tube(PackedVector3Array([Vector3(0, -0.2, 0.1), Vector3(0, -0.26, 0.1)]), 0.03, "steel", 12, 0.0); k.box(Vector3(0.08, 0.05, 0.07), Vector3(0, -0.225, 0.075), "steel_dark", 0.008)
	B.ports(k, def, {"water": 0.0})
