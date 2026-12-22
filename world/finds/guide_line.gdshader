// Guide line: braided nylon a few millimetres thick. Far away a line that thin falls between pixels and flickers out,
// so the tube swells with distance to stay about a pixel and a half wide; close up it is its real size and catches the lamp.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 colour : source_color = vec3(0.88, 0.86, 0.78);
uniform float radius = 0.0065;
uniform float per_metre = 0.0011;     // radius per metre of distance that keeps it visible at 1080p
uniform float sheen = 0.04;           // a trace of self-light, so a line in total darkness still reads where the lamp grazes it

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(wp, CAMERA_POSITION_WORLD);
	VERTEX += NORMAL * max(0.0, d * per_metre - radius);
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = 0.55;
	SPECULAR = 0.45;
	EMISSION = colour * sheen;
}
