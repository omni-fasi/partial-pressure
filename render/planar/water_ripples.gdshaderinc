// Small waves on still water in rooms and moon pools, rings where something breaks the surface, and the web of light that rippled
// water throws. Shared by the top and the underside of a surface (and the light it throws), so that they all agree.
// build/room_water.gd fills `rings` and `ring_now` (RoomWater.splash).
uniform sampler2D ripple_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 rings[8];                     // world x, world z, start (on the ring_now clock), strength; strength 0 = free
uniform float ring_now = 0.0;              // s, stops with the game

// Slope of the rings at p (m per m). They spread at about half a metre a second and stretch as they go.
vec2 ring_grad(vec2 p) {
	vec2 g = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec4 r = rings[i];
		float age = ring_now - r.z;
		if (r.w <= 0.0 || age < 0.0 || age > 3.5) { continue; }
		vec2 d = p - r.xy; float dist = length(d);
		float front = 0.04 + 0.55 * age;
		float w = 0.07 + 0.15 * age;
		float x = (dist - front) / w;
		if (abs(x) > 3.0) { continue; }
		float k = 34.0 / (1.0 + 0.9 * age);
		float amp = r.w * 0.013 * exp(-1.15 * age) / sqrt(1.0 + 5.0 * front);
		float ph = k * (dist - front);
		float dh = amp * exp(-x * x) * (k * cos(ph) - 2.0 * x / w * sin(ph));
		g += dh * d / max(dist, 1e-3);
	}
	return g;
}

// How much the crests of the rings gather light (over 0) and the troughs spread it (under 0) just below p.
float ring_light(vec2 p) {
	float o = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 r = rings[i];
		float age = ring_now - r.z;
		if (r.w <= 0.0 || age < 0.0 || age > 3.5) { continue; }
		float dist = distance(p, r.xy);
		float front = 0.04 + 0.55 * age;
		float x = (dist - front) / (0.07 + 0.15 * age);
		if (abs(x) > 3.0) { continue; }
		o += min(r.w, 1.6) * exp(-0.9 * age) * exp(-x * x) * sin(34.0 / (1.0 + 0.9 * age) * (dist - front) + 1.57);
	}
	return clamp(o, -0.7, 1.6);
}

// Slope of the small waves: three drifting layers of noise. agit 0 still .. 1 water rushing in.
vec2 ripple_grad(vec2 p, float agit, float t) {
	float sp = 1.0 + 2.5 * agit;
	vec2 a = p * 0.33 + t * vec2(0.021, 0.013) * sp;
	vec2 b = p.yx * 0.57 - t * vec2(0.017, 0.026) * sp;
	vec2 c = p * 1.9 + t * vec2(-0.045, 0.031) * sp;
	const float e = 0.012;
	float a0 = texture(ripple_tex, a).r; float b0 = texture(ripple_tex, b).r; float c0 = texture(ripple_tex, c).r;
	vec2 ga = vec2(texture(ripple_tex, a + vec2(e, 0.0)).r - a0, texture(ripple_tex, a + vec2(0.0, e)).r - a0) * (0.33 / e);
	vec2 gb = vec2(texture(ripple_tex, b + vec2(0.0, e)).r - b0, texture(ripple_tex, b + vec2(e, 0.0)).r - b0) * (0.57 / e);
	vec2 gc = vec2(texture(ripple_tex, c + vec2(e, 0.0)).r - c0, texture(ripple_tex, c + vec2(0.0, e)).r - c0) * (1.9 / e);
	return (ga * 0.016 + gb * 0.011 + gc * 0.0016) * (1.0 + 7.0 * agit);
}

// Normal of the surface, pointing up.
vec3 water_normal(vec2 p, float agit, float t, float calm) {
	vec2 g = ripple_grad(p, agit, t) + ring_grad(p) * calm;
	return normalize(vec3(-g.x, 1.0, -g.y));
}

// Bright web of light that the ripples focus onto what lies below (or throw onto a ceiling above). Averages about 1.
float caustic_web(vec2 p, float t) {
	vec2 q = mod(p * 1.7, 6.2831853) - 250.0;
	vec2 i = q; float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float tt = t * 0.55 * (1.0 - 3.5 / float(n + 1));
		i = q + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + tt) / 0.005), q.y / (cos(i.y + tt) / 0.005)));
	}
	c = 1.17 - pow(c / 4.0, 1.4);
	return min(pow(abs(c), 8.0) * 7.8, 8.0);              // 7.8: averages 1 over a tile and over time (measured), so light is kept
}

// What dirty water lying in a room scatters back: the room's lamps (rgb, how well lit) or a dim floor of light.
vec3 room_scatter(vec4 lc) {
	return vec3(0.022, 0.085, 0.066) * max(lc.w, 0.25) * vec3(lc.r, 1.0, 1.0) + vec3(0.001, 0.0025, 0.003);
}

// Our clock: the sea's own (stops with the game) when the sea feeds us, otherwise the engine's.
float water_clock(float engine_time) { return wtime > 0.0 ? wtime : engine_time; }
