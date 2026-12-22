// The octopus: eight arms that curl and uncurl on their own, a mantle that breathes, and skin that shows its mood.
// The mesh lies with every arm straight out (see animal_models._octopus); here each arm bends into an arc that keeps changing.
// Moods: x = pale (wary), y = dark flush, z = flattened, w = arms swept back for a jet.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
uniform float root_r = 0.045;
uniform vec3 arm_root = vec3(0.0, 0.03, -0.01);
uniform vec3 pale_color : source_color = vec3(0.88, 0.80, 0.72);
instance uniform vec4 mood = vec4(0.0);
instance uniform vec4 show = vec4(1.0, 1.0, 0.0, 0.0);   // fade, -, seed, curl (how tightly the arms coil)
varying float arm;

void vertex() {
	part = mod(UV2.y, 8.0); opos = VERTEX; arm = 0.0;
	float flat_ = 1.0 - 0.32 * mood.z;
	if (UV2.y > 0.5 && UV2.y < 1.5) {
		arm = 1.0; part = 0.0;
		float i = floor(UV.x); float a = TAU * (i + 0.5) / 8.0; float t = UV2.x;
		vec3 D = vec3(cos(a), 0.0, sin(a)); vec3 S = vec3(-sin(a), 0.0, cos(a)); vec3 R = arm_root + D * root_r;
		vec3 q = VERTEX - R; float s = dot(q, D); float os = dot(q, S); float oy = q.y;
		vec3 Dn = normalize(D + vec3(0.0, 0.0, -2.6 * mood.w));                      // a jet goes mantle first: the arms trail past the head
		vec3 Sn = normalize(cross(vec3(0.0, 1.0, 0.0), Dn));
		float sgn = mod(i, 2.0) < 0.5 ? 1.0 : -1.0;
		float k = sgn * (1.2 + 2.6 * (0.5 + 0.5 * sin(TIME * (0.30 + 0.07 * i) + i * 1.9 + show.z * 6.0))) * (1.0 + 2.2 * show.w) * (1.0 - mood.w);
		float th = k * s;
		vec3 c = R + (abs(k) > 0.01 ? (Dn * sin(th) + Sn * (1.0 - cos(th))) / k : Dn * s);
		vec3 T = Dn * cos(th) + Sn * sin(th); vec3 N = -Dn * sin(th) + Sn * cos(th);
		c.y += -0.024 * t * (1.0 - mood.w) + 0.05 * pow(max(t - 0.6, 0.0) / 0.4, 2.0) * (0.5 + 0.5 * sin(TIME * 0.7 + i * 2.3)) * (1.0 - mood.w);
		VERTEX = c + N * os + vec3(0.0, oy, 0.0);
		vec3 nn = NORMAL; NORMAL = normalize(T * dot(nn, D) + N * dot(nn, S) + vec3(0.0, nn.y, 0.0));
	} else if (VERTEX.z > 0.0 && VERTEX.y > 0.05) {
		float b = 1.0 + 0.06 * sin(TIME * 1.6 + show.z * 9.0) * smoothstep(0.0, 0.08, VERTEX.z);   // the mantle breathes
		VERTEX = vec3(0.0, 0.10, 0.05) + (VERTEX - vec3(0.0, 0.10, 0.05)) * b;
	}
	VERTEX.y *= flat_;
}
void fragment() {
	if (show.x < 0.999 && ign(FRAGCOORD.xy) > show.x) discard;
	vec3 n = NORMAL; vec3 a; float r; float sp; vec3 b;
	life_surface(part, opos, UV, COLOR, VERTEX, n, a, r, sp, b);
	if (part < 0.5) {                                                                   // clouds of colour pass over the skin
		float c1 = texture(noise_tex, opos.xz * 7.0 + vec2(TIME * 0.05, -TIME * 0.03)).r; float c2 = texture(noise_tex, opos.zy * 11.0 - vec2(TIME * 0.04, 0.0)).r;
		a *= 0.72 + 0.6 * c1 * c2 * 2.0;
		a = mix(a, pale_color * (0.9 + 0.2 * c2), mood.x * (1.0 - 0.6 * arm * step(0.6, COLOR.r)));
		a *= 1.0 - 0.6 * mood.y;
	}
	NORMAL = n; ALBEDO = clamp(a, 0.0, 1.0); ROUGHNESS = r; SPECULAR = sp; BACKLIGHT = b + a * 0.15;
	EMISSION = vec3(0.0);
}
