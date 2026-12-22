extends MeshKit
## MeshKit for Haldane: every named surface becomes a vertex colour on the one derelict material (wreck.gdshader), so a kit of any
## size draws once. Materials handed in as objects (silt, letters) keep their own surface.
##   "paint_orange" and the other Mats names, or "#rrggbb" with ":class" (see the shader) for anything else.
const PanelKit := preload("res://build/panel_kit.gd")
const NAMES := {
	"paint_white": ["#c9c6b8", 0], "paint_orange": ["#c65a22", 0], "paint_yellow": ["#d29a2a", 0], "paint_teal": ["#3c6a6c", 0], "paint_dark": ["#3a3f43", 0],
	"paint_green": ["#66785f", 0], "paint_grey": ["#767c7d", 0], "paint_red": ["#94231a", 0], "steel": ["#b9bcbe", 1], "steel_dark": ["#7a8086", 1], "rust": ["#7c4a2c", 1],
	"brass": ["#a98444", 1], "grate": ["#808488", 5], "rubber": ["#26262a", 3], "black": ["#1c1c1f", 3], "rope": ["#5c523c", 2], "concrete": ["#77756c", 2], "cloth": ["#5a5846", 2],
	"sign": ["#b3a988", 2], "wood": ["#4d3b29", 2], "paper": ["#8d8872", 2], "bone": ["#b5b0a0", 2], "glass": ["#5d6d68", 6], "glass_dark": ["#20292a", 6], "ceramic": ["#a9a595", 2], "hazard": ["#ffffff", 7], "insulation": ["#8a7f66", 2],
}
static var _made := {}                             ## key -> material, per town

var _col := Color.WHITE

func _surf(mat: Variant) -> SurfaceTool:
	if not mat is String: return super(mat)
	var m: Material = material()
	if not _st.has(m): var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _st[m] = s
	(_st[m] as SurfaceTool).set_color(paint(mat))
	return _st[m]

static var _colors := {}
static func paint(name_: String) -> Color:
	if _colors.has(name_): return _colors[name_]
	var hex := name_; var cls := 0
	if NAMES.has(name_): hex = NAMES[name_][0]; cls = NAMES[name_][1]
	elif name_.contains(":"): hex = name_.get_slice(":", 0); cls = int(name_.get_slice(":", 1))
	var c := Color(hex); c.a = cls / 7.0; _colors[name_] = c
	return c

## The derelict material: 0 out in the sea, 1 for rooms and what stands in them.
static func material(inside := 0) -> ShaderMaterial:
	var key := "wreck%d" % inside
	if not _made.has(key):
		var m := ShaderMaterial.new(); m.shader = load("res://world/sites/city/wreck.gdshader"); m.resource_name = key
		m.set_shader_parameter("inside", float(inside)); _textures(m)
		for e: Array in [["rust_a", "rust_albedo"], ["paint_n", "hull_paint_normal"], ["rock_n", "coral_rock_normal"]]:
			var p := "res://assets/textures/%s.jpg" % e[1]
			if ResourceLoader.exists(p): m.set_shader_parameter(e[0], load(p))
		_made[key] = m
	return _made[key]
static func pane_material() -> ShaderMaterial:
	if not _made.has("pane"): var m := ShaderMaterial.new(); m.shader = load("res://world/sites/city/pane.gdshader"); _textures(m); _made["pane"] = m
	return _made["pane"]
static func _textures(m: ShaderMaterial) -> void:
	m.set_shader_parameter("noise_t", PanelKit.noise_tex(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5)); m.set_shader_parameter("crack_t", PanelKit.noise_tex(FastNoiseLite.TYPE_CELLULAR, 0.022, 9))
static func noise() -> Texture2D: return PanelKit.noise_tex(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5)
## Seabed: the same material the ground itself wears, so drifts and spilled silt have no seam.
static func mud() -> Material: return load("res://world/terrain.gd").material()

## No tangents: nothing here needs them. `inside` picks the material of the named surfaces.
func bake(inside := 0) -> ArrayMesh:
	var out: ArrayMesh = null
	for m: Material in _st:
		var s: SurfaceTool = _st[m]; s.index(); out = s.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, material(inside) if m == material() else m)
	return out if out else ArrayMesh.new()
func mesh() -> ArrayMesh: return bake()
func empty() -> bool: return _st.is_empty()

## Runs `draw` (which adds shapes in its own frame) at `t`, inside whatever frame the kit is in.
func put(t: Transform3D, draw: Callable) -> void: var o := xf; xf = o * t; draw.call(); xf = o

## A sheet of steel through a grid of points (rows of equal length), seen from both sides.
func sheet(rows: Array, mat: Variant, mat_back: Variant = null) -> void:
	for side in 2:
		var s := _surf(mat if side == 0 or mat_back == null else mat_back); var sg := 1.0 if side == 0 else -1.0
		for i in rows.size() - 1:
			var a: PackedVector3Array = rows[i]; var b: PackedVector3Array = rows[i + 1]
			for j in a.size() - 1:
				if a[j].x == INF or a[j + 1].x == INF or b[j].x == INF or b[j + 1].x == INF: continue
				var n := ((a[j + 1] - a[j]).cross(b[j] - a[j]) + (b[j] - b[j + 1]).cross(a[j + 1] - b[j + 1])).normalized() * sg
				if n == Vector3.ZERO: continue
				var o := n * 0.012
				_tri(s, xf, a[j] + o, a[j + 1] + o, b[j + 1] + o, n, n, n); _tri(s, xf, a[j] + o, b[j + 1] + o, b[j] + o, n, n, n)

## A rope, cable or hose hanging between two points.
func sag(a: Vector3, b: Vector3, drop: float, r: float, mat: Variant = "rubber", n := 7) -> void:
	var p := PackedVector3Array()
	for i in n + 1: var u := float(i) / n; p.append(a.lerp(b, u) + Vector3.DOWN * drop * 4.0 * u * (1.0 - u))
	tube(p, r, mat, 5, 0.0)
## A bar between two points.
func bar(a: Vector3, b: Vector3, r: float, mat: Variant, seg := 6) -> void: tube(PackedVector3Array([a, b]), r, mat, seg, 0.0)
