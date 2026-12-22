shader_type spatial;
// Light that a pool throws, painted onto whatever the depth buffer holds inside this box (a unit cube, scaled):
//   up (pool.w = 0): the shimmer on the ceiling and walls of the room above a moon pool: daylight welling up from the sea and the
//   lamp's light bounced off the water, both broken into a moving web by the ripples.
//   down (pool.w = 1): the room's lamp shining down through the opening onto the sea floor or the room below, in the pool's shape,
//   focused into caustics that sharpen with depth.
// Added on top of the picture (after the sea pass, before the water surfaces), so the hue of the receiver comes from the screen.
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://art/shaders/underwater_common.gdshaderinc"
#include "res://render/planar/water_ripples.gdshaderinc"
uniform sampler2D depth_t : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_t : hint_screen_texture, repeat_disable, filter_linear_mipmap;
instance uniform vec4 room_lamp = vec4(0.0, -1000.0, 0.0, 0.0);    // the room's brightest lamp: position, energy
instance uniform vec4 room_light = vec4(1.0, 0.86, 0.68, 0.0);  // its colour (linear), how well the room is lit 0..1
instance uniform vec4 pool = vec4(0.0);                        // middle of the opening on its plane; w: 0 up, 1 down
instance uniform vec4 opening = vec4(0.95, 0.95, 1.0, 0.0);    // half sizes along the box's x and z, strength

vec3 world_at(vec2 uv, float d, mat4 ip, mat4 iv) {
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return (iv * vec4(v.xyz / v.w, 1.0)).xyz;
}
float rect(vec2 q, vec2 h, float soft) {
	vec2 a = smoothstep(h + soft, h - soft, abs(q));
	return a.x * a.y;
}

void fragment() {
	float d = texture(depth_t, SCREEN_UV).r;
	if (d <= 0.0) { discard; }
	vec3 x = world_at(SCREEN_UV, d, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 bx = MODEL_MATRIX[0].xyz; vec3 by = MODEL_MATRIX[1].xyz; vec3 bz = MODEL_MATRIX[2].xyz;
	vec3 rel = x - NODE_POSITION_WORLD;
	vec3 lb = vec3(dot(rel, bx) / dot(bx, bx), dot(rel, by) / dot(by, by), dot(rel, bz) / dot(bz, bz));
	if (any(greaterThan(abs(lb), vec3(0.5)))) { discard; }
	vec3 nr = normalize(cross(dFdy(x), dFdx(x)));
	if (dot(nr, CAMERA_POSITION_WORLD - x) < 0.0) { nr = -nr; }
	vec3 ex = normalize(bx); vec3 ez = normalize(bz);
	vec3 c = pool.xyz;
	float t = water_clock(TIME);
	vec3 light;
	if (pool.w > 0.5) {
		vec3 dl = room_lamp.xyz - x;
		if (dl.y < 0.05 || room_lamp.w <= 0.0) { discard; }
		float s = (c.y - x.y) / dl.y;                       // where the line to the lamp crosses the water
		vec3 y = x + dl * s;
		float through = rect(vec2(dot(y - c, ex), dot(y - c, ez)), opening.xy, 0.08);
		if (through <= 0.0) { discard; }
		float dist = length(dl); float under = max(c.y - x.y, 0.0);
		float cosr = max(dot(nr, dl / dist), 0.0);
		float web = mix(1.0, caustic_web(y.xz * 1.15, t), smoothstep(0.1, 1.4, under));
		vec3 water = sea_h > c.y ? exp(-ext * dist * s) : vec3(1.0);
		light = room_light.rgb * room_lamp.w * cosr / (dist * dist) * through * web * water * 0.85;
		light *= exp(-ext * distance(CAMERA_POSITION_WORLD, x) * step(CAMERA_POSITION_WORLD.y, c.y));   // seen through water
	} else {
		float h = max(x.y - c.y, 0.0);
		vec2 q = vec2(dot(x - c, ex), dot(x - c, ez));
		float face = 0.25 + 0.75 * max(-nr.y, 0.0);         // a ceiling faces the water, the walls only partly
		// daylight welling up through the opening: about as bright as the water looks from above, spread over what the opening sees
		float spread = 1.0 + h * 0.55;
		float from = rect(q / spread, opening.xy, 0.25 * spread);
		vec3 day = tint * down * exp(kd * min(c.y - sea_h, 0.0)) * 2.0;
		light = day * face * from * caustic_web(q / spread * 0.9, t * 0.8) / (1.0 + h * h * 0.18);
		// the lamp bounced off the water: light from its mirror image under the surface, about 3.5 per cent of it, through the opening
		if (room_lamp.w > 0.0 && room_lamp.y > c.y + 0.05) {
			vec3 dm = vec3(room_lamp.x, 2.0 * c.y - room_lamp.y, room_lamp.z) - x;
			vec3 y = x + dm * ((c.y - x.y) / dm.y);
			float hit = rect(vec2(dot(y - c, ex), dot(y - c, ez)), opening.xy, 0.1);
			float dd = max(dot(dm, dm), 0.25);
			light += room_light.rgb * room_lamp.w * 0.035 * max(dot(nr, dm), 0.0) * inversesqrt(dd) / dd * hit * caustic_web(y.xz * 1.15, t);
		}
		light *= opening.z;
	}
	vec3 base = textureLod(screen_t, SCREEN_UV, 0.0).rgb;
	float lum = max(max(base.r, base.g), base.b);
	vec3 albedo = mix(vec3(0.45), base / max(lum, 1e-4) * 0.5, 0.65);   // the hue of what the light lands on
	ALBEDO = albedo * light;
}
