extends DeviceVisual
## Quarter-turn ball valve. The lever lies along the pipe when open and across it when shut.
const B := preload("res://art/devices/lib_b.gd")
var _lever: Node3D

func build() -> void:
	B.parts(self, "gas_valve", _make)
	_lever = B.part(self, "gas_valve_lever", func(k: MeshKit) -> void:
		k.cyl(0.028, 0.03, Vector3(0, 0, 0.005), "steel", Vector3(90, 0, 0), 6, 0.004).cyl(0.014, 0.045, Vector3(0, 0, 0.01), "steel_dark", Vector3(90, 0, 0), 6, 0.003)
		B.prism(k, PackedVector2Array([Vector2(-0.03, -0.024), Vector2(0.03, -0.022), Vector2(0.16, -0.015), Vector2(0.17, 0.0), Vector2(0.16, 0.015), Vector2(0.03, 0.022), Vector2(-0.03, 0.024)]), 0.012, Vector3(0, 0, 0.0), "steel", Vector3.ZERO, 0.002)
		k.capsule(0.019, 0.125, Vector3(0.118, 0, 0.004), "paint_orange", Vector3(0, 0, 90), 12), Vector3(0, 0, 0.255))
	_lever.rotation.z = deg_to_rad(180.0)

func refresh(dt: float) -> void:
	var open := device == null or (B.value(device, ["open", "opening"], 1.0) > 0.5 and device.on)
	_lever.rotation.z = lerpf(_lever.rotation.z, PI if open else PI * 0.5, 1.0 - exp(-9.0 * dt))

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.2, 0.3, 0.018), Vector3(0, 0, 0.009), "paint_dark", 0.005)
	B.bolt_rect(d, Vector2(0.16, 0.26), 2, 2, Vector3(0, 0, 0.018), 0.011)
	for x in [-0.055, 0.055]: k.box(Vector3(0.02, 0.09, 0.08), Vector3(x, 0, 0.05), "steel_dark", 0.004)
	# body: ball housing between two bolted flanges
	k.lathe(PackedVector2Array([Vector2(0.05, -0.12), Vector2(0.05, -0.085), Vector2(0.07, -0.07), Vector2(0.084, -0.03), Vector2(0.086, 0.0), Vector2(0.084, 0.03), Vector2(0.07, 0.07), Vector2(0.05, 0.085), Vector2(0.05, 0.12)]), Vector3(0, 0, 0.12), "paint_white", Vector3(0, 0, 90), 24, true)
	for s in [-1.0, 1.0]:
		k.cyl(0.075, 0.018, Vector3(0.118 * s, 0, 0.12), "paint_white", Vector3(0, 0, 90), 20, 0.004)
		B.bolt_ring(d, B.along(Vector3(0.109 * s, 0, 0.12), Vector3(-s, 0, 0)), 0.058, 6, 0.008)
	k.cyl(0.05, 0.05, Vector3(0, 0, 0.205), "paint_white", Vector3(90, 0, 0), 20, 0.006)
	k.box(Vector3(0.1, 0.1, 0.014), Vector3(0, 0, 0.232), "steel", 0.003)
	B.bolt_rect(d, Vector2(0.078, 0.078), 2, 2, Vector3(0, 0, 0.239), 0.007)
	k.cyl(0.013, 0.03, Vector3(0, 0, 0.245), "brass", Vector3(90, 0, 0), 8, 0.0)
	B.plate(d, "OPEN", Vector3(-0.115, 0.065, 0.14), 0.014, Vector3(-30, 0, 0))
	B.plate(d, "SHUT", Vector3(0.0, 0.135, 0.018), 0.014, Vector3.ZERO, B.red())
	B.ports(k, def, {"a": 0.04, "b": 0.04})
