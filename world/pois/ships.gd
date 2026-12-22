extends RefCounted
## Vessels on the seabed: side trawlers, the dive ship Halcyon, Brekke's salvage barge, a nineteenth-century schooner,
## lifeboats. Worker thread: everything goes into the kit (kit.gd). Each builds in its own frame: +X towards the bow,
## y = 0 on the sand at the middle of the find.
const Kit := preload("res://world/pois/kit.gd")
const BLACK := Color(0.11, 0.115, 0.12)
const WOOD := Color(0.30, 0.22, 0.15)
const WOOD_DARK := Color(0.20, 0.15, 0.10)
const BUFF := Color(0.74, 0.58, 0.34)
const NET := Color(0.22, 0.30, 0.20)
const VERDIGRIS := Color(0.32, 0.55, 0.46)

# ---- a hull from stations ----------------------------------------------------------------------------------------------
## Half breadth and keel at u (0 stern .. 1 bow): profile points (half breadth, y) from the keel up to the bulwark top.
static func station(u: float, B: float, D: float, s0: float, s1: float, fine := 1.7, transom := 0.85) -> Array:
	var fore := maxf(0.0, (u - 0.5) / 0.5)
	var b := maxf(B * (1.0 - pow(fore, fine)) * (transom + (1.0 - transom) * minf(1.0, u * 6.0)), 0.05)
	var d := D * (1.0 - 0.75 * pow(maxf(0.0, (u - 0.62) / 0.38), 1.4))
	var s := lerpf(s0, s1, pow(u, 2.4))
	return [Vector2(0.0, -d), Vector2(b * 0.5, -d * 0.95), Vector2(b * 0.88, -d * 0.62), Vector2(b, -d * 0.12), Vector2(b, s * 0.55), Vector2(b * 1.01, s)]

## What years under water do to a hull: every plate its own shade of dirt and growth, heavier low down.
static func worn(mat: Variant, r: RandomNumberGenerator, low: float) -> Variant:
	var key := str(mat); var c := Color.WHITE
	if key.begins_with("t:paint_white:"): c = Color(key.get_slice(":", 2))
	elif Kit.FAM.has(key) and Kit.FAM[key][0] == "vc:paint": c = Kit.FAM[key][1]
	else: return mat
	return Kit.tint("paint_white", (c * r.randf_range(0.72, 0.98)).lerp(Color(0.27, 0.27, 0.20), clampf(low * 0.42 + r.randf_range(-0.05, 0.16), 0.0, 0.6)))
## Rust that has run down a side from the rail. `at` gives the point of the side at (x along, 0 top .. 1 bottom) and how far out to hold it.
static func runs(k: Kit, n: int, r: RandomNumberGenerator, at: Callable) -> void:
	for i in n:
		var u := r.randf_range(0.03, 0.9); var w := r.randf_range(0.03, 0.15); var len_ := r.randf_range(0.3, 1.0) * r.randf_range(0.5, 1.0); var side := 1.0 if r.randf() < 0.5 else -1.0
		var c := Color(0.36, 0.17, 0.08).lerp(Color(0.22, 0.12, 0.07), r.randf()); var drift := r.randf_range(-0.05, 0.05)
		for j in 3:
			var v0 := j / 3.0; var v1 := (j + 1) / 3.0; var w0 := w * (1.0 - v0 * 0.75); var w1 := w * (1.0 - v1 * 0.75) if j < 2 else 0.004
			var a: Vector3 = at.call(u, v0 * len_, side); var b: Vector3 = at.call(u, v1 * len_, side); a.x += drift * v0; b.x += drift * v1
			k._quad(k._surf(Kit.tint("insulation", c)), k.xf, a + Vector3(-w0, 0, 0), a + Vector3(w0, 0, 0), b + Vector3(w1, 0, 0), b + Vector3(-w1, 0, 0), Vector3(0, 0, side))

## Shell, transom and deck (deck `bul` below the bulwark top). mats: [bottom, boot, topsides, deck]. Collision in four boxes,
## growth on the deck. Returns the deck height at u as a Callable.
static func hull(k: Kit, L: float, B: float, D: float, s0: float, s1: float, mats: Array, bul := 0.85, n := 16, fine := 1.7, transom := 0.85) -> Callable:
	var X := func(u: float) -> float: return -L * 0.5 + u * L
	var w := RandomNumberGenerator.new(); w.seed = hash(k.rng.seed); var old := k.age >= 1                      # dice of its own: nothing else on the wreck moves
	for i in n:
		var u0 := float(i) / n; var u1 := float(i + 1) / n
		var a: Array = station(u0, B, D, s0, s1, fine, transom); var b: Array = station(u1, B, D, s0, s1, fine, transom)
		for j in 5:
			var mat: Variant = mats[0] if j < 2 else (mats[1] if j == 2 else mats[2])
			if j == 3 and i % 6 == 3: mat = "rust"
			for side: float in [-1.0, 1.0]:
				var p := [Vector3(X.call(u0), a[j].y, a[j].x * side), Vector3(X.call(u1), b[j].y, b[j].x * side), Vector3(X.call(u1), b[j + 1].y, b[j + 1].x * side), Vector3(X.call(u0), a[j + 1].y, a[j + 1].x * side)]
				var nrm: Vector3 = ((p[1] - p[0]).cross(p[3] - p[0])).normalized() * side
				if nrm.dot(Vector3(0, -0.3, side)) < 0.0: nrm = -nrm
				k._quad(k._surf(worn(mat, w, 1.0 - j / 5.0) if old else mat), k.xf, p[0], p[1], p[2], p[3], nrm)
				if j >= 3: k._quad(k._surf(mats[2]), k.xf, p[0], p[1], p[2], p[3], -nrm)
	var st: Array = station(0.0, B, D, s0, s1, fine, transom)
	for j in st.size() - 1:
		for side: float in [-1.0, 1.0]:
			k._quad(k._surf(mats[2] if j > 2 else mats[0]), k.xf, Vector3(-L * 0.5, st[j].y, 0.0), Vector3(-L * 0.5, st[j].y, st[j].x * side), Vector3(-L * 0.5, st[j + 1].y, st[j + 1].x * side), Vector3(-L * 0.5, st[j + 1].y, 0.0), Vector3.LEFT)
	if old: runs(k, int(L * 2.4), w, func(u: float, v: float, side: float) -> Vector3:
		var p: Array = station(u, B, D, s0, s1, fine, transom); var y := lerpf((p[5] as Vector2).y - 0.05, (p[2] as Vector2).y, v)
		for j in [4, 3, 2]:
			if y >= (p[j] as Vector2).y: return Vector3(X.call(u), y, (lerpf((p[j] as Vector2).x, (p[j + 1] as Vector2).x, (y - p[j].y) / maxf(p[j + 1].y - p[j].y, 0.01)) + 0.02) * side)
		return Vector3(X.call(u), y, (p[2] as Vector2).x * side))
	var deck := func(u: float) -> float: return lerpf(s0, s1, pow(clampf(u, 0.0, 1.0), 2.4)) - bul
	var m := 12
	for i in m:
		var u0 := float(i) / m * 0.97; var u1 := float(i + 1) / m * 0.97
		var b0: float = (station(u0, B, D, s0, s1, fine, transom)[5] as Vector2).x; var b1: float = (station(u1, B, D, s0, s1, fine, transom)[5] as Vector2).x
		k._quad(k._surf(mats[3]), k.xf, Vector3(X.call(u0), deck.call(u0), -b0), Vector3(X.call(u1), deck.call(u1), -b1), Vector3(X.call(u1), deck.call(u1), b1), Vector3(X.call(u0), deck.call(u0), b0), Vector3.UP)
	for c in 4:
		var u := (c + 0.5) / 4.0; var b: float = (station(minf(u, 0.9), B, D, s0, s1, fine, transom)[3] as Vector2).x
		var dk: float = deck.call(u); var dd: float = (station(u, B, D, s0, s1, fine, transom)[0] as Vector2).y
		k.block(Vector3(L / 4.0, dk - dd, b * 1.8), Vector3(X.call(u), (dk + dd) * 0.5, 0.0))
		k.patch(Vector2(L / 4.0 * 0.9, b * 1.5), Vector3(X.call(u), dk + 0.01, 0.0))
	return deck

