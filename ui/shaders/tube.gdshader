shader_type canvas_item;
// Laid over a dark screen: scan lines, a darker rim and one soft reflection of the lamp.
uniform vec2 size = vec2(400.0, 300.0);
uniform vec4 glow : source_color = vec4(0.35, 0.94, 0.54, 1.0);
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 u = at / size; vec2 q = u * 2.0 - 1.0;
	float rim = smoothstep(0.55, 1.35, length(q * vec2(0.92, 0.95)));
	float line = 0.5 + 0.5 * cos(at.y * 2.0943951);
	float shine = smoothstep(0.75, 0.0, length((u - vec2(0.16, 0.05)) * vec2(1.0, 1.9)));
	float dark = clamp(0.10 * line + 0.30 * rim, 0.0, 0.8);
	vec3 light = glow.rgb * 0.045 * (1.0 - rim) + vec3(0.85, 0.95, 0.9) * 0.055 * shine;
	float a = max(dark, 0.09);
	COLOR = vec4(light / a, a);
}
