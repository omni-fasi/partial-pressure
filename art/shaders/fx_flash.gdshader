// Blast shapes for art/fx.gd: a fireball, a shock shell, a flat shock ring. Each blast owns one material and drives `t` from 0 to 1.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform int kind = 0;                      // 0 fireball (sphere mesh), 1 shock shell (sphere mesh), 2 ring (quad mesh)
uniform float t = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.82, 0.5);
uniform vec3 cool : source_color = vec3(0.9, 0.22, 0.04);
uniform float power = 1.0;
uniform float fog_k = 0.03;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h21(i.xy + i.z * 7.0), h21(i.xy + vec2(1, 0) + i.z * 7.0), f.x), mix(h21(i.xy + vec2(0, 1) + i.z * 7.0), h21(i.xy + vec2(1, 1) + i.z * 7.0), f.x), f.y);
	float b = mix(mix(h21(i.xy + (i.z + 1.0) * 7.0), h21(i.xy + vec2(1, 0) + (i.z + 1.0) * 7.0), f.x), mix(h21(i.xy + vec2(0, 1) + (i.z + 1.0) * 7.0), h21(i.xy + vec2(1, 1) + (i.z + 1.0) * 7.0), f.x), f.y);
	return mix(a, b, f.z);
}
varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
	if (kind == 0) { VERTEX *= 1.0 + 0.18 * (vn(VERTEX * 2.5 + t * 3.0) - 0.5); }
}

void fragment() {
	float k = 0.0; vec3 col = vec3(0.0);
	float dist = length(VERTEX);
	if (kind == 2) {
		float r = length((UV - 0.5) * 2.0);
		float edge = mix(0.08, 0.35, t);
		float ring = smoothstep(t - edge, t, r) * (1.0 - smoothstep(t, t + 0.02, r));
		k = ring * pow(1.0 - t, 1.5) * 1.1; col = mix(hot, cool, 0.5);
	} else {
		float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.5);
		if (kind == 0) {
			float n = vn(v_obj * 3.2 + vec3(0.0, -t * 2.0, 0.0)) * 0.6 + vn(v_obj * 7.0 - t * 4.0) * 0.4;
			float body = (1.0 - fres * 0.8) * (0.35 + n);
			k = body * pow(1.0 - t, 1.6) * smoothstep(0.0, 0.04, t);
			col = mix(hot, cool, clamp(t * 1.4 + (1.0 - n) * 0.25, 0.0, 1.0));
		} else {
			k = fres * pow(1.0 - t, 2.0) * 0.55; col = mix(hot, cool, 0.6);
		}
	}
	ALBEDO = col * k * power * exp(-fog_k * dist);
	ALPHA = 1.0;
}
