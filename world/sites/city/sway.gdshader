// Soft things that stand in the current: sea whips on the hulls and dead stalks in the greenhouse. They lean the way the water
// runs and nod on their own time. COLOR = flesh; the model's height runs 0..1.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform vec3 flow = vec3(1.0, 0.0, 0.0);
uniform float lean = 0.30;
void vertex() {
	float h = clamp(VERTEX.y, 0.0, 1.0); vec3 root = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[1].xyz);
	float t = TIME * 0.6 + root.x * 0.31 + root.z * 0.23;
	vec3 push = flow * (lean + 0.10 * sin(t)) + cross(flow, vec3(0.0, 1.0, 0.0)) * 0.08 * sin(t * 0.73 + h * 2.0);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * push) * h * h * s;
}
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); ROUGHNESS = 0.9; SPECULAR = 0.15; BACKLIGHT = ALBEDO * 0.25; }
