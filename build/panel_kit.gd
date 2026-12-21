extends MeshKit
## MeshKit for built things: colours come from one palette and end up in ONE surface with one shader (panel.gdshader).
## Works in a panel's own frame: x right, y up, z out of the face towards the viewer.
const E := 0.0; const M := 1.0; const F := 2.0; const R := 3.0; const PL := 4.0; const GR := 5.0; const L := 6.0; const HZ := 7.0
const PAL := {
	"cream": [0.80, 0.755, 0.645, E], "cream2": [0.70, 0.655, 0.55, E], "sage": [0.37, 0.455, 0.405, E], "sage2": [0.285, 0.36, 0.325, E],
	"white": [0.83, 0.82, 0.76, E], "white2": [0.70, 0.70, 0.655, E], "orange": [0.87, 0.36, 0.10, E], "ochre": [0.83, 0.60, 0.17, E],
	"enamel": [0.78, 0.765, 0.705, E], "orange2": [0.74, 0.27, 0.07, E], "gunmetal": [0.205, 0.225, 0.235, E],
	"redlead": [0.44, 0.175, 0.125, E], "dark": [0.155, 0.175, 0.18, E], "blue": [0.20, 0.40, 0.55, E], "bluegrey": [0.42, 0.485, 0.52, E],
	"paper": [0.86, 0.83, 0.74, E], "red": [0.66, 0.12, 0.09, E], "black": [0.05, 0.055, 0.06, E], "foam": [0.80, 0.47, 0.15, E], "green": [0.16, 0.42, 0.27, E],
	"steel": [0.80, 0.82, 0.84, M], "steel2": [0.40, 0.43, 0.46, M], "brass": [0.86, 0.66, 0.28, M], "copper": [0.80, 0.45, 0.27, M],
	"ti": [0.60, 0.615, 0.61, M], "ti2": [0.40, 0.42, 0.435, M], "zinc": [0.66, 0.68, 0.69, M],
	"pad": [0.72, 0.625, 0.47, F], "pad2": [0.55, 0.34, 0.19, F], "pad3": [0.40, 0.45, 0.47, F], "canvas": [0.42, 0.40, 0.28, F],
	"rubber": [0.09, 0.09, 0.095, R], "mat": [0.13, 0.135, 0.135, R], "cable": [0.075, 0.075, 0.08, R],
	"tread": [0.36, 0.375, 0.37, PL], "tread2": [0.27, 0.30, 0.295, PL], "grid": [0.42, 0.45, 0.47, GR], "hazard": [1, 1, 1, HZ],
	"lamp_g": [0.30, 0.85, 0.42, L], "lamp_a": [1.0, 0.62, 0.16, L], "lamp_r": [0.95, 0.12, 0.07, L], "lamp_off": [0.10, 0.11, 0.11, E],
	# line colours, the same as the port collars on the machines (DevKit.PORT_COLOR)
	"l_power": [0.90, 0.63, 0.09, R], "l_gas": [0.14, 0.35, 0.72, E], "l_water": [0.05, 0.52, 0.47, E], "l_data": [0.56, 0.58, 0.60, R],
}
static var _mat: ShaderMaterial

static func color(id: String) -> Color:
	var c: Array = PAL[id]
	return Color(c[0], c[1], c[2])

static func material() -> ShaderMaterial:
	if _mat: return _mat
	_mat = ShaderMaterial.new(); _mat.shader = load("res://build/panel.gdshader"); _mat.resource_name = "panel"
	for e in [["paint_n", "hull_paint_normal"], ["paint_r", "hull_paint_rough"], ["bare_a", "hull_bare_albedo"], ["fabric_n", "insulation_normal"], ["plate_n", "floor_grate_normal"], ["rust_a", "rust_albedo"]]:
		var p: String = "res://assets/textures/%s.jpg" % e[1]
		if ResourceLoader.exists(p): _mat.set_shader_parameter(e[0], load(p))
	_mat.set_shader_parameter("noise_t", noise_tex(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5))
	_mat.set_shader_parameter("crack_t", noise_tex(FastNoiseLite.TYPE_CELLULAR, 0.022, 9))
	return _mat

