extends RefCounted
## The dry dock with the town tender LASS rusting through on her blocks under the gantry, and the greenhouse: a dome of ribs with
## most of its glass gone, its beds full of dead stalks and whatever settled there since. Built in the town's frame.
const Plan := preload("res://world/sites/city/plan.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const Ground := preload("res://world/sites/city/ground.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const Slim := preload("res://world/sites/city/slim.gd")
const SWAY := preload("res://world/sites/city/sway.gdshader")
const DOME_R := 6.5
const WALL := 1.8
const INK := Color(0.05, 0.055, 0.06, 0.8)
const FADED := Color(0.62, 0.60, 0.52, 0.5)

static func build(s: Node, land: Ground, solid: Kit, fine: Kit) -> void:
	_dock(s, land, solid, fine)
	_tender(s, solid, fine)
	_dome(s, land, solid, fine)
	_stalks(s, land)

## Floor of the dock: level with the highest ground under it, so the mud never shows through the slab.
static func dock_floor(s: Node) -> float:
	var top := -INF; var b: Rect2 = s.plan.basin()
	for i in 5: for j in 5: top = maxf(top, s.gy(b.position.x + b.size.x * i / 4.0, b.position.y + b.size.y * j / 4.0))
	return top + 0.08
static func boat(s: Node) -> Vector3: var b: Rect2 = s.plan.basin(); return Vector3(b.position.x + 7.5, dock_floor(s), b.position.y + 9.0)
static func silt_at(s: Node, x: float, z: float) -> float:          ## how deep the dock has filled, m over its floor
	var b: Rect2 = s.plan.basin(); var u := (x - b.get_center().x) / b.size.x; var v := (z - b.get_center().y) / b.size.y; var flow: Vector2 = s.plan.flow
	return maxf(0.02, 0.32 + 1.15 * maxf(0.0, u * flow.x + v * flow.y) + 0.12 * sin(x * 0.9 + z * 0.5) + 0.08 * sin(z * 1.7))

static func _dock(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var y := dock_floor(s); var b: Rect2 = s.plan.basin(); var r: RandomNumberGenerator = s.plan.rng("dock"); var x0 := b.position.x; var x1 := b.end.x; var z0 := b.position.y; var z1 := b.end.y; var low := INF
	for i in 5: for j in 5: low = minf(low, s.gy(x0 + b.size.x * i / 4.0, z0 + b.size.y * j / 4.0))
	var depth := y - (low - 0.6)
	k.box(Vector3(b.size.x + 1.6, depth, b.size.y + 0.8), Vector3((x0 + x1) * 0.5, y - depth * 0.5, (z0 + z1) * 0.5 - 0.4), "concrete", 0.06)
	for x: float in [x0 - 0.5, x1 + 0.5]: k.box(Vector3(0.8, WALL, b.size.y + 0.8), Vector3(x, y + WALL * 0.5, (z0 + z1) * 0.5 - 0.4), "concrete", 0.10)
	k.box(Vector3(b.size.x + 1.8, WALL, 0.8), Vector3((x0 + x1) * 0.5, y + WALL * 0.5, z0 - 0.4), "concrete", 0.10)
	k.put(land.stand((x0 + x1) * 0.5 + 0.6, z1 + 1.8, 0.07, 1.0, 0.12), func() -> void: k.box(Vector3(b.size.x + 0.8, 0.5, 2.0), Vector3.ZERO, "rust", 0.04))
	var rows: Array = []                                            # the silt that has filled it, deepest where the current drops it
	for j in 14:
		var row := PackedVector3Array(); var z := lerpf(z0, z1, j / 13.0)
		for i in 11: var x := lerpf(x0 - 0.1, x1 + 0.1, i / 10.0); row.append(Vector3(x, y + silt_at(s, x, z), z))
		rows.append(row)
	Look._mud(k, rows)
	for x: float in [x0 - 0.5, x1 + 0.5]:                           # bollards, what is left of the rail
		for z: float in [z0 + 3.0, z0 + 10.0, z0 + 17.0]: f.cyl(0.18, 0.5, Vector3(x, y + WALL + 0.25, z), "paint_yellow", Vector3.ZERO, 10, 0.03)
		var z := z0 + 0.5
		while z < z1 - 2.0:
			var lean := r.randf_range(-0.9, 0.9) if r.randf() < 0.5 else 0.0; var a := Vector3(x, y + WALL, z); var t := a + Vector3(sin(lean), cos(lean), 0) * 0.9
			if r.randf() < 0.55: f.bar(a, t, 0.025, "paint_yellow", 4); f.bar(t, Vector3(x, y + WALL + r.randf_range(0.1, 0.9), z + 2.1), 0.025, "paint_yellow", 4)
			z += 2.2
	for i in 3: s.perches.append([Vector3(x0 - 0.5, y + WALL, z0 + 2.0 + i * 6.0), Vector3.UP]); s.perches.append([Vector3(x1 + 0.5, y + WALL, z0 + 4.0 + i * 5.0), Vector3.UP])
	DevKit.text(f, "DOCK 1", Vector3((x0 + x1) * 0.5 - 2.0, y + WALL - 0.45, z0 + 0.02), Vector3.ZERO, 0.6, FADED)
	# the gantry: one side of legs gave way, the beam came down with that end across the wall
	var gz := z0 + 9.0; var top := y + WALL + 7.2; var down := s.plan.blast.x >= 0.0 as bool; var xa := x0 - 0.5 if down else x1 + 0.5; var xb := x1 + 0.5 if down else x0 - 0.5
	for dz: float in [-1.0, 1.0]:
		k.bar(Vector3(xa, y + WALL, gz + dz * 1.7), Vector3(xa, top, gz + dz * 0.5), 0.19, "paint_yellow", 6)
		k.bar(Vector3(xb, y + WALL, gz + dz * 1.7), Vector3(xb + signf(xb - xa) * 0.9, y + WALL + 2.7, gz + dz * 1.2 + 0.6), 0.19, "paint_yellow", 6)
	for z: float in [y + WALL + 2.4, y + WALL + 4.8]: f.bar(Vector3(xa, z, gz - 1.0), Vector3(xa, z + 0.3, gz + 1.0), 0.06, "steel_dark", 5)
	var a := Vector3(xa + signf(xa - xb) * 0.4, top + 0.1, gz); var e := Vector3(xb + signf(xb - xa) * 1.6, y + WALL + 1.9, gz + 0.9); var dir := (e - a).normalized()
	k.put(Transform3D(Basis(dir, Vector3.BACK.cross(dir).normalized(), dir.cross(Vector3.BACK.cross(dir).normalized())), (a + e) * 0.5), func() -> void:
		k.box(Vector3(a.distance_to(e), 0.14, 0.8), Vector3(0, 0.38, 0), "paint_yellow", 0.02); k.box(Vector3(a.distance_to(e), 0.14, 0.8), Vector3(0, -0.38, 0), "paint_yellow", 0.02); k.box(Vector3(a.distance_to(e), 0.7, 0.08), Vector3.ZERO, "paint_yellow", 0.0)
		for i in 8: f.put(k.xf, func() -> void: f.box(Vector3(0.05, 0.66, 0.7), Vector3((i - 3.5) * 1.9, 0, 0), "paint_yellow", 0.0)))
	var h := a.lerp(e, 0.3); f.bar(h, h + Vector3(0, -3.4, 0.2), 0.02, "steel_dark", 4); k.box(Vector3(0.4, 0.55, 0.25), h + Vector3(0, -3.6, 0.2), "paint_yellow", 0.03)

## LASS, a two-man boat: rolled off her blocks, one side stove in, ribs showing, her nose dome gone.
static func _tender(s: Node, k: Kit, f: Kit) -> void:
	var o := boat(s); var y := o.y; var r: RandomNumberGenerator = s.plan.rng("tender")
	for i in 5: k.box(Vector3(0.9, 0.62, 0.55), Vector3(o.x + r.randf_range(-0.25, 0.25), y + 0.31, o.z - 4.5 + i * 2.2), "wood", 0.03, Vector3(0, r.randf_range(-14, 14), 0))
	var t := Transform3D(Basis.from_euler(Vector3(-0.09, 0.10, 0.42)) * Basis(Vector3.UP, PI * 0.5), Vector3(o.x - 0.35, y + 1.42, o.z))
	var shape := func(v: float, a: float) -> float: return (0.55 + 0.45 * pow(clampf(v * 3.2, 0.0, 1.0), 0.6)) * (1.0 - 0.30 * exp(-pow((v - 0.45) * 5.0, 2.0) - pow(sin((a - 1.15) * 0.5) * 3.2, 2.0)))
	var hole := func(i: int, j: int) -> bool: return (i in [5, 6, 7] and j in [6, 7, 8] and not (i == 7 and j == 8)) or (i in [2, 9] and j == 9) or (i == 10 and j in [4, 5])
	k.put(t, func() -> void:
		Yard.tube_hull(k, 8.2, 1.15, 13, 16, shape, hole, "paint_yellow", "steel_dark", false)
		for x: float in [-0.5, 0.15, 0.8, 1.4]:                      # frames, bare in the hole
			var p := PackedVector3Array(); for j in 9: var a := 0.2 + j * 0.27; p.append(Vector3(x, sin(a) * 1.02, cos(a) * 1.02))
			k.tube(p, 0.035, "rust", 4, 0.0)
		k.box(Vector3(1.7, 1.0, 0.95), Vector3(0.7, 1.45, 0), "paint_yellow", 0.22); k.cyl(0.42, 0.10, Vector3(0.7, 2.0, 0), "steel", Vector3.ZERO, 14, 0.02); k.cyl(0.42, 0.07, Vector3(1.3, 2.25, 0.1), "steel", Vector3(0, 0, -68), 14, 0.02)
		k.pipe_ring(0.62, 0.55, 0.45, Vector3(-4.35, 0, 0), "paint_dark", Vector3(0, 0, 90), 16)
		k.box(Vector3(0.6, 0.06, 2.4), Vector3(-2.8, -0.75, 0), "paint_dark", 0.01, Vector3(12, 0, 0)); k.box(Vector3(4.0, 0.25, 0.45), Vector3(0, -1.08, 0), "steel_dark", 0.03)
		f.put(k.xf, func() -> void:
			DevKit.text(f, "LASS", Vector3(2.35, 0.35, 1.13), Vector3(0, 0, 0), 0.42, FADED); DevKit.text(f, "LASS", Vector3(1.6, 0.35, -1.18), Vector3(0, 180, 0), 0.42, FADED)
			for i in 4: f.sag(Vector3(0.0 + i * 0.4, 0.5, 0.75), Vector3(0.1 + i * 0.35, -0.5 - 0.2 * (i % 2), 1.35), 0.1, 0.014, "rubber", 4)))
	for i in 9: s.perches.append([t * Vector3(r.randf_range(-3.4, 3.2), 1.05, r.randf_range(-0.35, 0.2)), t.basis.y])
	k.put(Transform3D(Basis.from_euler(Vector3(0.1, 0.5, 0.2)), Vector3(o.x + 2.6, y + silt_at(s, o.x + 2.6, o.z - 0.5) + 0.12, o.z - 0.5)), func() -> void: Look._bent(k, r, 1.9, 1.3, 0.5, "paint_yellow"))

## The greenhouse. The gas wave went over it: panes out, a third of the ribs folded in on the side it came from.
static func _dome(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("dome"); var c2: Vector2 = plan.dome; var top := -INF; var low := INF
	for i in 12: var a := TAU * i / 12.0; var g: float = s.gy(c2.x + cos(a) * DOME_R, c2.y + sin(a) * DOME_R); top = maxf(top, g); low = minf(low, g)
	var c := Vector3(c2.x, top + 0.45, c2.y); var ribs := 14; var hit := (Vector2(65.0, 8.5) - c2).angle(); var gate := int(r.randi_range(0, ribs - 1))
	for i in ribs:                                                  # the ring wall, open at the way in
		if i == gate: continue
		var a0 := TAU * i / ribs; var a1 := TAU * (i + 1) / ribs; var m := (a0 + a1) * 0.5; var h := c.y - low + 0.6
		k.box(Vector3(TAU * DOME_R / ribs + 0.12, h, 0.45), Vector3(c.x + cos(m) * DOME_R, c.y - h * 0.5, c.z + sin(m) * DOME_R), "concrete", 0.05, Vector3(0, -rad_to_deg(m) + 90.0, 0))
	var bend := func(i: int) -> float: return pow(maxf(0.0, cos(TAU * i / ribs - hit)), 2.0)
	var node_ := func(i: int, e: float) -> Vector3:
		var a := TAU * i / ribs; var q: float = bend.call(i) * 0.75; var out := cos(e) * (1.0 - q * sin(e) * 0.75); return c + Vector3(cos(a) * out, sin(e) * (1.0 - q * 0.62), sin(a) * out) * DOME_R
	for i in ribs:
		var stop := 9 if bend.call(i) < 0.25 else r.randi_range(4, 7); var p := PackedVector3Array()
		for j in stop: p.append(node_.call(i, PI * 0.5 * j / 8.0))
		k.tube(p, 0.07, "paint_white", 5, 0.0)
		for j in range(1, 5):
			if r.randf() < 0.22 + 0.5 * bend.call(i): continue
			f.bar(node_.call(i, PI * 0.1 * j), node_.call((i + 1) % ribs, PI * 0.1 * j), 0.045, "paint_white", 5)
		for j in 4:                                                  # panes: a few whole and furred over, a few teeth in the frames
			if r.randf() > 0.30 - 0.3 * bend.call(i): continue
			var q := [node_.call(i, PI * 0.1 * j + 0.03), node_.call((i + 1) % ribs, PI * 0.1 * j + 0.03), node_.call((i + 1) % ribs, PI * 0.1 * (j + 1) - 0.03), node_.call(i, PI * 0.1 * (j + 1) - 0.03)]
			var cut := r.randf_range(0.35, 1.0); f.sheet([PackedVector3Array([q[0], q[1]]), PackedVector3Array([(q[0] as Vector3).lerp(q[3], cut), (q[1] as Vector3).lerp(q[2], cut * r.randf_range(0.5, 1.0))])], "#4f5a50:2")
	for i in 12: var a := hit + r.randfn(PI, 0.8); var d := r.randf_range(1.0, 5.2); f.put(Transform3D(Basis(Vector3.UP, r.randf() * TAU), land.on(c.x + cos(a) * d, c.z + sin(a) * d, 0.05)), func() -> void: f.sheet([PackedVector3Array([Vector3(-0.3, 0, -0.2), Vector3(0.2, 0.03, -0.3)]), PackedVector3Array([Vector3(-0.1, 0.02, 0.35), Vector3(0.3, 0.05, 0.1)])], "#4f5a50:2"))
	for i in 3:                                                     # beds, one heaved up
		var a := TAU * i / 3.0 + 0.4; var p := Vector2(c.x + cos(a) * 3.3, c.z + sin(a) * 3.3)
		k.put(Transform3D(Basis.from_euler(Vector3(0.22 if i == 1 else 0.0, -a + PI * 0.5, 0.12 if i == 1 else 0.0)), land.on(p.x, p.y, 0.12)), func() -> void: k.box(Vector3(2.6, 0.6, 1.2), Vector3.ZERO, "concrete", 0.05); k.box(Vector3(2.3, 0.08, 0.95), Vector3(0, 0.29, 0), "#4a4234:2", 0.03))
		for j in 5: s.perches.append([land.on(p.x + r.randf_range(-0.8, 0.8), p.y + r.randf_range(-0.4, 0.4), 0.45), Vector3.UP])
	var ga := TAU * (gate + 0.5) / ribs; var gp := Vector2(c.x + cos(ga) * (DOME_R + 1.3), c.z + sin(ga) * (DOME_R + 1.3))      # the porch frame, lying over
	f.put(land.stand(gp.x, gp.y, -ga + PI * 0.5, 0.8), func() -> void:
		for sx: float in [-0.8, 0.8]: f.bar(Vector3(sx, -0.2, 0), Vector3(sx + 0.35, 2.2, 0.5), 0.05, "paint_white")
		f.box(Vector3(2.4, 0.42, 0.04), Vector3(0.35, 2.1, 0.55), "sign", 0.01, Vector3(12, 0, -9)); DevKit.text(f, "GREENHOUSE", Vector3(0.35, 2.1, 0.58), Vector3(12, 0, -9), 0.24, INK))

## What stood in the beds, dead and bare, still nodding; a few got as far as the seabed outside.
static func _stalks(s: Node, land: Ground) -> void:
	var r: RandomNumberGenerator = s.plan.rng("stalks"); var c: Vector2 = s.plan.dome; var xfs: Array[Transform3D] = []
	for i in 46:
		var b := i % 3; var a := TAU * b / 3.0 + 0.4; var p := c + Vector2(cos(a), sin(a)) * 3.3 + Vector2(r.randf_range(-1.1, 1.1), r.randf_range(-0.5, 0.5)).rotated(a + PI * 0.5)
		if i > 34: p = c + Vector2.from_angle(r.randf() * TAU) * r.randf_range(1.0, 5.5)
		xfs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).rotated(Vector3.RIGHT, r.randf_range(-0.25, 0.25)).scaled(Vector3(1, r.randf_range(0.7, 2.4), 1)), land.on(p.x, p.y, 0.35 if i <= 34 else 0.0)))
	var mat := ShaderMaterial.new(); mat.shader = SWAY; mat.set_shader_parameter("flow", s.flow_world); mat.set_shader_parameter("lean", 0.16)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_material(mat); var strip := func(p: Vector3, q: Vector3, w: float, e: float, col: Color) -> void:
		var d := (q - p).normalized(); var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK).normalized()
		for v: Vector3 in [u, d.cross(u)]:
			for x: Vector3 in [p - v * w, p + v * w, q + v * e, p - v * w, q + v * e, q - v * e]: st.set_color(col); st.set_normal(d.cross(v)); st.add_vertex(x)
	var last := Vector3.ZERO
	for i in 7: var q := Vector3(sin(i * 1.7) * 0.05, (i + 1) / 7.0, cos(i * 2.3) * 0.05); strip.call(last, q, 0.018, 0.016, Color("#3c3322")); last = q
	for i in 9: var y := 0.25 + i * 0.08; var a := i * 2.4; strip.call(Vector3(0, y, 0), Vector3(cos(a) * 0.22, y - 0.05 + 0.03 * (i % 3), sin(a) * 0.22), 0.012, 0.03, Color("#5a4c33")); strip.call(Vector3(cos(a) * 0.22, y - 0.05 + 0.03 * (i % 3), sin(a) * 0.22), Vector3(cos(a) * 0.27, y - 0.17, sin(a) * 0.27), 0.03, 0.004, Color("#4a4030"))
	Growth.multi(s, st.commit(), xfs, 60.0, "stalks")

