extends MachineVisual
## Arc furnace: brick-lined pot, three graphite electrodes on a copper yoke, a spout over the ingot moulds.
var melt: MeshInstance3D
var tips: MeshInstance3D
var ingots: MeshInstance3D
var arms: Node3D
var glow: OmniLight3D
var panel: DevScreen
var _hum := 0.0

func build() -> void:
	DevKit.add(self, "smelter", _model); arms = Node3D.new(); add_child(arms); DevKit.add(arms, "smelter_arms", _arms)
	melt = DevKit.add(self, "smelter_melt", _melt, Vector3.ZERO, Vector3.ZERO, false); tips = DevKit.add(arms, "smelter_tips", _tips, Vector3.ZERO, Vector3.ZERO, false); ingots = DevKit.add(self, "smelter_ingots", _ingots, Vector3.ZERO, Vector3.ZERO, false)
	glow = OmniLight3D.new(); glow.position = Vector3(-0.15, 0.95, 0.62); glow.omni_range = 4.0; glow.light_color = Color(1.0, 0.45, 0.16); glow.distance_fade_enabled = true; glow.distance_fade_begin = 25.0; glow.distance_fade_length = 8.0; add_child(glow)
	panel = screen(Vector2(0.20, 0.13), 11, 5, Vector3(0.625, 1.24, 0.5195), Vector3(0, 0, 0)); dial(0.055, Vector3(0.625, 1.395, 0.502), Vector3.ZERO, "°C", 0.88).times(400); lamp(0.014, Vector3(0.72, 1.10, 0.502)); settle()

