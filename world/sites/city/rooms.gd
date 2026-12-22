extends RefCounted
## Haldane inside: every room was left in the middle of a shift and then the sea came in. What floats is against the ceiling, what
## does not went where the water pushed it and lies there under the silt. One mesh per building, in the building's own frame (metres
## from its low corner), drawn only near it. Which corner things ended up in differs with the seed; the ways to the ladders, the
## machines and the things worth taking are always open.
const Plan := preload("res://world/sites/city/plan.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const Look := preload("res://world/sites/city/look.gd")
const Props := preload("res://world/sites/props.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const C := 2.5
const F := 0.07                                   ## floor plate surface
const UP := 2.5 + 0.07                            ## upper floor surface
const NEAR := 19.0                                ## m: interiors are not drawn further than this
const INK := Color(0.05, 0.055, 0.06, 0.85)
const CHALK := Color(0.75, 0.73, 0.64, 0.8)
## Collision of the turbine set: [size, centre] in its own frame (it stands on its origin, long along x).
const TURBINE_BOXES := [[Vector3(4.6, 0.3, 1.5), Vector3(0, 0.15, 0)], [Vector3(1.8, 1.3, 1.3), Vector3(-1.0, 0.95, 0)],
	[Vector3(1.6, 1.4, 1.2), Vector3(0.9, 1.0, 0)], [Vector3(0.4, 1.8, 1.9), Vector3(1.9, 1.05, 0)]]
const NAMES := ["HALE", "RUSK", "MARSH", "OYELARAN", "BECK", "TINDALL", "KOVACS", "REID", "SOLHEIM", "DUARTE", "PIKE", "WREN"]

## One building being furnished: its kit, its dice, what the diver bumps into, where nothing may be dropped.
class Room extends RefCounted:
	var k := Kit.new()
	var r: RandomNumberGenerator
	var id := ""
	var plan: Plan
	var hard: Array = []                           ## [size, Transform3D]
	var free: Array[Vector3] = []                  ## places the diver needs: nothing falls within a metre
	func block(size: Vector3, t: Transform3D, centre := Vector3.ZERO) -> void: hard.append([size, t * Transform3D(Basis.IDENTITY, centre)])
	func open(p: Vector3, m := 1.1) -> bool: return not free.any(func(q: Vector3) -> bool: return q.distance_to(p) < m)

static func build(s: Node) -> void:
	for bid: String in Plan.ORDER:
		var q := Room.new(); q.id = bid; q.plan = s.plan; q.r = s.plan.rng("inside " + bid)
		for e: Array in spots(s.plan): if e[1] == bid: q.free.append(e[3])
		match bid:
			"dorm_b": _dorm_b(q)
			"dorm_a": _dorm_a(q)
			"mess": _mess(q)
			"workshop": _workshop(q)
			"power": _power(q)
			"admin": _admin(q)
			"lab": _lab(q)
			"dock": _dock_office(q)
		var m := StaticBody3D.new(); m.name = "inside_" + bid; m.collision_layer = Defs.L_TERRAIN; m.collision_mask = 0
		m.transform = s._sl(Transform3D(Basis.IDENTITY, s.plan.origin(bid)))
		var mi := MeshInstance3D.new(); mi.mesh = q.k.bake(1); mi.visibility_range_end = NEAR; mi.visibility_range_end_margin = 3.0; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF; m.add_child(mi)
		for e: Array in q.hard: var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = e[0]; c.shape = b; c.transform = e[1]; m.add_child(c)
		s.add_child(m)

## Stands something at `p`, turned `ry` degrees, leaning `rx` and `rz`.
static func at(p: Vector3, ry := 0.0, rx := 0.0, rz := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, deg_to_rad(ry)) * Basis.from_euler(Vector3(deg_to_rad(rx), 0, deg_to_rad(rz))), p)

# ---- furniture: each faces +z in its own frame, stands on y 0 ----------------------------------------------------------
static func bunk(q: Room, t: Transform3D, two := true) -> void:
	var k := q.k; k.xf = t; var h := 1.75 if two else 0.85
	for x: float in [-0.95, 0.95]: for z: float in [-0.42, 0.42]: k.box(Vector3(0.05, h, 0.05), Vector3(x, h * 0.5, z), "paint_grey", 0.0)
	for y: float in ([0.35, 1.35] if two else [0.35]):
		k.box(Vector3(1.95, 0.06, 0.88), Vector3(0, y, 0), "steel_dark", 0.0)
		if q.r.randf() < 0.6: k.box(Vector3(1.8, 0.12, 0.78), Vector3(0, y + 0.08, 0.05), "cloth", 0.05, Vector3(q.r.randf_range(-3, 12), q.r.randf_range(-5, 5), 0))
		else: k.box(Vector3(1.8, 0.10, 0.76), Vector3(0.2, y - 0.12, 0.5), "cloth", 0.05, Vector3(52, 0, 6))
	k.xf = Transform3D.IDENTITY; q.block(Vector3(2.0, h, 0.9), t, Vector3(0, h * 0.5, 0))
static func lockers(q: Room, t: Transform3D, n: int) -> void:
	var k := q.k; k.xf = t
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.52; var ajar := q.r.randf() < 0.45
		k.box(Vector3(0.5, 1.85, 0.02), Vector3(x, 0.925, -0.23), "paint_teal", 0.0)
		for sx: float in [-0.24, 0.24]: k.box(Vector3(0.02, 1.85, 0.46), Vector3(x + sx, 0.925, 0), "paint_teal", 0.0)
		for y: float in [0.02, 1.4, 1.84]: k.box(Vector3(0.48, 0.02, 0.46), Vector3(x, y, 0), "paint_teal", 0.0)
		if ajar: k.box(Vector3(0.48, 1.8, 0.02), Vector3(x - 0.24 + 0.12, 0.925 - q.r.randf_range(0, 0.06), 0.44), "paint_teal", 0.0, Vector3(0, -62, q.r.randf_range(-6, 2)))
		elif q.r.randf() < 0.8: k.box(Vector3(0.48, 1.8, 0.02), Vector3(x, 0.925, 0.235), "paint_teal", 0.0); k.box(Vector3(0.03, 0.12, 0.03), Vector3(x + 0.18, 1.0, 0.255), "steel", 0.0)
	k.xf = Transform3D.IDENTITY; q.block(Vector3(n * 0.52, 1.85, 0.48), t, Vector3(0, 0.925, 0))
static func table(q: Room, t: Transform3D, size := Vector2(2.4, 0.8), solid := true) -> void:
	var k := q.k; k.xf = t; k.box(Vector3(size.x, 0.05, size.y), Vector3(0, 0.74, 0), "paint_white", 0.01)
	for x: float in [-0.5, 0.5]: for z: float in [-0.5, 0.5]: k.box(Vector3(0.05, 0.72, 0.05), Vector3(x * (size.x - 0.12), 0.36, z * (size.y - 0.12)), "steel_dark", 0.0)
	k.xf = Transform3D.IDENTITY
	if solid: q.block(Vector3(size.x, 0.76, size.y), t, Vector3(0, 0.38, 0))
## Silt that settled on something flat: heaped toward one end, thin at the rim, gone over the edge in places. `t`: middle of the top
## surface. bare: a spot (in the same space) kept thin, where something has to be seen.
static func silt(q: Room, t: Transform3D, size: Vector2, deep := 0.06, bare := Vector2.INF) -> void:
	var nx := maxi(3, ceili(size.x / 0.16)); var nz := maxi(3, ceili(size.y / 0.16)); var off := q.r.randf() * TAU; var lee := q.r.randf_range(-0.8, 0.8); var rows: Array = []
	for i in nx + 1:
		var row := PackedVector3Array()
		for j in nz + 1:
			var u := float(i) / nx * 2.0 - 1.0; var v := float(j) / nz * 2.0 - 1.0; var rim := (1.0 - pow(absf(u), 6.0)) * (1.0 - pow(absf(v), 4.0)); var p := Vector2(u * size.x, v * size.y) * 0.5
			var h := deep * rim * (0.40 + 0.35 * sin(p.x * 4.1 + off) * cos(p.y * 5.3 + off * 1.7) + 0.55 * maxf(0.0, u * lee) + 0.12 * sin(p.x * 13.0 + p.y * 9.0 + off))
			if bare != Vector2.INF: h *= smoothstep(0.12, 0.40, p.distance_to(bare))
			row.append(Vector3(p.x, 0.004 + maxf(h, 0.0), p.y))
		rows.append(row)
	var was := q.k.xf; q.k.xf = t; Look._mud(q.k, rows); q.k.xf = was
static func bench(q: Room, t: Transform3D, length := 2.2) -> void:
	var k := q.k; k.xf = t; k.box(Vector3(length, 0.05, 0.3), Vector3(0, 0.45, 0), "paint_teal", 0.0)
	for x: float in [-0.45, 0.45]: k.box(Vector3(0.05, 0.44, 0.26), Vector3(x * (length - 0.2), 0.22, 0), "steel_dark", 0.0)
	k.xf = Transform3D.IDENTITY
static func chair(q: Room, t: Transform3D) -> void:
	var k := q.k; k.xf = t; k.box(Vector3(0.42, 0.04, 0.42), Vector3(0, 0.45, 0), "paint_orange", 0.0); k.box(Vector3(0.42, 0.30, 0.04), Vector3(0, 0.74, -0.2), "paint_orange", 0.0, Vector3(-8, 0, 0))
	for x: float in [-0.18, 0.18]: k.cyl(0.013, 0.45, Vector3(x, 0.225, 0.18), "steel", Vector3.ZERO, 5, 0.0); k.cyl(0.013, 0.9, Vector3(x, 0.45, -0.19), "steel", Vector3.ZERO, 5, 0.0)
	k.xf = Transform3D.IDENTITY
static func desk(q: Room, t: Transform3D) -> void:
	var k := q.k; k.xf = t; k.box(Vector3(1.4, 0.04, 0.7), Vector3(0, 0.74, 0), "wood", 0.01); k.box(Vector3(0.05, 0.72, 0.62), Vector3(-0.66, 0.36, 0), "steel_dark", 0.0)
	k.box(Vector3(0.42, 0.72, 0.6), Vector3(0.46, 0.36, -0.02), "paint_grey", 0.0)
	for j in 3: var out := 0.24 * q.r.randf() if q.r.randf() < 0.5 else 0.0; k.box(Vector3(0.38, 0.2, 0.05 + out), Vector3(0.46, 0.14 + j * 0.23, 0.30 + out * 0.5), "paint_grey", 0.0)
	k.xf = Transform3D.IDENTITY; q.block(Vector3(1.4, 0.76, 0.7), t, Vector3(0, 0.38, 0))
	if t.basis.y.normalized().y > 0.96: silt(q, t * Transform3D(Basis.IDENTITY, Vector3(0, 0.76, 0)), Vector2(1.38, 0.68), 0.05)
static func cabinet(q: Room, t: Transform3D, n := 4) -> void:
	var k := q.k; k.xf = t; k.box(Vector3(0.48, n * 0.33, 0.6), Vector3(0, n * 0.165, 0), "paint_grey", 0.01)
	for j in n:
		var out := q.r.randf_range(0.15, 0.4) if q.r.randf() < 0.35 else 0.0
		k.box(Vector3(0.42, 0.28, 0.02 + out), Vector3(0, 0.165 + j * 0.33, 0.31 + out * 0.5), "paint_grey", 0.0); k.box(Vector3(0.12, 0.02, 0.02), Vector3(0, 0.22 + j * 0.33, 0.33 + out), "steel", 0.0)
	k.xf = Transform3D.IDENTITY; q.block(Vector3(0.48, n * 0.33, 0.62), t, Vector3(0, n * 0.165, 0))
## Racking whose boards have let go at one end; what was on them lies in a heap at the foot.
static func shelf(q: Room, t: Transform3D, w := 1.6, h := 2.0, fill := "paint_white", spill := true) -> void:
	var k := q.k; k.xf = t; var n := int(h / 0.45)
	for x: float in [-w * 0.5, w * 0.5]: for z: float in [-0.19, 0.19]: k.box(Vector3(0.04, h, 0.04), Vector3(x, h * 0.5, z), "steel_dark", 0.0)
	for j in n + 1:
		var y := 0.08 + j * 0.45; var drop := q.r.randf_range(0.15, 0.42) if j > 0 and q.r.randf() < 0.45 else 0.0; var a := atan2(drop, w)
		k.box(Vector3(w, 0.03, 0.42), Vector3(0, y - drop * 0.5, 0), "steel_dark", 0.0, Vector3(0, 0, rad_to_deg(a)))
		if j < n: for i in int(w / 0.3):
			if q.r.randf() > (0.5 if drop == 0.0 else 0.12): continue
			var x := -w * 0.5 + 0.18 + i * 0.3; k.box(Vector3(0.24, 0.28, 0.3), Vector3(x, y - drop * 0.5 + tan(a) * x + 0.16, 0), fill, 0.01, Vector3(0, q.r.randf_range(-14, 14), rad_to_deg(a)))
	k.xf = Transform3D.IDENTITY; q.block(Vector3(w, h, 0.44), t, Vector3(0, h * 0.5, 0))
	if spill: litter(q, t * Vector3(0, 0, 0.65), 0.6, 7, fill)
static func ladder(q: Room, p: Vector3, h: float, ry := 0.0) -> void:
	var k := q.k; k.xf = at(p, ry); var y := 0.3
	for sx: float in [-0.22, 0.22]: k.box(Vector3(0.05, h, 0.05), Vector3(sx, h * 0.5, 0), "paint_yellow", 0.0)
	while y < h: k.cyl(0.016, 0.44, Vector3(0, y, 0), "steel", Vector3(0, 0, 90), 6, 0.0); y += 0.3
	k.xf = Transform3D.IDENTITY
static func crate(q: Room, t: Transform3D, size := Vector3(0.7, 0.45, 0.5), mat := "paint_teal") -> void:
	q.k.xf = t; q.k.box(size, Vector3(0, size.y * 0.5, 0), mat, 0.02); q.k.box(Vector3(size.x + 0.02, 0.05, size.z + 0.02), Vector3(0, size.y - 0.06, 0), "paint_dark", 0.0); q.k.xf = Transform3D.IDENTITY
## Small things in the silt: boxes, files, tins.
static func litter(q: Room, p: Vector3, rad: float, n: int, mat := "paint_white") -> void:
	for i in n:
		var a := q.r.randf() * TAU; var d := q.r.randf() * rad; var v := p + Vector3(cos(a) * d, 0.03, sin(a) * d); var rot := Vector3(q.r.randf_range(-35, 35), q.r.randf() * 360, q.r.randf_range(-30, 30))
		match q.r.randi_range(0, 3):
			0: q.k.box(Vector3(0.24, 0.28, 0.3), v + Vector3(0, 0.08, 0), mat, 0.01, rot)
			1: q.k.box(Vector3(0.22, 0.02, 0.30), v, "paper", 0.0, rot * Vector3(0.3, 1, 0.3))
			2: q.k.cyl(0.05, 0.13, v + Vector3(0, 0.02, 0), "steel", rot + Vector3(90, 0, 0), 8, 0.0)
			3: q.k.box(Vector3(0.14, 0.10, 0.2), v, "paint_dark", 0.01, rot)
static func boots(q: Room, p: Vector3, ry: float) -> void:
	for sx: float in [-0.08, 0.08]:
		q.k.xf = at(p + Vector3(sx, 0, 0), ry + sx * 90.0); q.k.box(Vector3(0.10, 0.09, 0.27), Vector3(0, 0.045, 0.05), "black", 0.03); q.k.cyl(0.055, 0.24, Vector3(0, 0.19, -0.04), "black", Vector3(6 if sx > 0 else -4, 0, 0), 9, 0.02)
	q.k.xf = Transform3D.IDENTITY
static func cup(q: Room, p: Vector3) -> void:
	var over := q.r.randf() < 0.4; q.k.xf = at(p, q.r.randf() * 360, 90.0 if over else q.r.randf_range(-14, 14), 0)
	q.k.lathe(PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.038, 0.01), Vector2(0.04, 0.085), Vector2(0.034, 0.085), Vector2(0.032, 0.02), Vector2(0.0, 0.02)]), Vector3(0, 0.0, 0), "ceramic", Vector3.ZERO, 10, false); q.k.ring(0.022, 0.006, Vector3(0.05, 0.045, 0), "ceramic", Vector3(90, 0, 0), 8, 4); q.k.xf = Transform3D.IDENTITY