static var _noise := {}
static func noise_tex(type: int, freq: float, seed_: int) -> ImageTexture:
	var k := "%d %f" % [type, freq]
	if _noise.has(k): return _noise[k]
	var n := FastNoiseLite.new(); n.noise_type = type as FastNoiseLite.NoiseType; n.frequency = freq; n.seed = seed_
	if type == FastNoiseLite.TYPE_CELLULAR:
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB; n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.domain_warp_enabled = true; n.domain_warp_amplitude = 14.0; n.domain_warp_frequency = 0.02
	else: n.fractal_octaves = 4
	var img := n.get_seamless_image(256, 256); img.generate_mipmaps()
	_noise[k] = ImageTexture.create_from_image(img)
	return _noise[k]

func _surf(mat: Variant) -> SurfaceTool:
	if not (mat is String and PAL.has(mat)): return super(mat)
	var m := material()
	if not _st.has(m):
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _st[m] = s
	var c: Array = PAL[mat]
	_st[m].set_color(Color(c[0], c[1], c[2], c[3] / 7.0))
	return _st[m]

func mesh() -> ArrayMesh:                          ## no tangents: nothing here needs them
	var out: ArrayMesh = null
	for m in _st:
		var s: SurfaceTool = _st[m]; s.index(); out = s.commit(out); out.surface_set_material(out.get_surface_count() - 1, m)
	return out if out else ArrayMesh.new()

# ------------------------------------------------------------------------------------------------- outlines (counter-clockwise)
static func round_rect(w: float, h: float, r: float, at := Vector2.ZERO, seg := 5) -> PackedVector2Array:
	var o := PackedVector2Array(); r = minf(r, minf(w, h) * 0.499)
	for q in 4:
		var c := Vector2((w * 0.5 - r) * (1.0 if q == 0 or q == 3 else -1.0), (h * 0.5 - r) * (1.0 if q < 2 else -1.0))
		for i in seg + 1:
			var a := PI * 0.5 * (q + float(i) / seg); o.append(at + c + Vector2(cos(a), sin(a)) * r)
	return o