## Painted name on both bows and the stern.
static func names(k: Kit, L: float, B: float, s1: float, text: String, h: float, color := Color(0.92, 0.9, 0.84)) -> void:
	k.label(text, Vector3(L * 0.36, s1 * 0.62, B * 0.66), Vector3(0, -8, 0), h, color)
	k.label(text, Vector3(L * 0.36, s1 * 0.62, -B * 0.66), Vector3(0, 188, 0), h, color)
	k.label(text, Vector3(-L * 0.5 - 0.03, s1 * 0.3, 0.0), Vector3(0, -90, 0), h * 0.8, color)

## A wheelhouse or a deckhouse: walls with a door gap aft to starboard, a row of windows forward. Returns its floor frame.
static func house(k: Kit, at: Vector3, d: float, w: float, h: float, wall: Variant, windows := 3, door := true) -> Transform3D:
	var o := k.xf; k.xf = o * Transform3D(Basis.IDENTITY, at); var t := 0.08
	k.solid(Vector3(d, t, w), Vector3(0, t * 0.5, 0), "steel_dark", 0.01, Vector3.ZERO, false)
	k.solid(Vector3(d + 0.3, t, w + 0.3), Vector3(0.1, h, 0), wall, 0.02)
	k.solid(Vector3(t, 1.0, w), Vector3(d * 0.5, 0.5, 0), wall, 0.01, Vector3.ZERO, false)
	k.box(Vector3(t, 0.35, w), Vector3(d * 0.5, h - 0.17, 0), wall, 0.01)
	for i in windows + 1:
		var z := -w * 0.5 + 0.06 + i * (w - 0.12) / windows
		k.box(Vector3(t, h, 0.12), Vector3(d * 0.5, h * 0.5, z), wall, 0.01)
	for i in windows: k.box(Vector3(0.02, h - 1.4, (w - 0.12) / windows - 0.14), Vector3(d * 0.5 + 0.02, 1.0 + (h - 1.35) * 0.5, -w * 0.5 + 0.06 + (i + 0.5) * (w - 0.12) / windows), "glass_dark", 0.0)
	for s: float in [-1.0, 1.0]:
		k.solid(Vector3(d, 1.0, t), Vector3(0, 0.5, s * w * 0.5), wall, 0.01, Vector3.ZERO, false)
		k.box(Vector3(d, 0.4, t), Vector3(0, h - 0.2, s * w * 0.5), wall, 0.01)
		k.solid(Vector3(d * 0.35, h, t), Vector3(-d * 0.325, h * 0.5, s * w * 0.5), wall, 0.01, Vector3.ZERO, false)
		k.box(Vector3(d * 0.2, h, t), Vector3(d * 0.4, h * 0.5, s * w * 0.5), wall, 0.01)
	if door:
		k.solid(Vector3(t, h, w * 0.55), Vector3(-d * 0.5, h * 0.5, -w * 0.225), wall, 0.01, Vector3.ZERO, false)
		k.box(Vector3(t, 0.4, w * 0.45), Vector3(-d * 0.5, h - 0.2, w * 0.275), wall, 0.01)
	else: k.solid(Vector3(t, h, w), Vector3(-d * 0.5, h * 0.5, 0), wall, 0.01, Vector3.ZERO, false)
	k.box(Vector3(0.6, 0.95, w - 0.3), Vector3(d * 0.5 - 0.38, 0.48, 0), "paint_dark", 0.02)                 # console
	k.box(Vector3(0.62, 0.05, w - 0.25), Vector3(d * 0.5 - 0.4, 0.97, 0), "paint_grey", 0.01, Vector3(0, 0, 8))
	k.cyl(0.2, 0.05, Vector3(d * 0.5 - 0.5, 1.12, 0.0), "brass", Vector3(0, 0, 70), 14, 0.01)              # wheel
	k.xf = o
	return o * Transform3D(Basis.IDENTITY, at + Vector3(0, 0.08, 0))

## A heap of net with floats.
static func net(k: Kit, at: Vector3, size: Vector3, r: RandomNumberGenerator) -> void:
	var mat := Kit.tint("insulation", NET)
	for i in 7:
		var p := at + Vector3(r.randf_range(-0.5, 0.5) * size.x, 0.0, r.randf_range(-0.5, 0.5) * size.z)
		k.cyl(r.randf_range(0.35, 0.6) * size.y * 2.0, size.y * r.randf_range(0.6, 1.0), p + Vector3(0, size.y * 0.35, 0), mat, Vector3(r.randf_range(-8, 8), r.randf() * 90, 0), 7, 0.0, r.randf_range(0.2, 0.4))
	for i in 6:
		var p := at + Vector3(r.randf_range(-0.5, 0.5) * size.x, size.y * r.randf_range(0.5, 0.9), r.randf_range(-0.5, 0.5) * size.z)
		k.sphere(0.11, p, "rubber_orange", 8)
	k.patch(Vector2(size.x * 0.8, size.z * 0.8), at + Vector3(0, size.y * 0.8, 0))

