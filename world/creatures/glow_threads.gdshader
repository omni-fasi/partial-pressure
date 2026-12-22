// Glow-worm curtains on cave roofs (plant_models._glow_worms, placed by cave_life.gd). The threads hang straight down and sway a
// little; anything swimming close sets them swinging. The beads give their own light. A lamp kept on them makes the larvae dim
// it (`dim`, eased by cave_life.gd): turn the lamp off and they come back.
// INSTANCE_CUSTOM: random, -, growth 0..1, -
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 flow = vec3(0.0);
uniform float flow_clock = 0.0;
uniform vec3 visitor = vec3(0.0, 9999.0, 0.0);
uniform float fade_from = 34.0;
uniform float fade_to = 46.0;
uniform vec3 glow_color : source_color = vec3(0.36, 0.95, 0.78);
uniform float glow_energy = 9.0;
uniform float dim = 1.0;
varying float twinkle;
varying float far_;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz; vec4 k = INSTANCE_CUSTOM; float h = UV2.x;
	far_ = smoothstep(fade_to, fade_from, distance(root, CAMERA_POSITION_WORLD));
	float keep = 0.35 + 0.65 * fract(k.x * 13.7);                                    // each curtain lets down its own share of the threads
	float grow = k.z * far_ * step(fract(sin(UV.x * 91.7 + k.x * 47.3) * 43758.5), keep);
	vec3 p = (VERTEX - root) * grow;
	float ph = k.x * 6.2832 + p.x * 9.0 + p.z * 7.0;
	vec3 sway = vec3(sin(TIME * 0.45 + ph + h * 2.5), 0.0, cos(TIME * 0.37 + ph * 1.3 + h * 2.1)) * 0.03;
	float near = smoothstep(3.5, 0.6, distance(root + p, visitor));
	sway += vec3(sin(TIME * 2.1 + ph), 0.0, cos(TIME * 1.7 + ph)) * 0.12 * near + vec3(flow.x, 0.0, flow.z) * 0.4;
	VERTEX = root + p + sway * h * h * 1.7;
	twinkle = fract(k.x * 7.0 + h * 13.0 + p.x * 31.0);
}
void fragment() {
	float g = COLOR.a; vec3 silk = vec3(0.62, 0.70, 0.68);
	ALBEDO = silk; ROUGHNESS = 0.22; SPECULAR = 0.65; BACKLIGHT = silk * 0.6;
	float tw = 0.7 + 0.3 * sin(TIME * (0.5 + twinkle) + twinkle * 40.0);
	EMISSION = glow_color * (smoothstep(0.3, 0.9, g) * g * glow_energy * dim * tw + 0.05 * g) * far_;
}
