// Jellies: the bell squeezes, arms and tentacles trail behind it. Thin skin, bright rim.
// UV2.y: 0 bell, 1 tentacle or arm (UV2.x = distance from the bell 0..1), 2 inner organs
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 glow_color : source_color = vec3(0.3, 0.9, 1.0);
uniform float glow_energy = 2.0;
uniform float alpha = 0.42;
uniform float bell = 0.3;            // radius
uniform float haze = 0.075;          // water loss per metre: see-through things are drawn after the water pass
uniform float trail = 1.2;           // tentacle length
instance uniform vec4 motion = vec4(0.0);          // phase, squeeze 0..1, drag x, drag z (model space)
instance uniform vec4 show = vec4(1.0, 1.0, 0.0, 0.0);
varying float kind;
vec3 to_lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
float pulse(float p) { float x = fract(p / TAU); return x < 0.3 ? smoothstep(0.0, 0.3, x) : 1.0 - smoothstep(0.3, 1.0, x); }
void vertex() {
	kind = UV2.y; float w = UV2.x;
	if (kind < 0.5) {
		float low = clamp(-VERTEX.y / bell + 0.75, 0.0, 1.3); float q = pulse(motion.x - low * 0.9) * motion.y;
		VERTEX.xz *= 1.0 - 0.34 * q * low * low; VERTEX.y += bell * (0.16 * q - 0.1 * q * low * low);
	} else if (kind < 1.5) {
		float q = pulse(motion.x - 0.9 - w * 2.2) * motion.y;
		VERTEX.xz *= mix(1.0 - 0.3 * q, 0.75 + 0.35 * sin(w * 5.0 - motion.x * 0.5), min(w * 1.5, 1.0)); VERTEX.y += trail * w * 0.1 * q;
		vec2 sway = vec2(sin(w * 6.0 - motion.x * 0.8 + UV.x * 9.0), cos(w * 5.0 - motion.x * 0.7 + UV.x * 7.0)) * 0.07 * trail * w;
		VERTEX.xz += sway + motion.zw * w * w * trail;
	} else VERTEX.y += bell * 0.12 * pulse(motion.x - 0.3) * motion.y;
}
void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))); float rim = pow(f, 2.2);
	float n = texture(noise_tex, UV * vec2(2.0, 3.0)).r;
	vec3 c = to_lin(COLOR.rgb); float a = alpha * (0.30 + 1.25 * rim) * (0.8 + 0.4 * n);
	if (kind > 1.5) a = alpha * 1.5; else if (kind > 0.5) a = alpha * (1.0 - 0.7 * UV2.x) * 1.1;
	ALBEDO = c; ALPHA = clamp(a, 0.0, 0.95) * show.x * exp(-haze * length(VERTEX)) * smoothstep(0.35, 1.3, length(VERTEX)); ROUGHNESS = 0.25; SPECULAR = 0.35; BACKLIGHT = c * 0.7;
	EMISSION = glow_color * COLOR.a * glow_energy * show.y * (0.75 + 0.25 * n) * vec3(exp(-haze * 0.6 * length(VERTEX)), 1.0, 1.0);
}
