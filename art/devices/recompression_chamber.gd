extends MachineVisual
## One-person recompression chamber: an enamelled tube on orange saddles with three portholes along the front, a hatch with a handwheel at
## the +X end and a gauge board at the other. The windows are real: from outside the padded bunk shows, from inside the room does.
const B := preload("res://art/devices/lib_b.gd")
const Chamber := preload("res://sim/devices/recompression_chamber.gd")
const Y := 0.98
const R := 0.62
const RI := 0.575
const HALF := 0.88
const WINDOWS: Array[float] = [-0.58, 0.0, 0.58]
var gauge: DevDial
var inner: DevDial
var supply: DevDial
var clock: DevScreen
var light: OmniLight3D
var _bulb: StandardMaterial3D

func build() -> void:
	B.parts(self, "recompression_chamber", _model)
	_bulb = B.own_glow(Color(1.0, 0.86, 0.62)); B.part(self, "recompression_bulb", func(k: MeshKit) -> void: k.capsule(0.022, 0.22, Vector3.ZERO, "black", Vector3(0, 0, 90), 12), Vector3(0, Y + 0.50, 0.12), Vector3.ZERO, false).material_override = _bulb
	light = OmniLight3D.new(); light.position = Vector3(0, Y + 0.36, 0.05); light.omni_range = 1.7; light.light_color = Color(1.0, 0.85, 0.63); light.light_energy = 0.0; light.shadow_enabled = false
	light.distance_fade_enabled = true; light.distance_fade_begin = 12.0; light.distance_fade_length = 4.0; add_child(light)
	gauge = dial(0.085, Vector3(-0.29, 1.625, 0.33), Vector3(-18, 0, 0), "bar", 0.75); supply = dial(0.055, Vector3(-0.49, 1.60, 0.34), Vector3(-18, 0, 0), "bar", 0.9)
	clock = screen(Vector2(0.27, 0.105), 14, 4, Vector3(0.12, 1.641, 0.336), Vector3(-18, 0, 0)); lamp(0.015, Vector3(0.33, 1.63, 0.342), Vector3(-18, 0, 0))
	inner = dial(0.055, Vector3(0.29, Y + 0.20, 0.515), Vector3(0, 180, 0), "bar", 0.75)
	settle()

func colliders() -> Array: return [[Vector3(2.1, 1.05, 1.1), Vector3(0, Y, 0)], [Vector3(1.7, 0.5, 0.9), Vector3(0, 0.25, 0)], [Vector3(1.1, 0.28, 0.3), Vector3(-0.1, 1.62, 0.2)]]

## A tube along X with square cuts behind the porthole rings. `side` 1 = outside skin, -1 = lining.
static func _skin(k: MeshKit, r: float, side: float, mat: Variant) -> void:
	const N := 48; const CUT := 0.185
	var s := k._surf(mat); var xs: Array[float] = [-HALF]
	for w in WINDOWS: xs.append(w - CUT); xs.append(w + CUT)
	xs.append(HALF); xs.sort()
	var turns: Array[float] = [-asin(CUT / r), asin(CUT / r)]
	for i in N: var a := TAU * i / N - PI; if absf(absf(a) - turns[1]) > 0.03: turns.append(a)
	turns.sort(); turns.append(turns[0] + TAU)
	for j in xs.size() - 1:
		var hole := WINDOWS.any(func(w: float) -> bool: return absf((xs[j] + xs[j + 1]) * 0.5 - w) < 0.02)
		for i in turns.size() - 1:
			var a0 := turns[i]; var a1 := turns[i + 1]; var mid := (a0 + a1) * 0.5
			if hole and cos(mid) > 0.0 and absf(sin(mid)) * r < CUT: continue
			var n0 := Vector3(0, sin(a0), cos(a0)); var n1 := Vector3(0, sin(a1), cos(a1)); var c := Vector3(0, Y, 0)
			var p0 := c + n0 * r + Vector3(xs[j], 0, 0); var p1 := c + n1 * r + Vector3(xs[j], 0, 0); var q0 := c + n0 * r + Vector3(xs[j + 1], 0, 0); var q1 := c + n1 * r + Vector3(xs[j + 1], 0, 0)
			k._tri(s, k.xf, p0, p1, q1, n0 * side, n1 * side, n1 * side); k._tri(s, k.xf, p0, q1, q0, n0 * side, n1 * side, n0 * side)

