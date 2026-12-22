extends RefCounted
## The shapes of the small things between the finds (wayside.gd). Worker thread: named materials only (kit.gd). y = 0 is the sand,
## a metre or three across, few triangles, readable from ten metres.
const Kit := preload("res://world/pois/kit.gd")
const Ships := preload("res://world/pois/ships.gd")
const STONE := Color(0.52, 0.50, 0.45)
const BONE := Color(0.66, 0.62, 0.50)

static func matte(c: Color) -> String: return Kit.tint("insulation", c)

## Surface arrays of one kind, variant v.
static func build(kind: String, v: int) -> Dictionary:
	var k := Kit.new(); k.rng.seed = hash("way/%s/%d" % [kind, v]); var r := k.rng
	match kind:
		"pot": _pot(k, r)
		"net": _net(k, r)
		"anchor": _anchor(k, r)
		"reel": _reel(k, r)
		"jars": _jars(k, r)
		"basket": _basket(k, r)
		"boots": _boots(k, r)
		"drums": _drums(k, r)
		"cores": _cores(k, r)
		"sonde": _sonde(k, r)
		"cairn": _cairn(k, r)
		"shells": _shells(k, r)
		"den": _den(k, r)
		"octopus": _octopus(k)
		"bones": _bones(k, r)
		"eggs": _eggs(k, r)
		"nodules": _nodules(k, r)
	return k.arrays()

static func _stone(k: Kit, r: RandomNumberGenerator, at: Vector3, s: float, c := STONE, flat := 0.6) -> void:
	var h := s * flat
	k.lathe(PackedVector2Array([Vector2(s * 0.55, -h * 0.5), Vector2(s * 0.95, -h * 0.15), Vector2(s, h * 0.1), Vector2(s * 0.7, h * 0.42), Vector2(0, h * 0.5)]), at, matte(c * r.randf_range(0.8, 1.12)), Vector3(r.randf_range(-9, 9), r.randf() * 360.0, r.randf_range(-9, 9)), 7, true)

## A creel: three hoops on a slatted base, net between them, its line still going up to a float.
static func _pot(k: Kit, r: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.15, 0.15), 0, r.randf_range(-0.12, 0.2))), Vector3(0, 0.04, 0))
	for i in 5: k.box(Vector3(1.0, 0.03, 0.07), Vector3(0, 0, -0.26 + i * 0.13), matte(Color(0.33, 0.26, 0.18)), 0.0)
	for x: float in [-0.46, 0.0, 0.46]:
		var hoop := PackedVector3Array()
		for i in 9: var a := PI * i / 8.0; hoop.append(Vector3(x, sin(a) * 0.46, cos(a) * 0.3))
		k.tube(hoop, 0.017, matte(Color(0.36, 0.28, 0.18)), 5, 0.0)
	for i in range(1, 8):
		var a := PI * i / 8.0; k.beam(Vector3(-0.46, sin(a) * 0.46, cos(a) * 0.3), Vector3(0.46, sin(a) * 0.46, cos(a) * 0.3), 0.011, matte(Color(0.16, 0.34, 0.30)))
	for j in 9:
		var x := -0.4 + j * 0.1; var ring := PackedVector3Array()
		for i in 7: var a := PI * i / 6.0; ring.append(Vector3(x, sin(a) * 0.455, cos(a) * 0.295))
		k.tube(ring, 0.006, matte(Color(0.16, 0.34, 0.30)), 3, 0.0)
	k.sphere(0.12, Vector3(0.12, 0.1, 0.05), matte(Color(0.36, 0.16, 0.10)), 9)                         # who is still in it
	k.xf = Transform3D.IDENTITY
	k.tube(PackedVector3Array([Vector3(0.48, 0.12, 0), Vector3(0.9, 0.05, 0.2), Vector3(1.0, 1.0, 0.15), Vector3(1.25, 2.7, 0.3)]), 0.011, Kit.tint("rubber", Color(0.24, 0.36, 0.58)), 5, 0.3)
	k.sphere(0.16, Vector3(1.25, 2.84, 0.3), "rubber_orange", 12)

