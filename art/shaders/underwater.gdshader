shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// The sea. A full-screen quad drawn first in the transparent pass (render_priority -128), so opaque things are already there and
// glass, bubbles and particles still land on top untouched. For every pixel it walks the view ray through the cells of
// nearby hulls and only counts metres that are really water: rooms stay clear, windows look into murk, flooded rooms drown.
#include "underwater_common.gdshaderinc"
#include "sea_surface_sky.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D caustic_tex : repeat_enable, filter_linear;

uniform vec3 room_ext = vec3(0.40, 0.185, 0.19);    // water inside a hull is dirty
uniform vec3 room_water = vec3(0.01, 0.03, 0.033); // what it scatters back (follows the lamps in there)
uniform vec3 room_air = vec3(0.1);                 // light level of the room, for reflections on its water
uniform float caustic = 1.0;
uniform float shafts = 1.0;
uniform int shaft_steps = 8;
uniform int lamp_steps = 5;
uniform int ao_taps = 9;                           // contact shading, 0 = off
uniform float haze = 0.22;                         // how strongly water lights up in a lamp beam
uniform float lens_y = 0.0;                        // water surface next to the camera
uniform float outside_dim = 1.0;                   // removes the room's fill light from things beyond the window

void sea_seg(float a, float b, vec3 ro, vec3 rd, vec3 scat, inout vec3 T, inout vec3 S) {
	float l = b - a;
	vec3 k = max(ext - kd * rd.y, ext * 0.45);
	vec3 L = down * exp(kd * min(ro.y + rd.y * a - sea_h, 0.0));
	vec3 e = exp(-ext * l);
	S += T * (scat * L * ext * (1.0 - exp(-k * l)) / k + deep_glow * (1.0 - e));
	T *= e;
}
void room_seg(float a, float b, inout vec3 T, inout vec3 S) {
	vec3 e = exp(-room_ext * (b - a));
	S += T * room_water * (1.0 - e);
	T *= e;
}
void grow(float a, float b, inout vec2 wet) {
	if (wet.x < 0.0) { wet = vec2(a, b); }
	else if (a - wet.y < 0.02) { wet.y = b; }
}

// Part of the ray inside a spot cone, so that all samples land in the light and the edge stays clean.
vec2 cone_clip(vec3 co, vec3 rd, vec3 n, float c, vec2 r) {
	float dn = dot(rd, n); float cn = dot(co, n); float c2 = c * c;
	float A = dn * dn - c2; float B = dn * cn - c2 * dot(rd, co); float C = cn * cn - c2 * dot(co, co);
	if (abs(A) < 1e-5) { A = 1e-5; }
	float disc = B * B - A * C;
	if (disc < 0.0) { return A > 0.0 ? r : vec2(1.0, 0.0); }
	float q = sqrt(disc);
	float t0 = (-B - q) / A; float t1 = (-B + q) / A;
	if (A < 0.0) {
		vec2 o = vec2(max(r.x, t1), min(r.y, t0));
		return cn + dn * 0.5 * (o.x + o.y) > 0.0 ? o : vec2(1.0, 0.0);
	}
	return dn > 0.0 ? vec2(max(r.x, t1), r.y) : vec2(r.x, min(r.y, t0));
}

vec3 lamps(vec3 ro, vec3 rd, vec2 wet) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < lamp_n; i++) {
		if (lamp_fx[i].x < 0.002) { continue; }
		vec3 co = ro - lamp_pos[i].xyz;
		float m = -dot(co, rd);                           // closest approach
		float h2 = max(dot(co, co) - m * m, 0.0);
		float R = lamp_pos[i].w;
		if (h2 > R * R) { continue; }
		float hw = sqrt(R * R - h2);
		vec2 r = vec2(max(wet.x, m - hw), min(wet.y, m + hw));
		if (r.x >= r.y) { continue; }
		if (lamp_dir[i].w > -1.5) {
			r = cone_clip(co, rd, lamp_dir[i].xyz, lamp_dir[i].w, r);
			if (r.x >= r.y) { continue; }
		}
		float h = sqrt(h2 + (lamp_dir[i].w > -1.5 ? 0.06 : lamp_col[i].w * 0.25));   // equi-angular samples follow the 1/d2 peak
		float a0 = atan((r.x - m) / h); float a1 = atan((r.y - m) / h);
		vec3 acc = vec3(0.0);
		for (int k = 0; k < lamp_steps; k++) {
			float u = h * tan(mix(a0, a1, (float(k) + 0.5) / float(lamp_steps)));
			float t = m + u;
			vec3 p = ro + rd * t;
			// sea water scatters mostly forward: little comes back to a lamp beside the eye, a lot reaches an eye looking into a light
			float g = dot(rd, normalize(lamp_pos[i].xyz - p)); float w = 0.5 + 0.5 * g;
			float ph = 0.12 + 0.43 * w * w + 1.6 * g * g * g * step(0.0, g);
			acc += lamp_at(i, p) * exp(-ext * vec3(0.5, 0.7, 0.7) * max(t - wet.x, 0.0)) * ph * (h * h + u * u) / h;
		}
		sum += acc * lamp_fx[i].x * (a1 - a0) / float(lamp_steps);
	}
	return sum * (ext.g + 0.03) * haze * 10.0 * vec3(0.80, 0.96, 1.0);
}