func _model(k: MeshKit) -> void:
	var c := Vector3(-0.15, 0, -0.02)
	k.box(Vector3(1.56, 0.07, 1.14), Vector3(0, 0.035, 0), "steel_dark", 0.01); DevKit.hazard(k, Vector2(1.52, 0.05), Vector3(0, 0.037, 0.571)); for s in [-1.0, 1.0]: DevKit.hazard(k, Vector2(1.08, 0.05), Vector3(s * 0.781, 0.037, 0), Vector3(0, s * 90, 0))
	# cradle and pot
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.66, 0.34), c + Vector3(s * 0.585, 0.40, 0), "paint_orange", 0.012); k.box(Vector3(0.05, 0.10, 0.62), c + Vector3(s * 0.585, 0.12, 0), "paint_orange", 0.010); k.cyl(0.11, 0.10, c + Vector3(s * 0.60, 0.74, 0), "steel", Vector3(0, 0, 90), 20, 0.010); k.cyl(0.06, 0.13, c + Vector3(s * 0.60, 0.74, 0), "steel_dark", Vector3(0, 0, 90), 14, 0.006)
	k.lathe(PackedVector2Array([Vector2(0, 0.24), Vector2(0.30, 0.24), Vector2(0.44, 0.31), Vector2(0.515, 0.44), Vector2(0.53, 0.60), Vector2(0.53, 1.06), Vector2(0.50, 1.075), Vector2(0.45, 1.075), Vector2(0.43, 1.00)]), c, "steel_dark", Vector3.ZERO, 36)
	for y in [0.62, 0.86]: k.pipe_ring(0.555, 0.52, 0.055, c + Vector3(0, y, 0), "rust", Vector3.ZERO, 36); for i in 14: var a := TAU * i / 14.0; k.cyl(0.013, 0.025, c + Vector3(sin(a) * 0.558, y, cos(a) * 0.558), "steel", Vector3(90, rad_to_deg(a), 0), 6, 0.0)
	# lid with three collars
	k.lathe(PackedVector2Array([Vector2(0.545, 1.09), Vector2(0.55, 1.15), Vector2(0.50, 1.22), Vector2(0.34, 1.29), Vector2(0, 1.32)]), c, "paint_grey", Vector3.ZERO, 36, true); k.cyl(0.548, 0.022, c + Vector3(0, 1.085, 0), "insulation", Vector3.ZERO, 32, 0.0)
	for i in 3: var a := TAU * i / 3.0; k.cyl(0.088, 0.085, c + Vector3(sin(a) * 0.19, 1.315, cos(a) * 0.19), "ceramic", Vector3.ZERO, 18, 0.010)
	# slag door frame and spout
	k.box(Vector3(0.40, 0.30, 0.09), c + Vector3(0, 0.93, 0.515), "steel_dark", 0.014); k.box(Vector3(0.045, 0.24, 0.14), c + Vector3(-0.18, 0.92, 0.54), "paint_grey", 0.01); k.box(Vector3(0.045, 0.24, 0.14), c + Vector3(0.18, 0.92, 0.54), "paint_grey", 0.01); k.box(Vector3(0.40, 0.05, 0.15), c + Vector3(0, 1.055, 0.54), "paint_grey", 0.01)
	k.box(Vector3(0.26, 0.035, 0.18), c + Vector3(0, 0.80, 0.515), "steel_dark", 0.008, Vector3(28, 0, 0)); for s in [-1.0, 1.0]: k.box(Vector3(0.03, 0.10, 0.19), c + Vector3(s * 0.13, 0.825, 0.520), "steel_dark", 0.006, Vector3(28, 0, 0))
	# mould tray on rails
	k.box(Vector3(0.80, 0.05, 0.36), c + Vector3(0, 0.13, 0.40), "rust", 0.006); for s in [-1.0, 1.0]: k.box(Vector3(0.80, 0.075, 0.025), c + Vector3(0, 0.185, 0.40 + s * 0.168), "steel_dark", 0.004)
	for i in 5: k.box(Vector3(0.025, 0.075, 0.33), c + Vector3(-0.39 + i * 0.195, 0.185, 0.40), "steel_dark", 0.004)
	# electrode mast at the back
	k.box(Vector3(0.14, 1.88, 0.14), c + Vector3(-0.36, 1.0, -0.47), "paint_orange", 0.014); k.box(Vector3(0.06, 1.50, 0.03), c + Vector3(-0.36, 1.10, -0.385), "steel", 0.0); k.cyl(0.055, 0.12, c + Vector3(-0.36, 1.92, -0.47), "steel_dark", Vector3(90, 0, 0), 14, 0.006)
	k.box(Vector3(0.50, 1.30, 0.24), Vector3(0.40, 0.72, -0.44), "paint_green", 0.018); DevKit.fins(k, Vector2(0.40, 0.70), 0.05, 10, Vector3(0.40, 0.70, -0.32), Vector3.ZERO, "paint_green"); DevKit.grille(k, Vector2(0.22, 0.50), Vector3(0.651, 0.80, -0.44), Vector3(0, 90, 0), 10)
	k.box(Vector3(0.24, 0.36, 0.16), Vector3(0, 1.78, -0.49), "paint_white", 0.014); k.box(Vector3(0.12, 0.52, 0.12), Vector3(0.12, 1.50, -0.47), "paint_white", 0.01)
	# control pedestal
	k.box(Vector3(0.07, 1.06, 0.07), Vector3(0.625, 0.58, 0.42), "steel_dark", 0.006); k.box(Vector3(0.28, 0.48, 0.16), Vector3(0.625, 1.27, 0.42), "paint_white", 0.016); DevKit.frame(k, Vector2(0.23, 0.16), Vector3(0.625, 1.24, 0.50), Vector3.ZERO, 0.015, 0.022, "black"); DevKit.bolt_frame(k, Vector2(0.25, 0.45), 2, 2, Vector3(0.625, 1.27, 0.50), Vector3.ZERO, 0.007)
	DevKit.knob(k, 0.020, Vector3(0.55, 1.10, 0.50)); DevKit.knob(k, 0.020, Vector3(0.625, 1.10, 0.50), Vector3.ZERO, "paint_red", -40); DevKit.plate(k, "ARC SMELTER", Vector3(0.40, 1.28, -0.32), Vector3.ZERO, 0.05); DevKit.text(k, "MOLTEN METAL", c + Vector3(0, 1.055, 0.616), Vector3.ZERO, 0.040, DevKit.CHALK)
	DevKit.ports(k, def, 0.05)
