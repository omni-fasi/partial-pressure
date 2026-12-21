class_name DevDial
extends MeshInstance3D
## Round pressure-gauge style dial facing +Z: brass case, printed face, needle. One material for every dial in the game.
##   var d := DevDial.make(self, 0.06, pos, Vector3.ZERO, "bar", 0.8); d.value = 0.4   (0..1, eased by step(dt))
static var _face: ShaderMaterial
var value := 0.0
var _shown := 0.0
var _times := 1

static func make(parent: Node3D, r: float, pos: Vector3, rot := Vector3.ZERO, unit := "bar", red_from := 0.8, dark := false, case_: String = "brass") -> DevDial:
	var d := DevDial.new(); d.mesh = DevKit.mesh("dial%.4f%s" % [r, case_], d._model.bind(r, case_)); d.position = pos; d.rotation_degrees = rot
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var u := Color(0, 0, 0, 0)
	for i in mini(unit.length(), 4): u[i] = Glyphs.code(unit[i])
	d.set_instance_shader_parameter("unit", Vector4(u.r, u.g, u.b, u.a)); d.set_instance_shader_parameter("look", Vector3(red_from, 1.0 if dark else 0.0, mini(unit.length(), 4)))
	d.visibility_range_end = 12.0 + r * 200.0; parent.add_child(d); d.set_instance_shader_parameter("value", 0.0)
	return d
## Printed multiplier under the unit: the face reads 0..5 times n, so full scale is 5 * n.
func times(n: int) -> DevDial:
	if n == _times: return self
	_times = n; var t := "x%d" % n if n != 1 else ""; var u := Vector4()
	for i in mini(t.length(), 4): u[i] = Glyphs.code(t[i])
	set_instance_shader_parameter("mult", u); set_instance_shader_parameter("mult_n", float(mini(t.length(), 4)))
	return self
## Shows a pressure and picks the multiplier that fits; `with_kpa` = another gauge that must share the scale.
func show_kpa(kpa: float, with_kpa := 0.0) -> void:
	var n := 1; var top := maxf(kpa, with_kpa) / 100.0
	for m: int in [1, 2, 5, 10, 20, 50]:
		n = m
		if top <= 5.0 * m: break
	times(n); value = kpa / (500.0 * n)
func _model(k: MeshKit, r: float, case_: String) -> void:
	k.lathe(PackedVector2Array([Vector2(r * 1.02, 0), Vector2(r * 1.12, r * 0.08), Vector2(r * 1.12, r * 0.34), Vector2(r * 1.04, r * 0.42), Vector2(r * 0.97, r * 0.40), Vector2(r * 0.95, r * 0.22)]), Vector3.ZERO, case_, DevKit.UP, 28)
	var s := k._surf(_mat()); var z := r * 0.24
	for i in 24:
		for c in [Vector2.ZERO, Vector2.from_angle(TAU * (i + 1) / 24), Vector2.from_angle(TAU * i / 24)]:
			s.set_normal(Vector3.BACK); s.set_uv(c); s.add_vertex(Vector3(c.x * r * 0.96, c.y * r * 0.96, z))
func step(dt: float) -> void:
	var v := DevKit.ease_to(_shown, clampf(value, -0.03, 1.04), 6.0, dt)
	if absf(v - _shown) > 0.0004: _shown = v; set_instance_shader_parameter("value", v)
static func _mat() -> ShaderMaterial:
	if _face == null:
		var sh := Shader.new(); sh.code = CODE; _face = ShaderMaterial.new(); _face.shader = sh; _face.set_shader_parameter("glyphs", Glyphs.label().tex)
	return _face
const CODE := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D glyphs : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float value = 0.0;
instance uniform vec4 unit = vec4(0.0);
instance uniform vec4 mult = vec4(0.0);
instance uniform float mult_n = 0.0;
instance uniform vec3 look = vec3(0.8, 0.0, 3.0);
float ink(vec2 p, vec2 at, float h, float code) {
	vec2 q = (p - at) / vec2(h * 0.6, h) + 0.5;
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return 0.0;
	vec2 g = vec2(q.x, 1.0 - q.y);
	return textureLod(glyphs, (vec2(mod(code, 16.0), floor(code / 16.0)) + g) / vec2(16.0, 8.0), 1.0).a;
}
void fragment() {
	vec2 p = UV; float r = length(p); float px = fwidth(r) + 0.0005;
	// 270 degree scale, zero at lower left, clockwise
	float a = atan(p.x, p.y); float t = (a + 2.356) / 4.712;
	float on_scale = step(-0.003, t) * step(t, 1.003);
	vec3 paper = mix(vec3(0.80, 0.77, 0.66), vec3(0.025, 0.027, 0.03), look.y); vec3 pen = mix(vec3(0.05), vec3(0.85, 0.82, 0.72), look.y);
	vec3 c = paper * (1.0 - 0.18 * r * r);
	float red = smoothstep(0.80 - px, 0.80, r) * smoothstep(0.90 + px, 0.90, r) * step(look.x, t) * on_scale;
	c = mix(c, vec3(0.72, 0.07, 0.03), red);
	float w = px / max(r, 0.1) / 4.712;
	float m = abs(fract(t * 10.0 + 0.5) - 0.5) / 10.0; float n = abs(fract(t * 50.0 + 0.5) - 0.5) / 50.0;
	float major = smoothstep(0.004 + w, 0.004, m) * step(0.70, r) * step(r, 0.90); float minor = smoothstep(0.0016 + w, 0.0016, n) * step(0.80, r) * step(r, 0.90);
	c = mix(c, pen, max(major, minor) * on_scale);
	float k = clamp(floor(t * 5.0 + 0.5), 0.0, 5.0); float ka = k / 5.0 * 4.712 - 2.356;
	c = mix(c, pen, ink(p, vec2(sin(ka), cos(ka)) * 0.54, 0.30, 48.0 + k));
	for (int i = 0; i < int(look.z); i++) c = mix(c, pen, ink(p, vec2((float(i) - (look.z - 1.0) * 0.5) * 0.13, -0.42), 0.24, unit[i]));
	for (int i = 0; i < int(mult_n); i++) c = mix(c, pen, ink(p, vec2((float(i) - (mult_n - 1.0) * 0.5) * 0.12, -0.66), 0.22, mult[i]));
	float na = value * 4.712 - 2.356; vec2 d = vec2(sin(na), cos(na)); float al = dot(p, d); float ac = abs(dot(p, vec2(d.y, -d.x)));
	vec2 ps = p + vec2(-0.02, 0.035); float sl = dot(ps, d); float sc = abs(dot(ps, vec2(d.y, -d.x)));
	c *= 1.0 - 0.35 * smoothstep(0.05, 0.02, sc) * step(-0.24, sl) * step(sl, 0.82);
	float half_w = mix(0.045, 0.012, clamp(al / 0.84, 0.0, 1.0));
	float needle = smoothstep(half_w + px, half_w, ac) * step(-0.25, al) * step(al, 0.84);
	c = mix(c, mix(vec3(0.03), vec3(0.95, 0.32, 0.04), look.y), needle);
	c = mix(c, vec3(0.32, 0.26, 0.13), smoothstep(0.10 + px, 0.10, r));
	ALBEDO = pow(c, vec3(1.0)); ROUGHNESS = 0.16; SPECULAR = 0.5;
	EMISSION = c * 0.05;                                       // faint radium, so gauges can be read in the dark
}
"
