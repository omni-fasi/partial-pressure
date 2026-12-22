// Planar reflection and refraction for flat water. render/planar/planar_reflector.gd fills these on the materials of the one surface
// it picked; that surface also gets planar_on = 1 (an instance uniform), every other surface keeps its own fallback.
// The picture always comes from a camera that looks straight up with its near plane on the water, so it maps 1:1 onto the surface
// rectangle: planar_uv(point on the plane) is where that point is in the picture.
//   mode 1, mirror: the camera sits mirrored under the plane, so the picture is what the water reflects to the eye above.
//   mode 2, window: the camera sits just under the middle of the surface, so the picture is the room above as seen from below.
uniform sampler2D planar_tex : hint_default_black, filter_linear, repeat_disable;
uniform int planar_mode = 0;
uniform vec3 planar_c = vec3(0.0);                   // middle of the rectangle, on the plane
uniform vec3 planar_ex = vec3(1.0, 0.0, 0.0);        // its axes, level and of unit length
uniform vec3 planar_ez = vec3(0.0, 0.0, 1.0);
uniform vec2 planar_half = vec2(1.0);                // half size, m
uniform vec3 planar_eye = vec3(0.0, -1.0, 0.0);      // where the planar camera sits
uniform vec3 planar_lo = vec3(-1.0, 0.0, -1.0);      // the room above the water, in rectangle coordinates (x along ex, y up from
uniform vec3 planar_hi = vec3(1.0, 2.5, 1.0);        // the plane, z along ez): what the parallax correction aims at
instance uniform float planar_on = 0.0;

bool planar_live(int mode) { return planar_on > 0.5 && planar_mode == mode; }

vec3 planar_local(vec3 p) { vec3 d = p - planar_c; return vec3(dot(d, planar_ex), d.y, dot(d, planar_ez)); }
vec2 planar_uv(vec3 q) {
	vec3 l = planar_local(q);
	return vec2(0.5 + l.x / (2.0 * planar_half.x), 0.5 - l.z / (2.0 * planar_half.y));
}
// How far a ray from p (on the plane) in direction r (going up) runs before it leaves the room box.
float planar_exit(vec3 p, vec3 r) {
	vec3 o = planar_local(p); vec3 d = vec3(dot(r, planar_ex), r.y, dot(r, planar_ez));
	d = mix(d, vec3(1e-5), lessThan(abs(d), vec3(1e-5)));
	vec3 tf = max((planar_lo - o) / d, (planar_hi - o) / d);
	return clamp(min(min(tf.x, tf.y), tf.z), 0.05, 60.0);
}
// What the planar picture shows along a ray that leaves the plane at p going up in direction r: the ray is followed to the room box
// and that point is looked up from the planar camera. Exact for a box-shaped room, close enough for any other.
vec3 planar_look(vec3 p, vec3 r) {
	vec3 x = p + r * planar_exit(p, r);
	vec3 e = planar_eye;
	vec3 q = e + (x - e) * ((planar_c.y - e.y) / max(x.y - e.y, 1e-3));
	return textureLod(planar_tex, clamp(planar_uv(q), vec2(0.002), vec2(0.998)), 0.0).rgb;
}
