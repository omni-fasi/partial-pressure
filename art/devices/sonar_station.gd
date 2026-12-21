extends MachineVisual
## Operator's cabinet: a round scope under a rubber hood, contact list, bearing wheel, headphones on their hook.
var scope: DevScope
var list: DevScreen
var wheel: Node3D
var _bearing := -1

func build() -> void:
	redraw = 0.5; DevKit.add(self, "sonar_station", _model); wheel = Node3D.new(); wheel.position = Vector3(0.40, 0.795, 0.262); wheel.rotation_degrees = Vector3(-52, 0, 0); add_child(wheel); DevKit.add(wheel, "sonar_wheel", func(k: MeshKit) -> void: DevKit.wheel(k, 0.085, Vector3.ZERO, Vector3.ZERO, "steel", 3, 0.045); k.cyl(0.010, 0.05, Vector3(0.080, 0, 0.075), "black", DevKit.UP, 10, 0.003))
	scope = DevScope.make(self, 0.225, Vector3(-0.17, 1.118, 0.151), Vector3(-24, 0, 0)); list = screen(Vector2(0.285, 0.245), 14, 9, Vector3(0.405, 1.145, 0.1255), Vector3(-24, 0, 0), DevScreen.GREEN); lamp(0.013, Vector3(0.505, 0.935, 0.226), Vector3(-24, 0, 0))
	if device == null: for b in DevScope.BEARINGS: _echo(b)
	settle(); scope.sweep = 0.7 if device == null else randf(); scope.step(5.0 if device == null else 0.0)

func _model(k: MeshKit) -> void:
	k.box(Vector3(1.12, 0.08, 0.66), Vector3(0, 0.04, -0.04), "steel_dark", 0.008); k.box(Vector3(1.16, 0.62, 0.62), Vector3(0, 0.39, -0.06), "paint_teal", 0.018); DevKit.cover(k, Vector2(0.46, 0.44), Vector3(-0.28, 0.38, 0.251), Vector3.ZERO, "paint_white", 3, 4); DevKit.grille(k, Vector2(0.46, 0.44), Vector3(0.28, 0.38, 0.250), Vector3.ZERO, 11)
	# shelf and sloped control deck
	k.box(Vector3(1.18, 0.045, 0.74), Vector3(0, 0.715, 0.02), "paint_white", 0.012); k.box(Vector3(1.14, 0.03, 0.22), Vector3(0, 0.788, 0.250), "paint_dark", 0.006, Vector3(38, 0, 0)); for s in [-1.0, 1.0]: k.box(Vector3(0.022, 0.13, 0.20), Vector3(s * 0.568, 0.775, 0.24), "paint_white", 0.004)
	# head: tilted cabinet
	var old := k.xf; k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-24), 0, 0)), Vector3(0, 1.118, 0.125))
	k.box(Vector3(1.16, 0.60, 0.26), Vector3(0, 0.0, -0.155), "paint_white", 0.024); k.box(Vector3(1.08, 0.54, 0.010), Vector3(0, 0, -0.023), "paint_teal", 0.0); DevKit.bolt_frame(k, Vector2(1.04, 0.50), 6, 4, Vector3(0, 0, -0.018), Vector3.ZERO, 0.008)
	k.cyl(0.245, 0.03, Vector3(-0.17, 0, -0.006), "black", DevKit.UP, 40, 0.0); k.lathe(PackedVector2Array([Vector2(0.285, -0.02), Vector2(0.285, 0.02), Vector2(0.275, 0.032), Vector2(0.245, 0.034), Vector2(0.228, 0.022), Vector2(0.228, 0.004)]), Vector3(-0.17, 0, 0), "steel_dark", DevKit.UP, 44); DevKit.bolt_circle(k, 0.262, 12, Vector3(-0.17, 0, 0.033), Vector3.ZERO, 0.009, "brass")
	for i in 24: var a := TAU * i / 24.0; k.box(Vector3(0.004, 0.016 if i % 6 else 0.024, 0.002), Vector3(-0.17 + sin(a) * 0.236, cos(a) * 0.236, 0.031), "paint_white", 0.0, Vector3(0, 0, -rad_to_deg(a)))
	var hood := PackedVector2Array(); for i in 9: var a := deg_to_rad(18.0 + 18.0 * i); hood.append(Vector2(cos(a), sin(a)))
	for i in 8:                                               # rubber glare hood over the upper half of the scope
		var a0 := hood[i] * 0.290; var a1 := hood[i + 1] * 0.290; var d := 0.055 + 0.07 * sin(PI * (i + 0.5) / 8.0); var m := (a0 + a1) * 0.5; k.box(Vector3(a0.distance_to(a1) + 0.004, 0.010, d), Vector3(-0.17 + m.x, m.y, d * 0.5), "rubber", 0.0, Vector3(0, 0, rad_to_deg((a1 - a0).angle())))
	for s in [-1.0, 1.0]: DevKit.eye(k, Vector3(s * 0.48, 0.298, -0.155), Vector3(-90, 0, 0), 0.022)
	DevKit.frame(k, Vector2(0.325, 0.285), Vector3(0.405, 0.035, -0.018), Vector3.ZERO, 0.020, 0.032, "black"); k.box(Vector3(0.30, 0.26, 0.006), Vector3(0.405, 0.035, -0.014), "black", 0.0)
	for i in 3: DevKit.knob(k, 0.020, Vector3(0.290 + i * 0.070, -0.170, -0.018), Vector3.ZERO, "black", i * 70.0 - 90.0); DevKit.text(k, ["GAIN", "RANGE", "TONE"][i], Vector3(0.290 + i * 0.070, -0.212, -0.018), Vector3.ZERO, 0.024, DevKit.CHALK)
	k.xf = old; DevKit.plate(k, "SONAR", Vector3(-0.17, 0.794, 0.3295) + Vector3(0, 0.004, -0.09), Vector3(-52, 0, 0), 0.036); k.box(Vector3(0.90, 0.36, 0.24), Vector3(0, 0.90, -0.24), "paint_white", 0.014)
	k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-52), 0, 0)), Vector3(0, 0.798, 0.258)); for i in 6: k.box(Vector3(0.040, 0.034, 0.014), Vector3(-0.49 + i * 0.05, 0.012, 0.007), "paint_white" if i != 4 else "paint_orange", 0.004)
	for i in 4: DevKit.toggle(k, Vector3(0.06 + i * 0.05, 0.012, 0.0), Vector3.ZERO, i != 1)
	k.cyl(0.10, 0.006, Vector3(0.40, 0, 0.002), "steel_dark", DevKit.UP, 26, 0.0)
	k.xf = old
	# headphones on a hook at the left
	k.cyl(0.008, 0.07, Vector3(-0.605, 1.02, -0.02) + Vector3(0.02, 0, 0), "steel", Vector3(0, 0, 90), 8, 0.0); k.tube(PackedVector3Array([Vector3(-0.592, 0.90, -0.085), Vector3(-0.592, 1.00, -0.075), Vector3(-0.592, 1.03, -0.02), Vector3(-0.592, 1.00, 0.035), Vector3(-0.592, 0.90, 0.045)]), 0.007, "steel", 7, 0.03); for z in [-0.085, 0.045]: k.cyl(0.034, 0.03, Vector3(-0.592, 0.875, z), "rubber", DevKit.UP, 16, 0.008)
	k.tube(PackedVector3Array([Vector3(-0.592, 0.85, 0.045), Vector3(-0.592, 0.72, 0.06), Vector3(-0.592, 0.62, 0.16), Vector3(-0.578, 0.55, 0.20)]), 0.006, "rubber", 6, 0.05); k.box(Vector3(0.16, 0.14, 0.06), Vector3(0, 1.0, -0.355), "paint_white", 0.008); DevKit.ports(k, def, 0.04)

