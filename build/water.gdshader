shader_type spatial;
// Water lying in a room or standing in a moon pool, seen from the air above it. The underside is render/planar/water_under.gdshader.
// This surface paints over the sea pass, so it does the whole job itself: what lies under the water comes from the screen, bent by
// the ripples (Snell), dimmed and tinted by the length of water the light crosses, with the lamp's light focused into caustics on it.
// What it reflects comes from the planar reflection when this is the surface the reflector picked; otherwise the engine adds the
// room's reflection probe (or the sky) and the lamp glints through SPECULAR, with the Fresnel of water (F0 = 0.02).
render_mode cull_back, depth_draw_never, diffuse_lambert, specular_schlick_ggx;
#include "res://art/shaders/underwater_common.gdshaderinc"
#include "res://render/planar/planar.gdshaderinc"
#include "res://render/planar/water_ripples.gdshaderinc"
uniform sampler2D depth_t : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_t : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 room_ext = vec3(0.40, 0.185, 0.19);     // water lying in a hull is dirty (same as the sea pass)
uniform float outside_dim = 0.7;                    // the sea pass's: the room's fill light is not on things outside the hull
uniform sampler2D caustic_tex : repeat_enable, filter_linear;    // the sea pass's sun caustics and their strength (build/room_water.gd)
uniform float caustic = 0.0;
instance uniform float rough_water = 0.0;           // 0 calm .. 1 flooding
instance uniform float sea_below = 0.0;             // 1: open sea under the surface (a moon pool), 0: water in a room
instance uniform vec4 room_lamp = vec4(0.0, -1000.0, 0.0, 0.0);    // the room's brightest lamp: position, energy
instance uniform vec4 room_light = vec4(1.0, 0.86, 0.68, 0.0);  // its colour (linear), how well the room is lit 0..1
varying vec3 wp;
varying float shore;

vec3 world_at(vec2 uv, float d, mat4 ip, mat4 iv) {
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return (iv * vec4(v.xyz / v.w, 1.0)).xyz;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = COLOR.r;                          // 1 along walls
}

