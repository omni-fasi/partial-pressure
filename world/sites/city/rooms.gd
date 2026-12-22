extends RefCounted
## Haldane inside: what each building held when it was left, one mesh per building drawn only near it, the turbine sets, and the
## things the diver can take: drawings, stores, papers and scrap. Built in the town's structure frame.
const Plan := preload("res://world/sites/city/plan.gd")
const Props := preload("res://world/sites/props.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const C := 2.5
const F := 0.07                                   ## floor plate surface
const UP := 2.5 + 0.07                            ## upper floor surface
const NEAR := 36.0                                ## m: interiors are not drawn further than this
const INK := Color(0.07, 0.11, 0.2)
const CREAM := Color(0.9, 0.88, 0.8)
## Collision of the turbine set: [size, centre] in its own frame (it stands on its origin, long along x).
const TURBINE_BOXES := [[Vector3(4.6, 0.3, 1.5), Vector3(0, 0.15, 0)], [Vector3(1.8, 1.3, 1.3), Vector3(-1.0, 0.95, 0)],
	[Vector3(1.6, 1.4, 1.2), Vector3(0.9, 1.0, 0)], [Vector3(0.4, 1.8, 1.9), Vector3(1.9, 1.05, 0)]]

static func build(s: Node) -> void:
	for bid: String in Plan.B:
		var k := MeshKit.new()
		match bid:
			"dorm_b": _dorm(k, Plan.B[bid], true)
			"dorm_a": _dorm(k, Plan.B[bid], false)
			"mess": _mess(k)
			"workshop": _workshop(k)
			"power": _power(k)
			"admin": _admin(k)
			"lab": _lab(k)
			"dock": _dock_office(k)
		var m := k.node(true); m.name = "inside_" + bid; m.transform = s._grid()
		m.visibility_range_end = NEAR; m.visibility_range_end_margin = 6.0; m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		s.add_child(m)

## Moves the kit's frame to a piece of furniture: at `p`, turned `ry` degrees about y. Returns the kit for chaining.
static func at(k: MeshKit, p: Vector3, ry := 0.0) -> MeshKit:
	k.xf = Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), p); return k
static func done(k: MeshKit) -> void: k.xf = Transform3D.IDENTITY

# ---- furniture: each faces +z in its own frame, stands on y 0 ----------------------------------------------------------
static func bunk(k: MeshKit, p: Vector3, ry: float, two := true) -> void:
	at(k, p, ry)
	for x: float in [-0.95, 0.95]: for z: float in [-0.42, 0.42]: k.box(Vector3(0.05, 1.75 if two else 0.85, 0.05), Vector3(x, (1.75 if two else 0.85) * 0.5, z), "paint_grey", 0.005)
	for y: float in ([0.35, 1.35] if two else [0.35]):
		k.box(Vector3(1.95, 0.06, 0.88), Vector3(0, y, 0), "steel_dark", 0.01)
		k.box(Vector3(1.85, 0.14, 0.8), Vector3(0, y + 0.1, 0), Mats.tint("insulation", Color(0.42, 0.44, 0.36)), 0.05)
		k.box(Vector3(0.45, 0.1, 0.6), Vector3(-0.68, y + 0.22, 0), Mats.tint("paint_white", Color(0.7, 0.68, 0.6)), 0.04)
	done(k)
static func lockers(k: MeshKit, p: Vector3, ry: float, n: int, open_at := -1) -> void:
	at(k, p, ry)
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.52
		k.box(Vector3(0.5, 1.85, 0.48), Vector3(x, 0.925, 0), "paint_grey" if i % 3 else "paint_teal", 0.01)
		for j in 3: k.box(Vector3(0.3, 0.015, 0.01), Vector3(x, 1.55 + j * 0.05, 0.245), "steel_dark", 0.0)
		if i == open_at: k.box(Vector3(0.48, 1.8, 0.02), Vector3(x + 0.36, 0.925, 0.4), "paint_grey", 0.005, Vector3(0, -70, 0))
		else: k.box(Vector3(0.03, 0.12, 0.03), Vector3(x + 0.18, 1.0, 0.255), "steel", 0.005)
	done(k)
static func table(k: MeshKit, p: Vector3, ry: float, size := Vector2(2.4, 0.8), mat: Variant = "paint_white") -> void:
	at(k, p, ry)
	k.box(Vector3(size.x, 0.05, size.y), Vector3(0, 0.74, 0), mat, 0.01)
	for x: float in [-0.5, 0.5]: for z: float in [-0.5, 0.5]: k.box(Vector3(0.05, 0.72, 0.05), Vector3(x * (size.x - 0.12), 0.36, z * (size.y - 0.12)), "steel_dark", 0.005)
	done(k)
static func bench(k: MeshKit, p: Vector3, ry: float, length := 2.2, tipped := false) -> void:
	at(k, p, ry)
	var rot := Vector3(90, 0, 0) if tipped else Vector3.ZERO
	k.box(Vector3(length, 0.05, 0.3), Vector3(0, 0.15 if tipped else 0.45, 0), "paint_teal", 0.01, rot)
	if not tipped: for x: float in [-0.45, 0.45]: k.box(Vector3(0.05, 0.44, 0.26), Vector3(x * (length - 0.2), 0.22, 0), "steel_dark", 0.005)
	done(k)
