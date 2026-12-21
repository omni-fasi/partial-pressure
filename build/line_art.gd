extends RefCounted
## Pipes and cables: one mesh per run with bends, couplings, brackets to the nearest surface, glands where it goes through a plate, tees.
const Kit := preload("res://build/panel_kit.gd")
const Art := preload("res://build/panel_art.gd")
const H := 0.07
const ITEM := {"power": "copper_wire", "data": "copper_wire", "gas": "pipe", "water": "pipe"}

static func radius(type: String, tier: int) -> float:
	match type:
		"power": return 0.017 if tier == 0 else 0.030
		"data": return 0.011
		"gas": return 0.034 if tier == 0 else 0.044
	return 0.034
static func is_pipe(type: String) -> bool: return type == "gas" or type == "water"
static func color(type: String) -> Color: return Kit.color("l_" + type)
## What a run of this length costs.
static func cost(type: String, tier: int, length: float) -> Dictionary: return {ITEM[type]: maxi(1, ceili(length * float(Line.TIERS[type][tier].cost)))}
## Basis whose z runs along d.
static func along(d: Vector3) -> Basis:
	var z := d.normalized(); var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
	return Basis(x, z.cross(x), z)

class Buf:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	func tube(p: PackedVector3Array, r: float, col: Color, sides := 8, caps := false) -> void:
		if p.size() < 2: return
		var base := v.size(); var prev := Vector3.ZERO; var last := p.size() - 1
		for i in p.size():
			var d := (p[mini(i + 1, last)] - p[maxi(i - 1, 0)]).normalized()
			var a := prev - d * prev.dot(d) if prev != Vector3.ZERO else d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
			if a.length_squared() < 1e-6: a = d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP)
			a = a.normalized(); prev = a; var b := d.cross(a)
			for k in sides:
				var t := TAU * k / sides; var o := a * cos(t) + b * sin(t)
				v.append(p[i] + o * r); n.append(o); c.append(col)
		for i in last:
			for k in sides:
				var q := base + i * sides + k; var q2 := base + i * sides + (k + 1) % sides
				ix.append_array([q, q2, q + sides, q2, q2 + sides, q + sides])
		if caps:
			for e in [0, last]:
				var m := v.size(); var d := (p[0] - p[1]).normalized() if e == 0 else (p[last] - p[last - 1]).normalized()
				for k in sides: v.append(v[base + int(e) * sides + k]); n.append(d); c.append(col)
				for k in range(1, sides - 1): ix.append_array([m, m + k + 1, m + k] if e == 0 else [m, m + k, m + k + 1])
	func ring(at: Vector3, d: Vector3, r: float, w: float, col: Color, sides := 8) -> void:
		var z := d.normalized() * w * 0.5; tube(PackedVector3Array([at - z, at + z]), r, col, sides, true)
	func box(xf: Transform3D, size: Vector3, col: Color) -> void:
		for a in 3:
			for s: float in [-1.0, 1.0]:
				var u := (a + 1) % 3; var w := (a + 2) % 3; var nn := Vector3.ZERO; nn[a] = s; var m := v.size()
				for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p := Vector3.ZERO; p[a] = s * size[a] * 0.5; p[u] = q[0] * size[u] * 0.5; p[w] = q[1] * size[w] * 0.5
					v.append(xf * p); n.append(xf.basis * nn); c.append(col)
				ix.append_array([m, m + 2, m + 1, m, m + 3, m + 2] if s > 0.0 else [m, m + 1, m + 2, m, m + 2, m + 3])
	func bake(mat: Material) -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty(): return m
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, mat)
		return m

static func _c(id: String) -> Color: var p: Array = Kit.PAL[id]; return Color(p[0], p[1], p[2], p[3] / 7.0)