void fragment() {
	float t = water_clock(TIME);
	vec3 n = water_normal(wp.xz, rough_water, t, 1.0 - 0.6 * shore);
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD);
	float ci = clamp(dot(-V, n), 0.0, 1.0);
	float F = 0.02 + 0.98 * pow(1.0 - ci, 5.0);

	// ---- under the surface: follow the bent ray to whatever the depth buffer has there; if that is above the water (the rim of the
	// pool), the bend would show the floor, so look straight through instead
	float d0 = texture(depth_t, SCREEN_UV).r;
	vec3 b0 = d0 > 0.0 ? world_at(SCREEN_UV, d0, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) : wp + V * 40.0;
	vec3 tr = refract(V, n, 0.7519);
	vec4 cl = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp + tr * min(distance(b0, wp), 6.0), 1.0));
	// near the edge of the screen the bend eases off, so that it never asks for a pixel outside the picture (no seam there)
	vec2 off = cl.xy / cl.w * 0.5 + 0.5 - SCREEN_UV;
	vec2 span = max(abs(off), vec2(1e-5));
	vec2 room_uv = mix(SCREEN_UV, 1.0 - SCREEN_UV, step(vec2(0.0), off));
	vec2 uv = SCREEN_UV + sign(off) * span * (1.0 - exp(-room_uv / (2.0 * span)));
	float d1 = texture(depth_t, uv).r;
	vec3 b1 = d1 > 0.0 ? world_at(uv, d1, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) : wp + tr * 40.0;
	if (b1.y > wp.y - 0.01) { uv = SCREEN_UV; b1 = b0; }
	vec3 seen = textureLod(screen_t, uv, 0.0).rgb;
	float len = min(distance(b1, wp), 60.0);
	float under = wp.y - b1.y;

	// the lamp's light, focused by the ripples into a moving web on whatever lies a little under the water
	vec3 tl = room_lamp.xyz - b1;
	float reach = room_lamp.w / (1.0 + dot(tl, tl) * 0.35);
	float web = caustic_web(b1.xz * 1.15 + vec2(b1.y * 0.37), t);
	seen *= 1.0 + (web - 1.0) * clamp(reach * 0.55, 0.0, 0.75) * smoothstep(0.03, 0.5, under) * exp(-max(under - 0.5, 0.0) * 0.3);

	// the rings draw themselves in light on it too; where the lamp's ray to this point crossed the surface decides which part of a ring
	vec2 thru = b1.xz + tl.xz * clamp(under / max(tl.y, 0.3), 0.0, 1.0);
	float ring_lit = clamp(0.25 + reach, 0.0, 1.0) * smoothstep(0.02, 0.35, under) * exp(-max(under - 0.8, 0.0) * 0.8);
	seen *= 1.0 + ring_light(thru) * ring_lit;

	vec3 e; vec3 S;
	if (sea_below > 0.5) {                    // open sea: daylight from above scattered by the water column (as the sea pass does)
		float dep = sea_h - b1.y;
		if (caustic > 0.001 && dep > 0.4 && dep < 42.0) {    // the sun's net on the sea floor, as the sea pass lays it (floor faces up)
			vec2 q = b1.xz + sun_uw.xz * (dep / max(sun_uw.y, 0.05));
			float soft = clamp(dep / 30.0, 0.0, 1.0);
			float c = sqrt(texture(caustic_tex, q * mix(0.21, 0.125, soft)).r * texture(caustic_tex, q.yx * mix(0.137, 0.083, soft) + 0.37).r) * 4.0;
			float amt = caustic * smoothstep(0.05, 0.75, sun_uw.y) * exp(-dep / 24.0) * (1.0 - smoothstep(16.0, 55.0, distance(CAMERA_POSITION_WORLD, b1)));
			seen *= max(1.0 + (min(c, 5.0) - 0.88) * amt, 0.3);
		}
		seen *= outside_dim;
		e = exp(-ext * len);
		vec3 L = down * exp(kd * min(wp.y - sea_h, 0.0));
		vec3 k = max(ext - kd * tr.y, ext * 0.45);
		S = tint * 0.78 * L * ext * (1.0 - exp(-k * len)) / k + deep_glow * (1.0 - e);
	} else {                                  // dirty water in a hull, lit by the room's own lamps
		e = exp(-room_ext * len);
		S = room_scatter(room_light) * (1.0 - e);
	}
	vec3 col = (seen * e + S) * (1.0 - F);

	// ---- what it reflects
	float spec = 0.354;                       // F0 = 0.16 * spec^2 = 0.02, the reflectance of water
	if (planar_live(1)) {
		vec3 r = reflect(V, n); r.y = max(r.y, 0.02);
		col += planar_look(wp, normalize(r)) * F;
		spec = 0.0;
	}

	// ---- scum along the walls, foam while water rushes in
	vec2 p = wp.xz;
	float foam_n = texture(ripple_tex, p * 1.7 + n.xz * 0.3 + t * 0.02 * (1.0 + 2.5 * rough_water)).r;
	float scum = smoothstep(0.66, 0.98, shore + (foam_n - 0.5) * 0.5) * 0.30;
	float foam = clamp(scum + rough_water * smoothstep(0.50, 0.68, foam_n + shore * 0.12) * 0.8, 0.0, 0.9);

	vec2 rim = (SCREEN_UV - 0.5) * vec2(1.25, 1.12);
	col *= 1.0 - 0.55 * dot(rim, rim);       // the sea pass's faceplate falloff, which this surface paints over
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = vec3(0.50, 0.52, 0.46) * foam;
	EMISSION = col * (1.0 - foam);
	METALLIC = 0.0;
	SPECULAR = spec * (1.0 - foam);
	ROUGHNESS = mix(0.03 + 0.08 * rough_water, 0.75, foam);
	ALPHA = 1.0;
}