static func plate_(q: Room, p: Vector3) -> void: q.k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.12, 0.018), Vector2(0.115, 0.022), Vector2(0.0, 0.008)]), p, "ceramic", Vector3(q.r.randf_range(-9, 9), 0, q.r.randf_range(-9, 9)), 12, false)

## What the water swept together: tables, chairs, boxes, wedged in the corner between two walls. `w`: the wall corner, facing into the room.
static func heap(q: Room, corner: Vector3, into: Vector2, big := 5) -> void:
	for i in big:
		var d := 0.45 + 0.30 * (i % 3); var p := corner + Vector3(into.x * d * q.r.randf_range(0.8, 1.5), 0.05 + 0.20 * (i / 2.0), into.y * d * q.r.randf_range(0.8, 1.5)); var ry := q.r.randf() * 360.0
		if not q.open(p + Vector3(0, 0.6, 0), 1.25): continue
		match (i + q.r.randi_range(0, 1)) % 4:
			0: table(q, at(p + Vector3(0, 0.45, 0), ry, q.r.randf_range(60, 110), q.r.randf_range(-15, 15)), Vector2(1.3, 0.75), false)
			1: chair(q, at(p + Vector3(0, 0.25, 0), ry, q.r.randf_range(50, 170), q.r.randf_range(-30, 30)))
			2: crate(q, at(p, ry, q.r.randf_range(-30, 40), q.r.randf_range(-20, 20)), Vector3(0.6, 0.4, 0.45), "paint_grey")
			3: bench(q, at(p + Vector3(0, 0.2, 0), ry, q.r.randf_range(-20, 20), q.r.randf_range(30, 75)), 1.6)
	litter(q, corner + Vector3(into.x * 0.8, 0.05, into.y * 0.8), 0.9, 8)
	if q.open(corner + Vector3(into.x * 0.6, 0.5, into.y * 0.6), 1.2): q.block(Vector3(1.1, 0.9, 1.1), Transform3D(Basis.IDENTITY, corner + Vector3(into.x * 0.55, 0.45, into.y * 0.55)))
