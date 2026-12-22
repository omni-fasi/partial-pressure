// A swarm that stays in one place: blind shrimp hanging in a cave, pale cavefish in a gallery. One draw call; the node only moves
// the centre and says where the water was stirred. Shrimp (hover 1) hang and paddle, and flick backwards, head still turned to
// whatever stirred them; fish (hover 0) cruise round and bolt away. Light means nothing to either: they have no eyes.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
uniform float body_len = 0.09;
uniform float head_z = -0.046;
uniform vec3 extent = vec3(1.5, 0.6, 1.5);
uniform vec4 scare = vec4(0.0);                    // where the water was stirred (swarm space), strength
uniform float clock = 0.0;
uniform float beat = 0.0;
uniform float fade = 1.0;
uniform float hover = 1.0;
uniform float sheen = 0.5;                         // glassy bodies take the lamp as a bright edge
varying flat float seed;

void vertex() {
	part = mod(UV2.y, 8.0); opos = VERTEX; vec4 k = INSTANCE_CUSTOM; seed = k.w;
	vec3 home = vec3(k.x, k.y, k.z) * 2.0 - 1.0; home *= inversesqrt(max(dot(home, home), 0.0001)) * pow(fract(k.w * 7.31), 0.5);
	vec3 w = (vec3(0.11, 0.07, 0.13) + 0.09 * vec3(k.y, k.z, k.x)) * mix(1.7, 1.0, hover); vec3 ph = TAU * vec3(k.z, k.w, k.y) * 3.0;
	vec3 c = extent * (home * 0.8 + mix(0.36, 0.2, hover) * sin(clock * w + ph));
	vec3 v = extent * mix(0.36, 0.2, hover) * w * cos(clock * w + ph);
	float yaw = TAU * k.x + clock * 0.07 * (k.y - 0.5) + 0.7 * sin(clock * 0.05 + k.w * 20.0);
	vec3 head = vec3(-sin(yaw), 0.0, -cos(yaw)) * 0.05 * hover + v * mix(1.0, 0.4, hover);
	vec3 away = c - scare.xyz; float d = length(away); float push = scare.w * smoothstep(3.4, 0.4, d + k.y * 0.8);
	vec3 dir = away / max(d, 0.2);
	c += dir * push * mix(1.8, 1.1, hover);
	head = mix(head, -dir * 0.3, push * hover);    // a shrimp goes tail first
	head = mix(head, dir, push * (1.0 - hover));   // a fish bolts
	head.y *= 0.35;
	vec3 F = normalize(head + vec3(0.0, 0.0, 0.0001)); vec3 X = normalize(cross(F, vec3(0.0, 1.0, 0.0))); vec3 Y = cross(X, F);
	float s = (VERTEX.z - head_z) / body_len; vec3 p = VERTEX; vec3 n = NORMAL;
	float a = beat * (0.85 + 0.3 * k.x) + k.w * 60.0 - s * 5.0;
	float amp = body_len * 0.085 * (0.12 + pow(max(s, 0.0), 2.0)) * (1.0 - hover);
	p.x += amp * sin(a); float sl = -amp * 5.0 / body_len * cos(a); n = normalize(vec3(n.x, n.y, n.z - sl * n.x));
	float curl = hover * (push * 1.4 + 0.07 * sin(clock * 3.0 + k.w * 40.0)) * smoothstep(0.40, 0.9, s);
	if (abs(curl) > 0.0001) {                      // the tail curls under: the shrimp's escape stroke
		float pz = head_z + body_len * 0.45; float cz = cos(curl); float sz = sin(curl); vec3 q = p - vec3(0.0, 0.0, pz);
		p = vec3(q.x, q.y * cz - q.z * sz, q.y * sz + q.z * cz + pz); n = vec3(n.x, n.y * cz - n.z * sz, n.y * sz + n.z * cz);
	}
	if (part > 0.5 && part < 1.5) p.y += UV2.x * body_len * 0.05 * sin(beat * 2.3 + s * 9.0 + k.w * 30.0) * hover;
	float size = 0.75 + 0.5 * k.y;
	VERTEX = c + (X * p.x + Y * p.y - F * p.z) * size; NORMAL = X * n.x + Y * n.y - F * n.z;
}
void fragment() {
	if (fade < 0.999 && ign(FRAGCOORD.xy + seed * 40.0) > fade) discard;
	vec3 n = NORMAL; vec3 a; float r; float sp; vec3 b;
	life_surface(part, opos, UV, COLOR, VERTEX, n, a, r, sp, b);
	NORMAL = n; ALBEDO = a * (0.55 + 0.20 * seed); ROUGHNESS = mix(r, 0.16, sheen); SPECULAR = mix(sp, 0.75, sheen); BACKLIGHT = b + a * 0.55 * sheen;
	EMISSION = glow_color * COLOR.a * glow_energy;
}
