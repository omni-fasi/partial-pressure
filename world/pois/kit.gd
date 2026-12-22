extends MeshKit
## A MeshKit for worker threads. Materials are named, never made (Mats lives on the main thread), so a find can be modelled
## off the main thread and only turned into an ArrayMesh there. Names are Mats names, "t:<mats name>:<rrggbb>" for a tint or
## "g:<rrggbb>:<energy>" for a glow. It also gathers what only the main thread may make: collision boxes, painted text and
## props (crates, papers, scrap, lamps, drawings), and the faces that marine growth settles on.
const UPV := Vector3.UP

var pos := Vector3.ZERO                    ## world position of the find's origin (on the ground)
var yaw := 0.0
var depth := 0.0                           ## m, positive down
var age := 1                               ## 0 a few years down .. 3 a century
var rng := RandomNumberGenerator.new()
var boxes: Array = []                      ## [size: Vector3, Transform3D] in the find's frame
var texts: Array = []                      ## [text, Transform3D, height, Color]
var props: Array = []                      ## Dictionary per prop, see loot() note() scrap() beacon() drawings() crate()
var patches: Array = []                    ## [Transform3D (centre, +Y out of the face), Vector2 size]: growth sits here
var hangs: Array = []                      ## [Transform3D (centre, -Y down), Vector2 size]: rusticles hang here

static func tint(name: String, c: Color) -> String: return "t:%s:%s" % [name, c.to_html(false)]
static func glow(c: Color, energy := 2.0) -> String: return "g:%s:%.2f" % [c.to_html(false), energy]

## Families: many names share one surface and one material, the colour rides on the vertices. A find then draws in a
## handful of calls however many paints and growths it wears. Colours are sRGB albedo.
const FAM := {
	"paint_white": ["vc:paint", Color(0.86, 0.85, 0.80)], "paint_orange": ["vc:paint", Color(0.93, 0.36, 0.09)],
	"paint_yellow": ["vc:paint", Color(0.94, 0.68, 0.12)], "paint_teal": ["vc:paint", Color(0.16, 0.36, 0.38)],
	"paint_dark": ["vc:paint", Color(0.19, 0.21, 0.23)], "paint_green": ["vc:paint", Color(0.40, 0.49, 0.42)],
	"paint_grey": ["vc:paint", Color(0.40, 0.43, 0.44)], "paint_red": ["vc:paint", Color(0.62, 0.07, 0.04)],
	"rubber": ["vc:rubber", Color(0.19, 0.19, 0.20)], "rubber_orange": ["vc:rubber", Color(0.86, 0.34, 0.10)], "black": ["vc:rubber", Color(0.17, 0.175, 0.185)],
	"concrete": ["vc:matte", Color(0.46, 0.46, 0.44)], "insulation": ["vc:matte", Color(0.55, 0.52, 0.45)],
}
var _col := Color.WHITE

## The material for a surface name. Main thread only. Paint on the seabed has lost its gloss.
static var _fams := {}
static func resolve(key: String) -> Material:
	if key.begins_with("vc:"):
		if not _fams.has(key): _fams[key] = _family(key)
		return _fams[key]
	if key.begins_with("t:"):
		var p := key.split(":")
		return Mats.tint(p[1], Color(p[2]))
	if key.begins_with("g:"):
		var p := key.split(":")
		return Mats.glow(Color(p[1]), float(p[2]))
	return Mats.get_mat(key)
static func _family(key: String) -> StandardMaterial3D:
	var m: StandardMaterial3D
	match key:
		"vc:paint": m = Mats.get_mat("paint_white").duplicate(); m.clearcoat_enabled = false; m.roughness = 0.86
		"vc:rubber": m = Mats.get_mat("rubber").duplicate()
		_:                                                    # growth, wood, fabric, stone, silt: matte, a little relief, no photo
			m = StandardMaterial3D.new(); m.roughness = 0.93
			var n := "res://assets/textures/concrete_normal.jpg"
			if ResourceLoader.exists(n): m.normal_enabled = true; m.normal_texture = load(n); m.normal_scale = 0.9
			m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 0.9
	m.albedo_color = Color.WHITE; m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.resource_name = key
	return m

func _surf(mat: Variant) -> SurfaceTool:
	var key: String = mat if mat is String else "steel"
	var fam := key; _col = Color.WHITE
	if key.begins_with("t:"):
		var p := key.split(":")
		if FAM.has(p[1]): fam = FAM[p[1]][0]; _col = Color(p[2])
	elif FAM.has(key): fam = FAM[key][0]; _col = FAM[key][1]
	if not _st.has(fam):
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _st[fam] = s
	return _st[fam]

