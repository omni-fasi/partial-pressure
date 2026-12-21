shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, cull_disabled, depth_draw_never;
// A living light far off in the dark (world/creatures/living_light.gd): a flash, a spinning ring of lights, or a chain of lamps
// drifting past. One unit quad: flashes and rings face the camera, a chain only turns about its own length (model X).
// Light from a source crosses the water once, so it carries further than anything a lamp shows.
#include "res://art/shaders/underwater_common.gdshaderinc"
instance uniform vec4 look = vec4(0.0);           // kind (0 flash, 1 ring, 2 chain), age in seconds, power, seed
uniform vec3 light_color : source_color = vec3(0.30, 0.80, 1.0);
varying vec2 size;                                 // metres across the quad
varying float far;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz; float sx = length(MODEL_MATRIX[0].xyz); float sy = length(MODEL_MATRIX[1].xyz);
	vec3 w;
	if (look.x > 1.5) {
		vec3 ax = MODEL_MATRIX[0].xyz / sx; vec3 side = normalize(cross(ax, normalize(CAMERA_POSITION_WORLD - at)));
		w = at + ax * VERTEX.x * sx + side * VERTEX.y * sy;
	} else {
		w = at + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * sx; sy = sx;
	}
	size = vec2(sx, sy); far = distance(at, CAMERA_POSITION_WORLD);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}
// A soft point of radius r metres at distance d (metres) from the fragment; never thinner than a pixel.
float bead(float d, float r, float px) {
	float e = max(r, px * 1.2);
	return (r * r) / (e * e) * (exp(-d * d / (e * e)) + 0.10 * exp(-d / (e * 3.5)));
}
void fragment() {
	vec2 m = (UV - 0.5) * size; float px = max(fwidth(m.x), fwidth(m.y)); float age = look.y; float g = 0.0;
	if (look.x < 0.5) {
		g = bead(length(m), size.x * 0.06, px) * 2.0;
	} else if (look.x < 1.5) {
		float n = 11.0; float a = atan(m.y, m.x) / 6.2832 + 0.5; float k = floor(a * n); float run = fract(age * 0.9 + look.w);
		float behind = fract(run - (k + 0.5) / n);                                      // lit in turn round the ring
		vec2 c = vec2(cos((k + 0.5) / n * 6.2832 - 3.1416), sin((k + 0.5) / n * 6.2832 - 3.1416)) * size.x * 0.3;
		g = bead(distance(m, c), size.x * 0.035, px) * (0.12 + 1.6 * exp(-behind * 7.0)) + bead(length(m), size.x * 0.05, px) * 0.25;
	} else {
		float n = floor(size.x / 0.55); float u = m.x / size.x + 0.5; float k = floor(u * n);
		float x = ((k + 0.5) / n - 0.5) * size.x; float sway = sin(x * 0.55 + age * 0.35 + look.w * 6.0) * size.y * 0.22;
		float pulse = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(age * 1.7 - k * 0.55 + look.w * 9.0), 3.0);
		g = bead(distance(m, vec2(x, sway)), 0.07, px) * pulse * step(0.5, k) * step(k, n - 1.5);
	}
	vec2 q = abs(UV - 0.5);
	g *= look.x > 1.5 ? smoothstep(0.5, 0.3, q.y) * smoothstep(0.5, 0.44, q.x) : smoothstep(0.5, 0.3, length(q));    // no quad edge in the water
	ALBEDO = light_color * g * look.z * exp(-ext * far) * smoothstep(3.0, 9.0, far);
}
