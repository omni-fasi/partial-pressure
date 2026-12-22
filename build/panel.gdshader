shader_type spatial;
// One shader for every built surface (hull plates, trims, doors, pipes), so a whole room is a handful of draw calls.
// Vertex colour = paint colour (sRGB), alpha = material class / 7:
// 0 enamel, 1 bare metal, 2 padding, 3 rubber, 4 tread plate, 5 open grating, 6 lamp, 7 hazard stripes
// Light: our own light() (art/shaders/lighting_light.gdshaderinc) for micro-shadowing in the plate detail and a clear coat on the
// enamel; the engine's cone specular occlusion gets the geometric normal as the bent normal, so it also does horizon occlusion.
// The coat's reflection of the room is the surface's own (glossier where the coat is whole): the engine's CLEARCOAT would add
// a second reflection lookup on every plate pixel, about 0.2 ms full screen.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/lighting_core.gdshaderinc"
#include "res://art/shaders/lighting_light.gdshaderinc"

uniform sampler2D paint_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paint_r : hint_roughness_g, repeat_enable, filter_linear_mipmap;
uniform sampler2D bare_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fabric_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plate_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rust_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D crack_t : repeat_enable, filter_linear_mipmap;
instance uniform vec4 extra = vec4(0.0);      // same meaning as the instance data, for loose parts such as door leaves

varying vec3 lp;
varying vec3 ln;
varying vec4 cu;                              // seed, damage 0..1, stress ratio, fouling 0..1 (+1 on the bottom row of outer walls)
varying flat vec3 up_l;
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;