## Scrap scattered round a wreck, on the sand.
static func strew(k: Kit, n: int, r0: float, r1: float, sx: float, sz: float, r: RandomNumberGenerator, pieces := 4) -> void:
	for i in n:
		var a := r.randf() * TAU; var d := r.randf_range(r0, r1)
		var p := Vector3(cos(a) * d * sx, 0.0, sin(a) * d * sz)
		k.scrap("scrap%d" % i, k.on_ground(p.x, p.z, 0.05), a, pieces, i)

# ---- side trawler ---------------------------------------------------------------------------------------------------------
## A 22 m side trawler: high bow, wheelhouse and funnel aft, two gallows to starboard, mast and derrick forward.
## Sank fishing the canyon head with her gear fast on the bottom. Listing hard, half in the silt.
static func trawler(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var L := 22.0; var B := 3.2; var D := 2.4; var s0 := 1.7; var s1 := 3.1
	var roll := 24.0 if int(e.variant) == 0 else 48.0
	var hx := Transform3D(Basis.from_euler(Vector3(deg_to_rad(roll), 0.0, deg_to_rad(-4.0))), Vector3(0, D - 0.95, 0))
	k.xf = hx
	var black := Kit.tint("paint_white", BLACK)
	var deck: Callable = hull(k, L, B, D, s0, s1, ["paint_red", "paint_white", black, "rust"], 0.8)
	names(k, L, B, s1, str(e.name).get_slice(" ", 1).to_upper(), 0.42)
	k.label("LK %d" % (180 + int(e.i) * 37), Vector3(L * 0.27, s1 * 0.25, B * 0.8), Vector3(0, -5, 0), 0.5)
	k.box(Vector3(L * 0.82, 0.12, 0.1), Vector3(-1.2, 1.05, B + 0.03), "rubber", 0.02)
	k.box(Vector3(L * 0.82, 0.12, 0.1), Vector3(-1.2, 1.05, -B - 0.03), "rubber", 0.02)
	k.box(Vector3(L * 0.66, 0.3, 0.16), Vector3(-2.0, -D - 0.1, 0), "paint_red", 0.03)                        # keel
	k.cyl(0.42, 0.1, Vector3(-L * 0.5 + 0.4, -D * 0.6, 0), "brass", Vector3(0, 0, 90), 10, 0.02)
	for i in 3: k.box(Vector3(0.05, 0.62, 0.26), Vector3(-L * 0.5 + 0.4, -D * 0.6, 0), "brass", 0.01, Vector3(i * 60 + 15, 0, 0))
	# wheelhouse and funnel aft
	var wh := house(k, Vector3(-5.6, deck.call(0.25), 0), 2.6, 2.6, 2.3, "paint_white")
	k.box(Vector3(0.9, 0.06, 0.9), Vector3(-5.0, deck.call(0.25) + 2.42, 0), "paint_dark", 0.01)
	k.ring(0.28, 0.06, Vector3(-4.25, deck.call(0.25) + 1.6, 1.36), "rubber_orange", Vector3(90, 0, 0), 14, 6)
	var fy: float = deck.call(0.16)
	k.cyl(0.55, 2.4, Vector3(-8.3, fy + 1.2, 0), Kit.tint("paint_white", BUFF), Vector3(0, 0, -8), 14, 0.03)
	k.cyl(0.57, 0.5, Vector3(-8.47, fy + 2.55, 0), black, Vector3(0, 0, -8), 14, 0.02)
	k.block(Vector3(1.1, 2.6, 1.1), Vector3(-8.3, fy + 1.3, 0))
	# mast and derrick forward (variant 1: snapped, lying over the side)
	var my: float = deck.call(0.74)
	if int(e.variant) == 0:
		k.cyl(0.12, 7.0, Vector3(5.2, my + 3.5, 0), "paint_white", Vector3.ZERO, 10, 0.01)
		k.cyl(0.06, 5.0, Vector3(3.4, my + 1.6, 0), "steel", Vector3(0, 0, 58), 8, 0.01)
		k.box(Vector3(0.1, 0.1, 1.6), Vector3(5.2, my + 5.6, 0), "paint_white", 0.01)
		k.rope(Vector3(5.2, my + 6.9, 0), Vector3(-5.0, deck.call(0.25) + 2.4, 0), 0.015, "rubber", 0.4)
	else:
		k.cyl(0.12, 2.0, Vector3(5.2, my + 1.0, 0), "paint_white", Vector3.ZERO, 10, 0.01)
		k.cyl(0.12, 5.0, Vector3(5.6, my + 1.0, -3.4), "paint_white", Vector3(72, 20, 0), 10, 0.01)
	# gallows to starboard, the doors hanging off them, the winch between
	for gx: float in [4.0, -3.2]:
		var gy: float = deck.call((gx + L * 0.5) / L)
		k.tube(PackedVector3Array([Vector3(gx - 0.7, gy, B - 0.2), Vector3(gx - 0.7, gy + 2.2, B - 0.2), Vector3(gx - 0.2, gy + 2.6, B + 0.5), Vector3(gx + 0.5, gy + 2.2, B - 0.2), Vector3(gx + 0.5, gy, B - 0.2)]), 0.1, "rust", 8, 0.4)
		k.box(Vector3(2.0, 1.0, 0.1), Vector3(gx - 0.1, gy + 0.6, B + 0.32), "paint_dark", 0.02, Vector3(0, 0, 6))
		k.box(Vector3(2.0, 0.12, 0.2), Vector3(gx - 0.1, gy + 1.1, B + 0.32), "rust", 0.01, Vector3(0, 0, 6))
	var wy: float = deck.call(0.55)
	k.solid(Vector3(1.4, 0.8, 1.6), Vector3(0.6, wy + 0.4, -0.2), "paint_green", 0.03)
	for z: float in [-1.1, 0.7]: k.cyl(0.42, 0.55, Vector3(0.6, wy + 0.55, z), "rust", Vector3(90, 0, 0), 14, 0.02)
	net(k, Vector3(2.2, wy, -1.4), Vector3(3.0, 0.4, 1.4), r)
	k.rope(Vector3(4.0, wy + 2.4, B + 0.4), k.xf.affine_inverse() * (k.on_ground(14.0, 9.0, -0.1)), 0.03, "steel_dark", 0.8)
	# what she carried
	k.loot("galley", "Galley locker", "galley", wh * Vector3(-0.7, 0.02, -0.7), 1.2, "locker")
	k.loot("wheel", "Chart drawer", "wheelhouse", wh * Vector3(0.6, 0.02, 0.8), 0.3, "case")
	if int(e.i) == 0: k.note("trawler_log", "Deck log", wh * Vector3(0.88, 1.02, -0.3), 0.2)
	k.xf = Transform3D.IDENTITY
	strew(k, 3, 13.0, 17.0, 1.0, 0.7, r)

# ---- the dive support ship -------------------------------------------------------------------------------------------------
## DSV Halcyon, 36 m. Bridge block forward, a long working deck aft with the A-frame, the bell, the deck chamber and the dive
## control hut. Gas from the Haldane blowout came up under her in 1976 and she went down at her moorings on the slope edge.
static func dive_ship(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var L := 36.0; var B := 5.4; var D := 3.2; var s0 := 2.3; var s1 := 4.4
	var hx := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-13.0), 0.0, deg_to_rad(-2.5))), Vector3(0, D - 1.0, 0))
	k.xf = hx
	var deck: Callable = hull(k, L, B, D, s0, s1, ["paint_red", "paint_white", "paint_orange", "steel_dark"], 0.95, 18, 1.5, 0.92)
	names(k, L, B, s1, "HALCYON", 0.62)
	for side: float in [-1.0, 1.0]: k.box(Vector3(L * 0.86, 0.16, 0.12), Vector3(-1.5, 1.3, (B + 0.04) * side), "rubber", 0.03)
	# bridge block forward: two decks, wraparound windows, a mast with the strobe that still runs
	var by: float = deck.call(0.66)
	k.solid(Vector3(7.5, 2.6, 8.4), Vector3(6.2, by + 1.3, 0), "paint_white", 0.05)
	k.solid(Vector3(5.6, 2.3, 7.0), Vector3(6.8, by + 3.75, 0), "paint_white", 0.05)
	k.box(Vector3(0.05, 0.9, 6.4), Vector3(9.62, by + 3.9, 0), "glass_dark", 0.0)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(4.6, 0.9, 0.05), Vector3(6.8, by + 3.9, 3.52 * s), "glass_dark", 0.0)
		for i in 5: k.box(Vector3(0.5, 0.5, 0.05), Vector3(3.4 + i * 1.4, by + 1.6, 4.22 * s), "glass_dark", 0.0)
	k.label("DSV HALCYON", Vector3(5.8, by + 1.6, 4.25), Vector3.ZERO, 0.42, Color(0.12, 0.13, 0.14))
	k.box(Vector3(5.8, 0.12, 7.4), Vector3(6.8, by + 4.96, 0), "paint_dark", 0.02)
	k.cyl(0.1, 4.2, Vector3(6.0, by + 7.1, 0), "paint_white", Vector3.ZERO, 10, 0.01)
	k.box(Vector3(0.14, 0.14, 2.6), Vector3(6.0, by + 8.0, 0), "paint_dark", 0.02)
	k.cyl(0.07, 0.14, Vector3(6.0, by + 9.25, 0), "paint_dark", Vector3.ZERO, 8, 0.01)
	k.beacon(Vector3(6.0, by + 9.38, 0), Color(0.85, 0.93, 1.0), "double", 4.5, {"energy": 4.0, "reach": 16.0, "halo": 3.6, "power": 22.0, "lens": 0.08})
	# working deck: A-frame at the stern, the bell fallen under it, the deck chamber and the dive control hut
	var ay: float = deck.call(0.04)
	for s: float in [-1.0, 1.0]: k.cyl(0.22, 7.2, Vector3(-16.4, ay + 3.3, 2.9 * s), "paint_orange", Vector3(-12 * s, 0, 22), 10, 0.03)
	k.cyl(0.24, 6.6, Vector3(-17.7, ay + 6.6, 0), "paint_orange", Vector3(90, 0, 0), 10, 0.03)
	k.cyl(0.3, 0.6, Vector3(-17.7, ay + 6.2, 0), "steel_dark", Vector3(90, 0, 0), 12, 0.02)
	var bell := Vector3(-14.2, deck.call(0.1) + 1.05, -1.6)
	k.sphere(1.0, bell, "paint_yellow", 16)
	k.ring(1.02, 0.06, bell, "steel_dark", Vector3(0, 0, 90), 20, 6)
	k.cyl(0.36, 0.2, bell + Vector3(0, -0.95, 0), "steel_dark", Vector3.ZERO, 14, 0.02)
	for a in 4: k.beam(bell + Vector3(cos(a * PI * 0.5) * 0.9, -0.9, sin(a * PI * 0.5) * 0.9), bell + Vector3(cos(a * PI * 0.5) * 0.4, 1.15, sin(a * PI * 0.5) * 0.4), 0.07, "paint_dark")
	for v: Vector3 in [Vector3(0.95, 0.2, 0), Vector3(0, 0.25, 0.95), Vector3(0, 0.25, -0.95)]: k.cyl(0.11, 0.06, bell + v, "glass_dark", Vector3(0, 0, 90) if v.x != 0.0 else Vector3(90, 0, 0), 10, 0.01)
	k.rope(Vector3(-17.7, ay + 6.0, 0), bell + Vector3(0, 1.2, 0), 0.03, "steel_dark", 0.3)
	k.block(Vector3(2.0, 2.0, 2.0), bell)
	var cy: float = deck.call(0.36)
	var ch := Vector3(-4.6, cy + 1.25, 1.6)
	k.cyl(1.0, 4.8, ch, "paint_white", Vector3(0, 0, 90), 18, 0.03)
	for s: float in [-1.0, 1.0]:
		k.cyl(1.02, 0.25, ch + Vector3(2.45 * s, 0, 0), "paint_orange", Vector3(0, 0, 90), 18, 0.02)
		k.box(Vector3(0.2, 0.5, 1.6), ch + Vector3(1.6 * s, -1.0, 0), "paint_dark", 0.02)
	k.cyl(0.45, 0.2, ch + Vector3(2.65, 0, 0), "steel_dark", Vector3(0, 0, 90), 16, 0.02)
	for x: float in [-1.4, 0.0, 1.4]: k.cyl(0.08, 0.06, ch + Vector3(x, 0.6, 0.78), "glass_dark", Vector3(-38, 0, 0), 10, 0.01)
	k.label("DDC 2", ch + Vector3(-0.5, 0.15, 1.02), Vector3.ZERO, 0.24, Color(0.1, 0.1, 0.1))
	k.block(Vector3(5.0, 2.0, 2.0), ch)
	k.patch(Vector2(4.2, 1.0), ch + Vector3(0, 1.0, 0))
	var hut := house(k, Vector3(-4.6, cy, -2.4), 2.4, 2.4, 2.2, "paint_white", 2)
	k.box(Vector3(1.4, 1.2, 1.2), Vector3(-9.0, deck.call(0.22) + 0.6, 2.8), "paint_grey", 0.03)            # gas quads
	for i in 6: k.bottle(Vector3(-9.5 + (i % 3) * 0.32, deck.call(0.22), -2.7 + (i / 3) * 0.32), Vector3.ZERO, 0.11, 1.5, "paint_white", "paint_grey")
	k.box(Vector3(2.6, 0.05, 2.6), Vector3(-9.6, deck.call(0.22) + 0.02, 0.2), "black", 0.0)                 # moon pool hatch
	k.ring(1.3, 0.08, Vector3(-9.6, deck.call(0.22) + 0.05, 0.2), "hazard", Vector3.ZERO, 4, 4)
	var cr: float = deck.call(0.5)
	k.cyl(0.5, 1.6, Vector3(1.0, cr + 0.8, -3.0), "paint_yellow", Vector3.ZERO, 14, 0.03)
	k.truss(Vector3(1.0, cr + 1.7, -3.0), Vector3(-6.5, cr + 4.2, -3.6), 0.45, 6, "paint_yellow", 0.06)
	# what is still aboard
	k.drawings("Chamber drawings", hut * Vector3(0.75, 0.98, 0.5), 0.4, "tube")
	k.loot("chamber", "Chamber medical lock", "medical", ch + Vector3(2.4, -1.25, -1.0) - Vector3(0, 0, 0), PI * 0.5, "case")
	k.loot("workshop", "Workshop locker", "workshop", Vector3(0.0, deck.call(0.45) + 0.02, 3.6), PI, "locker")
	k.loot("galley", "Galley stores", "galley", Vector3(4.0, deck.call(0.58) + 0.02, -3.4), 0.0, "crate")
	if int(e.i) == 0:
		k.note("halcyon_log", "Dive log", hut * Vector3(0.7, 0.98, -0.4), -0.2, "clipboard")
		k.note("halcyon_letter", "Letter in a locker", Vector3(4.6, deck.call(0.58) + 0.4, -3.8), 0.6)
	k.xf = Transform3D.IDENTITY
	strew(k, 4, 20.0, 24.0, 1.0, 0.6, r)