func _arms(k: MeshKit) -> void:
	var c := Vector3(-0.15, 0, -0.02)
	k.box(Vector3(0.20, 0.16, 0.20), c + Vector3(-0.36, 1.66, -0.47), "steel_dark", 0.012)
	for i in 3:
		var a := TAU * i / 3.0; var p := c + Vector3(sin(a) * 0.19, 0, cos(a) * 0.19)
		k.cyl(0.052, 0.58, p + Vector3(0, 1.595, 0), "graphite", Vector3.ZERO, 16, 0.006); k.pipe_ring(0.078, 0.05, 0.075, p + Vector3(0, 1.70, 0), "copper", Vector3.ZERO, 16); k.cyl(0.02, 0.05, p + Vector3(0, 1.905, 0), "steel", Vector3.ZERO, 6, 0.0)
		k.tube(PackedVector3Array([p + Vector3(0, 1.70, 0), p.lerp(c + Vector3(-0.36, 0, -0.47), 0.55) + Vector3(0, 1.70, 0), c + Vector3(-0.36 + (i - 1) * 0.05, 1.68, -0.44)]), 0.022, "copper", 8, 0.08)
func _tips(k: MeshKit) -> void:
	for i in 3: var a := TAU * i / 3.0; k.cyl(0.0535, 0.05, Vector3(-0.15 + sin(a) * 0.19, 1.385, -0.02 + cos(a) * 0.19), DevGlow.mat(), Vector3.ZERO, 14, 0.0)
func _melt(k: MeshKit) -> void:
	var c := Vector3(-0.15, 0, -0.02); k.quad(Vector2(0.32, 0.22), c + Vector3(0, 0.93, 0.562), DevGlow.mat()); k.box(Vector3(0.225, 0.02, 0.17), c + Vector3(0, 0.822, 0.522), DevGlow.mat(), 0.0, Vector3(28, 0, 0))
func _ingots(k: MeshKit) -> void:
	for i in 4: k.box(Vector3(0.135, 0.05, 0.27), Vector3(-0.15 - 0.2925 + i * 0.195, 0.182, 0.38), DevGlow.mat(), 0.012)

func draw() -> void:
	var p := num("progress", 62.0) * 0.01; var s := status_text(); dials[0].value = lerpf(18.0, 1640.0, act) / 2000.0
	panel.line(0, "MELTING" if working() else "READY", DevScreen.BRIGHT); panel.bar(1, 0, 11, p if working() else 0.0); panel.line(2, "%d°C" % int(lerpf(18.0, 1640.0, act))); panel.line(3, "ARC %s" % Fmt.watts(def.get("watts", 0.0) * (device.powered if device else 1.0) * (1.0 if working() else 0.0)), DevScreen.DIM); panel.line(4, s.left(11).to_upper(), DevScreen.C_RED)
func animate(dt: float) -> void:
	_hum = fmod(_hum + dt, 1000.0); var fl := 0.90 + 0.10 * sin(_hum * 31.0) * sin(_hum * 17.3); var hot := act * act
	DevGlow.put(melt, DevGlow.heat(0.25 + 0.45 * act), 0.03 + 2.2 * hot, 0.8, Color(0.10, 0.08, 0.07)); DevGlow.put(tips, DevGlow.heat(0.6), 2.4 * hot * fl, 0.0, Color(0.05, 0.05, 0.055)); DevGlow.put(ingots, DevGlow.heat(0.15), 0.9 * hot, 0.3, Color(0.34, 0.35, 0.37))
	glow.light_energy = 2.4 * hot * fl; glow.visible = hot > 0.01; arms.position.y = 0.05 * (1.0 - act) + (0.006 * sin(_hum * 1.7) if act > 0.3 else 0.0)