static func circle(r: float, n := 28, at := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n: o.append(at + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r)
	return o
static func _normals(o: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(); var n := o.size()
	for i in n:
		var a := (o[i] - o[(i + n - 1) % n]).normalized(); var b := (o[(i + 1) % n] - o[i]).normalized()
		out.append((Vector2(a.y, -a.x) + Vector2(b.y, -b.x)).normalized())
	return out
static func grow(o: PackedVector2Array, by: float) -> PackedVector2Array:
	var n := _normals(o); var out := PackedVector2Array()
	for i in o.size(): out.append(o[i] + n[i] * by)
	return out

## Runs a cross-section around a closed outline. profile = (distance outwards, z) from the inner edge over the top to the outer edge.
func sweep(o: PackedVector2Array, profile: PackedVector2Array, mat: Variant) -> void:
	var s := _surf(mat); var nn := _normals(o); var n := o.size()
	for j in profile.size() - 1:
		var p := profile[j]; var q := profile[j + 1]; var d := (q - p).normalized()
		if d == Vector2.ZERO: continue
		for i in n:
			var i2 := (i + 1) % n
			var a := _v(o[i] + nn[i] * p.x, p.y); var b := _v(o[i2] + nn[i2] * p.x, p.y)
			var c := _v(o[i2] + nn[i2] * q.x, q.y); var e := _v(o[i] + nn[i] * q.x, q.y)
			var na := _v(nn[i] * -d.y, d.x); var nb := _v(nn[i2] * -d.y, d.x)
			_tri(s, xf, a, b, c, na, nb, nb); _tri(s, xf, a, c, e, na, nb, na)
static func _v(p: Vector2, z: float) -> Vector3: return Vector3(p.x, p.y, z)

## Flat sheet between a rectangle and a convex hole, facing +Z (or -Z).
func plate_hole(lo: Vector2, hi: Vector2, o: PackedVector2Array, z: float, mat: Variant, face := 1.0) -> void:
	var fine := PackedVector2Array()                         # long straight edges could skip a whole side of the rectangle
	for i in o.size():
		var a := o[i]; var b := o[(i + 1) % o.size()]; var m := maxi(1, ceili(a.distance_to(b) / 0.25))
		for j in m: fine.append(a.lerp(b, float(j) / m))
	o = fine
	var s := _surf(mat); var nz := Vector3(0, 0, face); var n := o.size(); var c := (o[0] + o[n / 2]) * 0.5
	var q := PackedVector2Array(); var side := PackedInt32Array()
	for p in o:
		var d := p - c; var tx := INF; var ty := INF
		if absf(d.x) > 1e-6: tx = ((hi.x if d.x > 0.0 else lo.x) - c.x) / d.x
		if absf(d.y) > 1e-6: ty = ((hi.y if d.y > 0.0 else lo.y) - c.y) / d.y
		q.append(c + d * minf(tx, ty)); side.append((0 if d.x > 0.0 else 1) if tx < ty else (2 if d.y > 0.0 else 3))
	for i in n:
		var i2 := (i + 1) % n
		_tri(s, xf, _v(o[i], z), _v(q[i], z), _v(q[i2], z), nz, nz, nz); _tri(s, xf, _v(o[i], z), _v(q[i2], z), _v(o[i2], z), nz, nz, nz)
		if side[i] != side[i2]:
			var corner := Vector2(hi.x if side[i] == 0 or side[i2] == 0 else lo.x, hi.y if side[i] == 2 or side[i2] == 2 else lo.y)
			_tri(s, xf, _v(q[i], z), _v(corner, z), _v(q[i2], z), nz, nz, nz)

## Convex slab with rounded front edges: pads, door leaves, lids. Open at the back.
func slab(o: PackedVector2Array, z0: float, z1: float, mat: Variant, bevel := 0.012, back := false) -> void:
	sweep(o, PackedVector2Array([Vector2(-bevel, z1), Vector2(0, z1 - bevel)]), mat)
	_side(o, z0, z1 - bevel, mat); fan(grow(o, -bevel), z1, mat)
	if back: fan(o, z0, mat, -1.0)
func _side(o: PackedVector2Array, z0: float, z1: float, mat: Variant) -> void:
	var s := _surf(mat); var n := o.size()
	for i in n:
		var a := o[i]; var b := o[(i + 1) % n]; var d := (b - a).normalized(); var nn := Vector3(d.y, -d.x, 0)
		_tri(s, xf, _v(a, z0), _v(b, z0), _v(b, z1), nn, nn, nn); _tri(s, xf, _v(a, z0), _v(b, z1), _v(a, z1), nn, nn, nn)
func fan(o: PackedVector2Array, z: float, mat: Variant, face := 1.0) -> void:
	var s := _surf(mat); var nz := Vector3(0, 0, face)
	for i in range(1, o.size() - 1): _tri(s, xf, _v(o[0], z), _v(o[i], z), _v(o[i + 1], z), nz, nz, nz)
## Box given by its limits; the way most plates are measured.
func bx(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: Variant, bevel := 0.008) -> void:
	box(Vector3(x1 - x0, y1 - y0, z1 - z0), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), mat, bevel)
## Low-poly bolt heads standing on the face.
func studs(pts: PackedVector2Array, z: float, r: float, mat: Variant, sides := 6) -> void:
	var s := _surf(mat)
	for p in pts:
		var top := Vector3(p.x, p.y, z + r * 0.75)
		for i in sides:
			var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
			var c0 := Vector3(cos(a0), sin(a0), 0); var c1 := Vector3(cos(a1), sin(a1), 0); var b := Vector3(p.x, p.y, z)
			var n := (c0 + c1 + Vector3(0, 0, 0.5)).normalized()
			_tri(s, xf, b + c0 * r, b + c1 * r, top + c1 * r * 0.82, n, n, n); _tri(s, xf, b + c0 * r, top + c1 * r * 0.82, top + c0 * r * 0.82, n, n, n)
			_tri(s, xf, top, top + c0 * r * 0.82, top + c1 * r * 0.82, Vector3.BACK, Vector3.BACK, Vector3.BACK)
static func row(a: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n: o.append(a.lerp(b, float(i) / maxi(n - 1, 1)))
	return o
## Stencilled text as flat geometry, so it takes haze and dirt like the paint around it. align -1 left, 0 centre.
func text(t: String, at: Vector3, height: float, mat: Variant, align := 0) -> void:
	var tm := TextMesh.new(); tm.text = t; tm.font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"); tm.font_size = 32; tm.pixel_size = height / 23.0; tm.depth = 0.0; tm.curve_step = 5.0
	tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if align < 0 else HORIZONTAL_ALIGNMENT_CENTER
	if tm.get_surface_count() == 0: return
	var arr := tm.surface_get_arrays(0); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size())); var s := _surf(mat)
	for i in range(0, ix.size(), 3):
		if nn[ix[i]].z > 0.5: _tri(s, xf, v[ix[i]] + at, v[ix[i + 1]] + at, v[ix[i + 2]] + at, Vector3.BACK, Vector3.BACK, Vector3.BACK)
