extends RefCounted
## Things people left on purpose: Northline survey camps, university landers, hydrophone lines, the cable repeaters, the
## cave divers' stage caches. Worker thread: everything goes into the kit (kit.gd). y = 0 is the sand at the middle.
const Kit := preload("res://world/pois/kit.gd")
const FABRIC := Color(0.86, 0.66, 0.14)
const AMBER := Color(1.0, 0.62, 0.18)
const STROBE := Color(0.85, 0.93, 1.0)

## Legs from a top point down to feet on the sand round it.
static func tripod(k: Kit, top: Vector3, spread: float, mat: Variant, m := 0.07, n := 3, a0 := 0.3) -> void:
	for i in n:
		var a := a0 + TAU * i / n
		var f := k.on_ground(top.x + cos(a) * spread, top.z + sin(a) * spread, 0.05)
		k.beam(top, f, m, mat)
		k.box(Vector3(0.22, 0.04, 0.22), f + Vector3(0, 0.02, 0), "steel_dark", 0.0)
		k.block(Vector3(m * 1.4, (top - f).length(), m * 1.4), (top + f) * 0.5, Vector3.ZERO)

## A line laid on the sand from a to b (local x, z), following the ground.
static func ground_line(k: Kit, a: Vector2, b: Vector2, r: float, mat: Variant, lift := 0.05) -> void:
	var pts := PackedVector3Array(); var n := maxi(2, int(a.distance_to(b) / 1.5))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		pts.append(Vector3(p.x, k.gy(p.x, p.y) + lift, p.y))
	k.tube(pts, r, mat, 6, 0.0)