## MeshKit's triangle with the family colour on every vertex.
func _tri(s: SurfaceTool, t: Transform3D, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var v := b; b = c; c = v; v = nb; nb = nc; nc = v
	for e in [[a, na], [b, nb], [c, nc]]:
		s.set_color(_col); s.set_normal((t.basis * e[1]).normalized()); s.set_uv(Vector2(e[0].x + e[0].z, e[0].y)); s.add_vertex(t * e[0])

## Surface arrays per material name, ready for ArrayMesh.add_surface_from_arrays.
func arrays() -> Dictionary:
	var out := {}
	for key: String in _st:
		var s: SurfaceTool = _st[key]; s.index(); s.generate_tangents(); out[key] = s.commit_to_arrays()
	return out

func tri_count() -> int:
	var n := 0
	for key: String in _st:
		var a: Array = (_st[key] as SurfaceTool).commit_to_arrays()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += ix.size() / 3 if ix.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n

# ---- the ground ---------------------------------------------------------------------------------------------------------
## Ground height under a point of the find's frame, as a local y.
func gy(x: float, z: float) -> float:
	var w := pos + Basis(UPV, yaw) * Vector3(x, 0.0, z)
	return WorldGen.height(w.x, w.z) - pos.y
## The point on the ground under (x, z), sunk by `sink`.
func on_ground(x: float, z: float, sink := 0.0) -> Vector3: return Vector3(x, gy(x, z) - sink, z)

# ---- solid parts --------------------------------------------------------------------------------------------------------
## A box that also collides, and grows things on whichever face looks up (and hangs rusticles under it when deep and old).
func solid(size: Vector3, at: Vector3, mat: Variant, bevel := 0.015, rot := Vector3.ZERO, grow := true) -> void:
	box(size, at, mat, bevel, rot)
	var t := xf * _place(at, rot)
	boxes.append([size, t])
	if grow: faces(size, t)
## Collision only.
func block(size: Vector3, at: Vector3, rot := Vector3.ZERO) -> void:
	boxes.append([size, xf * _place(at, rot)])

## Registers the most upward and most downward faces of a box (frame t) as growth and rusticle patches.
func faces(size: Vector3, t: Transform3D) -> void:
	var best := -2.0; var worst := 2.0; var up_i := 0; var dn_i := 0
	var axes := [t.basis.x, t.basis.y, t.basis.z]
	for i in 3:
		var d: float = (axes[i] as Vector3).normalized().y
		if d > best: best = d; up_i = i
		if -d > best: best = -d; up_i = i + 3
		if d < worst: worst = d; dn_i = i
		if -d < worst: worst = -d; dn_i = i + 3
	if best > 0.55: _face(size, t, up_i, patches)
	if worst < -0.55: _face(size, t, dn_i, hangs)

## Face `i` (0..2 = +x +y +z, 3..5 = -x -y -z) of a box as a patch frame whose +Y points out of the face.
func _face(size: Vector3, t: Transform3D, i: int, into: Array) -> void:
	var ax := i % 3; var sg := 1.0 if i < 3 else -1.0
	var n := Vector3.ZERO; n[ax] = sg
	var u := (ax + 1) % 3; var v := (ax + 2) % 3
	var e := Vector2(size[u], size[v])
	if e.x * e.y < 0.04: return
	var cu := Vector3.ZERO; cu[u] = 1.0
	var cv := Vector3.ZERO; cv[v] = 1.0
	var c := Vector3.ZERO; c[ax] = size[ax] * 0.5 * sg
	var b := Basis(cu, n, cv)                                   # x along u, y out, z along v (in the box's own frame)
	if b.determinant() < 0.0: b = Basis(cv, n, cu); e = Vector2(e.y, e.x)
	var f := t * Transform3D(b, c)
	into.append([f.orthonormalized(), e])

## An explicit patch: growth over `size` (x, z) at `at`, its +Y turned by `rot`.
func patch(size: Vector2, at: Vector3, rot := Vector3.ZERO) -> void:
	patches.append([(xf * _place(at, rot)).orthonormalized(), size])

# ---- things the main thread makes -------------------------------------------------------------------------------------
## Painted letters, `at` and `rot` in the current frame. Text faces +Z before rot.
func label(text: String, at: Vector3, rot: Vector3, height: float, color := Color(0.92, 0.9, 0.84)) -> void:
	texts.append([text, xf * _place(at, rot), height, color])

func _prop(d: Dictionary, at: Vector3, rot_y: float) -> Dictionary:
	d["xf"] = xf * Transform3D(Basis(UPV, rot_y), at); props.append(d)
	return d
## A crate or case to search. `table` names a loot table in loot.gd; style: crate, case, bag, locker, suitcase, drum.
func loot(key: String, title: String, table: String, at: Vector3, rot_y := 0.0, style := "crate") -> void:
	_prop({"type": "loot", "key": key, "title": title, "table": table, "style": style}, at, rot_y)
## Something written. `log_id` is a key of data/logs; style: papers, tag, jar, box, clipboard, plate.
func note(log_id: String, what: String, at: Vector3, rot_y := 0.0, style := "papers") -> void:
	_prop({"type": "note", "log": log_id, "what": what, "style": style}, at, rot_y)
## Twisted metal the cutter turns into salvage.
func scrap(key: String, at: Vector3, rot_y := 0.0, n := 4, variant := 0) -> void:
	_prop({"type": "scrap", "key": key, "n": n, "variant": variant}, at, rot_y)
## A lamp that still works. opts as Props.Beacon.
func beacon(at: Vector3, color: Color, pattern := "flash", period := 2.5, opts := {}) -> void:
	_prop({"type": "beacon", "color": color, "pattern": pattern, "period": period, "opts": opts}, at, 0.0)
## Where a placed blueprint is kept (only drawn when this find holds one).
func drawings(title: String, at: Vector3, rot_y := 0.0, style := "tube") -> void:
	_prop({"type": "drawings", "title": title, "style": style}, at, rot_y)
## A spot for a heavy crate that needs a lift bag (made only when world/finds/heavy_crate.gd exists).
func crate(key: String, at: Vector3, rot_y := 0.0) -> void:
	_prop({"type": "heavy", "key": key}, at, rot_y)

# ---- shapes this game keeps needing ------------------------------------------------------------------------------------
## A chain of links from a to b, sagging by `sag`. Neighbouring links stand at right angles, as real ones do.
func chain(a: Vector3, b: Vector3, link := 0.09, mat: Variant = "rust", sag := 0.0) -> void:
	var n := maxi(2, int((b - a).length() / (link * 1.5)))
	for i in n:
		var p0 := _sag(a, b, float(i) / n, sag); var p1 := _sag(a, b, float(i + 1) / n, sag)
		var f := (p1 - p0).normalized()
		var x := f.cross(UPV if absf(f.y) < 0.95 else Vector3.RIGHT).normalized(); var z := x.cross(f).normalized()
		var bas := Basis(x, z, f * 1.5) if i % 2 == 0 else Basis(z, x, f * 1.5)
		var o := xf; xf = o * Transform3D(bas, (p0 + p1) * 0.5)
		ring(link * 0.5, link * 0.14, Vector3.ZERO, mat, Vector3.ZERO, 8, 4)
		xf = o
static func _sag(a: Vector3, b: Vector3, u: float, sag: float) -> Vector3: return a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u)
## A rope or cable as a sagging tube.
func rope(a: Vector3, b: Vector3, r: float, mat: Variant, sag := 0.0, seg := 6) -> void:
	var pts := PackedVector3Array()
	for i in 9:
		var u := i / 8.0
		pts.append(a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u))
	tube(pts, r, mat, seg, 0.0)
