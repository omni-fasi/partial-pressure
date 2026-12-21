class_name DevGlow
extends RefCounted
## One shared material for things that glow by a varying amount: lamp tubes, furnace mouths, reactor windows.
## Build the part with DevGlow.mat(), then DevGlow.put(node, color, level) whenever it changes. Level 0 = cold, dark surface.
static var _m: ShaderMaterial
static func mat() -> ShaderMaterial:
	if _m == null:
		var sh := Shader.new(); sh.code = CODE; _m = ShaderMaterial.new(); _m.shader = sh; _m.resource_name = "dev_glow"
	return _m
## churn 0 = even light, 1 = molten or boiling look.
static func put(n: GeometryInstance3D, color: Color, level: float, churn := 0.0, base := Color(0.55, 0.53, 0.48)) -> void:
	n.set_instance_shader_parameter("tint", Vector3(color.r, color.g, color.b)); n.set_instance_shader_parameter("level", level)
	n.set_instance_shader_parameter("churn", churn); n.set_instance_shader_parameter("base", Vector3(base.r, base.g, base.b))
## Colour of hot metal, t 0 = dull red, 1 = near white.
static func heat(t: float) -> Color: return Color(1.0, 0.10 + 0.55 * t, 0.01 + 0.28 * t * t)
const CODE := "
shader_type spatial;
instance uniform vec3 tint = vec3(1.0);
instance uniform vec3 base = vec3(0.5);
instance uniform float level = 0.0;
instance uniform float churn = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
void fragment() {
	float n = 1.0;
	if (churn > 0.0) { float a = noise(at * 14.0 + vec3(0.0, TIME * 0.35, 0.0)); float b = noise(at * 34.0 - vec3(TIME * 0.5, 0.0, 0.0)); n = mix(1.0, smoothstep(0.15, 0.75, a * 0.65 + b * 0.35) * 1.5 + 0.12, churn); }
	ALBEDO = base * (1.0 - 0.6 * clamp(level, 0.0, 1.0)); ROUGHNESS = 0.45;
	EMISSION = tint * level * n;
}
"