# ---- survey camp ------------------------------------------------------------------------------------------------------------
## A Northline seabed survey camp: a fabric dome shelter on its ballast ring, a lamp tripod, a quadrat frame, a core rack,
## a gas rack, the equipment sled, survey lines running off across the sand and a marker float overhead.
static func survey_camp(k: Kit, e: Dictionary) -> void:
	var r := k.rng; var first := str(e.bp) != ""
	# dome shelter on its ring of weights
	var dc := Vector3(-3.0, k.gy(-3.0, 1.0), 1.0)
	k.ring(1.7, 0.08, dc + Vector3(0, 0.12, 0), "steel_dark", Vector3.ZERO, 24, 6)
	for i in 6:
		var a := TAU * i / 6.0
		k.solid(Vector3(0.5, 0.36, 0.36), dc + Vector3(cos(a) * 1.75, 0.18, sin(a) * 1.75), "concrete", 0.04, Vector3(0, -rad_to_deg(a), 0))
	var dome := PackedVector2Array()
	for i in 9: var a := PI * 0.5 * i / 8.0; dome.append(Vector2(cos(a) * 1.65, 0.2 + sin(a) * 1.55))
	k.lathe(dome, dc, Kit.tint("insulation", FABRIC), Vector3.ZERO, 18, true)
	for i in 4: k.tube(PackedVector3Array([dc + Vector3(cos(i * PI * 0.25) * 1.66, 0.2, sin(i * PI * 0.25) * 1.66), dc + Vector3(0, 1.78, 0), dc + Vector3(-cos(i * PI * 0.25) * 1.66, 0.2, -sin(i * PI * 0.25) * 1.66)]), 0.03, "steel_dark", 6, 0.8)
	k.box(Vector3(0.05, 0.9, 0.8), dc + Vector3(1.6, 0.62, 0), "black", 0.02)                                  # the way in, under the hem
	k.label("NORTHLINE SURVEY", dc + Vector3(1.0, 1.3, 1.0), Vector3(-30, 45, 0), 0.16, Color(0.12, 0.12, 0.12))
	k.patch(Vector2(1.6, 1.6), dc + Vector3(0, 1.76, 0))
	k.block(Vector3(2.6, 1.7, 2.6), dc + Vector3(0, 0.95, 0))
	# the lamp tripod; at the camp that still matters, its lamp still pulses on the seabed battery
	var top := Vector3(2.2, k.gy(2.2, -2.0) + 2.6, -2.0)
	tripod(k, top, 1.1, "paint_yellow", 0.06)
	k.box(Vector3(0.3, 0.3, 0.3), top + Vector3(0, 0.16, 0), "paint_dark", 0.03)
	k.cyl(0.11, 0.12, top + Vector3(0.18, 0.18, 0), "steel", Vector3(0, 0, 90), 12, 0.02)
	if first: k.beacon(top + Vector3(0.26, 0.18, 0), AMBER, "pulse", 3.2, {"energy": 2.2, "reach": 12.0, "halo": 2.6, "power": 12.0, "lens": 0.08})
	k.box(Vector3(0.5, 0.35, 0.3), Vector3(2.2, k.gy(2.2, -2.0) + 0.18, -2.0), "paint_orange", 0.03)          # its battery
	k.rope(top + Vector3(0, -0.1, 0), Vector3(2.2, k.gy(2.2, -2.0) + 0.3, -2.0), 0.012, "rubber", 0.1)
	# quadrat frame, core rack, gas rack
	var q := Vector2(3.6, 2.6)
	for i in 4:
		ground_line(k, q + Vector2(i * 1.0, 0.0), q + Vector2(i * 1.0, 3.0), 0.025, "paint_white", 0.04)
		ground_line(k, q + Vector2(0.0, i * 1.0), q + Vector2(3.0, i * 1.0), 0.025, "paint_white", 0.04)
	var cr := Vector3(-0.8, k.gy(-0.8, -3.2), -3.2)
	k.box(Vector3(1.6, 0.08, 0.4), cr + Vector3(0, 0.05, 0), "paint_dark", 0.01)
	k.box(Vector3(1.6, 0.06, 0.4), cr + Vector3(0, 1.0, 0), "paint_dark", 0.01)
	for i in 6: k.cyl(0.05, 1.0, cr + Vector3(-0.65 + i * 0.26, 0.55, 0), Kit.tint("insulation", Color(0.62, 0.52, 0.38)) if i != 4 else "glass", Vector3.ZERO, 8, 0.01)
	for x: float in [-0.78, 0.78]: k.solid(Vector3(0.06, 1.05, 0.4), cr + Vector3(x, 0.52, 0), "paint_dark", 0.01, Vector3.ZERO, false)
	var gr := Vector3(-5.4, k.gy(-5.4, -1.8), -1.8)
	k.box(Vector3(1.0, 1.1, 0.06), gr + Vector3(0, 0.55, -0.22), "paint_grey", 0.01)
	for i in 3: k.bottle(gr + Vector3(-0.3 + i * 0.3, 0.0, 0), Vector3.ZERO, 0.09, 0.85, "paint_white", "paint_yellow" if i != 1 else "paint_grey")
	# equipment sled: the cases ride on it
	var sl := Vector3(0.4, k.gy(0.4, 0.6), 0.6)
	for z: float in [-0.5, 0.5]: k.box(Vector3(2.2, 0.08, 0.1), sl + Vector3(0, 0.06, z), "steel_dark", 0.01)
	k.solid(Vector3(2.0, 0.06, 1.1), sl + Vector3(0, 0.15, 0), "grate", 0.0)
	k.loot("chest", "Survey chest", "survey", sl + Vector3(-0.45, 0.18, 0.0), 0.0, "crate")
	k.loot("case", "Equipment case", "tech", sl + Vector3(0.6, 0.18, -0.2), 0.1, "case")
	if first: k.drawings("Detector drawings", sl + Vector3(0.6, 0.18, 0.35), 0.0, "tube")
	# survey lines out across the sand, a stake and a tag at the end of each, and the marker float overhead
	for l: Array in [[Vector2(2.2, -2.0), Vector2(18.0, -7.0)], [Vector2(-3.0, 1.0), Vector2(-14.0, 12.0)]]:
		ground_line(k, l[0], l[1], 0.012, "paint_yellow", 0.08)
		var s: Vector2 = l[1]
		k.cyl(0.025, 0.7, Vector3(s.x, k.gy(s.x, s.y) + 0.3, s.y), "paint_white", Vector3.ZERO, 6, 0.0)
		k.box(Vector3(0.12, 0.18, 0.01), Vector3(s.x, k.gy(s.x, s.y) + 0.55, s.y + 0.03), "paint_orange", 0.0)
	var fl := dc + Vector3(0.3, 10.0, 0.2)
	k.rope(dc + Vector3(0, 1.75, 0), fl + Vector3(0, -0.36, 0), 0.012, "paint_yellow", 0.0)
	k.sphere(0.34, fl, "rubber_orange", 12)
	if first: k.note("camp_board", "Board on the tripod", top + Vector3(-0.55, -1.3, 0.3), 0.8, "clipboard")
	elif int(e.i) == 1: k.note("camp_tally", "Core tally", cr + Vector3(0.0, 1.05, 0.0), 0.0, "papers")