## Everything light went up and stayed there: crates, a lifejacket, bottles, planks against the ceiling, or riding a tide line.
static func afloat(q: Room, lo: Vector3, hi: Vector3, y: float, n: int) -> void:
	for i in n:
		var p := Vector3(q.r.randf_range(lo.x + 0.5, hi.x - 0.5), y, q.r.randf_range(lo.z + 0.5, hi.z - 0.5)); var rot := Vector3(q.r.randf_range(-12, 12), q.r.randf() * 360, q.r.randf_range(-12, 12))
		match q.r.randi_range(0, 4):
			0: q.k.box(Vector3(1.3, 0.04, 0.2), p, "wood", 0.0, rot * Vector3(0.4, 1, 0.4))
			1: q.k.box(Vector3(0.42, 0.12, 0.55), p - Vector3(0, 0.05, 0), "#a4562a:2", 0.05, rot); q.k.box(Vector3(0.12, 0.13, 0.3), p - Vector3(0, 0.05, 0), "cloth", 0.03, rot)
			2: for j in 3: q.k.capsule(0.045, 0.26, p + Vector3(j * 0.13, -0.02, 0.09 * (j % 2)), "#3d4a3e:6", Vector3(90, 50 * j, 0), 8)
			3: q.k.box(Vector3(0.45, 0.28, 0.35), p - Vector3(0, 0.12, 0), "wood", 0.01, rot)
			4: q.k.cyl(0.15, 0.32, p - Vector3(0, 0.1, 0), "#9a978c:2", rot + Vector3(90, 0, 0), 12, 0.02)

## Silt on a floor (y), deep in one corner and round anything the sea still comes in through, thin where the diver has to work.
## skip: floor cells without a floor (wet porches, hatches). Returns depth(x, z).
static func mud(q: Room, size: Vector2, y: float, deep: float, corner: Vector2, skip: Array[Vector3i] = []) -> Callable:
	var n := FastNoiseLite.new(); n.seed = q.r.randi() % 9999; n.frequency = 0.5; var c := Vector2(corner.x * size.x, corner.y * size.y)
	var depth := func(x: float, z: float) -> float:
		var d := 0.025 + maxf(0.0, n.get_noise_2d(x, z)) * 0.10 + deep * exp(-pow(Vector2(x, z).distance_to(c) / 2.6, 1.5)) * (1.0 + 0.5 * n.get_noise_2d(x * 2.0, z * 2.0))
		for p in q.free: if absf(p.y - y - 0.6) < 1.6: d = minf(d, 0.05 + 0.45 * maxf(0.0, Vector2(x - p.x, z - p.z).length() - 0.6))
		return d
	var step := C / 4.0; var nx := int(size.x / step + 0.5); var nz := int(size.y / step + 0.5); var level := int((y + 0.1) / C); var rows: Array = []
	for i in nx + 1:
		var row := PackedVector3Array()
		for j in nz + 1: var x := clampf(i * step, 0.075, size.x - 0.075); var z := clampf(j * step, 0.075, size.y - 0.075); row.append(Vector3(x, y + float(depth.call(x, z)), z))
		rows.append(row)
	var holes := {}
	for v in skip: if v.y == level: holes[Vector2i(v.x, v.z)] = true
	for i in nx:                                                    # strips between the holes
		var a := 0
		for j in nz + 1:
			if j < nz and not holes.has(Vector2i(i / 4, j / 4)): continue
			if j > a: Look._mud(q.k, [(rows[i] as PackedVector3Array).slice(a, j + 1), (rows[i + 1] as PackedVector3Array).slice(a, j + 1)])
			a = j + 1
	return depth
static func pools(q: Room) -> Array[Vector3i]:
	var out: Array[Vector3i] = []; var lo: Vector3i = q.plan.b[q.id].lo
	for c in q.plan.pools: if q.plan.owner_of(c) == q.id: out.append(c - lo)
	return out

## The first of these wall cells with nothing in it: a frame on its inner face, looking into the room. [cell, direction] from the corner.
static func wall(q: Room, tries: Array, y := 1.5) -> Transform3D:
	var lo: Vector3i = q.plan.b[q.id].lo
	for w: Array in tries:
		var c: Vector3i = lo + (w[0] as Vector3i)
		if not q.plan.pane_at(c, w[1]).is_empty() or q.plan.torn.has([c, w[1]]): continue
		var d := Vector3(w[1]); var p := (Vector3(w[0]) + Vector3(0.5, 0, 0.5)) * C + d * (C * 0.5 - 0.085); p.y = (w[0] as Vector3i).y * C + y
		return Transform3D(Basis(Vector3.UP.cross(-d), Vector3.UP, -d), p)
	return Transform3D(Basis.IDENTITY, Vector3(0, -50, 0))
static func notice(q: Room, t: Transform3D, w := 1.2, h := 0.8) -> void:
	if t.origin.y < -9.0: return
	q.k.xf = t * Transform3D(Basis(Vector3.BACK, q.r.randf_range(-0.12, 0.12)), Vector3.ZERO); q.k.box(Vector3(w, h, 0.03), Vector3.ZERO, "wood", 0.005)
	for i in 6: if q.r.randf() < 0.6: q.k.box(Vector3(0.2, 0.28, 0.004), Vector3(-w * 0.38 + i * w * 0.15, 0.12 * ((i % 2) * 2 - 1), 0.02), "paper", 0.0, Vector3(0, 0, q.r.randf_range(-20, 20)))
	q.k.xf = Transform3D.IDENTITY
## Who had come up and who had not, the night they left. Three names were never ticked.
static func tally(q: Room, t: Transform3D) -> void:
	if t.origin.y < -9.0: return
	var k := q.k; k.xf = t; k.box(Vector3(1.5, 1.25, 0.04), Vector3.ZERO, "paint_dark", 0.01); DevKit.text(k, "TALLY  14 AUG", Vector3(0, 0.52, 0.025), Vector3.ZERO, 0.12, CHALK)
	var left: Array[int] = []
	while left.size() < 3: var i := q.r.randi_range(0, NAMES.size() - 1); if not left.has(i): left.append(i)
	for i in NAMES.size():
		var p := Vector3(-0.62 + (i / 6) * 0.72, 0.34 - (i % 6) * 0.155, 0.025); DevKit.text(k, NAMES[i], p, Vector3.ZERO, 0.085, CHALK, -1)
		if not left.has(i): k.xf = t * Transform3D(Basis.IDENTITY, p + Vector3(0.56, 0, 0)); k.box(Vector3(0.03, 0.012, 0.003), Vector3(-0.012, -0.01, 0), "paper", 0.0, Vector3(0, 0, -45)); k.box(Vector3(0.075, 0.012, 0.003), Vector3(0.022, 0.008, 0), "paper", 0.0, Vector3(0, 0, 50)); k.xf = t
	k.xf = Transform3D.IDENTITY
