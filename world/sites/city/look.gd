extends RefCounted
## Haldane from the outside: modules on legs over the silt, the rigging divers moved along (hand lines, umbilicals, pipe runs on low
## trestles, tool sleds, bottle racks, mooring blocks), what the blowout did, and what has grown since. Nobody ever walked or
## drove here. Built in the town's frame (cells of 2.5 m, y 0 the tube's floor) into one mesh that collides, one that does not, the
## drifts, and MultiMeshes for whatever repeats. Heights always come from ground.gd.
const Plan := preload("res://world/sites/city/plan.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const Ground := preload("res://world/sites/city/ground.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const Dock := preload("res://world/sites/city/dock.gd")
const Yard := preload("res://world/sites/city/yard.gd")
const Lamps := preload("res://world/sites/city/lamps.gd")
const Props := preload("res://world/sites/props.gd")
const SKY := preload("res://world/sites/city/sky.gdshader")
const MIST := preload("res://world/sites/city/mist.gdshader")
const C := 2.5
const INK := Color(0.05, 0.055, 0.06, 0.85)
const FADED := Color(0.62, 0.60, 0.52, 0.62)       ## stencils on the hull
const SHOW := 300.0                                ## m: the town draws this far
const WARM_POWER := 0.035                         ## the lamps are what shows, not the sky
const COLD_POWER := 0.09
const MIST_POWER := 0.16
const MIST_WARM := 0.03

static func build(s: Node) -> void:
	var g: Transform3D = s._grid(); var land: Ground = s.land
	var solid := Kit.new(); var fine := Kit.new()
	for bid: String in Plan.ORDER: _module(s, land, bid, solid, fine)
	_stack(s, land, solid, fine)
	_bore(s, land, solid, fine)
	_tube(s, land, solid, fine)
	Yard.build(s, land, solid, fine)
	Dock.build(s, land, solid, fine)
	s.add_kit(solid, g, true, true, SHOW).name = "town_solid"
	s.add_kit(fine, g, false, false, 95.0).name = "town_fine"
	var drift := land.mesh()
	if drift.get_surface_count() > 0:
		var b: StaticBody3D = Props.body(drift, Defs.L_TERRAIN, null, SHOW, false); b.name = "drifts"; b.transform = g; s.add_child(b)
	Growth.build(s, land)
	Lamps.build(s, land)
	_sky(s)
	_mist(s, land)

# ---- modules -------------------------------------------------------------------------------------------------------------
## One module's outside: the skid frame it was lowered on, a landing at its way in, what is left of its railings and trays, its
## name in old stencil, cables hanging off the roof.
static func _module(s: Node, land: Ground, bid: String, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var b: Dictionary = plan.b[bid]; var o: Vector3 = plan.origin(bid); var r: RandomNumberGenerator = plan.rng("module " + bid)
	var sz := Vector3(b.size) * C; var x0 := o.x; var x1 := o.x + sz.x; var z0 := o.z; var z1 := o.z + sz.z; var top := o.y + sz.y; var y0 := o.y - 0.09
	for z: float in [z0 + 0.25, z1 - 0.25]: k.box(Vector3(sz.x + 0.5, 0.26, 0.2), Vector3((x0 + x1) * 0.5, y0 - 0.13, z), "paint_dark", 0.02)
	for i in int(b.size.x) + 1:
		if r.randf() < 0.8: f.box(Vector3(0.12, 0.16, sz.z - 0.3), Vector3(x0 + i * C, y0 - 0.1, (z0 + z1) * 0.5), "steel_dark", 0.0)
	# bracing between the legs where the ground drops away, some of it gone
	for e: Array in [[Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [Vector3(x0, 0, z1), Vector3(x1, 0, z1)], [Vector3(x0, 0, z0), Vector3(x0, 0, z1)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1)]]:
		var a: Vector3 = e[0]; var c: Vector3 = e[1]; var bays := int(a.distance_to(c) / 5.0 + 0.5)
		for i in bays:
			var p := a.lerp(c, float(i) / bays); var q := a.lerp(c, float(i + 1) / bays); var gp := land.at(p.x, p.z); var gq := land.at(q.x, q.z)
			if y0 - maxf(gp, gq) < 1.5 or r.randf() < 0.3: continue
			f.bar(Vector3(p.x, gp + 0.1, p.z), Vector3(q.x, y0 - 0.25, q.z), 0.035, "steel_dark")
			if r.randf() < 0.6: f.bar(Vector3(q.x, gq + 0.1, q.z), Vector3(p.x, y0 - 0.25, p.z), 0.035, "steel_dark")
			else: f.bar(Vector3(q.x, gq + 0.05, q.z), q.lerp(p, 0.55) + Vector3(0.3, land.at(p.x, p.z) + 0.15, 0.25), 0.035, "rust")
	_landing(land, plan, bid, r, k, f)
	# the roof: vent trunks, a railing with half its length gone, a tray that let go of the wall
	var y := top + 0.08
	for i in 2:
		var p := Vector3(lerpf(x0, x1, r.randf_range(0.12, 0.42) + i * 0.45), y, lerpf(z0, z1, r.randf_range(0.3, 0.7)))
		var over := r.randf() < 0.35
		k.put(Transform3D(Basis.from_euler(Vector3(1.35 if over else r.randf_range(-0.05, 0.05), r.randf() * TAU, 0.0)), p + Vector3(0, 0.25 if over else 0.0, 0)), func() -> void:
			k.cyl(0.24, 0.8, Vector3(0, 0.4, 0), "paint_grey", Vector3.ZERO, 10, 0.02); k.cyl(0.42, 0.14, Vector3(0, 0.86, 0), "paint_grey", Vector3.ZERO, 10, 0.03, 0.3))
	for side: float in [z0 + 0.2, z1 - 0.2]:
		var x := x0 + 0.2
		while x < x1 - 1.0:
			var n := x + 1.6; var lean := r.randf_range(-0.12, 0.12) if r.randf() < 0.6 else r.randf_range(-0.9, 0.9)
			if r.randf() < 0.5:
				var t0 := Vector3(x, y, side); var t1 := t0 + Vector3(0, cos(lean), sin(lean)) * 0.95; var t2 := Vector3(minf(n, x1 - 0.2), y, side) + Vector3(0, cos(lean), sin(lean)) * r.randf_range(0.4, 0.95)
				f.bar(t0, t1, 0.024, "paint_yellow", 5); f.bar(t1, t2, 0.024, "paint_yellow", 5)
				if r.randf() < 0.5: f.bar(t0.lerp(t1, 0.5), t2.lerp(Vector3(t2.x, y, side), 0.5), 0.018, "paint_yellow", 5)
			x = n
	var d: float = b.front[1].z; var zf := (z1 + 0.10) if d > 0 else (z0 - 0.10); var tx := x0 + 0.3
	while tx < x1 - 1.6:
		var l := minf(2.3, x1 - 0.2 - tx); var roll := r.randf()
		if roll < 0.45: f.box(Vector3(l, 0.05, 0.24), Vector3(tx + l * 0.5, top - 0.16, zf + d * 0.14), "grate", 0.0)
		elif roll < 0.75: f.box(Vector3(l, 0.05, 0.24), Vector3(tx + l * 0.44, top - 0.16 - l * 0.32, zf + d * 0.2), "grate", 0.0, Vector3(r.randf_range(-20, 20), 0, -42.0))
		tx += 2.4
	# cables off the roof edge, some to the ground, some just hanging
	for i in r.randi_range(3, 6):
		var hx := r.randf_range(x0 + 0.3, x1 - 0.3); var zz := zf if r.randf() < 0.7 else (z0 - 0.1 if d > 0 else z1 + 0.1); var out := signf(zz - (z0 + z1) * 0.5)
		if absf(hx - plan.door(bid)[0].x) < 0.9 and zz == zf: continue
		var a := Vector3(hx, top - 0.05, zz + out * 0.05); var len := r.randf_range(0.8, 2.6); var e := a + Vector3(r.randf_range(-0.5, 0.5), -len, out * r.randf_range(0.1, 0.5))
		var gnd := land.at(e.x, e.z) + 0.03
		if e.y < gnd: e.y = gnd
		f.sag(a, e, 0.12, r.randf_range(0.012, 0.03), "rubber", 5)
	# stencils: the name along the top where no window ring runs, a big number on a blank plate
	var rot := Vector3(0, 0 if d > 0 else 180, 0)
	DevKit.text(f, b.short, Vector3((x0 + x1) * 0.5 + r.randf_range(-1.0, 1.0), top - 0.42 if b.size.y > 1 else top - 0.36, zf - d * 0.0), rot, 0.34 if b.size.y == 1 else 0.5, FADED)
	for w: Array in plan._walls(bid):
		if not (plan.pane_at(w[0], w[1]).is_empty() and (w[1] as Vector3i).z != 0 and not plan.torn.has(w)): continue
		var at := (Vector3(w[0]) + Vector3(0.5, 0.52, 0.5)) * C + Vector3(w[1]) * (C * 0.5 + 0.10)
		DevKit.text(f, b.no, at, Vector3(0, 0 if (w[1] as Vector3i).z > 0 else 180, 0), 1.25, FADED); break

## Where divers came and went: a grating at sill height hung off the hull, no steps, a grab rail and a rope down. Some have dropped.
static func _landing(land: Ground, plan: Plan, bid: String, r: RandomNumberGenerator, k: Kit, f: Kit) -> void:
	var dr: Array = plan.door(bid); var p: Vector3 = dr[0]; var d: Vector3 = dr[1]
	var fell := bid != "lab" and r.randf() < 0.35; var g := land.at(p.x, p.z + d.z * 1.2)
	if p.y - g > 0.7:
		var tip := Transform3D(Basis(Vector3.RIGHT, d.z * (0.62 if fell else r.randf_range(-0.03, 0.06))), p + Vector3(0, -0.12, d.z * 0.12))
		k.put(tip, func() -> void: k.box(Vector3(2.1, 0.06, 1.3), Vector3(0, 0, d.z * 0.65), "grate", 0.0); k.box(Vector3(2.16, 0.10, 0.06), Vector3(0, 0, d.z * 1.3), "paint_dark", 0.01))
		if not fell:
			for sx: float in [-0.95, 0.95]:
				var foot := land.on(p.x + sx, p.z + d.z * 1.35, -0.2); f.bar(foot, Vector3(p.x + sx, p.y - 0.1, p.z + d.z * 1.3), 0.045, "steel_dark")
	for sx: float in [-0.86, 0.86]:                                   # grab bars beside the opening
		if r.randf() < 0.75: f.tube(PackedVector3Array([p + Vector3(sx, 0.35, d.z * 0.08), p + Vector3(sx, 0.4, d.z * 0.24), p + Vector3(sx, 1.5, d.z * 0.24), p + Vector3(sx, 1.55, d.z * 0.08)]), 0.022, "paint_yellow", 6, 0.05)
	var sill := p + Vector3(0.95 if r.randf() < 0.5 else -0.95, 0.4, d.z * 0.2)
	f.sag(sill, land.on(sill.x * 0.4 + p.x * 0.6, p.z + d.z * 2.6, 0.02), 0.25, 0.018, "rope")

# ---- landmarks -----------------------------------------------------------------------------------------------------------
## The power house stack: the landmark. It leans away from the blowout, its top is broken off, stays hang from it. KESTREL's
## people hung a strobe on what is left.
static func _stack(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("stack"); var at := Vector3(72.2, 0, 4.2); var gy := land.at(at.x, at.z)
	k.box(Vector3(2.5, 1.9 - gy, 2.5), Vector3(at.x, (1.3 + gy) * 0.5 - 0.1, at.z), "concrete", 0.08)
	var push := Vector3(plan.blast.x, 0, plan.blast.y); if push.x < 0.2: push.x = 0.35                      # never through the turbine hall
	var axis := Vector3.UP.cross(push).normalized(); var lean := r.randf_range(0.10, 0.17); var h := r.randf_range(17.0, 20.0)
	var t := Transform3D(Basis(axis, lean), Vector3(at.x, 1.1, at.z))
	k.put(t, func() -> void:
		var rows: Array = []
		for j in 12:
			var row := PackedVector3Array(); var u := j / 11.0
			for i in 19:
				var a := TAU * i / 18.0; var rad := lerpf(0.80, 0.60, u) * (1.0 + (0.16 * sin(a * 2.0 + 1.0) if j == 7 else 0.0)); var y := h * u
				if j == 11: y -= 1.5 * absf(sin(a * 1.5 + 0.7)) + 0.4 * sin(a * 5.0)
				row.append(Vector3(cos(a) * rad, y, sin(a) * rad))
			rows.append(row)
		for j in 11: k.sheet([rows[j], rows[j + 1]], "paint_red" if j in [7, 9] else "paint_white", "rust")
		for y: float in [3.0, 8.0, 13.0]: k.ring(lerpf(0.80, 0.60, y / h) + 0.05, 0.05, Vector3(0, y, 0), "steel_dark", Vector3.ZERO, 14, 5)
		var y2 := 0.6
		while y2 < h - 4.0:                                        # a ladder with rungs missing
			if r.randf() < 0.7: f.put(t, func() -> void: f.bar(Vector3(0.92, y2, -0.24), Vector3(0.92, y2, 0.24), 0.016, "steel_dark", 4))
			y2 += 0.4
		)
	for dz: float in [-0.25, 0.25]: f.bar(t * Vector3(0.92, 0.2, dz), t * Vector3(0.80, h * 0.62, dz), 0.025, "steel_dark", 5)
	for a: float in [0.6, 2.4, 4.4]:                                 # stays: one still taut, the others down
		var foot := land.on(at.x + cos(a) * 9.0, at.z + sin(a) * 9.0, 0.05); var up := t * Vector3(0, h * 0.7, 0)
		if a == 2.4: f.bar(foot, up, 0.02, "steel_dark", 5)
		else: f.sag(up, Vector3(lerpf(up.x, foot.x, 0.35), land.at(lerpf(up.x, foot.x, 0.35), lerpf(up.z, foot.z, 0.35)) + 0.04, lerpf(up.z, foot.z, 0.35)), 0.0, 0.02, "steel_dark", 4)
	# the top third, broken off, in the silt where it fell
	var ld := Vector2(push.x, push.z).normalized().rotated(0.5); var lie := Vector2(at.x, at.z) + ld * 7.5
	k.put(land.stand(lie.x, lie.y, -ld.angle(), 1.0, 0.32), func() -> void: k.pipe_ring(0.6, 0.55, 4.2, Vector3.ZERO, "paint_red", Vector3(0, 0, 90), 14))
	var bc: Node3D = s.add_beacon(s._sl(Transform3D(Basis.IDENTITY, t * Vector3(0, h - 1.6, 0.66))).origin, Color(1.0, 0.16, 0.08), "flash", 3.2, {"energy": 0.0, "halo": 4.2, "power": 18.0, "lens": 0.12})
	bc.name = "stack_beacon"
	f.box(Vector3(0.2, 0.3, 0.2), t * Vector3(0, h - 1.85, 0.66), "paint_orange", 0.02)

## The south well's head east of the power house: a flanged stack on a pad, the valve the player opens, the lagged pipe to the hall.
static func _bore(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var at := Vector3(77.5, 0.0, 6.5); var gy: float = s.gy(at.x, at.z); var base := gy + 0.35
	k.box(Vector3(3.0, 1.0, 3.0), Vector3(at.x, gy - 0.18, at.z), "concrete", 0.08)
	k.cyl(0.32, 0.9, Vector3(at.x, base + 0.45, at.z), "paint_orange", Vector3.ZERO, 14, 0.02); k.cyl(0.26, 0.7, Vector3(at.x, base + 1.25, at.z), "paint_orange", Vector3.ZERO, 14, 0.02)
	for y: float in [base + 0.05, base + 0.9, base + 1.6]:
		k.cyl(0.48, 0.12, Vector3(at.x, y, at.z), "steel", Vector3.ZERO, 14, 0.02); f.bolts(Vector2(0.62, 0.62), Vector3(at.x, y + 0.07, at.z), "steel_dark", 0.025, Vector3(-90, 0, 0))
	k.cyl(0.2, 0.9, Vector3(at.x - 0.5, base + 1.25, at.z), "paint_orange", Vector3(0, 0, 90), 12, 0.02); k.box(Vector3(0.32, 0.38, 0.36), Vector3(at.x - 0.62, base + 1.25, at.z), "paint_red", 0.03)
	f.cyl(0.03, 0.28, Vector3(at.x - 0.62, base + 1.55, at.z), "steel", Vector3.ZERO, 8, 0.0); f.cyl(0.11, 0.08, Vector3(at.x + 0.2, base + 1.95, at.z + 0.3), "paint_white", Vector3(90, 0, 0), 12, 0.01)
	var y := base + 1.25; var wall := 28.0 * C + 0.08; var inlet := 1.75      # the pipe meets the hall's wall where the one inside starts
	k.tube(PackedVector3Array([Vector3(at.x - 0.95, y, at.z), Vector3(wall + 2.6, y, at.z), Vector3(wall + 1.2, inlet, at.z + 0.6), Vector3(wall, inlet, at.z + 0.6)]), 0.2, "insulation", 10, 0.4)
	var x := at.x - 1.6
	while x > wall + 1.8:
		var g := land.at(x, at.z) - 0.2; f.box(Vector3(0.1, y - g, 0.1), Vector3(x, (y + g) * 0.5 - 0.1, at.z), "steel_dark", 0.01); f.box(Vector3(0.5, 0.08, 0.5), Vector3(x, y - 0.24, at.z), "steel_dark", 0.01); x -= 1.7
	var sp := Vector3(at.x + 0.2, 0, at.z + 2.0)
	f.put(land.stand(sp.x, sp.z, -0.2, 0.6), func() -> void:
		f.bar(Vector3(0, -0.3, 0), Vector3(0, 1.8, 0), 0.04, "steel_dark"); f.box(Vector3(1.0, 0.5, 0.03), Vector3(0, 1.6, 0.05), "sign", 0.0, Vector3(0, 0, -7))
		DevKit.text(f, "SOUTH WELL", Vector3(0, 1.68, 0.07), Vector3(0, 0, -7), 0.14, INK); DevKit.text(f, "HOT WATER 140 C", Vector3(-0.02, 1.5, 0.07), Vector3(0, 0, -7), 0.08, INK))

## Inside the tram tube: buckled rails, the car where it stopped, silt run in from the fallen roof, wiring down.
static func _tube(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("tube"); var y := 0.07; var g0: float = plan.gap.x * C; var g1: float = (plan.gap.y + 1) * C; var x1 := 28.0 * C - 0.4
	for z: float in [0.75, 1.75]:
		var p := PackedVector3Array(); var x := 0.4
		while x < x1: p.append(Vector3(x, y + 0.06 + (r.randf_range(0.0, 0.28) if x > g0 - 3.0 and x < g1 + 3.0 else 0.0), z + (r.randf_range(-0.2, 0.2) if x > g0 - 1.0 and x < g1 + 1.0 else 0.0))); x += 1.7
		f.tube(p, 0.035, "steel_dark", 5, 0.0)
	var tx := 0.7
	while tx < x1: f.box(Vector3(0.22, 0.05, 1.5), Vector3(tx, y + 0.02, 1.25), "wood", 0.0, Vector3(0, r.randf_range(-6, 6), 0)); tx += 1.1
	# the car stopped just west of the mess door, or east of it when the fall is there
	var door: float = (plan.b.mess.back[0].x + 0.5) * C; var cx := door - 4.6
	if (cx + 3.2 > g0 and cx - 3.2 < g1) or cx < 3.6: cx = door + 4.6
	if cx + 3.2 > g0 and cx - 3.2 < g1: cx = door + (9.5 if door < 50.0 else -9.5)
	_car(r, Vector3(cx, y, 1.25), k, f)
	# silt: a tongue run in from the fall, thinning both ways; a film everywhere
	var rows: Array = []; var xx := 0.1
	var n := FastNoiseLite.new(); n.seed = plan.seed_ + 5; n.frequency = 0.35; var toward := signf(plan.flow.x) if plan.flow.x != 0.0 else 1.0
	while xx < 70.0:
		var row := PackedVector3Array(); var away := maxf(maxf(g0 - xx, xx - g1), 0.0); var run := 7.0 if signf(xx - g0) == toward else 3.0
		for i in 5: var z := lerpf(0.09, 2.41, i / 4.0); row.append(Vector3(xx, y + 0.015 + maxf(0.0, 0.10 + n.get_noise_2d(xx, z) * 0.16) + 0.75 * exp(-away / run) * (0.6 + 0.4 * absf(z - 1.25)), z))
		rows.append(row); xx += 0.83
	_mud(k, rows)
	for i in 9:                                                   # wiring let down from the ceiling
		var a := Vector3(r.randf_range(1.0, 69.0), 2.38, r.randf_range(0.4, 2.1))
		if a.x > g0 - 0.5 and a.x < g1 + 0.5: continue
		f.sag(a, a + Vector3(r.randf_range(1.0, 2.6), 0.0, r.randf_range(-0.3, 0.3)), r.randf_range(0.3, 1.1), 0.016, "rubber", 6)
	# the fall: roof plates folded into the gap, one leaning on the rim
	var gx := (g0 + g1) * 0.5
	for e: Array in [[Vector3(-1.4, 0.75, 0.3), Vector3(0.5, 0.2, 0.3), "paint_orange"], [Vector3(1.4, 0.5, 0.1), Vector3(-0.25, -0.1, 0.6), "paint_white"], [Vector3(0.2, 0.3, -2.4), Vector3(1.1, 0.1, -0.1), "paint_orange"], [Vector3(-0.8, 0.4, 2.6), Vector3(-0.9, 0.3, 0.1), "paint_white"]]:
		var p: Vector3 = Vector3(gx, 0.0, 1.25) + e[0]; p.y += maxf(0.0, 0.0 if absf(p.z - 1.25) < 1.3 else land.at(p.x, p.z) + 0.1)
		if absf((e[0] as Vector3).z) > 2.0: p.y = land.at(p.x, p.z) + 0.55
		k.put(Transform3D(Basis.from_euler(e[1]), p), func() -> void: _bent(k, r, 2.3, 2.3, 0.5, e[2]))

static func _car(r: RandomNumberGenerator, at: Vector3, k: Kit, f: Kit) -> void:
	k.put(Transform3D(Basis.from_euler(Vector3(-0.10, 0.03, 0.02)), at + Vector3(0, 0.02, 0.08)), func() -> void:
		for sz: float in [-0.68, 0.68]:
			k.box(Vector3(5.2, 0.62, 0.05), Vector3(0, 0.72, sz), "paint_orange", 0.01); k.box(Vector3(5.2, 0.16, 0.05), Vector3(0, 1.72, sz), "paint_white", 0.01)
			for x: float in [-2.56, -1.3, 0.0, 1.3, 2.56]: k.box(Vector3(0.09, 0.66, 0.05), Vector3(x, 1.34, sz), "paint_orange", 0.0)
		k.box(Vector3(5.2, 0.06, 1.36), Vector3(0, 0.44, 0), "steel_dark", 0.0); k.box(Vector3(3.5, 0.05, 1.42), Vector3(-0.8, 1.82, 0), "paint_white", 0.0)
		k.put(Transform3D(Basis(Vector3.BACK, -0.5), Vector3(1.75, 1.6, 0)), func() -> void: _bent(k, r, 1.7, 1.4, 0.4, "paint_white"))
		for x: float in [-2.6, 2.6]: k.box(Vector3(0.05, 0.7, 1.36), Vector3(x, 0.76, 0), "paint_orange", 0.0)
		for x: float in [-1.6, -0.2, 1.3]: f.put(k.xf, func() -> void: f.box(Vector3(0.4, 0.05, 1.1), Vector3(x, 0.78, 0), "wood", 0.0))
		for x: float in [-1.8, 1.8]:
			k.box(Vector3(0.9, 0.22, 1.1), Vector3(x, 0.28, 0), "steel_dark", 0.02)
			for z: float in [-0.5, 0.5]: k.cyl(0.17, 0.08, Vector3(x, 0.17, z), "steel", Vector3(90, 0, 0), 10, 0.0)
		f.put(k.xf, func() -> void: DevKit.text(f, "TRAM 2", Vector3(-0.6, 0.72, 0.71), Vector3.ZERO, 0.3, FADED); DevKit.text(f, "TRAM 2", Vector3(-0.6, 0.72, -0.71), Vector3(0, 180, 0), 0.3, FADED)))

## A plate that has been through something: w by d, buckled by up to `bow` metres, seen from both sides.
static func _bent(k: Kit, r: RandomNumberGenerator, w: float, d: float, bow: float, mat: Variant) -> void:
	var rows: Array = []; var ph := r.randf() * 6.0; var curl := r.randf_range(-1.0, 1.0) * bow
	for i in 5:
		var row := PackedVector3Array(); var u := i / 4.0 - 0.5
		for j in 5:
			var v := j / 4.0 - 0.5; var jag := 1.0 + (r.randf_range(-0.12, 0.06) if absi(i - 2) == 2 or absi(j - 2) == 2 else 0.0)
			row.append(Vector3(u * w * jag, curl * (u * u * 2.6 + v * 0.35) + sin(u * 5.0 + v * 4.0 + ph) * bow * 0.14, v * d * jag))
		rows.append(row)
	k.sheet(rows, mat, "rust")

## Silt laid through a grid of points, in the seabed's own skin, facing up.
static func _mud(k: Kit, rows: Array) -> void:
	var st: SurfaceTool = k._surf(Kit.mud()); st.set_color(Color(0, 0, 0, 1))
	for i in rows.size() - 1:
		var a: PackedVector3Array = rows[i]; var b: PackedVector3Array = rows[i + 1]
		for j in a.size() - 1:
			var ns: Array[Vector3] = []
			for q: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var u0: Vector3 = rows[maxi(q[0] - 1, 0)][q[1]]; var u1: Vector3 = rows[mini(q[0] + 1, rows.size() - 1)][q[1]]; var v0: Vector3 = rows[q[0]][maxi(q[1] - 1, 0)]; var v1: Vector3 = rows[q[0]][mini(q[1] + 1, a.size() - 1)]
				var n := (v1 - v0).cross(u1 - u0).normalized(); ns.append(n if n.y >= 0.0 else -n)
			k._tri(st, k.xf, a[j], a[j + 1], b[j + 1], ns[0], ns[1], ns[2]); k._tri(st, k.xf, a[j], b[j + 1], b[j], ns[0], ns[2], ns[3])

# ---- windows and the far view ----------------------------------------------------------------------------------------------
## Every window as one mesh (pane.gdshader): grown over, crazed or blind, and which of them still pass a little light.
static func panes(s: Node) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var plan: Plan = s.plan; var n := 0
	for i in plan.panes.size():
		var e: Dictionary = plan.panes[i]; var p: Panel3 = s.structure.panels.get(Structure.face_key(e.cell, e.dir))
		if p == null or p.ruptured or p.type != "window": continue
		var d := Vector3(e.dir); var c := Structure.face_center(Structure.face_key(e.cell, e.dir)) + Vector3(0, 0.1, 0) + d * 0.075; var u := Vector3.UP.cross(d)
		st.set_color(Color(e.crust, e.lit, Plan.ORDER.find(e.bid) / 8.0, [0.0, 0.5, 1.0][e.mode])); st.set_normal(d); st.set_uv2(Vector2(fposmod(i * 0.377, 1.0), fposmod(i * 0.713, 1.0)))
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: st.set_uv(q); st.add_vertex(c + u * (q.x - 0.5) * 1.92 + Vector3.DOWN * (q.y - 0.5) * 1.42)
		n += 1
	var holes: Array = plan.torn.filter(func(w: Array) -> bool: return (w[1] as Vector3i).y == 0); holes.append_array(plan.panes.filter(func(e: Dictionary) -> bool: return e.broken).map(func(e: Dictionary) -> Array: return [e.cell, e.dir]))
	for id: String in Plan.ORDER: holes.append([plan.b[id].front[0], plan.b[id].front[1]])
	holes.append([plan.b.workshop.front[0] + Vector3i(1, 0, 0), Vector3i(0, 0, 1)])
	for w: Array in holes:                                         # what is behind a hole is not drawn from afar: it has to be dark, not sea
		var k := Structure.face_key(w[0], w[1]); var p: Panel3 = s.structure.panels.get(k)
		if p and not p.ruptured and p.type != "frame": continue
		var d := Vector3(w[1]); var c := Structure.face_center(k) - d * 0.22; var u := Vector3.UP.cross(d); st.set_color(Color(0.0, 0.7, Plan.ORDER.find(plan.owner_of(w[0])) / 8.0, 0.3)); st.set_normal(d); st.set_uv2(Vector2(0.3, 0.6))
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: st.set_uv(q); st.add_vertex(c + u * (q.x - 0.5) * 2.4 + Vector3.DOWN * (q.y - 0.5) * 2.4)
	if n == 0 and holes.is_empty(): return ArrayMesh.new()
	var m := st.commit(); m.surface_set_material(0, Kit.pane_material()); return m

## A bank of murk behind every building, a few over open ground: outlines from the slope with the power off. One draw.
static func _mist(s: Node, land: Ground) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("mist"); var at: Array = []
	for bid: String in Plan.ORDER:
		var q: Rect2 = plan.rect(bid); var c := q.get_center(); var h: float = float(plan.b[bid].size.y) * 2.5
		at.append([Vector3(c.x, plan.origin(bid).y + h * 0.45, c.y), Vector2(q.size.x * 1.5 + 14.0, h * 1.5 + 10.0), r.randf_range(0.75, 1.15)])
	for x: float in [2.0, 26.0, 52.0, 78.0]: at.append([land.on(x, 16.0, 2.5), Vector2(38.0, 12.0), r.randf_range(0.4, 0.75)])
	var mat := ShaderMaterial.new(); mat.shader = MIST; mat.set_shader_parameter("noise_t", Kit.noise()); var quad := QuadMesh.new(); quad.size = Vector2.ONE; quad.material = mat
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = quad; mm.instance_count = at.size()
	for i in at.size():
		var e: Array = at[i]; var z: Vector2 = e[1]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(z.x, z.y, 1.0)), (s._sl(Transform3D(Basis.IDENTITY, e[0])) as Transform3D).origin))
		mm.set_instance_custom_data(i, Color(r.randf(), e[2], s.vent_heat(clampi(int((e[0] as Vector3).x / 27.0), 0, 2)), 0.0))
	var m := MultiMeshInstance3D.new(); m.name = "mist"; m.multimesh = mm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 24.0; m.visibility_range_end = SHOW
	m.set_instance_shader_parameter("power", 0.0); m.set_instance_shader_parameter("idle", MIST_POWER); s.add_child(m); s._mist = m

## The water beyond the town: cold and faint while it is dark, stained by its lamps when they burn. Drawn only from outside.
static func _sky(s: Node) -> void:
	var mat := ShaderMaterial.new(); mat.shader = SKY; mat.set_shader_parameter("noise_t", Kit.noise()); var q := QuadMesh.new(); q.size = Vector2.ONE
	for i in 3:
		var m := MeshInstance3D.new(); m.mesh = q; m.material_override = mat; m.scale = Vector3.ONE * [96.0, 124.0, 104.0][i]; m.name = "sky_%d" % i
		m.position = (s._sl(Transform3D(Basis.IDENTITY, Vector3([10.0, 38.0, 68.0][i], [3.0, 8.0, 6.0][i], 14.0))) as Transform3D).origin
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
		m.visibility_range_begin = 52.0; m.visibility_range_begin_margin = 16.0; m.visibility_range_end = SHOW + 60.0; m.visibility_range_end_margin = 60.0
		m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		m.set_instance_shader_parameter("power", 0.0); m.set_instance_shader_parameter("idle", COLD_POWER); m.set_instance_shader_parameter("heat", s.vent_heat(i))
		s.add_child(m); s._sky.append(m)

const Growth := preload("res://world/sites/city/growth.gd")
