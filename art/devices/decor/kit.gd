extends RefCounted
## What makes a furnishing cheap. Models are built with MeshKit and DevKit as usual, then `bake()` folds every opaque material into
## ONE surface: colour, roughness, metalness and surface kind go into the vertices and one small shader reads them. Painted text and
## glass keep their own surface, so a furnishing is one, two or three draw calls, never more.
## Emission is the vertex alpha, switched by the instance parameter "lit". Parts: 1 hour hand, 2 minute hand, 3 fish, 4 sways,
## 5 swings (the bell), 6.x keepsake number x*10 on the trophy shelf, shown while it is under "have".

enum { PAINT, MATTE, WOOD, CLOTH, METAL, HAZARD }
static var _mats := {}
static var _solid: ShaderMaterial

# ---- swatches: keys for MeshKit, never rendered themselves ------------------------------------------------------
static func mat(kind: int, c: Color, rough: float, metal := 0.0, part := 0.0, glow := 0.0) -> Material:
	var key := "%d|%s|%.2f|%.2f|%.2f|%.2f" % [kind, c.to_html(), rough, metal, part, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.resource_name = key
		m.set_meta("d", [kind, rough, metal, part, glow]); _mats[key] = m
	return _mats[key]
static func paint(c: Color, part := 0.0) -> Material: return mat(PAINT, c, 0.45, 0.0, part)
static func matte(c: Color, part := 0.0) -> Material: return mat(MATTE, c, 0.8, 0.0, part)
static func gloss(c: Color, part := 0.0) -> Material: return mat(MATTE, c, 0.25, 0.0, part)
static func wood(c: Color, part := 0.0) -> Material: return mat(WOOD, c, 0.5, 0.0, part)
static func cloth(c: Color, part := 0.0) -> Material: return mat(CLOTH, c, 0.92, 0.0, part)
static func metal(c: Color, rough := 0.35, part := 0.0) -> Material: return mat(METAL, c, rough, 0.9, part)
static func glow(c: Color, e := 1.0, part := 0.0) -> Material: return mat(MATTE, c, 0.4, 0.0, part, e)

const WHITE := Color(0.84, 0.82, 0.76)
const ORANGE := Color(0.90, 0.36, 0.08)
const YELLOW := Color(0.92, 0.66, 0.11)
const TEAL := Color(0.15, 0.35, 0.37)
const DARK := Color(0.17, 0.19, 0.21)
const GREEN := Color(0.37, 0.47, 0.39)
const RED := Color(0.62, 0.09, 0.05)
const BRASS := Color(0.80, 0.60, 0.27)
const STEEL := Color(0.66, 0.67, 0.68)
const RUBBER := Color(0.075, 0.075, 0.08)
const WOOD_C := Color(0.56, 0.34, 0.17)
const WOOD_D := Color(0.33, 0.19, 0.10)
const PAPER := Color(0.87, 0.83, 0.70)
const INK := Color(0.09, 0.10, 0.12)
const CANVAS := Color(0.68, 0.61, 0.45)
const NAVY := Color(0.09, 0.16, 0.29)
const SEA := Color(0.17, 0.42, 0.50)
const KELP := Color(0.30, 0.38, 0.11)

## What a Mats material (used by the DevKit helpers) becomes: [kind, colour, roughness, metalness].
static func _named(name: String, c: Color) -> Array:
	if name.begins_with("paint"): return [PAINT, c, 0.45, 0.0]
	if name.begins_with("steel_dark"): return [METAL, Color(0.36, 0.38, 0.41), 0.45, 0.8]
	if name.begins_with("steel"): return [METAL, STEEL, 0.38, 0.9]
	if name.begins_with("brass"): return [METAL, BRASS, 0.32, 0.9]
	if name.begins_with("copper"): return [METAL, Color(0.82, 0.48, 0.32), 0.38, 0.9]
	if name.begins_with("rubber"): return [MATTE, RUBBER, 0.8, 0.0]
	if name.begins_with("black"): return [MATTE, Color(0.10, 0.10, 0.11), 0.35, 0.0]
	if name == "hazard": return [HAZARD, YELLOW, 0.55, 0.0]
	return [MATTE, c, 0.6, 0.0]

# ---- baking ----------------------------------------------------------------------------------------------------
static func bake(k: MeshKit) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var col := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array()
	var keep: Array = []; var gv := PackedVector3Array(); var gn := PackedVector3Array()
	var text_mat: Material = DevKit._text_mat()
	for m: Material in k._st:
		var a: Array = (k._st[m] as SurfaceTool).commit_to_arrays()
		if a[Mesh.ARRAY_VERTEX] == null: continue
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if m == text_mat: keep.append([a, m]); continue
		var sm := m as StandardMaterial3D
		if not sm.has_meta("d") and sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			gv.append_array(verts); gn.append_array(a[Mesh.ARRAY_NORMAL]); continue
		var kind: int; var c: Color; var rough: float; var met: float; var part := 0.0; var em := 0.0
		if sm.has_meta("d"):
			var d: Array = sm.get_meta("d"); kind = d[0]; c = sm.albedo_color; rough = d[1]; met = d[2]; part = d[3]; em = d[4]
		else:
			var e := _named(sm.resource_name, sm.albedo_color); kind = e[0]; c = e[1]; rough = e[2]; met = e[3]
		c.a = clampf(em / 4.0, 0.0, 1.0)
		var count := verts.size(); var from := col.size()
		v.append_array(verts); n.append_array(a[Mesh.ARRAY_NORMAL])
		col.resize(from + count); uv.resize(from + count); uv2.resize(from + count)
		var u := Vector2(rough, met); var u2 := Vector2(kind, part)
		for i in range(from, from + count): col[i] = c; uv[i] = u; uv2[i] = u2
	var out := ArrayMesh.new()
	if not v.is_empty():
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, solid())
	for e: Array in keep:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0]); out.surface_set_material(out.get_surface_count() - 1, e[1])
	if not gv.is_empty():
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = gv; a[Mesh.ARRAY_NORMAL] = gn
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, Mats.get_mat("glass"))
	return out