## Sheets of paint and wiring let down from a ceiling.
static func ceiling(q: Room, size: Vector2, y: float, n: int) -> void:
	for i in n:
		var a := Vector3(q.r.randf_range(0.6, size.x - 0.6), y, q.r.randf_range(0.6, size.y - 0.6))
		if q.r.randf() < 0.6: q.k.sag(a, a + Vector3(q.r.randf_range(-1.2, 1.2), 0, q.r.randf_range(-0.8, 0.8)), q.r.randf_range(0.2, 0.7), 0.014, "rubber", 5)
		else: q.k.bar(a, a + Vector3(q.r.randf_range(-0.1, 0.1), -q.r.randf_range(0.3, 0.8), 0), 0.012, "rubber", 4)

# ---- buildings --------------------------------------------------------------------------------------------------------
const E := Vector3i(1, 0, 0)
const W := Vector3i(-1, 0, 0)
const S_ := Vector3i(0, 0, 1)
const N_ := Vector3i(0, 0, -1)

static func _wash(q: Room) -> void:
	for i in (2 if q.id == "dorm_b" else 3):
		var x := 9.4 - i * 1.0; var out := q.r.randf_range(-20, 20) if i == 1 else 0.0
		q.k.box(Vector3(0.04, 1.9, 1.2), Vector3(x - 0.5, F + 0.98, 4.25), "paint_white", 0.0, Vector3(out, 0, out * 0.5)); q.k.box(Vector3(0.5, 0.28, 0.4), Vector3(x, F + (0.8 if q.r.randf() < 0.6 else 0.12), 4.65 - 0.25 * q.r.randf()), "ceramic", 0.05, Vector3(q.r.randf_range(-5, 25), 0, 0))

static func _dorm_b(q: Room) -> void:
	lockers(q, at(Vector3(5.3, F, 0.32)), 5); _wash(q); notice(q, wall(q, [[Vector3i(0, 0, 1), W], [Vector3i(3, 0, 0), E]]))
	mud(q, Vector2(10, 5), F, 0.7, Vector2(0.0, 1.0), pools(q)); heap(q, Vector3(0.1, F, 4.9), Vector2(1, -1), 5)
	ladder(q, Vector3(1.25, F, 0.28), UP + 0.3); boots(q, Vector3(2.35, F + 0.04, 0.5), 25.0)
	afloat(q, Vector3(0, 0, 0), Vector3(10, 0, 5), 2.36, 7); ceiling(q, Vector2(10, 5), 2.42, 5)
	# upstairs: bunks slid together at one end, the last of the gas over 0.45 m of water
	bunk(q, at(Vector3(9.35, UP, 1.4), 90.0, 0, 7)); bunk(q, at(Vector3(8.2, UP, 3.9), 14.0)); bunk(q, at(Vector3(6.4, UP + 0.45, 4.3), 0.0, 78.0), false); bunk(q, at(Vector3(3.0, UP, 4.45), 0.0))
	desk(q, at(Vector3(3.7, UP, 0.45))); cabinet(q, at(Vector3(4.9, UP, 0.4), 0.0), 3); q.k.box(Vector3(0.3, 0.2, 0.2), Vector3(3.4, UP + 0.86, 0.5), "paint_red", 0.02); cup(q, Vector3(3.9, UP + 0.77, 0.5))
	mud(q, Vector2(10, 5), UP, 0.25, Vector2(1, 1), [Vector3i(0, 1, 0)] as Array[Vector3i]); afloat(q, Vector3(2.5, 0, 0), Vector3(10, 0, 5), 2.5 + 0.45, 9); litter(q, Vector3(6.0, UP, 2.4), 1.4, 10); ceiling(q, Vector2(10, 5), 4.92, 6)

static func _dorm_a(q: Room) -> void:
	lockers(q, at(Vector3(3.3, F, 0.32)), 5); _wash(q)
	mud(q, Vector2(10, 5), F, 0.8, Vector2(0.0, 1.0)); heap(q, Vector3(0.1, F, 4.9), Vector2(1, -1), 4)
	q.k.box(Vector3(0.02, 0.9, 1.3), Vector3(0.10, F + 1.5, 2.7), "wood", 0.0)
	for i in 5: q.k.box(Vector3(0.006, 0.28, 0.2), Vector3(0.115, F + 1.35 + 0.3 * (i % 2), 2.2 + i * 0.24), "paper", 0.0, Vector3(q.r.randf_range(-14, 14), 0, 0))
	ladder(q, Vector3(8.75, F, 0.3), UP + 0.35); boots(q, Vector3(7.7, F + 0.04, 0.55), -20.0); afloat(q, Vector3(0, 0, 0), Vector3(7, 0, 5), 2.36, 5); ceiling(q, Vector2(10, 5), 2.42, 5)
	# upstairs west of the bulkhead: the old dormitory, never cleared; east of it the KESTREL crew's room
	bunk(q, at(Vector3(1.3, UP, 4.4), 6.0)); bunk(q, at(Vector3(0.6, UP + 0.4, 1.9), 90.0, 70.0), false); chair(q, at(Vector3(3.3, UP + 0.2, 1.2), 40.0, 95.0)); cabinet(q, at(Vector3(0.45, UP, 0.42)), 3); litter(q, Vector3(3.2, UP, 2.8), 1.2, 10)
	mud(q, Vector2(10, 5), UP, 0.35, Vector2(0.0, 0.4), [Vector3i(3, 1, 0)] as Array[Vector3i]); afloat(q, Vector3(0, 0, 0), Vector3(4.8, 0, 5), 4.86, 5); ceiling(q, Vector2(4.8, 5), 4.92, 4)
	q.k.box(Vector3(0.02, 0.34, 1.9), Vector3(5.09, UP + 1.95, 2.5), "paint_yellow", 0.0, Vector3(3, 0, 0)); DevKit.text(q.k, "KESTREL CREW. KEEP THE HATCH SHUT", Vector3(5.102, UP + 1.95, 2.5), Vector3(0, 90, 0), 0.09, INK)
	crate(q, at(Vector3(5.6, UP, 0.5), 8.0), Vector3(0.7, 0.45, 0.5), "paint_orange"); cup(q, Vector3(5.5, UP + 0.45, 0.5))

