extends RefCounted
## Smaller wrecks: a survey aircraft, cars, lost containers, mooring blocks with their buoys, debris fields.
## Worker thread: everything goes into the kit (kit.gd). y = 0 is the sand at the middle of the find.
const Kit := preload("res://world/pois/kit.gd")
const Ships := preload("res://world/pois/ships.gd")
const CAR_PAINT := [Color(0.46, 0.58, 0.62), Color(0.78, 0.74, 0.60), Color(0.48, 0.14, 0.11), Color(0.34, 0.42, 0.30)]
const BOX_PAINT := [Color(0.93, 0.36, 0.09), Color(0.20, 0.32, 0.50), Color(0.30, 0.42, 0.30), Color(0.55, 0.20, 0.13), Color(0.80, 0.78, 0.72)]

# ---- survey aircraft -------------------------------------------------------------------------------------------------------
## A twin-engined high-wing survey aircraft (an Islander) with the magnetometer boom out of its tail. Variant 0 broke its back
## on landing on the water: tail torn off and lying beside it. Variant 1 sits whole, sunk to the axles, the door open.
static func aircraft(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var whole := int(e.variant) == 1
	var reg := str(e.name).get_slice(" ", str(e.name).get_slice_count(" ") - 1)
	var body := Transform3D(Basis.from_euler(Vector3(deg_to_rad(r.randf_range(-6, 6)), 0, deg_to_rad(-7.0 if not whole else -2.0))), Vector3(0, 0.95 if whole else 0.7, 0))
	k.xf = body
	var white := "paint_white"; var stripe := "paint_red" if int(e.i) % 2 == 0 else Kit.tint("paint_white", Color(0.16, 0.25, 0.45))
	# fuselage: square section, nose and tail cone tapered
	k.solid(Vector3(5.6, 1.45, 1.3), Vector3(0.6, 0.72, 0), white, 0.18)
	k.box(Vector3(1.5, 1.1, 1.1), Vector3(4.05, 0.62, 0), white, 0.3, Vector3(0, 0, -8))
	k.cyl(0.55, 0.6, Vector3(4.95, 0.55, 0), "paint_dark", Vector3(0, 0, 90), 12, 0.2, 0.25)
	k.box(Vector3(0.6, 0.5, 1.12), Vector3(3.55, 1.25, 0), "glass_dark", 0.06, Vector3(0, 0, 32))             # windscreen
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(5.2, 0.12, 0.02), Vector3(0.6, 0.55, s * 0.66), stripe, 0.0)
		for i in 4: k.box(Vector3(0.62, 0.4, 0.02), Vector3(2.6 - i * 1.0, 1.0, s * 0.66), "glass_dark", 0.0)
		k.label(reg, Vector3(-1.5, 0.35, s * 0.67), Vector3(0, 0 if s > 0.0 else 180, 0), 0.34, Color(0.12, 0.12, 0.13))
	if whole: k.box(Vector3(0.95, 1.1, 0.05), Vector3(-0.9, 0.8, 1.05), white, 0.02, Vector3(0, 48, 0))        # door swung open
	k.box(Vector3(0.9, 1.05, 0.04), Vector3(-0.9, 0.7, 0.67), "black", 0.0)
	# high wing on top, the two engines under it, props bent back where they hit
	k.solid(Vector3(1.75, 0.24, 14.6), Vector3(1.4, 1.58, 0), white, 0.06)
	k.label(reg, Vector3(1.4, 1.71, 3.6), Vector3(-90, 90, 0), 0.7, Color(0.12, 0.12, 0.13))
	for s: float in [-1.0, 1.0]:
		var n := Vector3(2.0, 1.25, 2.45 * s)
		k.capsule(0.36, 2.6, n, white, Vector3(0, 0, 90), 12)
		k.cyl(0.14, 0.24, n + Vector3(1.4, 0, 0), "paint_dark", Vector3(0, 0, 90), 10, 0.03)
		for b in 2:
			if s > 0.0 and str(e.get("salvage", "")) == "part_rotor_aircraft": break         # a whole one is mounted there (salvage_part.gd)
			var bend := 25.0 + r.randf_range(0, 35) if s < 0.0 or not whole else 0.0
			k.box(Vector3(0.05, 0.95, 0.16), n + Vector3(1.5, (0.48 if b == 0 else -0.48), 0), "paint_dark", 0.01, Vector3(0, 0, (bend if b == 0 else -bend * 0.6)))
		k.cyl(0.05, 1.0, Vector3(1.4, 0.4, 1.2 * s), "steel_dark", Vector3(28 * s, 0, 0), 8, 0.01)              # main gear
		k.cyl(0.26, 0.16, Vector3(1.4, -0.05, 1.42 * s), "rubber", Vector3(90, 0, 0), 12, 0.04)
		k.beam(Vector3(1.0, 1.5, 0.6 * s), Vector3(0.7, 0.4, 0.66 * s), 0.05, "steel_dark")                     # strut
	k.cyl(0.04, 0.6, Vector3(4.2, 0.0, 0), "steel_dark", Vector3.ZERO, 8, 0.01)
	k.cyl(0.18, 0.12, Vector3(4.2, -0.28, 0), "rubber", Vector3(90, 0, 0), 10, 0.03)
	# the tail: on the aircraft or torn off beside it
	var tail := Transform3D(Basis.IDENTITY, Vector3(-3.3, 0.8, 0))
	if not whole: tail = Transform3D(Basis.from_euler(Vector3(deg_to_rad(70), deg_to_rad(35), 0)), Vector3(-5.6, 0.2, 3.4))
	var o := k.xf; k.xf = o * tail
	k.box(Vector3(3.2, 1.1, 1.05), Vector3(-1.0, 0.0, 0), white, 0.2, Vector3(0, 0, 5))
	k.box(Vector3(1.6, 1.9, 0.14), Vector3(-2.0, 1.3, 0), white, 0.05, Vector3(0, 0, -18))
	k.box(Vector3(1.3, 0.1, 4.4), Vector3(-2.2, 0.45, 0), white, 0.03)
	k.box(Vector3(0.5, 1.8, 0.16), Vector3(-2.6, 1.35, 0), stripe, 0.04, Vector3(0, 0, -18))
	k.cyl(0.05, 2.8, Vector3(-3.8, 0.35, 0), "paint_yellow", Vector3(0, 0, 90), 8, 0.01)                      # magnetometer boom
	k.capsule(0.11, 0.6, Vector3(-5.3, 0.35, 0), "paint_yellow", Vector3(0, 0, 90), 10)
	k.block(Vector3(3.6, 1.2, 1.2), Vector3(-1.2, 0.1, 0))
	k.patch(Vector2(3.0, 0.8), Vector3(-1.1, 0.56, 0))
	k.xf = o
	k.loot("rack", "Instrument rack", "tech", Vector3(-0.6, 0.06, 0.1), PI * 0.5, "case")
	k.loot("aidkit", "First aid kit", "medical", Vector3(1.9, 0.06, -0.3), 0.0, "bag")
	if int(e.i) == 0: k.note("aircraft_log", "Kneeboard", Vector3(2.9, 0.45, 0.3), 0.5, "clipboard")
	k.xf = Transform3D.IDENTITY
	Ships.strew(k, 2, 7.0, 9.0, 1.0, 0.8, r, 3)

