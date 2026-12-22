shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/lighting_core.gdshaderinc"
// Cave rock: the same photographs as the seabed (the terrain's texture arrays), projected in world space on three planes.
// COLOR: r bare rock (0 = silt floor), g basalt share, b flowstone calcite in limestone or bacterial mat in basalt, a cavity shade.
// UV: x daylight that reaches this far in (1 at a mouth, 0 deep inside), y warmth (vent seeps glow dull red in their cracks).
// Direct sunlight is scaled by the daylight term, so the sun never lights a wall under thirty metres of rock; the ambient is held
// back the same way through AO. Lamps and glow light the rest.
uniform sampler2DArray tex_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray tex_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray tex_ra : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;
uniform float glow = 3.5;
uniform float inside_ambient = 0.06;     // share of the open-water ambient that still gets in where no daylight does

varying vec3 wpos;
varying vec3 wnrm;
// LIP (caves.gd turns this into a define for the chunks that hold a way in)
// UV2.x: metres past the lip on the seabed side. The seabed lies just under the rock there; a ragged edge between them.
varying float v_sky;
varying float ls_cavity;
varying float ls_f0;
varying vec3 ls_geo;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_sky = UV.x;
}

const float TILE[3] = float[](0.42, 0.25, 0.22);
const float BUMP[3] = float[](0.9, 1.25, 1.2);

void tap(int layer, vec2 p, vec2 dx, vec2 dy, float w, inout vec3 alb, inout vec2 nr, inout vec2 ra) {
	float s = TILE[layer]; float l = float(layer);
	dx *= s; dy *= s;
	vec3 c = vec3(p * s, l);
	if (layer == 0) {
		alb += w * textureGrad(tex_albedo, c, dx, dy).rgb;
		nr += w * (textureGrad(tex_normal, c, dx, dy).rg * 2.0 - 1.0) * BUMP[0];
		ra += w * textureGrad(tex_ra, c, dx, dy).rg;
		return;
	}
	vec3 g = vec3(p * s * 0.23 + 0.37, l); vec2 gx = dx * 0.23; vec2 gy = dy * 0.23;
	alb += w * mix(textureGrad(tex_albedo, c, dx, dy).rgb, textureGrad(tex_albedo, g, gx, gy).rgb, 0.45);
	nr += w * ((textureGrad(tex_normal, c, dx, dy).rg * 2.0 - 1.0) * 0.8 + (textureGrad(tex_normal, g, gx, gy).rg * 2.0 - 1.0) * 1.2) * BUMP[layer];
	vec2 r1 = textureGrad(tex_ra, c, dx, dy).rg; vec2 r2 = textureGrad(tex_ra, g, gx, gy).rg;
	ra += w * vec2(mix(r1.x, r2.x, 0.4), r1.y * r2.y);
}

void layer_at(int layer, vec3 dpx, vec3 dpy, vec3 pw, out vec3 alb, out vec3 nw, out vec2 ra) {
	alb = vec3(0.0); ra = vec2(0.0); nw = wnrm;
	vec2 n;
	if (pw.y > 0.0) { n = vec2(0.0); tap(layer, wpos.xz, dpx.xz, dpy.xz, pw.y, alb, n, ra); nw.x += n.x; nw.z -= n.y * sign(wnrm.y); }
	if (pw.x > 0.0) { n = vec2(0.0); tap(layer, wpos.zy, dpx.zy, dpy.zy, pw.x, alb, n, ra); nw.z += n.x * sign(wnrm.x); nw.y -= n.y; }
	if (pw.z > 0.0) { n = vec2(0.0); tap(layer, wpos.xy, dpx.xy, dpy.xy, pw.z, alb, n, ra); nw.x += n.x * sign(wnrm.z); nw.y -= n.y; }
}