func _model(k: MeshKit, d: MeshKit) -> void:
	_skin(k, R, 1.0, "paint_white"); _skin(k, RI, -1.0, "paint_white")
	# dished ends: a fixed one at -X, the hatch at +X
	var dome := PackedVector2Array([Vector2(R, 0), Vector2(R * 0.985, 0.045), Vector2(R * 0.90, 0.105), Vector2(R * 0.72, 0.155), Vector2(R * 0.45, 0.185), Vector2(0, 0.195)])
	k.lathe(dome, Vector3(-HALF, Y, 0), "paint_white", Vector3(0, 0, 90), 40, true)
	k.lathe(PackedVector2Array([Vector2(R * 0.93, 0.03), Vector2(R * 0.93, 0.055), Vector2(R * 0.80, 0.10), Vector2(R * 0.5, 0.135), Vector2(0, 0.145)]), Vector3(HALF, Y, 0), "paint_orange", Vector3(0, 0, -90), 40, true)
	var lining := PackedVector2Array([Vector2(0, 0.10), Vector2(RI * 0.6, 0.085), Vector2(RI * 1.02, -0.004)])
	k.lathe(lining, Vector3(-HALF, Y, 0), "paint_teal", Vector3(0, 0, 90), 48, true); k.lathe(lining, Vector3(HALF, Y, 0), "paint_teal", Vector3(0, 0, -90), 48, true)
	for x: float in [-HALF, HALF]: k.pipe_ring(RI + 0.01, RI - 0.022, 0.04, Vector3(x - signf(x) * 0.012, Y, 0), "rubber", Vector3(0, 0, 90), 48)
	for x: float in [-HALF, HALF]: k.pipe_ring(R + 0.045, RI, 0.045, Vector3(x, Y, 0), "steel_dark", Vector3(0, 0, 90), 44)
	DevKit.bolt_circle(d, R + 0.022, 20, Vector3(HALF + 0.024, Y, 0), Vector3(0, 90, 0), 0.013, "steel"); DevKit.bolt_circle(d, R + 0.022, 20, Vector3(-HALF - 0.024, Y, 0), Vector3(0, -90, 0), 0.013, "steel")
	for x: float in [-0.29, 0.29]: k.pipe_ring(R + 0.022, R - 0.01, 0.05, Vector3(x, Y, 0), "paint_teal", Vector3(0, 0, 90), 44)
	DevKit.wheel(k, 0.15, Vector3(HALF + 0.135, Y, 0), Vector3(0, 90, 0), "steel", 5, 0.07)
	for a in 6: var dir := Vector3(0, sin(TAU * a / 6.0), cos(TAU * a / 6.0)); k.tube(PackedVector3Array([Vector3(HALF + 0.145, Y, 0) + dir * 0.06, Vector3(HALF + 0.12, Y, 0) + dir * 0.34, Vector3(HALF + 0.05, Y, 0) + dir * 0.60]), 0.014, "steel", 8, 0.08); k.box(Vector3(0.05, 0.05, 0.05), Vector3(HALF + 0.05, Y, 0) + dir * 0.605, "brass", 0.008, Vector3(-360.0 * a / 6.0, 0, 0))
	k.cyl(0.018, 0.34, Vector3(HALF + 0.03, Y, -R - 0.03), "steel_dark", Vector3.ZERO, 12, 0.0)
	# portholes
	for w in WINDOWS:
		k.pipe_ring(0.268, 0.178, 0.12, Vector3(w, Y, 0.575), "paint_dark", Vector3(90, 0, 0), 40); k.lathe(PackedVector2Array([Vector2(0.215, 0), Vector2(0.215, 0.018), Vector2(0.205, 0.028), Vector2(0.183, 0.026), Vector2(0.176, 0.0)]), Vector3(w, Y, 0.634), "brass", Vector3(90, 0, 0), 40)
		k.cyl(0.18, 0.006, Vector3(w, Y, 0.615), "glass", Vector3(90, 0, 0), 32, 0.0); DevKit.bolt_circle(d, 0.241, 12, Vector3(w, Y, 0.636), Vector3.ZERO, 0.012, "steel"); DevKit.bolt_circle(d, 0.225, 10, Vector3(w, Y, 0.514), Vector3(0, 180, 0), 0.009, "steel")
	# saddles
	for x: float in [-0.60, 0.60]:
		var poly := PackedVector2Array([Vector2(-0.56, 0.0), Vector2(0.56, 0.0), Vector2(0.56, 0.10), Vector2(0.50, 0.62)])
		for i in 13: var a := lerpf(-0.62, -PI + 0.62, i / 12.0); poly.append(Vector2(cos(a), sin(a)) * (R + 0.012) + Vector2(0, Y))
		poly.append(Vector2(-0.50, 0.62)); poly.append(Vector2(-0.56, 0.10)); B.prism(k, poly, 0.10, Vector3(x, 0, 0), "paint_orange", Vector3(0, -90, 0), 0.006)
	for z: float in [-0.46, 0.46]: k.box(Vector3(1.9, 0.09, 0.08), Vector3(0, 0.045, z), "paint_dark", 0.008)
	DevKit.hazard(d, Vector2(1.05, 0.05), Vector3(0, 0.045, 0.5005))
	# step
	k.box(Vector3(0.80, 0.03, 0.24), Vector3(0, 0.22, 0.57), "grate", 0.0); for x: float in [-0.38, 0.38]: k.box(Vector3(0.04, 0.20, 0.22), Vector3(x, 0.11, 0.57), "paint_dark", 0.004)
	# bunk and fittings inside
	k.box(Vector3(1.72, 0.05, 0.62), Vector3(0, Y - 0.40, -0.05), "steel_dark", 0.006); k.box(Vector3(1.68, 0.09, 0.58), Vector3(0, Y - 0.335, -0.05), B.cloth(Color(0.50, 0.16, 0.06)), 0.03)
	for i in 7: k.box(Vector3(0.006, 0.094, 0.584), Vector3(-0.72 + i * 0.24, Y - 0.335, -0.05), B.flat(Color(0.20, 0.06, 0.03)), 0.0)
	k.box(Vector3(0.26, 0.09, 0.42), Vector3(-0.68, Y - 0.25, -0.05), B.cloth(Color(0.72, 0.68, 0.56)), 0.035)
	k.tube(PackedVector3Array([Vector3(-0.72, Y + 0.33, 0.44), Vector3(-0.72, Y + 0.30, 0.38), Vector3(0.72, Y + 0.30, 0.38), Vector3(0.72, Y + 0.33, 0.44)]), 0.011, "paint_yellow", 10, 0.04)
	k.box(Vector3(0.28, 0.03, 0.07), Vector3(0, Y + 0.535, 0.12), "steel_dark", 0.006)
	k.cyl(0.065, 0.03, Vector3(0.29, Y + 0.20, 0.535), "steel_dark", Vector3(90, 0, 0), 22, 0.004); k.box(Vector3(0.13, 0.17, 0.05), Vector3(-0.29, Y + 0.18, 0.525), "paint_dark", 0.010); DevKit.grille(d, Vector2(0.09, 0.07), Vector3(-0.29, Y + 0.205, 0.499), Vector3(0, 180, 0), 5); B.text(d, "TALK", Vector3(-0.29, Y + 0.125, 0.499), 0.016, Vector3(0, 180, 0), DevKit.CHALK)
	# gauge board on top
	var old := k.xf; var od := d.xf; k.xf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-18.0)), Vector3(-0.08, 1.62, 0.25)); d.xf = k.xf
	k.box(Vector3(1.04, 0.27, 0.13), Vector3(0, 0, 0.0), "paint_white", 0.018); k.box(Vector3(0.98, 0.21, 0.01), Vector3(0, 0, 0.066), "paint_teal", 0.003); DevKit.bolt_frame(d, Vector2(0.95, 0.18), 5, 2, Vector3(0, 0, 0.071), Vector3.ZERO, 0.007)
	DevKit.frame(k, Vector2(0.33, 0.16), Vector3(0.20, 0, 0.074), Vector3.ZERO, 0.014, 0.022, "black"); k.box(Vector3(0.32, 0.15, 0.004), Vector3(0.20, 0, 0.073), "black", 0.0)
	B.text(d, "CHAMBER", Vector3(-0.21, -0.094, 0.0715), 0.013, Vector3.ZERO, DevKit.CHALK); B.text(d, "SUPPLY", Vector3(-0.41, -0.094, 0.0715), 0.013, Vector3.ZERO, DevKit.CHALK)
	k.xf = old; d.xf = od
	for x: float in [-0.42, 0.28]: k.box(Vector3(0.05, 0.18, 0.10), Vector3(x, 1.53, 0.17), "steel_dark", 0.006)
	B.plate(d, "RECOMPRESSION CHAMBER", Vector3(0, Y - 0.335, 0.560), 0.026, Vector3(33, 0, 0))
	# gas and power run up the back
	k.tube(PackedVector3Array([Vector3(-0.75, 0.30, -0.66), Vector3(-0.75, 0.30, -0.60), Vector3(-0.75, 1.0, -0.66), Vector3(-0.60, 1.45, -0.44)]), 0.022, B.blue(), 10, 0.08); k.cyl(0.05, 0.08, Vector3(-0.75, 0.75, -0.64), "brass", Vector3.ZERO, 14, 0.008)
	B.hose(k, PackedVector3Array([Vector3(0.75, 0.30, -0.62), Vector3(0.74, 0.5, -0.58), Vector3(0.5, 1.2, -0.62), Vector3(0.3, 1.56, -0.30), Vector3(0.2, 1.62, 0.18)]), 0.016)
	k.box(Vector3(0.20, 0.22, 0.12), Vector3(0.75, 0.30, -0.60), "paint_white", 0.012)
	B.ports(k, def)

func draw() -> void:
	var c := device as Chamber; var p := c.kpa() if c else 330.0; var n := c.supply_net() if c else null
	gauge.show_kpa(p); inner.show_kpa(p); supply.show_kpa(n.pressure() if n else (0.0 if c else 900.0))
	var busy := c != null and c.patient != null
	clock.line(0, "TIME LEFT" if busy else "ONE PERSON", DevScreen.DIM, 0); clock.line(1, Fmt.time(c.left) if busy else ("READY" if c == null or c.status == "" else "NOT READY"), DevScreen.NORMAL, 0); clock.line(2, "", DevScreen.DIM); clock.line(3, ("STOP %s" % Fmt.bar(c.state.goal)).to_upper() if busy else "AIR OR OXYGEN", DevScreen.DIM, 0)
func animate(_dt: float) -> void:
	var on := has_power(); _bulb.emission_energy_multiplier = 3.2 if on else 0.0; light.light_energy = 0.55 if on else 0.0
