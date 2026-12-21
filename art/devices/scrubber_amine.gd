extends DeviceVisual
## Absorber column with a roof fan, lagged stripper column with a glowing reboiler coil, solvent pump between them.
const B := preload("res://art/devices/lib_b.gd")
var _fan: B.Rotor
var _amine: B.Glass
var _co2: DevDial
var _hot: DevDial
var _lamp: DevLamp
var _coil: StandardMaterial3D

func build() -> void:
	B.parts(self, "scrubber_amine", _make)
	_fan = B.fan(self, Vector3(-0.28, 1.86, 0.02), 0.17, Vector3(-90, 0, 0), 7)
	_amine = B.glass(self, Vector3(0.02, 0.72, 0.27), 0.03, 0.34, Color(0.85, 0.50, 0.10), {"cell": 0.012, "glow": 0.25})
	_amine.put(0.7, 0.5)
	_co2 = B.dial(self, Vector3(0.0, 1.32, 0.27), 0.055, "CO2", 0.4, Vector3.ZERO, 0.2)
	_hot = B.dial(self, Vector3(0.0, 1.18, 0.27), 0.055, "hot", 0.9, Vector3.ZERO, 0.6)
	_lamp = B.lamp(self, Vector3(0.0, 1.43, 0.27))
	_coil = B.own_glow(Color(1.0, 0.32, 0.08)); _coil.emission_energy_multiplier = 1.2
	var c := B.part(self, "scrubber_amine_coil", func(k: MeshKit) -> void:
		for i in 5: k.ring(0.155, 0.013, Vector3(0, -0.08 + 0.04 * i, 0), "copper", Vector3.ZERO, 16, 5), Vector3(0.32, 0.36, 0.0), Vector3.ZERO, false)
	c.material_override = _coil

func refresh(dt: float) -> void:
	var e := B.effort(device)
	_fan.spin(22.0 * e, dt); _amine.put(0.7, e, dt); B.follow(_lamp, device, dt)
	_coil.emission_energy_multiplier = lerpf(_coil.emission_energy_multiplier, 2.2 * e, 1.0 - exp(-0.7 * dt))
	B.aim(_hot, e, dt * 0.2)
	if device: var r := device.room(); B.aim(_co2, r.partial(Defs.Gas.CO2) / 5.0 if r else 0.0, dt)

