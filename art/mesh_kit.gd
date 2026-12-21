class_name MeshKit
extends RefCounted
## Collects simple bevelled shapes and bakes them into ONE ArrayMesh with one surface per material.
##   var k := MeshKit.new(); k.box(Vector3(1,.5,.4), Vector3(0,.25,0), "paint_white"); k.cyl(.1,.6, Vector3(0,.8,0), "steel"); add_child(k.node())
## A material is a Mats name or a Material. `rot` is euler degrees. Shapes are centred on `pos`.
var _st := {}
var xf := Transform3D.IDENTITY         ## applied to everything added after it is set

func _surf(mat: Variant) -> SurfaceTool:
	var m: Material = Mats.get_mat(mat) if mat is String else mat
	if not _st.has(m):
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _st[m] = s
	return _st[m]
static func _place(pos: Vector3, rot: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
func _tri(s: SurfaceTool, t: Transform3D, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:     # Godot front faces are clockwise
		var v := b; b = c; c = v; v = nb; nb = nc; nc = v
	for e in [[a, na], [b, nb], [c, nc]]:
		s.set_normal((t.basis * e[1]).normalized()); s.set_uv(Vector2(e[0].x + e[0].z, e[0].y)); s.add_vertex(t * e[0])
func _quad(s: SurfaceTool, t: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(s, t, a, b, c, n, n, n); _tri(s, t, a, c, d, n, n, n)

func box(size: Vector3, pos: Vector3, mat: Variant, bevel := 0.015, rot := Vector3.ZERO) -> MeshKit:
	var s := _surf(mat); var t := xf * _place(pos, rot); var h := size * 0.5
	var bv := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9); var i := h - Vector3.ONE * bv
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[ax] = sg
			var p: Array[Vector3] = []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var c := Vector3.ZERO; c[ax] = h[ax] * sg; c[u] = i[u] * q[0]; c[v] = i[v] * q[1]; p.append(c)
			_quad(s, t, p[0], p[1], p[2], p[3], n)
	if bv <= 0.0: return self
	for ax in 3:                                           # 12 edge bevels, running along ax
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for su in [-1.0, 1.0]: for sv in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[u] = su; n[v] = sv; n = n.normalized()
			var p: Array[Vector3] = []
			for q in [[-1, 0], [1, 0], [1, 1], [-1, 1]]:
				var c := Vector3.ZERO; c[ax] = i[ax] * q[0]
				c[u] = (h[u] if q[1] == 0 else i[u]) * su; c[v] = (i[v] if q[1] == 0 else h[v]) * sv; p.append(c)
			_quad(s, t, p[0], p[1], p[2], p[3], n)
	for sx in [-1.0, 1.0]: for sy in [-1.0, 1.0]: for sz in [-1.0, 1.0]:
		var g := Vector3(sx, sy, sz); var n := g.normalized()
		_tri(s, t, Vector3(h.x, i.y, i.z) * g, Vector3(i.x, h.y, i.z) * g, Vector3(i.x, i.y, h.z) * g, n, n, n)
	return self

## Solid of revolution. profile = (radius, height) points from bottom to top, around +Y before `rot`.
func lathe(profile: PackedVector2Array, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 20, smooth := false) -> MeshKit:
	var s := _surf(mat); var t := xf * _place(pos, rot)
	for j in range(profile.size() - 1):
		var p := profile[j]; var q := profile[j + 1]
		var d := q - p
		if d.length_squared() < 1e-10: continue
		var n2 := Vector2(d.y, -d.x).normalized(); var np := n2; var nq := n2
		if smooth:
			if j > 0: var e := p - profile[j - 1]; np = (n2 + Vector2(e.y, -e.x).normalized()).normalized()
			if j + 2 < profile.size(): var e := profile[j + 2] - q; nq = (n2 + Vector2(e.y, -e.x).normalized()).normalized()
		for i in seg:
			var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
			var c0 := Vector3(cos(a0), 0, sin(a0)); var c1 := Vector3(cos(a1), 0, sin(a1))
			var y := Vector3.UP
			var p0 := c0 * p.x + y * p.y; var p1 := c1 * p.x + y * p.y; var q0 := c0 * q.x + y * q.y; var q1 := c1 * q.x + y * q.y
			var np0 := c0 * np.x + y * np.y; var np1 := c1 * np.x + y * np.y; var nq0 := c0 * nq.x + y * nq.y; var nq1 := c1 * nq.x + y * nq.y
			if p.x > 1e-5: _tri(s, t, p0, p1, q1, np0, np1, nq1)
			if q.x > 1e-5: _tri(s, t, p0, q1, q0, np0, nq1, nq0)
	return self

## Cylinder or cone along +Y (use rot to lay it down). r2 = top radius, -1 for the same.
func cyl(r: float, height: float, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 20, bevel := 0.01, r2 := -1.0) -> MeshKit:
	if r2 < 0.0: r2 = r
	var h := height * 0.5; var b := minf(bevel, minf(maxf(r, r2) * 0.5, h * 0.9))
	return lathe(PackedVector2Array([Vector2(0, -h), Vector2(maxf(r - b, 0), -h), Vector2(r, -h + b), Vector2(r2, h - b), Vector2(maxf(r2 - b, 0), h), Vector2(0, h)]), pos, mat, rot, seg)
func capsule(r: float, height: float, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 20) -> MeshKit:
	var p := PackedVector2Array(); var h := maxf(height * 0.5 - r, 0.0)
	for i in 7: var a := -PI / 2 + PI / 2 * i / 6.0; p.append(Vector2(cos(a) * r, -h + sin(a) * r))
	for i in 7: var a := PI / 2 * i / 6.0; p.append(Vector2(cos(a) * r, h + sin(a) * r))
	return lathe(p, pos, mat, rot, seg, true)
func sphere(r: float, pos: Vector3, mat: Variant, seg := 18) -> MeshKit: return capsule(r, r * 2.0, pos, mat, Vector3.ZERO, seg)
## Flat ring / torus around +Y: R = centre radius, r = tube radius.
func ring(R: float, r: float, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 28, sides := 8) -> MeshKit:
	var p := PackedVector2Array()
	for i in sides + 1: var a := -TAU * i / sides; p.append(Vector2(R + cos(a) * r, -sin(a) * r))
	return lathe(p, pos, mat, rot, seg, true)
## Hollow tube wall (open ends).
func pipe_ring(r_out: float, r_in: float, height: float, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 28) -> MeshKit:
	var h := height * 0.5
	return lathe(PackedVector2Array([Vector2(r_in, -h), Vector2(r_out, -h), Vector2(r_out, h), Vector2(r_in, h), Vector2(r_in, -h)]), pos, mat, rot, seg)

## Round tube through points, corners filleted. Good for pipes, cables, handles.
func tube(points: PackedVector3Array, r: float, mat: Variant, seg := 10, fillet := 0.08) -> MeshKit:
	var pts := PackedVector3Array()
	for i in points.size():
		if i == 0 or i == points.size() - 1 or fillet <= 0.0: pts.append(points[i]); continue
		var a := points[i - 1] - points[i]; var b := points[i + 1] - points[i]
		var f := minf(fillet, minf(a.length(), b.length()) * 0.45)
		var p0 := points[i] + a.normalized() * f; var p1 := points[i] + b.normalized() * f
		for k in 5: var u := k / 4.0; pts.append(p0.lerp(points[i], u).lerp(points[i].lerp(p1, u), u))
	if pts.size() < 2: return self
	var s := _surf(mat); var prev_n := Vector3.ZERO; var rings: Array = []
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if d.length_squared() < 0.5: d = Vector3.UP
		var n := prev_n - d * prev_n.dot(d) if prev_n != Vector3.ZERO else d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		if n.length_squared() < 1e-6: n = d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP)
		n = n.normalized(); prev_n = n; var bn := d.cross(n)
		var ring_ := []
		for k in seg + 1: var a := TAU * k / seg; ring_.append(n * cos(a) + bn * sin(a))
		rings.append(ring_)
	for i in pts.size() - 1:
		for k in seg:
			var n0: Vector3 = rings[i][k]; var n1: Vector3 = rings[i][k + 1]; var m0: Vector3 = rings[i + 1][k]; var m1: Vector3 = rings[i + 1][k + 1]
			_tri(s, xf, pts[i] + n0 * r, pts[i] + n1 * r, pts[i + 1] + m1 * r, n0, n1, m1)
			_tri(s, xf, pts[i] + n0 * r, pts[i + 1] + m1 * r, pts[i + 1] + m0 * r, n0, m1, m0)
	return self

## A flat panel of `size` facing +Z before rot (screens, labels, decals).
func quad(size: Vector2, pos: Vector3, mat: Variant, rot := Vector3.ZERO) -> MeshKit:
	var h := size * 0.5
	_quad(_surf(mat), xf * _place(pos, rot), Vector3(-h.x, -h.y, 0), Vector3(h.x, -h.y, 0), Vector3(h.x, h.y, 0), Vector3(-h.x, h.y, 0), Vector3.BACK)
	return self
## Small bolt heads at the four corners of a rectangle facing +Z before rot.
func bolts(size: Vector2, pos: Vector3, mat: Variant = "steel_dark", r := 0.014, rot := Vector3.ZERO) -> MeshKit:
	var t := _place(pos, rot)
	for sx in [-0.5, 0.5]: for sy in [-0.5, 0.5]:
		cyl(r, r * 1.2, t * Vector3(size.x * sx, size.y * sy, r * 0.5), mat, rot + Vector3(90, 0, 0), 6, r * 0.25)
	return self

func mesh() -> ArrayMesh:
	var out: ArrayMesh = null
	for m in _st:
		var s: SurfaceTool = _st[m]; s.index(); s.generate_tangents()
		out = s.commit(out); out.surface_set_material(out.get_surface_count() - 1, m)
	return out if out else ArrayMesh.new()
func node(shadows := true) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh()
	if not shadows: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
