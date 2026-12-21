extends MachineVisual
## A cast hood clamped over the vent: heat goes up through a ring of thermocouples, spent water leaves by the stack.
var ember: MeshInstance3D
var glow: OmniLight3D
var caught := 0.0                     ## 0..1 of the vent's heat

func build() -> void:
	DevKit.add(self, "thermo_vent", _model); ember = DevKit.add(self, "thermo_ember", func(k: MeshKit) -> void: k.cyl(0.78, 0.02, Vector3(0, 0.10, 0), DevGlow.mat(), Vector3.ZERO, 24, 0.0); k.cyl(0.24, 0.02, Vector3(0, 2.40, 0), DevGlow.mat(), Vector3.ZERO, 18, 0.0), Vector3.ZERO, Vector3.ZERO, false)
	glow = OmniLight3D.new(); glow.position = Vector3(0, 0.28, 0); glow.omni_range = 2.2; glow.light_color = Color(1.0, 0.42, 0.14); glow.distance_fade_enabled = true; glow.distance_fade_begin = 25.0; glow.distance_fade_length = 8.0; add_child(glow)
	dial(0.080, Vector3(-0.13, 1.40, 0.93), Vector3.ZERO, "°C", 0.85).times(100); dial(0.080, Vector3(0.07, 1.40, 0.93), Vector3.ZERO, "kW", 0.85).times(3); lamp(0.018, Vector3(0.200, 1.40, 0.93)); settle()

