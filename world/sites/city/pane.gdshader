// Haldane's windows from both sides, one mesh for the town. A pane is grown over, crazed or blind; where the crust is thin the
// room behind it still lets some light through while its lamp lasts.
// COLOR.r: how far it is grown over. COLOR.g: how strongly a lamp shows behind it (0 never). COLOR.b: which building, / 8.
// COLOR.a: 0 steady, 0.3 a hole in the hull (black from afar, open when near), 0.5 flickers, 1 burns for a while and dies. UV across the pane, UV2 its own offset into the noise.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D crack_t : repeat_enable, filter_linear_mipmap;
uniform vec4 lamp[8];                         // per building: rgb light, a = 0..1 power
uniform float since[8];                       // s since the power came to it
varying float dist;
void vertex() { dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	vec2 p = UV + UV2; vec2 e = abs(UV - 0.5) * 2.0;
	bool open = COLOR.a > 0.2 && COLOR.a < 0.4;
	if (open && dist < 9.0 + 5.0 * texture(noise_t, UV * 1.3).r) discard;
	if (pow(pow(e.x, 5.0) + pow(e.y, 5.0), 0.2) > 1.0 && !open) discard;                                   // rounded like the frame
	float n1 = texture(noise_t, p * 0.55).r; float n2 = texture(noise_t, p * 2.1).r; float n3 = texture(noise_t, p * 7.0).r;
	float edge = max(e.x, e.y); float low = smoothstep(0.35, 1.0, UV.y);
	float cover = COLOR.r * 1.15 - 0.42 + edge * edge * 0.36 + low * 0.22 + (n1 - 0.5) * 0.9 + (n2 - 0.5) * 0.45;
	float crust = smoothstep(0.30, 0.42, cover); float film = smoothstep(-0.25, 0.42, cover);
	float web = smoothstep(0.045, 0.0, texture(crack_t, p * 0.42).r) * (1.0 - crust);
	int id = int(COLOR.b * 8.0 + 0.5); float t = TIME + UV2.x * 40.0; float on = lamp[id].a;
	if (COLOR.a > 0.45 && COLOR.a < 0.75) on *= (fract(sin(floor(t * 9.0) * 12.9) * 43758.5) > 0.30 + 0.45 * step(0.5, fract(t * 0.13))) ? 1.0 : 0.12;
	if (COLOR.a >= 0.75) { float s = since[id] - 14.0 - UV2.y * 9.0; on *= s < 0.0 ? 1.0 : (s < 5.0 ? step(0.45, fract(sin(floor(t * 13.0) * 7.7) * 931.7)) * (1.0 - s * 0.16) : 0.0); }
	float hot = exp(-3.2 * dot(UV - vec2(0.32 + 0.36 * fract(UV2.x * 3.7), 0.25), UV - vec2(0.32 + 0.36 * fract(UV2.x * 3.7), 0.25)));
	float light = COLOR.g * on * hot;
	bool see = crust < 0.5 && film < 0.55 + 0.25 * n3 && web < 0.4 && dist < 15.0;                     // clean glass, near enough for the room behind it to be drawn
	if (see) discard;
	vec3 grown = mix(vec3(0.10, 0.085, 0.060), vec3(0.24, 0.215, 0.17), smoothstep(0.4, 0.7, n3)); grown = mix(grown, vec3(0.15, 0.055, 0.035), smoothstep(0.58, 0.68, n2) * 0.7);
	ALBEDO = mix(mix(vec3(0.006, 0.008, 0.008), vec3(0.05, 0.047, 0.036), film), grown, crust) + web * 0.10;
	EMISSION = lamp[id].rgb * light * mix(1.0, 0.025, crust) * mix(1.0, 0.30, film) * (1.0 + web) * 2.2 * (1.0 + 0.9 * smoothstep(25.0, 60.0, dist));
	if (open) { ALBEDO = vec3(0.004); EMISSION = lamp[id].rgb * COLOR.g * on * hot * 0.05; }
	ROUGHNESS = mix(0.35, 0.96, film); SPECULAR = 0.3;
}