static func _mess(q: Room) -> void:
	var k := q.k; var r := q.r
	k.box(Vector3(2.8, 0.9, 0.7), Vector3(3.4, F + 0.45, 0.48), "steel", 0.01); q.block(Vector3(2.8, 0.9, 0.7), at(Vector3(3.4, F + 0.45, 0.48))); k.box(Vector3(1.2, 0.95, 0.75), Vector3(1.25, F + 0.475, 0.5), "paint_dark", 0.02); q.block(Vector3(1.2, 0.95, 0.75), at(Vector3(1.25, F + 0.475, 0.5)))
	k.box(Vector3(0.5, 0.45, 0.03), Vector3(1.25, F + 0.22, 1.05), "paint_dark", 0.0, Vector3(80, 0, 0)); k.box(Vector3(1.4, 0.4, 0.8), Vector3(1.3, F + 1.95, 0.55), "steel", 0.02, Vector3(0, 0, -14))
	for i in 4: k.cyl(0.11, 0.14, Vector3(r.randf_range(0.8, 4.4), F + 0.98, r.randf_range(0.3, 0.7)), "steel", Vector3(r.randf_range(-20, 90), 0, 0), 12, 0.01)
	k.box(Vector3(4.2, 1.05, 0.5), Vector3(2.7, F + 0.525, 2.05), "paint_white", 0.02); k.box(Vector3(4.3, 0.05, 0.6), Vector3(2.7, F + 1.07, 2.05), "steel", 0.01); q.block(Vector3(4.2, 1.1, 0.55), at(Vector3(2.7, F + 0.55, 2.05))); silt(q, at(Vector3(2.7, F + 1.095, 2.05)), Vector2(4.26, 0.58), 0.07)
	k.xf = at(Vector3(3.6, F + 1.85, 0.12), 0.0, 0.0, -9.0); k.box(Vector3(1.4, 0.75, 0.03), Vector3.ZERO, "paint_dark", 0.01)
	for e: Array in [["TODAY", 0.22], ["FISH PIE", 0.0], ["PEAS", -0.2]]: DevKit.text(k, e[0], Vector3(0, e[1], 0.02), Vector3.ZERO, 0.13, CHALK)
	k.xf = Transform3D.IDENTITY
	# the long tables: one still stands as it was laid, the rest went to the end the water ran to
	var stay := teo_table(q.plan); var end := 1.0 if stay < 5.0 else -1.0; var wallx := 9.9 if end > 0 else 0.1
	table(q, at(Vector3(stay, F, 5.1), 90.0), Vector2(2.6, 0.85)); bench(q, at(Vector3(stay - 0.72, F, 5.1), 90.0), 2.4); bench(q, at(Vector3(stay + 0.75, F + 0.14, 5.0), 82.0, 90.0), 2.4)
	silt(q, at(Vector3(stay, F + 0.766, 5.1)), Vector2(0.84, 2.58), 0.11, Vector2(0.0, 0.4))
	# what was laid on it slid to the end the water ran to and lies there in the silt, on its side or half under
	for i in 6: k.lathe(PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.038, 0.01), Vector2(0.04, 0.085), Vector2(0.034, 0.085), Vector2(0.032, 0.02), Vector2(0.0, 0.02)]), Vector3(stay + end * r.randf_range(0.05, 0.34), F + r.randf_range(0.79, 0.815), 4.0 + r.randf_range(0.0, 0.95)), "ceramic", Vector3(r.randf_range(68, 112), r.randf() * 360.0, 0), 10, false)
	for i in 4: k.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.12, 0.018), Vector2(0.115, 0.022), Vector2(0.0, 0.008)]), Vector3(stay + end * r.randf_range(0.0, 0.3), F + 0.80, [4.1, 4.45, 4.8, 6.15][i]), "ceramic", Vector3(r.randf_range(14, 48), r.randf() * 360.0, 0), 12, false)
	bench(q, at(Vector3(stay + end * 0.35, F + 0.12, 6.62), 6.0, 10.0, end * 34.0), 1.9)      # thrown against the end of it
	for i in 3: table(q, at(Vector3(wallx - end * (0.55 + 0.55 * i), F + 0.35 + 0.25 * i, 5.4 + r.randf_range(-0.6, 0.6)), 90.0 + r.randf_range(-20, 20), end * r.randf_range(50, 78), r.randf_range(-8, 8)), Vector2(2.4, 0.85), false)
	q.block(Vector3(1.6, 1.0, 2.6), at(Vector3(wallx - end * 0.8, F + 0.5, 5.4)))
	for i in 4: bench(q, at(Vector3(wallx - end * r.randf_range(0.6, 1.9), F + r.randf_range(0.2, 0.9), r.randf_range(4.0, 6.6)), r.randf() * 360, r.randf_range(-40, 40), r.randf_range(20, 70)), 2.0)
	for i in 14: var p := Vector3(r.randf_range(0.6, 9.4), F + 0.05, r.randf_range(2.9, 6.9)); (cup if i % 2 else plate_).call(q, p)
	mud(q, Vector2(10, 7.5), F, 0.75, Vector2(1.0 if end > 0 else 0.0, 0.8)); afloat(q, Vector3(0, 0, 2.6), Vector3(10, 0, 7.5), 2.36, 9); ceiling(q, Vector2(10, 7.5), 2.42, 6)
	tally(q, wall(q, [[Vector3i(3, 0, 0), E], [Vector3i(3, 0, 0), N_], [Vector3i(3, 0, 1), E]], 1.45))
## x of the mess table that was left standing (Teo's note is on it).
static func teo_table(plan: Plan) -> float: return [3.9, 6.2][plan.rng("mess table").randi_range(0, 1)]

static func _workshop(q: Room) -> void:
	var k := q.k; var r := q.r
	k.xf = at(Vector3(2.3, F, 0.55)); k.box(Vector3(3.6, 0.08, 0.85), Vector3(0, 0.88, 0), "wood", 0.01)
	for x: float in [-1.7, 0.2, 1.7]: k.box(Vector3(0.08, 0.84, 0.8), Vector3(x, 0.42, 0), "paint_grey", 0.0)
	k.box(Vector3(0.24, 0.16, 0.2), Vector3(1.2, 1.0, 0.3), "paint_teal", 0.02); k.box(Vector3(0.05, 0.05, 0.3), Vector3(1.2, 1.0, 0.5), "steel", 0.0)
	k.box(Vector3(3.2, 1.0, 0.03), Vector3(0, 1.75, -0.44), "wood", 0.0)
	for t in 9: if r.randf() < 0.5: k.box(Vector3(0.05, 0.3 + (t % 3) * 0.1, 0.03), Vector3(-1.4 + t * 0.35, 1.7, -0.41), "steel_dark", 0.0, Vector3(0, 0, r.randf_range(-40, 40)))
	k.xf = Transform3D.IDENTITY; q.block(Vector3(3.6, 0.92, 0.85), at(Vector3(2.3, F + 0.46, 0.55))); silt(q, at(Vector3(2.3, F + 0.92, 0.55)), Vector2(3.56, 0.82), 0.08)
	# the lathe and the pillar drill; the drill lies on the lathe's bed
	k.xf = at(Vector3(9.2, F, 4.4), -90.0); k.box(Vector3(2.2, 0.8, 0.6), Vector3(0, 0.4, 0), "paint_green", 0.03); k.box(Vector3(0.6, 0.5, 0.5), Vector3(-0.8, 1.05, 0), "paint_green", 0.03); k.cyl(0.04, 1.4, Vector3(0.2, 1.0, 0), "steel", Vector3(0, 0, 90), 8, 0.0); k.box(Vector3(0.3, 0.3, 0.4), Vector3(0.9, 1.0, 0), "paint_green", 0.02)
	k.xf = at(Vector3(9.0, F + 0.1, 7.6), 160.0, 68.0, 10.0); k.box(Vector3(0.5, 0.06, 0.5), Vector3(0, 0.03, 0), "paint_dark", 0.0); k.cyl(0.05, 1.7, Vector3(0, 0.85, -0.12), "steel", Vector3.ZERO, 10, 0.0); k.box(Vector3(0.3, 0.4, 0.5), Vector3(0, 1.6, 0.05), "paint_green", 0.03)
	k.xf = Transform3D.IDENTITY; q.block(Vector3(0.7, 1.2, 2.2), at(Vector3(9.2, F + 0.6, 4.4)))
	# the half-built survey vehicle, off its trestles and on its nose
	k.xf = at(Vector3(6.4, F + 0.1, 6.3), 15.0 + r.randf_range(-20, 20), 0.0, -24.0)
	for x: float in [-0.75, 0.75]: for z: float in [-0.45, 0.45]: k.box(Vector3(0.06, 0.9, 0.06), Vector3(x, 0.45, z), "paint_yellow", 0.0)
	for y: float in [0.0, 0.9]: for z: float in [-0.45, 0.45]: k.box(Vector3(1.56, 0.06, 0.06), Vector3(0, y, z), "paint_yellow", 0.0)
	k.box(Vector3(1.5, 0.3, 0.9), Vector3(0, 1.05, 0), "paint_orange", 0.06); k.box(Vector3(0.3, 0.25, 0.3), Vector3(0.6, 0.4, 0), "paint_white", 0.03)
	for z: float in [-0.55, 0.55]: k.cyl(0.13, 0.34, Vector3(-0.55, 0.3, z), "paint_dark", Vector3(0, 0, 90), 12, 0.02); k.ring(0.15, 0.02, Vector3(-0.72, 0.3, z), "steel_dark", Vector3(0, 0, 90), 14, 5)
	k.sag(Vector3(-0.7, 0.9, 0.2), Vector3(-1.5, 0.75, 0.7), 0.1, 0.02, "rubber", 5); var veh := k.xf; k.xf = Transform3D.IDENTITY; q.block(Vector3(1.6, 1.2, 1.0), veh, Vector3(0, 0.55, 0))
	for x: float in [-0.6, 0.9]: q.k.box(Vector3(0.1, 0.7, 1.0), Vector3(6.4 + x, F + 0.12, 7.7), "paint_dark", 0.0, Vector3(80, 20 * x, 0))
	shelf(q, at(Vector3(1.3, F, 9.6), 180.0), 1.7, 2.0, "paint_grey"); shelf(q, at(Vector3(8.9, F, 9.5), 180.0, -7.0), 1.8, 1.6, "rust")
	mud(q, Vector2(10, 10), F, 0.7, Vector2(1.0, 0.7), pools(q)); litter(q, Vector3(2.5, F, 1.6), 1.2, 9, "paint_dark"); afloat(q, Vector3.ZERO, Vector3(10, 0, 10), 2.36, 9); ceiling(q, Vector2(10, 10), 2.42, 8)
	if q.open(Vector3(9.3, F + 0.5, 0.8)): crate(q, at(Vector3(9.3, F, 0.8), 20.0, 12.0), Vector3(0.9, 0.6, 0.6))