static func chair(k: MeshKit, p: Vector3, ry: float, over := false) -> void:
	at(k, p, ry)
	if over:
		k.box(Vector3(0.42, 0.4, 0.04), Vector3(0, 0.03, 0.2), "paint_orange", 0.01, Vector3(90, 0, 0))
		k.box(Vector3(0.42, 0.04, 0.42), Vector3(0, 0.22, -0.02), "paint_orange", 0.01, Vector3(90, 0, 0))
		for x: float in [-0.18, 0.18]: k.cyl(0.012, 0.45, Vector3(x, 0.24, -0.25), "steel", Vector3(90, 0, 0), 6, 0.0)
	else:
		k.box(Vector3(0.42, 0.04, 0.42), Vector3(0, 0.45, 0), "paint_orange", 0.01)
		k.box(Vector3(0.42, 0.36, 0.04), Vector3(0, 0.7, -0.2), "paint_orange", 0.01)
		for x: float in [-0.18, 0.18]: for z: float in [-0.18, 0.18]: k.cyl(0.012, 0.45, Vector3(x, 0.225, z), "steel", Vector3.ZERO, 6, 0.0)
	done(k)
static func desk(k: MeshKit, p: Vector3, ry: float, typewriter := true) -> void:
	at(k, p, ry)
	k.box(Vector3(1.4, 0.04, 0.7), Vector3(0, 0.74, 0), Mats.tint("paint_white", Color(0.5, 0.42, 0.32)), 0.01)
	k.box(Vector3(0.42, 0.72, 0.66), Vector3(0.46, 0.36, 0), "paint_grey", 0.01)
	for j in 3: k.box(Vector3(0.36, 0.2, 0.01), Vector3(0.46, 0.14 + j * 0.23, 0.335), "paint_grey", 0.004)
	k.box(Vector3(0.05, 0.72, 0.62), Vector3(-0.66, 0.36, 0), "steel_dark", 0.005)
	if typewriter:
		k.box(Vector3(0.42, 0.12, 0.34), Vector3(-0.15, 0.82, 0.05), "paint_green", 0.03)
		k.cyl(0.03, 0.46, Vector3(-0.15, 0.9, -0.08), "rubber", Vector3(0, 0, 90), 8, 0.0)
	k.box(Vector3(0.22, 0.01, 0.3), Vector3(0.35, 0.765, -0.05), "paint_white", 0.0, Vector3(0, 12, 0))
	done(k)
static func cabinet(k: MeshKit, p: Vector3, ry: float, n := 4) -> void:
	at(k, p, ry)
	k.box(Vector3(0.48, n * 0.33, 0.62), Vector3(0, n * 0.165, 0), "paint_grey", 0.01)
	for j in n:
		k.box(Vector3(0.42, 0.28, 0.01), Vector3(0, 0.165 + j * 0.33, 0.315), "paint_grey", 0.004)
		k.box(Vector3(0.12, 0.02, 0.02), Vector3(0, 0.22 + j * 0.33, 0.33), "steel", 0.0)
	done(k)
static func shelf(k: MeshKit, p: Vector3, ry: float, w := 1.6, h := 2.0, fill: Variant = "paint_white") -> void:
	at(k, p, ry)
	for x: float in [-w * 0.5, w * 0.5]: k.box(Vector3(0.04, h, 0.42), Vector3(x, h * 0.5, 0), "steel_dark", 0.005)
	var n := int(h / 0.45)
	for j in n + 1:
		var y := 0.08 + j * 0.45
		k.box(Vector3(w, 0.03, 0.42), Vector3(0, y, 0), "steel_dark", 0.004)
		if j < n:
			for i in int(w / 0.3):
				if (i + j) % 4 == 3: continue
				k.box(Vector3(0.24, 0.3, 0.32), Vector3(-w * 0.5 + 0.18 + i * 0.3, y + 0.17, 0), fill, 0.01)
	done(k)
static func ladder(k: MeshKit, x: float, z: float, y0: float, y1: float, ry := 0.0) -> void:
	at(k, Vector3(x, y0, z), ry)
	for sx: float in [-0.22, 0.22]: k.box(Vector3(0.05, y1 - y0, 0.05), Vector3(sx, (y1 - y0) * 0.5, 0), "paint_yellow", 0.005)
	var y := 0.3
	while y < y1 - y0: k.cyl(0.016, 0.44, Vector3(0, y, 0), "steel", Vector3(0, 0, 90), 6, 0.0); y += 0.3
	done(k)
static func notice(k: MeshKit, p: Vector3, ry: float, w := 1.2, h := 0.8) -> void:
	at(k, p, ry)
	k.box(Vector3(w, h, 0.03), Vector3.ZERO, Mats.tint("paint_white", Color(0.5, 0.4, 0.28)), 0.005)
	for i in 5: k.box(Vector3(0.2, 0.28, 0.004), Vector3(-w * 0.35 + i * w * 0.17, 0.12 * ((i % 2) * 2 - 1), 0.02), "paint_white", 0.0, Vector3(0, 0, (i * 7) % 11 - 5))
	done(k)
static func crate(k: MeshKit, p: Vector3, ry: float, size := Vector3(0.9, 0.6, 0.6), mat: Variant = "paint_teal") -> void:
	at(k, p, ry)
	k.box(size, Vector3(0, size.y * 0.5, 0), mat, 0.02)
	k.box(Vector3(size.x + 0.02, 0.05, size.z + 0.02), Vector3(0, size.y - 0.06, 0), "paint_dark", 0.005)
	done(k)
