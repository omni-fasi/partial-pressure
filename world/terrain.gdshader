shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/lighting_core.gdshaderinc"
#include "res://art/shaders/lighting_light.gdshaderinc"
// Seabed and every rock on it. World-space projection, so stones, cliffs and ground share one skin and no UVs are needed.
// COLOR: r bare rock, g basalt share of the rock, b crust (coral on the shelf, sulfide at depth), a baked shade.
// UV2 (smokers and vent holes only, zero elsewhere): x heat, the throat glows; y height up a chimney stack, 0 foot .. 1 mouth.
// Texture layers: 0 sand, 1 rock, 2 basalt, 3 coral rock. At most two layers and two projection planes are read per pixel.
// Light: our own light() with micro-shadowing from the photo AO, so cracks stay dark when the lamp rakes across them and open
// up when it looks straight in; the engine's cone specular occlusion gets the smooth mesh normal as the bent normal (horizon).
uniform sampler2DArray tex_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray tex_normal : repeat_enable, filter_linear_mipmap_anisotropic;   // xy only
uniform sampler2DArray tex_ra : repeat_enable, filter_linear_mipmap;                   // roughness, ao
uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;                     // four tiling noises, broad to fine
uniform float shrink_from = 1e6;     // small stones sink away between these distances instead of popping
uniform float shrink_to = 1.1e6;
uniform float glow = 5.0;            // how bright a smoker's throat is

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX *= 1.0 - smoothstep(shrink_from, shrink_to, distance(o, CAMERA_POSITION_WORLD));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

const float TILE[4] = float[](0.40, 0.27, 0.21, 0.50);
const float BUMP[4] = float[](0.85, 1.15, 1.1, 1.5);

vec2 hash2(float n) { return fract(sin(vec2(n * 127.1, n * 311.7)) * 43758.5453); }

// One layer on one plane. Sand: two shifted copies cross-faded along a noise field, which hides the repeat.
// Rock: the same photo again four times larger, which hides it too and gives cliffs cracks of their own size.
void tap(int layer, vec2 p, vec2 dx, vec2 dy, vec2 oa, vec2 ob, float f, float w, inout vec3 alb, inout vec2 nr, inout vec2 ra) {
	float s = TILE[layer]; float l = float(layer);
	dx *= s; dy *= s;
	if (layer > 0) {
		vec3 c = vec3(p * s, l); vec3 g = vec3(p * s * 0.23 + 0.37, l); vec2 gx = dx * 0.23; vec2 gy = dy * 0.23;
		vec3 big = textureGrad(tex_albedo, g, gx, gy).rgb;
		alb += w * mix(textureGrad(tex_albedo, c, dx, dy).rgb, big, 0.42);
		nr += w * ((textureGrad(tex_normal, c, dx, dy).rg * 2.0 - 1.0) * 0.8 + (textureGrad(tex_normal, g, gx, gy).rg * 2.0 - 1.0) * 1.1) * BUMP[layer];
		vec2 r1 = textureGrad(tex_ra, c, dx, dy).rg; vec2 r2 = textureGrad(tex_ra, g, gx, gy).rg;
		ra += w * vec2(mix(r1.x, r2.x, 0.4), r1.y * r2.y);
		return;
	}
	vec3 a = vec3(p * s + oa, l); vec3 b = vec3(p * s + ob, l);
	vec3 ca = textureGrad(tex_albedo, a, dx, dy).rgb; vec3 cb = textureGrad(tex_albedo, b, dx, dy).rgb;
	float m = smoothstep(0.25, 0.75, f - 0.25 * dot(ca - cb, vec3(1.0)));
	alb += w * mix(ca, cb, m);
	nr += w * (mix(textureGrad(tex_normal, a, dx, dy).rg, textureGrad(tex_normal, b, dx, dy).rg, m) * 2.0 - 1.0) * BUMP[layer];
	ra += w * mix(textureGrad(tex_ra, a, dx, dy).rg, textureGrad(tex_ra, b, dx, dy).rg, m);
}