# ---- research lander ----------------------------------------------------------------------------------------------------------
## A university benthic lander: an orange tripod, yellow buoyancy domes round the top, instrument housings, an acoustic
## release down to a railway-wheel anchor. The release never fired. Variant 1 has toppled over.
static func research_lander(k: Kit, e: Dictionary) -> void:
	var first := str(e.bp) != ""; var down := int(e.variant) == 1
	var g := k.gy(0, 0)
	if down: k.xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(78.0), 0.4, 0)), Vector3(0, g + 0.55, -0.4))
	else: k.xf = Transform3D(Basis.IDENTITY, Vector3(0, g, 0))
	var top := Vector3(0, 2.4, 0)
	for i in 3:
		var a := 0.5 + TAU * i / 3.0; var f := Vector3(cos(a) * 1.5, 0.0, sin(a) * 1.5)
		k.beam(top + Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), f, 0.08, "paint_orange")
		k.box(Vector3(0.36, 0.05, 0.36), f + Vector3(0, 0.025, 0), "paint_dark", 0.01)
		k.beam(f * 0.5 + Vector3(0, 1.2, 0), f.rotated(Vector3.UP, TAU / 3.0) * 0.5 + Vector3(0, 1.2, 0), 0.05, "paint_orange")
		k.cyl(0.11, 0.85, f * 0.42 + Vector3(0, 1.0, 0), "paint_white", Vector3.ZERO, 12, 0.03)           # instrument housings
		k.cyl(0.115, 0.08, f * 0.42 + Vector3(0, 1.46, 0), "steel_dark", Vector3.ZERO, 12, 0.01)
	k.ring(0.5, 0.05, top, "paint_orange", Vector3.ZERO, 18, 6)
	for i in 6:                                                                                      # buoyancy: glass spheres in hard hats
		var a := TAU * i / 6.0; var c := top + Vector3(cos(a) * 0.62, 0.22, sin(a) * 0.62)
		k.lathe(PackedVector2Array([Vector2(0.24, -0.02), Vector2(0.24, 0.04), Vector2(0.2, 0.15), Vector2(0.12, 0.22), Vector2(0.0, 0.25)]), c, "paint_yellow", Vector3.ZERO, 12, true)
		k.box(Vector3(0.5, 0.03, 0.04), c + Vector3(0, -0.02, 0), "paint_dark", 0.0, Vector3(0, -rad_to_deg(a), 0))
	k.cyl(0.04, 1.2, top + Vector3(0, 0.9, 0), "steel", Vector3.ZERO, 8, 0.01)
	k.box(Vector3(0.02, 0.22, 0.32), top + Vector3(0, 1.32, 0.16), "paint_orange", 0.0)                   # flag
	k.cyl(0.05, 0.22, top + Vector3(0, 1.58, 0), "paint_dark", Vector3.ZERO, 8, 0.01)
	if first and not down: k.beacon(top + Vector3(0, 1.72, 0), STROBE, "flash", 3.0, {"energy": 3.0, "reach": 12.0, "halo": 3.0, "power": 20.0, "lens": 0.06})
	k.cyl(0.07, 0.55, Vector3(0, 0.78, 0), "paint_yellow", Vector3.ZERO, 10, 0.02)                         # acoustic release
	k.rope(Vector3(0, 0.5, 0), Vector3(0, 0.18, 0), 0.015, "rubber", 0.0)
	k.cyl(0.45, 0.12, Vector3(0, 0.08, 0), "rust", Vector3.ZERO, 16, 0.02)                                 # railway wheel anchor
	k.cyl(0.5, 0.04, Vector3(0, 0.15, 0), "rust", Vector3.ZERO, 16, 0.01)
	k.cyl(0.15, 0.4, Vector3(1.0, 1.7, 0.2), "rubber", Vector3.ZERO, 10, 0.02)                              # current meter
	k.beam(Vector3(0.4, 1.7, 0.1), Vector3(0.88, 1.7, 0.2), 0.03, "steel")
	k.label(str(e.name).get_slice(" ", 1), Vector3(0.95, 1.05, 0.62), Vector3(0, 30, 0), 0.07, Color(0.1, 0.1, 0.1))
	k.block(Vector3(1.6, 2.6, 1.6), Vector3(0, 1.3, 0))
	k.patch(Vector2(1.0, 1.0), top + Vector3(0, 0.3, 0))
	k.xf = Transform3D.IDENTITY
	k.loot("case", "Instrument case", "tech", k.on_ground(1.6, 1.4), 0.7, "case")
	if first: k.drawings("Pinger drawings", k.on_ground(-1.4, 1.5), -0.4, "tube")
	if int(e.i) == 0: k.note("lander_card", "Data recorder", k.on_ground(1.9, -0.6), 0.2, "box")
	elif int(e.i) == 5: k.note("lander_abyss", "Camera recorder", k.on_ground(1.9, -0.6), 0.2, "box")
	elif int(e.i) == 2: k.note("lander_orca", "Recovery tag", k.on_ground(-1.2, -1.4), 0.5, "tag")

