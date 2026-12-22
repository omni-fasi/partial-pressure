// Crabs and other walkers: legs step in alternating sets, the body bobs, the claws (or feelers) lift when the animal is alarmed.
// A crab steps sideways (step_dir x); the isopod walks forward (step_dir -z) with a wave running down its fourteen legs.
shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/fish_common.gdshaderinc"
uniform vec3 step_dir = vec3(1.0, 0.0, 0.0);       // where a foot reaches, model space
uniform float leg_lag = 3.55;                       // phase between one leg and the next (UV.x counts legs)
uniform float side_lag = 0.0;                       // phase between the left and the right legs
instance uniform vec4 motion = vec4(0.0);          // phase, step length (m), claw raise 0..1, -
instance uniform vec4 show = vec4(1.0, 1.0, 0.0, 0.0);
void vertex() {
	part = 0.0; opos = VERTEX;
	if (UV2.y > 0.5 && UV2.y < 1.5) {              // leg: UV.x = leg number + position along it
		float a = motion.x + floor(UV.x) * leg_lag + side_lag * step(0.0, VERTEX.x); float w = UV2.x * UV2.x;
		VERTEX += step_dir * (w * motion.y * cos(a)); VERTEX.y += w * motion.y * 0.9 * max(0.0, -sin(a));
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
