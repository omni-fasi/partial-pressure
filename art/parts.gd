class_name PartArt
extends RefCounted
## Models of the machine parts: 1970s hardware, centred on the origin, inside a 0.5 m cube, the heavy ones inside 0.9 m. Axles run along Z and
## the face worth looking at is +Z. The six from wrecks are older, heavier and marked by the sea.
## mesh() is cached; build() draws the same shapes into any MeshKit (the hand and the icons scale it down through k.xf).
static var _c := {}

static func mesh(item_id: String) -> Mesh:
	if not _c.has(item_id): var k := MeshKit.new(); build(k, item_id); _c[item_id] = k.mesh()
	return _c[item_id]
static func size(item_id: String) -> Vector3: return mesh(item_id).get_aabb().size
## Where the axle of a bladed part sits: three long blades are not symmetrical, so the model is shifted to keep its box centred.
static func hub(item_id: String) -> Vector3:
	return Vector3(0, -0.085, 0) if item_id in ["part_propeller_brass", "part_rotor_aircraft"] else Vector3.ZERO

## Material lookup and whether lettering may be drawn (the view model has no depth trick for it).
class Look:
	var m: Callable
	var lettering := true
	func get_(spec: String) -> Material: return m.call(spec)
	func paint(hex: String) -> Material: return m.call("tint:paint_white:" + hex)

## m turns a material spec into a material: ItemModel passes its own for things in the hand.
static func build(k: MeshKit, item_id: String, m := Callable()) -> void:
	var l := Look.new(); l.m = m if m.is_valid() else Callable(ToolShapes, "world")
	l.lettering = l.get_("steel") == Mats.get_mat("steel")
	var was := k.xf
	match Assembly.part_type(item_id):
		"motor":
			if item_id == "part_motor_winch": _winch(k, l)
			else: _motor(k, l)
		"gearbox": _gearbox(k, l, item_id == "part_gearbox_trawler")
		"propeller": _propeller(k, l, item_id == "part_propeller_brass")
		"rotor": _rotor(k, l, item_id == "part_rotor_aircraft")
		"pump":
			if item_id == "part_pump_dive": _dive_pump(k, l)
			else: _pump(k, l)
		"board": _board(k, l)
		"cells": _cells(k, l, item_id == "part_cells_lander")
		"gauges": _gauges(k, l)
	k.xf = was

# ------------------------------------------------------------------------------------------------- shared hardware
## Painted or stamped plate facing +Z before rot.
static func _plate(k: MeshKit, l: Look, text: String, pos: Vector3, rot: Vector3, size: Vector2, mat := "brass", ink := DevKit.INK) -> void:
	var was := k.xf; k.xf = was * MeshKit._place(pos, rot)
	k.box(Vector3(size.x, size.y, 0.006), Vector3.ZERO, l.get_(mat), 0.002)
	DevKit.bolt_frame(k, size - Vector2.ONE * 0.012, 2, 2, Vector3(0, 0, 0.003), Vector3.ZERO, 0.004, l.get_("steel_dark"))
	if l.lettering:
		var lines := text.split("\n"); var h := minf(size.y * 0.86 / lines.size(), 0.05)
		for i in lines.size(): DevKit.text(k, lines[i], Vector3(0, ((lines.size() - 1) * 0.5 - i) * h * 0.95, 0.0035), Vector3.ZERO, h, ink)
	k.xf = was
## Bolted flange on a shaft, facing +Z at pos: disc, bore and bolts.
static func _flange(k: MeshKit, l: Look, pos: Vector3, r: float, mat: Material, bolts := 6, thick := 0.022) -> void:
	k.cyl(r, thick, pos, mat, DevKit.UP, 24, 0.004).cyl(r * 0.5, thick * 0.6, pos + Vector3(0, 0, thick * 0.7), mat, DevKit.UP, 18, 0.003)
	DevKit.bolt_circle(k, r * 0.73, bolts, pos + Vector3(0, 0, thick * 0.5), Vector3.ZERO, r * 0.12, l.get_("steel"))
## Cable gland and hand wheel. DevKit's own use plain materials, which the view model must not.
static func _gland(k: MeshKit, l: Look, pos: Vector3, rot: Vector3, r: float, mat: Material) -> void:
	var was := k.xf; k.xf = was * MeshKit._place(pos, rot)
	k.cyl(r * 1.25, r * 0.6, Vector3(0, 0, r * 0.3), mat, DevKit.UP, 6, 0.0).cyl(r, r * 1.1, Vector3(0, 0, r), mat, DevKit.UP, 6, 0.002).cyl(r * 0.6, r * 0.8, Vector3(0, 0, r * 1.8), l.get_("rubber"), DevKit.UP, 8, 0.002)
	k.xf = was
static func _wheel(k: MeshKit, l: Look, r: float, pos: Vector3, rot: Vector3, mat: Material, spokes: int, stem: float) -> void:
	var was := k.xf; k.xf = was * MeshKit._place(pos, rot)
	k.cyl(r * 0.1, stem, Vector3(0, 0, stem * 0.5), l.get_("steel"), DevKit.UP, 10, 0.0).ring(r, r * 0.1, Vector3(0, 0, stem), mat, DevKit.UP, 24, 7).cyl(r * 0.24, r * 0.26, Vector3(0, 0, stem), mat, DevKit.UP, 12, 0.004)
	for i in spokes:
		var a := TAU * i / spokes; k.box(Vector3(r * 0.8, r * 0.13, r * 0.09), Vector3(cos(a), sin(a), 0) * r * 0.58 + Vector3(0, 0, stem), mat, 0.0, Vector3(0, 0, rad_to_deg(a)))
	k.xf = was
