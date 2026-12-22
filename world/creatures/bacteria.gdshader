// Bacteria mats round vents, in the lava tubes and at cold seeps (plant_models._bacteria). A fuzzy skin with a frayed edge and a
// few streamers that wave in the warm water. Orange and faintly lit where the water is full of iron (custom tint 0), white at
// cold seeps (tint 1). INSTANCE_CUSTOM: random, tint, growth 0..1, -
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 flow = vec3(0.0);
uniform float flow_clock = 0.0;
uniform vec3 visitor = vec3(0.0, 9999.0, 0.0);
uniform float fade_from = 34.0;
uniform float fade_to = 46.0;
uniform vec3 tint_a : source_color = vec3(0.60, 0.34, 0.14);
uniform vec3 tint_b : source_color = vec3(0.74, 0.72, 0.64);
uniform vec3 glow_color : source_color = vec3(1.0, 0.40, 0.08);
uniform float glow_energy = 0.55;
varying float warm;
varying vec2 wpos;
vec3 to_lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz; vec4 k = INSTANCE_CUSTOM;
	float grow = k.z * smoothstep(fade_to, fade_from, distance(root, CAMERA_POSITION_WORLD));
	vec3 p = (VERTEX - root) * grow; float b = UV2.y;
	float a = flow_clock * 1.3 + k.x * 6.2832 + UV.x * 3.0 + p.x * 11.0;
	vec3 off = (vec3(sin(a), 0.0, cos(a * 0.8)) * 0.02 + flow * 0.06) * b;
	VERTEX = root + p + off * grow;
	warm = 1.0 - k.y; wpos = VERTEX.xz;
}
void fragment() {
	float n1 = texture(noise_tex, wpos * 0.9).r; float n2 = texture(noise_tex, wpos * 6.0 + n1).r;
	if (UV2.x < 0.01 && UV.y > 0.55 + 0.75 * n2 * n1) discard;                         // a frayed rim, never the same twice
	vec3 c = mix(tint_b * (0.86 + 0.14 * COLOR.r), to_lin(COLOR.rgb) * tint_a, warm);     // white where cold, orange where warm
	c *= 0.75 + 0.45 * n2;
	ALBEDO = clamp(c, 0.0, 1.0); ROUGHNESS = 0.95; SPECULAR = 0.15; BACKLIGHT = c * 0.3;
	float pulse = 0.65 + 0.35 * sin(TIME * 0.25 + wpos.x * 0.3 + wpos.y * 0.2);
	EMISSION = glow_color * warm * glow_energy * COLOR.a * pulse * (0.3 + 0.9 * n2);
}
