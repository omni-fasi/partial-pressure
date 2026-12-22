extends RefCounted
## The south side of Haldane: the dry dock with the town tender still on its blocks under the gantry, and the dome greenhouse,
## its panes broken and the kelp inside grown out through them. Built in the town's structure frame.
const Plan := preload("res://world/sites/city/plan.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const KELP := preload("res://world/sites/city/kelp.gdshader")
const C := 2.5
const BASIN := Rect2(61.5, 31.0, 15.0, 19.0)     ## x, z, width, length of the dock floor
const DOME := Vector3(45.0, 0.0, 36.0)            ## greenhouse centre (y from the ground)
const DOME_R := 6.5
const INK := Color(0.07, 0.11, 0.2)
const BOAT := Vector3(69.0, 0.0, 40.0)            ## tender centre on the blocks (y from the dock floor)

## Adds to the town's own two kits (one collides, one is fine dressing), so the south side costs no extra draw calls.
static func build(s: Node, solid: MeshKit, fine: MeshKit) -> void:
	_dock(s, solid, fine)
	_tender(s, solid, fine)
	_dome(s, solid, fine)
	_kelp(s)

## Floor of the dock: level with the highest ground under it, so the mud never shows through the slab.
static func dock_floor(s: Node) -> float:
	var top := -INF
	for i in 5: for j in 5:
		top = maxf(top, s.gy(BASIN.position.x + BASIN.size.x * i / 4.0, BASIN.position.y + BASIN.size.y * j / 4.0))
	return top + 0.08

static func _dock(s: Node, k: MeshKit, f: MeshKit) -> void:
	var y := dock_floor(s); var r := BASIN
	var x0 := r.position.x; var x1 := r.end.x; var z0 := r.position.y; var z1 := r.end.y
	var low := INF
	for i in 5: for j in 5: low = minf(low, s.gy(x0 + r.size.x * i / 4.0, z0 + r.size.y * j / 4.0))
	var depth := y - (low - 0.6)
	k.box(Vector3(r.size.x + 1.6, depth, r.size.y + 0.8), Vector3((x0 + x1) * 0.5, y - depth * 0.5, (z0 + z1) * 0.5 - 0.4), "concrete", 0.06)
	# side walls and the head wall; the south end is open, its gate lies flat in the mud
	var wall := 1.8
	for x: float in [x0 - 0.5, x1 + 0.5]:
		k.box(Vector3(0.8, wall, r.size.y + 0.8), Vector3(x, y + wall * 0.5, (z0 + z1) * 0.5 - 0.4), "concrete", 0.05)
	k.box(Vector3(r.size.x + 1.8, wall, 0.8), Vector3((x0 + x1) * 0.5, y + wall * 0.5, z0 - 0.4), "concrete", 0.05)
	k.box(Vector3(r.size.x + 0.8, 0.5, 2.0), Vector3((x0 + x1) * 0.5 + 0.6, s.gy((x0 + x1) * 0.5, z1 + 1.6) + 0.25, z1 + 1.6), "rust", 0.04, Vector3(-8, 4, 3))
	# steps down from the head, bollards and a rail along the copings
	for i in 4: k.box(Vector3(1.4, 0.3, 0.45), Vector3(x0 + 1.2, y + wall - 0.15 - i * 0.45, z0 + 0.3 + i * 0.45), "concrete", 0.03)
	for x: float in [x0 - 0.5, x1 + 0.5]:
		for z: float in [z0 + 3.0, z0 + 10.0, z0 + 17.0]:
			f.cyl(0.18, 0.5, Vector3(x, y + wall + 0.25, z), "paint_yellow", Vector3.ZERO, 12, 0.03)
		f.box(Vector3(0.06, 0.06, r.size.y), Vector3(x, y + wall + 0.9, (z0 + z1) * 0.5), "paint_yellow", 0.005)
		var z := z0 + 0.5
		while z < z1: f.box(Vector3(0.05, 0.9, 0.05), Vector3(x, y + wall + 0.45, z), "paint_yellow", 0.005); z += 2.2
	# keel blocks down the middle, hazard paint on the coping, the dock's name on the head wall
	var z2 := z0 + 3.5
	while z2 < z1 - 3.0:
		k.box(Vector3(0.9, 0.7, 0.6), Vector3(BOAT.x, y + 0.35, z2), Mats.tint("insulation", Color(0.4, 0.33, 0.24)), 0.03); z2 += 2.0
	for x: float in [x0 - 0.5, x1 + 0.5]: f.box(Vector3(0.82, 0.02, r.size.y + 0.8), Vector3(x, y + wall + 0.01, (z0 + z1) * 0.5 - 0.4), "hazard", 0.0)
	f.box(Vector3(5.0, 0.7, 0.04), Vector3((x0 + x1) * 0.5, y + wall - 0.5, z0 + 0.02), "paint_white", 0.01)
	DevKit.text(f, "DRY DOCK 1   KEEP CLEAR", Vector3((x0 + x1) * 0.5, y + wall - 0.5, z0 + 0.045), Vector3.ZERO, 0.28, INK)
	# the gantry: a leg each side on rails, a box beam across, the hoist block hanging
	var gz := z0 + 9.0; var top := y + wall + 7.5
	for x: float in [x0 - 0.5, x1 + 0.5]:
		for dz: float in [-1.2, 1.2]:
			k.box(Vector3(0.35, top - y - wall, 0.35), Vector3(x, (top + y + wall) * 0.5, gz + dz), "paint_yellow", 0.02, Vector3(dz * 5.0, 0, 0))
		k.box(Vector3(0.6, 0.5, 3.2), Vector3(x, y + wall + 0.25, gz), "paint_dark", 0.03)
	k.box(Vector3(r.size.x + 1.6, 0.8, 0.9), Vector3((x0 + x1) * 0.5, top, gz), "paint_yellow", 0.03)
	f.box(Vector3(0.7, 0.6, 1.1), Vector3(BOAT.x + 1.5, top - 0.7, gz), "paint_dark", 0.03)
	f.cyl(0.015, top - y - 4.0, Vector3(BOAT.x + 1.5, (top + y + 4.0) * 0.5 - 0.7, gz), "steel_dark", Vector3.ZERO, 4, 0.0)
	f.box(Vector3(0.3, 0.45, 0.2), Vector3(BOAT.x + 1.5, y + 4.0, gz), "paint_yellow", 0.02)
	DevKit.text(f, "SWL 12 T", Vector3((x0 + x1) * 0.5, top, gz - 0.46), Vector3(0, 180, 0), 0.4, INK)
	DevKit.text(f, "SWL 12 T", Vector3((x0 + x1) * 0.5, top, gz + 0.46), Vector3.ZERO, 0.4, INK)

## The town tender: a two-man yellow sub on its blocks, listing, a hull plate stove in. Her cabin is a hollow you can reach into.
static func _tender(s: Node, k: MeshKit, f: MeshKit) -> void:
	var y := dock_floor(s) + 0.7 + 1.05
	k.xf = Transform3D(Basis.from_euler(Vector3(0.0, 0.03, deg_to_rad(-11.0))), Vector3(BOAT.x, y, BOAT.z))
	k.capsule(1.05, 7.0, Vector3.ZERO, "paint_yellow", Vector3(90, 0, 0), 20)
	k.box(Vector3(1.0, 1.0, 1.8), Vector3(0, 1.2, -0.6), "paint_yellow", 0.25)
	k.cyl(0.42, 0.12, Vector3(0, 1.75, -0.6), "steel", Vector3.ZERO, 16, 0.02)
	for z: float in [1.2, 2.2]: k.cyl(0.18, 0.08, Vector3(0.98, 0.2, z), "glass_dark", Vector3(0, 0, 90), 14, 0.01)
	k.sphere(0.5, Vector3(0, -0.05, 3.3), "glass_dark", 14)
	k.pipe_ring(0.62, 0.55, 0.5, Vector3(0, 0, -3.75), "paint_dark", Vector3(90, 0, 0), 20)
	k.box(Vector3(0.05, 0.9, 0.5), Vector3(0, 0, -3.7), "paint_dark", 0.01)
	k.box(Vector3(2.6, 0.06, 0.5), Vector3(0, -0.9, -2.6), "paint_dark", 0.01)
	k.box(Vector3(0.5, 0.25, 4.0), Vector3(0, -1.0, 0), "steel_dark", 0.03)
	k.box(Vector3(1.0, 0.8, 0.06), Vector3(-0.95, 0.1, 0.2), "rust", 0.01, Vector3(0, 70, 8))              # the stove-in plate
	k.xf = Transform3D.IDENTITY
	f.xf = Transform3D(Basis.from_euler(Vector3(0.0, 0.03, deg_to_rad(-11.0))), Vector3(BOAT.x, y, BOAT.z))
	DevKit.text(f, "LASS", Vector3(1.06, 0.45, 0.0), Vector3(0, 90, 0), 0.4, INK)
	DevKit.text(f, "HALDANE", Vector3(1.06, 0.05, 0.0), Vector3(0, 90, 0), 0.18, INK)
	f.box(Vector3(0.12, 0.6, 0.12), Vector3(0, 2.1, -0.2), "steel_dark", 0.01)
	f.sphere(0.07, Vector3(0, 2.45, -0.2), Mats.tint("glass", Color(0.9, 0.3, 0.2)), 8)
	f.xf = Transform3D.IDENTITY

## The greenhouse: a ring wall, a ribbed dome of glass with half its panes gone, planting beds, a porch to the street.
static func _dome(s: Node, k: MeshKit, f: MeshKit) -> void:
	var gy: float = s.gy(DOME.x, DOME.z)
	var base := gy + 0.6
	var c := Vector3(DOME.x, base, DOME.z)
	k.pipe_ring(DOME_R + 0.3, DOME_R - 0.2, 1.2, c + Vector3(0, -0.3, 0), "concrete", Vector3.ZERO, 32)
	var ribs := 14; var rings := 5
	for i in ribs:
		var a := TAU * i / ribs
		var pts := PackedVector3Array()
		for j in 9:
			var e := PI * 0.5 * j / 8.0
			pts.append(c + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * DOME_R)
		f.tube(pts, 0.06, "paint_white", 6, 0.0)
	for j in range(1, rings):
		var e := PI * 0.5 * j / rings
		f.ring(DOME_R * cos(e), 0.05, c + Vector3(0, DOME_R * sin(e), 0), "paint_white", Vector3.ZERO, 40, 6)
	# glass panes, one per rib bay and ring, some missing where the kelp got out
	var r := RandomNumberGenerator.new(); r.seed = 1974
	for i in ribs:
		for j in rings - 1:
			if r.randf() < 0.42: continue
			var a := TAU * (i + 0.5) / ribs; var e := PI * 0.5 * (j + 0.5) / rings
			var n := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
			var w := TAU * DOME_R * cos(e) / ribs * 0.94; var h := PI * 0.5 * DOME_R / rings * 0.94
			var b := Basis.looking_at(-n, Vector3.UP)
			var mid := c + n * (DOME_R - 0.02)
			f.xf = Transform3D(b, mid)
			f.quad(Vector2(w, h), Vector3.ZERO, "glass", Vector3(0, 180, 0))
			f.quad(Vector2(w, h), Vector3.ZERO, "glass")
			f.xf = Transform3D.IDENTITY
	# planting beds and a path; the porch towards the street with its board
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var p := c + Vector3(cos(a), 0, sin(a)) * 3.3
		k.box(Vector3(2.6, 0.5, 1.2), Vector3(p.x, gy + 0.25, p.z), "concrete", 0.04, Vector3(0, rad_to_deg(-a) + 90.0, 0))
		k.box(Vector3(2.4, 0.06, 1.0), Vector3(p.x, gy + 0.5, p.z), Mats.tint("concrete", Color(0.28, 0.24, 0.18)), 0.0, Vector3(0, rad_to_deg(-a) + 90.0, 0))
	var porch := c + Vector3(0, 0, -DOME_R - 0.8)
	k.box(Vector3(2.4, 2.6, 2.0), Vector3(porch.x, gy + 1.3, porch.z), "paint_white", 0.05)
	k.box(Vector3(1.2, 2.0, 2.05), Vector3(porch.x, gy + 1.0, porch.z), "glass_dark", 0.02)
	f.box(Vector3(2.6, 0.5, 0.05), Vector3(porch.x, gy + 3.0, porch.z - 1.02), "paint_white", 0.01)
	DevKit.text(f, "GREENHOUSE", Vector3(porch.x, gy + 3.0, porch.z - 1.05), Vector3(0, 180, 0), 0.26, INK)

## Kelp, grown wild: fronds inside the dome and through the broken panes, swaying on their own time.
static func _kelp(s: Node) -> void:
	var gy: float = s.gy(DOME.x, DOME.z)
	var mat := ShaderMaterial.new(); mat.shader = KELP
	var k := MeshKit.new()
	k.cyl(0.03, 6.0, Vector3(0, 3.0, 0), mat, Vector3.ZERO, 5, 0.0)
	for i in 14:                                                                 # long narrow blades that trail up and out
		var y := 0.7 + i * 0.38
		var side := 1.0 if i % 2 else -1.0
		var long := 1.5 - i * 0.05
		k.box(Vector3(0.2, long, 0.008), Vector3(side * long * 0.17, y + long * 0.47, 0), mat, 0.0, Vector3(0, i * 53.0, -side * 20.0))
	var r := RandomNumberGenerator.new(); r.seed = 4417
	var xfs: Array[Transform3D] = []
	for i in 70:
		var a := r.randf() * TAU; var d := sqrt(r.randf()) * (DOME_R - 0.6)
		if i >= 52: d = DOME_R + r.randf_range(0.5, 4.0)                     # some got out
		var p := Vector3(DOME.x + cos(a) * d, gy + (0.55 if d < DOME_R else 0.0), DOME.z + sin(a) * d)
		if d >= DOME_R: p.y = s.gy(p.x, p.z)
		var sc := r.randf_range(0.55, 1.15) if d < DOME_R else r.randf_range(0.35, 0.8)
		xfs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.0, sc, 1.0)), p))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = k.mesh(); mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "kelp"; mi.transform = s._grid()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 120.0
	s.add_child(mi)