static func _power(q: Room) -> void:
	var k := q.k; var r := q.r
	k.xf = at(Vector3(0.6, F, 6.0), 90.0); k.box(Vector3(3.0, 0.85, 0.7), Vector3(0, 0.425, 0), "paint_green", 0.02); k.box(Vector3(3.0, 0.55, 0.08), Vector3(0, 1.1, -0.15), "paint_green", 0.02, Vector3(-30, 0, 0))
	for i in 8: if r.randf() < 0.7: k.cyl(0.07, 0.03, Vector3(-1.2 + i * 0.34, 1.12, -0.11), "paint_white", Vector3(60, 0, 0), 12, 0.005)
	k.box(Vector3(0.18, 0.08, 0.22), Vector3(-1.2, 0.9, 0.15), "black", 0.02); k.sag(Vector3(-1.1, 0.9, 0.3), Vector3(-0.8, 0.3, 0.5), 0.1, 0.01, "rubber", 5); k.xf = Transform3D.IDENTITY; q.block(Vector3(0.75, 1.3, 3.0), at(Vector3(0.6, F + 0.65, 6.0)))
	chair(q, at(Vector3(1.9, F + 0.2, 5.0), 70.0, 100.0))
	# switchgear thrown about by the blowout: one still stands
	for i in 4:
		var lean := [0.0, 9.0, 24.0, 84.0][i] as float; var p := Vector3(9.5 - i * 0.9, F, 9.62 - (0.1 * i if i < 3 else 1.3)); k.xf = at(p, 180.0 + (r.randf_range(-12, 12) if i > 1 else 0.0), lean)
		k.box(Vector3(0.8, 2.1, 0.6), Vector3(0, 1.05, 0), "paint_green", 0.01); k.box(Vector3(0.6, 0.03, 0.01), Vector3(0, 1.6, 0.31), "paint_red", 0.0); k.cyl(0.05, 0.08, Vector3(0, 1.2, 0.33), "black", Vector3(90, 0, 0), 10, 0.01); k.xf = Transform3D.IDENTITY
		if i < 2: q.block(Vector3(0.8, 2.1, 0.6), at(p, 180.0, lean), Vector3(0, 1.05, 0))
	DevKit.text(k, "DIST BOARD A", Vector3(9.5, F + 1.85, 9.30), Vector3(0, 180, 0), 0.08, CHALK)
	# turbine two, split and thrown off its bed where the well came up through the floor; plates of the floor stand up round the hole
	k.xf = at(Vector3(5.0, F + 0.12, 7.5), 8.0, 0.0, 9.0); k.box(Vector3(4.0, 0.3, 1.2), Vector3(0, 0.15, 0), "paint_dark", 0.03); k.cyl(0.6, 1.5, Vector3(-0.9, 0.9, -0.1), "rust", Vector3(0, 0, 90), 16, 0.03); k.pipe_ring(0.7, 0.62, 1.2, Vector3(0.95, 0.9, 0.15), "paint_teal", Vector3(14, 0, 72), 16)
	k.sheet([PackedVector3Array([Vector3(0.1, 1.2, 0.5), Vector3(0.9, 1.5, 0.6)]), PackedVector3Array([Vector3(0.0, 1.9, 0.9), Vector3(0.8, 2.1, 1.1)]), PackedVector3Array([Vector3(-0.2, 2.2, 1.6), Vector3(0.4, 2.3, 1.7)])], "paint_teal", "rust"); k.xf = Transform3D.IDENTITY; q.block(Vector3(3.8, 1.4, 1.2), at(Vector3(5.0, F + 0.8, 7.5), 8.0))
	for i in 6: var a := i * TAU / 6.0; var p := Vector3(6.25 + cos(a) * 0.95, F, 8.75 + sin(a) * 0.9); k.xf = at(p, -rad_to_deg(a) + 90.0); k.sheet([PackedVector3Array([Vector3(-0.4, 0, 0), Vector3(0.4, 0, 0)]), PackedVector3Array([Vector3(-0.3, 0.4, 0.1), Vector3(0.3, 0.35, 0.12)]), PackedVector3Array([Vector3(-0.1, 0.75 + 0.2 * r.randf(), 0.45), Vector3(0.1, 0.7, 0.5)])], "steel_dark", "rust"); k.xf = Transform3D.IDENTITY
	# the pipe from the well: through the east wall to turbine one's inlet
	k.tube(PackedVector3Array([Vector3(9.95, 1.68, 4.6), Vector3(8.9, 1.68, 4.6), Vector3(7.7, 1.68, 5.0), Vector3(7.3, 1.35, 5.0)]), 0.16, "insulation", 10, 0.3); k.tube(PackedVector3Array([Vector3(3.0, 1.0, 5.0), Vector3(2.6, 0.3, 5.0), Vector3(2.6, F + 0.02, 6.1)]), 0.13, "steel_dark", 10, 0.2)
	for z: float in [0.45, 9.55]: k.box(Vector3(9.8, 0.25, 0.18), Vector3(5, 4.6, z), "paint_yellow", 0.02)
	k.bar(Vector3(3.6, 4.4, 0.4), Vector3(4.8, 1.9, 9.3), 0.14, "paint_yellow", 4); k.bar(Vector3(4.0, 3.5, 3.7), Vector3(4.0, 2.4, 3.7), 0.012, "steel_dark", 4); k.box(Vector3(0.2, 0.3, 0.12), Vector3(4.0, 2.3, 3.7), "paint_yellow", 0.02)
	k.box(Vector3(3.6, 0.05, 1.0), Vector3(4.9, 2.55, 0.6), "grate", 0.0); k.box(Vector3(3.4, 0.05, 1.0), Vector3(8.2, 1.95, 0.75), "grate", 0.0, Vector3(6, 0, -22)); ladder(q, Vector3(3.2, F, 0.6), 2.5, 90.0)
	k.bar(Vector3(3.2, 3.5, 1.1), Vector3(6.6, 3.45, 1.1), 0.025, "paint_yellow", 5); k.bar(Vector3(6.6, 3.45, 1.1), Vector3(8.8, 2.0, 1.4), 0.025, "paint_yellow", 5)
	k.box(Vector3(0.05, 2.2, 1.6), Vector3(0.12, F + 1.1, 9.0), "grate", 0.0); k.box(Vector3(0.05, 2.2, 1.2), Vector3(2.7, F + 1.0, 9.2), "grate", 0.0, Vector3(0, 0, -12))     # the stores cage, forced
	mud(q, Vector2(10, 10), F, 0.6, Vector2(0.25, 0.0), [Vector3i(2, 0, 3)] as Array[Vector3i]); boots(q, Vector3(1.4, F + 0.05, 4.2), 100.0); litter(q, Vector3(2.4, F, 7.0), 0.8, 7); afloat(q, Vector3(0.5, 0, 1.5), Vector3(8, 0, 8), 4.85, 9); ceiling(q, Vector2(10, 10), 4.92, 9)

