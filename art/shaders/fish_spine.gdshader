// Long animals: the body follows the path the head swam. The node only translates; the spine is given in its space.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
uniform float body_len = 8.0;
uniform float head_z = 0.0;
uniform vec3 spine[24];
uniform float waves = 1.6;
uniform float stiffness = 1.0;
uniform float head_sway = 0.05;
uniform vec3 jaw_pivot = vec3(0.0);
uniform float fin_flex = 0.02;
uniform float glow_run = 0.0;        // 1 = lights run along the flank instead of staying on
instance uniform vec4 motion = vec4(0.0);          // phase, amplitude (m), -, jaw angle
instance uniform vec4 show = vec4(1.0, 1.0, 0.0, 0.0);  // fade, glow

vec3 at(float f) {
	f = clamp(f, 0.0, 22.999); int i = int(f); float t = f - float(i);
	vec3 p0 = spine[max(i - 1, 0)]; vec3 p1 = spine[i]; vec3 p2 = spine[i + 1]; vec3 p3 = spine[min(i + 2, 23)];
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t);
}
varying float along;
void vertex() {
	part = mod(UV2.y, 8.0); opos = VERTEX;
	if (UV2.y > 7.5) {
		vec3 q = VERTEX - jaw_pivot; float c = cos(motion.w); float s = sin(motion.w);
		VERTEX = jaw_pivot + vec3(q.x, q.y * c + q.z * s, -q.y * s + q.z * c);
		NORMAL = vec3(NORMAL.x, NORMAL.y * c + NORMAL.z * s, -NORMAL.y * s + NORMAL.z * c);
	}
	float s = (VERTEX.z - head_z) / body_len; along = s; float f = s * 23.0;
	vec3 T = normalize(at(max(f, 0.0) + 0.35) - at(max(f, 0.0) - 0.35 * step(0.36, f))); vec3 c = f >= 0.0 ? at(f) : spine[0] + T * f * body_len / 23.0;
	if (f > 23.0) c += T * (f - 23.0) * body_len / 23.0;
	vec3 X = normalize(cross(vec3(0.0, 1.0, 0.0), T)); vec3 Y = cross(T, X);
	float env = head_sway + (1.0 - head_sway) * pow(clamp(s, 0.0, 1.1), stiffness);
	float w = motion.y * env * sin(motion.x - s * waves * TAU); float dw = -motion.y * env * cos(motion.x - s * waves * TAU) * waves * TAU / body_len;
	float an = atan(dw); vec3 X2 = X * cos(an) - T * sin(an); vec3 T2 = T * cos(an) + X * sin(an);
	float fx = part > 0.5 && part < 1.5 ? UV2.x * fin_flex * body_len * sin(motion.x * 1.3 - s * 26.0) : 0.0;
	VERTEX = c + X * w + X2 * (VERTEX.x + fx) + Y * VERTEX.y;
	NORMAL = normalize(X2 * NORMAL.x + Y * NORMAL.y + T2 * NORMAL.z);
}
void fragment() {
	if (show.x < 0.999 && ign(FRAGCOORD.xy) > show.x) discard;
	vec3 n = NORMAL; vec3 a; float r; float sp; vec3 b;
	life_surface(part, opos, UV, COLOR, VERTEX, n, a, r, sp, b);
	NORMAL = n; ALBEDO = a; ROUGHNESS = r; SPECULAR = sp; BACKLIGHT = b;
	float run = mix(1.0, 0.18 + pow(0.5 + 0.5 * sin(TIME * 1.1 - along * 9.0), 3.0), glow_run);
	EMISSION = glow_color * COLOR.a * glow_energy * show.y * run;
}