## The tender's chart locker, a heavy crate on the dock floor if that kind of crate exists, scrap by the gate.
static func props(s: Node) -> void:
	var y := dock_floor(s)
	s.add_loot("city_tender", "Tender's chart locker", s._sl(Transform3D(Basis(Vector3.UP, 0.2), Vector3(BOAT.x + 1.6, y, BOAT.z + 2.4))), {"electronics": 1, "data_tape": 1, "flare": 2}, "case")
	s.add_scrap("city_dock_scrap", s._sl(Transform3D(Basis(Vector3.UP, 1.1), Vector3(BASIN.position.x + 2.0, y, BASIN.end.y - 2.5))), 5, 0)
	var hc: Variant = load("res://world/finds/heavy_crate.gd") if ResourceLoader.exists("res://world/finds/heavy_crate.gd") else null
	if hc == null or not (hc as Script).can_instantiate(): return
	var spots := [[Vector3(BASIN.position.x + 3.0, y, BASIN.position.y + 6.0), {"copper_wire": 8, "mechanical_parts": 2, "data_tape": 1}, "city_crate_dock", "Northline stores crate"],
		[Vector3(DOME.x + DOME_R + 3.0, 0.0, DOME.z + 2.0), {"polymer": 4, "glass": 3, "steel_plate": 4, "data_tape": 1}, "city_crate_dome", "Greenhouse supply crate"]]
	for sp: Array in spots:
		var p: Vector3 = sp[0]
		if p.y == 0.0: p.y = s.gy(p.x, p.z)
		var w: Vector3 = s.grid_to_world(p)
		hc.call("place", s, w, sp[1], sp[2], sp[3])