## Rounds the sharp corners. Gentle ones (cable over uneven ground) stay as they are.
static func rounded(p: PackedVector3Array, fillet: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in p.size():
		if i == 0 or i == p.size() - 1: out.append(p[i]); continue
		var a := p[i - 1] - p[i]; var b := p[i + 1] - p[i]
		if a.normalized().dot(b.normalized()) < -0.8: out.append(p[i]); continue
		var f := minf(fillet, minf(a.length(), b.length()) * 0.48); var p0 := p[i] + a.normalized() * f; var p1 := p[i] + b.normalized() * f
		for k in 6: var u := k / 5.0; out.append(p0.lerp(p[i], u).lerp(p[i].lerp(p1, u), u))
	return out

static func mesh(l: Line, s: Structure) -> ArrayMesh:
	var k := Buf.new(); var r := radius(l.type, l.tier); var pipe := is_pipe(l.type); var body := _c("l_" + l.type); var metal := _c("steel2"); var clip := _c("steel2" if pipe else "black")
	var fil := 0.11 if pipe else 0.07; var pts := l.points; var last := pts.size() - 1
	if last < 1: return ArrayMesh.new()
	if l.broken: _broken(k, pts, r, body)
	else: k.tube(rounded(pts, fil), r, body, 8 if pipe else 6)
	# couplings at the bends, or a coloured cuff on cables
	for i in range(1, last):
		var a := pts[i - 1] - pts[i]; var b := pts[i + 1] - pts[i]
		if not pipe or a.normalized().dot(b.normalized()) < -0.8: continue
		for d: Vector3 in [a, b]:
			if d.length() > fil * 2.4: k.ring(pts[i] + d.normalized() * (fil + 0.018), d, r * 1.32, 0.036, metal)
	# brackets, glands and long-run flanges
	var since := 0.75
	for i in range(1, pts.size()):
		var a := pts[i - 1]; var b := pts[i]; var d := b - a; var len := d.length()
		if len < 0.02: continue
		var u := d / len; var t := maxf(0.16, 1.15 - since)
		while t < len - 0.14:
			var p := a + u * t; var to := surface_near(s, p, u)
			if to != Vector3.ZERO:
				var gap := to.length(); var n := to / gap; var side := u.cross(n)
				k.box(Transform3D(Basis(side, n, side.cross(n)), p + n * (gap - 0.006)), Vector3(r * 2.0 + 0.075, 0.012, 0.034), clip)
				if gap > r + 0.02: k.box(Transform3D(Basis(side, n, side.cross(n)), p + n * (r + gap) * 0.5), Vector3(r * 1.1, maxf(gap - r, 0.01), 0.022), clip)
				k.ring(p, u, r + 0.006, 0.028, clip, 8)
			elif pipe: k.ring(p, u, r * 1.4, 0.05, metal)
			t += 1.15
		since = fposmod(len - t + 1.15, 1.15)
		for e: Array in crossings(s, a, b): k.ring(e[0], u, r * 2.1 + 0.012, H * 2.0 + 0.075, metal, 10); k.ring(e[0], u, r * 1.5 + 0.008, H * 2.0 + 0.13, _c("brass"), 8)
	for e: Array in [[l.a, pts[0], pts[1] - pts[0]], [l.b, pts[last], pts[last - 1] - pts[last]]]:
		var d: Vector3 = (e[2] as Vector3).normalized()
		if (e[0] as Dictionary).has("line"):                     # tee
			var host: Line = s.lines.get(e[0].line); var hr := radius(host.type, host.tier) if host else r; var hd := _dir_at(host, e[1]) if host else d.cross(Vector3.UP)
			k.ring(e[1], hd, hr * 1.35 + 0.004, 0.13 if pipe else 0.07, metal if pipe else _c("black")); k.ring((e[1] as Vector3) + d * (hr + 0.03), d, r * 1.35 + 0.002, 0.05, metal if pipe else _c("black"))
		else:
			k.ring((e[1] as Vector3) + d * 0.02, d, r * 1.45 + 0.003, 0.04, _c("brass")); k.ring((e[1] as Vector3) + d * 0.055, d, r * 1.2 + 0.002, 0.03, _c("rubber"))
	return k.bake(Kit.material())

static func _broken(k: Buf, pts: PackedVector3Array, r: float, body: Color) -> void:   ## a burnt gap in the middle of the longest leg
	var best := 1
	for i in range(1, pts.size()):
		if pts[i].distance_to(pts[i - 1]) > pts[best].distance_to(pts[best - 1]): best = i
	var a := pts[best - 1]; var b := pts[best]; var m := (a + b) * 0.5; var u := (b - a).normalized(); var g := minf(0.12, a.distance_to(b) * 0.25); var soot := _c("black")
	var p1 := pts.slice(0, best); p1.append(m - u * g); var p2 := PackedVector3Array([m + u * g]); p2.append_array(pts.slice(best))
	k.tube(rounded(p1, 0.09), r, body, 7); k.tube(rounded(p2, 0.09), r, body, 7)
	var sag := Vector3(0.02, -0.05, 0.015)
	k.tube(PackedVector3Array([m - u * (g + 0.16), m - u * g, m - u * (g - 0.05) + sag]), r * 1.12, soot, 7, true); k.tube(PackedVector3Array([m + u * (g + 0.16), m + u * g, m + u * (g - 0.04) + sag * 0.7]), r * 1.12, soot, 7, true)

static func _dir_at(l: Line, p: Vector3) -> Vector3:
	var best := INF; var d := Vector3.RIGHT
	for i in range(1, l.points.size()):
		var q := Geometry3D.get_closest_point_to_segment(p, l.points[i - 1], l.points[i]); var e := q.distance_squared_to(p)
		if e < best: best = e; d = l.points[i] - l.points[i - 1]
	return d.normalized()

## Vector from p to the closest plate surface within 25 cm, not along `u`. Zero when there is none.
static func surface_near(s: Structure, p: Vector3, u: Vector3) -> Vector3:
	var c := Structure.cell_of(p); var best := 0.27; var out := Vector3.ZERO
	for d: Vector3i in Structure.DIRS:
		if absf(u.dot(Vector3(d))) > 0.5: continue
		var k := Structure.face_key(c, d); var pan: Panel3 = s.panels.get(k)
		if pan == null or pan.ruptured: continue
		var gap := absf((Structure.face_center(k) - p)[k.w]) - H
		if gap < best and gap > 0.004 and solid_at(k, pan, p): best = gap; out = Vector3(d) * gap
	return out
## False where the plate has a hole or glass (nothing to screw a bracket into).
static func solid_at(k: Vector4i, pan: Panel3, p: Vector3) -> bool:
	var q := p - Structure.face_center(k); var u := absf(q.x if k.w == 2 else q.z) if k.w != 1 else absf(q.x); var v := q.y if k.w != 1 else absf(q.z)
	match Art.form(pan.type):
		"door": return u > 0.62 or v > 0.95
		"window", "window_ti": return u > 1.02 or absf(v - (0.1 if k.w != 1 else 0.0)) > 0.8
		"moonpool": return maxf(u, v) > 1.0
		"hatch", "ladder": return maxf(u, v) > 0.62
		"frame": return maxf(u, absf(v)) > 1.14
	return true
## Plates a straight piece runs through: [point, key].
static func crossings(s: Structure, a: Vector3, b: Vector3) -> Array:
	var out := []; var d := b - a
	for ax in 3:
		if absf(d[ax]) < 0.02: continue
		var lo := minf(a[ax], b[ax]) / Defs.CELL; var hi := maxf(a[ax], b[ax]) / Defs.CELL
		for i in range(ceili(lo), floori(hi) + 1):
			var p := a + d * ((i * Defs.CELL - a[ax]) / d[ax]); var c := Structure.cell_of(p + Vector3.ONE * 1e-4); c[ax] = i - 1
			var k := Vector4i(c.x, c.y, c.z, ax)
			if s.panels.has(k): out.append([p, k])
	return out

## A light mesh for the preview while the player is still choosing the way.
static func preview(pts: PackedVector3Array, r: float) -> ArrayMesh:
	var k := Buf.new(); k.tube(rounded(pts, 0.09), r * 1.15 + 0.004, Color.WHITE, 6, true)
	return k.bake(null)
