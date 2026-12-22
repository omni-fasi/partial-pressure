extends RefCounted
## Haldane from the outside: concrete plinths, the raised street with its lamp posts, enamel signs, the gateway board, the power
## house stack and the bore head, the tram tube's rails and car, rubble and growth, and the window glow that shows from far off
## which buildings have power. Everything is built in the town's structure frame (cells of 2.5 m, y 0 the ground floor) and baked
## into a few meshes: one that collides, one of small dressing without shadows, MultiMeshes for repeats.
const Plan := preload("res://world/sites/city/plan.gd")
const Props := preload("res://world/sites/props.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const Dock := preload("res://world/sites/city/dock.gd")
const C := 2.5
const ENAMEL := Color(0.88, 0.86, 0.78)
const INK := Color(0.07, 0.11, 0.2)
const STENCIL := Color(0.9, 0.88, 0.8)
const WARM := Color(1.0, 0.6, 0.28)
const COOL := Color(0.82, 0.92, 1.0)
const STREET := Vector2(12.6, 19.9)           ## z of the street's kerbs
const POSTS := [[4.0, 0], [13.0, 1], [22.0, 0], [31.0, 1], [49.0, 1], [58.0, 0], [67.0, 1], [76.0, 0]]  ## x, side (0 north, 1 south)
const FALLEN_X := 40.5                        ## the post that came down on the street cable
const SHOW_LIT := 300.0                       ## m: lit windows show this far

static func build(s: Node) -> void:
	var g: Transform3D = s._grid()
	var solid := MeshKit.new(); var fine := MeshKit.new()
	_plinths(s, solid)
	_street(s, solid, fine)
	for bid: String in Plan.B: _facade(s, bid, fine)
	_gateway(s, solid, fine)
	_stack(s, solid, fine)
	_bore(s, solid, fine)
	_tube(s, solid, fine)
	_wreckage(s, solid, fine)
	Dock.build(s, solid, fine)
	s.add_kit(solid, g, true, false, 320.0).name = "town_solid"
	s.add_kit(fine, g, false, false, 120.0).name = "town_fine"
	_posts(s)
	_glow(s)
	_growth(s)

# ---- ground --------------------------------------------------------------------------------------------------------------
## Lowest ground under a rectangle, structure-local y.
static func low(s: Node, x0: float, z0: float, x1: float, z1: float) -> float:
	var lo := INF
	for i in 4: for j in 4:
		lo = minf(lo, s.gy(lerpf(x0, x1, i / 3.0), lerpf(z0, z1, j / 3.0)))
	return lo

## Every building and the tube stand on a cast plinth down into the mud; the doors get steps.
static func _plinths(s: Node, k: MeshKit) -> void:
	var rects: Array = []
	for bid: String in Plan.B:
		var lo: Vector3i = Plan.B[bid].lo; var hi: Vector3i = Plan.B[bid].hi
		rects.append([lo.x * C, lo.z * C, (hi.x + 1) * C, (hi.z + 1) * C])
	rects.append([Plan.TUBE_X.x * C, 0.0, (Plan.TUBE_X.y + 1) * C, C])
	for r: Array in rects:
		var bottom := minf(low(s, r[0], r[1], r[2], r[3]) - 0.8, -0.9)
		var top := -0.1
		k.box(Vector3(r[2] - r[0] + 0.5, top - bottom, r[3] - r[1] + 0.5), Vector3((r[0] + r[2]) * 0.5, (top + bottom) * 0.5, (r[1] + r[3]) * 0.5), "concrete", 0.06)
	for bid: String in Plan.B:                                    # steps down to the street from every front door
		var f: Array = Plan.B[bid].front; var c: Vector3i = f[0]; var d: Vector3i = f[1]
		var x := (c.x + 0.5) * C; var z := (c.z + (1.0 if d.z > 0 else 0.0)) * C
		for i in 3:
			var zz := z + d.z * (0.35 + i * 0.4)
			k.box(Vector3(1.6, 0.18, 0.42), Vector3(x, -0.12 - i * 0.16, zz), "concrete", 0.03)

## A cast deck for the street with kerbs and a drain line, a little below the floors.
static func _street(s: Node, k: MeshKit, f: MeshKit) -> void:
	var x0 := -6.5; var x1 := 80.5; var z0: float = STREET.x; var z1: float = STREET.y
	var bottom := minf(low(s, x0, z0, x1, z1) - 0.6, -1.2)
	var top := -0.42
	k.box(Vector3(x1 - x0, top - bottom, z1 - z0), Vector3((x0 + x1) * 0.5, (top + bottom) * 0.5, (z0 + z1) * 0.5), "concrete", 0.08)
	for z: float in [z0 + 0.15, z1 - 0.15]:
		k.box(Vector3(x1 - x0, 0.18, 0.3), Vector3((x0 + x1) * 0.5, top + 0.09, z), Mats.tint("concrete", Color(0.62, 0.6, 0.56)), 0.04)
	var x := x0 + 2.0
	while x < x1 - 1.0:                                              # expansion joints and drain gratings
		f.box(Vector3(0.05, 0.012, z1 - z0 - 0.7), Vector3(x, top + 0.006, (z0 + z1) * 0.5), "paint_dark", 0.0)
		f.box(Vector3(0.7, 0.02, 0.3), Vector3(x + 2.5, top + 0.01, z0 + 0.55), "grate", 0.005)
		x += 6.0
	for i in 18:                                                     # painted lane edge, mostly worn off
		var px := x0 + 3.0 + i * 4.6
		if i % 3 == 1: continue
		f.box(Vector3(2.2, 0.008, 0.12), Vector3(px, top + 0.004, (z0 + z1) * 0.5), Mats.tint("paint_white", Color(0.66, 0.64, 0.58)), 0.0)

# ---- buildings -----------------------------------------------------------------------------------------------------------
## Enamel name board on the roofline, the building number stencilled big at the corner, a door sign, gutters, roof vents,
## a cable tray along the front, railings round the roof, a ladder.
static func _facade(s: Node, bid: String, f: MeshKit) -> void:
	var b: Dictionary = Plan.B[bid]; var lo: Vector3i = b.lo; var hi: Vector3i = b.hi
	var x0 := lo.x * C; var x1 := (hi.x + 1) * C; var z0 := lo.z * C; var z1 := (hi.z + 1) * C; var top := (hi.y + 1) * C
	var d: Vector3i = b.front[1]; var out := float(d.z)
	var zf := (z1 + 0.09) if d.z > 0 else (z0 - 0.09)                 # just proud of the plates
	var rot := Vector3(0, 0 if d.z > 0 else 180, 0)
	var mid := (x0 + x1) * 0.5
	var name_: String = b.short
	var w := clampf(name_.length() * 0.46 + 0.9, 2.4, x1 - x0 - 0.6)
	var h := 0.72
	# roof board on two stays
	var by := top + 0.55
	f.box(Vector3(w, h, 0.06), Vector3(mid, by, zf - out * 0.4), "paint_white", 0.02)
	f.box(Vector3(w + 0.08, 0.1, 0.07), Vector3(mid, by - h * 0.5 + 0.05, zf - out * 0.4), "paint_orange", 0.01)
	f.box(Vector3(w + 0.08, 0.05, 0.07), Vector3(mid, by + h * 0.5 - 0.02, zf - out * 0.4), "paint_dark", 0.01)
	for sx: float in [-0.4, 0.4]:
		f.box(Vector3(0.06, 0.9, 0.06), Vector3(mid + sx * w, top + 0.3, zf - out * 0.43), "steel_dark", 0.01)
		f.box(Vector3(0.05, 0.05, 0.9), Vector3(mid + sx * w, top + 0.2, zf - out * 0.85), "steel_dark", 0.01, Vector3(-out * 35.0, 0, 0))
	DevKit.text(f, name_, Vector3(mid, by + 0.06, zf - out * 0.4 + out * 0.035), rot, 0.4, INK)
	# the building number, stencilled large on the front corner and on the tube side
	var no: String = b.no
	var cx := x1 - 1.0 if d.z > 0 else x0 + 1.0
	DevKit.text(f, no, Vector3(cx, top - 1.05 if hi.y > 0 else 1.6, zf + out * 0.005), rot, 1.1 if hi.y > 0 else 0.8, STENCIL)
	# door sign and a hazard-striped kick plate under the door
	var dc: Vector3i = b.front[0]; var dx := (dc.x + 0.5) * C
	f.box(Vector3(1.1, 0.26, 0.03), Vector3(dx, 2.26, zf), "paint_white", 0.01)
	DevKit.text(f, "%s  %s" % [no, _door_word(bid)], Vector3(dx, 2.26, zf + out * 0.018), rot, 0.13, INK)
	f.box(Vector3(1.05, 0.12, 0.03), Vector3(dx, 0.12, zf), "hazard", 0.0)
	# cable tray along the front under the roofline, gutters on both long edges
	f.box(Vector3(x1 - x0 - 0.4, 0.06, 0.28), Vector3(mid, top - 0.32, zf + out * 0.16), "grate", 0.01)
	for z: float in [z0 - 0.08, z1 + 0.08]:
		f.box(Vector3(x1 - x0 + 0.1, 0.12, 0.14), Vector3(mid, top + 0.02, z), "steel_dark", 0.02)
	# roof railing with stanchions, a ladder up the end wall, a pair of roof vents
	var y := top + 0.08
	for side: float in [z0 + 0.25, z1 - 0.25]:
		f.cyl(0.025, x1 - x0 - 0.5, Vector3(mid, y + 1.0, side), "paint_yellow", Vector3(0, 0, 90), 6, 0.0)
		f.cyl(0.02, x1 - x0 - 0.5, Vector3(mid, y + 0.5, side), "paint_yellow", Vector3(0, 0, 90), 6, 0.0)
		var px := x0 + 0.25
		while px <= x1 - 0.2:
			f.cyl(0.025, 1.0, Vector3(px, y + 0.5, side), "paint_yellow", Vector3.ZERO, 6, 0.0); px += 1.6
	var lx := x0 - 0.12 if bid != "dorm_b" else x1 + 0.12
	for zz: float in [z0 + 0.9, z0 + 1.5]: f.cyl(0.03, top + 0.9, Vector3(lx, top * 0.5 + 0.45, zz), "steel_dark", Vector3.ZERO, 6, 0.0)
	var r := 0.3
	while r < top + 0.8: f.cyl(0.018, 0.6, Vector3(lx, r, z0 + 1.2), "steel_dark", Vector3(90, 0, 0), 6, 0.0); r += 0.32
	var v := 0
	for vx: float in [x0 + 1.6, x1 - 1.8]:
		v += 1
		f.box(Vector3(0.9, 0.5, 0.9), Vector3(vx, y + 0.25, (z0 + z1) * 0.5 + 0.6 * v - 0.9), "paint_grey", 0.04)
		f.cyl(0.32, 0.18, Vector3(vx, y + 0.6, (z0 + z1) * 0.5 + 0.6 * v - 0.9), "steel_dark", Vector3.ZERO, 12, 0.02)
		f.box(Vector3(0.7, 0.04, 0.7), Vector3(vx, y + 0.72, (z0 + z1) * 0.5 + 0.6 * v - 0.9), "grate", 0.005)
	# the tube stop name inside the tube, over the back door
	if b.has("back"):
		var bc: Vector3i = b.back[0]
		f.box(Vector3(1.3, 0.3, 0.03), Vector3((bc.x + 0.5) * C, 2.15, bc.z * C - 0.1), "paint_white", 0.01)
		DevKit.text(f, name_, Vector3((bc.x + 0.5) * C, 2.15, bc.z * C - 0.118), Vector3(0, 180, 0), 0.15, INK)

static func _door_word(bid: String) -> String:
	match bid:
		"power": return "NO ENTRY"
		"lab": return "LAB STAFF ONLY"
		"admin": return "OFFICE"
		"dock": return "DOCK OFFICE"
		"workshop": return "WORKSHOP"
		"mess": return "MESS HALL"
	return "QUARTERS"

# ---- landmarks -----------------------------------------------------------------------------------------------------------
## The gateway at the west end of the street: two lattice posts and a long enamel board, lettered both sides.
static func _gateway(s: Node, k: MeshKit, f: MeshKit) -> void:
	var x := -4.0; var za: float = STREET.x - 0.4; var zb: float = STREET.y + 0.4
	for z: float in [za, zb]:
		var gy: float = s.gy(x, z)
		k.box(Vector3(1.2, 0.6, 1.2), Vector3(x, gy + 0.1, z), "concrete", 0.04)
		k.box(Vector3(0.36, 8.2 - gy, 0.36), Vector3(x, (8.2 + gy) * 0.5, z), "paint_dark", 0.02)
		var yy := gy + 0.8
		while yy < 7.6:                                          # lattice
			f.box(Vector3(0.04, 0.04, 0.5), Vector3(x + 0.19, yy, z), "steel_dark", 0.0, Vector3(40, 0, 0)); yy += 0.7
	var mid := (za + zb) * 0.5; var w := zb - za - 0.5
	k.box(Vector3(0.12, 2.1, w), Vector3(x, 6.6, mid), "paint_white", 0.03)
	f.box(Vector3(0.14, 0.22, w + 0.1), Vector3(x, 5.62, mid), "paint_orange", 0.01)
	f.box(Vector3(0.14, 0.1, w + 0.1), Vector3(x, 7.62, mid), "paint_dark", 0.01)
	for side: float in [-1.0, 1.0]:
		var at := x + side * 0.065
		var rot := Vector3(0, 90.0 * side, 0)
		DevKit.text(f, "HALDANE DEEPWORKS", Vector3(at, 6.95, mid), rot, 0.62, INK)
		DevKit.text(f, "NORTHLINE MINING  1971", Vector3(at, 6.12, mid), rot, 0.32, INK)
		DevKit.text(f, "DEPTH 254 M   SPEED LIMIT 5", Vector3(at, 5.62, mid), rot, 0.13, STENCIL)
	for z: float in [mid - w * 0.3, mid + w * 0.3]:                # rust weeping out of the bolt holes
		f.box(Vector3(0.13, 0.8, 0.08), Vector3(x, 6.0, z), "rust", 0.0)

## The power house stack: the landmark. Concrete foot, steel shaft in red and white bands, a cage ladder.
static func _stack(s: Node, k: MeshKit, f: MeshKit) -> void:
	var at := Vector3(72.2, 0.0, 4.2)
	var gy: float = s.gy(at.x, at.z)
	k.box(Vector3(2.6, 1.8 - gy, 2.6), Vector3(at.x, (1.4 + gy) * 0.5, at.z), "concrete", 0.05)
	k.cyl(0.78, 22.0, at + Vector3(0, 12.4, 0), "paint_white", Vector3.ZERO, 18, 0.02, 0.62)
	for i in 3:
		var y := 17.0 + i * 2.4
		var r := lerpf(0.78, 0.62, (y - 1.4) / 22.0) + 0.012
		k.cyl(r, 1.1, at + Vector3(0, y, 0), "paint_red", Vector3.ZERO, 18, 0.0)
	f.cyl(0.66, 0.22, at + Vector3(0, 23.4, 0), "steel_dark", Vector3.ZERO, 18, 0.03)
	for y: float in [3.0, 8.0, 13.0, 18.0]:
		f.ring(lerpf(0.78, 0.62, (y - 1.4) / 22.0) + 0.05, 0.035, at + Vector3(0, y, 0), "steel_dark", Vector3.ZERO, 18, 6)
	var lx := at.x + 0.86
	for dz: float in [-0.25, 0.25]: f.cyl(0.025, 20.0, Vector3(lx, 11.6, at.z + dz), "steel_dark", Vector3.ZERO, 6, 0.0)
	var y2 := 1.9
	while y2 < 21.5: f.cyl(0.016, 0.5, Vector3(lx, y2, at.z), "steel_dark", Vector3(90, 0, 0), 6, 0.0); y2 += 0.35
	# a flue duct from the turbine hall roof into the stack
	f.tube(PackedVector3Array([Vector3(68.0, 5.05, 4.2), Vector3(68.0, 6.0, 4.2), Vector3(71.4, 6.0, 4.2)]), 0.32, "steel_dark", 12, 0.4)
	s.add_beacon(s._sl(Transform3D(Basis.IDENTITY, at + Vector3(0, 23.8, 0))).origin, Color(1.0, 0.16, 0.08), "flash", 3.2,
		{"energy": 0.0, "halo": 4.2, "power": 18.0, "lens": 0.12}).name = "stack_beacon"

## The south well's head east of the power house: a flanged stack on a pad, the valve the player opens, the lagged pipe to the hall.
static func _bore(s: Node, k: MeshKit, f: MeshKit) -> void:
	var at := Vector3(31.0 * C, 0.0, 2.6 * C)
	var gy: float = s.gy(at.x, at.z)
	k.box(Vector3(3.2, 0.5, 3.2), Vector3(at.x, gy + 0.1, at.z), "concrete", 0.05)
	var base := gy + 0.35
	k.cyl(0.32, 0.9, Vector3(at.x, base + 0.45, at.z), "paint_orange", Vector3.ZERO, 16, 0.02)
	for y: float in [base + 0.05, base + 0.9, base + 1.6]:
		k.cyl(0.48, 0.12, Vector3(at.x, y, at.z), "steel", Vector3.ZERO, 16, 0.02)
		f.bolts(Vector2(0.62, 0.62), Vector3(at.x, y + 0.07, at.z), "steel_dark", 0.025, Vector3(-90, 0, 0))
	k.cyl(0.26, 0.7, Vector3(at.x, base + 1.25, at.z), "paint_orange", Vector3.ZERO, 16, 0.02)
	k.cyl(0.2, 0.9, Vector3(at.x - 0.5, base + 1.25, at.z), "paint_orange", Vector3(0, 0, 90), 12, 0.02)
	k.box(Vector3(0.32, 0.38, 0.36), Vector3(at.x - 0.62, base + 1.25, at.z), "paint_red", 0.03)
	f.cyl(0.03, 0.28, Vector3(at.x - 0.62, base + 1.55, at.z), "steel", Vector3.ZERO, 8, 0.0)
	f.cyl(0.11, 0.08, Vector3(at.x + 0.2, base + 1.95, at.z + 0.3), "paint_white", Vector3(90, 0, 0), 14, 0.01)     # gauge
	f.cyl(0.02, 0.4, Vector3(at.x + 0.2, base + 1.8, at.z + 0.2), "brass", Vector3.ZERO, 6, 0.0)
	# the lagged pipe: off the side valve, along at 1.2 m to the hall's east wall
	var y := base + 1.25; var wall := 28.0 * C + 0.08
	var pts := PackedVector3Array([Vector3(at.x - 0.95, y, at.z), Vector3(wall + 2.0, y, at.z), Vector3(wall + 0.6, y, at.z + 0.6), Vector3(wall, y, at.z + 0.6)])
	k.tube(pts, 0.2, "insulation", 12, 0.5)
	var x := at.x - 1.6
	while x > wall + 0.8:
		f.box(Vector3(0.1, y - s.gy(x, at.z) + 0.1, 0.1), Vector3(x, (y + s.gy(x, at.z)) * 0.5 - 0.1, at.z), "steel_dark", 0.01)
		f.ring(0.215, 0.025, Vector3(x, y, at.z), "steel_dark", Vector3(0, 0, 90), 16, 6)
		x -= 1.8
	# a signboard on a post
	var sp := Vector3(at.x + 1.3, 0.0, at.z + 1.4); var sgy: float = s.gy(sp.x, sp.z)
	f.box(Vector3(0.08, 1.9, 0.08), Vector3(sp.x, sgy + 0.95, sp.z), "steel_dark", 0.01)
	f.box(Vector3(1.0, 0.5, 0.04), Vector3(sp.x, sgy + 1.7, sp.z + 0.06), "paint_yellow", 0.01)
	DevKit.text(f, "SOUTH WELL", Vector3(sp.x, sgy + 1.8, sp.z + 0.085), Vector3.ZERO, 0.14, INK)
	DevKit.text(f, "HOT WATER 140 C", Vector3(sp.x, sgy + 1.6, sp.z + 0.085), Vector3.ZERO, 0.08, INK)

## Rails along the tube floor, the tram car stopped at the mess, sleepers.
static func _tube(s: Node, k: MeshKit, f: MeshKit) -> void:
	var x0 := 0.4; var x1 := (Plan.TUBE_X.y + 1) * C - 0.4; var y := 0.07
	for z: float in [0.75, 1.75]:
		f.box(Vector3(x1 - x0, 0.1, 0.07), Vector3((x0 + x1) * 0.5, y + 0.05, z), "steel", 0.01)
	var x := x0 + 0.3
	while x < x1: f.box(Vector3(0.22, 0.05, 1.6), Vector3(x, y + 0.025, 1.25), "steel_dark", 0.005); x += 1.1
	# the car: orange body, a cream band, dark windows, bogies; one end crushed by the roof
	var cx := 13.6 * C
	k.box(Vector3(5.6, 1.5, 1.5), Vector3(cx, y + 1.08, 1.25), "paint_orange", 0.08)
	k.box(Vector3(5.5, 0.12, 1.42), Vector3(cx, y + 1.9, 1.25), "paint_white", 0.05)
	f.box(Vector3(5.62, 0.16, 1.52), Vector3(cx, y + 1.25, 1.25), "paint_white", 0.01)
	for i in 4:
		f.box(Vector3(0.9, 0.5, 1.53), Vector3(cx - 2.0 + i * 1.33, y + 1.55, 1.25), "glass_dark", 0.02)
	for wx: float in [cx - 1.9, cx + 1.9]:
		f.box(Vector3(1.0, 0.3, 1.3), Vector3(wx, y + 0.3, 1.25), "steel_dark", 0.03)
		for wz: float in [0.75, 1.75]: f.cyl(0.18, 0.08, Vector3(wx, y + 0.28, wz), "steel", Vector3(90, 0, 0), 12, 0.01)
	DevKit.text(f, "HALDANE TRAMWAY  CAR 2", Vector3(cx, y + 0.65, 2.005), Vector3.ZERO, 0.12, INK)
	DevKit.text(f, "HALDANE TRAMWAY  CAR 2", Vector3(cx, y + 0.65, 0.495), Vector3(0, 180, 0), 0.12, INK)

## The broken bits: the tube roof down in the gap, the turbine hall's missing roof plate, the workshop's torn wall, the post on
## the cable, a burst drum or two.
static func _wreckage(s: Node, k: MeshKit, f: MeshKit) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 1976
	var gx := (Plan.TUBE_GAP.x + 1.0) * C
	k.box(Vector3(2.4, 0.08, 2.5), Vector3(gx - 1.2, 0.9, 1.0), "paint_white", 0.02, Vector3(28, 8, 14))
	k.box(Vector3(2.5, 0.08, 2.4), Vector3(gx + 1.3, 0.6, 1.3), "rust", 0.02, Vector3(-12, -6, 31))
	k.box(Vector3(2.5, 0.08, 2.5), Vector3(gx + 0.2, 0.3, -1.4), "paint_white", 0.02, Vector3(64, 2, -8))
	for i in 14:
		k.box(Vector3(r.randf_range(0.3, 0.8), r.randf_range(0.2, 0.5), r.randf_range(0.3, 0.7)), Vector3(gx + r.randf_range(-2.4, 2.4), r.randf_range(0.2, 0.5), r.randf_range(-1.8, 2.2)),
			"concrete", 0.05, Vector3(r.randf_range(0, 40), r.randf_range(0, 180), r.randf_range(0, 40)))
	# a turbine hall roof plate on the ground beside the hall
	var px := 70.6; var pz := 9.5; var pgy: float = s.gy(px, pz)
	k.box(Vector3(2.5, 0.08, 2.5), Vector3(px + 1.0, pgy + 0.5, pz), "paint_white", 0.02, Vector3(8, 20, 62))
	# the fallen lamp post across the street cable
	var base := Vector3(FALLEN_X, -0.42, STREET.x + 0.6)
	k.cyl(0.1, 0.5, base + Vector3(0, 0.25, 0), "paint_dark", Vector3.ZERO, 10, 0.02)
	var dir := Vector3(0.25, 0, 1).normalized(); var len := 4.6
	k.cyl(0.09, len, base + dir * (len * 0.5) + Vector3(0, 0.22, 0), "paint_dark", Vector3(90, rad_to_deg(atan2(dir.x, dir.z)), 0), 10, 0.02)
	k.box(Vector3(0.36, 0.22, 0.6), base + dir * (len + 0.1) + Vector3(0.2, 0.2, 0), "paint_dark", 0.04, Vector3(0, 12, 70))
	f.box(Vector3(0.3, 0.02, 0.3), base + dir * (len + 0.1) + Vector3(0.3, 0.05, 0.3), "glass", 0.0, Vector3(0, 30, 0))
	# drums and a cable reel by the workshop, a skip by the mess
	for i in 5:
		var dx := 41.0 + r.randf_range(0.0, 3.0); var dz := 10.8 + r.randf_range(-0.5, 0.5)
		var lying := i % 2 == 0
		k.cyl(0.29, 0.88, Vector3(dx, s.gy(dx, dz) + (0.29 if lying else 0.44), dz), "rust" if i % 3 == 0 else "paint_teal", Vector3(90 if lying else 0, r.randf_range(0, 180), 0), 14, 0.02)
	var rx := 22.4 * C; var rz := 13.5
	k.cyl(0.8, 0.12, Vector3(rx, 0.38, rz - 0.35), "paint_yellow", Vector3(90, 0, 0), 18, 0.02)
	k.cyl(0.8, 0.12, Vector3(rx, 0.38, rz + 0.35), "paint_yellow", Vector3(90, 0, 0), 18, 0.02)
	k.cyl(0.42, 0.6, Vector3(rx, 0.38, rz), "rubber", Vector3(90, 0, 0), 14, 0.02)
	var sx := 43.2; var sz := 7.0
	k.box(Vector3(2.6, 1.0, 1.5), Vector3(sx, s.gy(sx, sz) + 0.5, sz), "paint_green", 0.05, Vector3(0, 6, 0))
	f.box(Vector3(2.5, 0.06, 1.4), Vector3(sx, s.gy(sx, sz) + 1.04, sz), "rust", 0.0, Vector3(0, 6, 4))

# ---- lamp posts, glow, growth ----------------------------------------------------------------------------------------------
## Street lamps: a post, an arm over the street, a lamp head. The lamp is a Beacon that follows the street breaker.
static func _posts(s: Node) -> void:
	var k := MeshKit.new()
	for p: Array in POSTS:
		var x: float = p[0]; var north: bool = p[1] == 0
		var z: float = STREET.x + 0.35 if north else STREET.y - 0.35
		var arm := 1.0 if north else -1.0
		k.cyl(0.14, 0.3, Vector3(x, -0.27, z), "concrete", Vector3.ZERO, 10, 0.02)
		k.cyl(0.075, 4.5, Vector3(x, 1.8, z), "paint_dark", Vector3.ZERO, 10, 0.01)
		k.box(Vector3(0.08, 0.08, 1.1), Vector3(x, 4.0, z + arm * 0.5), "paint_dark", 0.01)
		k.box(Vector3(0.36, 0.16, 0.5), Vector3(x, 3.92, z + arm * 1.05), "paint_dark", 0.03)
		k.box(Vector3(0.3, 0.02, 0.42), Vector3(x, 3.83, z + arm * 1.05), "glass", 0.0)
		var b: Props.Beacon = s.add_beacon(s._sl(Transform3D(Basis.IDENTITY, Vector3(x, 3.78, z + arm * 1.05))).origin, WARM, "steady", 1.0,
			{"energy": 1.4 if int(x) % 2 == 0 else 0.0, "reach": 11.0, "halo": 1.8, "power": 4.0, "lens": 0.1})
		b.set_on(false); s._posts.append(b)
	s.add_kit(k, s._grid(), false, false, 260.0).name = "lamp_posts"

## Warm light in every window of a building with power, one mesh per building, drawn to 300 m.
static func _glow(s: Node) -> void:
	var mats := {}
	for bid: String in Plan.ORDER:
		var col := COOL if bid in ["power", "lab"] else WARM
		var key := col.to_html()
		if not mats.has(key):
			var g := Props.window_glow(Vector2.ONE, col, 1.5); mats[key] = g.material_override; g.free()
		var k := MeshKit.new()
		for wk: Vector4i in s.windows(bid):
			var c := Structure.face_center(wk); var n := Vector3(Structure.axis_vec(wk.w))
			var cells := Structure.face_cells(wk)
			if Plan.owner_of(cells[1]) == bid: n = -n                   # outward: away from the building's own cell
			var rot := Vector3(0, rad_to_deg(atan2(n.x, n.z)), 0)
			k.quad(Vector2(1.72, 1.22), c + Vector3(0, 0.1, 0) + n * 0.1, mats[key], rot)
		var m := k.node(false); m.visibility_range_end = SHOW_LIT; m.transform = s._grid(); m.visible = false; m.name = "glow_" + bid
		s.add_child(m); s._glow[bid] = m

## Growth and rubble scattered round the bases of the buildings and along the street: two MultiMeshes.
static func _growth(s: Node) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 7111
	var rubble: Array[Transform3D] = []; var life: Array[Transform3D] = []
	for bid: String in Plan.B:
		var lo: Vector3i = Plan.B[bid].lo; var hi: Vector3i = Plan.B[bid].hi
		var x0 := lo.x * C; var x1 := (hi.x + 1) * C; var z0 := lo.z * C; var z1 := (hi.z + 1) * C; var top := (hi.y + 1) * C
		var n := int((x1 - x0 + z1 - z0) * 1.1)
		for i in n:                                                   # sponges and anemones along the wall feet and the roof edge
			var edge := r.randi() % 4; var t := r.randf()
			var p := Vector3(lerpf(x0, x1, t), 0.0, z0 - 0.3) if edge == 0 else (Vector3(lerpf(x0, x1, t), 0.0, z1 + 0.3) if edge == 1 else Vector3(x0 - 0.3 if edge == 2 else x1 + 0.3, 0.0, lerpf(z0, z1, t)))
			var roof := r.randf() < 0.4
			p.y = top + 0.08 if roof else maxf(s.gy(p.x, p.z), -0.45)
			if roof: p = p.lerp(Vector3((x0 + x1) * 0.5, p.y, (z0 + z1) * 0.5), r.randf_range(0.05, 0.12))
			var sc := r.randf_range(0.5, 1.4)
			life.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.6, 1.5), sc)), p))
		for i in int(n * 0.4):
			var p2 := Vector3(r.randf_range(x0 - 1.5, x1 + 1.5), 0.0, r.randf_range(z0 - 1.5, z1 + 1.5))
			if p2.x > x0 and p2.x < x1 and p2.z > z0 and p2.z < z1: continue
			p2.y = s.gy(p2.x, p2.z)
			var sc2 := r.randf_range(0.4, 1.3)
			rubble.append(Transform3D(Basis.from_euler(Vector3(r.randf() * 0.6, r.randf() * TAU, r.randf() * 0.6)).scaled(Vector3(sc2, sc2 * 0.7, sc2)), p2))
	for i in 60:                                                       # along the street kerbs
		var p3 := Vector3(r.randf_range(-6.0, 80.0), -0.42, STREET.x + 0.3 if r.randf() < 0.5 else STREET.y - 0.3)
		var sc3 := r.randf_range(0.4, 1.0)
		(life if i % 3 else rubble).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * sc3), p3))
	_multi(s, _sponge_mesh(), life, 110.0, "growth")
	_multi(s, _rubble_mesh(), rubble, 140.0, "rubble")

