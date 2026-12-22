// Direct light for opaque PARTIAL PRESSURE surfaces with micro-shadowing and an optional clear coat.
// Include after lighting_core.gdshaderinc. Writing light() replaces the engine's per-light shading for the material, so this
// is the whole of it: Burley diffuse plus GGX specular, shadows through ATTENUATION, the light's specular share through
// SPECULAR_AMOUNT. Albedo, (1 - metallic) and AO_LIGHT_AFFECT are applied by the engine afterwards; keep AO_LIGHT_AFFECT
// at 0, the cavity term below does that job by light direction.
// fragment() must set all four:
varying float ls_cavity;        // small-scale AO for micro-shadowing, 1 = open
varying float ls_f0;            // dielectric reflectance at normal incidence (the engine's 0.16 * SPECULAR^2)
varying float ls_coat;          // clear coat strength 0..1 (enamel), 0 = none
varying vec3 ls_geo;            // geometric (smooth) normal, view space

const float LS_COAT_A = 0.045;  // clear coat GGX alpha: glossy, but no single-pixel glints under a point lamp

void light() {
	vec3 n = NORMAL; vec3 l = LIGHT; vec3 v = VIEW;
	float nl = dot(n, l);
	float shade = ATTENUATION * ls_micro_shadow(nl, ls_cavity) * ls_terminator(ls_geo, l);
	float cnl = max(nl, 0.0);
	if (shade * cnl > 0.0) {
		float nv = max(dot(n, v), 1e-4);
		vec3 h = normalize(v + l);
		float lh = clamp(dot(l, h), 0.0, 1.0); float nh = clamp(dot(n, h), 0.0, 1.0);
		float fw = ls_pow5(1.0 - lh);
		vec3 lc = LIGHT_COLOR * shade;
		float keep = 1.0;
		if (ls_coat > 0.0) {
			float gl = clamp(dot(ls_geo, l), 0.0, 1.0); float gh = clamp(dot(ls_geo, h), 0.0, 1.0);
			float fc = mix(0.04, 1.0, fw) * ls_coat;
			float vk = 0.25 / (lh * lh + 1e-4);                      // Kelemen: a thin coat needs no full Smith term
			SPECULAR_LIGHT += lc * (ls_d_ggx(gh, LS_COAT_A) * vk * fc * gl * SPECULAR_AMOUNT);
			keep = 1.0 - fc;
		}
		float r = max(ROUGHNESS, 0.04); float a = r * r;
		DIFFUSE_LIGHT += lc * (ls_burley(cnl, nv, lh, r) * keep);
		vec3 f0 = mix(vec3(ls_f0), ALBEDO, METALLIC);
		float f90 = clamp(50.0 * dot(f0, vec3(0.33)), METALLIC, 1.0);
		vec3 f = f0 + (f90 - f0) * fw;
		SPECULAR_LIGHT += lc * f * (ls_d_ggx(nh, a) * ls_v_smith(cnl, nv, a) * cnl * keep * SPECULAR_AMOUNT);
	}
}
