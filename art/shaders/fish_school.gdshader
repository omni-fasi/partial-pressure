// A whole school in one draw call. The processor only steers the centre; every fish finds its own way inside the shape.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
uniform float body_len = 0.2;
uniform float head_z = -0.1;
uniform vec3 extent = vec3(4.0, 1.8, 4.0);
uniform vec3 drift = vec3(0.0, 0.0, -1.0);         // where the front of the school is heading, m/s
uniform vec3 drift_old = vec3(0.0, 0.0, -1.0);     // where it was heading a moment ago
uniform vec4 scare = vec4(0.0);                    // position of what frightens them (school space), strength
uniform float clock = 0.0;                         // advances faster when they hurry
uniform float beat = 0.0;
uniform float fade = 1.0;
varying flat float seed;

void vertex() {
	part = mod(UV2.y, 8.0); opos = VERTEX; vec4 k = INSTANCE_CUSTOM; seed = k.w;
	vec3 home = vec3(k.x, k.y, k.z) * 2.0 - 1.0; home *= inversesqrt(max(dot(home, home), 0.0001)) * pow(fract(k.w * 7.31), 0.45);
	vec3 w = vec3(0.21, 0.17, 0.24) + 0.16 * vec3(k.y, k.z, k.x); vec3 ph = TAU * vec3(k.z, k.w, k.y) * 3.0;
	vec3 c = extent * (home * 0.8 + 0.3 * sin(clock * w + ph)); vec3 v = extent * 0.3 * w * cos(clock * w + ph);
	float lead = dot(home, normalize(drift + vec3(0.0001))) * 0.5 + 0.5;
	vec3 head = mix(drift_old, drift, clamp(lead * 1.4 + k.w * 0.3 - 0.2, 0.0, 1.0)) + v * vec3(1.0, 0.6, 1.0);
	vec3 away = c - scare.xyz; float d = length(away); float push = scare.w * smoothstep(6.0, 0.8, d);
	c += away / max(d, 0.2) * push * 2.6; head += away / max(d, 0.2) * push * 5.0; head.y *= 0.55;
	vec3 F = normalize(head + vec3(0.0, 0.0, 0.0001)); vec3 X = normalize(cross(F, vec3(0.0, 1.0, 0.0))); vec3 Y = cross(X, F);
	float s = (VERTEX.z - head_z) / body_len; float amp = body_len * 0.09 * (0.12 + pow(max(s, 0.0), 2.0)); float a = beat * (0.85 + 0.3 * k.x) + k.w * 60.0 - s * 5.0;
	vec3 p = VERTEX; p.x += amp * sin(a); float sl = -amp * 5.0 / body_len * cos(a);
	vec3 n = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z - sl * NORMAL.x));
	float size = 0.72 + 0.5 * k.y;
	VERTEX = c + (X * p.x + Y * p.y - F * p.z) * size; NORMAL = X * n.x + Y * n.y - F * n.z;
}
void fragment() {
	if (fade < 0.999 && ign(FRAGCOORD.xy + seed * 40.0) > fade) discard;
	vec3 n = NORMAL; vec3 a; float r; float sp; vec3 b;
	life_surface(part, opos, UV, COLOR, VERTEX, n, a, r, sp, b);
	NORMAL = n; ALBEDO = a * (0.85 + 0.3 * seed); ROUGHNESS = r; SPECULAR = sp; BACKLIGHT = b;
	EMISSION = glow_color * COLOR.a * glow_energy * (0.35 + 0.65 * smoothstep(0.2, 0.9, sin(TIME * 0.7 + seed * 40.0) * 0.5 + 0.5));
}
