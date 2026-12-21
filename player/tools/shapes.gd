class_name ToolShapes
extends RefCounted
## Extra shapes for hands, tools and loose items, on top of MeshKit: rounded lumps, ellipsoids, gloved hands.
## A material is a spec string resolved by one of two functions, so the same model code serves the world and the view model:
##   "steel" (a Mats name), "tint:<Mats name>:<html colour>[:<gain for dark textures>]", "glow:<html colour>:<energy>".

static var _ico: Array = []                 ## unit icosphere triangles [a, b, c]
static var _view := {}
static var _strong := {}

## Material for things lying in the world.
static func world(spec: String) -> Material:
	var p := spec.split(":")
	match p[0]:
		"tint":
			if p.size() < 4: return Mats.tint(p[1], Color(p[2]))
			if not _strong.has(spec):
				var m: StandardMaterial3D = Mats.get_mat(p[1]).duplicate(); var c := Color(p[2]); var g := p[3].to_float(); m.albedo_color = Color(c.r * g, c.g * g, c.b * g); m.resource_name = spec; _strong[spec] = m
			return _strong[spec]
		"glow": return Mats.glow(Color(p[1]), p[2].to_float())
	return Mats.get_mat(spec)

## The same material for the view model: own field of view and squeezed depth, so tools never poke through walls.
const VIEW_FOV := 56.0
static func view(spec: String) -> Material:
	if _view.has(spec): return _view[spec]
	var m := world(spec).duplicate() as StandardMaterial3D
	to_view(m); m.uv1_scale *= 3.0                          # finer grain at arm's length
	m.resource_name = "view_" + spec; _view[spec] = m
	return m
static func to_view(m: BaseMaterial3D) -> void:
	m.use_z_clip_scale = true; m.z_clip_scale = 0.28; m.use_fov_override = true; m.fov_override = VIEW_FOV

