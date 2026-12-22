extends MachineVisual
## Sonar mast: a three-legged lattice tower on concrete feet, a turning transducer array at the top under an amber beacon, and a small
## pressure-proof cabinet with a round scope at eye height on its +Z side. 7 m tall.
const B := preload("res://art/devices/lib_b.gd")
const Mast := preload("res://sim/devices/sonar_mast.gd")
const HEAD_Y := 6.05
const CAB := Vector3(0, 1.45, 0.46)
var head: Node3D
var scope: DevScope
var note: DevScreen
var beam: OmniLight3D
var _bulb: StandardMaterial3D
var _t := 0.0
var _bearing := -1

func build() -> void:
	redraw = 0.5; B.parts(self, "sonar_mast", _model)
	head = Node3D.new(); head.position.y = HEAD_Y; add_child(head); B.parts(head, "sonar_mast_head", _head)
	_bulb = B.own_glow(Color(1.0, 0.58, 0.12)); B.part(self, "sonar_mast_bulb", func(k: MeshKit) -> void: k.capsule(0.062, 0.18, Vector3.ZERO, "black", Vector3.ZERO, 18), Vector3(0, 6.80, 0), Vector3.ZERO, false).material_override = _bulb
	beam = OmniLight3D.new(); beam.position = Vector3(0, 6.85, 0); beam.light_color = Color(1.0, 0.62, 0.2); beam.omni_range = 9.0; beam.light_energy = 0.0; beam.shadow_enabled = false; add_child(beam)
	scope = DevScope.make(self, 0.155, CAB + Vector3(-0.115, 0.03, 0.192), Vector3(-10, 0, 0)); scope.period = 6.0
	note = screen(Vector2(0.21, 0.20), 11, 7, CAB + Vector3(0.195, 0.06, 0.187), Vector3(-10, 0, 0)); lamp(0.014, CAB + Vector3(0.12, -0.115, 0.222), Vector3(-10, 0, 0))
	if device == null: for b in DevScope.BEARINGS: _echo(b)
	settle(); scope.sweep = 0.6; scope.step(5.0 if device == null else 0.0)

func colliders() -> Array:
	var out := [[Vector3(0.62, 6.0, 0.62), Vector3(0, 3.0, 0)], [Vector3(0.68, 0.52, 0.34), CAB + Vector3(0, 0, 0.02)], [Vector3(1.5, 0.75, 0.6), Vector3(0, 6.1, 0)]]
	for i in 3: var a := TAU * i / 3.0 + PI / 2.0; out.append([Vector3(0.62, 0.42, 0.62), Vector3(cos(a), 0, sin(a)) * 0.86 + Vector3(0, 0.21, 0)])
	return out

## Corner of the lattice at height y.
static func _corner(i: int, y: float) -> Vector3:
	var a := TAU * i / 3.0 + PI / 2.0 + PI; var r := lerpf(0.30, 0.16, clampf((y - 0.8) / 5.0, 0.0, 1.0))
	return Vector3(cos(a) * r, y, sin(a) * r)