## Keyed shaft end sticking out along +Z from pos.
static func _shaft(k: MeshKit, l: Look, pos: Vector3, r: float, length: float) -> void:
	k.cyl(r, length, pos + Vector3(0, 0, length * 0.5), l.get_("steel"), DevKit.UP, 16, r * 0.2)
	k.box(Vector3(r * 0.5, r * 0.45, length * 0.62), pos + Vector3(0, r * 0.95, length * 0.52), l.get_("brass"), 0.002)
## Patches of rust or verdigris pressed onto a surface: flat lumps at [position, radius, euler].
static func _patina(k: MeshKit, l: Look, spec: String, spots: Array) -> void:
	for i in spots.size():
		var s: Array = spots[i]; var r: float = s[1] * 0.68
		ToolShapes.ellipsoid(k, Vector3(r * 0.8, r * 0.55, r * 0.09), s[0], l.get_(spec), s[2], 9, 5)
		ToolShapes.ellipsoid(k, Vector3(r * 0.3, r * 0.42, r * 0.095), s[0] + Basis.from_euler(s[2] * (PI / 180.0)) * Vector3(r * 0.8, r * 0.3, 0), l.get_(spec), s[2], 7, 4)

## A twisted blade growing along +Y from r0, spinning about Z. chords run evenly from root to tip; pitch in degrees.
static func _blade(k: MeshKit, mat: Material, r0: float, r1: float, chords: Array, pitch0: float, pitch1: float, thick: float, from := 0.0, to := 1.0) -> void:
	var sec := []; var steps := maxi(3, roundi(9 * (to - from)))
	for i in steps + 1:
		var u := lerpf(from, to, i / float(steps)); var x := u * (chords.size() - 1); var j := mini(int(x), chords.size() - 2)
		var c: float = cubic_interpolate(chords[j], chords[j + 1], chords[maxi(j - 1, 0)], chords[mini(j + 2, chords.size() - 1)], x - j)
		c = maxf(c, 0.006); var b := Basis(Vector3.UP, deg_to_rad(lerpf(pitch0, pitch1, sqrt(u)))); var h := thick * lerpf(1.3, 0.35, u)
		var row := PackedVector3Array()
		for q: Array in [[-0.5, 0.0], [-0.34, 0.8], [0.0, 1.0], [0.3, 0.7], [0.5, 0.0], [0.3, -0.45], [0.0, -0.6], [-0.34, -0.5]]:
			row.append(b * Vector3(q[0] * c, 0, q[1] * h * 0.5) + Vector3(0, lerpf(r0, r1, u), 0))
		sec.append(row)
	DevKit.loft(k, sec, mat)
static func _blades(k: MeshKit, n: int, draw: Callable) -> void:
	var was := k.xf
	for i in n:
		k.xf = was * Transform3D(Basis(Vector3.BACK, TAU * i / n), Vector3.ZERO); draw.call()
	k.xf = was

# ------------------------------------------------------------------------------------------------- the eight standard parts
## Finned electric motor: end bells, coupling flange, terminal box, feet and a brass nameplate on the flank.
static func _motor(k: MeshKit, l: Look) -> void:
	var coat := l.paint("2f6f72"); var dark := l.get_("steel_dark"); var steel := l.get_("steel")
	k.cyl(0.118, 0.25, Vector3(0, 0, -0.01), coat, DevKit.UP, 28, 0.006)
	for i in 22:
		var a := 360.0 * i / 22.0; var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0)
		if d.y > 0.82 or d.y < -0.82 or (d.x > 0.82): continue
		k.box(Vector3(0.042, 0.011, 0.215), d * 0.133 + Vector3(0, 0, -0.012), coat, 0.004, Vector3(0, 0, a))
	k.cyl(0.148, 0.036, Vector3(0, 0, 0.125), l.paint("e8dfc8"), DevKit.UP, 32, 0.01).cyl(0.108, 0.03, Vector3(0, 0, 0.152), l.paint("e8dfc8"), DevKit.UP, 28, 0.012)
	DevKit.bolt_circle(k, 0.127, 6, Vector3(0, 0, 0.144), Vector3.ZERO, 0.012, steel)
	k.cyl(0.14, 0.085, Vector3(0, 0, -0.17), l.paint("e06a24"), DevKit.UP, 32, 0.022)
	for r: float in [0.035, 0.07, 0.103]: k.ring(r, 0.008, Vector3(0, 0, -0.214), dark, DevKit.UP, 24, 5)
	_shaft(k, l, Vector3(0, 0, 0.165), 0.028, 0.06)
	_flange(k, l, Vector3(0, 0, 0.2), 0.066, steel, 6, 0.02)
	k.box(Vector3(0.12, 0.06, 0.13), Vector3(0, 0.155, -0.02), coat, 0.01).box(Vector3(0.135, 0.014, 0.145), Vector3(0, 0.19, -0.02), l.paint("e8dfc8"), 0.004)
	DevKit.bolt_frame(k, Vector2(0.11, 0.12), 2, 2, Vector3(0, 0.197, -0.02), Vector3(-90, 0, 0), 0.007, steel)
	_gland(k, l, Vector3(0.06, 0.155, -0.02), Vector3(0, 90, 0), 0.018, l.get_("brass"))
	k.tube(PackedVector3Array([Vector3(0.085, 0.155, -0.02), Vector3(0.135, 0.14, -0.04), Vector3(0.13, 0.06, -0.12)]), 0.012, l.get_("rubber"), 8, 0.05)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.022, 0.26), Vector3(0.11 * s, -0.163, 0), dark, 0.004).box(Vector3(0.05, 0.055, 0.2), Vector3(0.085 * s, -0.13, 0), coat, 0.008)
		for z: float in [-0.1, 0.1]: DevKit.bolt(k, 0.014, Vector3(0.125 * s, -0.152, z), steel)
	k.box(Vector3(0.012, 0.105, 0.17), Vector3(0.138, 0.012, -0.012), coat, 0.003)
	_plate(k, l, "MOTOR  7 kW\n440 V   1450", Vector3(0.147, 0.012, -0.012), Vector3(0, 90, 0), Vector2(0.155, 0.084))
	k.cyl(0.009, 0.05, Vector3(0, 0.155, 0.075), dark, Vector3.ZERO, 8, 0.0).ring(0.022, 0.007, Vector3(0, 0.198, 0.075), steel, DevKit.UP, 14, 6)