void vertex() {
	lp = VERTEX; ln = NORMAL; cu = INSTANCE_CUSTOM + extra;
	mat3 m = mat3(MODELVIEW_MATRIX);
	ax = normalize(m[0]); ay = normalize(m[1]); az = normalize(m[2]);
	up_l = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec3 an = abs(normalize(ln));
	vec2 uv; vec3 t; vec3 b;
	if (an.z >= an.x && an.z >= an.y) { uv = vec2(lp.x, -lp.y); t = ax; b = ay; }
	else if (an.y >= an.x) { uv = vec2(lp.x, lp.z); t = ax; b = -az; }
	else { uv = vec2(lp.z, -lp.y); t = az; b = ay; }
	int k = int(COLOR.a * 7.0 + 0.5);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec2 so = vec2(cu.x * 7.31, cu.x * 3.77);                       // each plate gets its own stains
	float n1 = texture(noise_t, uv * 0.31 + so).r;
	float n2 = texture(noise_t, uv * 1.9 + so.yx).r;
	float hgt = dot(lp, up_l);                                      // -1.25 floor .. 1.25 ceiling on a wall
	float facing_up = dot(normalize(ln), up_l);
	float wall = 1.0 - abs(facing_up);
	float edge = smoothstep(0.08, 0.28, 1.0 - max(an.x, max(an.y, an.z)));      // bevels have slanted normals: paint chips there
	float rough = 0.55; float metal = 0.0; float ao = 1.0;
	float cav = 1.0; float coat = 0.0;
	vec2 nm = vec2(0.0);
	vec3 bare = texture(bare_a, uv * 0.8).rgb;
	float low = step(0.99, cu.w);                                  // bottom row of an outer wall
	float foul = cu.w - low;
	float outside = step(0.001, cu.w);                              // only faces in the sea carry growth
	vec3 rust = texture(rust_a, uv * 0.9).rgb;

	if (k == 0 || k == 7) {
		if (k == 7) c = mix(vec3(0.015), vec3(0.86, 0.45, 0.03), step(0.5, fract((lp.x + lp.y + lp.z) * 7.0)));
		// Outside the brush marks of the enamel would read as corrugation from a few metres: keep them faint.
		nm = (texture(paint_n, uv * 0.8).xy * 2.0 - 1.0) * mix(0.55, 0.22, outside);
		rough = mix(0.34 + texture(paint_r, uv * 0.8).g * 0.42, 0.58 + n1 * 0.2, outside);
		// A boot-top band of antifouling, painted level round the bottom of the hull.
		float boot = low * wall * (k == 0 ? 1.0 : 0.0) * (1.0 - smoothstep(-0.865, -0.855, hgt));
		c = mix(c, vec3(0.11, 0.032, 0.022), boot);
		float chip = smoothstep(0.605, 0.675, n2 * 0.62 + edge * 0.19 + n1 * 0.10 + foul * 0.06 - outside * (0.05 - edge * 0.05));
		c *= 0.86 + 0.24 * n1;
		c = mix(c, mix(bare * 0.55, rust * 0.7, outside), chip * 0.7); metal = chip * 0.4 * (1.0 - outside); rough = mix(rough, 0.5 + outside * 0.3, chip);
		// 1970s gloss enamel: a thin hard coat over the pigment, dull outside, where the sea has worked on it and
		// water against enamel reflects a tenth of what air does.
		coat = (1.0 - chip) * mix(0.85, 0.12, outside) * (0.8 + 0.2 * n2); cav = 1.0 - 0.12 * chip;
	} else if (k == 1) {
		// The vertex colour is the metal's own reflectance (sRGB); the photo only adds its grain (mean 0.30 linear).
		c *= bare * 3.1; metal = 0.9 - 0.25 * n2; rough = 0.30 + n1 * 0.26; c *= 0.86 + 0.24 * n2;
	} else if (k == 2) {
		float fine = clamp(1.0 - length(fwidth(uv)) * 260.0, 0.0, 1.0);          // the weave would shimmer from afar
		nm = (texture(fabric_n, uv * 1.6).xy * 2.0 - 1.0) * 0.55 * fine;
		c *= 0.80 + 0.34 * n1; rough = 0.82; c *= mix(1.0, 0.55, edge);
		cav = mix(1.0, 0.5, smoothstep(0.10, 0.42, length(nm)));        // the stitched dips of the quilting
	} else if (k == 3) {
		nm = (texture(fabric_n, uv * 1.7).xy * 2.0 - 1.0) * 0.25; rough = 0.72 + 0.2 * n2; c *= 0.8 + 0.5 * n1;
		cav = mix(1.0, 0.7, smoothstep(0.05, 0.2, length(nm)));
	} else if (k == 4) {
		vec3 pn = texture(plate_n, uv * 1.2).xyz * 2.0 - 1.0; nm = pn.xy * 1.1;
		float raised = smoothstep(0.02, 0.35, length(pn.xy));
		float worn = smoothstep(0.42, 0.72, n1 * 0.7 + n2 * 0.35);
		c = mix(c * (0.75 + 0.4 * n1), bare * 0.55, clamp(worn * 0.55 + raised * worn * 0.6 + edge * 0.5, 0.0, 0.9));
		metal = 0.35 * worn; rough = 0.62 - 0.22 * worn;
		cav = mix(0.62, 1.0, raised * 0.6 + worn * 0.4);                 // grime sits in the flat between the bosses
	} else if (k == 5) {
		vec2 g = vec2(uv.x / 0.055, uv.y / 0.16); vec2 f = abs(fract(g) - 0.5);
		vec2 w = fwidth(g);
		float bar = max(smoothstep(0.34 - w.x, 0.34 + w.x, f.x), smoothstep(0.42 - w.y, 0.42 + w.y, f.y));
		bar = mix(bar, 0.42, clamp(max(w.x, w.y) * 1.6 - 0.4, 0.0, 1.0));
		c = mix(vec3(0.03, 0.032, 0.034), c * bare * 2.6, bar); metal = 0.75 * bar; rough = mix(0.95, 0.42, bar); ao = mix(0.25, 1.0, bar);
		cav = ao;
	} else if (k == 6) {
		EMISSION = c * 2.4; c *= 0.2; rough = 0.4; coat = 0.6;
	}

	if (k != 6) {
		// Runs of dirt down the walls, a dark tide near the floor. Outside: rust weeping from the seams, silt banked low on every plate.
		float streak = texture(noise_t, vec2(uv.x * 2.3 + so.y, uv.y * 0.16 + so.x)).r;
		float runs = wall * smoothstep(0.50, 0.78, streak * 0.75 + n1 * 0.3);
		float tide = wall * smoothstep(-0.7, -1.3, hgt) * (0.5 + n1);
		float dirt = mix(runs * 0.34 + tide * 0.30, tide * 0.42 + low * wall * smoothstep(0.2, -1.2, hgt) * 0.25, outside);
		dirt += (1.0 - wall) * smoothstep(0.45, 0.8, n1) * mix(0.22, 0.12, outside);
		c = mix(c, mix(vec3(0.055, 0.045, 0.032), vec3(0.085, 0.072, 0.050), outside), clamp(dirt, 0.0, 0.7)); rough = mix(rough, 0.85, dirt * 0.8);
		coat *= 1.0 - clamp(dirt * 1.4, 0.0, 1.0);
		float weep = outside * runs * smoothstep(0.70, 0.86, streak) * smoothstep(0.45, 0.7, n2) * 0.4;
		c = mix(c, rust * vec3(0.55, 0.42, 0.32), weep); rough = mix(rough, 0.9, weep);
		// Sediment settles on whatever faces up.
		float settle = outside * smoothstep(0.55, 0.9, facing_up) * smoothstep(0.35, 0.7, n1 * 0.9 + n2 * 0.2);
		c = mix(c, vec3(0.30, 0.28, 0.22), settle * 0.6); rough = mix(rough, 0.95, settle);
		// Marine growth outside, thickest low down.
		float grow = (foul + 0.3 * low * smoothstep(-0.5, -1.2, hgt)) * smoothstep(0.62, 0.30, n1 * 0.8 + n2 * 0.25 - 0.22 * max(facing_up, 0.0) - 0.10 * wall * smoothstep(0.3, -1.2, hgt));
		c = mix(c, mix(vec3(0.050, 0.062, 0.030), vec3(0.17, 0.155, 0.10), smoothstep(0.55, 0.7, n2)), clamp(grow, 0.0, 0.85));
		rough = mix(rough, 0.95, grow); metal *= 1.0 - grow; coat *= 1.0 - clamp(grow + settle, 0.0, 1.0);
		cav *= 1.0 - 0.3 * clamp(grow, 0.0, 1.0);
		// Overstressed paint crazes in slanted bands; real damage opens cracks that weep rust.
		float strain = smoothstep(0.75, 1.15, cu.z);
		if (strain > 0.0 && k <= 1) {
			float band = abs(fract((uv.x + uv.y + (n1 - 0.5) * 0.22) * 9.0) - 0.5);
			float craze = smoothstep(0.10, 0.02, band) * smoothstep(0.42, 0.66, n1 + 0.15);
			c = mix(c, vec3(0.42, 0.40, 0.36), craze * strain * 0.75); rough = mix(rough, 0.9, craze * strain); coat *= 1.0 - craze * strain;
		}
		if (cu.y > 0.02) {
			float cr = texture(crack_t, uv * 0.55 + so).r + (n2 - 0.5) * 0.06;
			float spread = smoothstep(0.75, 0.25, n1 - cu.y * 0.35);
			float line = smoothstep(0.030 + 0.075 * cu.y, 0.0, cr) * spread;
			float halo = smoothstep(0.22 + 0.2 * cu.y, 0.0, cr) * spread * clamp(cu.y * 1.6, 0.0, 1.0);
			c = mix(c, texture(rust_a, uv * 0.9).rgb * 0.55, halo * 0.8); c = mix(c, vec3(0.004), line);
			rough = mix(rough, 0.95, halo); metal *= 1.0 - halo; coat *= 1.0 - halo; cav *= 1.0 - 0.6 * line;
		}
	}
	// The detail goes in as a normal map over the smooth face, so the clear coat and the horizon test keep the real surface.
	vec3 g = normalize(NORMAL);
	vec3 d = normalize(g + (t * nm.x + b * nm.y) * 0.8);
	vec3 tt = normalize(t - g * dot(t, g)); vec3 bb = cross(g, tt);
	NORMAL = g; TANGENT = tt; BINORMAL = bb;
	NORMAL_MAP = ls_normal_encode(d, tt, bb); NORMAL_MAP_DEPTH = 1.0;
	BENT_NORMAL_MAP = ls_bent_geo(NORMAL_MAP);
	// In sea water a dielectric reflects far less than in air (0.003 against 0.04); outside faces get a wet-paint middle.
	float spec = mix(0.5, 0.3, outside);
	ALBEDO = c; ROUGHNESS = clamp(mix(rough, 0.24, 0.6 * coat), 0.05, 1.0); METALLIC = metal; SPECULAR = spec;
	AO = ao * mix(1.0, cav, 0.6); AO_LIGHT_AFFECT = 0.0;
	ls_cavity = cav; ls_f0 = 0.16 * spec * spec; ls_coat = coat; ls_geo = g;
}