const Look := preload("res://world/sites/city/look.gd")
const Yard := preload("res://world/sites/city/yard.gd")
const Growth := preload("res://world/sites/city/growth.gd")

## The tender's chart locker, scrap by the gate, and two heavy crates if that kind of crate exists.
static func props(s: Node) -> void:
	var o := boat(s); var b: Rect2 = s.plan.basin(); var land: Ground = s.land; var r: RandomNumberGenerator = s.plan.rng("dock props")
	var on := func(x: float, z: float) -> Vector3: return Vector3(x, o.y + silt_at(s, x, z) - 0.05, z)
	s.add_loot("city_tender", "Tender's chart locker", s._sl(Transform3D(Basis(Vector3.UP, r.randf() * TAU), on.call(o.x + r.randf_range(2.2, 3.4), o.z + r.randf_range(1.6, 4.0)))), {"electronics": 1, "data_tape": 1, "flare": 2}, "case")
	s.add_scrap("city_dock_scrap", s._sl(Transform3D(Basis(Vector3.UP, 1.1), on.call(b.position.x + 2.0, b.end.y - 2.5))), 5, 0)
	var hc: Variant = load("res://world/finds/heavy_crate.gd") if ResourceLoader.exists("res://world/finds/heavy_crate.gd") else null
	if hc == null or not (hc as Script).can_instantiate(): return
	var side := 1.0 if s.plan.dome.x < 40.0 else -1.0
	var spots := [[on.call(b.position.x + 3.0, b.position.y + 5.0), {"copper_wire": 8, "mechanical_parts": 2, "data_tape": 1}, "city_crate_dock", "Northline stores crate"],
		[land.on(s.plan.dome.x + side * (DOME_R + 3.0), s.plan.dome.y + 2.0), {"polymer": 4, "glass": 3, "steel_plate": 4, "data_tape": 1}, "city_crate_dome", "Greenhouse supply crate"]]
	for sp: Array in spots: Slim.reach(hc.call("place", s, s.grid_to_world(sp[0]), sp[1], sp[2], sp[3]), 40.0, true)