static func _admin(q: Room) -> void:
	var k := q.k; var r := q.r
	k.box(Vector3(4.0, 1.05, 0.55), Vector3(3.0, F + 0.525, 2.1), "wood", 0.02); q.block(Vector3(4.0, 1.05, 0.55), at(Vector3(3.0, F + 0.525, 2.1)))
	desk(q, at(Vector3(1.4, F, 3.7), 8.0)); desk(q, at(Vector3(4.0, F + 0.1, 4.4), -25.0, 0.0, 18.0)); chair(q, at(Vector3(2.0, F, 4.7), 160.0)); chair(q, at(Vector3(5.2, F + 0.25, 3.6), 30.0, 95.0)); k.box(Vector3(0.42, 0.14, 0.34), Vector3(1.2, F + 0.84, 3.7), "paint_green", 0.03); k.box(Vector3(0.40, 0.14, 0.32), Vector3(3.1, F + 0.12, 4.9), "paint_green", 0.03, Vector3(20, 40, 160)); cup(q, Vector3(1.75, F + 0.77, 3.6))
	for i in 5: cabinet(q, at(Vector3(0.6 + i * 0.55, F, 7.05 - (0.5 if i == 3 else 0.0)), 180.0, 78.0 if i == 3 else 0.0))
	k.xf = at(Vector3(5.6, F + 1.45, 7.40), 180.0, 0, 7.0); k.box(Vector3(2.0, 1.2, 0.03), Vector3.ZERO, "paint_white", 0.0)
	for i in 8: k.box(Vector3(0.22, 0.14, 0.005), Vector3(-0.7 + (i % 4) * 0.46, -0.25 + (i / 4) * 0.4, 0.02), "paint_teal" if i % 3 else "paint_orange", 0.0)
	DevKit.text(k, "HALDANE  MODULES 1 TO 8", Vector3(0, 0.46, 0.02), Vector3.ZERO, 0.1, INK); k.xf = Transform3D.IDENTITY
	k.box(Vector3(0.7, 0.9, 0.6), Vector3(9.4, F + 0.45, 3.2), "paint_dark", 0.02); k.box(Vector3(0.6, 0.8, 0.05), Vector3(8.95, F + 0.45, 3.75), "paint_dark", 0.01, Vector3(0, 60, 0)); q.block(Vector3(0.7, 0.9, 0.6), at(Vector3(9.4, F + 0.45, 3.2)))
	mud(q, Vector2(10, 7.5), F, 0.75, Vector2(0.0, 0.85), pools(q)); ladder(q, Vector3(8.75, F, 7.15), UP + 0.35, 180.0); boots(q, Vector3(9.55, F + 0.04, 6.3), -80.0); litter(q, Vector3(3.2, F, 5.8), 1.3, 14); afloat(q, Vector3(0, 0, 2.6), Vector3(10, 0, 7.5), 2.36, 8); ceiling(q, Vector2(10, 7.5), 2.42, 6)
	# the records room: racks gone over like dominoes, files afloat on the last hand's breadth of water
	for i in 3: shelf(q, at(Vector3(1.4 + i * 2.2, UP, 1.0 + 0.1 * i), 0.0, [0.0, 0.0, 13.0][i], 0), 1.8, 2.2, "paint_white" if i % 2 else "cloth", false)
	shelf(q, at(Vector3(2.0, UP, 4.2), 180.0, 0.0), 1.8, 2.2, "paint_white", false); shelf(q, at(Vector3(5.6, UP + 0.2, 3.7), 176.0, -52.0), 1.8, 2.2, "cloth", false)
	table(q, at(Vector3(4.6, UP, 6.45)), Vector2(1.8, 0.8)); chair(q, at(Vector3(5.2, UP, 5.6), 200.0)); mud(q, Vector2(10, 7.5), UP, 0.22, Vector2(0.4, 0.4), [Vector3i(3, 1, 2)] as Array[Vector3i])
	for i in 26: k.box(Vector3(0.22, 0.008, 0.30), Vector3(r.randf_range(0.5, 9.4), 2.5 + 0.305, r.randf_range(0.5, 7.0)), "paper", 0.0, Vector3(r.randf_range(-3, 3), r.randf() * 360, r.randf_range(-3, 3)))
	litter(q, Vector3(3.6, UP, 2.4), 1.5, 14); litter(q, Vector3(6.6, UP, 2.6), 1.2, 9, "cloth"); ceiling(q, Vector2(10, 7.5), 4.92, 6); cup(q, Vector3(4.0, UP + 0.77, 6.6))

static func _lab(q: Room) -> void:
	var k := q.k; var r := q.r
	k.box(Vector3(4.2, 0.9, 0.8), Vector3(3.7, F + 0.45, 7.0), "paint_white", 0.02); k.box(Vector3(4.2, 0.04, 0.84), Vector3(3.7, F + 0.92, 7.0), "black", 0.01); q.block(Vector3(4.2, 0.95, 0.85), at(Vector3(3.7, F + 0.47, 7.0)))
	for i in 9: k.cyl(0.05, 0.16, Vector3(r.randf_range(1.8, 4.2), F + (1.02 if i < 4 else 0.10), 6.95 if i < 4 else r.randf_range(5.4, 6.4)), "glass", Vector3(0 if i < 3 else 90, r.randf() * 360, 0), 10, 0.0)
	k.box(Vector3(1.3, 2.2, 0.8), Vector3(6.75, F + 1.1, 7.0), "paint_white", 0.02); k.box(Vector3(1.1, 0.8, 0.02), Vector3(6.75, F + 1.15, 6.5), "glass", 0.0, Vector3(35, 0, 6)); q.block(Vector3(1.3, 2.2, 0.8), at(Vector3(6.75, F + 1.1, 7.0)))
	k.xf = at(Vector3(1.5, F, 3.75), 90.0); for x: float in [-0.8, 0.8]: k.box(Vector3(0.2, 0.55, 1.0), Vector3(x, 0.27, 0), "paint_dark", 0.02)
	k.cyl(0.6, 2.4, Vector3(0, 1.05, 0), "paint_grey", Vector3(0, 0, 90), 20, 0.04); k.cyl(0.66, 0.14, Vector3(1.45, 0.98, 0.35), "paint_orange", Vector3(0, 50, 90), 20, 0.02); DevKit.text(k, "AUTOCLAVE 2  600 BAR", Vector3(0, 1.3, 0.61), Vector3.ZERO, 0.08, INK); k.xf = Transform3D.IDENTITY; q.block(Vector3(1.2, 1.6, 2.5), at(Vector3(1.5, F + 0.85, 3.75)))
	shelf(q, at(Vector3(7.15, F, 1.3), -90.0, 0, 0), 1.6, 1.8, "glass"); k.box(Vector3(0.3, 0.45, 0.3), Vector3(5.2, F + 1.16, 7.0), "paint_grey", 0.02)
	for i in 3: k.cyl(0.17, 0.05, Vector3(3.2 + i * 0.5, F + 0.55, 6.2), "paint_dark", Vector3(r.randf_range(-60, 60), 0, 20), 12, 0.01); k.cyl(0.02, 0.5, Vector3(3.2 + i * 0.5, F + 0.3, 6.2), "steel", Vector3(0, 0, 10), 6, 0.0)
	k.xf = at(Vector3(4.6, F + 0.05, 5.4), 0, 60, 0); k.box(Vector3(0.5, 0.95, 0.03), Vector3(0, 0.5, 0), "cloth", 0.02); k.xf = Transform3D.IDENTITY          # a lab coat
	mud(q, Vector2(7.5, 7.5), F, 0.4, Vector2(0.0, 0.05)); afloat(q, Vector3(0, 0, 0), Vector3(7.5, 0, 7.5), 2.36, 5); ceiling(q, Vector2(7.5, 7.5), 2.42, 4)

static func _dock_office(q: Room) -> void:
	var k := q.k
	desk(q, at(Vector3(1.4, F, 4.45), 180.0)); k.box(Vector3(0.6, 0.35, 0.35), Vector3(1.2, F + 0.95, 4.5), "paint_grey", 0.02, Vector3(0, 12, 0)); chair(q, at(Vector3(1.9, F + 0.22, 3.2), 20.0, 98.0)); cabinet(q, at(Vector3(0.42, F + 0.25, 2.4), 90.0, 80.0), 3)
	k.box(Vector3(0.03, 0.9, 1.2), Vector3(4.9, F + 1.5, 2.5), "paint_white", 0.0)
	for i in 6: if i != 4: k.box(Vector3(0.02, 0.06, 0.02), Vector3(4.87, F + 1.2 + (i % 3) * 0.2, 1.95 + (i / 3) * 0.15), "brass", 0.0)
	mud(q, Vector2(5, 5), F, 0.6, Vector2(1.0, 1.0)); litter(q, Vector3(3.4, F, 4.0), 0.9, 9); boots(q, Vector3(4.4, F + 0.05, 0.6), 200.0); afloat(q, Vector3.ZERO, Vector3(5, 0, 5), 2.36, 4); ceiling(q, Vector2(5, 5), 2.42, 3)