func _model(k: MeshKit, d: MeshKit) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2.0; var out := Vector3(cos(a), 0, sin(a)); var yaw := rad_to_deg(atan2(out.x, out.z))
		k.box(Vector3(0.62, 0.30, 0.56), out * 0.88 + Vector3(0, 0.15, 0), "concrete", 0.05, Vector3(0, yaw, 0)); k.box(Vector3(0.30, 0.03, 0.30), out * 0.86 + Vector3(0, 0.313, 0), "steel_dark", 0.004, Vector3(0, yaw, 0))
		DevKit.eye(k, out * 0.88 + Vector3(0, 0.30, 0) + Vector3(out.z, 0, -out.x) * 0.22, Vector3(-90, yaw, 0), 0.04)
		k.tube(PackedVector3Array([out * 0.84 + Vector3(0, 0.32, 0), out * 0.30 + Vector3(0, 1.0, 0), out * 0.17 + Vector3(0, 1.12, 0)]), 0.045, "paint_orange", 14, 0.12); k.tube(PackedVector3Array([out * 0.80 + Vector3(0, 0.36, 0), out * 0.05 + Vector3(0, 0.62, 0)]), 0.026, "paint_orange", 10, 0.0)
	k.cyl(0.13, 0.5, Vector3(0, 0.72, 0), "paint_orange", Vector3.ZERO, 24, 0.01); k.cyl(0.36, 0.035, Vector3(0, 0.96, 0), "steel_dark", Vector3.ZERO, 30, 0.005); DevKit.bolt_circle(d, 0.32, 9, Vector3(0, 0.978, 0), Vector3(-90, 0, 0), 0.014)
	# lattice: orange below, white band, orange, black top
	var levels := 11; var y0 := 0.97; var y1 := 5.80
	for j in levels:
		var a := lerpf(y0, y1, j / float(levels)); var b := lerpf(y0, y1, (j + 1) / float(levels)); var mat := "paint_white" if j % 4 >= 2 else "paint_orange"
		for i in 3:
			k.tube(PackedVector3Array([_corner(i, a), _corner(i, b)]), 0.024, mat, 10, 0.0)
			var n := (i + 1) % 3; var p := _corner(i, a) if j % 2 else _corner(n, a); var q := _corner(n, b) if j % 2 else _corner(i, b)
			k.tube(PackedVector3Array([p, q]), 0.011, mat, 6, 0.0); d.tube(PackedVector3Array([_corner(i, b), _corner(n, b)]), 0.011, mat, 6, 0.0)
	# cable up the middle, clipped
	k.tube(PackedVector3Array([Vector3(0, 0.95, 0), Vector3(0.02, 3.0, 0.02), Vector3(0, 5.82, 0)]), 0.022, "rubber", 8, 0.0)
	# head bearing and the beacon post, which does not turn
	k.cyl(0.21, 0.035, Vector3(0, 5.80, 0), "steel_dark", Vector3.ZERO, 26, 0.005); k.cyl(0.13, 0.10, Vector3(0, 5.87, 0), "paint_white", Vector3.ZERO, 26, 0.012); DevKit.bolt_circle(d, 0.18, 8, Vector3(0, 5.818, 0), Vector3(-90, 0, 0), 0.011)
	k.cyl(0.03, 0.55, Vector3(0, 6.40, 0), "steel", Vector3.ZERO, 14, 0.0); k.cyl(0.085, 0.03, Vector3(0, 6.70, 0), "brass", Vector3.ZERO, 22, 0.005)
	for i in 4: var a := TAU * i / 4.0; var o := Vector3(cos(a), 0, sin(a)) * 0.082; d.tube(PackedVector3Array([o + Vector3(0, 6.71, 0), o + Vector3(0, 6.88, 0), Vector3(0, 6.95, 0)]), 0.006, "steel", 6, 0.04)
	# cabinet
	var old := k.xf; var od := d.xf; k.xf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-10.0)), CAB); d.xf = k.xf
	k.box(Vector3(0.68, 0.46, 0.30), Vector3(0, 0, 0.02), "paint_white", 0.035); k.box(Vector3(0.62, 0.40, 0.012), Vector3(0, 0, 0.174), "paint_teal", 0.004); DevKit.bolt_frame(d, Vector2(0.60, 0.38), 5, 4, Vector3(0, 0, 0.180), Vector3.ZERO, 0.007)
	k.cyl(0.170, 0.02, Vector3(-0.115, 0.0, 0.178), "black", Vector3(90, 0, 0), 40, 0.0); k.lathe(PackedVector2Array([Vector2(0.196, -0.004), Vector2(0.196, 0.026), Vector2(0.188, 0.036), Vector2(0.166, 0.034), Vector2(0.158, 0.02)]), Vector3(-0.115, 0.0, 0.178), "brass", Vector3(90, 0, 0), 40)
	DevKit.frame(k, Vector2(0.235, 0.225), Vector3(0.195, 0.03, 0.180), Vector3.ZERO, 0.016, 0.026, "black"); k.box(Vector3(0.22, 0.21, 0.004), Vector3(0.195, 0.03, 0.182), "black", 0.0)
	for i in 2: DevKit.knob(d, 0.020, Vector3(0.20 + i * 0.06, -0.135, 0.180), Vector3.ZERO, "black", i * 70.0 - 40.0)
	B.plate(d, "SEARCH SONAR", Vector3(0, 0.262, 0.06), 0.026); k.box(Vector3(0.72, 0.016, 0.16), Vector3(0, 0.238, 0.16), "paint_orange", 0.005, Vector3(8, 0, 0))
	k.xf = old; d.xf = od
	for y: float in [1.32, 1.58]: k.box(Vector3(0.30, 0.05, 0.16), Vector3(0, y, 0.26), "steel_dark", 0.006)
	B.hose(k, PackedVector3Array([CAB + Vector3(0.24, -0.20, -0.04), Vector3(0.28, 1.05, 0.34), Vector3(0.12, 1.02, 0.12)]), 0.016); B.hose(k, PackedVector3Array([Vector3(0, 0.30, -1.08), Vector3(0.0, 0.34, -0.7), Vector3(0.0, 0.52, -0.16)]), 0.026)
	k.box(Vector3(0.16, 0.26, 0.10), Vector3(0, 0.27, -1.10), "steel_dark", 0.008); B.ports(k, def)