## A lost gill net standing on its own floats, still fishing.
static func _net(k: Kit, r: RandomNumberGenerator) -> void:
	var cord := matte(Color(0.42, 0.50, 0.44)); var f := func(u: float, v: float) -> Vector3:
		var top := 2.5 + 0.35 * sin(u * 5.0) - 1.1 * u * u
		return Vector3(u * 3.0, v * top, 0.55 * sin(u * 2.6 + 0.4) + 0.35 * sin(v * 2.4) * cos(u * 3.0))
	for i in 19:
		var u := -1.0 + i / 9.0; var line := PackedVector3Array(); var low := 0.45 if i in [12, 13] else 0.0
		for j in 6: line.append(f.call(u, lerpf(low, 1.0, j / 5.0)))
		k.tube(line, 0.009, cord, 3, 0.0)
	for j in 9:
		var v := j / 8.0; var line := PackedVector3Array()
		for i in 13: line.append(f.call(-1.0 + i / 6.0, v))
		k.tube(line, 0.022 if j == 8 else (0.03 if j == 0 else 0.009), Kit.tint("rubber", Color(0.20, 0.30, 0.42)) if j == 8 else cord, 4 if j in [0, 8] else 3, 0.0)
	for i in 9: k.capsule(0.07, 0.2, (f.call(-0.96 + i * 0.24, 1.0) as Vector3) + Vector3(0, 0.05, 0), "rubber_orange" if i % 3 else "paint_yellow", Vector3(0, 0, 90), 8)
	for i in 14:                                               # weed that has caught in it
		var p: Vector3 = f.call(r.randf_range(-0.9, 0.9), r.randf_range(0.1, 0.8)); var h := r.randf_range(0.2, 0.55)
		k.box(Vector3(r.randf_range(0.03, 0.09), h, 0.008), p, matte(Color(0.30, 0.29, 0.13) * r.randf_range(0.8, 1.2)), 0.0, Vector3(r.randf_range(-25, 25), r.randf() * 180, r.randf_range(-30, 30)))

## An iron anchor with one arm dug in, and what is left of its chain.
static func _anchor(k: Kit, r: RandomNumberGenerator) -> void:
	var iron := matte(Color(0.30, 0.18, 0.12))
	k.xf = Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -1.08)), Vector3(0.25, 0.32, 0))
	k.cyl(0.085, 2.5, Vector3(0, 1.0, 0), iron, Vector3.ZERO, 8, 0.02, 0.065)
	var arc := PackedVector3Array()
	for i in 9: var a := lerpf(-1.15, 1.15, i / 8.0); arc.append(Vector3(0, -0.25 + (1.0 - cos(a)) * 0.95, sin(a) * 0.95))
	k.tube(arc, 0.085, iron, 7, 0.0)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.05, 0.42, 0.36), Vector3(0, 0.27, 0.86 * s), iron, 0.02, Vector3(-28 * s, 0, 0))
	k.cyl(0.085, 2.0, Vector3(0, 2.0, 0), matte(Color(0.26, 0.19, 0.13)), Vector3(0, 0, 90), 8, 0.03)
	k.ring(0.17, 0.03, Vector3(0, 2.36, 0), iron, Vector3(90, 0, 0), 14, 5)
	var foot := k.xf * Vector3(0, 2.4, 0); k.xf = Transform3D.IDENTITY
	k.chain(foot, Vector3(3.4, 0.04, 0.7), 0.17, iron, 0.12); k.chain(Vector3(3.4, 0.04, 0.7), Vector3(4.6, -0.12, 0.1), 0.17, iron)
	for i in 16:
		var p := k.rng.randf(); var at := Vector3(0.0, 1.0, 0.0).lerp(Vector3(2.0, 1.0, 0.0), p) + Vector3(r.randf_range(-0.05, 0.05), -0.05 - p * 0.0, r.randf_range(-0.08, 0.08)); at.y = 0.38 + p * 0.95
		k.sphere(r.randf_range(0.04, 0.09), at, matte([Color(0.47, 0.38, 0.37), Color(0.58, 0.39, 0.19), Color(0.40, 0.39, 0.33)][i % 3]), 7)

