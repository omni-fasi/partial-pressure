extends RefCounted
## Builds animal and plant meshes: lofted bodies, fins, tubes, eyes, teeth, branching growths.
## Every mesh is one surface, so a creature costs one draw call. Vertex layout shared by all life shaders:
##   COLOR.rgb = skin colour (sRGB), COLOR.a = glow mask. A plain opaque Color means no glow; use alpha GLOW for full glow
##   UV  = surface coordinates: x along the part, y around it (0 back .. 1 belly; mirrored, so there is no seam)
##   UV2 = x flex weight (0 fixed .. 1 loose), y part id (ids below; +8 = the part hangs on the lower jaw)
## Animals face -Z, right is +X.
const SKIN := 0.0
const FIN := 1.0
const EYE := 2.0
const MOUTH := 3.0
const TOOTH := 4.0
const JAW := 8.0
const GLOW := 0.98

var verts := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var idx := PackedInt32Array()

func mark() -> Vector2i: return Vector2i(verts.size(), idx.size())

## Front faces are clockwise in Godot; everything here is wound so that (c-a)x(b-a) points outwards.
func _tri(a: int, b: int, c: int) -> void: idx.append(a); idx.append(b); idx.append(c)

## Copies everything added since mark `m` to the other side of the body (x -> -x).
func mirror(m: Vector2i) -> void:
	var off := verts.size() - m.x
	for i in range(m.x, m.x + off):
		var v := verts[i]; verts.append(Vector3(-v.x, v.y, v.z)); cols.append(cols[i]); uvs.append(uvs[i]); uv2s.append(uv2s[i])
	for i in range(m.y, idx.size(), 3): _tri(idx[i] + off, idx[i + 2] + off, idx[i + 1] + off)

## Moves everything added since `m`.
func place(m: Vector2i, t: Transform3D) -> void:
	for i in range(m.x, verts.size()): verts[i] = t * verts[i]