## Two gear bulges in a cast case split along the middle, bolted flanges, filler cap, sight glass.
static func _gearbox(k: MeshKit, l: Look, old: bool) -> void:
	var coat := l.paint("58684a") if old else l.paint("8a949a"); var cover := l.paint("46553c") if old else l.paint("e8dfc8")
	var steel := l.get_("steel"); var dark := l.get_("steel_dark")
	k.cyl(0.135, 0.19, Vector3(-0.045, 0.012, 0), coat, DevKit.UP, 30, 0.02).cyl(0.092, 0.19, Vector3(0.105, -0.028, 0), coat, DevKit.UP, 26, 0.018)
	k.box(Vector3(0.19, 0.17, 0.19), Vector3(0.02, -0.055, 0), coat, 0.03)
	k.box(Vector3(0.4, 0.026, 0.215), Vector3(0.012, -0.008, 0), dark, 0.005)            # the split line
	for x: float in [-0.17, 0.195]: for z: float in [-0.075, 0.075]: k.cyl(0.015, 0.05, Vector3(x, -0.008, z), steel, Vector3.ZERO, 6, 0.003)
	k.cyl(0.103, 0.022, Vector3(-0.045, 0.012, 0.104), cover, DevKit.UP, 30, 0.006); DevKit.bolt_circle(k, 0.087, 8, Vector3(-0.045, 0.012, 0.115), Vector3.ZERO, 0.0105, steel)
	_shaft(k, l, Vector3(-0.045, 0.012, 0.115), 0.028, 0.05); _flange(k, l, Vector3(-0.045, 0.012, 0.15), 0.062, steel, 6, 0.022)
	k.cyl(0.062, 0.022, Vector3(0.105, -0.028, 0.104), cover, DevKit.UP, 24, 0.006); DevKit.bolt_circle(k, 0.049, 5, Vector3(0.105, -0.028, 0.115), Vector3.ZERO, 0.009, steel)
	_shaft(k, l, Vector3(0.105, -0.028, 0.115), 0.019, 0.075)
	k.cyl(0.07, 0.03, Vector3(-0.045, 0.012, -0.108), cover, DevKit.UP, 24, 0.008); _flange(k, l, Vector3(-0.045, 0.012, -0.135), 0.048, dark, 4, 0.018)
	for a: float in [58.0, 90.0, 122.0]:                                     # cooling ribs over the big wheel
		var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0); k.box(Vector3(0.026, 0.01, 0.17), Vector3(-0.045, 0.012, 0) + d * 0.14, coat, 0.003, Vector3(0, 0, a))
	k.cyl(0.024, 0.03, Vector3(-0.1, 0.148, -0.03), l.get_("brass"), Vector3(0, 0, 20), 6, 0.004).cyl(0.012, 0.02, Vector3(-0.108, 0.17, -0.03), l.get_("rubber"), Vector3(0, 0, 20), 10, 0.003)
	k.cyl(0.03, 0.014, Vector3(0.198, -0.05, 0.02), l.get_("brass"), Vector3(0, 0, 90), 18, 0.003).cyl(0.02, 0.006, Vector3(0.207, -0.05, 0.02), l.get_("glow:c88a2a:0.35"), Vector3(0, 0, 90), 16, 0.0)
	k.cyl(0.016, 0.02, Vector3(0.198, -0.11, -0.05), l.get_("brass"), Vector3(0, 0, 90), 6, 0.003)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.024, 0.24), Vector3(0.012 + 0.13 * s, -0.157, 0), dark, 0.004); k.box(Vector3(0.028, 0.06, 0.18), Vector3(0.012 + 0.1 * s, -0.125, 0), coat, 0.006)
		for z: float in [-0.095, 0.095]: DevKit.bolt(k, 0.013, Vector3(0.012 + 0.145 * s, -0.145, z), steel)
	if old:
		k.tube(PackedVector3Array([Vector3(0.09, 0.05, -0.04), Vector3(0.12, 0.17, -0.05), Vector3(0.15, 0.22, -0.03)]), 0.012, steel, 8, 0.03)     # the reversing lever
		k.sphere(0.028, Vector3(0.15, 0.225, -0.03), l.paint("9a2a18"), 12).box(Vector3(0.07, 0.03, 0.05), Vector3(0.09, 0.05, -0.04), dark, 0.006)
		_plate(k, l, "TRAWLWERK\n1968", Vector3(0.033, -0.085, 0.099), Vector3.ZERO, Vector2(0.11, 0.062))
		_patina(k, l, "rust", [[Vector3(0.11, 0.055, 0.094), 0.035, Vector3(-40, 0, 0)], [Vector3(-0.15, -0.06, 0.096), 0.03, Vector3.ZERO], [Vector3(-0.15, 0.1, 0.03), 0.04, Vector3(-60, -45, 0)], [Vector3(0.195, -0.02, -0.05), 0.03, Vector3(0, 90, 0)], [Vector3(-0.04, 0.147, 0.04), 0.035, Vector3(-90, 0, 0)]])
		_patina(k, l, "tint:paint_white:4f9a80", [[Vector3(-0.07, 0.06, 0.183), 0.014, Vector3.ZERO]])
	else:
		_plate(k, l, "GEARBOX\n6 : 1", Vector3(0.033, -0.085, 0.099), Vector3.ZERO, Vector2(0.1, 0.06))
		k.ring(0.106, 0.008, Vector3(-0.045, 0.012, 0.095), l.paint("e06a24"), DevKit.UP, 30, 6)