## A cable drum that rolled off somebody's deck.
static func _reel(k: Kit, r: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(r.randf_range(8, 16)), 0, 0)), Vector3(0, 0.62, 0))
	var wood := matte(Color(0.29, 0.23, 0.17))
	for s: float in [-1.0, 1.0]:
		k.cyl(0.78, 0.07, Vector3(0, 0, 0.42 * s), wood, Vector3(90, 0, 0), 18, 0.01)
		for i in 6: k.cyl(0.02, 0.02, Vector3(cos(i * TAU / 6.0) * 0.55, sin(i * TAU / 6.0) * 0.55, 0.46 * s), "rust", Vector3(90, 0, 0), 6, 0.0)
		k.cyl(0.09, 0.02, Vector3(0, 0, 0.462 * s), "black", Vector3(90, 0, 0), 10, 0.0)
	k.cyl(0.52, 0.76, Vector3.ZERO, Kit.tint("rubber", Color(0.34, 0.17, 0.09)), Vector3(90, 0, 0), 18, 0.02)
	for i in 7: k.ring(0.53, 0.05, Vector3(0, 0, -0.33 + i * 0.11), Kit.tint("rubber", Color(0.42, 0.20, 0.10) if i % 2 else Color(0.32, 0.16, 0.09)), Vector3(90, 0, 0), 20, 5)
	k.xf = Transform3D.IDENTITY
	k.tube(PackedVector3Array([Vector3(0.5, 0.35, 0.1), Vector3(0.95, 0.06, 0.2), Vector3(1.6, 0.05, 0.7), Vector3(2.3, 0.05, 0.3), Vector3(2.7, 0.05, 0.9), Vector3(2.1, 0.07, 1.3), Vector3(1.6, 0.09, 0.8), Vector3(2.4, -0.05, 0.1)]), 0.045, Kit.tint("rubber", Color(0.42, 0.20, 0.10)), 6, 0.3)

## Stoneware out of a hold: a spill of jars, some whole.
static func _jars(k: Kit, r: RandomNumberGenerator) -> void:
	for i in 13:
		var a := r.randf() * TAU; var d := sqrt(r.randf()) * 1.6; var s := r.randf_range(0.8, 1.15); var c: Color = [Color(0.56, 0.42, 0.27), Color(0.50, 0.33, 0.20), Color(0.60, 0.52, 0.38)][i % 3]
		var lying := r.randf() < 0.72; var rot := Vector3(r.randf_range(75, 100), r.randf() * 360, 0) if lying else Vector3(r.randf_range(-18, 18), 0, r.randf_range(-18, 18))
		var at := Vector3(cos(a) * d, 0.1 if lying else 0.16, sin(a) * d * 0.7)
		if i > 9: at.y += 0.2; at *= Vector3(0.45, 1, 0.45)
		if i % 5 == 4: k.lathe(PackedVector2Array([Vector2(0.09, -0.24), Vector2(0.17, -0.12), Vector2(0.185, 0.03), Vector2(0.17, 0.02), Vector2(0.15, -0.11), Vector2(0.0, -0.2)]), at, matte(c), rot, 11, true)          # a broken one, open
		else: k.lathe(PackedVector2Array([Vector2(0.0, -0.27), Vector2(0.11, -0.27), Vector2(0.17, -0.12), Vector2(0.185, 0.05), Vector2(0.13, 0.19), Vector2(0.06, 0.23), Vector2(0.06, 0.29), Vector2(0.08, 0.31), Vector2(0.045, 0.31), Vector2(0.04, 0.24), Vector2(0.0, 0.22)]), at, matte(c), rot, 11, true)