# ------------------------------------------------------------------------------------------------- curves
static func smooth_path(p: PackedVector3Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array(); var last := p.size() - 1
	for i in n + 1:
		var f := float(i) / n * last; var k := mini(int(f), last - 1)
		out.append(p[k].cubic_interpolate(p[k + 1], p[maxi(k - 1, 0)], p[mini(k + 2, last)], f - k))
	return out

## Monotone cubic through station values, so a profile never bulges past what was asked for.
static func _profile(st: Array, col: int, z: float) -> float:
	var n := st.size(); var k := 0
	while k < n - 2 and z > st[k + 1][0]: k += 1
	var h: float = st[k + 1][0] - st[k][0]
	var d: float = (st[k + 1][col] - st[k][col]) / h
	var m0 := d; var m1 := d
	if k > 0:
		var dp: float = (st[k][col] - st[k - 1][col]) / (st[k][0] - st[k - 1][0]); m0 = 0.0 if dp * d <= 0.0 else 2.0 * dp * d / (dp + d)
	if k < n - 2:
		var dn: float = (st[k + 2][col] - st[k + 1][col]) / (st[k + 2][0] - st[k + 1][0]); m1 = 0.0 if dn * d <= 0.0 else 2.0 * dn * d / (dn + d)
	var t := clampf((z - st[k][0]) / h, 0.0, 1.0); var t2 := t * t; var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * st[k][col] + (t3 - 2.0 * t2 + t) * h * m0 + (3.0 * t2 - 2.0 * t3) * st[k + 1][col] + (t3 - t2) * h * m1

# ------------------------------------------------------------------------------------------------- parts
## Body along Z. Stations [z, centre_y, half_width, up, down, squareness(1 = ellipse, <1 boxier)], nose to tail.
## paint(t 0..1 along, a 0 back..1 belly, p) -> Color with glow in alpha.
func loft(st: Array, rings: int, seg: int, paint: Callable, part := SKIN, flex := Callable()) -> void:
	var z0: float = st[0][0]; var z1: float = st[st.size() - 1][0]; var base := verts.size()
	for i in rings + 1:
		var t := float(i) / rings
		t = lerpf(t, 0.5 - 0.5 * cos(PI * t), 0.55)                           # more rings where noses and tail stalks curve
		var z := lerpf(z0, z1, t)
		var cy := _profile(st, 1, z); var w := _profile(st, 2, z); var up := _profile(st, 3, z); var dn := _profile(st, 4, z); var e := _profile(st, 5, z)
		for j in seg:
			var th := TAU * j / seg - PI * 0.5
			var c := cos(th); var s := sin(th)
			var p := Vector3(w * signf(c) * pow(absf(c), e), cy + (up if s > 0.0 else dn) * signf(s) * pow(absf(s), e), z)
			var a := 0.5 - 0.5 * s
			verts.append(p); cols.append(paint.call(t, a, p)); uvs.append(Vector2(t, a))
			uv2s.append(Vector2(flex.call(t) if flex.is_valid() else 0.0, part))
	for i in rings: for j in seg:
		var a := base + i * seg + j; var b := base + i * seg + (j + 1) % seg; var c := a + seg; var d := b + seg
		_tri(a, d, b); _tri(a, c, d)

## Curved sheet between a root line and a tip line. thick > 0 makes a solid blade (sharks, whales); 0 a thin rayed fin.
## o: thick nu nv bulge(Vector3) flex rays(0 = plain skin) scallop round(0..1 rounds the outer corners) part
func fin(root: PackedVector3Array, tip: PackedVector3Array, c0: Color, c1: Color, o := {}) -> void:
	var nu: int = o.get("nu", 8); var nv: int = o.get("nv", 5); var thick: float = o.get("thick", 0.0); var bulge: Vector3 = o.get("bulge", Vector3.ZERO)
	var flex: float = o.get("flex", 1.0); var rays: float = o.get("rays", 9.0 if thick <= 0.0 else 0.0); var scallop: float = o.get("scallop", 0.0); var part: float = o.get("part", FIN); var rnd: float = o.get("round", 0.14 if thick <= 0.0 else 0.0)
	var r := smooth_path(root, nu); var q := smooth_path(tip, nu); var n := (r[nu] - r[0]).cross(q[nu / 2] - r[nu / 2]).normalized()
	var sides := 2 if thick > 0.0 else 1
	for sd in sides:
		var base := verts.size(); var sg := 1.0 if sd == 0 else -1.0
		for i in nu + 1:
			var u := float(i) / nu
			for j in nv + 1:
				var v := float(j) / nv
				var vv := v * (1.0 - scallop * (0.5 - 0.5 * cos(u * rays * TAU)) * v) * (1.0 - rnd * pow(absf(u * 2.0 - 1.0), 2.6))
				var p := r[i].lerp(q[i], vv) + bulge * sin(PI * v) 
				if thick > 0.0: p += n * sg * thick * pow(sin(PI * pow(u, 0.62)), 0.75) * (1.0 - v * 0.88) * (0.0 if i == 0 or i == nu or j == nv else 1.0)
				verts.append(p); cols.append(c0.lerp(c1, v)); uvs.append(Vector2(u * rays if rays > 0.0 else 0.5, v)); uv2s.append(Vector2(flex * v, part))
		for i in nu: for j in nv:
			var a := base + i * (nv + 1) + j; var b := a + 1; var c := a + nv + 1; var d := c + 1
			if sd == 0: _tri(a, b, d); _tri(a, d, c)
			else: _tri(a, d, b); _tri(a, c, d)

## Round tube through points; radii and flex are sampled along it.
func tube(pts: PackedVector3Array, r0: float, r1: float, c0: Color, c1: Color, o := {}) -> void:
	var seg: int = o.get("seg", 6); var n: int = o.get("n", 0); var f0: float = o.get("f0", 0.0); var f1: float = o.get("f1", 0.0); var part: float = o.get("part", SKIN)
	var pw: float = o.get("pow", 1.0); var fpow: float = o.get("fpow", 1.0); var knob: float = o.get("knob", 0.0); var u0: float = o.get("u0", 0.0)
	var p := smooth_path(pts, n) if n > 0 else pts
	var base := verts.size(); var last := p.size() - 1; var prev := Vector3.ZERO
	for i in last + 1:
		var t := float(i) / last
		var d := (p[mini(i + 1, last)] - p[maxi(i - 1, 0)]).normalized()
		var x := prev - d * prev.dot(d) if prev != Vector3.ZERO else d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		x = x.normalized(); prev = x; var y := d.cross(x)
		var r := lerpf(r0, r1, pow(t, pw)) * (1.0 + knob * sin(t * 40.0))
		for j in seg:
			var a := TAU * j / seg
			verts.append(p[i] + (x * cos(a) + y * sin(a)) * r); cols.append(c0.lerp(c1, t)); uvs.append(Vector2(u0 + t * 0.98, absf(j * 2.0 / seg - 1.0)))
			uv2s.append(Vector2(lerpf(f0, f1, pow(t, fpow)), part))
	for i in last: for j in seg:
		var a := base + i * seg + j; var b := base + i * seg + (j + 1) % seg
		_tri(a, b + seg, b); _tri(a, a + seg, b + seg)
	if o.get("cap", true):
		var tipv := verts.size()
		verts.append(p[last]); cols.append(c1); uvs.append(Vector2(u0 + 0.98, 0)); uv2s.append(Vector2(f1, part))
		for j in seg: _tri(base + last * seg + j, tipv, base + last * seg + (j + 1) % seg)

## Ball with its pole along `out`. UV.y runs 0 (pole) .. 1 so the eye shader can draw pupil and iris; also used for bulbs.
func ball(pos: Vector3, r: float, out: Vector3, color: Color, part := EYE, seg := 12, rings := 7, stretch := Vector3.ONE, flex := 0.0) -> void:
	var z := out.normalized(); var x := z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).normalized(); var y := z.cross(x)
	var base := verts.size()
	for i in rings + 1:
		var a := PI * i / rings
		for j in seg:
			var b := TAU * j / seg
			var o := (x * cos(b) + y * sin(b)) * sin(a) + z * cos(a)
			verts.append(pos + o * r * stretch); cols.append(color); uvs.append(Vector2(absf(j * 2.0 / seg - 1.0), float(i) / rings)); uv2s.append(Vector2(flex, part))
	for i in rings: for j in seg:
		var a := base + i * seg + j; var b := base + i * seg + (j + 1) % seg
		_tri(a, b, b + seg); _tri(a, b + seg, a + seg)