static func solid() -> ShaderMaterial:
	if _solid == null:
		var sh := Shader.new(); sh.code = CODE; _solid = ShaderMaterial.new(); _solid.shader = sh; _solid.resource_name = "decor_solid"
		_solid.set_shader_parameter("grime", Mats._grime())
	return _solid

const CODE := "
shader_type spatial;
uniform sampler2D grime : source_color, filter_linear_mipmap, repeat_enable;
instance uniform float lit = 0.0;
instance uniform float hour_a = 0.0;
instance uniform float min_a = 0.0;
instance uniform float swing = 0.0;
instance uniform float have = 6.0;
varying vec3 op;
varying vec3 on_;
vec2 turn(vec2 p, float a) { float c = cos(a); float s = sin(a); return vec2(p.x * c + p.y * s, -p.x * s + p.y * c); }
void vertex() {
	op = VERTEX; on_ = NORMAL;
	int part = int(UV2.y + 0.01);
	float f = fract(UV2.y + 0.01);
	if (part == 1 || part == 2) {
		float a = part == 1 ? hour_a : min_a;
		VERTEX.xy = turn(VERTEX.xy, a); NORMAL.xy = turn(NORMAL.xy, a);
	} else if (part == 3) {
		float t = TIME * (0.35 + f * 0.25) + f * 17.0;
		float yaw = smoothstep(-0.3, 0.3, -cos(t)) * 3.14159265;
		VERTEX.xz = turn(VERTEX.xz, yaw); NORMAL.xz = turn(NORMAL.xz, yaw);
		VERTEX.x += sin(t) * 0.22; VERTEX.y += sin(t * 2.3) * 0.02;
	} else if (part == 4) {
		float h = max(VERTEX.y - 0.4, 0.0);
		VERTEX.x += sin(TIME * 0.9 + VERTEX.y * 4.0 + VERTEX.z * 9.0) * h * 0.035;
		VERTEX.z += cos(TIME * 0.7 + VERTEX.y * 3.0) * h * 0.02;
	} else if (part == 5) {
		float a = sin(TIME * 9.0) * swing;
		vec2 q = turn(VERTEX.xy - vec2(0.0, 0.1), a); VERTEX.xy = q + vec2(0.0, 0.1); NORMAL.xy = turn(NORMAL.xy, a);
	} else if (part == 6) {
		if (f * 10.0 > have - 0.5) VERTEX = vec3(0.0);
	}
}
void fragment() {
	int kind = int(UV2.x + 0.5);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float rough = UV.x;
	vec3 w = abs(on_); w /= w.x + w.y + w.z + 0.001;
	vec3 g = texture(grime, op.zy * 0.8).rgb * w.x + texture(grime, op.xz * 0.8).rgb * w.y + texture(grime, op.xy * 0.8).rgb * w.z;
	if (kind == 0) { c *= mix(vec3(1.0), g, 0.85); CLEARCOAT = 0.5; CLEARCOAT_ROUGHNESS = 0.3; rough = 0.6; }
	else if (kind == 2) {
		float along = w.x > 0.6 ? op.z : op.x;
		float across = w.y > 0.6 ? op.z : op.y;
		float s = sin(across * 190.0 + sin(along * 5.0) * 2.2 + sin(along * 17.0 + across * 40.0) * 0.8);
		c *= 0.86 + 0.20 * s * s + 0.05 * sin(across * 23.0);
		c *= mix(vec3(1.0), g, 0.5); CLEARCOAT = 0.25; CLEARCOAT_ROUGHNESS = 0.35;
	} else if (kind == 3) {
		vec3 q = op * 260.0;
		float weave = sin(q.x + q.z) * sin(q.y + q.z * 0.5);
		float keep = 1.0 - clamp(length(fwidth(q)) * 0.3, 0.0, 1.0);
		c *= 0.93 + 0.12 * weave * keep; c *= mix(vec3(1.0), g, 0.6);
	} else if (kind == 4) { c *= mix(vec3(1.0), g, 0.45); rough += (1.0 - g.b) * 0.25; }
	else if (kind == 5) { float s = step(0.5, fract((op.x + op.y + op.z) * 9.0)); c = mix(c, vec3(0.03), s); }
	else { c *= mix(vec3(1.0), g, 0.3); }
	float e = COLOR.a;
	ALBEDO = c * (1.0 - 0.6 * min(e * 4.0, 1.0) * lit);
	ROUGHNESS = rough; METALLIC = UV.y; SPECULAR = 0.5;
	EMISSION = c * e * 4.0 * lit;
}
"