# ---- hydrophone line ------------------------------------------------------------------------------------------------------------
## A Northline hydrophone line: a junction can, a guyed mast with a transducer head (the sonar mast the drawings describe),
## and small hydrophone tripods every seven metres along a cable laid on the mud.
static func sonar_array(k: Kit, e: Dictionary) -> void:
	var first := str(e.bp) != ""; var r := k.rng
	var g := k.gy(0, 0)
	var jc := Vector3(0, g, 0)
	k.block(Vector3(1.3, 1.1, 1.3), jc + Vector3(0, 0.55, 0))
	k.cyl(0.66, 1.1, jc + Vector3(0, 0.55, 0), "paint_yellow", Vector3.ZERO, 18, 0.05)
	for i in 8: k.box(Vector3(0.06, 1.0, 0.1), jc + Vector3(cos(i * TAU / 8.0) * 0.68, 0.55, sin(i * TAU / 8.0) * 0.68), "paint_yellow", 0.01, Vector3(0, -rad_to_deg(i * TAU / 8.0), 0))
	k.cyl(0.7, 0.1, jc + Vector3(0, 1.14, 0), "steel_dark", Vector3.ZERO, 18, 0.02)
	k.patch(Vector2(0.9, 0.9), jc + Vector3(0, 1.2, 0))
	for i in 4: k.cyl(0.06, 0.16, jc + Vector3(cos(i * PI * 0.5) * 0.7, 0.25, sin(i * PI * 0.5) * 0.7), "steel", Vector3(0, -90.0 * i, 90), 8, 0.01)
	k.label("NORTHLINE ACOUSTIC  LINE %s" % str(e.name).get_slice(" ", 2), jc + Vector3(0, 0.75, 0.7), Vector3.ZERO, 0.1, Color(0.1, 0.1, 0.1))
	k.cyl(0.07, 0.12, jc + Vector3(0, 1.26, 0), "paint_dark", Vector3.ZERO, 8, 0.01)
	if first: k.beacon(jc + Vector3(0, 1.36, 0), AMBER, "pulse", 3.6, {"energy": 1.6, "reach": 9.0, "halo": 2.4, "power": 11.0, "lens": 0.06})
	# the mast: guyed pole on a three-legged base, the transducer head on top
	var mb := Vector3(3.6, k.gy(3.6, 0.4), 0.4)
	tripod(k, mb + Vector3(0, 1.0, 0), 0.9, "paint_dark", 0.06)
	k.cyl(0.08, 5.6, mb + Vector3(0, 2.8, 0), "steel", Vector3.ZERO, 10, 0.01)
	k.cyl(0.26, 0.7, mb + Vector3(0, 5.75, 0), "rubber", Vector3(0, 0, 90), 14, 0.06)
	k.ring(0.3, 0.03, mb + Vector3(0, 5.75, 0), "steel", Vector3(0, 0, 90), 14, 4)
	k.cyl(0.12, 0.25, mb + Vector3(0, 6.2, 0), "paint_yellow", Vector3.ZERO, 10, 0.02)
	for i in 3:
		var a := 0.9 + TAU * i / 3.0; var an := k.on_ground(mb.x + cos(a) * 4.2, mb.z + sin(a) * 4.2, 0.0)
		k.box(Vector3(0.5, 0.3, 0.5), an + Vector3(0, 0.12, 0), "concrete", 0.03)
		k.rope(mb + Vector3(0, 5.2, 0), an + Vector3(0, 0.3, 0), 0.01, "steel_dark", 0.0)
	ground_line(k, Vector2(0.6, 0.0), Vector2(mb.x - 0.3, mb.z), 0.04, "rubber")
	# hydrophones along the line
	var n := 4 + r.randi() % 2
	var dir := Vector2(0.3, 1.0).normalized()
	var last := Vector2(0.0, 0.7)
	for i in n:
		var p := dir * (7.0 + i * 7.0)
		var h := Vector3(p.x, k.gy(p.x, p.y), p.y)
		tripod(k, h + Vector3(0, 0.85, 0), 0.5, "paint_dark", 0.035)
		k.sphere(0.15, h + Vector3(0, 1.0, 0), "rubber", 10)
		k.ring(0.17, 0.02, h + Vector3(0, 1.0, 0), "steel", Vector3.ZERO, 10, 4)
		ground_line(k, last, p, 0.035, "rubber")
		last = p
	k.loot("can", "Junction can, service hatch", "tech", jc + Vector3(0.9, 0.0, -0.6), -0.6, "case")
	if first: k.drawings("Mast drawings", jc + Vector3(-1.0, 0.0, -0.4), 0.5, "tube")
	if int(e.i) == 0: k.note("array_card", "Card in the hatch", jc + Vector3(0.62, 0.9, 0.3), PI * 0.5, "tag")