# ---- car --------------------------------------------------------------------------------------------------------------------
## A 1960s saloon lost overboard from a ferry. Variant 0 on its wheels with the boot sprung, 1 on its roof, 2 on its side.
static func car(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var v := int(e.variant)
	var paint := Kit.tint("paint_white", CAR_PAINT[int(e.seed) % CAR_PAINT.size()])
	var rot := Vector3(0, 0, 0); var lift := 0.28
	if v == 1: rot = Vector3(180, 0, 6); lift = 1.38
	elif v == 2: rot = Vector3(84, 0, 0); lift = 0.86
	k.xf = Transform3D(Basis.from_euler(rot * PI / 180.0), Vector3(0, lift - 0.15, 0))
	k.solid(Vector3(4.3, 0.62, 1.66), Vector3(0, 0.36, 0), paint, 0.12)                                     # body
	k.box(Vector3(2.2, 0.08, 1.4), Vector3(-0.25, 1.22, 0), paint, 0.05)                                     # roof
	k.block(Vector3(2.2, 0.55, 1.45), Vector3(-0.25, 0.95, 0))
	for s: float in [-1.0, 1.0]:
		for x: float in [0.82, -1.32]: k.box(Vector3(0.08, 0.56, 0.08), Vector3(x, 0.95, s * 0.68), paint, 0.02, Vector3(0, 0, 24 if x > 0.0 else -18))
		k.box(Vector3(1.9, 0.44, 0.02), Vector3(-0.25, 0.94, s * 0.7), "glass_dark", 0.0)
		k.box(Vector3(4.34, 0.07, 0.04), Vector3(0, 0.38, s * 0.84), "steel", 0.01)                         # chrome strip
		for x: float in [1.35, -1.35]:
			k.cyl(0.33, 0.2, Vector3(x, 0.08, s * 0.74), "rubber", Vector3(90, 0, 0), 14, 0.06)
			k.cyl(0.17, 0.22, Vector3(x, 0.08, s * 0.75), "steel", Vector3(90, 0, 0), 10, 0.02)
		k.cyl(0.11, 0.06, Vector3(2.16, 0.5, s * 0.56), "steel", Vector3(0, 0, 90), 10, 0.01)                  # headlamp rims
		k.cyl(0.09, 0.07, Vector3(2.17, 0.5, s * 0.56), "glass", Vector3(0, 0, 90), 10, 0.0)
	k.box(Vector3(0.04, 0.5, 1.3), Vector3(0.96, 0.95, 0), "glass_dark", 0.0, Vector3(0, 0, 34))              # windscreen
	k.box(Vector3(0.04, 0.45, 1.3), Vector3(-1.42, 0.95, 0), "glass_dark", 0.0, Vector3(0, 0, -30))
	for x: float in [2.2, -2.2]: k.box(Vector3(0.1, 0.12, 1.72), Vector3(x, 0.2, 0), "steel", 0.03)           # bumpers
	k.box(Vector3(0.04, 0.22, 0.7), Vector3(2.17, 0.4, 0), "steel", 0.01)                                     # grille
	k.label("KSV %d" % (300 + int(e.seed) % 600), Vector3(2.26, 0.2, 0), Vector3(0, 90, 0), 0.1, Color(0.1, 0.1, 0.1))
	k.box(Vector3(4.0, 0.14, 1.5), Vector3(0, 0.12, 0), "rust", 0.02)                                         # sills rusting through
	if v == 0:
		k.box(Vector3(0.9, 0.05, 1.5), Vector3(-1.95, 1.05, 0), paint, 0.02, Vector3(0, 0, -62))            # boot lid up
		k.loot("boot", "Suitcase in the boot", "car", Vector3(-1.75, 0.6, 0.1), PI * 0.5, "suitcase")
	else: k.loot("boot", "Suitcase, thrown clear", "car", Vector3(-1.2, 0.0, 2.2) if v == 1 else Vector3(-0.8, -0.86, -1.2), r.randf() * TAU, "suitcase")
	k.xf = Transform3D.IDENTITY
	if int(e.i) == 0: k.note("car_receipt", "Ferry ticket", k.on_ground(1.2, -1.6, -0.02), 0.6, "tag")
	if v != 0: k.loot("glovebox", "Glovebox", "medical", k.on_ground(0.6, 1.6), 0.4, "bag")

# ---- containers -------------------------------------------------------------------------------------------------------------
## A twenty-foot box, corrugated, corner castings, doors at one end (`open` swings one).
static func box20(k: Kit, xf: Transform3D, paint: Variant, text: String, open := false, crushed := 0.0) -> void:
	var o := k.xf; k.xf = o * xf
	var L := 6.06; var W := 2.44; var H := 2.59; var t := 0.06
	k.solid(Vector3(L, t, W), Vector3(0, t * 0.5, 0), "rust", 0.01, Vector3.ZERO, false)
	k.solid(Vector3(L, t, W), Vector3(0, H - t * 0.5 - crushed, 0), paint, 0.01, Vector3(0, 0, crushed * 6.0))
	for s: float in [-1.0, 1.0]:
		k.solid(Vector3(L, H, t), Vector3(0, H * 0.5, s * (W * 0.5 - t * 0.5)), paint, 0.01, Vector3.ZERO, false)
		for i in 12:
			var x := -L * 0.5 + 0.3 + i * (L - 0.6) / 11.0
			k.box(Vector3(0.12, H - 0.26, 0.05), Vector3(x, H * 0.5, s * (W * 0.5 + 0.015)), paint if i % 5 != 2 else "rust", 0.0)
		k.label(text, Vector3(0.3, H * 0.7, s * (W * 0.5 + 0.05)), Vector3(0, 0 if s > 0.0 else 180, 0), 0.36)
	k.solid(Vector3(t, H, W), Vector3(L * 0.5 - t * 0.5, H * 0.5, 0), paint, 0.01, Vector3.ZERO, false)
	for c: Vector3 in [Vector3(-1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(1, 0, 1)]:
		k.box(Vector3(0.15, H, 0.15), Vector3(c.x * (L * 0.5 - 0.07), H * 0.5, c.z * (W * 0.5 - 0.07)), "paint_dark", 0.01)
	k.box(Vector3(0.05, H - 0.2, W * 0.5 - 0.05), Vector3(-L * 0.5 - 0.02, H * 0.5, W * 0.25), paint, 0.01)
	if open: k.box(Vector3(0.05, H - 0.2, W * 0.5 - 0.05), Vector3(-L * 0.5 - 0.6, H * 0.5 - 0.1, -W * 0.5 - 0.5), paint, 0.01, Vector3(0, -70, 6))
	else: k.box(Vector3(0.05, H - 0.2, W * 0.5 - 0.05), Vector3(-L * 0.5 - 0.02, H * 0.5, -W * 0.25), paint, 0.01)
	for z: float in [W * 0.12, W * 0.38]: k.cyl(0.024, H * 0.9, Vector3(-L * 0.5 - 0.08, H * 0.5, z), "steel", Vector3.ZERO, 6, 0.004)
	k.xf = o

## Two to four boxes off a deck cargo: one stacked askew on another, one on its side, one burst open with its cargo out.
static func containers(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var deep := float(e.depth) > 140.0
	var text := "HALDANE MINING" if int(e.i) in [1, 3] else "NORTHLINE"
	var pick := func() -> String: return Kit.tint("paint_white", BOX_PAINT[r.randi() % BOX_PAINT.size()])
	var g0 := k.gy(0, 0)
	box20(k, Transform3D(Basis.from_euler(Vector3(deg_to_rad(-3), 0.2, deg_to_rad(2))), Vector3(0, g0 - 0.25, 0)), pick.call(), text, true)
	if int(e.variant) == 0 or deep:
		box20(k, Transform3D(Basis.from_euler(Vector3(deg_to_rad(8), 0.55, deg_to_rad(-11))), Vector3(0.6, g0 + 2.45, 0.4)), pick.call(), text, false, 0.15)
	var g1 := k.gy(1.0, -5.2)
	box20(k, Transform3D(Basis.from_euler(Vector3(deg_to_rad(88), -0.35, 0)), Vector3(1.0, g1 + 1.1, -5.2)), pick.call(), text)
	if int(e.variant) == 1:
		var g2 := k.gy(-1.0, 5.4)
		box20(k, Transform3D(Basis(Vector3.UP, 1.4), Vector3(-1.0, g2 - 0.3, 5.4)), pick.call(), text, false, 0.3)
	# what came out of the open one: drums, crates, a pallet of pipe
	for i in 6:
		var a := r.randf_range(2.4, 4.0); var d := r.randf_range(4.5, 8.5)
		var p := k.on_ground(-cos(a) * d - 2.0, sin(a) * d * 0.6, -0.28)
		if i % 2 == 0: k.cyl(0.29, 0.88, p, "paint_dark" if i % 4 else "paint_yellow", Vector3(88, r.randf() * 180, 0), 12, 0.03)
		else: k.solid(Vector3(0.9, 0.7, 0.9), p + Vector3(0, 0.6, 0), Kit.tint("insulation", Color(0.52, 0.42, 0.30)), 0.02, Vector3(0, r.randf() * 90, r.randf_range(-8, 8)))
	var pal := k.on_ground(-5.6, -1.4, 0.0)
	for i in 6: k.cyl(0.08, 2.6, pal + Vector3(0, 0.12 + (i / 3) * 0.16, -0.24 + (i % 3) * 0.17), "steel_dark", Vector3(0, 0, 90), 8, 0.01)
	k.loot("box", "Crate, ship's stores", "stores", Vector3(-1.6, g0 - 0.19, 0.3), 0.4, "crate")
	k.loot("spill", "Crate, burst", "deep" if deep else "stores", pal + Vector3(1.0, 0.0, 1.6), r.randf() * TAU, "crate")
	if int(e.i) == 1: k.note("containers_manifest", "Manifest in a sleeve", pal + Vector3(0.3, 0.42, -0.2), 0.3)
	if int(e.i) == 6: k.note("containers_kestrel", "Slip in a sleeve", pal + Vector3(0.3, 0.42, -0.2), 0.3)
	if int(e.i) == 3: k.note("containers_deep", "Stencilled label", pal + Vector3(-0.4, 0.42, 0.4), 0.3, "tag")
	k.crate("heavy0", k.on_ground(4.6, 3.4), 0.5)

# ---- mooring blocks ----------------------------------------------------------------------------------------------------------
## A concrete sinker with its chain. Variant 0: the big steel buoy dragged down and lying on its side, tangled. Variant 1: a
## subsurface float still standing on its line twelve metres up, which shows from far away in clear water.
static func mooring(k: Kit, e: Dictionary) -> void:
	var r := k.rng
	var g := k.gy(0, 0)
	var rot := Vector3(r.randf_range(-4, 4), r.randf() * 90, r.randf_range(-4, 4))
	k.solid(Vector3(1.7, 0.9, 1.7), Vector3(0, g + 0.3, 0), "concrete", 0.08, rot)
	k.ring(0.2, 0.05, Vector3(0, g + 0.82, 0), "rust", Vector3(90, 0, 0), 12, 6)
	var face := Basis.from_euler(rot * (PI / 180.0))                  # the number is cast into the face, so it turns with the block
	k.label("M-%s" % str(e.name).get_slice("-", 1), Vector3(0, g + 0.3, 0) + face * Vector3(0, 0.12, 0.852), rot, 0.22, Color(0.85, 0.84, 0.78))
	if int(e.variant) == 0:
		var bp := k.on_ground(3.4, 1.6, -0.7)
		k.sphere(0.95, bp, "paint_red", 16)
		k.ring(0.97, 0.05, bp, "paint_white", Vector3(0, 0, 70), 20, 6)
		k.lathe(PackedVector2Array([Vector2(0.96, -0.2), Vector2(0.96, 0.2)]), bp, "paint_white", Vector3(0, 0, 70), 16)
		k.box(Vector3(0.1, 1.2, 0.1), bp + Vector3(-1.2, 0.5, 0), "rust", 0.02, Vector3(0, 0, 70))
		k.box(Vector3(0.5, 0.5, 0.06), bp + Vector3(-1.8, 0.7, 0), "rust", 0.01, Vector3(0, 0, 70))
		k.block(Vector3(1.8, 1.8, 1.8), bp)
		k.patch(Vector2(1.2, 1.2), bp + Vector3(0, 0.9, 0))
		k.chain(Vector3(0, g + 0.8, 0), bp + Vector3(-0.4, -0.6, 0.3), 0.16, "rust", -0.3)
		k.chain(bp + Vector3(0.6, -0.6, -0.4), k.on_ground(6.0, -1.5, -0.05), 0.16, "rust", 0.0)
		k.loot("lamp", "Buoy lamp box", "tech", bp + Vector3(0.5, -0.8, 1.0), 0.6, "case")
	else:
		var top := Vector3(0.2, g + 12.5, 0.3)
		k.rope(Vector3(0, g + 0.85, 0), top + Vector3(0, -0.5, 0), 0.03, "paint_yellow", 0.0)
		k.sphere(0.5, top, "rubber_orange", 14)
		k.ring(0.5, 0.04, top, "rubber", Vector3.ZERO, 16, 4)
		for i in 3: k.sphere(0.16, Vector3(0.0, g + 3.0 + i * 3.0, 0.08 * i), "rubber_orange", 8)
		k.beacon(top + Vector3(0, 0.56, 0), Color(1.0, 0.62, 0.18), "pulse", 4.0, {"energy": 0.9, "reach": 7.0, "halo": 2.4, "power": 10.0, "lens": 0.05})
		k.chain(Vector3(0.3, g + 0.75, 0.3), k.on_ground(4.5, 2.0, -0.05), 0.14, "rust", 0.0)
		k.loot("bag", "Rigging bag", "salvage", k.on_ground(1.4, -1.3), r.randf() * TAU, "bag")
	k.scrap("chain", k.on_ground(-2.4, 1.6, 0.05), r.randf() * TAU, 5, 1)
	if int(e.i) == 0: k.note("mooring_plate", "Plate on the sinker", Vector3(0.86, g + 0.5, 0.0), PI * 0.5, "plate")

# ---- debris fields ------------------------------------------------------------------------------------------------------------
## Variant 0: a ship's top hamper (plates, a cowl vent, drums, a lifebuoy). 1: an aircraft that came apart (wing, engine, seats).
## 2: Haldane industrial (pipe spools, a tram tube section, a cable drum, a lamp standard). Deep fields are always industrial.
static func debris(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var v := int(e.variant)
	if float(e.depth) > 300.0: v = 2
	for i in 7:
		var a := r.randf() * TAU; var d := r.randf_range(1.0, 9.0)
		var p := k.on_ground(cos(a) * d, sin(a) * d, 0.08)
		k.solid(Vector3(r.randf_range(1.0, 2.6), 0.05, r.randf_range(0.6, 1.6)), p + Vector3(0, 0.15, 0), "rust" if i % 3 else "paint_dark", 0.01, Vector3(r.randf_range(-20, 20), r.randf() * 180, r.randf_range(-20, 20)))
	match v:
		0:
			var c := k.on_ground(1.5, -2.0, 0.2)
			k.tube(PackedVector3Array([c, c + Vector3(0, 1.2, 0), c + Vector3(0.6, 1.8, 0)]), 0.22, "paint_white", 12, 0.5)
			k.cyl(0.42, 0.5, c + Vector3(0.9, 1.9, 0), "paint_white", Vector3(0, 0, 72), 14, 0.03, 0.24)
			for i in 4:
				var p := k.on_ground(r.randf_range(-5, 5), r.randf_range(-5, 5), 0.0)
				if i % 2 == 0: k.cyl(0.29, 0.88, p + Vector3(0, 0.44, 0), "paint_dark", Vector3.ZERO, 12, 0.03)
				else: k.cyl(0.29, 0.88, p + Vector3(0, 0.26, 0), "rust", Vector3(88, r.randf() * 180, 0), 12, 0.03)
			k.ring(0.36, 0.08, k.on_ground(-3.0, 2.4, -0.06), "rubber_orange", Vector3(4, 0, 0), 14, 6)
			k.solid(Vector3(2.4, 0.3, 1.6), k.on_ground(-1.0, -4.2, -0.1), "paint_dark", 0.04, Vector3(6, 30, 0))
			k.chain(k.on_ground(2.0, 3.0, -0.05), k.on_ground(-2.0, 5.5, -0.05), 0.12, "rust")
		1:
			var w := k.on_ground(0.0, -1.0, -0.1)
			k.solid(Vector3(4.6, 0.2, 1.6), w + Vector3(0, 0.25, 0), "paint_white", 0.05, Vector3(4, 25, -6))
			k.box(Vector3(4.4, 0.04, 0.2), w + Vector3(0, 0.38, 0.4), "paint_red", 0.0, Vector3(4, 25, -6))
			var en := k.on_ground(3.4, 2.2, -0.1)
			k.capsule(0.36, 1.8, en + Vector3(0, 0.3, 0), "paint_white", Vector3(0, 40, 80), 12)
			k.cyl(0.26, 0.6, en + Vector3(0.2, 0.25, 0.2), "steel_dark", Vector3(0, 40, 80), 10, 0.03)
			k.box(Vector3(0.05, 1.0, 0.16), en + Vector3(-0.8, 0.4, -0.6), "paint_dark", 0.01, Vector3(30, 40, 60))
			for i in 3:
				var s := k.on_ground(r.randf_range(-4, 1), r.randf_range(1, 5), 0.0)
				k.box(Vector3(0.5, 0.12, 0.5), s + Vector3(0, 0.1, 0), Kit.tint("insulation", Color(0.30, 0.26, 0.22)), 0.04, Vector3(r.randf_range(-30, 30), r.randf() * 180, 0))
				k.box(Vector3(0.5, 0.6, 0.1), s + Vector3(0, 0.35, -0.25), Kit.tint("insulation", Color(0.30, 0.26, 0.22)), 0.04, Vector3(r.randf_range(-60, 10), r.randf() * 180, 0))
		_:
			var tt := k.on_ground(-1.0, 1.0, 0.3)
			k.pipe_ring(1.45, 1.32, 3.2, tt + Vector3(0, 1.1, 0), "paint_grey", Vector3(0, 0, 90) + Vector3(0, r.randf() * 60, 0), 20)
			for s: float in [-1.0, 1.0]: k.ring(1.45, 0.08, tt + Vector3(0, 1.1, 0) + Basis.from_euler(Vector3(0, deg_to_rad(r.randf() * 0), 0)) * Vector3(s * 1.6, 0, 0), "steel_dark", Vector3(0, 0, 90), 20, 6)
			k.block(Vector3(3.2, 0.3, 2.6), tt + Vector3(0, 0.05, 0))
			k.label("HALDANE  TUBE 3  REJECT", tt + Vector3(0, 2.0, 1.4), Vector3(-30, 0, 0), 0.22)
			var sp := k.on_ground(3.6, -2.4, 0.0)
			k.cyl(0.9, 0.12, sp + Vector3(0, 0.9, -0.6), Kit.tint("insulation", Color(0.36, 0.28, 0.2)), Vector3(90, 0, 0), 16, 0.02)
			k.cyl(0.9, 0.12, sp + Vector3(0, 0.9, 0.6), Kit.tint("insulation", Color(0.36, 0.28, 0.2)), Vector3(90, 0, 0), 16, 0.02)
			k.cyl(0.55, 1.1, sp + Vector3(0, 0.9, 0), "rubber", Vector3(90, 0, 0), 14, 0.02)
			k.block(Vector3(1.8, 1.8, 1.4), sp + Vector3(0, 0.9, 0))
			var lp := k.on_ground(-4.2, -3.0, 0.0)
			k.cyl(0.08, 4.0, lp + Vector3(1.9, 0.15, 0), "paint_grey", Vector3(0, 20, 88), 8, 0.01)
			k.box(Vector3(0.6, 0.25, 0.35), lp + Vector3(3.9, 0.25, 0.7), "paint_dark", 0.03, Vector3(0, 20, 0))
			for i in 5: k.cyl(0.14, 2.2, k.on_ground(r.randf_range(-6, 6), r.randf_range(-6, 6), -0.12), "steel_dark", Vector3(0, r.randf() * 180, 90), 10, 0.02)
	Ships.strew(k, 3, 3.0, 8.0, 1.0, 1.0, r)
	k.loot("drum", "Drum, lid rusted shut" if v == 0 else ("Seat pocket bag" if v == 1 else "Tool box"), "salvage" if v != 2 else "workshop", k.on_ground(-2.2, -1.0), r.randf() * TAU, "drum" if v == 0 else ("bag" if v == 1 else "case"))
	if v == 2 and int(e.i) == 3: k.note("haldane_tag", "Inspection tag", k.on_ground(-0.6, 2.2, -0.02), 0.2, "tag")
	if v == 2: k.crate("heavy0", k.on_ground(5.0, 4.0), 0.4)