static func _multi(s: Node, mesh: Mesh, xfs: Array[Transform3D], far: float, name_: String) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = name_; mi.transform = s._grid()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = far
	s.add_child(mi)

static func _sponge_mesh() -> Mesh:
	var k := MeshKit.new()
	k.cyl(0.09, 0.32, Vector3(0, 0.16, 0), Mats.tint("paint_orange", Color(0.75, 0.42, 0.24)), Vector3.ZERO, 8, 0.03, 0.12)
	k.cyl(0.07, 0.24, Vector3(0.14, 0.12, 0.05), Mats.tint("paint_yellow", Color(0.78, 0.66, 0.34)), Vector3(0, 0, -12), 8, 0.03, 0.09)
	k.sphere(0.09, Vector3(-0.12, 0.06, -0.06), Mats.tint("paint_white", Color(0.86, 0.8, 0.74)), 8)
	return k.mesh()

static func _rubble_mesh() -> Mesh:
	var k := MeshKit.new()
	k.box(Vector3(0.5, 0.26, 0.38), Vector3(0, 0.12, 0), "concrete", 0.05, Vector3(6, 20, 4))
	k.box(Vector3(0.3, 0.18, 0.26), Vector3(0.34, 0.08, 0.12), "concrete", 0.04, Vector3(-10, 50, 0))
	k.box(Vector3(0.6, 0.03, 0.2), Vector3(-0.2, 0.26, 0.05), "rust", 0.005, Vector3(0, -30, 14))
	return k.mesh()
