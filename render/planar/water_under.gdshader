shader_type spatial;
// The underside of water lying in a room or standing in a moon pool, seen from the water below. Opaque on purpose: it writes depth,
// so the sea pass hazes it like any wall (lamp beams and all), and its march stops before the waterline.
// Inside Snell's window (97 degrees across) the whole room above is squeezed in: from the planar window picture when this surface is
// the one picked, otherwise from the room's light and lamp. Outside it the surface is a mirror (total internal reflection): it shows
// the pool's skirt or the room's walls under the water, and the dark water. A thin bright line marks the edge of the window.
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled;
#include "res://art/shaders/underwater_common.gdshaderinc"
#include "res://render/planar/planar.gdshaderinc"
#include "res://render/planar/water_ripples.gdshaderinc"
uniform vec3 room_ext = vec3(0.40, 0.185, 0.19);
instance uniform float rough_water = 0.0;
instance uniform float sea_below = 0.0;             // 1: open sea under the surface (a moon pool), 0: water in a room
instance uniform vec4 room_lamp = vec4(0.0, -1000.0, 0.0, 0.0);    // the room's brightest lamp: position, energy
instance uniform vec4 room_light = vec4(1.0, 0.86, 0.68, 0.0);  // its colour (linear), how well the room is lit 0..1
instance uniform vec4 walls = vec4(1.0, 1.0, 0.36, 0.0);      // what is under the water: half sizes along the surface's x and z, depth (m)
varying vec3 wp;
varying float shore;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = COLOR.r;
}

// The room above, where there is no planar picture: its light, brighter overhead, and its lamp.
vec3 room_window(vec3 p, vec3 T) {
	vec3 rc = room_light.rgb * (0.025 + 0.42 * room_light.w);
	vec3 c = rc * (0.3 + 0.7 * smoothstep(-0.1, 1.0, T.y));
	vec3 dl = room_lamp.xyz - p; float dd = length(dl);
	float a = max(dot(T, dl / max(dd, 1e-3)), 0.0);
	c += room_light.rgb * room_lamp.w * (pow(a, 300.0) * 5.0 + pow(a, 18.0) * 0.12) / (1.0 + dd * dd * 0.1);
	return c;
}

// What the underside mirrors along R (going down): the skirt or the walls when R meets them, else the water itself.
vec3 under_mirror(vec3 p, vec3 R, vec3 o, vec3 ex, vec3 ez) {
	vec2 lp = vec2(dot(p - o, ex), dot(p - o, ez)); vec2 ld = vec2(dot(R, ex), dot(R, ez));
	vec2 ts = (walls.xy - sign(ld) * lp) / max(abs(ld), vec2(1e-4));
	float t_side = max(min(ts.x, ts.y), 0.0);
	float down_r = max(-R.y, 1e-3);
	float t_floor = walls.z / down_r;
	vec3 day = down * exp(kd * min(p.y - sea_h, 0.0));
	vec3 lit = room_light.rgb * room_light.w;
	if (sea_below > 0.5) {
		vec3 water = tint * day * ext / (ext + kd * down_r) * (0.5 + 0.5 * clamp(0.9 - down_r, 0.0, 1.0));
		if (t_side < t_floor) {                // the painted skirt of the pool, lit from the room above and the sea below
			vec3 wall = vec3(0.62, 0.58, 0.48) * (lit * 0.35 + day * 0.12 + 0.01);
			vec3 e = exp(-ext * t_side);
			return wall * e + water * (1.0 - e);
		}
		return water;
	}
	float th = min(t_side, t_floor);           // a room: its walls and floor are always there
	vec3 surf = vec3(0.24, 0.33, 0.32) * (lit * 0.5 + 0.012);   // painted panels, already greened by the water they stand in
	vec3 e = exp(-room_ext * th);
	return surf * e + room_scatter(room_light) * (1.0 - e);
}

void fragment() {
	float t = water_clock(TIME);
	vec3 n = water_normal(wp.xz, rough_water, t, 1.0 - 0.6 * shore);
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD);          // up, towards the surface
	vec3 nd = -n;                                             // the side the eye is on
	float ci = clamp(dot(-V, nd), 0.0, 1.0);
	float st2 = 1.7769 * (1.0 - ci * ci);                     // sin^2 of the angle in the air
	float ct = sqrt(max(1.0 - st2, 0.0));                     // its cos: 0 at the critical angle (48.6 degrees)
	vec3 T = normalize(1.333 * V + (1.333 * ci - ct) * nd);
	float F = st2 >= 1.0 ? 1.0 : 0.02 + 0.98 * pow(1.0 - ct, 5.0);
	F = mix(1.0, F, smoothstep(0.0, 0.07, ct));               // soften the edge of the window so that it does not crawl

	vec3 o = NODE_POSITION_WORLD;
	vec3 ex = normalize(MODEL_MATRIX[0].xyz); vec3 ez = normalize(MODEL_MATRIX[2].xyz);
	vec3 R = reflect(V, nd);
	vec3 mirror = under_mirror(wp, R, o, ex, ez);
	vec3 window = vec3(0.0);
	if (F < 0.999) {
		vec3 Tu = normalize(vec3(T.x, max(T.y, 0.015), T.z));
		window = planar_live(2) ? planar_look(wp, Tu) : room_window(wp, Tu);
	}
	vec3 col = window * (1.0 - F) + mirror * F;
	// the edge of the window: the whole horizon of the room squeezed into a ring, brighter than either side
	float edge = exp(-ct * ct * 700.0) * step(st2, 1.0) + exp(-(st2 - 1.0) * (st2 - 1.0) * 400.0) * step(1.0, st2);
	col += (room_light.rgb * (0.02 + 0.3 * room_light.w) + mirror * 0.6) * edge * 0.45;
	col *= 1.0 - 0.3 * smoothstep(0.82, 1.0, shore);         // the meniscus against the walls reads dark from below
	ALBEDO = col;
}