# ---- the salvage barge -----------------------------------------------------------------------------------------------------
## A flat-deck salvage barge with a lattice crane, deck winches and lift bags still rigged to a pump skid. A marker float
## on a line above her shows from a long way off.
static func salvage_barge(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var L := 26.0; var W := 10.0; var H := 2.6
	var hx := Transform3D(Basis.from_euler(Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(-2.0))), Vector3(0, H * 0.5 - 0.7, 0))
	k.xf = hx
	var hullc := Kit.tint("paint_white", Color(0.26, 0.28, 0.29))
	k.solid(Vector3(L - 5.0, H, W), Vector3.ZERO, hullc, 0.08)
	for s: float in [-1.0, 1.0]:
		k.solid(Vector3(3.2, H * 0.8, W), Vector3(s * (L * 0.5 - 1.85), 0.25, 0), hullc, 0.06, Vector3(0, 0, -24 * s))
		k.box(Vector3(L - 5.0, 0.3, 0.1), Vector3(0, H * 0.5 - 0.3, s * (W * 0.5 + 0.03)), "paint_yellow", 0.01)
		k.box(Vector3(L - 5.2, 0.5, 0.06), Vector3(0, -0.4, s * (W * 0.5 + 0.02)), "rust", 0.0)
		k.label("BREKKE %d" % (7 + int(e.i) * 4), Vector3(-2.0, 0.25, s * (W * 0.5 + 0.06)), Vector3(0, 0 if s > 0.0 else 180, 0), 0.8)
	var dy := H * 0.5
	var wr := RandomNumberGenerator.new(); wr.seed = hash(k.rng.seed)
	runs(k, 60, wr, func(u: float, v: float, side: float) -> Vector3: return Vector3((u - 0.47) * (L - 6.0), H * 0.5 - 0.02 - v * H * 0.95, side * (W * 0.5 + 0.085)))
	for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:      # anchor winches and bollards
		var p := Vector3(c.x * (L * 0.5 - 4.2), dy, c.y * (W * 0.5 - 1.0))
		k.box(Vector3(1.0, 0.5, 0.9), p + Vector3(0, 0.25, 0), "paint_yellow", 0.03)
		k.cyl(0.36, 0.8, p + Vector3(0, 0.7, 0), "rust", Vector3(90, 0, 0), 12, 0.02)
		k.cyl(0.14, 0.4, p + Vector3(c.x * 1.2, 0.2, 0), "paint_dark", Vector3.ZERO, 10, 0.02)
	# crane on the aft quarter: slewing house, lattice boom reaching over the deck, the hook block on a slack wire
	var cb := Vector3(-8.0, dy, -2.6)
	k.cyl(0.9, 1.0, cb + Vector3(0, 0.5, 0), "paint_yellow", Vector3.ZERO, 16, 0.03)
	k.solid(Vector3(3.0, 1.9, 2.2), cb + Vector3(-0.4, 1.95, 0), "paint_yellow", 0.06)
	k.box(Vector3(0.05, 0.8, 1.2), cb + Vector3(1.12, 2.2, 0), "glass_dark", 0.0)
	k.box(Vector3(1.2, 1.0, 2.0), cb + Vector3(-2.1, 1.5, 0), "paint_dark", 0.03)
	var tip := cb + Vector3(13.0, 8.4, 1.4)
	k.truss(cb + Vector3(0.9, 1.8, 0), tip, 0.7, 9, "paint_yellow", 0.07)
	k.rope(tip, cb + Vector3(-1.4, 3.0, 0), 0.02, "steel_dark", 0.0)
	var hook := Vector3(5.6, dy + 1.7, -1.6)
	k.rope(tip + Vector3(0, -0.3, 0), hook + Vector3(0, 0.5, 0), 0.025, "steel_dark", 0.6)
	k.box(Vector3(0.5, 0.8, 0.3), hook + Vector3(0, 0.1, 0), "paint_yellow", 0.03)
	# the pump skid they were lifting, two bags rigged to it: one burst and flat on the deck, one still pulling at its straps
	var sk := Vector3(3.6, dy, 1.4)
	k.solid(Vector3(3.2, 0.2, 2.0), sk + Vector3(0, 0.1, 0), "paint_green", 0.02)
	k.cyl(0.55, 1.8, sk + Vector3(-0.3, 0.75, 0), "paint_green", Vector3(0, 0, 90), 14, 0.03)
	k.box(Vector3(0.8, 0.9, 0.9), sk + Vector3(1.1, 0.65, 0), "paint_grey", 0.03)
	for c: Vector2 in [Vector2(-1.5, -0.95), Vector2(-1.5, 0.95), Vector2(1.5, -0.95), Vector2(1.5, 0.95)]: k.beam(sk + Vector3(c.x, 0.2, c.y), sk + Vector3(0, 2.3, 0), 0.06, "paint_green")
	var bag := sk + Vector3(0.4, 6.2, 0.5)
	k.lathe(PackedVector2Array([Vector2(0.0, -1.6), Vector2(0.35, -1.45), Vector2(0.95, -0.7), Vector2(1.15, 0.2), Vector2(1.0, 0.9), Vector2(0.55, 1.25), Vector2(0.0, 1.32)]), bag, "rubber_orange", Vector3(6, 0, 4), 14, true)
	for a in 4: k.rope(bag + Vector3(cos(a * PI * 0.5 + 0.4) * 0.5, -1.45, sin(a * PI * 0.5 + 0.4) * 0.5), sk + Vector3(cos(a * PI * 0.5 + 0.4) * 0.9, 2.3, sin(a * PI * 0.5 + 0.4) * 0.9), 0.018, "paint_yellow", 0.0)
	k.cyl(1.0, 0.25, Vector3(-1.6, dy + 0.12, 2.4), "rubber_orange", Vector3(0, 0, 4), 12, 0.08, 0.7)
	k.cyl(0.7, 0.3, Vector3(-1.2, dy + 0.3, 2.2), "rubber_orange", Vector3(10, 0, -6), 10, 0.08, 0.3)
	# marker float on a line over the bow quarter: it shows from a long way off
	var foot := Vector3(L * 0.5 - 3.0, dy + 0.2, W * 0.5 - 0.6)
	var fl := foot + Vector3(0.6, 15.0, 0.4)
	k.rope(foot, fl + Vector3(0, -0.45, 0), 0.02, "paint_yellow", 0.0)
	k.sphere(0.45, fl, "rubber_orange", 14)
	k.ring(0.46, 0.04, fl, "rubber", Vector3.ZERO, 16, 4)
	k.beacon(fl + Vector3(0, 0.52, 0), Color(1.0, 0.62, 0.18), "flash", 3.4, {"energy": 1.6, "reach": 9.0, "halo": 2.8, "power": 14.0, "lens": 0.06})
	# deck lockers
	var lk := Vector3(-3.4, dy, -3.8)
	k.solid(Vector3(2.4, 1.6, 1.0), lk + Vector3(0, 0.8, 0), "paint_yellow", 0.03)
	k.box(Vector3(2.2, 1.4, 0.04), lk + Vector3(0, 0.8, 0.52), "paint_dark", 0.01)
	k.loot("rigging", "Rigging locker", "workshop", lk + Vector3(-0.4, 0.0, 1.1), 0.0, "locker")
	k.loot("stores", "Deck stores", "stores", Vector3(-1.0, dy, -1.4), 0.4, "crate")
	if str(e.bp) != "": k.drawings("Lift bag drawings", lk + Vector3(0.7, 0.0, 1.0), -0.3, "tube")
	if int(e.i) == 0: k.note("barge_sheet", "Work sheet", lk + Vector3(0.9, 1.62, 0.1), 0.0, "papers")
	k.crate("heavy0", Vector3(8.6, dy, -2.2), 0.3)
	k.crate("heavy1", Vector3(9.0, dy, 2.6), -0.2)
	k.xf = Transform3D.IDENTITY
	strew(k, 3, 15.0, 19.0, 1.0, 0.55, r)