## A display: a flat sheet facing +Z with a proper 0..1 picture on it.
static func screen(size: Vector2, at: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new(); q.size = size; q.material = mat
	var n := MeshInstance3D.new(); n.mesh = q; n.position = at; n.rotation_degrees = rot; n.layers = Hands.LAYER; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func ellipsoid(k: MeshKit, radii: Vector3, pos: Vector3, mat: Variant, rot := Vector3.ZERO, seg := 14, rows := 9) -> void:
	var s := k._surf(mat); var t := k.xf * MeshKit._place(pos, rot)
	var at := func(i: int, j: int) -> Vector3:
		var v := PI * j / rows; var u := TAU * i / seg
		return Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
	for j in rows:
		for i in seg:
			var a: Vector3 = at.call(i, j); var b: Vector3 = at.call(i + 1, j); var c: Vector3 = at.call(i + 1, j + 1); var d: Vector3 = at.call(i, j + 1)
			if j > 0: k._tri(s, t, a * radii, b * radii, c * radii, (a / radii).normalized(), (b / radii).normalized(), (c / radii).normalized())
			if j < rows - 1: k._tri(s, t, a * radii, c * radii, d * radii, (a / radii).normalized(), (c / radii).normalized(), (d / radii).normalized())

## A broken stone: facetted, never twice the same for different seeds.
static func lump(k: MeshKit, r: float, pos: Vector3, mat: Variant, seed_: int, squash := Vector3.ONE) -> void:
	if _ico.is_empty(): _build_ico()
	var n := FastNoiseLite.new(); n.seed = seed_; n.frequency = 0.9
	var s := k._surf(mat); var t := k.xf * Transform3D(Basis.from_euler(Vector3(seed_ * 1.3, seed_ * 2.1, seed_ * 0.7)), pos)
	for f: Array in _ico:
		var p: Array[Vector3] = []
		for v: Vector3 in f:
			var rr := r * (0.86 + n.get_noise_3dv(v * 1.4) * 0.5); p.append(v * rr * squash)
		var nn := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		if nn.dot(p[0]) < 0.0: nn = -nn
		k._tri(s, t, p[0], p[1], p[2], nn, nn, nn)

static func _build_ico() -> void:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	for f: Array in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var a := v[f[0]].normalized(); var b := v[f[1]].normalized(); var c := v[f[2]].normalized()
		var ab := (a + b).normalized(); var bc := (b + c).normalized(); var ca := (c + a).normalized()
		_ico.append_array([[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]])

static func finger(k: MeshKit, pts: Array[Vector3], r: float, mat: Variant) -> void:
	k.tube(PackedVector3Array(pts), r, mat, 9, r * 1.4)
	k.sphere(r, pts[pts.size() - 1], mat, 9); k.sphere(r * 1.08, pts[0], mat, 9)

const GLOVE := "tint:insulation:3e4a52:2.2"
const GLOVE_PAD := "tint:insulation:c4622a:2.4"
const CLOTH := "tint:insulation:56646c:2.0"             ## default sleeve
const HOSE := "tint:paint_white:cc5a20"                   ## orange rubber
## A gloved fist around a handle. `at` puts the middle of the handle, which runs along local Y; the forearm leaves towards +Z.
## side: 1 right hand, -1 left. `trigger` stretches the first finger forward. `wide` is the handle radius.
static func fist(k: MeshKit, at: Transform3D, side: float, m: Callable, sleeve := CLOTH, trigger := false, wide := 0.019, arm := Vector3(0.16, -0.30, 0.94)) -> void:
	var old := k.xf; k.xf = old * at
	var g: Material = m.call(GLOVE); var pad: Material = m.call(GLOVE_PAD)
	var w := wide - 0.019
	for i in 4:
		var y := 0.034 - i * 0.0232; var r: float = [0.0118, 0.0124, 0.0120, 0.0108][i]
		var a := Vector3(0.036 + w, y + 0.002, 0.030); var pts: Array[Vector3] = []
		if i == 0 and trigger:
			pts = [a, Vector3(0.039 + w, y + 0.004, -0.004), Vector3(0.030 + w, y + 0.002, -0.036), Vector3(0.008, y - 0.002, -0.050)]
		else:
			pts = [a, Vector3(0.042 + w, y, -0.010), Vector3(0.027 + w, y - 0.001, -0.036 - w), Vector3(-0.006, y - 0.001, -0.041 - w), Vector3(-0.029 - w, y, -0.026), Vector3(-0.031 - w, y, -0.006)]
		for j in pts.size(): pts[j].x *= side
		finger(k, pts, r, g)
		k.box(Vector3(0.010, 0.017, 0.022), Vector3((0.052 + w) * side, y, 0.006), pad, 0.004, Vector3(0, -8 * side, 0))
	# back of the hand, thumb side and heel
	ellipsoid(k, Vector3(0.023, 0.052, 0.045), Vector3((0.030 + w) * side, -0.002, 0.036), g, Vector3(4, -14 * side, 0))
	ellipsoid(k, Vector3(0.026, 0.030, 0.034), Vector3((0.012 + w) * side, 0.018, 0.050), g)
	k.box(Vector3(0.012, 0.062, 0.044), Vector3((0.050 + w) * side, 0.000, 0.040), pad, 0.005, Vector3(0, -12 * side, 0))
	var th: Array[Vector3] = [Vector3(0.012 * side, 0.022, 0.052), Vector3(-0.018 * side, 0.040, 0.034), Vector3((-0.034 - w) * side, 0.043, 0.004), Vector3((-0.034 - w) * side, 0.040, -0.022)]
	finger(k, th, 0.0132, g)
	forearm(k, Vector3(0.024 * side, -0.010, 0.066), Vector3(arm.x * side, arm.y, arm.z), m, sleeve)
	k.xf = old

## Wrist cuff, locking ring and sleeve from `from` along `dir`.
static func forearm(k: MeshKit, from: Vector3, dir: Vector3, m: Callable, sleeve: String) -> void:
	var d := dir.normalized(); var b := Basis(Quaternion(Vector3.UP, d)); var old := k.xf
	k.xf = old * Transform3D(b, from)
	k.lathe(PackedVector2Array([Vector2(0.030, -0.012), Vector2(0.036, 0.012), Vector2(0.044, 0.050), Vector2(0.046, 0.066)]), Vector3.ZERO, m.call(GLOVE), Vector3.ZERO, 18, true)
	for i in 3: k.ring(0.0395 + i * 0.0025, 0.0032, Vector3(0, 0.024 + i * 0.012, 0), m.call(GLOVE), Vector3.ZERO, 18, 6)
	k.ring(0.047, 0.0065, Vector3(0, 0.066, 0), m.call(ToolShapes.HOSE), Vector3.ZERO, 20, 8)
	k.pipe_ring(0.052, 0.040, 0.016, Vector3(0, 0.081, 0), m.call("brass"), Vector3.ZERO, 22)
	k.lathe(PackedVector2Array([Vector2(0.045, 0.086), Vector2(0.050, 0.096), Vector2(0.056, 0.18), Vector2(0.064, 0.30), Vector2(0.066, 0.50)]), Vector3.ZERO, m.call(sleeve), Vector3.ZERO, 18, true)
	k.ring(0.0565, 0.004, Vector3(0, 0.150, 0), m.call(sleeve), Vector3.ZERO, 18, 6)
	k.xf = old

## An open, relaxed hand for swimming: palm down, fingers towards -Z.
static func open_hand(k: MeshKit, side: float, m: Callable, sleeve: String) -> void:
	var g: Material = m.call(GLOVE); var pad: Material = m.call(GLOVE_PAD)
	ellipsoid(k, Vector3(0.044, 0.018, 0.050), Vector3(0, 0, 0), g)
	k.box(Vector3(0.060, 0.010, 0.052), Vector3(0, 0.016, 0.004), pad, 0.004)
	for i in 4:
		var x := (-0.033 + i * 0.022) * side; var len: float = [0.066, 0.076, 0.072, 0.056][i]; var fan := (-0.10 + i * 0.075) * side
		var dir := Vector3(fan, 0.0, -1.0)
		var p: Array[Vector3] = [Vector3(x, 0.002, -0.036), Vector3(x, 0.004, -0.044) + dir * len * 0.5, Vector3(x, -0.006, -0.044) + dir * len]
		finger(k, p, 0.0115 if i < 3 else 0.0102, g)
	var th: Array[Vector3] = [Vector3(-0.034 * side, -0.004, 0.018), Vector3(-0.058 * side, -0.006, -0.010), Vector3(-0.062 * side, -0.010, -0.036)]
	finger(k, th, 0.0125, g)
	forearm(k, Vector3(0, -0.002, 0.044), Vector3(0.10 * side, -0.10, 1.0), m, sleeve)