func _make(k: MeshKit, d: MeshKit) -> void:
	B.skid(k, 1.1, 0.8)
	# absorber: two bolted barrels
	var a := Vector3(-0.28, 0, 0.02)
	k.cyl(0.2, 0.8, a + Vector3(0, 0.55, 0), "paint_white", Vector3.ZERO, 24, 0.0).cyl(0.2, 0.66, a + Vector3(0, 1.36, 0), "paint_white", Vector3.ZERO, 24, 0.0)
	for y in [0.17, 0.98, 1.67]:
		k.cyl(0.235, 0.026, a + Vector3(0, y - 0.015, 0), "paint_white", Vector3.ZERO, 20, 0.0).cyl(0.235, 0.026, a + Vector3(0, y + 0.015, 0), "paint_teal", Vector3.ZERO, 20, 0.004)
		B.bolt_ring(d, Transform3D(Basis.IDENTITY, a + Vector3(0, y + 0.028, 0)), 0.219, 8, 0.012)
	k.lathe(PackedVector2Array([Vector2(0.2, 1.68), Vector2(0.2, 1.88), Vector2(0.212, 1.9), Vector2(0.205, 1.915), Vector2(0.185, 1.9), Vector2(0.18, 1.8), Vector2(0.0, 1.8)]), a, "paint_dark", Vector3.ZERO, 24)
	B.guard(k, a + Vector3(0, 1.905, 0), 0.185, "steel", Vector3(-90, 0, 0), 3, 0.004)
	for i in 10:                                      # clean air slots round the foot
		var t := TAU * i / 10.0; k.box(Vector3(0.05, 0.1, 0.012), a + Vector3(sin(t) * 0.197, 0.3, cos(t) * 0.197), "black", 0.0, Vector3(0, rad_to_deg(t), 0))
	DevKit.round_cover(k, 0.085, a + Vector3(0, 0.62, 0.19), Vector3.ZERO, "paint_white", 6)
	B.text(d, "ABSORBER", a + Vector3(0, 0.80, 0.2005), 0.026)
	# stripper: lagged, banded, domed
	var s := Vector3(0.32, 0, 0.0)
	k.cyl(0.175, 0.05, s + Vector3(0, 0.125, 0), "steel_dark", Vector3.ZERO, 24, 0.006).cyl(0.13, 0.36, s + Vector3(0, 0.32, 0), "steel", Vector3.ZERO, 24, 0.0)
	k.cyl(0.165, 0.82, s + Vector3(0, 0.92, 0), "insulation", Vector3.ZERO, 22, 0.012)
	for y in [0.55, 0.82, 1.09, 1.3]: k.pipe_ring(0.169, 0.16, 0.022, s + Vector3(0, y, 0), "steel", Vector3.ZERO, 18)
	k.lathe(PackedVector2Array([Vector2(0.18, 1.33), Vector2(0.18, 1.36), Vector2(0.15, 1.37), Vector2(0.13, 1.44), Vector2(0.08, 1.49), Vector2(0.045, 1.5), Vector2(0.045, 1.58)]), s, "steel", Vector3.ZERO, 24)
	B.bolt_ring(d, Transform3D(Basis.IDENTITY, s + Vector3(0, 1.36, 0)), 0.162, 8, 0.01)
	k.cyl(0.07, 0.24, s + Vector3(0, 1.7, 0), "paint_teal", Vector3.ZERO, 20, 0.01)                             # condenser
	for i in 6: k.cyl(0.09, 0.006, s + Vector3(0, 1.61 + 0.035 * i, 0), "steel", Vector3.ZERO, 14, 0.0)
	k.tube(PackedVector3Array([s + Vector3(0, 1.8, 0), s + Vector3(0, 1.88, 0), Vector3(0.47, 1.88, -0.1), Vector3(0.47, 1.0, -0.2), Vector3(0.47, 0.5, -0.2), Vector3(0.47, 0.5, 0.0), Vector3(0.5, 0.5, 0.0)]), 0.022, "steel", 7, 0.08)
	k.box(Vector3(0.1, 0.17, 0.05), s + Vector3(0, 0.34, 0.165), "paint_dark", 0.006); B.plate(d, "HOT", s + Vector3(0, 0.36, 0.19), 0.022, Vector3.ZERO, B.red())
	# solvent circuit: hot leg lagged, cold leg bare
	k.tube(PackedVector3Array([a + Vector3(0, 0.22, 0.2), Vector3(-0.28, 0.22, 0.32), Vector3(-0.1, 0.22, 0.32), Vector3(-0.02, 0.22, 0.24)]), 0.022, "steel", 7, 0.05)
	k.tube(PackedVector3Array([Vector3(0.02, 0.3, 0.2), Vector3(0.02, 0.56, 0.27)]), 0.018, "steel", 8, 0.0)
	k.tube(PackedVector3Array([Vector3(0.02, 0.9, 0.27), Vector3(0.02, 1.0, 0.27), Vector3(0.1, 1.0, 0.1), Vector3(0.2, 1.0, 0.02)]), 0.018, "steel", 7, 0.05)
	k.tube(PackedVector3Array([Vector3(0.2, 0.6, -0.12), Vector3(0.0, 0.6, -0.2), Vector3(0.0, 1.55, -0.2), Vector3(-0.12, 1.55, -0.08)]), 0.034, "insulation", 9, 0.07)
	B.glass_ends(k, Vector3(0.02, 0.72, 0.27), 0.03, 0.34, "brass")
	B.motor(k, d, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.17)), 0.065, 0.2, "paint_orange", 9)
	# instrument board on a post
	k.box(Vector3(0.05, 1.42, 0.05), Vector3(0.0, 0.8, 0.12), "paint_dark", 0.004)
	k.box(Vector3(0.17, 0.4, 0.1), Vector3(0.0, 1.29, 0.22), "paint_dark", 0.01)
	B.plate(d, "AMINE", Vector3(0.0, 1.11, 0.27), 0.017)
	k.tube(PackedVector3Array([Vector3(0, 1.49, 0.2), Vector3(0, 1.6, 0.15), Vector3(0, 1.9, -0.1), Vector3(0, 1.9, -0.32)]), 0.016, "rubber", 6, 0.1)
	k.box(Vector3(0.5, 0.05, 0.05), Vector3(0.05, 1.9, -0.25), "paint_dark", 0.004); k.box(Vector3(0.05, 1.82, 0.05), Vector3(0.2, 1.0, -0.33), "paint_dark", 0.004); k.box(Vector3(0.05, 1.82, 0.05), Vector3(-0.2, 1.0, -0.33), "paint_dark", 0.004)
	B.ports(k, def, {"CO2": 0.02, "power": 0.05})