# ---- the schooner ----------------------------------------------------------------------------------------------------------
## A two-masted schooner lost in the 1870s. The upper works are gone. What is left is the keel, one side of frames standing
## like ribs, planking half under the sand, a mound of ballast stones, the masts fallen across, the anchor and the windlass.
static func schooner(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var L := 24.0; var B := 3.3
	var wood := Kit.tint("insulation", WOOD); var dark := Kit.tint("insulation", WOOD_DARK); var green := Kit.tint("paint_white", VERDIGRIS)
	k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(9.0), 0, deg_to_rad(2.5))), Vector3(0, -0.2, 0))
	k.solid(Vector3(L, 0.5, 0.45), Vector3(0, 0.05, 0), dark, 0.05)                                       # keel and keelson
	k.cyl(0.25, 3.0, Vector3(L * 0.5 + 0.9, 1.1, 0), dark, Vector3(0, 0, -58), 8, 0.04)                      # stem
	k.box(Vector3(0.5, 2.6, 0.4), Vector3(-L * 0.5 + 0.1, 1.1, 0), dark, 0.04, Vector3(0, 0, 10))          # sternpost
	var fr := RandomNumberGenerator.new(); fr.seed = hash(r.seed)                                          # dice of its own for the timbers that were added later
	var wide := func(x: float) -> float: return B * (1.0 - pow(absf((x + L * 0.5) / L - 0.48) * 2.0, 2.2) * 0.75)
	for i in 15:
		var u := (i + 0.5) / 15.0; var x := -L * 0.5 + u * L
		var b := B * (1.0 - pow(absf(u - 0.48) * 2.0, 2.2) * 0.75)
		var h := 1.9 + 1.7 * sin(u * PI) * r.randf_range(0.6, 1.0)
		k.tube(PackedVector3Array([Vector3(x, 0.15, 0.0), Vector3(x, 0.25, b * 0.6), Vector3(x, 0.8, b * 0.98), Vector3(x + r.randf_range(-0.1, 0.1), h, b * 1.02 + r.randf_range(-0.1, 0.25))]), 0.155, wood, 7, 0.5)
		if i % 3 != 1:                                                                                    # the low side has stood up longer than it had a right to
			var lh := fr.randf_range(0.9, 2.3); k.tube(PackedVector3Array([Vector3(x, 0.15, 0.0), Vector3(x, 0.25, -b * 0.6), Vector3(x, 0.8, -b * 0.95), Vector3(x + fr.randf_range(-0.12, 0.12), lh, -b * 1.02)]), 0.145, wood, 7, 0.4)
		if i < 14 and i % 2 == 0: k.tube(PackedVector3Array([Vector3(x + 0.8, 0.2, 0.0), Vector3(x + 0.8, 0.3, b * 0.6), Vector3(x + 0.8, 0.85, b * 0.97), Vector3(x + 0.8, h * fr.randf_range(0.5, 0.85), b)]), 0.13, dark, 6, 0.4)
	for j in range(3, 7):                                                                                # planking still on the standing side, holed
		for s in 5:
			if fr.randf() < 0.14 + 0.13 * (j - 3): continue
			var x0 := -L * 0.5 + 2.2 + s * 4.0; var len_ := fr.randf_range(3.2, 4.1); var mid := x0 + len_ * 0.5; var y := 0.3 + j * 0.33
			if y > 1.75 + 1.1 * sin(clampf((mid + L * 0.5) / L, 0.0, 1.0) * PI): continue
			k.box(Vector3(len_, 0.29, 0.075), Vector3(mid, y, wide.call(mid) * 1.01 + 0.12), Kit.tint("insulation", WOOD * fr.randf_range(0.75, 1.15)), 0.01, Vector3(fr.randf_range(-3, 3), -rad_to_deg(atan2(wide.call(x0 + len_) - wide.call(x0), len_)), fr.randf_range(-2.5, 2.5)))
	for x: float in [-6.0, -3.4, 3.6, 6.2]:                                                                 # deck beams across her, one down at an end
		var w2: float = wide.call(x); k.box(Vector3(0.24, 0.24, w2 * 2.0), Vector3(x, 1.75 if x != 3.6 else 1.35, 0), dark, 0.03, Vector3(0.0 if x != 3.6 else 13.0, 0, 3))
		k.patch(Vector2(0.24, w2 * 1.7), Vector3(x, 1.88 if x != 3.6 else 1.48, 0), Vector3(0.0 if x != 3.6 else 13.0, 0, 3))
	k.cyl(0.27, 6.4, Vector3(1.0, 3.1, 0.15), wood, Vector3(-7, 0, 11), 10, 0.05, 0.2)                          # the foremast, still stepped, broken off short
	for i in 4: k.cyl(0.05, 0.75, Vector3(0.42 + (i - 1.5) * 0.09, 6.42, -0.24 + ((i * 3) % 4 - 1.5) * 0.08), wood, Vector3(-7 + i * 5, 0, 11 - i * 4), 5, 0.0, 0.008)
	k.ring(0.29, 0.035, Vector3(0.95, 3.4, 0.12), "rust", Vector3(-7, 0, 11), 14, 5); k.block(Vector3(0.5, 6.0, 0.5), Vector3(1.0, 3.0, 0.15), Vector3(-7, 0, 11))
	for s: float in [-1.0, 1.0]: k.rope(Vector3(0.52, 5.6, -0.16), Vector3(-1.2, 1.6, s * 2.9), 0.022, "rubber", 0.5)
	for i in 15:
		var u := (i + 0.5) / 15.0; var x := -L * 0.5 + u * L; var b := B * (1.0 - pow(absf(u - 0.48) * 2.0, 2.2) * 0.75); var h := 1.9
		k.block(Vector3(0.24, h, 0.24), Vector3(x, h * 0.5, b * 0.9))
	for j in 3:                                                                                          # strakes of planking, low on the frames
		var y := 0.3 + j * 0.32
		for side: float in [-1.0, 1.0]:
			for s in 4:
				if side < 0.0 and j > 0: continue
				var x0 := -L * 0.5 + 1.5 + s * 5.4; var w := r.randf_range(3.5, 5.2)
				var b := B * (0.82 + 0.1 * j)
				k.solid(Vector3(w, 0.3, 0.07), Vector3(x0 + w * 0.5, y, b * side), green if j == 0 and s % 2 == 0 else wood, 0.01, Vector3(0, 0, r.randf_range(-3, 3)), false)
	for i in 34:                                                                                         # ballast stones in a long mound
		var p := Vector3(r.randf_range(-7.0, 6.0), r.randf_range(0.1, 0.6), r.randf_range(-1.2, 1.4))
		k.cyl(r.randf_range(0.18, 0.4), r.randf_range(0.16, 0.34), p, Kit.tint("concrete", Color(0.42, 0.40, 0.36)), Vector3(r.randf_range(-20, 20), r.randf() * 90, r.randf_range(-20, 20)), 6, 0.0, r.randf_range(0.12, 0.3))
	k.patch(Vector2(12.0, 2.6), Vector3(-0.5, 0.55, 0.1))
	k.patch(Vector2(12.0, 2.0), Vector3(-0.5, 0.75, 1.6))
	k.xf = Transform3D.IDENTITY
	# masts fallen across the wreck, bowsprit still pointing, anchor and windlass at the bow
	for m: Array in [[Vector3(2.5, 0.0, -1.0), 15.0, 32.0], [Vector3(-5.0, 0.0, 2.0), 13.0, -27.0]]:
		var c: Vector3 = m[0]; c.y = k.gy(c.x, c.z) + 0.15
		k.cyl(0.24, m[1], c, wood, Vector3(0, m[2], 88), 8, 0.03)
		k.patch(Vector2(m[1] * 0.85, 0.3), c + Vector3(0, 0.24, 0), Vector3(0, m[2], 0))
	k.cyl(0.18, 6.0, Vector3(L * 0.5 + 2.6, 1.6, 0), wood, Vector3(0, 0, -76), 8, 0.03)
	var an := k.on_ground(L * 0.5 + 3.5, 3.2, 0.1)
	k.cyl(0.09, 2.4, an + Vector3(0, 0.15, 0), "rust", Vector3(0, 30, 84), 8, 0.02)
	k.tube(PackedVector3Array([an + Vector3(1.0, 0.1, 0.6), an + Vector3(1.2, 0.2, 0.0), an + Vector3(1.0, 0.1, -0.6)]), 0.07, "rust", 6, 0.3)
	k.cyl(0.07, 2.2, an + Vector3(-1.0, 0.4, -0.7), dark, Vector3(90, 30, 0), 6, 0.02)
	k.chain(an + Vector3(-1.1, 0.1, -0.6), Vector3(L * 0.5 - 0.5, 0.6, 0.6), 0.14, "rust", 0.4)
	var wl := Vector3(L * 0.5 - 2.2, 0.95, 0.0)
	k.cyl(0.32, 2.2, wl, dark, Vector3(90, 0, 0), 10, 0.03)
	for s: float in [-1.0, 1.0]: k.box(Vector3(0.3, 0.9, 0.2), wl + Vector3(0, -0.25, 1.2 * s), dark, 0.03)
	# a chest in the stern, the bell by the windlass
	k.loot("chest", "Sea chest", "old", Vector3(-L * 0.5 + 2.6, 0.2, 0.6), 0.2, "chest")
	k.cyl(0.18, 0.32, Vector3(L * 0.5 - 3.6, 0.15, -1.2), "brass", Vector3(0, 0, 100), 10, 0.02, 0.11)
	if int(e.i) == 0: k.note("schooner_bell", "Ship's bell", Vector3(L * 0.5 - 3.6, 0.12, -1.6), 0.4, "plate")
	strew(k, 3, 6.0, 13.0, 1.0, 0.45, r, 3)