## A diver's tool basket on its side.
static func _basket(k: Kit, _r: RandomNumberGenerator) -> void:
	k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(68), 0.0, deg_to_rad(4))), Vector3(0, 0.3, 0)); var y := "paint_yellow"
	for h: float in [0.0, 0.24, 0.48]:
		for s: float in [-1.0, 1.0]: k.beam(Vector3(-0.42, h, 0.28 * s), Vector3(0.42, h, 0.28 * s), 0.028, y); k.beam(Vector3(0.42 * s, h, -0.28), Vector3(0.42 * s, h, 0.28), 0.028, y)
	for i in 7: for s: float in [-1.0, 1.0]: k.beam(Vector3(-0.42 + i * 0.14, 0, 0.28 * s), Vector3(-0.42 + i * 0.14, 0.48, 0.28 * s), 0.014, y)
	for i in 7: k.beam(Vector3(-0.42 + i * 0.14, 0, -0.28), Vector3(-0.42 + i * 0.14, 0, 0.28), 0.014, y)
	k.tube(PackedVector3Array([Vector3(-0.42, 0.48, 0), Vector3(-0.2, 0.8, 0), Vector3(0.2, 0.8, 0), Vector3(0.42, 0.48, 0)]), 0.014, "rubber", 5, 0.1)
	k.xf = Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.1, 0.03, 0.75))
	k.box(Vector3(0.46, 0.025, 0.05), Vector3.ZERO, "steel", 0.006); k.ring(0.05, 0.018, Vector3(0.25, 0, 0), "steel", Vector3.ZERO, 10, 5); k.box(Vector3(0.09, 0.028, 0.1), Vector3(-0.24, 0, 0), "steel", 0.008)
	k.xf = Transform3D(Basis(Vector3.UP, -0.8), Vector3(-0.5, 0.05, 0.85))
	k.cyl(0.018, 0.34, Vector3.ZERO, "rubber_orange", Vector3(0, 0, 90), 8, 0.004); k.box(Vector3(0.09, 0.09, 0.16), Vector3(0.17, 0.02, 0), "steel_dark", 0.012)
	k.xf = Transform3D.IDENTITY
	for i in 3: k.box(Vector3(0.14, 0.07, 0.1), Vector3(0.45 + i * 0.13, 0.03, 0.5 + 0.1 * i), "paint_dark", 0.02, Vector3(0, 30 * i, 6))

## Sea boots out of a burst carton. Some stand.
static func _boots(k: Kit, r: RandomNumberGenerator) -> void:
	for i in 15:
		var row := i < 6; var at := Vector3(-1.1 + i * 0.4 + r.randf_range(-0.06, 0.06), 0.0, r.randf_range(-0.1, 0.1)) if row else Vector3(r.randf_range(-1.4, 1.5), 0.02, r.randf_range(0.35, 1.5) * (1.0 if r.randf() < 0.6 else -1.0))
		var up := row or r.randf() < 0.2; var turn := r.randf_range(-0.35, 0.35) if row else r.randf() * TAU
		k.xf = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.0 if up else 1.45), at + Vector3(0, 0.0 if up else 0.1, 0))
		var c := Kit.tint("rubber", [Color(0.30, 0.36, 0.20), Color(0.30, 0.36, 0.20), Color(0.24, 0.29, 0.17)][i % 3])
		k.box(Vector3(0.12, 0.1, 0.32), Vector3(0, 0.06, 0.07), c, 0.04); k.cyl(0.075, 0.34, Vector3(0, 0.26, -0.03), c, Vector3.ZERO, 9, 0.0, 0.085); k.ring(0.08, 0.012, Vector3(0, 0.43, -0.03), "rubber_orange", Vector3.ZERO, 10, 4)
		k.cyl(0.07, 0.01, Vector3(0, 0.42, -0.03), "black", Vector3.ZERO, 9, 0.0)
		k.box(Vector3(0.125, 0.02, 0.33), Vector3(0, 0.01, 0.07), Kit.tint("rubber", Color(0.50, 0.40, 0.24)), 0.006)
	k.xf = Transform3D.IDENTITY

static func _drums(k: Kit, r: RandomNumberGenerator) -> void:
	for d: Array in [[Vector3(0, 0.24, 0), Vector3(88, 20, 0), "rust"], [Vector3(0.95, 0.34, 0.35), Vector3(9, 0, 14), Kit.tint("paint_white", Color(0.20, 0.34, 0.42))], [Vector3(-0.75, 0.05, 0.8), Vector3(72, 130, 0), "rust"]]:
		var o := k.xf; k.xf = o * Transform3D(Basis.from_euler((d[1] as Vector3) * PI / 180.0), d[0])
		k.cyl(0.3, 0.88, Vector3.ZERO, d[2], Vector3.ZERO, 14, 0.02)
		for y: float in [-0.43, -0.15, 0.15, 0.43]: k.ring(0.302, 0.016, Vector3(0, y, 0), "rust", Vector3.ZERO, 14, 4)
		k.cyl(0.035, 0.02, Vector3(0.17, 0.445, 0), "steel_dark", Vector3.ZERO, 8, 0.0)
		for i in 5: k.sphere(r.randf_range(0.04, 0.09), Vector3(r.randf_range(-0.2, 0.2), 0.44, r.randf_range(-0.2, 0.2)), matte([Color(0.47, 0.38, 0.37), Color(0.58, 0.39, 0.19)][i % 2]), 7)
		k.xf = o

