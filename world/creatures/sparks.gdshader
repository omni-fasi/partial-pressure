shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, cull_disabled, depth_draw_never;
// Plankton that lights up where something swims through it, and now and then on its own (world/creatures/living_light.gd).
// One static mesh of points in a box that wraps around the camera and drifts with the water, like the marine snow.
// VERTEX = seed 0..1, UV = corner -1..1, UV2 = (charge: how easily it fires, phase).
#include "res://art/shaders/underwater_common.gdshaderinc"
uniform float box = 18.0;
uniform float dark = 0.0;                          // 0 where daylight reaches, 1 where it does not
uniform float own_share = 0.025;                   // specks that twinkle now and then without being touched
uniform vec3 drift = vec3(0.0);                    // integrated current, metres
uniform vec3 cam = vec3(0.0);
uniform vec4 stir_at[12];                          // xyz, radius: things moving through the water, now and a moment ago
uniform vec4 stir_k[12];                           // x: how hard, 0..1
uniform int stir_n = 0;
varying vec3 light;

void vertex() {
	vec3 seed = VERTEX; float charge = UV2.x; float ph = UV2.y;
	vec3 p = cam + (fract(seed + (drift - cam) / box) - 0.5) * box;
	vec4 vp = VIEW_MATRIX * vec4(p, 1.0);
	float r = length(vp.xyz); float z = max(-vp.z, 0.02);
	float lit = 0.0;
	for (int i = 0; i < stir_n; i++) {
		float d = distance(p, stir_at[i].xyz);
		lit += stir_k[i].x * smoothstep(stir_at[i].w, stir_at[i].w * 0.2, d);
	}
	lit = clamp(lit * 1.8 - (1.0 - charge) * 1.1, 0.0, 1.0);                  // weakly charged ones need a hard push
	lit *= 0.5 + 0.5 * sin(wtime * (19.0 + ph * 23.0) + ph * 90.0);           // a spark, not a lamp
	float own = step(1.0 - own_share, fract(ph * 53.1)) * pow(max(sin(wtime * (0.17 + ph * 0.35) + ph * 70.0), 0.0), 40.0) * 0.45;
	float a = (lit + own) * dark * smoothstep(0.25, 0.8, r) * (1.0 - smoothstep(box * 0.3, box * 0.5, r));
	if (p.y > sea_h - 0.2 || a < 0.003 || dry_at(p) > 0.5) { a = 0.0; }
	light = mix(vec3(0.08, 0.50, 1.0), vec3(0.18, 1.0, 0.72), fract(ph * 7.3)) * a * exp(-ext * r) * 2.6;
	float px = z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);       // metres per pixel at this distance
	float s = max(0.0035, px * 1.25);
	light *= min(1.0, 0.0035 / s) * 0.6 + 0.4;                                // smaller than a pixel: dimmer, never gone
	vp.xy += UV * s;
	POSITION = a > 0.0 ? PROJECTION_MATRIX * vp : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	ALBEDO = light * smoothstep(1.0, 0.0, length(UV));
}