void layer_at(int layer, vec3 dpx, vec3 dpy, vec3 pw, vec2 oa, vec2 ob, float f, out vec3 alb, out vec3 nw, out vec2 ra) {
	alb = vec3(0.0); ra = vec2(0.0); nw = wnrm;
	vec2 n;
	if (pw.y > 0.0) { n = vec2(0.0); tap(layer, wpos.xz, dpx.xz, dpy.xz, oa, ob, f, pw.y, alb, n, ra); nw.x += n.x; nw.z -= n.y; }
	if (pw.x > 0.0) { n = vec2(0.0); tap(layer, wpos.zy, dpx.zy, dpy.zy, oa, ob, f, pw.x, alb, n, ra); nw.z += n.x; nw.y -= n.y; }
	if (pw.z > 0.0) { n = vec2(0.0); tap(layer, wpos.xy, dpx.xy, dpy.xy, oa, ob, f, pw.z, alb, n, ra); nw.x += n.x; nw.y -= n.y; }
}

void fragment() {
	vec3 up = normalize(wnrm); vec3 dpx = dFdx(wpos); vec3 dpy = dFdy(wpos);
	float depth = -wpos.y;
	vec2 q = wpos.xz; vec2 qs = vec2(wpos.x * 0.8 + wpos.z * 0.6, wpos.y);
	float steep = smoothstep(0.85, 0.62, abs(up.y));                    // read the noise from the side on cliffs, so it does not smear down them
	vec4 n_far = texture(tex_noise, q * 0.0043);
	vec4 n_mid = mix(texture(tex_noise, q * 0.031 + 0.37), texture(tex_noise, qs * 0.033 + 0.71), steep);
	vec4 n_near = mix(texture(tex_noise, q * 0.19 + 0.11), texture(tex_noise, qs * 0.17 + 0.53), steep);

	// what lies here
	float rock = smoothstep(0.30, 0.70, COLOR.r + (n_mid.g - 0.5) * 0.55 + (n_near.b - 0.5) * 0.35);
	float silt = smoothstep(0.70, 0.98, up.y + (n_mid.b - 0.5) * 0.6 + (n_near.g - 0.5) * 0.3);   // sediment settles on anything level
	float shelf = 1.0 - smoothstep(58.0, 82.0, depth);
	float coral = COLOR.b * shelf;
	rock *= 1.0 - silt * mix(0.85, 0.30, coral);
	float w[4] = float[](1.0 - rock, rock * (1.0 - coral) * (1.0 - COLOR.g), rock * (1.0 - coral) * COLOR.g, rock * coral);
	int i1 = 0; int i2 = 1;
	if (w[1] > w[0]) { i1 = 1; i2 = 0; }
	if (w[2] > w[i1]) { i2 = i1; i1 = 2; } else if (w[2] > w[i2]) { i2 = 2; }
	if (w[3] > w[i1]) { i2 = i1; i1 = 3; } else if (w[3] > w[i2]) { i2 = 3; }

	// two strongest projection planes
	vec3 pw = pow(abs(up), vec3(5.0)); pw /= pw.x + pw.y + pw.z;
	pw = max(pw - max(min(pw.x, min(pw.y, pw.z)), 0.06), 0.0); pw /= pw.x + pw.y + pw.z;

	float k = n_mid.r * 9.0; float ki = floor(k); float kf = k - ki;
	vec2 oa = hash2(ki); vec2 ob = hash2(ki + 1.0);

	vec3 alb; vec3 nw; vec2 ra;
	layer_at(i1, dpx, dpy, pw, oa, ob, kf, alb, nw, ra);
	float t2 = w[i2] / max(w[i1] + w[i2], 1e-4);
	float l1 = dot(alb, vec3(0.3, 0.6, 0.1));
	int layers[2] = int[](i1, i2);
	vec3 cols[2]; cols[0] = alb;
	if (t2 > 0.02) {
		vec3 a2; vec3 n2; vec2 r2;
		layer_at(i2, dpx, dpy, pw, oa, ob, kf, a2, n2, r2);
		cols[1] = a2;
		// sand fills the low, dark parts of rock first
		float h = i1 == 0 ? r2.g : (i2 == 0 ? 1.0 - ra.g : 0.5);
		t2 = smoothstep(0.22, 0.78, t2 + (h - 0.62) * 0.5);
		nw = mix(nw, n2, t2); ra = mix(ra, r2, t2);
	} else { t2 = 0.0; cols[1] = vec3(0.0); }

	// colour each layer for its depth: the photos were taken on land
	vec3 res[2];
	for (int i = 0; i < 2; i++) {
		vec3 c = cols[i]; float l = dot(c, vec3(0.3, 0.6, 0.1));
		if (layers[i] == 0) {
			vec3 pale = mix(vec3(l), c, 0.42) * vec3(0.92, 0.90, 0.84);
			vec3 slope = l * vec3(0.52, 0.53, 0.46);
			vec3 ooze = l * vec3(0.44, 0.37, 0.30);
			c = mix(mix(pale, slope, smoothstep(45.0, 130.0, depth)), ooze, smoothstep(230.0, 420.0, depth));
			c *= mix(0.74, 1.10, smoothstep(0.25, 0.75, n_far.g * 0.6 + n_mid.a * 0.4));            // drifts of darker silt
			c = mix(c, l * vec3(0.46, 0.48, 0.31), shelf * 0.6 * smoothstep(0.60, 0.80, n_mid.g));   // algal film
		} else if (layers[i] == 3) {
			c = l * vec3(1.02, 0.96, 0.86);
			float a = n_near.r * 0.55 + n_mid.b * 0.45;
			c = mix(c, l * vec3(1.02, 0.50, 0.60), 0.85 * smoothstep(0.52, 0.66, a));                 // coralline pink
			c = mix(c, l * vec3(0.52, 0.56, 0.26), 0.85 * smoothstep(0.53, 0.68, n_near.g * 0.5 + n_mid.a * 0.5));   // turf algae
			c = mix(c, l * vec3(0.46, 0.34, 0.52), 0.7 * smoothstep(0.58, 0.72, n_mid.r * 0.5 + n_near.a * 0.5));    // purple crust
			c *= 0.9;
		} else {
			c *= layers[i] == 1 ? vec3(1.55, 1.5, 1.42) : vec3(4.4, 3.8, 3.35);
			float band = texture(tex_noise, vec2(wpos.y * 0.055 + n_mid.r * 0.10, 0.23)).b;          // strata
			c *= mix(1.0, 0.55 + 0.95 * band, 0.75 * (1.0 - smoothstep(0.55, 0.9, up.y)));
			c = mix(c, l * vec3(1.0, 0.62, 0.66) * 1.5, shelf * 0.45 * smoothstep(0.60, 0.74, n_near.r * 0.6 + n_mid.g * 0.4) * smoothstep(-0.2, 0.5, up.y));
			c = mix(c, c * vec3(0.55, 0.62, 0.40) * 1.5, shelf * 0.6 * smoothstep(0.52, 0.68, n_mid.a) * smoothstep(0.0, 0.6, up.y));
		}
		res[i] = c;
	}
	vec3 col = mix(res[0], res[1], t2);

	// sulfide crust and bacterial mat round the vents
	float sul = COLOR.b * smoothstep(120.0, 170.0, depth);
	if (sul > 0.01) {
		float a = n_near.g * 0.5 + n_mid.b * 0.5;
		float l = dot(col, vec3(0.33)) + 0.06;
		float m = smoothstep(0.62, 0.40, a - (sul - 0.6) * 0.45) * sul;
		vec3 c = mix(vec3(0.33, 0.14, 0.045), vec3(0.46, 0.32, 0.09), smoothstep(0.35, 0.62, n_near.r));
		col = mix(col, c * (0.55 + 1.6 * l), 0.8 * m);
		col = mix(col, vec3(0.44, 0.45, 0.40) * (0.5 + 1.5 * l), 0.75 * sul * smoothstep(0.60, 0.72, n_near.a * 0.6 + n_mid.g * 0.4));
		col = mix(col, vec3(0.56, 0.46, 0.12) * (0.6 + 1.4 * l), 0.7 * smoothstep(0.86, 0.99, sul) * smoothstep(0.52, 0.66, n_near.b));   // sulfur round the hole
	}

	// smokers: black sulfide at the foot, rust and ochre bands up the stack, pale anhydrite and sulfur near the mouth, soot on the lip
	float stack = UV2.y;
	if (stack > 0.0) {
		float band = texture(tex_noise, vec2(wpos.y * 0.42 + n_near.r * 0.35, 0.61)).g;
		vec3 foot = mix(vec3(0.055, 0.05, 0.047), vec3(0.24, 0.10, 0.04), smoothstep(0.55, 0.75, n_near.g));
		vec3 mid = mix(vec3(0.30, 0.13, 0.045), vec3(0.46, 0.30, 0.10), smoothstep(0.40, 0.68, band));
		vec3 top = mix(vec3(0.48, 0.47, 0.43), vec3(0.58, 0.48, 0.15), smoothstep(0.55, 0.75, n_near.b));
		vec3 c = mix(foot, mid, smoothstep(0.25, 0.55, stack + (band - 0.5) * 0.35));
		c = mix(c, top, smoothstep(0.78, 0.95, stack + (n_mid.r - 0.5) * 0.2));
		col = mix(c, vec3(0.045, 0.04, 0.035), smoothstep(0.25, 0.7, UV2.x)) * mix(0.75, 1.15, n_near.a);
	}

	// macro variation: nothing this large is one even colour
	col *= mix(0.72, 1.24, n_far.r) * mix(0.86, 1.12, n_mid.g);
	col *= mix(vec3(1.05, 1.0, 0.93), vec3(0.94, 1.0, 1.05), n_far.b);

	float wet = smoothstep(0.55, 0.8, n_mid.a) * rock;                    // slick biofilm patches catch the lamp
	// The baked shade is big-scale occlusion: half of it darkens the stone itself (silt and stain collect there), the rest only
	// holds back the ambient light, as the lamp and the sun cast real shadows.
	ALBEDO = col * mix(0.55, 1.0, COLOR.a);
	vec3 g = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec3 d = normalize((VIEW_MATRIX * vec4(normalize(nw), 0.0)).xyz);
	vec3 tt; vec3 bb; ls_frame(g, tt, bb);
	NORMAL = g; TANGENT = tt; BINORMAL = bb;
	NORMAL_MAP = ls_normal_encode(d, tt, bb); NORMAL_MAP_DEPTH = 1.0;
	BENT_NORMAL_MAP = ls_bent_geo(NORMAL_MAP);
	ROUGHNESS = clamp(ra.r * mix(1.0, 0.62, wet), 0.26, 1.0);
	// Stone and sand under water: the mineral-water boundary reflects little (n 1.55 against 1.33), slick film a bit more.
	float spec = mix(0.16, 0.30, rock) + 0.12 * wet;
	SPECULAR = spec;
	AO = ra.g * mix(0.4, 1.0, COLOR.a); AO_LIGHT_AFFECT = 0.0;
	ls_cavity = ra.g * mix(0.85, 1.0, COLOR.a); ls_f0 = 0.16 * spec * spec; ls_coat = 0.0; ls_geo = g;
	// water at three hundred degrees in the throat: a dull red-orange that breathes, never a lamp
	float heat = UV2.x * UV2.x;
	if (heat > 0.0) {
		float breathe = 0.78 + 0.22 * sin(TIME * 2.1 + wpos.x * 1.7 + wpos.z * 1.3) * sin(TIME * 3.3 + wpos.y * 2.3);
		EMISSION = vec3(1.0, 0.30, 0.06) * heat * breathe * glow;
	}
}
