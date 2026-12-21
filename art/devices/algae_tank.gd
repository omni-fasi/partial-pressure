extends DeviceVisual
## Tall green culture tank under a lamp hood, with a harvest drawer in the base.
const B := preload("res://art/devices/lib_b.gd")
const GREEN := Color(0.09, 0.33, 0.07)
var _panes: Array[B.Glass] = []
var _tubes: StandardMaterial3D
var _lamp: DevLamp
var _o2: DevDial
var _light: OmniLight3D

func build() -> void:
	B.parts(self, "algae_tank", _make)
	var look := {"cell": 0.034, "murk": 0.9, "glow": 0.26, "empty": Color(0.05, 0.08, 0.07)}
	_panes = [B.glass_pane(self, Vector3(0, 1.08, 0.262), Vector2(0.86, 1.22), GREEN, look), B.glass_pane(self, Vector3(0.462, 1.08, 0.0), Vector2(0.46, 1.22), GREEN, look, Vector3(0, 90, 0)), B.glass_pane(self, Vector3(-0.462, 1.08, 0.0), Vector2(0.46, 1.22), GREEN, look, Vector3(0, -90, 0))]
	for p in _panes: p.put(0.93, 0.45)
	_tubes = B.own_glow(Color(0.95, 1.0, 0.72)); _tubes.emission_energy_multiplier = 3.0
	B.part(self, "algae_tubes", func(k: MeshKit) -> void: k.box(Vector3(0.8, 0.02, 0.012), Vector3(0, 1.735, 0.275), "black", 0.004), Vector3.ZERO, Vector3.ZERO, false).material_override = _tubes
	_lamp = B.lamp(self, Vector3(0.4, 0.29, 0.281)); _o2 = B.dial(self, Vector3(0.3, 0.255, 0.281), 0.05, "O2", 1.0)
	_light = OmniLight3D.new(); _light.light_color = Color(0.55, 1.0, 0.45); _light.omni_range = 2.6; _light.light_energy = 0.4; _light.position = Vector3(0, 1.1, 0.6); add_child(_light)
	_light.distance_fade_enabled = true; _light.distance_fade_begin = 14.0; _light.distance_fade_length = 4.0

func refresh(dt: float) -> void:
	var e := B.effort(device); B.follow(_lamp, device, dt); B.aim(_o2, 0.2 + 0.6 * e, dt)
	for p in _panes: p.put(0.93, 0.06 + 0.4 * e, dt); p.thicken(B.value(device, ["culture"], 1.0))
	var lit := lerpf(_light.light_energy, 0.4 * clampf(e * 1.5, 0.0, 1.0), 1.0 - exp(-3.0 * dt)); _light.light_energy = lit; _light.visible = lit > 0.02; _tubes.emission_energy_multiplier = lit * 7.5

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(0.96, 0.06, 0.52), Vector3(0, 0.03, 0), "paint_dark", 0.0); k.box(Vector3(0.93, 0.38, 0.56), Vector3(0, 0.25, 0), "paint_white", 0.02)
	# back, corner posts, rims
	k.box(Vector3(0.94, 1.3, 0.03), Vector3(0, 1.08, -0.245), "paint_dark", 0.004)
	for x in [-0.465, 0.465]: for z in [-0.23, 0.25]: k.box(Vector3(0.055, 1.3, 0.055), Vector3(x, 1.08, z), "steel", 0.008)
	for y in [0.462, 1.7]: k.box(Vector3(0.99, 0.05, 0.56), Vector3(0, y, 0), "steel", 0.008)
	for y in [0.88, 1.28]: k.box(Vector3(0.9, 0.018, 0.012), Vector3(0, y, 0.274), "steel", 0.003)
	for x in [-0.465, 0.465]: for y in 5: DevKit.bolt(d, 0.009, Vector3(x, 0.55 + 0.265 * y, 0.278), "steel_dark")
	# lamp hood
	k.box(Vector3(1.0, 0.2, 0.58), Vector3(0, 1.82, 0), "paint_orange", 0.03); B.louvres(k, Vector2(0.5, 0.09), 4, Vector3(0, 1.84, 0.29), "paint_orange"); k.box(Vector3(0.6, 0.06, 0.3), Vector3(0, 1.94, -0.05), "paint_dark", 0.012)
	# harvest drawer and air pump
	k.box(Vector3(0.44, 0.22, 0.02), Vector3(-0.22, 0.255, 0.285), "paint_teal", 0.006); DevKit.handle(k, 0.18, Vector3(-0.22, 0.31, 0.295), Vector3.ZERO, "steel", 0.008, 0.02); B.plate(d, "HARVEST", Vector3(-0.22, 0.22, 0.295), 0.024)
	B.louvres(k, Vector2(0.2, 0.09), 3, Vector3(0.32, 0.145, 0.281), "paint_white"); B.plate(d, "ALGAE", Vector3(0.13, 0.35, 0.281), 0.018)
	k.tube(PackedVector3Array([Vector3(0.49, 0.42, -0.18), Vector3(0.49, 1.72, -0.24)]), 0.012, "rubber", 8, 0.0)
	k.tube(PackedVector3Array([Vector3(-0.44, 1.66, 0.2), Vector3(-0.3, 1.6, 0.2), Vector3(-0.3, 0.6, 0.2)]), 0.01, "steel", 6, 0.05)
	B.ports(k, def, {"power": 0.0, "water": 0.0})
