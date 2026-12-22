shader_type spatial;
render_mode depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Liquid (or granules) behind thick glass, drawn opaque: level, rising bubbles, meniscus, bright rim.
// The glass itself is a Fresnel reflector (F0 0.04): what is behind it loses the reflected share, the engine adds the reflection.
#include "res://art/shaders/lighting_core.gdshaderinc"
uniform vec3 liquid : source_color = vec3(0.2, 0.6, 0.65);
uniform vec3 empty : source_color = vec3(0.05, 0.075, 0.08);
uniform float height = 1.0;      // metres, the mesh is centred on its origin
uniform float cell = 0.02;       // bubble grid, metres
uniform float grain = 0.0;       // granules instead of bubbles
uniform float murk = 0.0;        // slow clouds, for algae
uniform float glow = 0.12;       // share of colour that is lit from inside
uniform float flat_pane = 0.0;
instance uniform float level = 0.8;
instance uniform float fizz = 0.0;
instance uniform float dense = 1.0;      // algae: thin water green to soup
varying vec3 lp;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float bubbles(vec2 p, float size, float speed, float amount, out float shine) {
	float col = floor(p.x / size);
	p.y -= TIME * speed * (0.7 + 0.6 * hash(vec2(col, 3.1))) + hash(vec2(col, 9.7));
	vec2 id = vec2(col, floor(p.y / size)); vec2 f = vec2(fract(p.x / size), fract(p.y / size)) - 0.5;
	float h = hash(id); shine = 0.0;
	if (h > amount) return 0.0;
	vec2 o = (vec2(hash(id + 1.7), hash(id + 5.3)) - 0.5) * 0.45; float r = 0.10 + 0.17 * hash(id + 8.8); float d = length(f - o);
	shine = smoothstep(r * 0.45, 0.0, length(f - o - vec2(-r, r) * 0.35));
	return smoothstep(r, r * 0.82, d) * (0.35 + 0.65 * smoothstep(r * 0.4, r, d));
}
void vertex() { lp = VERTEX; }
void fragment() {
	float nx = NORMAL.x; float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float side = mix(nx * length(lp.xz), lp.x, flat_pane);
	float y = lp.y / height + 0.5;
	float under = step(y, level);
	vec3 c = mix(empty, liquid, under);
	float light = glow * under;
	if (grain > 0.0) {
		vec2 g = vec2(side, lp.y) * 260.0; float n = hash(floor(g + vec2(0.0, floor(g.x) * 0.5))); c *= 0.72 + 0.4 * n;
	} else {
		float a; float b;
		float m = bubbles(vec2(side, lp.y), cell, cell * 7.0, fizz * 0.55, a) + 0.6 * bubbles(vec2(side + 0.37, lp.y), cell * 0.55, cell * 4.5, fizz * 0.6, b);
		m *= under;
		c = mix(c, min(liquid * 1.7 + 0.22, vec3(1.0)), clamp(m, 0.0, 1.0) * 0.75); c += (a + b * 0.5) * under * 0.5; light += m * 0.12;
	}
	if (murk > 0.0) {
		c = mix(c, vec3(0.10, 0.26, 0.24), (1.0 - dense) * 0.8 * under);
		vec2 q = vec2(side, lp.y) * 5.0; float n = noise(q + vec2(0.0, -TIME * 0.12) + noise(q * 1.7 + TIME * 0.07) * 1.2);
		c *= mix(1.0, 0.45 + 1.0 * n, murk * under); light *= 0.55 + 0.9 * y;
	}
	c += smoothstep(0.012 / height, 0.0, abs(y - level)) * 0.35 * step(level, 0.995) * step(0.01, level);   // meniscus
	float rim = mix(pow(1.0 - facing, 2.5), 0.0, flat_pane);
	c = mix(c, vec3(0.62, 0.78, 0.8), rim * 0.22);                    // the thick wall seen edge-on, lit by the room
	float through = 1.0 - ls_fresnel_rough1(facing, 0.04, 0.07);
	ALBEDO = c * 0.85 * through; EMISSION = c * light * through; ROUGHNESS = 0.07; SPECULAR = 0.5;
}