# ---- lifeboats -------------------------------------------------------------------------------------------------------------
## Variant 0: a totally enclosed orange lifeboat, hatches shut but one. Variant 1: an open steel lifeboat, thwarts and oars,
## half full of silt.
static func lifeboat(k: Kit, e: Dictionary) -> void:
	var L := 7.4; var B := 1.35; var D := 0.85
	var closed := int(e.variant) == 0
	k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-9.0 if closed else 6.0), 0.0, deg_to_rad(3.0))), Vector3(0, D - 0.3, 0))
	var shell := "paint_orange" if closed else "paint_white"
	var deck: Callable = hull(k, L, B, D, 0.55, 0.85, ["paint_red" if not closed else "paint_orange", shell, shell, "paint_dark" if closed else Kit.tint("concrete", Color(0.46, 0.43, 0.36))], 0.5, 10, 1.4, 0.6)
	var boat := str(e.name).get_slice(", ", 1).get_slice(" ", 1).to_upper() if str(e.name).contains(",") else "LIFEBOAT"
	k.label(boat, Vector3(L * 0.2, 0.25, B + 0.04), Vector3.ZERO, 0.24, Color(0.1, 0.1, 0.1) if not closed else Color(0.95, 0.94, 0.9))
	k.label(boat, Vector3(L * 0.2, 0.25, -B - 0.04), Vector3(0, 180, 0), 0.24, Color(0.1, 0.1, 0.1) if not closed else Color(0.95, 0.94, 0.9))
	for side: float in [-1.0, 1.0]: k.box(Vector3(L * 0.8, 0.09, 0.09), Vector3(0, 0.45, (B + 0.03) * side), "rubber", 0.02)
	var dy: float = deck.call(0.5)
	if closed:
		k.solid(Vector3(L * 0.78, 1.05, B * 1.8), Vector3(-0.2, dy + 0.5, 0), "paint_orange", 0.42)
		k.box(Vector3(L * 0.5, 0.06, 0.7), Vector3(-0.4, dy + 1.04, 0), "paint_white", 0.03)
		k.cyl(0.42, 0.55, Vector3(0.9, dy + 1.25, 0), "paint_orange", Vector3.ZERO, 12, 0.08)
		for a in 6: k.box(Vector3(0.18, 0.2, 0.02), Vector3(0.9 + cos(a * TAU / 6.0) * 0.43, dy + 1.3, sin(a * TAU / 6.0) * 0.43), "glass_dark", 0.0, Vector3(0, -rad_to_deg(a * TAU / 6.0) + 90, 0))
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(0.9, 0.6, 0.04), Vector3(-1.4, dy + 0.55, s * (B * 0.9 + 0.01)), "paint_dark", 0.02)
			for x: float in [-2.6, -0.2, 1.6]: k.cyl(0.08, 0.03, Vector3(x, dy + 0.7, s * (B * 0.9 + 0.01)), "glass_dark", Vector3(90, 0, 0), 8, 0.0)
		k.box(Vector3(0.9, 0.04, 0.6), Vector3(-1.4, dy + 0.85, B * 0.9 + 0.45), "paint_orange", 0.02, Vector3(70, 0, 0))   # the one hatch that is open
		for x: float in [-2.9, 2.7]: k.ring(0.14, 0.035, Vector3(x, dy + 1.15, 0), "steel", Vector3(90, 0, 0), 10, 5)
		k.loot("locker", "Survival locker", "survival", Vector3(-1.4, dy - 0.1, B * 0.4), PI * 0.5, "case")
	else:
		for x: float in [-2.2, -0.6, 1.0, 2.2]: k.solid(Vector3(0.24, 0.05, B * 1.9), Vector3(x, dy + 0.3, 0), Kit.tint("insulation", WOOD), 0.01)
		k.solid(Vector3(L * 0.7, 0.04, B * 1.4), Vector3(-0.2, dy + 0.05, 0), Kit.tint("concrete", Color(0.46, 0.43, 0.36)), 0.0)
		for i in 3: k.cyl(0.035, 3.0, Vector3(-0.4 + i * 0.3, dy + 0.4, 0.5 - i * 0.4), Kit.tint("insulation", WOOD), Vector3(0, 12 - i * 9, 88), 6, 0.01)
		k.cyl(0.06, 3.4, Vector3(0.2, dy + 0.38, -0.6), Kit.tint("insulation", WOOD), Vector3(0, -6, 90), 8, 0.01)
		k.ring(0.32, 0.07, Vector3(-2.8, dy + 0.4, 0.4), "rubber_orange", Vector3(12, 0, 0), 14, 6)
		k.loot("locker", "Buoyancy tank locker", "survival", Vector3(2.4, dy + 0.06, 0.0), PI * 0.5, "case")
	if int(e.i) == 0: k.note("lifeboat_log", "Lifeboat log", Vector3(1.2, dy + (0.1 if closed else 0.36), -0.4), 0.3, "papers")
	k.xf = Transform3D.IDENTITY