## Three broad leaf blades on a hub. The brass one from a wreck is twice the size, filed by hand and green in the corners.
static func _propeller(k: MeshKit, l: Look, brass: bool) -> void:
	k.xf = k.xf.translated_local(hub("part_propeller_brass") if brass else Vector3.ZERO)
	var mat := l.get_("tint:brass:e8b85e:1.6") if brass else l.get_("steel"); var s := 1.8 if brass else 1.0
	var tip := mat if brass else l.paint("e06a24")
	_blades(k, 3, func() -> void:
		var chords := [0.055 * s, 0.115 * s, 0.165 * s, 0.17 * s, 0.14 * s, 0.055 * s]
		_blade(k, mat, 0.04 * s, 0.236 * s, chords, 40.0, 17.0, 0.022 * s, 0.0, 0.84)
		_blade(k, tip, 0.04 * s, 0.236 * s, chords, 40.0, 17.0, 0.022 * s, 0.84, 1.0))
	k.cyl(0.062 * s, 0.115 * s, Vector3.ZERO, mat, DevKit.UP, 28, 0.008 * s)
	k.lathe(PackedVector2Array([Vector2(0.056 * s, 0.057 * s), Vector2(0.05 * s, 0.09 * s), Vector2(0.03 * s, 0.118 * s), Vector2(0.0, 0.128 * s)]), Vector3.ZERO, mat if brass else l.paint("e06a24"), DevKit.UP, 24, true)
	_flange(k, l, Vector3(0, 0, -0.068 * s), 0.052 * s, l.get_("steel_dark"), 6, 0.02 * s)
	k.ring(0.063 * s, 0.006 * s, Vector3(0, 0, 0.045 * s), l.get_("steel_dark"), DevKit.UP, 28, 6)
	if brass:
		k.cyl(0.035, 0.05, Vector3(0, 0, 0.228), l.get_("tint:brass:d8a850:1.3"), DevKit.UP, 6, 0.008)     # the great nut
		var spots := []
		for i in 3:
			var a := TAU * i / 3.0 + 0.2; var d := Vector3(-sin(a), cos(a), 0)
			spots.append([d * 0.1 + Vector3(0, 0, 0.042), 0.03, Vector3(0, 28, rad_to_deg(a))])
		spots.append([Vector3(0.11, 0.0, 0.01), 0.026, Vector3(0, 90, 0)])
		_patina(k, l, "tint:paint_white:4f9a80", spots)

## Turbine wheel. Standard: five cream blades with orange tips. The aircraft one: three long dark blades, yellow tips, polished spinner.
static func _rotor(k: MeshKit, l: Look, aircraft: bool) -> void:
	if aircraft:
		k.xf = k.xf.translated_local(hub("part_rotor_aircraft"))
		var blade := l.get_("tint:paint_dark:3a3f44")
		_blades(k, 3, func() -> void:
			var chords := [0.05, 0.075, 0.108, 0.1, 0.078, 0.02]
			_blade(k, blade, 0.085, 0.43, chords, 60.0, 16.0, 0.024, 0.0, 0.84)
			_blade(k, l.paint("e8b824"), 0.085, 0.43, chords, 60.0, 16.0, 0.024, 0.84, 1.0)
			k.cyl(0.034, 0.07, Vector3(0, 0.095, 0), l.get_("steel"), Vector3.ZERO, 16, 0.006).cyl(0.042, 0.018, Vector3(0, 0.108, 0), l.get_("steel_dark"), Vector3.ZERO, 16, 0.003))
		k.cyl(0.086, 0.1, Vector3(0, 0, -0.01), l.get_("steel_dark"), DevKit.UP, 28, 0.01)
		k.lathe(PackedVector2Array([Vector2(0.093, 0.035), Vector2(0.088, 0.08), Vector2(0.066, 0.135), Vector2(0.034, 0.175), Vector2(0.0, 0.19)]), Vector3.ZERO, l.get_("steel"), DevKit.UP, 28, true)
		k.ring(0.092, 0.007, Vector3(0, 0, 0.04), l.paint("9a2a18"), DevKit.UP, 28, 6)
		_flange(k, l, Vector3(0, 0, -0.075), 0.075, l.get_("steel"), 8, 0.024)
		_patina(k, l, "rust", [[Vector3(0.05, 0.02, 0.135), 0.022, Vector3(20, 40, 0)], [Vector3(-0.03, -0.07, 0.11), 0.018, Vector3(45, -20, 0)], [Vector3(0.0, 0.28, 0.02), 0.02, Vector3(0, 30, 90)]])
		return
	var cream := l.paint("e8dfc8"); var orange := l.paint("e06a24")
	_blades(k, 5, func() -> void:
		var chords := [0.05, 0.086, 0.108, 0.102, 0.07]
		_blade(k, cream, 0.055, 0.235, chords, 56.0, 24.0, 0.018, 0.0, 0.76)
		_blade(k, orange, 0.055, 0.235, chords, 56.0, 24.0, 0.018, 0.76, 1.0))
	k.cyl(0.078, 0.082, Vector3.ZERO, l.get_("steel_dark"), DevKit.UP, 28, 0.008)
	k.lathe(PackedVector2Array([Vector2(0.074, 0.04), Vector2(0.068, 0.058), Vector2(0.045, 0.088), Vector2(0.022, 0.103), Vector2(0.0, 0.107)]), Vector3.ZERO, orange, DevKit.UP, 24, true)
	DevKit.bolt_circle(k, 0.063, 5, Vector3(0, 0, 0.05), Vector3.ZERO, 0.01, l.get_("steel"))
	_flange(k, l, Vector3(0, 0, -0.048), 0.058, l.get_("steel"), 6, 0.018)

