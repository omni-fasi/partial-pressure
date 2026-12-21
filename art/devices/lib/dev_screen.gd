class_name DevScreen
extends MeshInstance3D
## A real character terminal on one quad facing +Z: phosphor text, bars, a plot. One draw call, about 1 KB of texture.
##   var s := DevScreen.make(self, Vector2(0.4, 0.3), 20, 10, pos)
##   s.line(0, "RESERVE"); s.bar(1, 0, 12, 0.4); s.put(2, 14, "12 kW", DevScreen.BRIGHT); s.commit(); every frame: s.step(dt)
## Text changes cost a tiny upload on commit(), so redraw at 2 to 5 Hz, not per frame. `lit = false` powers it down.
enum { NORMAL, BRIGHT, DIM, INVERSE, C_AMBER, C_RED, C_GREEN, C_WHITE }
const GREEN := Color(0.30, 1.0, 0.45)
const AMBER := Color(1.0, 0.62, 0.16)
const PLOT := 64                        ## points in the plot
static var _shader: Shader
var cols := 0
var rows := 0
var lit := true
var _buf := PackedByteArray()
var _w := 0
var _img: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _power := 0.0
var _dirty := true

static func make(parent: Node3D, size: Vector2, cols_: int, rows_: int, pos: Vector3, rot := Vector3.ZERO, color := AMBER) -> DevScreen:
	var s := DevScreen.new(); s.cols = cols_; s.rows = rows_; s._w = maxi(cols_, PLOT); s.position = pos; s.rotation_degrees = rot
	var q := QuadMesh.new(); q.size = size; s.mesh = q; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._buf.resize(s._w * (rows_ + 1) * 2); s._img = Image.create_from_data(s._w, rows_ + 1, false, Image.FORMAT_RG8, s._buf); s._tex = ImageTexture.create_from_image(s._img)
	if _shader == null: _shader = Shader.new(); _shader.code = CODE
	s._mat = ShaderMaterial.new(); s._mat.shader = _shader; s.material_override = s._mat
	s._mat.set_shader_parameter("glyphs", Glyphs.mono().tex); s._mat.set_shader_parameter("buf", s._tex)
	s._mat.set_shader_parameter("grid", Vector2(cols_, rows_)); s._mat.set_shader_parameter("phosphor", color); s._mat.set_shader_parameter("power", 0.0)
	s.visibility_range_end = 26.0 + size.x * 30.0; parent.add_child(s)
	return s
func clear() -> void: _buf.fill(0); _dirty = true
func put(row: int, col: int, s: String, style := NORMAL) -> void:
	if row < 0 or row >= rows: return
	for i in s.length():
		if col + i >= 0 and col + i < cols: _cell(row, col + i, Glyphs.code(s[i]), style)
## Writes a whole row, padded with blanks. align -1 left, 0 centre, 1 right.
func line(row: int, s: String, style := NORMAL, align := -1) -> void:
	var pad := (cols - s.length()) * (align + 1) / 2
	put(row, 0, " ".repeat(cols), style); put(row, pad, s, style)
## Label at the left, value at the right of a row.
func pair(row: int, name_: String, value: String, style := NORMAL) -> void:
	line(row, name_, DIM); put(row, cols - value.length(), value, style)
func bar(row: int, col: int, width: int, fraction: float, style := NORMAL) -> void:
	var e := int(roundf(clampf(fraction, 0.0, 1.0) * width * 8))
	for i in width: _cell(row, col + i, 9 if e - i * 8 <= 0 else mini(e - i * 8, 8), style if e - i * 8 > 0 else DIM)
## Curve over the cell rectangle `area` (cols, rows). Values 0..1, newest last, up to 64 of them. filled draws columns.
func plot(values: PackedFloat32Array, area: Rect2i, filled := false) -> void:
	var n := mini(values.size(), PLOT); var o := _w * rows * 2
	for i in PLOT: _buf[o + i * 2] = int(clampf(values[i * n / PLOT] if n > 0 else 0.0, 0.0, 1.0) * 255.0)
	_mat.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y)); _mat.set_shader_parameter("filled", 1.0 if filled else 0.0); _dirty = true
func _cell(row: int, col: int, code: int, style: int) -> void:
	var o := (row * _w + col) * 2
	if _buf[o] != code or _buf[o + 1] != style: _buf[o] = code; _buf[o + 1] = style; _dirty = true
