// Haldane's greenhouse kelp: fronds grown wild out of the dome. Bends more towards the tip, each frond on its own phase.
// Height along the frond comes from the model-space y over `tall`.
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color = vec3(0.10, 0.11, 0.04);
uniform vec3 tip_color : source_color = vec3(0.30, 0.26, 0.09);
uniform float tall = 6.0;
uniform float sway = 0.5;
varying float h;
void vertex() {
	h = clamp(VERTEX.y / tall, 0.0, 1.0);
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = TIME * 0.55 + root.x * 0.21 + root.z * 0.17;
	float bend = h * h * sway * tall * 0.25;
	VERTEX.x += sin(t + h * 1.7) * bend;
	VERTEX.z += sin(t * 0.77 + 1.3 + h * 1.3) * bend * 0.7;
}
void fragment() {
	ALBEDO = mix(base_color, tip_color, h);
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.16, 0.18, 0.05);
}