// Shafts: bright and dark columns that hang from the surface along the sun. The pattern is read from the mip level that matches the
// distance between two samples, so a handful of steps is enough and no dither is needed.
float shaft_march(vec3 ro, vec3 rd, vec2 wet) {
	float len = min(wet.y - wet.x, 32.0);
	vec2 lean = sun_uw.xz / sun_uw.y;
	vec2 dq = rd.xz - lean * rd.y;                          // how fast the ray crosses the columns, seen along the sun
	float n = float(shaft_steps); float sum = 0.0;
	for (int i = 0; i < shaft_steps; i++) {
		float u = (float(i) + 0.5) / n;
		float t = u * u * len; float w = 2.0 * u * len / n;   // finer near the eye
		vec3 p = ro + rd * (wet.x + t);
		vec2 q = p.xz + lean * (sea_h - p.y);
		float lod = max(log2(max(length(dq) * w * 256.0 * 0.04, 1.0)) - 1.7, 0.0);   // a little sharper than honest: shafts should read
		float a = textureLod(noise_tex, q * 0.040 + wtime * vec2(0.0045, 0.002), lod).r;
		float b = textureLod(noise_tex, q.yx * 0.027 - wtime * vec2(0.0025, 0.004), lod).r;
		sum += (smoothstep(0.40, 0.72, a * 0.5 + b * 0.5) * 3.4 - 1.1) * exp((p.y - sea_h) * kd.g * 0.6 - ext.g * t) * w;
	}
	return sum;
}

vec2 ripple(vec2 p) {
	vec2 a = p * 0.31 + wtime * vec2(0.021, 0.013); vec2 b = p.yx * 0.47 - wtime * vec2(0.017, 0.023);
	return vec2(textureLod(noise_tex, a, 0.0).r - textureLod(noise_tex, a + vec2(0.0, 0.31), 0.0).r, textureLod(noise_tex, b, 0.0).r - textureLod(noise_tex, b + vec2(0.23, 0.0), 0.0).r);
}

