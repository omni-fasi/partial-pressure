// Shared by every shader that must know where the water is: the sea pass, the sea surface, marine snow, bubbles.
// world/sea_env.gd fills these uniforms (SeaEnv.feed(material) keeps a foreign ShaderMaterial up to date).

// ---- water body around the camera
uniform vec3 ext = vec3(0.24, 0.085, 0.07);        // beam attenuation per metre
uniform vec3 kd = vec3(0.11, 0.045, 0.036);        // loss of daylight per metre of depth
uniform vec3 down = vec3(1.0);                     // daylight just under the surface
uniform vec3 tint = vec3(0.05, 0.42, 0.5);         // colour the water scatters back
uniform vec3 deep_glow = vec3(0.0);                // never quite black
uniform vec3 sun_uw = vec3(0.0, 1.0, 0.0);         // towards the sun, refracted
uniform float sea_h = 0.0;                         // height of the sea surface above the camera
uniform float wtime = 0.0;                         // our own clock, stops with the game
uniform float storm = 0.0;

// ---- hull interiors: up to 3 structures, one texel per cell: R = water fill 0..1, G = 1 inside a sealed room
uniform vec4 st_row[9];                            // world -> cell coordinates, 3 rows each
uniform vec4 st_dim[3];                            // cells in x y z, first texel
uniform int st_n = 0;
uniform sampler2D cell_tex : repeat_disable, filter_nearest;

vec2 cell_fetch(ivec3 c, vec4 dim) {
	int i = int(dim.w) + c.x + (c.y + c.z * int(dim.y)) * int(dim.x);
	return texelFetch(cell_tex, ivec2(i % 256, i / 256), 0).rg;
}
vec3 to_cells(int s, vec4 p) {
	return vec3(dot(st_row[s * 3], p), dot(st_row[s * 3 + 1], p), dot(st_row[s * 3 + 2], p));
}
// 1 in the air of a room, 0 in any water (or open sky)
float dry_at(vec3 p) {
	for (int s = 0; s < st_n; s++) {
		vec3 q = to_cells(s, vec4(p, 1.0));
		if (any(lessThan(q, vec3(0.0))) || any(greaterThanEqual(q, st_dim[s].xyz))) { continue; }
		ivec3 c = ivec3(floor(q));
		vec2 f = cell_fetch(c, st_dim[s]);
		if (f.g > 0.5) { return fract(q.y) > f.r ? 1.0 : 0.0; }
	}
	return 0.0;
}

// ---- lamps near the camera, for scattering in the water
uniform vec4 lamp_pos[14];                         // xyz, range
uniform vec4 lamp_dir[14];                         // xyz, cos of the outer angle (-2 = omni)
uniform vec4 lamp_col[14];                         // rgb * energy, spot: cos of the inner angle, omni: core size (m2)
uniform vec4 lamp_fx[14];                          // x: how much it lights the water, y: how much it lights flakes
uniform int lamp_n = 0;

// light arriving at p from lamp i, water absorption included
vec3 lamp_at(int i, vec3 p) {
	vec3 to = p - lamp_pos[i].xyz;
	float d2 = dot(to, to);
	float d = sqrt(d2);
	float q = clamp(1.0 - pow(d / lamp_pos[i].w, 4.0), 0.0, 1.0);
	bool spot = lamp_dir[i].w > -1.5;
	float a = q * q / (d2 + (spot ? 0.25 : lamp_col[i].w));      // a glow in the water has a soft core, a bulb a small one
	if (spot) { a *= smoothstep(lamp_dir[i].w, lamp_col[i].w, dot(to / max(d, 1e-4), lamp_dir[i].xyz)); }
	return lamp_col[i].rgb * a * exp(-ext * d);
}

// ---- waves. Same sum as SeaEnv.surface_height()
uniform vec4 waves[6];                             // kx, kz, omega, amplitude
float wave_h(vec2 p, float cut) {
	float h = 0.0;
	for (int i = 0; i < 6; i++) { h += waves[i].w * sin(dot(waves[i].xy, p) + waves[i].z * wtime) * (1.0 - smoothstep(0.7, 1.6, length(waves[i].xy) * cut)); }
	return h;
}
vec2 wave_grad(vec2 p) {
	vec2 g = vec2(0.0);
	for (int i = 0; i < 6; i++) { g += waves[i].xy * waves[i].w * cos(dot(waves[i].xy, p) + waves[i].z * wtime); }
	return g;
}

// ---- small helpers
float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ign(vec2 px) { return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715)))); }
