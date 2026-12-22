// Glass sponge reef on the wall (plant_models._glass_reef): a basket lattice of silica, square mesh with diagonal braces and holes
// between. Light runs along the fibres. Far off the lattice closes up into a pale chimney instead of flickering.
// INSTANCE_CUSTOM: random, tint, growth 0..1, height
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 flow = vec3(0.0);
uniform float flow_clock = 0.0;
uniform vec3 visitor = vec3(0.0, 9999.0, 0.0);
uniform float fade_from = 56.0;
uniform float fade_to = 70.0;
uniform vec3 glow_color : source_color = vec3(0.40, 0.95, 0.80);
uniform float glow_energy = 0.9;
uniform float rows = 34.0;
uniform float cols = 7.0;
varying vec3 tint;
varying float seed;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz; vec4 k = INSTANCE_CUSTOM;
	float grow = k.z * smoothstep(fade_to, fade_from, distance(root, CAMERA_POSITION_WORLD));
	vec3 p = VERTEX - root; p *= vec3(mix(1.0, grow, 0.5), grow, mix(1.0, grow, 0.5)) * step(0.001, grow);
	VERTEX = root + p; tint = mix(vec3(1.0, 1.0, 0.96), vec3(0.92, 0.97, 1.0), k.y); seed = k.x;
}
void fragment() {
	vec2 g = vec2(UV.y * cols, UV.x * rows);
	float w = max(fwidth(g.x), fwidth(g.y));
	float lx = abs(fract(g.x) - 0.5) * 2.0; float ly = abs(fract(g.y) - 0.5) * 2.0;
	float ld = abs(fract((g.x + g.y) * 0.5) - 0.5) * 2.0; float le = abs(fract((g.x - g.y) * 0.5) - 0.5) * 2.0;
	float t = 0.80 - w * 1.5;
	float fib = max(max(smoothstep(t, t + 0.08, lx), smoothstep(t, t + 0.08, ly)), max(smoothstep(t + 0.08, t + 0.14, ld), smoothstep(t + 0.08, t + 0.14, le)));
	float solid = max(fib, max(step(0.9, UV.x), smoothstep(0.12, 0.0, UV.x)));
	solid = max(solid, smoothstep(0.25, 0.6, w));                                     // too small to see the holes: a closed wall
	if (solid < 0.5) discard;
	float n = texture(noise_tex, UV * vec2(2.0, 6.0) + seed).r;
	vec3 c = vec3(0.56, 0.57, 0.52) * tint * (0.8 + 0.4 * n);
	c *= mix(vec3(0.55, 0.50, 0.42), vec3(1.0), smoothstep(0.0, 0.22, UV2.x));        // silt on the lower half
	ALBEDO = c; ROUGHNESS = 0.35; SPECULAR = 0.45; BACKLIGHT = c * 0.5;
	EMISSION = glow_color * glow_energy * fib * (0.05 + 0.04 * sin(TIME * 0.6 + UV.x * 12.0 + seed * 20.0));
}