## Snail-shaped centrifugal pump: inlet on the face, outlet up, bearing housing behind, bolted feet.
static func _pump(k: MeshKit, l: Look) -> void:
	var coat := l.paint("2f62a8"); var steel := l.get_("steel"); var dark := l.get_("steel_dark")
	var sec := []
	for i in 25:
		var t := i / 24.0; var a := deg_to_rad(90.0 - 335.0 * (1.0 - t)); var rr := lerpf(0.032, 0.062, t); var rad := Vector3(cos(a), sin(a), 0); var c := rad * (0.075 + rr * 0.62)
		var row := PackedVector3Array()
		for j in 12: var b := TAU * j / 12.0; row.append(c + rad * cos(b) * rr + Vector3(0, 0, sin(b) * rr * 0.92))
		sec.append(row)
	DevKit.loft(k, sec, coat)
	k.cyl(0.095, 0.075, Vector3.ZERO, coat, DevKit.UP, 30, 0.012)
	k.cyl(0.092, 0.018, Vector3(0, 0, 0.045), l.paint("e8dfc8"), DevKit.UP, 30, 0.005); DevKit.bolt_circle(k, 0.078, 8, Vector3(0, 0, 0.054), Vector3.ZERO, 0.0095, steel)
	k.cyl(0.048, 0.06, Vector3(0, 0, 0.07), coat, DevKit.UP, 20, 0.004); _flange(k, l, Vector3(0, 0, 0.108), 0.068, coat, 6, 0.022); k.cyl(0.032, 0.006, Vector3(0, 0, 0.128), l.get_("black"), DevKit.UP, 18, 0.0)
	k.cyl(0.052, 0.11, Vector3(0.121, 0.095, 0), coat, Vector3.ZERO, 22, 0.004)                      # outlet neck
	k.cyl(0.074, 0.024, Vector3(0.121, 0.158, 0), coat, Vector3.ZERO, 24, 0.005).cyl(0.034, 0.008, Vector3(0.121, 0.173, 0), l.get_("black"), Vector3.ZERO, 18, 0.0)
	DevKit.bolt_circle(k, 0.057, 6, Vector3(0.121, 0.17, 0), Vector3(-90, 0, 0), 0.008, steel)
	k.cyl(0.06, 0.1, Vector3(0, 0, -0.09), dark, DevKit.UP, 22, 0.008)
	for z: float in [-0.065, -0.09, -0.115]: k.cyl(0.075, 0.008, Vector3(0, 0, z), dark, DevKit.UP, 24, 0.002)
	_shaft(k, l, Vector3(0, 0, -0.19), 0.022, 0.05); k.cyl(0.042, 0.03, Vector3(0, 0, -0.165), l.get_("brass"), DevKit.UP, 18, 0.004)
	k.box(Vector3(0.24, 0.022, 0.2), Vector3(0.012, -0.168, -0.045), dark, 0.004); k.box(Vector3(0.05, 0.085, 0.06), Vector3(0, -0.12, -0.09), dark, 0.008); k.box(Vector3(0.11, 0.07, 0.04), Vector3(0.0, -0.125, 0), coat, 0.008)
	for x: float in [-0.085, 0.11]: for z: float in [-0.12, 0.03]: DevKit.bolt(k, 0.012, Vector3(x, -0.157, z), steel)
	_plate(k, l, "PUMP", Vector3(0, -0.045, 0.058), Vector3.ZERO, Vector2(0.08, 0.034))

