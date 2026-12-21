shader_type spatial;
// Seams of a part that was just placed glow and cool down.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform float heat = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; VERTEX += NORMAL * 0.006; }
void fragment() {
	float seam = smoothstep(1.02, 1.24, max(abs(lp.x), abs(lp.y)));
	vec3 hot = mix(vec3(0.9, 0.13, 0.01), vec3(1.0, 0.72, 0.30), heat);
	ALBEDO = hot * (seam * 1.6 + 0.10) * heat * heat; ALPHA = 1.0;
}