func _model(k: MeshKit) -> void:
	for i in 6:                                               # clawed feet reaching over the vent rim
		var a := TAU * (i + 0.5) / 6.0; var d := Vector3(sin(a), 0, cos(a))
		k.tube(PackedVector3Array([d * 0.78 + Vector3(0, 0.62, 0), d * 1.02 + Vector3(0, 0.50, 0), d * 1.02 + Vector3(0, 0.05, 0)]), 0.050, "steel_dark", 10, 0.14); k.cyl(0.125, 0.05, d * 1.02 + Vector3(0, 0.025, 0), "steel", Vector3.ZERO, 14, 0.01)
	# hood
	k.lathe(PackedVector2Array([Vector2(0.90, 0.30), Vector2(0.98, 0.30), Vector2(0.98, 0.40), Vector2(0.90, 0.44), Vector2(0.84, 0.62), Vector2(0.62, 0.92), Vector2(0.56, 1.00)]), Vector3.ZERO, "paint_grey", Vector3.ZERO, 36)
	k.lathe(PackedVector2Array([Vector2(0.52, 1.00), Vector2(0.80, 0.60), Vector2(0.88, 0.30)]), Vector3.ZERO, "black", Vector3.ZERO, 24)
	k.lathe(PackedVector2Array([Vector2(0.984, 0.305), Vector2(0.984, 0.395)]), Vector3.ZERO, "hazard", Vector3.ZERO, 36)
	for i in 12: var a := TAU * i / 12.0; k.box(Vector3(0.022, 0.40, 0.05), Vector3(sin(a) * 0.76, 0.70, cos(a) * 0.76), "paint_grey", 0.0, Vector3(-39, rad_to_deg(a), 0))
	# thermocouple drum: finned segments between two flanges
	k.cyl(0.70, 0.07, Vector3(0, 1.03, 0), "steel", Vector3.ZERO, 36, 0.012); k.cyl(0.70, 0.07, Vector3(0, 1.73, 0), "steel", Vector3.ZERO, 36, 0.012); k.cyl(0.44, 0.64, Vector3(0, 1.38, 0), "copper", Vector3.ZERO, 24, 0.0)
	for i in 24:
		var a := TAU * i / 24.0
		if i % 24 in [23, 0, 1]: continue                      # room for the instrument box
		k.box(Vector3(0.020, 0.60, 0.24), Vector3(sin(a) * 0.55, 1.38, cos(a) * 0.55), "steel_dark" if i % 4 else "paint_orange", 0.0, Vector3(0, rad_to_deg(a), 0))
	for y in [1.22, 1.54]: k.ring(0.60, 0.014, Vector3(0, y, 0), "copper", Vector3.ZERO, 32, 6)
	for i in 12: var a := TAU * (i + 0.5) / 12.0; for y in [1.07, 1.77]: k.cyl(0.018, 0.025, Vector3(sin(a) * 0.645, y, cos(a) * 0.645), "steel_dark", Vector3.ZERO, 6, 0.0)
	# steam dome and stack
	k.lathe(PackedVector2Array([Vector2(0.62, 1.765), Vector2(0.60, 1.84), Vector2(0.50, 1.95), Vector2(0.36, 2.02), Vector2(0.28, 2.05), Vector2(0.255, 2.10), Vector2(0.255, 2.36)]), Vector3.ZERO, "insulation", Vector3.ZERO, 32, true)
	for y in [2.13, 2.26]: k.ring(0.258, 0.008, Vector3(0, y, 0), "steel", Vector3.ZERO, 24, 5)
	k.pipe_ring(0.30, 0.235, 0.09, Vector3(0, 2.40, 0), "steel_dark", Vector3.ZERO, 24)
	for i in 4: var a := TAU * i / 4.0 + 0.4; k.box(Vector3(0.012, 0.16, 0.012), Vector3(sin(a) * 0.27, 2.50, cos(a) * 0.27), "steel", 0.0)
	k.cyl(0.33, 0.025, Vector3(0, 2.585, 0), "paint_orange", Vector3.ZERO, 24, 0.008, 0.10)
	# condensate loops
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.45, 1.93, -0.15), Vector3(s * 0.86, 1.93, -0.28), Vector3(s * 0.86, 0.95, -0.28), Vector3(s * 0.70, 0.76, -0.22)]), 0.055, "insulation", 12, 0.16)
		for y in [1.70, 1.20]: k.cyl(0.064, 0.02, Vector3(s * 0.86, y, -0.28), "steel", Vector3.ZERO, 14, 0.0)
		DevKit.wheel(k, 0.085, Vector3(s * 0.915, 1.45, -0.28), Vector3(0, s * 90, 0), "paint_red", 5, 0.05)
	# instruments on two brackets off the drum flange
	k.box(Vector3(0.52, 0.36, 0.20), Vector3(0, 1.36, 0.83), "paint_white", 0.02); DevKit.bolt_frame(k, Vector2(0.47, 0.31), 3, 3, Vector3(0, 1.36, 0.93), Vector3.ZERO, 0.008)
	for s in [-1.0, 1.0]: k.box(Vector3(0.05, 0.05, 0.30), Vector3(s * 0.18, 1.24, 0.66), "steel_dark", 0.006); k.box(Vector3(0.05, 0.05, 0.30), Vector3(s * 0.18, 1.48, 0.66), "steel_dark", 0.006)
	DevKit.plate(k, "VENT GENERATOR 12 kW", Vector3(0, 1.255, 0.93), Vector3.ZERO, 0.038)
	for a in [-48.0, 48.0]: DevKit.text(k, "HOT SURFACE", Vector3(sin(deg_to_rad(a)) * 0.745, 0.775, cos(deg_to_rad(a)) * 0.745), Vector3(-37, a, 0), 0.10, DevKit.CHALK)
	k.tube(PackedVector3Array([Vector3(0.20, 1.20, 0.80), Vector3(0.20, 1.06, 0.80), Vector3(0.62, 0.86, 0.62), Vector3(0.94, 0.52, 0.0), Vector3(0.80, 0.20, -0.75), Vector3(0.20, 0.30, -0.98), Vector3(0, 0.30, -1.0)]), 0.028, "rubber", 8, 0.14)
	k.box(Vector3(0.20, 0.42, 0.12), Vector3(0, 0.21, -1.08), "paint_white", 0.015); DevKit.ports(k, def, 0.05)

func draw() -> void:
	var out := num("output", 8600.0) / 15000.0; caught = clampf(num("heat", 80.0) * 0.01, 0.0, 1.0)
	dials[0].value = (20.0 + 340.0 * caught) / 500.0; dials[1].value = clampf(out, 0.0, 1.04)
func animate(_dt: float) -> void:
	DevGlow.put(ember, DevGlow.heat(0.35), 0.10 + 1.7 * act * caught, 1.0, Color(0.05, 0.04, 0.035)); glow.light_energy = act * (1.3 + 0.12 * sin(Time.get_ticks_msec() * 0.004)); glow.visible = act > 0.02