## Relays, porcelain fuses, a knife switch and copper busbars on one bakelite plate.
static func _board(k: MeshKit, l: Look) -> void:
	var cream := l.paint("e8dfc8"); var black := l.get_("black"); var copper := l.get_("copper"); var brass := l.get_("brass"); var steel := l.get_("steel")
	k.box(Vector3(0.46, 0.37, 0.04), Vector3(0, 0, -0.02), cream, 0.012).box(Vector3(0.41, 0.32, 0.014), Vector3(0, 0, 0.004), black, 0.004)
	DevKit.bolt_frame(k, Vector2(0.44, 0.35), 3, 2, Vector3(0, 0, 0.0), Vector3.ZERO, 0.01, steel)
	for i in 3:                                               # fuses in clips
		var x := -0.155 + 0.066 * i
		k.cyl(0.023, 0.085, Vector3(x, 0.075, 0.038), l.paint("f4f0e4"), Vector3.ZERO, 16, 0.004)
		for s: float in [-1.0, 1.0]: k.cyl(0.026, 0.022, Vector3(x, 0.075 + 0.047 * s, 0.038), brass, Vector3.ZERO, 14, 0.003).box(Vector3(0.026, 0.018, 0.03), Vector3(x, 0.075 + 0.05 * s, 0.022), copper, 0.002)
		k.box(Vector3(0.03, 0.012, 0.004), Vector3(x, 0.075, 0.061), l.paint("9a2a18"), 0.0)
	for i in 2:                                               # relays under their covers
		var x := 0.06 + 0.096 * i
		k.box(Vector3(0.078, 0.11, 0.05), Vector3(x, 0.07, 0.035), l.paint("e06a24") if i == 1 else l.paint("5a656c"), 0.012)
		k.box(Vector3(0.05, 0.045, 0.006), Vector3(x, 0.085, 0.062), l.get_("glass_dark"), 0.002); k.cyl(0.01, 0.014, Vector3(x, 0.033, 0.065), brass, DevKit.UP, 10, 0.002)
		for t: float in [-0.02, 0.02]: k.cyl(0.008, 0.02, Vector3(x + t, 0.135, 0.035), brass, Vector3.ZERO, 8, 0.0)
	for i in 3:
		var y := -0.04 - 0.034 * i
		k.box(Vector3(0.21, 0.013, 0.012), Vector3(0.085, y, 0.024), copper, 0.002)
		for x: float in [-0.01, 0.075, 0.18]: DevKit.bolt(k, 0.008, Vector3(x, y, 0.03), steel)
	for x: float in [-0.125, -0.06]:                           # the knife switch
		k.box(Vector3(0.016, 0.1, 0.008), Vector3(x, -0.06, 0.045), copper, 0.002, Vector3(-24, 0, 0))
		for y: float in [-0.11, -0.018]: k.box(Vector3(0.03, 0.022, 0.03), Vector3(x, y, 0.022), brass, 0.003)
	k.box(Vector3(0.11, 0.022, 0.022), Vector3(-0.092, -0.022, 0.068), l.paint("9a2a18"), 0.008)
	for i in 3: k.tube(PackedVector3Array([Vector3(-0.155 + 0.066 * i, 0.018, 0.02), Vector3(-0.155 + 0.066 * i, -0.005 - 0.012 * i, 0.028), Vector3(0.0, -0.005 - 0.012 * i, 0.028)]), 0.0065, l.paint(["9a2a18", "2f62a8", "e8b824"][i]), 6, 0.02)
	k.cyl(0.022, 0.016, Vector3(0.17, -0.135, 0.018), brass, DevKit.UP, 18, 0.003).sphere(0.015, Vector3(0.17, -0.135, 0.03), l.get_("glow:ffa030:1.4"), 12)
	_plate(k, l, "SWITCHBOARD", Vector3(0.0, -0.163, 0.012), Vector3.ZERO, Vector2(0.17, 0.03))
	for x: float in [-0.14, -0.047, 0.047, 0.14]: _gland(k, l, Vector3(x, -0.19, -0.02), Vector3(90, 0, 0), 0.017, brass)

## Four cells strapped in a steel tray, linked in series. The survey pack is taller, caged and cream.
static func _cells(k: MeshKit, l: Look, lander: bool) -> void:
	var body := l.paint("e8dfc8") if lander else l.paint("e8b824"); var cap := l.paint("e06a24") if lander else l.paint("2c3136")
	var dark := l.get_("steel_dark"); var copper := l.get_("copper"); var brass := l.get_("brass")
	var tall := 0.215 if lander else 0.19
	k.box(Vector3(0.46, 0.035, 0.235), Vector3(0, -0.13, 0), dark, 0.008)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.46, 0.055, 0.012), Vector3(0, -0.095, 0.116 * s), dark, 0.003); k.box(Vector3(0.012, 0.055, 0.235), Vector3(0.226 * s, -0.095, 0), dark, 0.003)
	for i in 4:
		var x := -0.162 + 0.108 * i; var top := -0.112 + tall
		k.box(Vector3(0.096, tall, 0.2), Vector3(x, -0.112 + tall * 0.5, 0), body, 0.016)
		k.box(Vector3(0.1, 0.04, 0.204), Vector3(x, top, 0), cap, 0.012)
		for z: float in [-0.022, 0.022]: k.box(Vector3(0.07, 0.008, 0.008), Vector3(x, -0.04, 0.1 + z * 0.08 + z), body, 0.002)
		for z: float in [-0.05, 0.05]: k.cyl(0.016, 0.03, Vector3(x, top + 0.028, z), brass, Vector3.ZERO, 8, 0.002); k.cyl(0.021, 0.008, Vector3(x, top + 0.022, z), l.paint("9a2a18") if (z > 0) == (i % 2 == 0) else l.get_("rubber"), Vector3.ZERO, 14, 0.0)
		if i < 3: k.box(Vector3(0.12, 0.009, 0.026), Vector3(x + 0.054, top + 0.042, 0.05 if i % 2 == 0 else -0.05), copper, 0.002)
		if l.lettering: DevKit.text(k, "%d" % (i + 1), Vector3(x, -0.005, 0.101), Vector3.ZERO, 0.055)
	k.box(Vector3(0.47, 0.04, 0.008), Vector3(0, -0.072, 0.123), l.paint("e06a24") if not lander else dark, 0.002)
	for s: float in [-1.0, 1.0]: DevKit.handle(k, 0.14, Vector3(0.224 * s, -0.04, 0), Vector3(0, 90 * s, 0), l.get_("steel"), 0.007, 0.012)
	if lander:
		var tube := l.paint("e06a24"); var top := -0.112 + tall + 0.085
		for x: float in [-0.228, 0.228]: k.tube(PackedVector3Array([Vector3(x, -0.12, 0.118), Vector3(x, top, 0.095), Vector3(x, top, -0.095), Vector3(x, -0.12, -0.118)]), 0.011, tube, 8, 0.04)
		k.cyl(0.011, 0.456, Vector3(0, top, 0.02), tube, Vector3(0, 0, 90), 8, 0.0)
		_plate(k, l, "SURVEY  24 V", Vector3(0.0, -0.11, 0.131), Vector3.ZERO, Vector2(0.19, 0.042))
		_patina(k, l, "rust", [[Vector3(-0.19, -0.105, 0.124), 0.025, Vector3.ZERO], [Vector3(0.17, -0.02, 0.102), 0.022, Vector3.ZERO], [Vector3(0.228, -0.09, 0.05), 0.028, Vector3(0, 90, 0)]])