## Real seabed: a slope that faces the station answers, ground behind a ridge stays dark. Pings leave from a mast above the base, or every small rise would hide the map.
func _echo(b: int) -> void:
	var out := PackedFloat32Array(); var a := TAU * b / DevScope.BEARINGS; var far := float(device.call("range_m")) if device and device.has_method("range_m") else 400.0
	var me := device.world_pos() if device else Vector3(0, -40, 0); if far <= 0.0: far = 500.0
	var dr := far / DevScope.RANGES; var last := WorldGen.height(me.x, me.z); var eye := maxf(me.y, last) + 12.0; var shadow := -INF
	for i in DevScope.RANGES:
		var r := dr * (i + 1); var h := WorldGen.height(me.x + sin(a) * r, me.z - cos(a) * r); var angle := (h - eye) / r; var slope := (h - last) / dr; last = h
		out.append(clampf(0.12 + slope * 5.0, 0.05, 1.0) if angle >= shadow else 0.0); shadow = maxf(shadow, angle - 0.01)
	scope.echo(b, out)
func draw() -> void:
	var found: Array = device.call("contacts") if device and device.has_method("contacts") else [{"kind": "site", "name": "Metal echo", "distance": 212.0, "bearing": 38.0}, {"kind": "creature", "name": "Grouper", "distance": 96.0, "bearing": 265.0}, {"kind": "vent", "name": "Hot plume", "distance": 310.0, "bearing": 170.0}]
	var far := float(device.call("range_m")) if device and device.has_method("range_m") else 400.0; var blips := []
	for c: Dictionary in found: var a := deg_to_rad(c.bearing); var d: float = c.distance / maxf(far, 1.0); if d < 1.0: blips.append(Vector3(sin(a), cos(a), 0.0) * d * 0.94 + Vector3(0, 0, 1.0))
	scope.contacts(blips); scope.lit = has_power(); list.line(0, " %d CONTACTS " % found.size(), DevScreen.INVERSE, 0)
	for i in 4:
		if i < found.size(): list.line(1 + i * 2, str(found[i].name).left(14).to_upper(), DevScreen.C_AMBER if found[i].kind == "creature" else DevScreen.NORMAL); list.line(2 + i * 2, "%4dm  %03d°" % [int(found[i].distance), int(found[i].bearing)], DevScreen.DIM)
		else: list.line(1 + i * 2, ""); list.line(2 + i * 2, "")
func animate(dt: float) -> void:
	scope.step(dt); wheel.rotation.z = -scope.sweep * TAU; if device == null or not scope.lit: return
	var b := int(scope.sweep * DevScope.BEARINGS); if b != _bearing: _bearing = b; _echo(b)
