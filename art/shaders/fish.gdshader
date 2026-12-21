// A swimming body: a wave runs from head to tail, the spine bends into turns, the jaw opens, wings flap.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
uniform float body_len = 1.0;
uniform float head_z = -0.5;
uniform float waves = 0.8;           // wavelengths along the body
uniform float stiffness = 2.0;       // higher = only the tail moves
uniform float head_sway = 0.08;
uniform float vertical = 0.0;        // 1 = whales, tail beats up and down
uniform vec3 jaw_pivot = vec3(0.0);
uniform float fin_flex = 0.12;
uniform float wing_span = 0.0;       // rays: half span that flaps
uniform float wing_root = 0.0;
instance uniform vec4 motion = vec4(0.0);          // phase, amplitude (m), bend, jaw angle
instance uniform vec4 show = vec4(1.0, 1.0, 0.0, 0.0);  // fade, glow, wing amplitude (m)

float wave(float s) {
	float d = s - 0.3;
	return motion.y * (head_sway + (1.0 - head_sway) * pow(max(s, 0.0), stiffness)) * sin(motion.x - s * waves * TAU) + motion.z * d * d * body_len;
}
void vertex() {
	part = mod(UV2.y, 8.0); opos = VERTEX;
	if (UV2.y > 7.5) {
		vec3 q = VERTEX - jaw_pivot; float c = cos(motion.w); float s = sin(motion.w);
		VERTEX = jaw_pivot + vec3(q.x, q.y * c + q.z * s, -q.y * s + q.z * c);
		NORMAL = vec3(NORMAL.x, NORMAL.y * c + NORMAL.z * s, -NORMAL.y * s + NORMAL.z * c);
	}
	if (wing_span > 0.0) {
		float w = max(abs(VERTEX.x) - wing_root, 0.0) / wing_span; float a = motion.x - w * 2.0 - (VERTEX.z - head_z) / body_len * 1.2;
		VERTEX.y += show.z * pow(w, 1.5) * sin(a);
		float sl = show.z / wing_span * (1.5 * sqrt(w) * sin(a) - 2.0 * pow(w, 1.5) * cos(a)) * sign(VERTEX.x);
		NORMAL = normalize(vec3(NORMAL.x - sl * NORMAL.y, NORMAL.y, NORMAL.z));
	}
	vec3 D = mix(vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vertical);
	float s = clamp((VERTEX.z - head_z) / body_len, -0.2, 1.5);
	float o = wave(s); float an = atan((wave(s + 0.02) - o) / (0.02 * body_len)); float ca = cos(an); float sa = sin(an);
	float q = dot(VERTEX, D);
	VERTEX += D * (o + q * (ca - 1.0)); VERTEX.z -= q * sa;
	float nq = dot(NORMAL, D); float nz = NORMAL.z;
	NORMAL += D * (nq * ca + nz * sa - nq); NORMAL.z = nz * ca - nq * sa;
	if (part > 0.5 && part < 1.5) VERTEX += D * UV2.x * fin_flex * body_len * sin(motion.x * 0.9 - s * waves * TAU - 1.1) * (0.25 + min(motion.y / body_len * 9.0, 1.0));
}
void fragment() {
	if (show.x < 0.999 && ign(FRAGCOORD.xy) > show.x) discard;
	vec3 n = NORMAL; vec3 a; float r; float sp; vec3 b;
	life_surface(part, opos, UV, COLOR, VERTEX, n, a, r, sp, b);
	NORMAL = n; ALBEDO = a; ROUGHNESS = r; SPECULAR = sp; BACKLIGHT = b;
	EMISSION = glow_color * COLOR.a * glow_energy * show.y;
}