## Three brass gauges on a cream plate with their sensing lines below.
static func _gauges(k: MeshKit, l: Look) -> void:
	var cream := l.paint("e8dfc8"); var brass := l.get_("brass"); var copper := l.get_("copper"); var black := l.get_("black")
	k.box(Vector3(0.47, 0.2, 0.03), Vector3(0, -0.01, -0.035), cream, 0.012).box(Vector3(0.47, 0.022, 0.034), Vector3(0, 0.082, -0.035), l.paint("e06a24"), 0.004)
	DevKit.bolt_frame(k, Vector2(0.445, 0.17), 2, 2, Vector3(0, -0.015, -0.019), Vector3.ZERO, 0.009, l.get_("steel"))
	var i := 0
	for g: Array in [[-0.16, -0.015, 0.064, -55.0], [0.0, 0.012, 0.096, 20.0], [0.16, -0.015, 0.064, 65.0]]:
		var c := Vector3(g[0], g[1], 0.008); var r: float = g[2]
		k.cyl(r, 0.06, c + Vector3(0, 0, -0.022), l.get_("steel_dark"), DevKit.UP, 28, 0.006)
		k.pipe_ring(r * 1.06, r * 0.84, 0.026, c + Vector3(0, 0, 0.016), brass, DevKit.UP, 32)
		k.cyl(r * 0.86, 0.006, c + Vector3(0, 0, 0.012), l.paint("f6f1e2"), DevKit.UP, 30, 0.0)
		for t in 9:
			var a := -120.0 + 30.0 * t; var d := Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0)
			k.box(Vector3(r * 0.045, r * 0.16, 0.002), c + d * r * 0.66 + Vector3(0, 0, 0.0158), l.paint("c4261a") if t > 6 else black, 0.0, Vector3(0, 0, -a))
		var n := deg_to_rad(float(g[3])); var nd := Vector3(sin(n), cos(n), 0)
		k.box(Vector3(r * 0.07, r * 0.8, 0.004), c + nd * r * 0.25 + Vector3(0, 0, 0.02), black, 0.0, Vector3(0, 0, -g[3]))
		k.cyl(r * 0.11, 0.01, c + Vector3(0, 0, 0.022), brass, DevKit.UP, 12, 0.002)
		k.tube(PackedVector3Array([c + Vector3(0, -r, -0.02), Vector3(g[0], -0.14, -0.012), Vector3(-0.05 + 0.05 * i, -0.17, -0.012), Vector3(-0.05 + 0.05 * i, -0.19, -0.012)]), 0.008, copper, 8, 0.035)
		k.cyl(0.015, 0.02, c + Vector3(0, -r - 0.014, -0.02), brass, Vector3.ZERO, 6, 0.002); i += 1
	k.box(Vector3(0.16, 0.026, 0.035), Vector3(0, -0.19, -0.012), brass, 0.005)
	for x: float in [-0.1, 0.1]: _wheel(k, l, 0.022, Vector3(x * 1.0, -0.078, -0.019), Vector3.ZERO, l.paint("9a2a18"), 4, 0.025)

# ------------------------------------------------------------------------------------------------- the big ones from wrecks
## Salvage barge winch: a ribbed lifting motor, a reduction case and a drum still wound with wire.
static func _winch(k: MeshKit, l: Look) -> void:
	var coat := l.paint("a8482a"); var steel := l.get_("steel"); var dark := l.get_("steel_dark"); var rust := l.get_("rust")
	k.cyl(0.175, 0.3, Vector3(0, 0, -0.21), coat, DevKit.UP, 32, 0.02)
	for i in 8: k.cyl(0.2, 0.014, Vector3(0, 0, -0.325 + 0.033 * i), coat, DevKit.UP, 32, 0.004)
	k.cyl(0.13, 0.07, Vector3(0, 0, -0.385), dark, DevKit.UP, 28, 0.025); DevKit.bolt_circle(k, 0.09, 6, Vector3(0, 0, -0.42), Vector3(0, 180, 0), 0.016, steel)
	k.box(Vector3(0.16, 0.085, 0.16), Vector3(0, 0.225, -0.22), coat, 0.014).box(Vector3(0.175, 0.018, 0.175), Vector3(0, 0.275, -0.22), dark, 0.004)
	_gland(k, l, Vector3(0.08, 0.225, -0.22), Vector3(0, 90, 0), 0.026, l.get_("brass"))
	k.tube(PackedVector3Array([Vector3(0.11, 0.225, -0.22), Vector3(0.22, 0.2, -0.24), Vector3(0.21, 0.0, -0.36), Vector3(0.17, -0.12, -0.4)]), 0.022, l.get_("rubber"), 10, 0.07)
	k.box(Vector3(0.38, 0.36, 0.11), Vector3(0, 0, -0.005), dark, 0.05)                              # reduction case
	DevKit.bolt_frame(k, Vector2(0.32, 0.3), 3, 3, Vector3(0, 0, 0.05), Vector3.ZERO, 0.017, steel)
	k.cyl(0.092, 0.31, Vector3(0, 0, 0.215), steel, DevKit.UP, 24, 0.004)
	for i in 17: k.ring(0.108 + (0.008 if i % 3 == 0 else 0.0), 0.0095, Vector3(0, 0, 0.078 + 0.017 * i), l.get_("tint:steel_dark:8a8078"), DevKit.UP, 26, 6)
	for z: float in [0.062, 0.374]:
		k.cyl(0.175, 0.024, Vector3(0, 0, z), coat, DevKit.UP, 32, 0.005)
		DevKit.bolt_circle(k, 0.14, 6, Vector3(0, 0, z + 0.012), Vector3.ZERO, 0.014, steel)
	k.cyl(0.045, 0.05, Vector3(0, 0, 0.41), l.get_("brass"), DevKit.UP, 6, 0.008)
	k.tube(PackedVector3Array([Vector3(0.1, 0.03, 0.24), Vector3(0.21, -0.04, 0.24), Vector3(0.22, -0.18, 0.28)]), 0.0095, l.get_("tint:steel_dark:8a8078"), 6, 0.08)
	k.ring(0.035, 0.012, Vector3(0.222, -0.213, 0.282), l.paint("e8b824"), DevKit.UP, 16, 8)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.07, 0.035, 0.82), Vector3(0.15 * s, -0.235, -0.005), l.paint("3a4046"), 0.008)
		for z: float in [-0.21, 0.0, 0.36]: k.box(Vector3(0.045, 0.085, 0.06), Vector3(0.13 * s, -0.19, z), dark, 0.008)
	k.box(Vector3(0.34, 0.03, 0.06), Vector3(0, -0.235, -0.35), dark, 0.006)
	_plate(k, l, "BARGE WINCH\n12 kW  1971", Vector3(0.205, 0.0, -0.2), Vector3(0, 90, 0), Vector2(0.19, 0.095))
	_patina(k, l, "rust", [[Vector3(0.12, 0.14, -0.3), 0.055, Vector3(-48, 40, 0)], [Vector3(-0.19, 0.06, -0.14), 0.05, Vector3(0, -90, 0)], [Vector3(0.12, 0.13, 0.054), 0.045, Vector3.ZERO], [Vector3(-0.1, 0.145, 0.375), 0.04, Vector3(0, 0, 40)], [Vector3(0.07, -0.13, -0.362), 0.05, Vector3(0, 180, 0)]])
	_patina(k, l, "tint:paint_white:4f9a80", [[Vector3(0.0, -0.035, 0.424), 0.022, Vector3.ZERO]])