## A gas cylinder standing at `at` (bottom), turned by rot.
func bottle(at: Vector3, rot: Vector3, r := 0.09, h := 0.7, band := "paint_white", body := "paint_yellow") -> void:
	var t := _place(at, rot)
	cyl(r, h * 0.82, t * Vector3(0, h * 0.41, 0), body, rot, 10, 0.03)
	cyl(r * 0.98, h * 0.12, t * Vector3(0, h * 0.86, 0), band, rot, 10, 0.03, r * 0.55)
	cyl(r * 0.22, h * 0.1, t * Vector3(0, h * 0.96, 0), "brass", rot, 6, 0.01)
## A lattice of square-section members between corner points (a crane boom, a frame).
func truss(a: Vector3, b: Vector3, w: float, bays: int, mat: Variant, m := 0.06) -> void:
	var d := b - a; var l := d.length(); var f := d / l
	var side := f.cross(UPV if absf(f.y) < 0.95 else Vector3.RIGHT).normalized(); var up := side.cross(f).normalized()
	var c := [side * w * 0.5 + up * w * 0.5, -side * w * 0.5 + up * w * 0.5, -side * w * 0.5 - up * w * 0.5, side * w * 0.5 - up * w * 0.5]
	for k in 4: beam(a + c[k], b + c[k], m, mat)
	for i in bays + 1:
		var p := a + d * (float(i) / bays)
		for k in 4: beam(p + c[k], p + c[(k + 1) % 4], m * 0.7, mat)
		if i < bays:
			var q := a + d * (float(i + 1) / bays)
			for k in 4: beam(p + c[k], q + c[(k + 1) % 4], m * 0.55, mat)
## A straight square bar between two points.
func beam(a: Vector3, b: Vector3, m: float, mat: Variant) -> void:
	var d := b - a; var l := d.length()
	if l < 0.01: return
	var f := d / l
	var x := f.cross(UPV if absf(f.y) < 0.95 else Vector3.RIGHT).normalized(); var z := x.cross(f).normalized()
	var o := xf; xf = o * Transform3D(Basis(x, f, z), (a + b) * 0.5)
	box(Vector3(m, l, m), Vector3.ZERO, mat, 0.0)
	xf = o
