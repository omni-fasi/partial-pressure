extends Node3D
## A night bloom: a band of plankton a hundred metres long that lights where the water is stirred. One MultiMesh, no light.
## It only notes who moved where (the wake); the shader does the rest.
const WAKE := 16
const COUNT := 1600
const SHADER := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 wake[16];
uniform float fade = 0.0;
varying float glow;
varying vec3 tint;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	c += vec3(sin(TIME * 0.21 + ph), sin(TIME * 0.33 + ph * 2.0) * 0.6, cos(TIME * 0.17 + ph)) * 0.45;
	float stir = 0.0;
	for (int i = 0; i < 16; i++) stir = max(stir, wake[i].w * smoothstep(2.6, 0.4, distance(c, wake[i].xyz)));
	float d = distance(c, CAMERA_POSITION_WORLD);
	float breathe = pow(0.5 + 0.5 * sin(TIME * (0.5 + INSTANCE_CUSTOM.y) + ph), 3.0);
	float size = INSTANCE_CUSTOM.z * (1.0 + stir * 0.5);
	glow = (0.4 + 0.9 * breathe + 1.9 * stir) * fade * exp(-d * 0.018) * smoothstep(0.4, 2.0, d) / (1.0 + max(size - 0.6, 0.0) * 6.0);
	tint = mix(vec3(0.08, 0.55, 0.75), vec3(0.35, 1.0, 0.72), clamp(stir + INSTANCE_CUSTOM.w * 0.5, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, vec4(c, 1.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint * glow;
	ALPHA = pow(max(1.0 - r, 0.0), 2.0) + 2.0 * pow(max(1.0 - r * 3.5, 0.0), 2.0);
}
"""
static var _shader: Shader

var info := {}                               ## the schedule entry (encounters.gd bloom)
var mm: MultiMesh
var _mat: ShaderMaterial
var _wake := PackedVector4Array()
var _next := 0
var _last := {}                              ## mover -> where it last left a mark
var _scan: StaticBody3D

func _ready() -> void:
	name = "Bloom"
	if _shader == null: _shader = Shader.new(); _shader.code = SHADER
	_mat = ShaderMaterial.new(); _mat.shader = _shader; _wake.resize(WAKE)
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = _mat
	mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = COUNT
	var r := RandomNumberGenerator.new(); r.seed = int(info.seed)
	var along := Vector3(cos(float(info.yaw)), 0, sin(float(info.yaw))); var across := along.cross(Vector3.UP)
	var centre: Vector3 = info.center; var half: float = float(info.length) * 0.5
	position = centre
	var n := 0
	for i in COUNT:
		var u := r.randf_range(-1.0, 1.0); var thick := 1.0 - 0.6 * u * u
		var at := centre + along * u * half + across * (sin(u * 3.4) * 7.0 + r.randfn(0.0, 2.6) * thick) + Vector3(0, sin(u * 5.0) * 1.6 + r.randfn(0.0, 1.3) * thick, 0)
		var size := r.randf_range(0.14, 0.34) if r.randf() > 0.07 else r.randf_range(0.6, 1.2)          # a few big soft ones give the band its body
		if at.y < WorldGen.height(at.x, at.z) + 0.5 or at.y > -1.0: continue          # never in the rock
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, at - centre))
		mm.set_instance_custom_data(n, Color(r.randf(), r.randf(), size, r.randf()))
		n += 1
	mm.visible_instance_count = n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-half - 12, -12, -half - 12), Vector3(half * 2 + 24, 24, half * 2 + 24)); add_child(mi)
	# something for the scanner to find, only while it is in the diver's hand
	_scan = StaticBody3D.new(); _scan.set_script(Mote); _scan.collision_layer = 0; _scan.collision_mask = 0; add_child(_scan)
	for i in 9:
		var u := (i - 4) / 4.5
		var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = 3.0; c.shape = s
		c.position = along * u * half + across * sin(u * 3.4) * 7.0 + Vector3(0, sin(u * 5.0) * 1.6, 0); _scan.add_child(c)

func set_fade(f: float) -> void: _mat.set_shader_parameter("fade", f)

## Something that swims or sails is at `at`: it leaves a mark for every stretch it covers.
func stir(who: Variant, at: Vector3, strength := 1.0) -> void:
	if at.distance_to(position) > float(info.length) * 0.5 + 16.0: return
	var was: Vector3 = _last.get(who, at + Vector3.ONE * 9.0)
	if at.distance_to(was) < 0.8: return
	_last[who] = at; _wake[_next] = Vector4(at.x, at.y, at.z, strength); _next = (_next + 1) % WAKE

func _process(dt: float) -> void:
	var lit := false
	for i in WAKE:
		var w := _wake[i]
		if w.w <= 0.0: continue
		w.w = maxf(0.0, w.w - dt * 0.16); _wake[i] = w; lit = true
	if lit or _mat.get_shader_parameter("wake") == null: _mat.set_shader_parameter("wake", _wake)
	var pl: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	if pl == null or not pl.is_inside_tree(): return
	var held: Dictionary = pl.call("held") if pl.has_method("held") else {}
	_scan.collision_layer = Defs.L_CREATURE if str(held.get("id", "")) == "scanner" else 0

## The scanner's handle on the bloom.
const Mote := preload("res://world/encounters/mote.gd")