vec3 world_at(vec2 uv, float d, mat4 inv_p, mat4 inv_v) {
	vec4 v = inv_p * vec4(uv * 2.0 - 1.0, d, 1.0);
	return (inv_v * vec4(v.xyz / v.w, 1.0)).xyz;
}

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float d = texture(depth_tex, uv).x;
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 np = world_at(uv, 1.0, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	float tn = distance(np, ro);
	vec3 rd = (np - ro) / tn;
	vec3 wp = world_at(uv, max(d, 1e-6), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	float D = d > 0.0 ? distance(wp, ro) : 2000.0;
	bool in_sea = np.y < sea_h;

	vec3 T = vec3(1.0); vec3 S = vec3(0.0);
	vec2 wet = vec2(-1.0);
	float sun_f = pow(max(dot(rd, sun_uw), 0.0), 7.0);
	vec3 scat = tint * (0.78 + 1.2 * sun_f);
	float t_sea = tn;                 // where the current stretch of open sea began
	float surf_t = -1.0;              // first water surface inside a hull (or moon pool) on this ray
	bool surf_down = true;            // seen from the air above it
	bool end_room = false;            // the thing we look at stands in a room
	bool start_room = false;
	bool end_wet = false;             // ... and under water there

	for (int s = 0; s < st_n; s++) {
		vec3 o = to_cells(s, vec4(ro, 1.0)); vec3 v = to_cells(s, vec4(rd, 0.0));
		v = mix(v, vec3(1e-6), lessThan(abs(v), vec3(1e-6)));
		vec3 inv = 1.0 / v;
		vec3 t0 = -o * inv; vec3 t1 = (st_dim[s].xyz - o) * inv;
		vec3 lo = min(t0, t1); vec3 hi = max(t0, t1);
		float ta = max(max(lo.x, lo.y), max(lo.z, tn)); float tb = min(min(hi.x, hi.y), min(hi.z, D));
		if (ta >= tb) { continue; }
		ivec3 dim = ivec3(st_dim[s].xyz);
		ivec3 c = clamp(ivec3(floor(o + v * (ta + 1e-4))), ivec3(0), dim - 1);
		vec3 sg = sign(v);
		vec3 tm = (vec3(c) + max(sg, vec3(0.0)) - o) * inv;
		vec3 dt = abs(inv);
		float t = ta;
		float was = -1.0;             // fill of the previous cell on this ray, 2 = open sea
		int ax = -1;
		for (int i = 0; i < 80; i++) {
			vec2 f = cell_fetch(c, st_dim[s]);
			float te = min(min(tm.x, min(tm.y, tm.z)), tb);
			if (f.g > 0.5) {
				if (t <= tn + 1e-3) { start_room = true; }
				if (t > t_sea + 1e-3 && in_sea) { sea_seg(t_sea, t, ro, rd, scat, T, S); grow(t_sea, t, wet); }
				if (ax == 1 && was > 1.5 && v.y > 0.0 && f.r < 0.05 && surf_t < 0.0) { surf_t = t; surf_down = false; }
				t_sea = te;
				if (f.r > 0.002) {
					float ya = o.y + v.y * t - float(c.y); float yb = o.y + v.y * te - float(c.y);
					float a = t; float b = te;
					if (f.r < 0.999) {
						bool wa = ya < f.r; bool wb = yb < f.r;
						if (!wa && !wb) { b = a; }
						else if (wa != wb) {
							float tx = t + (f.r - ya) / v.y;
							if (wa) { b = tx; } else { a = tx; }
							if (surf_t < 0.0) { surf_t = tx; surf_down = !wa; }
						}
					}
					if (b > a) { room_seg(a, b, T, S); grow(a, b, wet); }
					end_wet = b > a && b >= D - 1e-3;
				}
				else { end_wet = false; }
				was = f.r;
				end_room = te >= D - 1e-3;
			} else {
				if (ax == 1 && was >= 0.0 && was < 0.05 && v.y < 0.0 && surf_t < 0.0 && in_sea) { surf_t = t; surf_down = true; }
				was = 2.0; end_room = false;
			}
			t = te;
			if (te >= tb) { break; }
			if (tm.x <= tm.y && tm.x <= tm.z) { ax = 0; c.x += int(sg.x); tm.x += dt.x; }
			else if (tm.y <= tm.z) { ax = 1; c.y += int(sg.y); tm.y += dt.y; }
			else { ax = 2; c.z += int(sg.z); tm.z += dt.z; }
			if (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, dim))) { break; }
		}
	}
	if (in_sea && D > t_sea) { sea_seg(t_sea, min(D, t_sea + 600.0), ro, rd, scat, T, S); grow(t_sea, D, wet); }

	// ---- what the water covers
	vec2 suv = uv; vec2 rip = vec2(0.0);
	if (surf_t > 0.0) {
		rip = ripple((ro + rd * surf_t).xz);
		vec2 q = uv + rip * 0.05 / (0.6 + surf_t);
		if (texture(depth_tex, q).x < d * 1.5 + 0.001) { suv = q; }
	}
	vec3 col = d > 0.0 || surf_t > 0.0 ? texture(screen_tex, suv).rgb : (in_sea ? vec3(0.0) : sky_col(rd, wtime, storm));
	if (!end_room && start_room) { col *= outside_dim; }

	float dep = sea_h - wp.y;
	bool net = caustic > 0.001 && dep > 0.4 && dep < 42.0 && !end_room && D < 60.0;
	bool near_ao = ao_taps > 0 && D < 26.0;
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (d > 0.0 && (net || near_ao)) {                         // normal from depth, taking the flatter neighbour so edges stay clean
		vec2 px = 1.0 / VIEWPORT_SIZE;
		float dl = texture(depth_tex, uv - vec2(px.x, 0.0)).x; float dr = texture(depth_tex, uv + vec2(px.x, 0.0)).x;
		float du = texture(depth_tex, uv - vec2(0.0, px.y)).x; float dd = texture(depth_tex, uv + vec2(0.0, px.y)).x;
		vec3 hx = abs(dl - d) < abs(dr - d) ? wp - world_at(uv - vec2(px.x, 0.0), dl, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) : world_at(uv + vec2(px.x, 0.0), dr, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) - wp;
		vec3 hy = abs(du - d) < abs(dd - d) ? wp - world_at(uv - vec2(0.0, px.y), du, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) : world_at(uv + vec2(0.0, px.y), dd, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) - wp;
		n = normalize(cross(hy, hx));
		if (dot(n, rd) > 0.0) { n = -n; }
	}
	if (near_ao && d > 0.0) {                                  // corners and things standing on floors; cheaper than the engine's SSAO, which needs a normal prepass
		float size = min(0.62 * PROJECTION_MATRIX[1][1] * 0.5 / D, 0.16);
		vec2 asp = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * size;
		float ph = ign(FRAGCOORD.xy) * TAU; float sum = 0.0;
		for (int i = 0; i < ao_taps; i++) {
			float r = (float(i) + 0.6) / float(ao_taps); float an = ph + float(i) * 2.399963;
			vec2 q = uv + vec2(cos(an), sin(an)) * asp * r;
			float dq = texture(depth_tex, q).x;
			vec3 v = world_at(q, max(dq, 1e-6), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) - wp;
			float vv = dot(v, v);
			sum += max(dot(v, n) - 0.012 * D * 0.35 - 0.008, 0.0) / (sqrt(vv) + 0.04) * max(1.0 - vv / 0.55, 0.0);
		}
		float ao = clamp(1.0 - 1.25 * sum / float(ao_taps), 0.25, 1.0);
		col *= mix(ao, 1.0, max(smoothstep(0.5, 1.6, max(col.r, col.g)), smoothstep(16.0, 26.0, D)));   // lamps and glowing dials keep their light
	}
	if (net && d > 0.0) {
		float face = smoothstep(0.05, 0.75, dot(n, sun_uw));
		vec2 q = wp.xz + sun_uw.xz * (dep / sun_uw.y);
		float soft = clamp(dep / 30.0, 0.0, 1.0);              // the net gets wider and weaker with depth
		float k1 = texture(caustic_tex, q * mix(0.21, 0.125, soft)).r;
		float k2 = texture(caustic_tex, q.yx * mix(0.137, 0.083, soft) + 0.37).r;
		float c = sqrt(k1 * k2) * 4.0;                         // two nets at odds hide the tiling; the average stays near 1
		float amt = caustic * face * exp(-dep / 24.0) * (1.0 - smoothstep(16.0, 55.0, D));
		col *= max(1.0 + (min(c, 5.0) - 0.88) * amt, 0.3);
	}

	if (end_room && end_wet) {                                 // lamp light dancing on the walls of a flooded room
		vec2 q = wp.xz * 0.24 + wp.y * vec2(0.17, 0.13);
		float c = sqrt(texture(caustic_tex, q).r * texture(caustic_tex, q.yx * 0.71 + 0.4).r) * 4.0;
		col *= 0.72 + 0.42 * min(c, 4.0);
	}
	if (wet.x >= 0.0 && in_sea && shafts > 0.001) {             // shafts brighten and darken the scattered light, so the hue stays
		S *= max(1.0 + shaft_march(ro, rd, wet) * shafts * ext.g * (1.5 + 2.2 * sun_f), 0.5);
	}
	// a bright source keeps sending its forward-scattered light: it loses what the water absorbs, not all it scatters
	float hot = smoothstep(0.35, 3.0, max(col.r, max(col.g, col.b)));
	col = col * pow(T, vec3(1.0 - 0.42 * hot)) + S;
	if (wet.x >= 0.0) {
		vec3 beam = lamps(ro, rd, wet);
		col += start_room && wet.x <= tn + 0.01 ? beam * vec3(0.30, 0.62, 0.50) : beam;
	}

	// ---- water surfaces in rooms and moon pools: ripples, Fresnel, lamp glints
	if (surf_t > 0.0) {
		vec3 p = ro + rd * surf_t;
		vec3 n = normalize(vec3(rip.x, surf_down ? 2.4 : -2.4, rip.y));
		float cs = clamp(dot(-rd, n), 0.0, 1.0);
		vec3 r = reflect(rd, n);
		float F = 0.02 + 0.98 * pow(1.0 - cs, 5.0);
		vec3 refl = room_air * (0.35 + 0.65 * clamp(r.y, 0.0, 1.0));
		if (!surf_down) {                                       // from below: mirror past the critical angle
			F = max(F, 1.0 - smoothstep(0.62, 0.72, cs));
			refl = in_sea && !start_room ? tint * down * exp(kd * min(p.y - sea_h, 0.0)) * 0.8 + room_water : room_water * 1.5;
			refl *= 1.0 - exp(-ext * 6.0);
		}
		for (int i = 0; i < lamp_n; i++) {
			if (lamp_fx[i].y > 0.5) { continue; }               // only lamps in this room, not the ones out in the sea
			vec3 to = lamp_pos[i].xyz - p; float dl2 = dot(to, to);
			if (surf_down) { refl += lamp_col[i].rgb * pow(max(dot(r, to) / sqrt(dl2), 0.0), 260.0) * 2.2 / (1.0 + dl2 * 0.12); }
		}
		float edge = surf_down ? 1.0 : 0.8;
		col = mix(col, refl, F * edge) + (surf_down ? room_air * 0.02 : vec3(0.0));
	}
	// ---- the line where the surface touches the lens
	float line = abs(np.y - lens_y) / (tn * 0.016);
	col *= 1.0 - 0.6 * exp(-line * line);
	vec2 rim = (uv - 0.5) * vec2(1.25, 1.12);
	ALBEDO = col * (1.0 - 0.55 * dot(rim, rim));            // a faint faceplate falloff
}