void fragment() {
	vec3 up = normalize(wnrm); vec3 dpx = dFdx(wpos); vec3 dpy = dFdy(wpos);
	vec2 q = wpos.xz; vec2 qs = vec2(wpos.x * 0.8 + wpos.z * 0.6, wpos.y);
	float steep = smoothstep(0.85, 0.62, abs(up.y));
	vec4 n_far = texture(tex_noise, q * 0.011 + wpos.y * 0.004);
	vec4 n_mid = mix(texture(tex_noise, q * 0.05 + 0.37), texture(tex_noise, qs * 0.05 + 0.71), steep);
	vec4 n_near = mix(texture(tex_noise, q * 0.21 + 0.11), texture(tex_noise, qs * 0.19 + 0.53), steep);
	float basalt = COLOR.g;
	float lip = 0.0;
#ifdef LIP
	float past = UV2.x + (n_mid.r - 0.5) * 1.5 + (n_near.g - 0.5) * 1.1;
	if (past > 0.0) discard;
	lip = smoothstep(-0.9, 0.0, past);                       // sand spills over the edge
#endif
	float lava = step(0.9, basalt);

	// silt lies where the mesh says floor, thinning out on the slopes
	float silt = 1.0 - smoothstep(0.25, 0.75, COLOR.r + (n_mid.g - 0.5) * 0.5 + (n_near.b - 0.5) * 0.3);
	silt *= smoothstep(0.25, 0.6, up.y);
	silt = max(silt, lip * smoothstep(0.55, 0.85, up.y + (n_near.b - 0.5) * 0.4));
	int rock_layer = basalt > 0.5 ? 2 : 1;
	vec3 pw = pow(abs(up), vec3(5.0)); pw /= pw.x + pw.y + pw.z;
	pw = max(pw - max(min(pw.x, min(pw.y, pw.z)), 0.06), 0.0); pw /= pw.x + pw.y + pw.z;

	vec3 alb; vec3 nw; vec2 ra;
	layer_at(rock_layer, dpx, dpy, pw, alb, nw, ra);
	float l = dot(alb, vec3(0.3, 0.6, 0.1));
	vec3 col;
	if (rock_layer == 1) {
		// limestone: pale, a little warm, with dark solution pockets and grey bands
		col = mix(vec3(l), alb, 0.35) * vec3(1.62, 1.55, 1.40);
		float band = texture(tex_noise, vec2(wpos.y * 0.09 + n_mid.r * 0.12, 0.31)).b;
		col *= mix(1.0, 0.62 + 0.8 * band, 0.55 * steep);
		col = mix(col, col * vec3(0.62, 0.55, 0.47), smoothstep(0.55, 0.75, n_mid.a) * 0.6);          // iron and manganese stain
	} else {
		col = alb * mix(vec3(3.0, 2.7, 2.45), vec3(2.2, 2.0, 1.85), lava) * mix(1.0, 1.7, lip);
		col *= mix(1.0, 0.75 + 0.5 * n_near.r, 0.6);
		col = mix(col, col * vec3(1.35, 0.85, 0.6), lava * smoothstep(0.58, 0.72, n_mid.b) * 0.7);    // oxidised red-brown crust
	}
	// flowstone (limestone) or bacterial mat (basalt, where it is warm)
	float flow = COLOR.b * (1.0 - lava);
	if (flow > 0.01) {                                                       // it runs down in tongues, thick at the top, ragged below
		float run = texture(tex_noise, vec2(dot(wpos.xz, vec2(0.21, -0.17)) + n_mid.b * 0.06, wpos.y * 0.03)).r;
		run = mix(n_mid.r, run, steep); // on a roof it only stains
		flow = smoothstep(0.42, 0.78, flow * 0.75 + (run - 0.5) * 1.0 + (n_near.b - 0.5) * 0.3 + step(0.99, COLOR.b));
	}
	if (flow > 0.01) {
		float rip = texture(tex_noise, vec2(wpos.y * 1.6 + n_near.g * 0.8, dot(wpos.xz, vec2(0.37, 0.29)) * 0.3)).g;
		vec3 calc = vec3(0.90, 0.84, 0.70) * mix(0.78, 1.08, rip) * mix(0.85, 1.05, n_near.a);
		col = mix(col, calc, flow * 0.85);
	}
	float mat = COLOR.b * lava;
	if (mat > 0.01) {
		float f = smoothstep(0.35, 0.7, n_near.g * 0.6 + n_mid.r * 0.4);
		vec3 m = mix(vec3(0.82, 0.80, 0.72), vec3(0.78, 0.42, 0.12), f);
		col = mix(col, m, smoothstep(0.05, 0.5, mat) * smoothstep(0.3, 0.55, n_near.b + 0.15));
	}
	if (silt > 0.01) {
		vec3 sa; vec3 sn; vec2 sr;
		layer_at(0, dpx, dpy, pw, sa, sn, sr);
		float sl = dot(sa, vec3(0.3, 0.6, 0.1));
		vec3 sc = sl * mix(vec3(0.62, 0.56, 0.47), vec3(0.24, 0.215, 0.195), basalt) * mix(0.8, 1.1, n_mid.r);
		vec3 sea = mix(mix(sl * vec3(0.92, 0.90, 0.84), sl * vec3(0.52, 0.53, 0.46), smoothstep(45.0, 130.0, -wpos.y)), sl * vec3(0.44, 0.37, 0.30), smoothstep(230.0, 420.0, -wpos.y));
		sc = mix(sc, sea, max(lip, smoothstep(0.5, 1.0, v_sky)));              // as the terrain colours its sand
		float t = smoothstep(0.2, 0.8, silt + (sr.g - 0.6) * 0.4);
		col = mix(col, sc, t); nw = mix(nw, normalize(mix(sn, up, 0.5)), t); ra = mix(ra, vec2(0.95, sr.g), t);
	}
	// near the way in, the rock grows a skin of the sea: algae film and encrusting life where daylight reaches
	float lit = smoothstep(0.35, 0.9, v_sky);
	col = mix(col, l * vec3(0.55, 0.62, 0.42) * 1.7, lit * 0.55 * smoothstep(0.45, 0.65, n_mid.g));
	col *= mix(0.78, 1.18, n_far.r);

	float wet = flow * 0.6 + lava * 0.25 * smoothstep(0.6, 0.8, n_near.a);
	ALBEDO = col * mix(0.5, 1.0, COLOR.a);
	vec3 g = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec3 d = normalize((VIEW_MATRIX * vec4(normalize(nw), 0.0)).xyz);
	vec3 tt; vec3 bb; ls_frame(g, tt, bb);
	NORMAL = g; TANGENT = tt; BINORMAL = bb;
	NORMAL_MAP = ls_normal_encode(d, tt, bb); NORMAL_MAP_DEPTH = 1.0;
	BENT_NORMAL_MAP = ls_bent_geo(NORMAL_MAP);
	ROUGHNESS = clamp(ra.r * mix(1.0, 0.45, wet), 0.22, 1.0);
	float spec = 0.22 + 0.2 * wet;
	SPECULAR = spec;
	AO = ra.g * mix(0.35, 1.0, COLOR.a) * mix(inside_ambient, 1.0, v_sky); AO_LIGHT_AFFECT = 0.0;
	ls_cavity = ra.g * mix(0.8, 1.0, COLOR.a); ls_f0 = 0.16 * spec * spec; ls_geo = g;
	float heat = UV.y;
	if (heat > 0.01) {
		float crack = smoothstep(0.62, 0.74, n_near.r * 0.55 + n_mid.b * 0.45) * smoothstep(0.2, 0.7, up.y + 0.3);
		float breathe = 0.75 + 0.25 * sin(TIME * 1.3 + wpos.x * 0.9 + wpos.z * 0.7) * sin(TIME * 2.2 + wpos.y * 1.9);
		EMISSION = vec3(1.0, 0.28, 0.05) * heat * heat * crack * breathe * glow + vec3(0.9, 0.3, 0.08) * heat * heat * 0.04 * glow;
	}
}

