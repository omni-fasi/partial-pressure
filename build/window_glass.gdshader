shader_type spatial;
// Thick acrylic: nearly invisible straight on, pale at a grazing angle, smeared near the frame, crazed when damaged.
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D crack_t : repeat_enable, filter_linear_mipmap;
varying vec3 lp;
varying vec4 cu;
void vertex() { lp = VERTEX; cu = INSTANCE_CUSTOM; }
void fragment() {
	float n = texture(noise_t, lp.xy * 0.42 + cu.x * 5.0).r; float fine = texture(noise_t, lp.xy * vec2(0.7, 3.1) + cu.x).r;
	float f = pow(1.0 - abs(dot(normalize(VIEW), normalize(NORMAL))), 4.0);
	float smear = smoothstep(0.52, 0.8, n) * 0.06 + smoothstep(0.60, 0.85, fine) * 0.03;
	float rim = smoothstep(0.55, 1.05, length(lp.xy * vec2(0.92, 1.25))) * 0.05;
	float dmg = clamp(cu.y, 0.0, 1.0);
	float cr = texture(crack_t, lp.xy * 0.36 + cu.x).r;
	float web = smoothstep(0.028 + 0.04 * dmg, 0.0, cr) * smoothstep(0.15, 0.5, dmg) + smoothstep(0.012, 0.0, abs(cr - 0.09)) * smoothstep(0.55, 0.9, dmg);
	ALBEDO = mix(vec3(0.30, 0.44, 0.42), vec3(0.82, 0.92, 0.92), clamp(web, 0.0, 1.0));
	ALPHA = clamp(0.035 + smear + rim + f * 0.42 + web * 0.75 + dmg * 0.05, 0.0, 0.92);
	ROUGHNESS = 0.07 + n * 0.08; SPECULAR = 0.7;
}
