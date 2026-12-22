shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_draw_opaque;
// The top of the sea, opaque on purpose: it writes depth, so the sea pass gives it the right haze from below.
// From below you see the sky through Snell's window and, past the critical angle, the dark water mirrored.
#include "underwater_common.gdshaderinc"
#include "sea_surface_sky.gdshaderinc"
uniform float reach = 900.0;
varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = length(VERTEX.xz);
	w.y = wave_h(w.xz, max(r * 0.05, 0.4)) * (1.0 - smoothstep(reach * 0.5, reach * 0.9, r));   // drop waves the ring spacing cannot carry
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec3 V = normalize(wpos - CAMERA_POSITION_WORLD);
	float dist = distance(wpos, CAMERA_POSITION_WORLD);
	if (st_n > 0 && dry_at(wpos) > 0.5) { discard; }                  // a hull that breaks the surface stays dry inside
	float far = 1.0 / (1.0 + dist * 0.012);
	vec2 g = wave_grad(wpos.xz);
	vec2 q = wpos.xz;
	float ch = 0.55 + storm * 1.1;                                     // chop the waves are too long for
	vec2 e = vec2(0.012, 0.0);
	vec2 a1 = q * 0.083 + wtime * vec2(0.021, 0.012); vec2 a2 = q * 0.27 - wtime * vec2(0.035, -0.027);
	float lod = log2(max(dist * 0.02, 1.0));
	vec2 d1 = vec2(textureLod(noise_tex, a1 + e.xy, lod).r - textureLod(noise_tex, a1 - e.xy, lod).r, textureLod(noise_tex, a1 + e.yx, lod).r - textureLod(noise_tex, a1 - e.yx, lod).r);
	vec2 d2 = vec2(textureLod(noise_tex, a2 + e.xy, lod).r - textureLod(noise_tex, a2 - e.xy, lod).r, textureLod(noise_tex, a2 + e.yx, lod).r - textureLod(noise_tex, a2 - e.yx, lod).r);
	g += (d1 * 1.5 + d2 * 1.0) * ch;
	vec3 n = normalize(vec3(-g.x * mix(0.35, 1.0, far), 1.0, -g.y * mix(0.35, 1.0, far)));
	vec3 col;
	bool below = !FRONT_FACING;
	if (below) {
		float deep = smoothstep(10.0, 55.0, sea_h - CAMERA_POSITION_WORLD.y);   // from far below the water blurs the swell into one soft window
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), deep * 0.92));
		vec3 nd = -normalize(vec3(n.x * 1.5, n.y, n.z * 1.5));           // towards the water; ripples matter more from this side
		float cs = clamp(dot(-V, nd), 0.0, 1.0);
		vec3 rf = refract(V, nd, 1.33);
		float open = smoothstep(0.648 - 0.2 * deep, 0.70 + 0.12 * deep, cs);   // Snell's window ends at 48.6 degrees
		float F = clamp(pow(1.0 - smoothstep(0.62, 0.95, cs), 3.0), 0.02, 1.0);
		vec3 rl = reflect(V, nd);
		vec3 mirror = tint * down * ext / (ext - kd * min(rl.y, 0.0)) * (0.5 + 0.5 * clamp(rl.y + 0.9, 0.0, 1.0));   // the water below, mirrored
		vec3 sky = dot(rf, rf) > 0.1 ? sky_col(normalize(vec3(rf.x, abs(rf.y) + 0.02, rf.z)), wtime, storm) : sky_hor;
		sky = min(sky, vec3(mix(8.0, 3.0, deep))) * vec3(2.2, 3.0, 3.2);  // the open sky is far brighter than what the water scatters
		col = mix(mirror, sky, open * (1.0 - F));
		float rim = exp(-(cs - 0.662) * (cs - 0.662) * 900.0) * (1.0 - deep);    // the whole horizon squeezed into the edge of the window
		col += sky_hor * vec3(2.2, 3.0, 3.2) * rim * 0.14;
		col += down * tint * (0.35 + 0.65 * max(n.x * sun_uw.x + n.z * sun_uw.z + 0.15, 0.0) * 6.0) * 0.8 * (1.0 - open);   // lit wave backs
	} else {
		if (dot(n, -V) < 0.02) { n = normalize(n - V * (0.02 - dot(n, -V))); }
		float cs = clamp(dot(n, -V), 0.0, 1.0);
		vec3 r = reflect(V, n); r.y = abs(r.y) + 0.01;
		float F = 0.02 + 0.98 * pow(1.0 - cs, 5.0);
		vec3 body = tint * down * (1.0 - 0.45 * storm) * (0.55 + 0.35 * clamp(wpos.y * 0.6 + 0.4, 0.0, 1.5));
		vec3 h = normalize(sun_dir - V);
		col = mix(body, sky_col(normalize(r), wtime, storm), F);
		col += sky_sun * pow(max(dot(n, h), 0.0), 420.0) * 5.0 * (1.0 - storm * 0.95);
		float crest = smoothstep(0.55, 1.3, wpos.y + length(g) * 0.7 - 0.25 + (1.0 - storm) * 1.2);
		float fo = textureLod(noise_tex, q * 0.31 + wtime * 0.01, lod).r * textureLod(noise_tex, q * 0.093 - wtime * 0.006, lod).r;
		col = mix(col, (sky_hor + sky_top * 0.3) * 0.9, crest * smoothstep(0.27, 0.46, fo) * storm * 0.8);
		col = mix(col, sky_col(normalize(vec3(V.x, 0.015, V.z)), wtime, storm), 1.0 - exp(-dist * (0.0016 + 0.006 * storm)));
	}
	ALBEDO = col;
}
