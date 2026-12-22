shader_type canvas_item;
// Thirty years on a wall: uneven enamel, faint runs below the trim, rubbed corners. Only darkens what the style box drew.
uniform vec2 size = vec2(1200.0, 700.0);
uniform float wear = 1.0;
uniform float seed = 0.0;
varying vec2 at;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = at + seed * 97.0;
	float cloud = noise(p * 0.006) * 0.6 + noise(p * 0.021) * 0.4;
	float grain = noise(p * 0.9);
	float runs = smoothstep(0.62, 0.95, noise(vec2(p.x * 0.055, p.y * 0.0035))) * smoothstep(0.0, 60.0, at.y);
	vec2 e = min(at, size - at);
	float edge = min(e.x, e.y);
	float corner = 1.0 - smoothstep(0.0, 150.0, length(e));
	vec3 c = COLOR.rgb;
	c *= 1.0 - wear * (0.075 * cloud + 0.02 * grain + 0.022 * runs + 0.09 * (1.0 - smoothstep(0.0, 34.0, edge)) + 0.07 * corner);
	c *= mix(vec3(1.0), vec3(1.0, 0.965, 0.90), wear * (0.22 * runs + 0.6 * corner + 0.3 * cloud));   // the stain is warm
	c *= 1.03 - 0.05 * at.y / max(size.y, 1.0);
	float chip = smoothstep(0.70, 0.76, noise(p * 0.16) * 0.72 + noise(p * 0.5) * 0.28) * (1.0 - smoothstep(2.0, 11.0, edge)) * wear;
	COLOR.rgb = mix(c, vec3(0.17, 0.15, 0.13), chip * 0.8);
}