// The shared surface response, with the sun held back by the rock overhead.
void light() {
	vec3 n = NORMAL; vec3 l = LIGHT; vec3 v = VIEW;
	float nl = dot(n, l);
	float shade = ATTENUATION * ls_micro_shadow(nl, ls_cavity) * ls_terminator(ls_geo, l);
	if (LIGHT_IS_DIRECTIONAL) shade *= v_sky * v_sky;
	float cnl = max(nl, 0.0);
	if (shade * cnl > 0.0) {
		float nv = max(dot(n, v), 1e-4);
		vec3 h = normalize(v + l);
		float lh = clamp(dot(l, h), 0.0, 1.0); float nh = clamp(dot(n, h), 0.0, 1.0);
		vec3 lc = LIGHT_COLOR * shade;
		float r = max(ROUGHNESS, 0.04); float a = r * r;
		DIFFUSE_LIGHT += lc * ls_burley(cnl, nv, lh, r);
		vec3 f0 = vec3(ls_f0);
		vec3 f = f0 + (clamp(50.0 * ls_f0, 0.0, 1.0) - f0) * ls_pow5(1.0 - lh);
		SPECULAR_LIGHT += lc * f * (ls_d_ggx(nh, a) * ls_v_smith(cnl, nv, a) * cnl * SPECULAR_AMOUNT);
	}
}