func commit() -> void:
	if not _dirty: return
	_dirty = false; _img.set_data(_w, rows + 1, false, Image.FORMAT_RG8, _buf); _tex.update(_img)
func step(dt: float) -> void:
	var goal := 1.0 if lit else 0.0
	if _power == goal: return
	_power = move_toward(_power, goal, dt * 2.5); _mat.set_shader_parameter("power", _power)
const CODE := "
shader_type spatial;
render_mode cull_back;
uniform sampler2D glyphs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D buf : filter_nearest, repeat_disable;
uniform vec2 grid; uniform vec3 phosphor : source_color; uniform float power = 1.0; uniform vec4 area = vec4(0.0); uniform float filled = 0.0;
vec3 tone(float style, out float inv) {
	int s = int(style * 255.0 + 0.5); inv = s == 3 ? 1.0 : 0.0;
	if (s == 1) return phosphor * 1.7 + 0.12; if (s == 2) return phosphor * 0.38; if (s == 4) return vec3(1.0, 0.55, 0.10); if (s == 5) return vec3(1.0, 0.12, 0.05);
	if (s == 6) return vec3(0.2, 1.0, 0.35); if (s == 7) return vec3(0.95, 0.95, 0.88); return phosphor;
}
void fragment() {
	vec2 uv = UV; vec2 cc = uv * 2.0 - 1.0;
	vec2 margin = vec2(0.03, 0.03); vec2 g = (uv - margin) / (1.0 - 2.0 * margin) * grid;
	vec2 dx = dFdx(g) / vec2(16.0, 8.0); vec2 dy = dFdy(g) / vec2(16.0, 8.0);
	vec3 lum = vec3(0.0);
	if (g.x >= 0.0 && g.y >= 0.0 && g.x < grid.x && g.y < grid.y) {
		vec4 cell = texelFetch(buf, ivec2(g), 0); float code = floor(cell.r * 255.0 + 0.5);
		vec2 at = (vec2(mod(code, 16.0), floor(code / 16.0)) + fract(g)) / vec2(16.0, 8.0);
		float inv; vec3 col = tone(cell.g, inv);
		float a = code > 0.5 ? textureGrad(glyphs, at, dx, dy).a : 0.0;
		lum = col * mix(a, (1.0 - a) * 0.8, inv);
		vec2 q = (g - area.xy) / max(area.zw, vec2(0.001));
		if (area.z > 0.0 && q.x >= 0.0 && q.x <= 1.0 && q.y >= 0.0 && q.y <= 1.0) {
			float x = q.x * 63.0; int i = int(x); int row = int(grid.y);
			float v0 = texelFetch(buf, ivec2(i, row), 0).r; float v1 = texelFetch(buf, ivec2(min(i + 1, 63), row), 0).r;
			float v = mix(v0, v1, fract(x)); float y = 1.0 - q.y; float fw = fwidth(q.y) + 0.004;
			float slope = (v1 - v0) * 63.0 * area.w / area.z; float d = abs(y - v) / sqrt(1.0 + slope * slope * 0.3);
			vec2 gr = abs(fract(q * vec2(8.0, 4.0) + 0.5) - 0.5) / vec2(8.0, 4.0);
			lum += phosphor * 0.16 * max(step(gr.x, fwidth(q.x)), step(gr.y, fwidth(q.y)));
			lum += phosphor * mix(smoothstep(fw * 2.0, fw * 0.6, d) * 1.4 + 0.10 * step(y, v), step(y, v0) * step(0.18, fract(x)) * 0.9, filled);
		}
	}
	float lines = grid.y * 8.0; float vis = clamp(1.4 - fwidth(uv.y) * lines * 2.0, 0.0, 1.0);
	lum *= 1.0 - 0.30 * vis * (0.5 + 0.5 * cos(uv.y * lines * 6.2832));
	float roll = fract(uv.y * 0.6 - TIME * 0.11); lum *= 1.0 + 0.10 * smoothstep(0.9, 1.0, roll);
	float vig = 1.0 - 0.28 * dot(cc * cc, cc * cc);
	float warm = power * power; float collapse = step(abs(cc.y), mix(0.02, 1.2, warm)); 
	ALBEDO = vec3(0.006, 0.008, 0.008); ROUGHNESS = 0.12; SPECULAR = 0.5;
	EMISSION = (lum * 2.2 + phosphor * 0.014) * vig * power * collapse * (0.985 + 0.015 * sin(TIME * 50.0));
}
"