# ---- the turbine set ----------------------------------------------------------------------------------------------------
## [body mesh, flywheel mesh]. Body: bedplate, turbine casing, generator with its exciter, the inlet flange. Long along x.
static func turbine_meshes() -> Array:
	var k := Kit.new()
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
	var w := Kit.new()
	w.cyl(0.85, 0.2, Vector3.ZERO, "steel", Vector3(0, 0, 90), 24, 0.02)
	w.cyl(0.25, 0.26, Vector3.ZERO, "paint_dark", Vector3(0, 0, 90), 16, 0.01)
	for i in 6: w.box(Vector3(0.06, 0.22, 1.2), Vector3.ZERO, "steel_dark", 0.005, Vector3(i * 30.0, 0, 0))
	w.box(Vector3(0.22, 0.1, 0.1), Vector3(0, 0.78, 0), "paint_yellow", 0.01)
	return [k.bake(1), w.bake(1)]


# ---- things to take -----------------------------------------------------------------------------------------------------
## Everything the diver can use in the buildings: [key, building, what it is, place in the building's frame, turned (degrees), style or contents].
## A few places differ from town to town, never far from where the paper says.
static func spots(plan: Plan) -> Array:
	var r: RandomNumberGenerator = plan.rng("stores"); var teo := teo_table(plan)
	var pick := func(a: Array) -> Array: return a[0] if plan.fixed_layout else a[r.randi_range(0, a.size() - 1)]
	var ph: Array = pick.call([[Vector3(1.95, F, 9.0), 90.0], [Vector3(1.7, F, 8.9), 60.0], [Vector3(8.9, F, 2.6), -90.0]]); var ws: Array = pick.call([[Vector3(1.2, F, 7.0), 90.0], [Vector3(6.6, F, 1.0), 0.0]])
	var ad: Array = pick.call([[Vector3(9.2, F, 1.0), 0.0], [Vector3(6.4, F, 1.0), 0.0]]); var db: Array = pick.call([[Vector3(6.6, UP, 0.5), 0.0], [Vector3(4.8, UP, 4.4), 180.0]]); var ms: Array = pick.call([[Vector3(3.8, F + 0.9, 0.5), 0.0], [Vector3(2.7, F + 0.9, 0.5), 10.0]])
	return [
		["city_shift", "power", "Shift log", Vector3(0.95, F + 0.86, 6.1), 90.0, "papers"], ["city_dag", "power", "Note on a tag", Vector3(4.0, F + 1.4, 5.8), 0.0, "tag"],
		["bp_reactor", "power", "seabed reactor", Vector3(1.0, F, 8.6) if ph[0].x > 5.0 else Vector3(9.0, F, 7.6), 90.0 if ph[0].x > 5.0 else -90.0, null], ["city_ph_stores", "power", "Stores cage" if ph[0].x < 5.0 else "Stores crate", ph[0], ph[1], {"copper_wire": 4, "mechanical_parts": 1}],
		["bp_rov", "workshop", "remote vehicle", Vector3(8.3, F, 2.2), -90.0, null], ["city_ws_parts", "workshop", "Parts bin", ws[0], ws[1], {"mechanical_parts": 3, "pipe": 4}],
		["city_hollis", "workshop", "Note on the bench", Vector3(3.0, F + 0.93, 0.6), 0.0, "papers"], ["city_ws_scrap", "workshop", "", Vector3(0.95, F, 4.4), 23.0, 5],
		["bp_composite", "lab", "syntactic composite", Vector3(6.3, F, 4.3), -90.0, null], ["city_lab_cabinet", "lab", "Sample cabinet", Vector3(1.7, F, 1.0), 0.0, {"electronics": 1, "data_tape": 1, "glass": 2}], ["city_lab", "lab", "Lab book", Vector3(4.6, F + 0.94, 6.9), 180.0, "papers"],
		["city_evac", "admin", "Notice on the counter", Vector3(2.6, F + 1.08, 2.05), 0.0, "papers"], ["city_mirela", "admin", "Note under the hatch", Vector3(8.6, F + 1.2, 6.98), 180.0, "tag"],
		["city_admin_cupboard", "admin", "Stores cupboard", ad[0], ad[1], {"copper_wire": 6, "polymer": 2}], ["city_records", "admin", "Tape rack", Vector3(4.6, UP + 0.77, 6.4), 180.0, {"data_tape": 2}],
		["city_notice", "dorm_a", "Notice board", Vector3(0.14, F + 1.5, 2.7), 90.0, "clipboard"], ["city_base", "dorm_a", "Note by the ladder", Vector3(8.4, F + 1.4, 0.36), 0.0, "tag"],
		["city_dormb_locker", "dorm_b", "Footlocker", db[0], db[1], {"electronics": 1, "data_tape": 1, "ration": 1}],
		["city_mess_drawer", "mess", "Galley drawer", ms[0], ms[1], {"data_tape": 1, "ration": 2, "water_bottle": 1}], ["city_teo", "mess", "Note on a table", Vector3(teo, F + 0.80, 5.5), 0.0, "papers"],
		["city_dock", "dock", "Dock board", Vector3(4.87, F + 1.5, 2.8), -90.0, "clipboard"],
	]
static func props(s: Node) -> void:
	for e: Array in spots(s.plan):
		var t: Transform3D = s._sl(Transform3D(Basis(Vector3.UP, deg_to_rad(e[4])), s.plan.origin(e[1]) + (e[3] as Vector3)))
		if e[5] == null:
			var m := chest(); var pl := Props.Plans.new(e[0], "Plan chest", e[2], "Haldane, " + _where(e[0]), s, m[0], m[1]); pl.transform = t
			var sh := MeshInstance3D.new(); sh.mesh = m[2]; sh.name = "sheets"; pl.add_child(sh); s.add_child(pl); s.plans[e[0]] = pl
		elif e[5] is Dictionary: s.add_loot(e[0], e[2], t, e[5], "case" if e[0] in ["city_records", "city_mess_drawer"] else "crate")
		elif e[5] is int: s.add_scrap(e[0], t, e[5], 1)
		else: s.add_note(e[0], e[2], t, e[5])
	s.add_scrap("city_tube_scrap", s._sl(Transform3D(Basis.IDENTITY, Vector3((s.plan.gap.x + 0.5) * C, F, 1.2))), 6, 2)

static func _where(bp: String) -> String:
	match bp:
		"bp_reactor": return "power house"
		"bp_rov": return "workshop"
	return "materials lab"

## [chest mesh, shape, sheets mesh]: a steel plan chest of wide drawers, the drawings rolled on top.
static func chest() -> Array:
	var k := Kit.new()
	k.box(Vector3(1.3, 0.9, 0.9), Vector3(0, 0.45, 0), "paint_grey", 0.02)
	for j in 4:
		k.box(Vector3(1.22, 0.17, 0.01), Vector3(0, 0.12 + j * 0.2, 0.455), "paint_grey", 0.004)
		k.box(Vector3(0.3, 0.025, 0.03), Vector3(0, 0.17 + j * 0.2, 0.47), "steel", 0.0)
		k.box(Vector3(0.12, 0.05, 0.005), Vector3(0.4, 0.15 + j * 0.2, 0.461), "paint_white", 0.0)
	var t := Kit.new()
	for i in 3: t.cyl(0.05, 0.95, Vector3(-0.3 + i * 0.14, 0.95, 0.1 - i * 0.05), "paint_white", Vector3(0, 10.0 * i, 90), 10, 0.005)
	t.box(Vector3(0.9, 0.01, 0.6), Vector3(0.1, 0.905, -0.1), "#8d97a0:2", 0.0, Vector3(0, 8, 0))
	var c := ConvexPolygonShape3D.new(); var pts := PackedVector3Array()
	for x: float in [-0.7, 0.7]: for y: float in [0.0, 1.1]: for z: float in [-0.5, 0.5]: pts.append(Vector3(x, y, z))
	c.points = pts
	return [k.bake(1), c, t.bake(1)]
