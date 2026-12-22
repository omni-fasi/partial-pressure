extends RefCounted
## What lies between Haldane's modules: hand lines on stakes with a board where each one branches off, the main cable and two pipes
## on low trestles, umbilicals, tool sleds, gas bottle racks, mooring blocks, a crane platform; the guide mast that came down on
## the cable; and the loose modules, one crushed by the blowout, others that slid off their legs. All of it sits on ground.gd.
const Plan := preload("res://world/sites/city/plan.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const Ground := preload("res://world/sites/city/ground.gd")
const DevKit := preload("res://art/devices/lib/dev_kit.gd")
const C := 2.5
const INK := Color(0.05, 0.055, 0.06, 0.85)

static func build(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	_hand_lines(s, land, f)
	_cable(s, land, k, f)
	_pipes(s, land, k, f)
	_fallen_mast(s, land, k, f)
	_arrival(s, land, k, f)
	_gear(s, land, k, f)
	for u: Dictionary in s.plan.hulks: _hulk(s, land, u, k, f)
	_petals(s, k)

## Stakes and rope down the lane, a branch to every way in. A diver in the dark could pull himself anywhere along these. Some
## spans have parted and lie on the silt.
static func _hand_lines(s: Node, land: Ground, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("lines"); var z := Plan.LINE_Z; var x := -5.0; var prev := Vector3.INF; var stakes: Array[Vector3] = []
	while x < 76.0:
		var zz := z + r.randf_range(-0.35, 0.35); var tilt := Vector3(r.randf_range(-0.16, 0.16), 0, r.randf_range(-0.16, 0.16)) + Vector3(plan.flow.x, 0, plan.flow.y) * 0.08
		var foot := land.on(x, zz, -0.3); var top := foot + (Vector3.UP + tilt).normalized() * 1.55
		f.bar(foot, top, 0.026, "paint_yellow", 5); f.ring(0.05, 0.012, top, "steel_dark", Vector3(0, 0, 90), 8, 4); stakes.append(top)
		if prev != Vector3.INF:
			if r.randf() < 0.72: f.sag(prev, top, 0.22, 0.017, "rope", 6)
			else: var m := prev.lerp(top, 0.35); f.sag(prev, land.on(m.x, m.z + 0.4, 0.03), 0.0, 0.017, "rope", 4); f.sag(top, land.on(lerpf(prev.x, top.x, 0.7), z + 0.7, 0.03), 0.0, 0.017, "rope", 4)
		prev = top; x += 4.6
	for id: String in Plan.ORDER:
		var d: Array = plan.door(id); var p: Vector3 = d[0]; var out: Vector3 = d[1]; var from := stakes[0]
		for q in stakes: if absf(q.x - p.x) < absf(from.x - p.x): from = q
		var hold := p + Vector3(-0.86, 1.2, out.z * 0.26)
		var mid := land.on(lerpf(from.x, hold.x, 0.5), lerpf(from.z, hold.z, 0.5), 1.5); mid.y = maxf(mid.y, (from.y + hold.y) * 0.5 - 0.3)
		if absf(from.z - hold.z) > 2.5: f.sag(from, mid, 0.12, 0.017, "rope", 5); f.sag(mid, hold, 0.15, 0.017, "rope", 5); f.bar(land.on(mid.x, mid.z, -0.3), mid, 0.024, "paint_yellow", 5)
		else: f.sag(from, hold, 0.2, 0.017, "rope", 6)
		# the board: hung on the stake, readable from the lane, an arrow the way the line goes
		var side := 1.0 if from.z > p.z else -1.0; var west := p.x < from.x - 0.8; var east := p.x > from.x + 0.8
		var word: String = plan.b[id].short; var w := word.length() * 0.115 + 0.42; var off := r.randf_range(-9, 9)
		f.put(Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI) * Basis(Vector3.BACK, deg_to_rad(off)), from + Vector3(0, -0.22, side * 0.06)), func() -> void:
			f.box(Vector3(w, 0.27, 0.02), Vector3.ZERO, "sign", 0.0)
			DevKit.text(f, word, Vector3(0, 0.0, 0.012), Vector3.ZERO, 0.19, INK); DevKit.text(f, word, Vector3(0, 0.0, -0.012), Vector3(0, 180, 0), 0.19, INK)
			for e: float in ([-1.0] if (west and side > 0) or (east and side < 0) else ([1.0] if west or east else [])):
				f.box(Vector3(0.16, 0.05, 0.02), Vector3(e * (w * 0.5 + 0.06), 0.05, 0), "paint_red", 0.0, Vector3(0, 0, -35 * e)); f.box(Vector3(0.16, 0.05, 0.02), Vector3(e * (w * 0.5 + 0.06), -0.05, 0), "paint_red", 0.0, Vector3(0, 0, 35 * e)))

## Low trestles under the main cable: it is the real one (a Line of the structure), so the frames follow its own points.
static func _cable(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	for l: Line in s.structure.lines.values():
		if l.type != "power" or l.tier != 1: continue
		for p in l.points:
			if absf(p.z - Plan.CABLE_Z) > 0.1: continue
			var g := land.at(p.x, p.z)
			if p.y - g < 0.12: continue
			for dz: float in [-0.24, 0.24]: f.bar(Vector3(p.x, g - 0.2, p.z + dz * 1.4), Vector3(p.x, p.y - 0.03, p.z + dz), 0.022, "steel_dark", 4)
			f.box(Vector3(0.10, 0.05, 0.62), Vector3(p.x, p.y - 0.06, p.z), "steel_dark", 0.0)

## Two pipe runs from the power house west along the north row on frames; one length has dropped out, one end is torn open.
static func _pipes(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("pipes"); var x1 := 62.0; var x0 := 3.0
	var lost := clampf(plan.cut * C + 5.0 * (1.0 if r.randf() < 0.5 else -1.0), 12.0, 50.0)
	for e: Array in [[Plan.PIPE_Z, 0.13, "paint_teal"], [Plan.PIPE_Z + 0.36, 0.09, "paint_grey"]]:
		var run := PackedVector3Array(); var x := x1; var wide: float = e[1]
		while x >= x0:
			if absf(x - lost) < 3.0:
				if run.size() > 1:
					run.append(land.on(x + 1.2, e[0] + 0.2, wide)); k.tube(run, wide, e[2], 8, 0.0)
				run = PackedVector3Array()
			else: run.append(land.on(x, e[0], 0.62))
			x -= 2.6
		if run.size() > 1: run.append(run[-1] + Vector3(-1.0, -0.42, 0.25)); k.tube(run, wide, e[2], 8, 0.0)
		k.put(land.stand(lost + r.randf_range(-0.8, 0.8), float(e[0]) + 0.5 + wide * 3.0, r.randf_range(-0.5, 0.5), 1.0, wide * 0.8), func() -> void: k.pipe_ring(wide, wide - 0.02, 3.6, Vector3.ZERO, e[2], Vector3(0, 0, 90), 9))
	var x := x1
	while x >= x0:
		if absf(x - lost) >= 3.0:
			var p := land.on(x, Plan.PIPE_Z + 0.18, 0.62)
			for dz: float in [-0.35, 0.35]: f.bar(Vector3(p.x, land.at(p.x, p.z + dz) - 0.2, p.z + dz * 1.25), Vector3(p.x, p.y - 0.1, p.z + dz), 0.03, "steel_dark", 4)
			f.box(Vector3(0.09, 0.07, 0.86), Vector3(p.x, p.y - 0.15, p.z), "steel_dark", 0.0)
		x -= 2.6

## A lattice guide mast lies across the lane where it fell in the blowout. The cable is burnt through under it.
static func _fallen_mast(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var x := plan.cut * C - 1.2; var a := land.on(x - 1.3, 12.2, 0.45); var b := land.on(x + 0.9, 20.4, 0.38); a.y = maxf(a.y, land.at(x, 15.0) + 0.75)
	_lattice(f, k, a, b, 0.42)
	k.box(Vector3(0.9, 0.7, 0.9), land.on(x - 1.7, 11.0, 0.18), "concrete", 0.06, Vector3(8, 20, -14))
	f.put(land.stand(x + 1.7, 19.0, 0.5, 1.0, 0.03), func() -> void: f.box(Vector3(1.0, 0.03, 0.42), Vector3.ZERO, "sign", 0.0, Vector3(0, 0, 0)); DevKit.text(f, "MAIN CABLE", Vector3(0, 0.018, 0), Vector3(-90, 0, 0), 0.17, INK))

static func _lattice(f: Kit, k: Kit, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized(); var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized(); var v := u.cross(d); var c := [u + v, u - v, -u - v, -u + v]; var n := maxi(2, int(a.distance_to(b) / (w * 1.5)))
	for q: Vector3 in c: k.bar(a + q * w * 0.5, b + q * w * 0.5, 0.034, "paint_yellow", 4)
	for i in n:
		var p := a.lerp(b, float(i) / n); var e := a.lerp(b, float(i + 1) / n)
		for j in 4: f.bar(p + c[j] * w * 0.5, e + c[(j + 1) % 4] * w * 0.5, 0.014, "steel_dark", 3)

## West end: what a diver coming down the riser line met first. A mast on a clump weight, its board hanging by one shackle.
static func _arrival(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("arrival"); var at := Vector2(-6.5, 15.5); var foot := land.on(at.x, at.y); var top := foot + (Vector3.UP + Vector3(plan.blast.x, 0, plan.blast.y) * -0.10 + Vector3(0, 0, 0.05)).normalized() * 8.5
	k.put(land.stand(at.x, at.y, 0.3, 0.7), func() -> void: k.box(Vector3(1.8, 0.8, 1.8), Vector3(0, 0.15, 0), "concrete", 0.10))
	_lattice(f, k, foot, top, 0.46)
	var arm := top + Vector3(0, -0.5, 0); f.bar(arm + Vector3(0, 0, -0.4), arm + Vector3(0, 0.1, 5.2), 0.05, "paint_dark")
	f.put(Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, -0.62 + r.randf_range(-0.1, 0.1)), arm + Vector3(0, -1.75, 3.1)), func() -> void:
		f.box(Vector3(5.0, 1.5, 0.06), Vector3.ZERO, "sign", 0.01)
		for sg: float in [1.0, -1.0]:
			DevKit.text(f, "HALDANE DEEPWORKS", Vector3(0, 0.26, sg * 0.035), Vector3(0, 0 if sg > 0 else 180, 0), 0.52, INK); DevKit.text(f, "NORTHLINE 1971", Vector3(0, -0.32, sg * 0.035), Vector3(0, 0 if sg > 0 else 180, 0), 0.34, INK))
	f.sag(arm + Vector3(0, 0.1, 5.1), arm + Vector3(0, -0.35, 4.6), 0.0, 0.02, "steel_dark", 2)
	for e: Array in [[at + Vector2(-7, -3), 0], [at + Vector2(-5, 6), 1]]:
		var g := land.on(e[0].x, e[0].y, 0.04)
		if e[1] == 0: f.bar(top, g, 0.018, "steel_dark", 4)
		else: f.sag(top + Vector3(0, -0.6, 0), land.on(at.x - 1.6, at.y + 2.2, 0.04), 0.0, 0.018, "steel_dark", 3)

# ---- gear left where it was put down ------------------------------------------------------------------------------------------
static func _gear(s: Node, land: Ground, k: Kit, f: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("gear"); var taken: Array[Vector2] = []
	var spot := func(rad: float, x0: float, x1: float, z0: float, z1: float) -> Vector2:
		for t in 40:
			var p := Vector2(r.randf_range(x0, x1), r.randf_range(z0, z1)); var ok := land.normal(p.x, p.y).y > 0.93 and absf(land.at(p.x, p.y)) < 8.0
			for id: String in Plan.ORDER:
				if plan.rect(id).grow(rad + 0.4).has_point(p): ok = false
				var d: Array = plan.door(id); if Vector2(d[0].x, d[0].z + d[1].z * 1.5).distance_to(p) < rad + 1.6: ok = false
			for u: Dictionary in plan.hulks: if (u.at as Vector2).distance_to(p) < rad + float(u.r): ok = false
			for q in taken: if q.distance_to(p) < rad + 2.2: ok = false
			if plan.tube_rect().grow(rad + 0.4).has_point(p) or plan.bank_rect().grow(rad + 0.6).has_point(p) or plan.basin().grow(rad + 1.6).has_point(p) or plan.dome.distance_to(p) < 8.5 + rad: ok = false
			if absf(p.y - 15.0) < rad + 0.35 or absf(p.y - Plan.PIPE_Z - 0.2) < rad + 0.5 or absf(p.y - Plan.LINE_Z) < 0.5: ok = false
			if absf(p.x - plan.cut * C) < 4.0 and p.y > 10.0 and p.y < 22.0: ok = false
			if Vector2(72.2, 4.2).distance_to(p) < 3.0 + rad or Rect2(72.0, 3.0, 9.0, 7.0).grow(rad).has_point(p): ok = false
			if ok: taken.append(p); return p
		return Vector2.INF
	for i in 3:                                                       # tool sleds, one on its side
		var p: Vector2 = spot.call(1.2, 0.0, 78.0, 15.5, 30.0)
		if p == Vector2.INF: continue
		k.put(land.stand(p.x, p.y, r.randf() * TAU, 1.0, 0.0 if i else 0.45) * Transform3D(Basis(Vector3.BACK, 0.0 if i else 1.25), Vector3.ZERO), func() -> void: _sled(k, f, r))
	for i in 3:                                                       # bottle racks
		var p: Vector2 = spot.call(1.1, 0.0, 78.0, 10.0, 34.0)
		if p == Vector2.INF: continue
		k.put(land.stand(p.x, p.y, r.randf() * TAU, 1.0, -0.12), func() -> void: _rack(k, f, r))
	for i in 5:                                                       # mooring blocks, a slack chain from each
		var p: Vector2 = spot.call(1.0, -10.0, 84.0, -9.0, 52.0)
		if p == Vector2.INF: continue
		k.put(land.stand(p.x, p.y, r.randf() * TAU, 1.0, -0.1), func() -> void: k.box(Vector3(1.4, 0.9, 1.4), Vector3(0, 0.35, 0), "concrete", 0.12); k.ring(0.16, 0.035, Vector3(0, 0.88, 0), "steel_dark", Vector3(80, 0, 0), 12, 5))
		var pts := PackedVector3Array([land.on(p.x, p.y, 0.8)]); var dir := Vector2.from_angle(r.randf() * TAU)
		for j in 7: var q := p + dir * (0.9 + j * 0.55) + dir.orthogonal() * sin(j * 1.3 + i) * 0.35; pts.append(land.on(q.x, q.y, 0.03))
		f.tube(pts, 0.035, "rust", 5, 0.0)
	for i in 3:                                                       # drums and a cable reel
		var p: Vector2 = spot.call(0.9, 2.0, 78.0, 9.0, 32.0)
		if p == Vector2.INF: continue
		if i == 0:
			k.put(land.stand(p.x, p.y, r.randf() * TAU, 1.0, 0.62), func() -> void:
				for z: float in [-0.35, 0.35]: k.cyl(0.8, 0.09, Vector3(0, 0, z), "paint_yellow", Vector3(90, 0, 0), 16, 0.01)
				k.cyl(0.45, 0.6, Vector3.ZERO, "rubber", Vector3(90, 0, 0), 12, 0.0))
			f.sag(land.on(p.x, p.y, 0.9), land.on(p.x + 2.2, p.y + 0.6, 0.03), 0.1, 0.03, "rubber", 5)
		else:
			for j in 3: var q := p + Vector2(j * 0.62 - 0.6, r.randf_range(-0.4, 0.4)); var lying := r.randf() < 0.6; k.put(land.stand(q.x, q.y, r.randf() * TAU, 1.0, 0.2 if lying else 0.34), func() -> void: k.cyl(0.29, 0.86, Vector3.ZERO, "paint_teal" if j else "paint_red", Vector3(90 if lying else 0, 0, 0), 12, 0.02))
	# a working platform on legs with a small jib, one corner down
	var p: Vector2 = spot.call(2.4, 2.0, 60.0, 21.0, 32.0)
	if p == Vector2.INF: p = spot.call(2.4, -8.0, 84.0, -12.0, 56.0)
	if p != Vector2.INF:
		var g := land.on(p.x, p.y); var tip := Transform3D(Basis.from_euler(Vector3(0.10, r.randf() * TAU, 0.16)), g + Vector3(0, 2.0, 0))
		k.put(tip, func() -> void:
			k.box(Vector3(3.4, 0.07, 3.0), Vector3.ZERO, "grate", 0.0)
			for sz: float in [-1.5, 1.5]: k.box(Vector3(3.5, 0.18, 0.12), Vector3(0, -0.12, sz), "paint_dark", 0.01)
			k.cyl(0.14, 2.6, Vector3(1.2, 1.3, 1.0), "paint_yellow", Vector3.ZERO, 10, 0.02); k.bar(Vector3(1.2, 2.5, 1.0), Vector3(-1.6, 3.2, -0.6), 0.09, "paint_yellow", 6))
		for sx: float in [-1.5, 1.5]: for sz: float in [-1.3, 1.3]:
			var u := tip * Vector3(sx, -0.1, sz); f.bar(land.on(u.x, u.z, -0.3), u, 0.06, "steel_dark", 6)
		var hook := tip * Vector3(-1.6, 3.2, -0.6); f.bar(hook, Vector3(hook.x, land.at(hook.x, hook.z) + 1.0, hook.z), 0.012, "steel_dark", 3); f.box(Vector3(0.16, 0.26, 0.1), Vector3(hook.x, land.at(hook.x, hook.z) + 0.95, hook.z), "paint_yellow", 0.02)
	# umbilicals from the tube to the modules that stand back from it
	for id: String in Plan.ROW:
		var q: Rect2 = plan.rect(id); var y: float = plan.origin(id).y
		for i in 2: var x := q.position.x + r.randf_range(1.0, q.size.x - 1.0); f.sag(Vector3(x, 1.9, 2.6), Vector3(x + r.randf_range(-0.8, 0.8), y + 1.9, q.position.y - 0.1), 0.0 if q.position.y < 3.0 else 0.8, 0.045, "rubber", 6)

static func _sled(k: Kit, f: Kit, r: RandomNumberGenerator) -> void:
	for z: float in [-0.5, 0.5]: k.tube(PackedVector3Array([Vector3(-1.1, 0.06, z), Vector3(0.9, 0.06, z), Vector3(1.25, 0.4, z)]), 0.05, "paint_yellow", 6, 0.2)
	k.box(Vector3(1.9, 0.05, 1.05), Vector3(-0.1, 0.24, 0), "grate", 0.0); k.box(Vector3(0.7, 0.4, 0.5), Vector3(-0.6, 0.47, 0.18), "paint_teal", 0.03); k.cyl(0.13, 0.95, Vector3(0.25, 0.4, -0.25), "paint_grey", Vector3(0, 0, 90), 10, 0.03)
	f.put(k.xf, func() -> void: f.sag(Vector3(-0.2, 0.5, 0.3), Vector3(0.9, 0.3, 0.2), 0.05, 0.03, "rubber", 5))
static func _rack(k: Kit, f: Kit, r: RandomNumberGenerator) -> void:
	for x: float in [-0.95, 0.95]: k.box(Vector3(0.07, 1.25, 0.6), Vector3(x, 0.62, 0), "paint_dark", 0.0)
	for y: float in [0.3, 1.05]: k.box(Vector3(1.95, 0.06, 0.05), Vector3(0, y, 0.28), "paint_dark", 0.0)
	for i in 6:
		if r.randf() < 0.3: continue
		var out := r.randf() < 0.2; var x := -0.75 + i * 0.3
		k.capsule(0.125, 1.45, Vector3(x, 0.14, 0.75) if out else Vector3(x, 0.74, 0.02), ["paint_grey", "paint_white", "paint_teal"][i % 3], Vector3(90, 30 * x, 0) if out else Vector3(0, 0, r.randf_range(-5, 5)), 9)

# ---- the loose modules ----------------------------------------------------------------------------------------------------------
## A round habitat module, 2.7 m across: the kind Northline lowered in one piece.
static func _hulk(s: Node, land: Ground, u: Dictionary, k: Kit, f: Kit) -> void:
	var r: RandomNumberGenerator = s.plan.rng("hulk %d" % int(u.no)); var at: Vector2 = u.at; var kind: String = u.kind
	var up: float = {"imploded": 0.35, "tipped": 1.05, "torn": 0.95}[kind]
	var t := land.stand(at.x, at.y, u.yaw, 0.8, up) * Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.2, 0.2), 0, float(u.tilt) if kind == "tipped" else float(u.tilt) * 0.35)), Vector3.ZERO)
	var shape: Callable
	match kind:
		"imploded":                                                   # crushed to a flat cross by the sea when its gas went
			shape = func(v: float, a: float) -> float:
				var mid := sin(v * PI); return lerpf(1.0, 0.36 + 0.62 * pow(absf(cos(a * 1.5 + 0.6 + v * 0.8)), 1.5), pow(mid, 0.6)) + 0.05 * sin(v * 21.0 + a * 3.0) * mid
		"torn": shape = func(v: float, a: float) -> float: return 1.0 + (0.45 * pow(maxf(0.0, sin(a - 0.5)), 4.0) * sin(v * PI) if absf(v - 0.5) < 0.35 else 0.0)
		_: shape = func(v: float, a: float) -> float: return 1.0 - 0.14 * exp(-pow((v - 0.7) * 6.0, 2.0)) * (0.5 + 0.5 * sin(a + 2.0))
	var hole := func(i: int, j: int) -> bool:
		if kind == "torn": return j >= 3 and j <= 7 and i >= 4 and i <= 9 - absi(j - 5)
		if kind == "tipped": return i == 5 and j in [5, 6]
		return false
	k.put(t, func() -> void:
		tube_hull(k, 6.8 if kind != "torn" else 6.2, 1.32, 13, 16, shape, hole, "paint_orange" if kind != "tipped" or int(u.no) == 10 else "paint_white", "paint_grey", kind == "tipped" or kind == "torn")
		for x: float in [-1.7, 1.7]: k.box(Vector3(0.24, 0.5, 2.2), Vector3(x, -1.30 if kind != "imploded" else -0.8, 0), "paint_dark", 0.02)
		if kind == "torn":                                            # petals round the hole, all the way out
			for i in 9: k.put(Transform3D(Basis(Vector3.UP, r.randf_range(-0.6, 0.6)), Vector3(-1.4 + i * 0.36, 0.9 + 0.35 * sin(i * 0.8), 1.0 if i % 2 else -0.2)), func() -> void: k.sheet([PackedVector3Array([Vector3(-0.25, 0, 0), Vector3(0.25, 0, 0)]), PackedVector3Array([Vector3(-0.2, 0.35, 0.12), Vector3(0.2, 0.38, 0.12)]), PackedVector3Array([Vector3(-0.06, 0.62, 0.42), Vector3(0.05, 0.6, 0.42)])], "paint_orange", "rust")))
	f.put(t, func() -> void: DevKit.text(f, str(u.no), Vector3(-1.9, 0.1, 1.36), Vector3.ZERO, 1.0, Color(0.62, 0.60, 0.52, 0.55)))
	for i in 3:                                                       # the legs it slid off, still standing or bent over
		var p := at + Vector2.from_angle(u.yaw + i * 2.1) * r.randf_range(2.2, 3.4); var g := land.on(p.x, p.y, -0.3); f.bar(g, g + Vector3(r.randf_range(-0.9, 0.9), r.randf_range(0.7, 1.9), r.randf_range(-0.9, 0.9)), 0.08, "steel_dark", 7)
	for i in 5: s.perches.append([t * Vector3(r.randf_range(-2.8, 2.8), 1.28 if kind != "imploded" else 0.7, r.randf_range(-0.4, 0.4)), t.basis.y])

## A round hull along x, `l` long: rings scaled by shape(v along 0..1, angle), quads left out where hole(i, j), closed or open end.
static func tube_hull(k: Kit, l: float, rad: float, n: int, m: int, shape: Callable, hole: Callable, out: String, in_: String, open_end: bool) -> void:
	var rows: Array = []
	for i in n:
		var v := float(i) / (n - 1); var row := PackedVector3Array(); var cap := minf(1.0, minf(v, 1.0 - v if not open_end else 1.0) * 9.0 + 0.72)
		for j in m + 1: var a := TAU * j / m - PI * 0.5; var q: float = rad * cap * float(shape.call(v, a)); row.append(Vector3((v - 0.5) * l, sin(a) * q, cos(a) * q))
		rows.append(row)
	for i in n - 1:
		var j0 := 0
		for j in m + 1:                                               # runs of whole quads between the holes
			if j < m and not hole.call(i, j): continue
			if j > j0: k.sheet([(rows[i + 1] as PackedVector3Array).slice(j0, j + 1), (rows[i] as PackedVector3Array).slice(j0, j + 1)], out, in_)
			j0 = j + 1
	for e: int in ([0] if open_end else [0, n - 1]):                  # dished ends
		var ring: PackedVector3Array = rows[e]; var tip := Vector3((-0.5 if e == 0 else 0.5) * l + (-0.42 if e == 0 else 0.42), 0, 0); var hub := PackedVector3Array(); hub.resize(ring.size())
		for j in ring.size(): hub[j] = tip.lerp(ring[j], 0.35)
		k.sheet([ring, hub] if e == 0 else [hub, ring], out, in_)
		k.cyl(rad * 0.30, 0.08, tip - Vector3(tip.x * 0.0, 0, 0), "paint_dark", Vector3(0, 0, 90), 14, 0.02)
	for i in range(1, n, 3):                                          # stiffening rings, where the skin still holds
		if hole.call(mini(i, n - 2), 4) or hole.call(mini(i, n - 2), 5): continue
		var p := PackedVector3Array(); for q in rows[i] as PackedVector3Array: p.append(Vector3(q.x, q.y * 1.03, q.z * 1.03))
		k.tube(p, 0.045, out, 4, 0.0)

## Plate peeled outwards round every hole the blowout made, bent the way the gas went.
static func _petals(s: Node, k: Kit) -> void:
	var plan: Plan = s.plan; var r: RandomNumberGenerator = plan.rng("petals")
	for w: Array in plan.torn:
		var d := Vector3(w[1]); if d.y < 0.0: continue
		var c := (Vector3(w[0]) + Vector3.ONE * 0.5) * C + d * (C * 0.5 + 0.06); var u := Vector3.UP.cross(d) if d.y == 0.0 else Vector3.RIGHT; var v := d.cross(u); var wind := Vector3(plan.blast.x, 0.25, plan.blast.y)
		for i in 7:
			var a := TAU * i / 7.0 + r.randf_range(-0.2, 0.2); var rad := u * cos(a) + v * sin(a); var tan_ := d.cross(rad); var w0 := r.randf_range(0.22, 0.42); var l := r.randf_range(0.45, 1.15)
			var rows: Array = []
			for j in 4: var q := j / 3.0; var p := c + rad * (0.92 + 0.35 * sin(q * 1.6) * l) + d * l * q * 0.9 + wind * l * q * q * 0.35; var hw := w0 * (1.0 - q * 0.75); rows.append(PackedVector3Array([p - tan_ * hw, p + tan_ * hw + d * 0.05 * q]))
			k.sheet(rows, "paint_orange" if plan.b[plan.owner_of(w[0])].no != "4" else "paint_white", "rust")