## A survey station: a flagged stake and a rack of sediment cores nobody came back for.
static func _cores(k: Kit, r: RandomNumberGenerator) -> void:
	k.cyl(0.02, 1.7, Vector3(-0.8, 0.8, -0.2), "steel", Vector3(0, 0, 5), 7, 0.0)
	k.box(Vector3(0.42, 0.28, 0.008), Vector3(-0.66, 1.46, -0.2), Kit.tint("rubber", Color(0.95, 0.72, 0.10)), 0.0, Vector3(0, 12, -6))
	for z: float in [-0.35, 0.35]:
		for x: float in [-0.45, 0.45]: k.beam(Vector3(x, -0.05, z), Vector3(x, 0.55, z), 0.035, "paint_white")
		k.beam(Vector3(-0.45, 0.5, z), Vector3(0.45, 0.5, z), 0.03, "paint_white"); k.beam(Vector3(-0.45, 0.2, z), Vector3(0.45, 0.2, z), 0.03, "paint_white")
	for i in 5:
		if i == 3: continue                                        # one slot empty
		var x := -0.34 + i * 0.17; var z := -0.5
		for j in 6:
			var l := r.randf_range(0.12, 0.2); k.cyl(0.05, l, Vector3(x, 0.55, z + l * 0.5), matte([Color(0.30, 0.25, 0.19), Color(0.50, 0.45, 0.34), Color(0.20, 0.19, 0.17), Color(0.44, 0.30, 0.18)][(j + i) % 4]), Vector3(90, 0, 0), 9, 0.0); z += l
		for e: float in [-0.52, z + 0.02]: k.cyl(0.058, 0.04, Vector3(x, 0.55, e), "paint_red", Vector3(90, 0, 0), 9, 0.004)

## A current meter on its mooring: a sinker, a line, two yellow glass floats and a green lamp that has not run flat.
static func _sonde(k: Kit, _r: RandomNumberGenerator) -> void:
	k.box(Vector3(0.7, 0.3, 0.7), Vector3(0, 0.1, 0), "concrete", 0.05); k.ring(0.08, 0.018, Vector3(0, 0.28, 0), "rust", Vector3(90, 0, 0), 10, 5)
	k.tube(PackedVector3Array([Vector3(0, 0.3, 0), Vector3(0.12, 3.6, 0.05)]), 0.014, "paint_yellow", 5, 0.0)
	k.cyl(0.075, 0.62, Vector3(0.05, 1.7, 0.02), "paint_white", Vector3(0, 0, -2), 12, 0.02); k.cyl(0.08, 0.06, Vector3(0.05, 2.02, 0.02), "paint_dark", Vector3(0, 0, -2), 12, 0.01)
	k.box(Vector3(0.36, 0.2, 0.012), Vector3(-0.2, 1.7, 0.02), "paint_orange", 0.0)                          # the vane
	for y: float in [2.6, 3.15]: k.sphere(0.22, Vector3(0.1, y, 0.04), "paint_yellow", 14); k.ring(0.225, 0.03, Vector3(0.1, y, 0.04), "paint_yellow", Vector3.ZERO, 16, 4)
	k.cyl(0.03, 0.2, Vector3(0.12, 3.5, 0.05), "steel_dark", Vector3.ZERO, 8, 0.0)

static func _cairn(k: Kit, r: RandomNumberGenerator) -> void:
	var y := 0.1
	for i in 7:
		var s := 0.52 - i * 0.055; _stone(k, r, Vector3(r.randf_range(-0.05, 0.05), y, r.randf_range(-0.05, 0.05)), s, STONE, 0.62); y += s * 0.5
	for i in 7: var a := i * 0.9; _stone(k, r, Vector3(cos(a) * 0.72, 0.04, sin(a) * 0.72), r.randf_range(0.14, 0.27))
	k.box(Vector3(0.05, 0.5, 0.006), Vector3(0.24, y - 0.42, 0.1), Kit.tint("rubber", Color(0.95, 0.42, 0.10)), 0.0, Vector3(14, 20, 10))

