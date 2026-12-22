shader_type spatial;
// Thick acrylic with a real Fresnel curve. Blending is premultiplied: the reflection is added at full strength and ALPHA is only
// what the pane takes away from the view behind it (the reflected share, smears, crazing). Head-on a window shows the sea with a
// faint ghost of the room; towards a grazing angle it turns into a mirror of the room (its reflection probe, else the sky).
render_mode blend_premul_alpha, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx, specular_occlusion_disabled;
#include "res://art/shaders/lighting_core.gdshaderinc"
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D crack_t : repeat_enable, filter_linear_mipmap;
varying vec3 lp;
varying vec4 cu;
void vertex() { lp = VERTEX; cu = INSTANCE_CUSTOM; }
void fragment() {
	float n = texture(noise_t, lp.xy * 0.42 + cu.x * 5.0).r; float fine = texture(noise_t, lp.xy * vec2(0.7, 3.1) + cu.x).r;
	float smear = smoothstep(0.55, 0.85, n) * 0.03 + smoothstep(0.62, 0.88, fine) * 0.018;
	float rim = smoothstep(0.55, 1.05, length(lp.xy * vec2(0.92, 1.25))) * 0.03;
	float dmg = clamp(cu.y, 0.0, 1.0);
	float cr = texture(crack_t, lp.xy * 0.36 + cu.x).r;
	float web = smoothstep(0.028 + 0.04 * dmg, 0.0, cr) * smoothstep(0.15, 0.5, dmg) + smoothstep(0.012, 0.0, abs(cr - 0.09)) * smoothstep(0.55, 0.9, dmg);
	web = clamp(web, 0.0, 1.0);
	// smears and crazing scatter: they blur the reflection and catch light of their own
	float film = clamp(smear + rim + web * 0.75 + dmg * 0.05, 0.0, 0.9);
	float rough = 0.035 + n * 0.03 + film * 0.9;
	float nv = abs(dot(normalize(VIEW), normalize(NORMAL)));
	float f = ls_fresnel_rough1(nv, 0.04, rough);                     // air to acrylic, n 1.49
	ALBEDO = mix(vec3(0.30, 0.44, 0.42), vec3(0.82, 0.92, 0.92), web) * film;     // premultiplied
	ALPHA = clamp(f + film * (1.0 - f) + 0.02, 0.0, 0.96);             // 0.02: thick acrylic swallows a little
	ROUGHNESS = rough; METALLIC = 0.0; SPECULAR = 0.5;
}