## Leaf or frond: a strip from `pos` along `dir`, drooping, optionally ruffled. h = height weight at its root (plants bend by it).
func leaf(pos: Vector3, dir: Vector3, side: Vector3, length: float, width: float, c0: Color, c1: Color, o := {}) -> void:
	var seg: int = o.get("seg", 4); var droop: float = o.get("droop", 0.3); var ruffle: float = o.get("ruffle", 0.0); var h0: float = o.get("h0", 0.0); var h1: float = o.get("h1", h0)
	var b1: float = o.get("b1", 1.0); var wide: float = o.get("wide", 0.35); var strap: float = o.get("strap", 0.0); var base := verts.size(); var n := side.cross(dir).normalized(); var p := pos; var d := dir.normalized()
	for i in seg + 1:
		var t := float(i) / seg; var w := width * (pow(t / wide, 0.7) if t < wide else pow(1.0 - (t - wide) / (1.0 - wide), 0.75)) + width * 0.10 * (1.0 - t)
		w = lerpf(w, width * minf(1.0, t / 0.07 + 0.25) * (1.0 - pow(t, 5.0) * 0.8), strap)              # strap blades: even width, blunt end
		for s: float in [-0.5, 0.5]:
			var r := n * ruffle * width * sin(i * 2.4 + s * 3.0)
			verts.append(p + side * s * w + r); cols.append(c0.lerp(c1, t)); uvs.append(Vector2(t, s + 0.5)); uv2s.append(Vector2(lerpf(h0, h1, t), b1 * t))
		d = (d + Vector3.DOWN * droop / seg).normalized(); p += d * length / seg
	for i in seg:
		var a := base + i * 2; _tri(a, a + 1, a + 3); _tri(a, a + 3, a + 2)

## Needle or triangular tooth: a four-sided spike.
func tooth(pos: Vector3, dir: Vector3, length: float, r: float, on_jaw := false, color := Color(0.88, 0.86, 0.76)) -> void:
	var d := dir.normalized(); var x := d.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.UP).normalized(); var y := d.cross(x); var base := verts.size()
	for j in 4:
		var a := TAU * j / 4
		verts.append(pos + (x * cos(a) + y * sin(a)) * r); cols.append(color.darkened(0.25)); uvs.append(Vector2.ZERO); uv2s.append(Vector2(0, TOOTH + (JAW if on_jaw else 0.0)))
	verts.append(pos + d * length); cols.append(color); uvs.append(Vector2(1, 0)); uv2s.append(Vector2(0, TOOTH + (JAW if on_jaw else 0.0)))
	for j in 4: _tri(base + j, base + 4, base + (j + 1) % 4)

## Solid of revolution around +Y with a wobble; profile = (radius, height). inner = colour used where the profile runs back down (the inside).
func vase(profile: PackedVector2Array, pos: Vector3, seg: int, paint: Callable, o := {}) -> void:
	var ridges: float = o.get("ridges", 0.0); var amp: float = o.get("amp", 0.0); var part: float = o.get("part", SKIN); var tilt: Basis = o.get("basis", Basis.IDENTITY)
	var f1: float = o.get("f1", 0.0); var base := verts.size(); var n := profile.size(); var top := 0.001
	for q in profile: top = maxf(top, q.y)
	for i in n:
		var t := float(i) / (n - 1)
		for j in seg:
			var a := TAU * j / seg
			var r := profile[i].x * (1.0 + amp * sin(a * ridges) * minf(1.0, t * 4.0))
			var p := Vector3(cos(a) * r, profile[i].y, sin(a) * r)
			verts.append(pos + tilt * p); cols.append(paint.call(t, float(j) / seg, p)); uvs.append(Vector2(t, absf(j * 2.0 / seg - 1.0))); uv2s.append(Vector2(f1 * clampf(profile[i].y / top, 0, 1), part))
	for i in n - 1: for j in seg:
		var a := base + i * seg + j; var b := base + i * seg + (j + 1) % seg
		_tri(a, b, b + seg); _tri(a, b + seg, a + seg)

# ------------------------------------------------------------------------------------------------- output
func mesh() -> ArrayMesh:
	var nr := PackedVector3Array(); nr.resize(verts.size())
	for i in range(0, idx.size(), 3):
		var a := idx[i]; var b := idx[i + 1]; var c := idx[i + 2]
		var n := (verts[c] - verts[a]).cross(verts[b] - verts[a])               # area weighted
		nr[a] += n; nr[b] += n; nr[c] += n
	for i in cols.size():
		if cols[i].a > 0.99: cols[i].a = 0.0
	for i in nr.size(): nr[i] = nr[i].normalized() if nr[i].length_squared() > 1e-18 else Vector3.UP
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_COLOR] = cols; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_TEX_UV2] = uv2s; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
func tris() -> int: return idx.size() / 3