## A bed of scallops in a hollow of the sand.
static func _shells(k: Kit, r: RandomNumberGenerator) -> void:
	for i in 46:
		var a := r.randf() * TAU; var d := pow(r.randf(), 0.7) * 1.5; var s := r.randf_range(0.055, 0.12); var c: Color = [Color(0.72, 0.62, 0.54), Color(0.66, 0.46, 0.40), Color(0.78, 0.74, 0.66), Color(0.52, 0.36, 0.32)][i % 4]
		var up := i % 4 == 0; var rot := Vector3(r.randf_range(50, 85), r.randf() * 360, 0) if up else Vector3(r.randf_range(-14, 14), r.randf() * 360, r.randf_range(-14, 14))
		var at := Vector3(cos(a) * d, s * (0.55 if up else 0.12), sin(a) * d)
		k.lathe(PackedVector2Array([Vector2(s, 0.0), Vector2(s * 0.8, s * 0.2), Vector2(s * 0.4, s * 0.34), Vector2(0, s * 0.38)]), at, matte(c), rot, 9, true)
		if up: k.lathe(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(s * 0.5, -s * 0.22), Vector2(s * 0.95, -s * 0.02)]), at, matte(c.lightened(0.12)), rot, 9, true)

## An octopus keeps house: stones pulled round a hole, and what it liked the look of set out in front.
static func _den(k: Kit, r: RandomNumberGenerator) -> void:
	for i in 13:
		var a := lerpf(-0.6, PI + 0.6, i / 12.0); _stone(k, r, Vector3(cos(a) * r.randf_range(0.5, 0.66), 0.09, -sin(a) * 0.5), r.randf_range(0.2, 0.32), STONE, 0.8)
	for i in 7: var a := lerpf(0.0, PI, i / 6.0); _stone(k, r, Vector3(cos(a) * 0.4, 0.3, -sin(a) * 0.42), r.randf_range(0.2, 0.28), STONE, 0.75)
	_stone(k, r, Vector3(0, 0.52, -0.2), 0.5, STONE, 0.5)
	k.cyl(0.3, 0.3, Vector3(0, 0.12, -0.12), "black", Vector3(80, 0, 0), 12, 0.0)
	for i in 18:
		var a := r.randf_range(0.2, PI - 0.2); var d := r.randf_range(0.5, 1.15); var s := r.randf_range(0.03, 0.06)
		k.lathe(PackedVector2Array([Vector2(s, 0.0), Vector2(s * 0.7, s * 0.3), Vector2(0, s * 0.4)]), Vector3(cos(a) * d, 0.01, sin(a) * d), matte([Color(0.78, 0.74, 0.66), Color(0.70, 0.52, 0.46)][i % 2]), Vector3(r.randf_range(-20, 20), 0, r.randf_range(-20, 20)), 7, true)
	k.cyl(0.04, 0.2, Vector3(0.45, 0.04, 0.62), Kit.tint("paint_white", Color(0.10, 0.42, 0.24)), Vector3(88, 40, 0), 9, 0.01); k.cyl(0.016, 0.08, Vector3(0.36, 0.045, 0.52), Kit.tint("paint_white", Color(0.10, 0.42, 0.24)), Vector3(88, 40, 0), 7, 0.0)
	k.ring(0.07, 0.012, Vector3(-0.35, 0.03, 0.7), "brass", Vector3(8, 0, 0), 14, 5); k.box(Vector3(0.26, 0.018, 0.035), Vector3(-0.05, 0.02, 0.85), "steel", 0.005, Vector3(0, 28, 0))
	k.cyl(0.05, 0.05, Vector3(0.12, 0.03, 0.55), "paint_red", Vector3(10, 0, 0), 10, 0.005)

## Its owner, looking out. Drawn on its own so that it can pull back.
static func _octopus(k: Kit) -> void:
	var skin := matte(Color(0.52, 0.22, 0.13)); var pale := matte(Color(0.66, 0.40, 0.28))
	k.sphere(0.13, Vector3(0, 0.27, -0.02), skin, 12); k.sphere(0.1, Vector3(0, 0.2, 0.08), skin, 12)
	for s: float in [-1.0, 1.0]:
		k.sphere(0.036, Vector3(0.065 * s, 0.33, 0.085), pale, 8); k.box(Vector3(0.034, 0.009, 0.01), Vector3(0.065 * s, 0.335, 0.119), "black", 0.0)
		k.tube(PackedVector3Array([Vector3(0.06 * s, 0.15, 0.1), Vector3(0.2 * s, 0.1, 0.25), Vector3(0.34 * s, 0.05, 0.3), Vector3(0.42 * s, 0.07, 0.42), Vector3(0.36 * s, 0.05, 0.5)]), 0.028, skin, 6, 0.1)
		k.tube(PackedVector3Array([Vector3(0.03 * s, 0.13, 0.13), Vector3(0.08 * s, 0.05, 0.32), Vector3(0.02 * s, 0.04, 0.5), Vector3(0.1 * s, 0.04, 0.6)]), 0.024, skin, 6, 0.1)