# ---- cable repeater ---------------------------------------------------------------------------------------------------------------
## A repeater on the KESTREL cable: a pressure housing with bend restrictors at each end, the cable running into the sand, a
## marker post. The cable runs along +Z in this frame.
static func cable_repeater(k: Kit, e: Dictionary) -> void:
	var g := k.gy(0, 0)
	var c := Vector3(0, g + 0.34, 0)
	k.block(Vector3(0.62, 0.62, 2.3), c)
	k.cyl(0.32, 2.3, c, "paint_dark", Vector3(90, 0, 0), 16, 0.06)
	k.cyl(0.33, 0.24, c, "paint_white", Vector3(90, 0, 0), 16, 0.02)
	for s: float in [-1.0, 1.0]:
		k.ring(0.33, 0.05, c + Vector3(0, 0, s * 1.05), "steel_dark", Vector3(90, 0, 0), 16, 6)
		for i in 6: k.cyl(0.19 - i * 0.017, 0.2, c + Vector3(0, -0.04 * i, s * (1.27 + i * 0.21)), "rubber", Vector3(90, 0, 0), 10, 0.03)
		var end := c + Vector3(0, -0.26, s * 2.5)
		var far := Vector3(0, k.gy(0, s * 4.5) + 0.06, s * 4.5)
		k.tube(PackedVector3Array([end, end.lerp(far, 0.5) + Vector3(0, -0.04, 0), far]), 0.085, "rubber", 7, 0.0)
	k.label(str(e.name).get_slice(" ", 2), c + Vector3(0.33, 0.0, -0.25), Vector3(0, 90, 0), 0.16, Color(0.1, 0.1, 0.1))
	k.label(str(e.name).get_slice(" ", 2), c + Vector3(-0.33, 0.0, 0.25), Vector3(0, -90, 0), 0.16, Color(0.1, 0.1, 0.1))
	k.patch(Vector2(0.5, 2.0), c + Vector3(0, 0.33, 0))
	var post := k.on_ground(1.3, 0.6, 0.1)
	k.box(Vector3(0.5, 0.25, 0.5), post + Vector3(0, 0.1, 0), "concrete", 0.03)
	k.cyl(0.04, 1.3, post + Vector3(0, 0.8, 0), "paint_yellow", Vector3.ZERO, 8, 0.01)
	k.box(Vector3(0.3, 0.2, 0.02), post + Vector3(0, 1.3, 0.05), "paint_white", 0.0)
	k.loot("splice", "Splice box", "tech", k.on_ground(-1.1, -0.5), 0.3, "case")
	k.scrap("coil", k.on_ground(-1.6, 1.6, 0.05), 0.8, 3, 2)
	if int(e.i) == 0: k.note("repeater_tag", "Tag on the post", post + Vector3(0, 1.15, 0.12), 0.0, "tag")

