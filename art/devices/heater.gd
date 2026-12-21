extends DeviceVisual
## Cast radiator with glowing rods behind the bars and a thermostat knob.
const B := preload("res://art/devices/lib_b.gd")
var _rods: StandardMaterial3D
var _lamp: DevLamp
var _knob: MeshInstance3D
var _temp: DevDial

func build() -> void:
	B.parts(self, "heater", _make)
	_rods = B.own_glow(Color(1.0, 0.30, 0.06)); _rods.albedo_color = Color(0.25, 0.12, 0.08); _rods.emission_energy_multiplier = 2.0
	B.part(self, "heater_rods", func(k: MeshKit) -> void: for i in 3: k.cyl(0.012, 0.56, Vector3(-0.07, -0.13 + 0.13 * i, 0.105), "black", Vector3(0, 0, 90), 8, 0.0), Vector3.ZERO, Vector3.ZERO, false).material_override = _rods
	_temp = B.dial(self, Vector3(0.335, 0.15, 0.2), 0.055, "°C", 0.85, Vector3.ZERO, 0.5); _lamp = B.lamp(self, Vector3(0.335, 0.045, 0.2))
	_knob = B.part(self, "heater_knob", func(k: MeshKit) -> void: DevKit.knob(k, 0.036, Vector3.ZERO, Vector3.ZERO, "paint_orange", 0.0), Vector3(0.335, -0.07, 0.2), Vector3.ZERO, false)

func refresh(dt: float) -> void:
	var e := B.effort(device); B.follow(_lamp, device, dt)
	_rods.emission_energy_multiplier = lerpf(_rods.emission_energy_multiplier, 3.2 * e, 1.0 - exp(-0.9 * dt))
	if device == null: return
	var r := device.room(); B.aim(_temp, (r.temp - Defs.ZERO_C) / 50.0 if r else 0.0, dt)
	var set_ := B.value(device, ["target", "target_k", "temp", "target_c"], 293.0)
	if set_ > 150.0: set_ -= Defs.ZERO_C
	_knob.rotation.z = lerpf(_knob.rotation.z, -deg_to_rad(lerpf(-130.0, 130.0, clampf(set_ / 40.0, 0.0, 1.0))), 1.0 - exp(-6.0 * dt))

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.86, 0.56, 0.02), Vector3(0, 0, 0.01), "paint_dark", 0.005)
	k.quad(Vector2(0.62, 0.44), Vector3(-0.09, 0, 0.0215), Mats.tint("steel", Color(1.3, 1.2, 1.1)))                 # polished reflector
	# radiator columns between two headers
	for y in [-0.255, 0.255]: k.cyl(0.042, 0.66, Vector3(-0.09, y, 0.13), "paint_white", Vector3(0, 0, 90), 14, 0.012)
	for i in 11:
		var x := -0.39 + 0.06 * i
		k.box(Vector3(0.026, 0.46, 0.05), Vector3(x, 0, 0.17), "paint_white", 0.01)
	for y in [-0.255, 0.255]: for x in [-0.42, 0.24]: k.cyl(0.05, 0.022, Vector3(x, y, 0.13), "steel_dark", Vector3(0, 0, 90), 6, 0.004)
	for x in [-0.36, 0.18]: for y in [-0.2, 0.2]: k.box(Vector3(0.03, 0.04, 0.1), Vector3(x, y, 0.06), "steel_dark", 0.004)
	# control end
	k.box(Vector3(0.2, 0.56, 0.18), Vector3(0.335, 0, 0.11), "paint_dark", 0.014); B.bolt_rect(d, Vector2(0.165, 0.52), 2, 3, Vector3(0.335, 0, 0.2), 0.008)
	for i in 9: var a := deg_to_rad(-130.0 + 32.5 * i); d.box(Vector3(0.003, 0.01, 0.002), Vector3(0.335 + sin(a) * 0.05, -0.07 + cos(a) * 0.05, 0.201), "paint_white", 0.0, Vector3(0, 0, -rad_to_deg(a)))
	B.plate(d, "HEATER", Vector3(0.335, -0.175, 0.2), 0.02); B.plate(d, "HOT", Vector3(0.335, -0.225, 0.2), 0.013, Vector3.ZERO, B.red())
	k.tube(PackedVector3Array([Vector3(-0.41, 0, 0.1), Vector3(-0.4, 0.0, 0.05), Vector3(-0.38, 0.215, 0.04), Vector3(0.25, 0.215, 0.05)]), 0.011, "rubber", 8, 0.03)
	B.ports(k, def, {"power": 0.0})