## Ribs and backbone of something long dead, half under.
static func _bones(k: Kit, r: RandomNumberGenerator) -> void:
	for i in 9: var s := 0.17 - absf(i - 3) * 0.012; k.cyl(s, 0.2, Vector3(-1.6 + i * 0.42, 0.06, r.randf_range(-0.06, 0.06)), matte(BONE * r.randf_range(0.85, 1.05)), Vector3(r.randf_range(-12, 12), r.randf_range(-14, 14), 90), 9, 0.03); k.box(Vector3(0.08, 0.32, 0.05), Vector3(-1.6 + i * 0.42, 0.24, 0), matte(BONE * 0.9), 0.01, Vector3(0, 0, r.randf_range(8, 24)))
	for i in 6:
		for s: float in [-1.0, 1.0]:
			if s < 0.0 and i in [1, 4]: continue
			var h := (1.35 - absf(i - 2) * 0.17) * r.randf_range(0.85, 1.0); var x := -1.4 + i * 0.42
			k.tube(PackedVector3Array([Vector3(x, 0.08, 0.12 * s), Vector3(x + 0.05, 0.12, 0.6 * s), Vector3(x + 0.12, h * 0.6, 0.98 * s), Vector3(x + 0.22, h, 0.8 * s), Vector3(x + 0.3, h * 1.15, 0.45 * s)]), 0.045, matte(BONE * r.randf_range(0.9, 1.08)), 6, 0.3)
	k.xf = Transform3D(Basis(Vector3.BACK, -0.12), Vector3(2.35, 0.1, 0.1))
	k.cyl(0.42, 1.5, Vector3(0.5, 0.12, 0), matte(BONE), Vector3(0, 0, -86), 9, 0.05, 0.07); k.sphere(0.36, Vector3(-0.25, 0.15, 0), matte(BONE * 0.95), 10)
	k.xf = Transform3D.IDENTITY

## Squid eggs: white fingers in mops, tied to the sand.
static func _eggs(k: Kit, r: RandomNumberGenerator) -> void:
	for m in 5:
		var c := Vector3(cos(m * 1.3) * 0.45, 0, sin(m * 1.3) * 0.4) if m > 0 else Vector3.ZERO
		for i in 15:
			var a := r.randf() * TAU; var lean := r.randf_range(0.1, 0.85); var l := r.randf_range(0.2, 0.36); var tip := c + Vector3(cos(a) * sin(lean), cos(lean), sin(a) * sin(lean)) * l
			k.tube(PackedVector3Array([c + Vector3(cos(a) * 0.03, 0.0, sin(a) * 0.03), c.lerp(tip, 0.5) + Vector3(0, 0.05, 0), tip]), 0.021, matte(Color(0.84, 0.83, 0.76) * r.randf_range(0.9, 1.04)), 6, 0.05); k.sphere(0.027, tip, matte(Color(0.90, 0.86, 0.76)), 7)

## Manganese nodules, lying where they grew, a millimetre in a million years.
static func _nodules(k: Kit, r: RandomNumberGenerator) -> void:
	for i in 52:
		var a := r.randf() * TAU; var d := sqrt(r.randf()) * 2.2; var s := r.randf_range(0.045, 0.13)
		k.lathe(PackedVector2Array([Vector2(s * 0.9, -s * 0.2), Vector2(s, s * 0.15), Vector2(s * 0.8, s * 0.55), Vector2(s * 0.35, s * 0.8), Vector2(0, s * 0.82)]), Vector3(cos(a) * d, 0.0, sin(a) * d), matte(Color(0.17, 0.15, 0.145) * r.randf_range(0.8, 1.3)), Vector3(r.randf_range(-20, 20), r.randf() * 360, r.randf_range(-20, 20)), 7, true)
