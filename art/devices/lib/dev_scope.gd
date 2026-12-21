class_name DevScope
extends MeshInstance3D
## Round plan-position display (sonar, radar) facing +Z: rotating sweep over a 128 x 32 polar echo map, plus contacts.
##   var s := DevScope.make(self, 0.2, pos); s.echo(bearing 0..127, PackedFloat32Array of 32 strengths); s.contacts([Vector3(x, y, strength)]); s.step(dt)
const BEARINGS := 128
const RANGES := 32
const MAX_CONTACTS := 12
static var _shader: Shader
var lit := true
var sweep := 0.0                        ## turns, 0..1, 0 = ahead (up), clockwise
var period := 5.0                       ## seconds per turn
var _img: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _power := 0.0
var _dirty := false

static func make(parent: Node3D, r: float, pos: Vector3, rot := Vector3.ZERO, color := DevScreen.GREEN) -> DevScope:
	var s := DevScope.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * r * 2.0; s.mesh = q; s.position = pos; s.rotation_degrees = rot
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._img = Image.create(RANGES, BEARINGS, false, Image.FORMAT_L8); s._tex = ImageTexture.create_from_image(s._img)
	if _shader == null: _shader = Shader.new(); _shader.code = CODE
	s._mat = ShaderMaterial.new(); s._mat.shader = _shader; s.material_override = s._mat
	s._mat.set_shader_parameter("echoes", s._tex); s._mat.set_shader_parameter("phosphor", color); s.contacts([]); parent.add_child(s)
	return s
func echo(bearing: int, strength: PackedFloat32Array) -> void:
	for i in mini(strength.size(), RANGES): _img.set_pixel(i, posmod(bearing, BEARINGS), Color(strength[i], 0, 0))
	_dirty = true
## Contacts in display space: x right, y ahead, both -1..1; z = strength.
func contacts(list: Array) -> void:
	var a := PackedVector3Array(); a.resize(MAX_CONTACTS)
	for i in mini(list.size(), MAX_CONTACTS): a[i] = list[i]
	_mat.set_shader_parameter("blips", a)
func step(dt: float) -> void:
	_power = move_toward(_power, 1.0 if lit else 0.0, dt * 2.0); _mat.set_shader_parameter("power", _power)
	if lit: sweep = fmod(sweep + dt / period, 1.0)
	_mat.set_shader_parameter("sweep", sweep)
	if _dirty: _dirty = false; _tex.update(_img)
const CODE := "
shader_type spatial;
uniform sampler2D echoes : filter_linear, repeat_enable;
uniform vec3 phosphor : source_color; uniform float sweep = 0.0; uniform float power = 1.0; uniform vec3 blips[12];
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0); float r = length(p); if (r > 1.0) discard;
	float turn = fract(atan(p.x, p.y) / 6.28318); float px = fwidth(r) + 0.001;
	float age = fract(sweep - turn); float fade = exp(-age * 2.6);
	float e = texture(echoes, vec2(clamp(r / 0.94, 0.02, 0.98), turn)).r; float grain = fract(sin(dot(floor(p * 90.0), vec2(12.99, 78.23))) * 43758.5);
	float hit = 0.0;
	float lum = e * (0.35 + 0.65 * grain) * (0.26 + fade) * 0.62;
	lum += 0.9 * exp(-age * 260.0) + 0.05 * exp(-age * 14.0);
	float rings = abs(fract(r / 0.94 * 4.0 + 0.5) - 0.5) / 4.0; lum += 0.16 * smoothstep(px * 1.4, px * 0.3, rings) * step(r, 0.95);
	lum += 0.10 * smoothstep(px * 1.2, 0.0, min(abs(p.x), abs(p.y)));
	float tick = abs(fract(turn * 36.0 + 0.5) - 0.5) / 36.0 * 6.283; lum += 0.45 * smoothstep(px, px * 0.3, tick * r) * step(0.95, r) * step(r, 0.985);
	for (int i = 0; i < 12; i++) if (blips[i].z > 0.0) {
		float bt = fract(atan(blips[i].x, blips[i].y) / 6.28318); float ba = fract(sweep - bt);
		hit += blips[i].z * smoothstep(0.062, 0.026, length(p - blips[i].xy)) * (0.35 + 0.65 * exp(-ba * 1.6));   // contacts must read over the ground
	}
	lum *= step(r, 0.99); hit = min(hit, 1.0);
	ALBEDO = vec3(0.004, 0.012, 0.010); ROUGHNESS = 0.10; SPECULAR = 0.5;
	EMISSION = (phosphor * lum * 1.5 * (1.0 - hit) + mix(phosphor, vec3(1.0), 0.65) * hit * 2.6 + phosphor * 0.018 * (1.0 - r * r)) * power;
}
"