## Silt banked in the corners and a few dropped things: every floor gets some.
static func silt(k: MeshKit, lo: Vector3, hi: Vector3, y: float, seed_: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	var mud := Mats.tint("concrete", Color(0.36, 0.33, 0.27))
	for c: Vector2 in [Vector2(lo.x, lo.z), Vector2(hi.x, lo.z), Vector2(lo.x, hi.z), Vector2(hi.x, hi.z)]:
		var dx := 0.45 if c.x == lo.x else -0.45; var dz := 0.45 if c.y == lo.z else -0.45
		k.box(Vector3(1.3, 0.14, 1.3), Vector3(c.x + dx, y + 0.03, c.y + dz), mud, 0.06, Vector3(0, 45, 0))
	for i in 5:
		k.box(Vector3(r.randf_range(0.15, 0.4), 0.02, r.randf_range(0.2, 0.32)), Vector3(r.randf_range(lo.x + 0.6, hi.x - 0.6), y + 0.01, r.randf_range(lo.z + 0.6, hi.z - 0.6)), "paint_white", 0.0, Vector3(0, r.randf() * 180.0, 0))

# ---- buildings --------------------------------------------------------------------------------------------------------
static func box_of(b: Dictionary, y: int) -> Array:
	var lo: Vector3i = b.lo; var hi: Vector3i = b.hi
	return [Vector3(lo.x * C + 0.08, y * C + F, lo.z * C + 0.08), Vector3((hi.x + 1) * C - 0.08, y * C + F, (hi.z + 1) * C - 0.08)]

static func _dorm(k: MeshKit, b: Dictionary, west: bool) -> void:
	var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	# ground floor: lockers on the tube wall, wash stalls at one end, a table
	lockers(k, Vector3(lo.x + 3.2, F, lo.z + 0.3), 0.0, 6, 2)
	for i in 3:
		var sx := hi.x - 0.6 - i * 1.0
		k.box(Vector3(0.04, 2.0, 1.4), Vector3(sx - 0.5, F + 1.0, hi.z - 0.75), "paint_white", 0.005)
		k.box(Vector3(0.5, 0.3, 0.4), Vector3(sx, F + 0.8, hi.z - 0.25), "ceramic", 0.05)
	table(k, Vector3(lo.x + 2.2, F, lo.z + 3.2), 0.0, Vector2(1.6, 0.8))
	chair(k, Vector3(lo.x + 1.7, F, lo.z + 3.9), 180.0); chair(k, Vector3(lo.x + 2.9, F, lo.z + 2.5), 20.0, true)
	notice(k, Vector3(lo.x + 0.1, F + 1.5, lo.z + 2.6), 90.0)
	silt(k, lo, hi, F, 11 if west else 12)
	# the hatch up: a ladder under it
	var h: Vector3i = Plan.TRAPPED["dorm_b_up" if west else "dorm_a_up"].hatch
	ladder(k, (h.x + 0.5) * C, (h.z + 0.5) * C - 0.6, F, UP + 0.4, 0.0)
	var ulo := Vector3(lo.x, UP, lo.z); var uhi := Vector3(hi.x, UP, hi.z)
	if west:                       # dormitory B upstairs: bunks on the street side, a desk, drawers and one more bunk by the tube
		for x: float in [2.6, 5.1, 7.6]: bunk(k, Vector3(ulo.x + x, UP, uhi.z - 0.5), 0.0)
		desk(k, Vector3(ulo.x + 4.0, UP, ulo.z + 0.45), 180.0, false)
		cabinet(k, Vector3(ulo.x + 5.6, UP, ulo.z + 0.35), 180.0, 3)
		bunk(k, Vector3(ulo.x + 8.4, UP, ulo.z + 0.5), 180.0, false)
		k.box(Vector3(0.3, 0.2, 0.2), Vector3(ulo.x + 3.7, UP + 0.86, ulo.z + 0.5), "paint_red", 0.02)       # a radio
	else:                          # dormitory A upstairs: the old dormitory west of the bulkhead, the KESTREL crew's room east of it
		bunk(k, Vector3(ulo.x + 1.3, UP, uhi.z - 0.5), 0.0)
		table(k, Vector3(ulo.x + 2.9, UP, ulo.z + 1.5), 90.0, Vector2(1.4, 0.8))
		chair(k, Vector3(ulo.x + 3.6, UP, ulo.z + 1.3), -90.0); chair(k, Vector3(ulo.x + 2.2, UP, ulo.z + 1.9), 80.0, true)
		cabinet(k, Vector3(ulo.x + 0.4, UP, ulo.z + 0.35), 180.0, 3)
		var bx := 8.0 * C + 0.09
		k.box(Vector3(0.02, 0.34, 1.9), Vector3(bx, UP + 1.95, 5.0), "paint_yellow", 0.004)
		DevKit.text(k, "KESTREL CREW. KEEP THE HATCH SHUT", Vector3(bx + 0.012, UP + 1.95, 5.0), Vector3(0, 90, 0), 0.09, INK)
		crate(k, Vector3(21.9, UP, 4.4), 0.0, Vector3(0.7, 0.45, 0.5), "paint_orange")
	silt(k, ulo, uhi, UP, 13 if west else 14)

static func _mess(k: MeshKit) -> void:
	var b: Dictionary = Plan.B.mess; var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	# galley along the tube wall: counters, a range, a hood, a sink
	k.box(Vector3(2.8, 0.9, 0.7), Vector3(lo.x + 3.3, F + 0.45, lo.z + 0.4), "steel", 0.01)
	k.box(Vector3(1.2, 0.95, 0.75), Vector3(lo.x + 1.2, F + 0.475, lo.z + 0.42), "paint_dark", 0.02)
	for i in 4: k.cyl(0.12, 0.02, Vector3(lo.x + 0.9 + (i % 2) * 0.55, F + 0.96, lo.z + 0.25 + (i / 2) * 0.35), "black", Vector3.ZERO, 12, 0.0)
	k.box(Vector3(1.4, 0.4, 0.8), Vector3(lo.x + 1.2, F + 2.1, lo.z + 0.45), "steel", 0.02)
	k.box(Vector3(0.6, 0.18, 0.45), Vector3(lo.x + 3.6, F + 0.84, lo.z + 0.4), "steel_dark", 0.01)
	# serving counter across, with the menu board above
	k.box(Vector3(5.0, 1.05, 0.5), Vector3(lo.x + 3.0, F + 0.525, lo.z + 2.0), "paint_white", 0.02)
	k.box(Vector3(5.1, 0.05, 0.6), Vector3(lo.x + 3.0, F + 1.07, lo.z + 2.0), "steel", 0.01)
	k.box(Vector3(1.4, 0.7, 0.03), Vector3(lo.x + 2.0, F + 1.9, lo.z + 0.1), "paint_dark", 0.01)
	DevKit.text(k, "TODAY", Vector3(lo.x + 2.0, F + 2.1, lo.z + 0.12), Vector3.ZERO, 0.1, CREAM)
	DevKit.text(k, "FISH PIE", Vector3(lo.x + 2.0, F + 1.92, lo.z + 0.12), Vector3.ZERO, 0.1, CREAM)
	DevKit.text(k, "PEAS", Vector3(lo.x + 2.0, F + 1.76, lo.z + 0.12), Vector3.ZERO, 0.1, CREAM)
	# four long tables with benches, the last ones knocked about
	for i in 4:
		var x := lo.x + 1.6 + i * 2.3; var z := lo.z + 5.1
		table(k, Vector3(x, F, z), 90.0, Vector2(2.6, 0.85))
		bench(k, Vector3(x - 0.7, F, z), 90.0, 2.4, i == 3)
		bench(k, Vector3(x + 0.7, F, z), 90.0, 2.4, i == 2)
	for i in 6: k.box(Vector3(0.36, 0.02, 0.26), Vector3(lo.x + 1.4 + i * 1.5, F + (0.77 if i % 2 else 0.01), lo.z + 4.6 + (i % 3) * 0.5), "steel", 0.0, Vector3(0, i * 23, 0))
	notice(k, Vector3(hi.x - 0.04, F + 1.5, lo.z + 6.0), -90.0, 1.4, 0.9)
	silt(k, lo, hi, F, 21)

static func _workshop(k: MeshKit) -> void:
	var b: Dictionary = Plan.B.workshop; var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	# benches along the tube wall with vices, a tool board above
	for i in 1:
		at(k, Vector3(lo.x + 2.3, F, lo.z + 0.5))
		k.box(Vector3(3.6, 0.08, 0.85), Vector3(0, 0.88, 0), Mats.tint("paint_white", Color(0.42, 0.34, 0.24)), 0.01)
		k.box(Vector3(3.5, 0.82, 0.05), Vector3(0, 0.41, -0.38), "paint_grey", 0.005)
		for x: float in [-1.7, 1.7]: k.box(Vector3(0.08, 0.84, 0.8), Vector3(x, 0.42, 0), "paint_grey", 0.005)
		k.box(Vector3(0.24, 0.16, 0.2), Vector3(1.2, 1.0, 0.3), "paint_teal", 0.02)
		k.box(Vector3(3.2, 1.0, 0.03), Vector3(0, 1.75, -0.42), Mats.tint("paint_white", Color(0.44, 0.38, 0.3)), 0.005)
		for t in 7: k.box(Vector3(0.05, 0.3 + (t % 3) * 0.1, 0.03), Vector3(-1.3 + t * 0.42, 1.75, -0.39), "steel_dark", 0.005, Vector3(0, 0, (t * 13) % 30 - 15))
		done(k)
	# a lathe and a pillar drill
	at(k, Vector3(hi.x - 0.8, F, lo.z + 4.4), -90.0)
	k.box(Vector3(2.2, 0.8, 0.6), Vector3(0, 0.4, 0), "paint_green", 0.03)
	k.box(Vector3(0.6, 0.5, 0.5), Vector3(-0.8, 1.05, 0), "paint_green", 0.03)
	k.cyl(0.04, 1.4, Vector3(0.2, 1.0, 0), "steel", Vector3(0, 0, 90), 8, 0.0)
	k.box(Vector3(0.3, 0.3, 0.4), Vector3(0.9, 1.0, 0), "paint_green", 0.02)
	done(k)
	at(k, Vector3(hi.x - 0.6, F, lo.z + 7.2), -90.0)
	k.box(Vector3(0.5, 0.06, 0.5), Vector3(0, 0.03, 0), "paint_dark", 0.01)
	k.cyl(0.05, 1.7, Vector3(0, 0.85, -0.12), "steel", Vector3.ZERO, 10, 0.0)
	k.box(Vector3(0.3, 0.4, 0.5), Vector3(0, 1.6, 0.05), "paint_green", 0.03)
	k.box(Vector3(0.35, 0.04, 0.35), Vector3(0, 0.9, 0.1), "steel_dark", 0.01)
	done(k)
	# the half-built survey vehicle on trestles: a yellow frame, flotation, two thrusters
	at(k, Vector3((lo.x + hi.x) * 0.5 - 0.5, F, lo.z + 5.6), 15.0)
	for x: float in [-0.8, 0.8]: k.box(Vector3(0.1, 0.7, 1.1), Vector3(x, 0.35, 0), "paint_dark", 0.01)
	var y := 0.72
	for x: float in [-0.75, 0.75]: for z: float in [-0.45, 0.45]: k.box(Vector3(0.06, 0.9, 0.06), Vector3(x, y + 0.45, z), "paint_yellow", 0.005)
	for yy: float in [y, y + 0.9]:
		for z: float in [-0.45, 0.45]: k.box(Vector3(1.56, 0.06, 0.06), Vector3(0, yy, z), "paint_yellow", 0.005)
		for x: float in [-0.75, 0.75]: k.box(Vector3(0.06, 0.06, 0.96), Vector3(x, yy, 0), "paint_yellow", 0.005)
	k.box(Vector3(1.5, 0.3, 0.9), Vector3(0, y + 1.05, 0), "paint_orange", 0.06)
	for z: float in [-0.55, 0.55]:
		k.cyl(0.13, 0.34, Vector3(-0.55, y + 0.3, z), "paint_dark", Vector3(0, 0, 90), 12, 0.02)
		k.ring(0.15, 0.02, Vector3(-0.72, y + 0.3, z), "steel_dark", Vector3(0, 0, 90), 14, 6)
	k.box(Vector3(0.3, 0.25, 0.3), Vector3(0.6, y + 0.4, 0), "paint_white", 0.03)
	k.sphere(0.1, Vector3(0.8, y + 0.4, 0), "glass", 10)
	done(k)
	# racks of stock along the street wall, a drum of cable
	shelf(k, Vector3(lo.x + 1.1, F, hi.z - 0.3), 180.0, 1.6, 2.0, "paint_grey")
	shelf(k, Vector3(hi.x - 1.2, F, hi.z - 0.3), 180.0, 1.8, 1.6, "rust")
	silt(k, lo, hi, F, 31)

static func _power(k: MeshKit) -> void:
	var b: Dictionary = Plan.B.power; var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	# control desk on the west wall: a sloped board of gauges, a chart recorder, a telephone
	at(k, Vector3(lo.x + 0.55, F, (lo.z + hi.z) * 0.5 + 1.0), 90.0)
	k.box(Vector3(3.0, 0.85, 0.7), Vector3(0, 0.425, 0), "paint_green", 0.02)
	k.box(Vector3(3.0, 0.55, 0.08), Vector3(0, 1.1, -0.15), "paint_green", 0.02, Vector3(-30, 0, 0))
	for i in 8:
		k.cyl(0.07, 0.03, Vector3(-1.2 + i * 0.34, 1.12, -0.11), "paint_white", Vector3(60, 0, 0), 12, 0.005)
		k.box(Vector3(0.01, 0.05, 0.01), Vector3(-1.2 + i * 0.34, 1.13, -0.09), "black", 0.0, Vector3(60, 0, (i * 37) % 90 - 45))
	k.box(Vector3(0.5, 0.3, 0.3), Vector3(1.1, 0.98, 0.1), "paint_grey", 0.02)
	k.box(Vector3(0.18, 0.08, 0.22), Vector3(-1.2, 0.9, 0.15), "black", 0.02)
	done(k)
	# switchboard cabinets on the street wall, mimic line painted across them
	for i in 4:
		var x := lo.x + 6.1 + i * 0.85
		k.box(Vector3(0.8, 2.1, 0.6), Vector3(x, F + 1.05, hi.z - 0.35), "paint_green", 0.01)
		k.box(Vector3(0.6, 0.03, 0.01), Vector3(x, F + 1.6, hi.z - 0.66), "paint_red", 0.0)
		k.cyl(0.05, 0.08, Vector3(x, F + 1.2, hi.z - 0.67), "black", Vector3(90, 0, 0), 10, 0.01)
	DevKit.text(k, "DIST BOARD A", Vector3(lo.x + 7.4, F + 2.0, hi.z - 0.66), Vector3(0, 180, 0), 0.08, CREAM)
	# turbine two, wrecked where the well came up through the floor
	at(k, Vector3(lo.x + 5.4, F, hi.z - 2.6), 8.0)
	k.box(Vector3(4.4, 0.3, 1.4), Vector3(0, 0.15, 0), "paint_dark", 0.03, Vector3(0, 0, 3))
	k.cyl(0.62, 1.6, Vector3(-0.9, 0.95, 0), "rust", Vector3(0, 0, 90), 16, 0.03)
	k.cyl(0.7, 1.4, Vector3(0.95, 0.9, 0.15), "paint_teal", Vector3(14, 0, 82), 16, 0.03)
	k.box(Vector3(0.9, 0.08, 1.2), Vector3(0.2, 1.75, 0.9), "rust", 0.02, Vector3(30, 20, 40))
	done(k)
	# the pipe from the bore: through the east wall, down to turbine one's inlet
	var inlet := Vector3(67.3, 1.35, 7.5)
	k.tube(PackedVector3Array([Vector3(hi.x, 1.6, 6.5 + 0.6), Vector3(hi.x - 1.0, 1.6, 7.1), Vector3(inlet.x + 0.4, 1.6, 7.5), inlet]), 0.16, "insulation", 12, 0.3)
	k.tube(PackedVector3Array([Vector3(63.0, 1.0, 7.5), Vector3(62.6, 0.3, 7.5), Vector3(62.6, F + 0.02, 8.6)]), 0.13, "steel_dark", 10, 0.2)
	# overhead crane rail and a hook block; a catwalk and ladder on the north wall
	for z: float in [lo.z + 0.4, hi.z - 0.4]: k.box(Vector3(hi.x - lo.x, 0.25, 0.18), Vector3((lo.x + hi.x) * 0.5, 4.6, z), "paint_yellow", 0.02)
	k.box(Vector3(0.3, 0.3, hi.z - lo.z - 0.6), Vector3(64.0, 4.4, (lo.z + hi.z) * 0.5), "paint_yellow", 0.02)
	k.cyl(0.01, 1.8, Vector3(64.0, 3.4, 7.5), "steel_dark", Vector3.ZERO, 4, 0.0)
	k.box(Vector3(0.2, 0.3, 0.12), Vector3(64.0, 2.4, 7.5), "paint_yellow", 0.02)
	k.box(Vector3(hi.x - lo.x - 3.0, 0.05, 1.0), Vector3((lo.x + hi.x) * 0.5 + 1.5, 2.55, lo.z + 0.5), "grate", 0.005)
	k.cyl(0.025, hi.x - lo.x - 3.0, Vector3((lo.x + hi.x) * 0.5 + 1.5, 3.55, lo.z + 1.0), "paint_yellow", Vector3(0, 0, 90), 6, 0.0)
	ladder(k, lo.x + 3.3, lo.z + 0.6, F, 2.6, 90.0)
	# the stores cage in the south-west corner
	for x: float in [lo.x + 0.1, lo.x + 2.4]: k.box(Vector3(0.05, 2.2, 2.0), Vector3(x, F + 1.1, hi.z - 1.0), "grate", 0.0)
	k.box(Vector3(1.2, 2.2, 0.05), Vector3(lo.x + 0.7, F + 1.1, hi.z - 2.0), "grate", 0.0)
	silt(k, lo, hi, F, 41)

static func _admin(k: MeshKit) -> void:
	var b: Dictionary = Plan.B.admin; var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	# the counter inside the street door, desks behind it, cabinets on the back wall, the town map
	k.box(Vector3(4.0, 1.05, 0.55), Vector3(lo.x + 3.0, F + 0.525, lo.z + 2.0), Mats.tint("paint_white", Color(0.45, 0.36, 0.26)), 0.02)
	for i in 3:
		desk(k, Vector3(lo.x + 1.4 + i * 2.6, F, lo.z + 3.6), 0.0)
		chair(k, Vector3(lo.x + 1.4 + i * 2.6, F, lo.z + 4.3), 180.0 + i * 20.0, i == 1)
	for i in 6: cabinet(k, Vector3(lo.x + 0.6 + i * 0.55, F, hi.z - 0.35), 180.0)
	k.box(Vector3(2.4, 1.4, 0.03), Vector3(lo.x + 6.6, F + 1.5, hi.z - 0.05), "paint_white", 0.005)
	for i in 8: k.box(Vector3(0.24, 0.16, 0.005), Vector3(lo.x + 5.8 + (i % 4) * 0.5, F + 1.2 + (i / 4) * 0.5, hi.z - 0.07), "paint_teal" if i % 3 else "paint_orange", 0.0)
	DevKit.text(k, "HALDANE  TOWN PLAN", Vector3(lo.x + 6.6, F + 2.08, hi.z - 0.07), Vector3(0, 180, 0), 0.1, INK)
	k.box(Vector3(0.7, 0.9, 0.6), Vector3(hi.x - 0.5, F + 0.45, lo.z + 3.0), "paint_dark", 0.02)                  # the safe
	k.cyl(0.08, 0.04, Vector3(hi.x - 0.5, F + 0.55, lo.z + 3.31), "brass", Vector3(90, 0, 0), 12, 0.005)
	var h: Vector3i = Plan.TRAPPED.admin_up.hatch
	ladder(k, (h.x + 0.5) * C, (h.z + 0.5) * C + 0.6, F, UP + 0.4, 180.0)
	silt(k, lo, hi, F, 51)
	# the records room: shelves of files and tape, a reading table
	for i in 4: shelf(k, Vector3(lo.x + 1.2 + i * 2.2, UP, lo.z + 1.3), 0.0, 1.8, 2.2, "paint_white" if i % 2 else "paint_teal")
	for i in 3: shelf(k, Vector3(lo.x + 1.2 + i * 2.2, UP, lo.z + 4.2), 180.0, 1.8, 2.2, "paint_white")
	table(k, Vector3(lo.x + 4.5, UP, hi.z - 1.0), 0.0, Vector2(1.8, 0.8))
	silt(k, Vector3(lo.x, UP, lo.z), Vector3(hi.x, UP, hi.z), UP, 52)

static func _lab(k: MeshKit) -> void:
	var b: Dictionary = Plan.B.lab; var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	# benches round the walls with sinks, a fume hood, the composite autoclave on its cradle
	k.box(Vector3(4.2, 0.9, 0.8), Vector3(28.7, F + 0.45, hi.z - 0.45), "paint_white", 0.02)
	k.box(Vector3(4.2, 0.04, 0.84), Vector3(28.7, F + 0.92, hi.z - 0.45), "black", 0.01)
	for i in 6: k.cyl(0.05, 0.16, Vector3(27.0 + i * 0.55, F + 1.02, hi.z - 0.45), "glass", Vector3.ZERO, 10, 0.005)
	k.box(Vector3(1.4, 2.2, 0.8), Vector3(hi.x - 0.8, F + 1.1, hi.z - 0.45), "paint_white", 0.02)
	k.box(Vector3(1.2, 0.8, 0.02), Vector3(hi.x - 0.8, F + 1.4, hi.z - 0.86), "glass", 0.0)
	at(k, Vector3(lo.x + 1.4, F, (lo.z + hi.z) * 0.5), 90.0)
	for x: float in [-0.8, 0.8]: k.box(Vector3(0.2, 0.55, 1.0), Vector3(x, 0.27, 0), "paint_dark", 0.02)
	k.cyl(0.6, 2.4, Vector3(0, 1.05, 0), "steel", Vector3(0, 0, 90), 20, 0.04)
	k.cyl(0.66, 0.14, Vector3(1.2, 1.05, 0), "paint_orange", Vector3(0, 0, 90), 20, 0.02)
	k.cyl(0.14, 0.1, Vector3(1.32, 1.05, 0), "steel_dark", Vector3(0, 0, 90), 10, 0.01)
	DevKit.text(k, "AUTOCLAVE 2  600 BAR", Vector3(0, 1.3, 0.61), Vector3.ZERO, 0.08, INK)
	done(k)
	shelf(k, Vector3(hi.x - 0.3, F, lo.z + 1.2), -90.0, 1.6, 1.8, "glass")
	k.box(Vector3(0.3, 0.45, 0.3), Vector3(30.2, F + 1.16, hi.z - 0.45), "paint_grey", 0.02)                         # microscope
	k.cyl(0.03, 0.25, Vector3(30.2, F + 1.46, hi.z - 0.4), "black", Vector3(30, 0, 0), 8, 0.0)
	silt(k, lo, hi, F, 61)

static func _dock_office(k: MeshKit) -> void:
	var b: Dictionary = Plan.B.dock; var lo: Vector3 = box_of(b, 0)[0]; var hi: Vector3 = box_of(b, 0)[1]
	desk(k, Vector3(lo.x + 1.4, F, hi.z - 0.5), 180.0, false)
	k.box(Vector3(0.6, 0.35, 0.35), Vector3(lo.x + 1.1, F + 0.95, hi.z - 0.45), "paint_grey", 0.02)                 # the radio set
	for i in 3: k.cyl(0.03, 0.02, Vector3(lo.x + 0.9 + i * 0.15, F + 0.95, hi.z - 0.27), "black", Vector3(90, 0, 0), 8, 0.0)
	k.box(Vector3(1.2, 0.9, 0.03), Vector3(hi.x - 0.05, F + 1.5, (lo.z + hi.z) * 0.5), "paint_white", 0.005, Vector3(0, 90, 0))
	for i in 6: k.box(Vector3(0.02, 0.06, 0.02), Vector3(hi.x - 0.08, F + 1.2 + (i % 3) * 0.2, lo.z + 1.8 + (i / 3) * 0.3), "brass", 0.0)
	cabinet(k, Vector3(lo.x + 0.35, F, lo.z + 1.5), 90.0, 3)
	silt(k, lo, hi, F, 71)

# ---- the turbine set ----------------------------------------------------------------------------------------------------
## [body mesh, flywheel mesh]. Body: bedplate, turbine casing, generator with its exciter, the inlet flange. Long along x.
static func turbine_meshes() -> Array:
	var k := MeshKit.new()
	k.box(Vector3(4.6, 0.3, 1.5), Vector3(0, 0.15, 0), "paint_dark", 0.03)
	for x: float in [-2.0, -0.2, 1.6]: k.box(Vector3(0.3, 0.12, 1.6), Vector3(x, 0.32, 0), "steel_dark", 0.01)
	k.cyl(0.62, 1.7, Vector3(-1.0, 0.95, 0), "paint_teal", Vector3(0, 0, 90), 20, 0.04)
	k.cyl(0.66, 0.1, Vector3(-1.85, 0.95, 0), "steel", Vector3(0, 0, 90), 20, 0.02)
	k.cyl(0.66, 0.1, Vector3(-0.15, 0.95, 0), "steel", Vector3(0, 0, 90), 20, 0.02)
	k.cyl(0.2, 0.5, Vector3(-1.0, 1.7, 0), "paint_teal", Vector3.ZERO, 12, 0.02)
	k.cyl(0.24, 0.06, Vector3(-1.0, 1.96, 0), "steel", Vector3.ZERO, 12, 0.01)
	k.box(Vector3(1.6, 1.3, 1.2), Vector3(0.85, 1.0, 0), "paint_green", 0.06)
	for i in 6: k.box(Vector3(1.4, 0.03, 0.02), Vector3(0.85, 0.55 + i * 0.18, 0.61), "steel_dark", 0.0)
	k.box(Vector3(0.5, 0.4, 0.5), Vector3(0.85, 1.85, 0), "paint_grey", 0.03)
	k.cyl(0.09, 0.5, Vector3(0.2, 0.95, 0), "steel", Vector3(0, 0, 90), 12, 0.01)
	k.box(Vector3(1.0, 0.3, 0.04), Vector3(0.85, 1.25, 0.62), "paint_white", 0.01)
	DevKit.text(k, "NORTHLINE  TURBINE 1  10 KW", Vector3(0.85, 1.25, 0.645), Vector3.ZERO, 0.06, INK)
	var w := MeshKit.new()
	w.cyl(0.85, 0.2, Vector3.ZERO, "steel", Vector3(0, 0, 90), 24, 0.02)
	w.cyl(0.25, 0.26, Vector3.ZERO, "paint_dark", Vector3(0, 0, 90), 16, 0.01)
	for i in 6: w.box(Vector3(0.06, 0.22, 1.2), Vector3.ZERO, "steel_dark", 0.005, Vector3(i * 30.0, 0, 0))
	w.box(Vector3(0.22, 0.1, 0.1), Vector3(0, 0.78, 0), "paint_yellow", 0.01)
	return [k.mesh(), w.mesh()]

# ---- things to take -----------------------------------------------------------------------------------------------------
## Stores, papers, plan chests and scrap, placed in the structure frame and handed to the site's own lists so they save.
static func props(s: Node) -> void:
	var put_loot := func(key: String, what: String, p: Vector3, ry: float, items: Dictionary, style := "crate") -> void:
		s.add_loot(key, what, s._sl(Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), p)), items, style)
	var put_note := func(id_: String, what: String, p: Vector3, ry: float, style := "papers") -> void:
		s.add_note(id_, what, s._sl(Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), p)), style)
	var put_plans := func(bp: String, title_: String, what: String, p: Vector3, ry: float) -> void:
		var m: Array = chest()
		var pl := Props.Plans.new(bp, title_, what, "Haldane, " + _where(bp), s, m[0], m[1])
		pl.transform = s._sl(Transform3D(Basis(Vector3.UP, deg_to_rad(ry)), p))
		var sh := MeshInstance3D.new(); sh.mesh = m[2]; sh.name = "sheets"; pl.add_child(sh)
		s.add_child(pl); s.plans[bp] = pl
	# power house: the shift log on the control desk, D. Ruud's note on the turbine, reactor drawings, stores in the cage
	put_note.call("city_shift", "Shift log", Vector3(61.0, F + 0.86, 8.6), 90.0)
	put_note.call("city_dag", "Note on a tag", Vector3(64.0, F + 1.4, 8.3), 0.0, "tag")
	put_plans.call("bp_reactor", "Plan chest", "seabed reactor", Vector3(61.0, F, 11.4), 90.0)
	put_loot.call("city_ph_stores", "Stores cage", Vector3(61.95, F, 11.5), 90.0, {"copper_wire": 4, "mechanical_parts": 1})
	# workshop: drawings of the survey vehicle, parts bin, Hollis's note on the bench
	put_plans.call("bp_rov", "Plan chest", "remote vehicle", Vector3(53.2, F, 4.0), -90.0)
	put_loot.call("city_ws_parts", "Parts bin", Vector3(46.2, F, 9.5), 90.0, {"mechanical_parts": 3, "pipe": 4})
	put_note.call("city_hollis", "Note on the bench", Vector3(48.0, F + 0.93, 3.1), 0.0)
	s.add_scrap("city_ws_scrap", s._sl(Transform3D(Basis(Vector3.UP, 0.4), Vector3(45.9, F, 8.2))), 5, 1)
	# lab: composite drawings, sample cabinet, the lab book
	put_plans.call("bp_composite", "Plan chest", "syntactic composite", Vector3(30.6, F, 24.0), -90.0)
	put_loot.call("city_lab_cabinet", "Sample cabinet", Vector3(27.0, F, 21.0), 0.0, {"electronics": 1, "data_tape": 1, "glass": 2})
	put_note.call("city_lab", "Lab book", Vector3(29.6, F + 0.94, 26.9), 180.0)
	# administration: the evacuation notice on the counter, Mirela's note under the hatch, stores, the records upstairs
	put_note.call("city_evac", "Notice on the counter", Vector3(7.6, F + 1.08, 22.0), 0.0)
	put_note.call("city_mirela", "Note under the hatch", Vector3(13.6, F + 1.2, 26.5), 180.0, "tag")
	put_loot.call("city_admin_cupboard", "Stores cupboard", Vector3(14.2, F, 21.0), 0.0, {"copper_wire": 6, "polymer": 2})
	put_loot.call("city_records", "Tape rack", Vector3(9.6, UP + 0.77, 26.4), 180.0, {"data_tape": 2}, "case")
	# dormitories: the film night notice, a locker in dormitory B's gassed upper floor, Dag's note at the ladder in A
	put_note.call("city_notice", "Notice board", Vector3(15.3, F + 1.5, 5.2), 90.0, "clipboard")
	put_note.call("city_base", "Note by the ladder", Vector3(23.75, F + 1.4, 3.25), 0.0, "tag")
	put_loot.call("city_dormb_locker", "Footlocker", Vector3(6.6, UP, 3.0), 0.0, {"electronics": 1, "data_tape": 1, "ration": 1})
	# mess: a galley drawer, the tram note on a table, scrap from the tube roof
	put_loot.call("city_mess_drawer", "Galley drawer", Vector3(33.8, F + 0.9, 2.9), 0.0, {"data_tape": 1, "ration": 2, "water_bottle": 1}, "case")
	put_note.call("city_teo", "Note on a table", Vector3(34.0, F + 0.77, 8.0), 0.0)
	s.add_scrap("city_tube_scrap", s._sl(Transform3D(Basis.IDENTITY, Vector3(41.0, F, 1.2))), 6, 2)
	# dock office: the board
	put_note.call("city_dock", "Dock board", Vector3(59.85, F + 1.5, 27.5), -90.0, "clipboard")