# ---- cave divers' cache -----------------------------------------------------------------------------------------------------------
## Stage bottles clipped to a guide line, a dive box, a reel and a chemical light, where a cave team staged gas for a push.
## The line runs off toward the cave when there is one (`aim`, a local direction in the plan), else across the sand.
static func diver_cache(k: Kit, e: Dictionary) -> void:
	var r := k.rng
	var aim: Vector3 = e.get("aim", Vector3.ZERO)
	var d := Vector2(aim.x, aim.z).normalized() if Vector2(aim.x, aim.z).length() > 0.1 else Vector2.from_angle(r.randf() * TAU)
	var stake := k.on_ground(0, 0, 0.1)
	k.cyl(0.03, 0.9, stake + Vector3(0, 0.45, 0), "steel", Vector3.ZERO, 6, 0.0)
	k.cyl(0.02, 0.12, stake + Vector3(0.04, 0.75, 0), Kit.glow(Color(1.0, 0.62, 0.2), 3.0), Vector3(0, 0, 20), 6, 0.0)
	var end := d * 26.0
	ground_line(k, Vector2(0, 0), end, 0.008, "paint_white", 0.18)
	for i in 6:
		var p := d * (3.0 + i * 4.0)
		var y := k.gy(p.x, p.y) + 0.18
		k.box(Vector3(0.12, 0.01, 0.06), Vector3(p.x, y, p.y), "black", 0.0, Vector3(0, -rad_to_deg(d.angle()), 0))
	for i in 3:
		var b := k.on_ground(-0.6 + i * 0.32, 0.5 + r.randf_range(-0.1, 0.1), 0.0)
		k.bottle(b + Vector3(0, 0.1, 0), Vector3(84, r.randf_range(-10, 10), 0), 0.085, 0.75, "paint_white" if i != 2 else "paint_yellow", "paint_grey" if i != 1 else "paint_yellow")
		k.label(["32", "TX 18/45", "O2"][i], b + Vector3(0, 0.2, 0.3), Vector3(-90, 0, 0), 0.05, Color(0.1, 0.1, 0.1))
	var reel := k.on_ground(0.6, -0.5, 0.0)
	k.cyl(0.12, 0.07, reel + Vector3(0, 0.04, 0), "paint_dark", Vector3.ZERO, 12, 0.01)
	k.cyl(0.09, 0.075, reel + Vector3(0, 0.05, 0), "paint_white", Vector3.ZERO, 10, 0.0)
	k.box(Vector3(0.03, 0.16, 0.03), reel + Vector3(0.1, 0.12, 0), "steel", 0.0)
	k.loot("box", "Cave divers' box", "gas", k.on_ground(-0.4, -0.7), 0.5, "case")
	if int(e.i) == 0: k.note("cache_note", "Tag on the line", stake + Vector3(0.05, 0.6, 0.04), 0.0, "tag")