## Diver's air pump: two brass cylinders, a red beam, a spoked flywheel with a wooden grip, its own gauge.
static func _dive_pump(k: MeshKit, l: Look) -> void:
	var brass := l.get_("tint:brass:e8b05c:1.5"); var teal := l.paint("2e6670"); var steel := l.get_("steel"); var red := l.paint("9a2a18")
	k.box(Vector3(0.36, 0.05, 0.26), Vector3(-0.02, -0.19, 0), l.paint("6a4226"), 0.01)
	k.box(Vector3(0.3, 0.06, 0.16), Vector3(-0.04, -0.135, 0), teal, 0.012)
	for x: float in [-0.115, 0.035]:
		k.cyl(0.063, 0.19, Vector3(x, -0.01, 0.0), brass, Vector3.ZERO, 26, 0.006)
		for y: float in [-0.095, 0.082]: k.cyl(0.076, 0.022, Vector3(x, y, 0), brass, Vector3.ZERO, 26, 0.004); DevKit.bolt_circle(k, 0.067, 6, Vector3(x, y + 0.011, 0), Vector3(-90, 0, 0), 0.0075, steel)
		k.cyl(0.014, 0.085, Vector3(x, 0.135, 0), steel, Vector3.ZERO, 12, 0.0)
	k.box(Vector3(0.24, 0.035, 0.045), Vector3(-0.04, 0.185, 0), red, 0.01, Vector3(0, 0, 5))
	k.box(Vector3(0.028, 0.34, 0.05), Vector3(-0.04, 0.02, -0.075), teal, 0.008); k.cyl(0.02, 0.1, Vector3(-0.04, 0.185, -0.04), steel, DevKit.UP, 12, 0.004)
	k.cyl(0.02, 0.29, Vector3(0.05, -0.02, -0.065), steel, Vector3(0, 0, 90), 12, 0.003)
	_wheel(k, l, 0.155, Vector3(0.15, -0.02, -0.035), Vector3(0, 90, 0), red, 5, 0.06)
	k.cyl(0.016, 0.07, Vector3(0.245, 0.09, -0.035), l.paint("6a4226"), Vector3(0, 0, 90), 12, 0.006)
	k.tube(PackedVector3Array([Vector3(-0.115, -0.08, 0.06), Vector3(-0.115, -0.12, 0.11), Vector3(0.035, -0.12, 0.11), Vector3(0.035, -0.08, 0.06)]), 0.017, l.get_("copper"), 10, 0.035)
	k.cyl(0.024, 0.05, Vector3(-0.04, -0.12, 0.13), brass, DevKit.UP, 6, 0.004)
	k.cyl(0.05, 0.03, Vector3(-0.04, 0.06, 0.066), brass, DevKit.UP, 24, 0.004).cyl(0.04, 0.004, Vector3(-0.04, 0.06, 0.083), l.paint("f6f1e2"), DevKit.UP, 24, 0.0)
	k.box(Vector3(0.004, 0.034, 0.003), Vector3(-0.031, 0.072, 0.087), l.get_("black"), 0.0, Vector3(0, 0, -36))
	k.cyl(0.009, 0.08, Vector3(-0.04, 0.0, 0.04), brass, Vector3.ZERO, 8, 0.0)
	_plate(k, l, "DIVE AIR 1962", Vector3(-0.05, -0.19, 0.133), Vector3.ZERO, Vector2(0.17, 0.038))
	_patina(k, l, "tint:paint_white:4f9a80", [[Vector3(-0.13, -0.05, 0.061), 0.028, Vector3(0, -14, 0)], [Vector3(0.05, 0.03, 0.062), 0.024, Vector3(0, 12, 0)], [Vector3(0.09, -0.08, 0.04), 0.02, Vector3(0, 60, 0)]])
	_patina(k, l, "rust", [[Vector3(0.08, -0.14, 0.082), 0.026, Vector3.ZERO], [Vector3(-0.17, -0.135, 0.082), 0.022, Vector3.ZERO]])
