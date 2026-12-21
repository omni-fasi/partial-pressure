shader_type canvas_item;
render_mode blend_add, unshaded;
// Real caustics: a fine grid of light rays is bent by a tiling wave field and drawn additively. Where the grid folds, light piles up.
// Drawn on a grid mesh in a small SubViewport; the mesh reaches past 0..1 so the result tiles. Stored at 1/4: 0.25 = average light.
uniform float t = 0.0;
uniform float focus = 0.0042;
uniform float res = 512.0;
varying vec2 from;

vec2 bend(vec2 p) {
	const vec4 W[7] = { vec4(2.0, 1.0, 0.9, 1.0), vec4(-1.0, 3.0, 1.15, 0.9), vec4(3.0, -3.0, 1.4, 0.72), vec4(4.0, 3.0, 1.7, 0.5), vec4(-5.0, 2.0, 1.85, 0.42), vec4(-2.0, -6.0, 2.1, 0.33), vec4(7.0, -2.0, 2.4, 0.22) };
	vec2 g = vec2(0.0);
	// bend the phase too, otherwise plain sines give a woven look
	vec2 q = p + 0.03 * vec2(sin(TAU * (p.y * 2.0 + t * 0.05)), cos(TAU * (p.x * 2.0 - t * 0.04)));
	for (int i = 0; i < 7; i++) { g += W[i].xy * W[i].w * cos(TAU * dot(W[i].xy, q) + W[i].z * t + float(i) * 1.7); }
	return g;
}
void vertex() {
	from = UV;
	VERTEX = (UV + bend(UV) * focus) * res;
}
void fragment() {
	vec2 a = dFdx(from); vec2 b = dFdy(from);
	COLOR = vec4(vec3(min(abs(a.x * b.y - a.y * b.x) * res * res * 0.25, 4.0)), 1.0);
}
