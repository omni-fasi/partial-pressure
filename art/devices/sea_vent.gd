extends DeviceVisual
## Spring-loaded relief: a valve disc in a cage that lifts when gas goes overboard.
const B := preload("res://art/devices/lib_b.gd")
var _disc: MeshInstance3D
var _t := 0.0

func build() -> void:
	B.parts(self, "sea_vent", _make)
	_disc = B.part(self, "sea_vent_disc", func(k: MeshKit) -> void:
		k.lathe(PackedVector2Array([Vector2(0.075, -0.012), Vector2(0.085, 0.0), Vector2(0.06, 0.016), Vector2(0.018, 0.022), Vector2(0.014, 0.1), Vector2(0.0, 0.102)]), Vector3.ZERO, "paint_orange", Vector3(90, 0, 0), 24), Vector3(0, 0, 0.155), Vector3.ZERO, false)

func refresh(dt: float) -> void:
	var open := device != null and device.active
	_t = fmod(_t + dt * 40.0, TAU)                       # the disc chatters while it dumps
	_disc.position.z = lerpf(_disc.position.z, 0.182 + 0.004 * sin(_t) if open else 0.155, 1.0 - exp(-14.0 * dt))

func _make(k: MeshKit, d: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.19, 0.0), Vector2(0.19, 0.022), Vector2(0.18, 0.028), Vector2(0.125, 0.03), Vector2(0.115, 0.05), Vector2(0.112, 0.13), Vector2(0.125, 0.135), Vector2(0.125, 0.15), Vector2(0.088, 0.152), Vector2(0.08, 0.135), Vector2(0.0, 0.135)]), Vector3.ZERO, "paint_white", Vector3(90, 0, 0), 36)
	B.bolt_ring(d, B.along(Vector3(0, 0, 0.028), Vector3.BACK), 0.155, 8, 0.013)
	# cage and spring
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0; var p := Vector3(cos(a), sin(a), 0)
		k.tube(PackedVector3Array([p * 0.112 + Vector3(0, 0, 0.14), p * 0.112 + Vector3(0, 0, 0.27), p * 0.03 + Vector3(0, 0, 0.285)]), 0.009, "steel", 8, 0.05)
	k.cyl(0.036, 0.024, Vector3(0, 0, 0.283), "steel", Vector3(90, 0, 0), 6, 0.004)
	var coil := PackedVector3Array()
	for i in 41: var a := TAU * i / 8.0; coil.append(Vector3(cos(a) * 0.03, sin(a) * 0.03, 0.18 + 0.09 * i / 40.0))
	k.tube(coil, 0.0045, "steel_dark", 6, 0.0)
	k.box(Vector3(0.09, 0.1, 0.08), Vector3(0, -0.13, 0.12), "paint_white", 0.014)
	B.plate(d, "OVERBOARD", Vector3(0, 0.155, 0.029), 0.014, Vector3.ZERO, B.red())
	B.ports(k, def, {"gas": 0.02})