static func _where(bp: String) -> String:
	match bp:
		"bp_reactor": return "power house"
		"bp_rov": return "workshop"
	return "materials lab"

## [chest mesh, shape, sheets mesh]: a steel plan chest of wide drawers, the drawings rolled on top.
static func chest() -> Array:
	var k := MeshKit.new()
	k.box(Vector3(1.3, 0.9, 0.9), Vector3(0, 0.45, 0), "paint_grey", 0.02)
	for j in 4:
		k.box(Vector3(1.22, 0.17, 0.01), Vector3(0, 0.12 + j * 0.2, 0.455), "paint_grey", 0.004)
		k.box(Vector3(0.3, 0.025, 0.03), Vector3(0, 0.17 + j * 0.2, 0.47), "steel", 0.0)
		k.box(Vector3(0.12, 0.05, 0.005), Vector3(0.4, 0.15 + j * 0.2, 0.461), "paint_white", 0.0)
	var t := MeshKit.new()
	for i in 3: t.cyl(0.05, 0.95, Vector3(-0.3 + i * 0.14, 0.95, 0.1 - i * 0.05), "paint_white", Vector3(0, 10.0 * i, 90), 10, 0.005)
	t.box(Vector3(0.9, 0.01, 0.6), Vector3(0.1, 0.905, -0.1), Mats.tint("paint_white", Color(0.75, 0.82, 0.9)), 0.0, Vector3(0, 8, 0))
	var c := ConvexPolygonShape3D.new(); var pts := PackedVector3Array()
	for x: float in [-0.7, 0.7]: for y: float in [0.0, 1.1]: for z: float in [-0.5, 0.5]: pts.append(Vector3(x, y, z))
	c.points = pts
	return [k.mesh(), c, t.mesh()]
