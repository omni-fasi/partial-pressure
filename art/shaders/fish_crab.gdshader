// Crabs: eight legs step in two alternating sets, the body bobs, the claws lift when the animal is alarmed.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
instance uniform vec4 motion = vec4(0.0);          // phase, step length (m), claw raise 0..1, -
instance uniform vec4 show = vec4(1.0, 1.0, 0.0, 0.0);
void vertex() {
	part = 0.0; opos = VERTEX;
	if (UV2.y > 0.5 && UV2.y < 1.5) {              // leg: UV.x = leg number + position along it
		float a = motion.x + floor(UV.x) * PI * 1.13 ; float w = UV2.x * UV2.x;
		VERTEX.x += w * motion.y * cos(a); VERTEX.y += w * motion.y * 0.9 * max(0.0, -sin(a));
	} else if (UV2.y > 4.5 && UV2.y < 5.5) {       // claw
		float w = UV2.x; VERTEX.y += w * motion.z * 0.09; VERTEX.z -= w * motion.z * 0.03 * (1.0 + sin(motion.x * 3.0));
	} else { part = mod(UV2.y, 8.0); VERTEX.y += motion.y * 0.06 * sin(motion.x * 2.0); }
}
void fragment() {
	if (show.x < 0.999 && ign(FRAGCOORD.xy) > show.x) discard;
	vec3 n = NORMAL; vec3 a; float r; float sp; vec3 b;
	life_surface(part, opos, UV, COLOR, VERTEX, n, a, r, sp, b);
	NORMAL = n; ALBEDO = a; ROUGHNESS = r; SPECULAR = sp; BACKLIGHT = b; EMISSION = glow_color * COLOR.a * glow_energy * show.y;
}
