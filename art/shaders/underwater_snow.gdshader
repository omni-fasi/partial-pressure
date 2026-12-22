shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, cull_disabled, depth_draw_never;
// Marine snow: one static mesh of quads in a box that wraps around the camera. No simulation, no popping.
// VERTEX = seed 0..1, UV = corner, UV2 = (size, phase). Lit by daylight and by the same lamps as the water.
#include "underwater_common.gdshaderinc"
uniform float box = 16.0;
uniform float amount = 1.0;                        // share of flakes shown
uniform float glow = 0.0;                          // living light in the deep
uniform vec3 drift = vec3(0.0);                    // integrated current, metres
uniform vec3 cam = vec3(0.0);
varying vec3 light;
varying float soft;

void vertex() {
	vec3 seed = VERTEX; float ph = UV2.y;
	vec3 wob = 0.12 * vec3(sin(wtime * 0.31 + ph * 40.0), sin(wtime * 0.23 + ph * 71.0), cos(wtime * 0.27 + ph * 53.0));
	vec3 p = cam + (fract(seed + (drift + vec3(0.0, -0.035 * wtime * (0.5 + ph), 0.0) - cam) / box) - 0.5) * box + wob;
	vec4 vp = VIEW_MATRIX * vec4(p, 1.0);
	float z = max(-vp.z, 0.02); float r = length(vp.xyz);
	float size = mix(0.0022, 0.0065, UV2.x * UV2.x * UV2.x);
	float px = z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);     // metres per pixel at this distance
	float s = max(size, px * 1.1);
	float a = (size * size) / (s * s) * smoothstep(0.25, 0.9, r) * (1.0 - smoothstep(box * 0.32, box * 0.5, r));
	a = min(a * 1.6, 1.0) * step(fract(ph * 13.7), amount);
	if (p.y > sea_h - 0.1 || a < 0.004 || dry_at(p) > 0.5) { a = 0.0; }
	light = vec3(0.0);
	if (a > 0.0) {
		light = down * exp(kd * min(p.y - sea_h, 0.0)) * vec3(0.55, 0.85, 0.9) * 1.5;
		for (int i = 0; i < lamp_n; i++) {
			vec3 l = lamp_at(i, p) * 4.0 * lamp_fx[i].y;
			light += l / (1.0 + 1.8 * max(l.r, max(l.g, l.b)));          // a flake right at a lamp is a flake, not a second lamp
		}
		light *= exp(-ext * r) * a;
		if (fract(ph * 91.7) > 0.972) { light += vec3(0.12, 0.75, 0.9) * glow * a * pow(max(sin(wtime * (0.5 + ph) + ph * 60.0), 0.0), 9.0) * exp(-ext * r) * 2.0; }
	}
	soft = clamp(s / size - 1.0, 0.0, 1.0);
	vp.xy += UV * s * (1.0 + UV2.x * 0.3 * vec2(sin(ph * 30.0), cos(ph * 30.0)));
	POSITION = a > 0.0 ? PROJECTION_MATRIX * vp : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	float r = length(UV);
	ALBEDO = light * mix(smoothstep(1.0, 0.25, r), smoothstep(1.0, 0.0, r), soft);
}
