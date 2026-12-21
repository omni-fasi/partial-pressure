extends DeviceVisual
## Finned coil on the left, fan on the right, compressor pot and copper lines below.
const B := preload("res://art/devices/lib_b.gd")
var _fan: B.Rotor
var _lamp: DevLamp
var _temp: DevDial

func build() -> void:
	B.parts(self, "chiller", _make)
	_fan = B.fan(self, Vector3(0.24, 0.05, 0.29), 0.185, Vector3.ZERO, 5); _lamp = B.lamp(self, Vector3(-0.1, -0.265, 0.361)); _temp = B.dial(self, Vector3(-0.02, -0.255, 0.36), 0.05, "°C", 0.85)

func refresh(dt: float) -> void:
	_fan.spin(24.0 * B.effort(device), dt); B.follow(_lamp, device, dt)
	if device: var r := device.room(); B.aim(_temp, (r.temp - Defs.ZERO_C) / 50.0 if r else 0.0, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.96, 0.68, 0.03), Vector3(0, 0, 0.015), "paint_dark", 0.008); B.bolt_rect(d, Vector2(0.92, 0.64), 4, 3, Vector3(0, 0, 0.03), 0.01)
	k.box(Vector3(0.94, 0.5, 0.24), Vector3(0, 0.075, 0.15), "paint_white", 0.02)
	# coil: fins with copper hairpins at the ends
	k.box(Vector3(0.42, 0.42, 0.06), Vector3(-0.225, 0.075, 0.27), "black", 0.0); DevKit.fins(k, Vector2(0.4, 0.4), 0.075, 30, Vector3(-0.225, 0.075, 0.265), Vector3.ZERO, "steel", 0.004)
	DevKit.frame(k, Vector2(0.46, 0.46), Vector3(-0.225, 0.075, 0.27), Vector3.ZERO, 0.025, 0.085, "paint_white")
	for i in 4: k.tube(PackedVector3Array([Vector3(-0.41, 0.2 - 0.085 * i, 0.352), Vector3(-0.04, 0.2 - 0.085 * i, 0.352)]), 0.008, "copper", 6, 0.0)
	# fan
	k.lathe(PackedVector2Array([Vector2(0.225, 0.26), Vector2(0.222, 0.33), Vector2(0.23, 0.345), Vector2(0.215, 0.355), Vector2(0.2, 0.345), Vector2(0.195, 0.262), Vector2(0.0, 0.262)]), Vector3(0.24, 0.05, 0), "paint_teal", Vector3(90, 0, 0), 32); k.cyl(0.194, 0.003, Vector3(0.24, 0.05, 0.265), "black", Vector3(90, 0, 0), 24, 0.0)
	B.guard(k, Vector3(0.24, 0.05, 0.352), 0.2, "steel", Vector3.ZERO, 5, 0.004)
	# compressor pot and copper runs
	k.lathe(PackedVector2Array([Vector2(0.0, -0.12), Vector2(0.06, -0.115), Vector2(0.082, -0.09), Vector2(0.082, 0.0), Vector2(0.088, 0.002), Vector2(0.088, 0.014), Vector2(0.082, 0.016), Vector2(0.082, 0.08), Vector2(0.055, 0.112), Vector2(0.0, 0.12)]), Vector3(-0.33, -0.25, 0.2), "black", Vector3(0, 0, 90), 24)
	k.tube(PackedVector3Array([Vector3(-0.28, -0.18, 0.2), Vector3(-0.28, -0.12, 0.2), Vector3(-0.28, -0.12, 0.3)]), 0.012, "copper", 8, 0.03)
	k.tube(PackedVector3Array([Vector3(-0.21, -0.25, 0.2), Vector3(-0.16, -0.25, 0.2), Vector3(-0.16, -0.32, 0.2), Vector3(0.42, -0.32, 0.2), Vector3(0.42, -0.14, 0.2)]), 0.012, "copper", 8, 0.04)
	k.tube(PackedVector3Array([Vector3(0.36, -0.14, 0.24), Vector3(0.36, -0.28, 0.24), Vector3(0.12, -0.28, 0.24), Vector3(0.12, -0.18, 0.24)]), 0.02, "insulation", 8, 0.04)
	k.box(Vector3(0.24, 0.16, 0.16), Vector3(-0.04, -0.255, 0.28), "paint_dark", 0.01); B.plate(d, "HEAT PUMP", Vector3(-0.24, -0.13, 0.272), 0.0145)
	k.box(Vector3(0.9, 0.02, 0.2), Vector3(0, -0.34, 0.12), "paint_dark", 0.004)
	B.ports(k, def, {"power": 0.0})