## The array: two curved faces of black elements back to back on a white yoke.
static func _head(k: MeshKit, d: MeshKit) -> void:
	k.cyl(0.10, 0.12, Vector3(0, -0.06, 0), "steel_dark", Vector3.ZERO, 22, 0.006); k.box(Vector3(0.34, 0.09, 0.20), Vector3(0, 0.03, 0), "paint_white", 0.02)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.05, 0.34, 0.12), Vector3(0.17 * s, 0.20, 0), "paint_white", 0.012)
		var n := 13
		for i in n:
			var a := lerpf(-0.62, 0.62, i / float(n - 1)); var at := Vector3(sin(a) * 1.02, 0.20, (cos(a) * 1.02 - 0.86) * s)
			k.box(Vector3(0.096, 0.42, 0.055), at, "paint_teal" if i in [0, 6, 12] else "paint_dark", 0.010, Vector3(0, rad_to_deg(a) * s, 0)); d.box(Vector3(0.068, 0.35, 0.014), at + Vector3(sin(a) * 1.0, 0, cos(a) * s) * 0.030, "rubber", 0.005, Vector3(0, rad_to_deg(a) * s, 0))
		for y: float in [0.02, 0.38]:
			var pts := PackedVector3Array()
			for i in 9: var a := lerpf(-0.62, 0.62, i / 8.0); pts.append(Vector3(sin(a) * 0.98, y, (cos(a) * 0.98 - 0.86) * s))
			k.tube(pts, 0.013, "steel", 8, 0.02)

func _echo(b: int) -> void:
	var out := PackedFloat32Array(); var a := TAU * b / DevScope.BEARINGS; var me := device.world_pos() if device else Vector3(0, -40, 0); var dr := Mast.RANGE / DevScope.RANGES; var last := WorldGen.height(me.x, me.z); var eye := last + 9.0; var shadow := -INF
	for i in DevScope.RANGES:
		var r := dr * (i + 1); var h := WorldGen.height(me.x + sin(a) * r, me.z - cos(a) * r); var up := (h - eye) / r; var slope := (h - last) / dr; last = h
		out.append(clampf(0.12 + slope * 5.0, 0.05, 1.0) if up >= shadow else 0.0); shadow = maxf(shadow, up - 0.01)
	scope.echo(b, out)
func draw() -> void:
	var found: Array = device.contacts() if device is Mast else [{"distance": 212.0, "bearing": 38.0, "known": true, "name": "Wreck"}, {"distance": 390.0, "bearing": 170.0, "known": false, "name": "Echo"}]; var blips := []
	for c: Dictionary in found: var a := deg_to_rad(c.bearing); blips.append(Vector3(sin(a), cos(a), 0.0) * minf(float(c.distance) / Mast.RANGE, 1.0) * 0.94 + Vector3(0, 0, 1.0 if c.known else 0.35))
	scope.contacts(blips); scope.lit = has_power()
	note.line(0, "NEXT SWEEP", DevScreen.DIM); note.line(1, "%d S" % int(num("next", 14.0)) if working() else "--"); note.line(3, "IN RANGE", DevScreen.DIM); note.line(4, str(found.size())); note.line(5, "NEAREST", DevScreen.DIM); note.line(6, "%d M %03d" % [int(found[0].distance), int(found[0].bearing)] if not found.is_empty() else "--")
func animate(dt: float) -> void:
	_t += dt; scope.step(dt); var live := working(); var flash := 1.0 if live and fmod(_t, 2.4) < 0.16 else 0.0
	_bulb.emission_energy_multiplier = 0.1 + 6.0 * flash; beam.light_energy = 1.6 * flash
	if live: head.rotation.y -= dt * 0.55 * act
	if device == null or not scope.lit: return
	var b := int(scope.sweep * DevScope.BEARINGS)
	if b != _bearing: _bearing = b; _echo(b)
