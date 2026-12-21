extends DeviceVisual
## Square casting with a deep round shroud and a visible fan. Blows out of the pipe or sucks into it.
const B := preload("res://art/devices/lib_b.gd")
var _fan: B.Rotor
var _lamp: DevLamp
var _bar: DevDial

func build() -> void:
	B.parts(self, "room_vent", _make)
	_fan = B.fan(self, Vector3(0, -0.02, 0.2), 0.195, Vector3.ZERO, 7)
	_lamp = B.lamp(self, Vector3(-0.222, 0.235, 0.16), 0.015)
	_bar = B.dial(self, Vector3(0.235, 0.235, 0.165), 0.042, "bar")

func refresh(dt: float) -> void:
	var way := -1.0 if device and device.settings.get("mode", "") == "Empty room" else 1.0
	_fan.spin(28.0 * B.effort(device) * way, dt); B.follow(_lamp, device, dt)
	if device: B.aim(_bar, B.press(device.net_named("gas"), 20000.0), dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.6, 0.6, 0.03), Vector3(0, 0, 0.015), "paint_dark", 0.01)
	k.box(Vector3(0.56, 0.56, 0.14), Vector3(0, 0, 0.09), "paint_white", 0.03)
	B.bolt_rect(d, Vector2(0.5, 0.5), 4, 4, Vector3(0, 0, 0.16), 0.01)
	k.lathe(PackedVector2Array([Vector2(0.235, 0.15), Vector2(0.23, 0.17), Vector2(0.222, 0.27), Vector2(0.232, 0.285), Vector2(0.222, 0.296), Vector2(0.205, 0.285), Vector2(0.2, 0.165), Vector2(0.0, 0.165)]), Vector3(0, -0.02, 0), "paint_orange", Vector3(90, 0, 0), 36)
	k.cyl(0.199, 0.003, Vector3(0, -0.02, 0.167), "black", Vector3(90, 0, 0), 28, 0.0)
	B.guard(k, Vector3(0, -0.02, 0.286), 0.208, "steel", Vector3.ZERO, 5, 0.004)
	B.plate(d, "ACTIVE VENT", Vector3(0, 0.247, 0.161), 0.018)
	B.text(d, "AIR", Vector3(-0.235, -0.245, 0.161), 0.022); B.text(d, "KEEP CLEAR", Vector3(0.195, -0.248, 0.161), 0.014)
	B.ports(k, def, {"power": 0.02, "gas": 0.02})
