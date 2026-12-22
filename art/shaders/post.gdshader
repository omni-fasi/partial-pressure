shader_type canvas_item;
render_mode unshaded;
// What the diver's body does to the picture. Every channel is 0..1 and already scaled by the accessibility setting.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float narcosis = 0.0;
uniform float hypoxia = 0.0;
uniform float co2 = 0.0;
uniform float cns = 0.0;
uniform float tremor = 0.0;
uniform float cold = 0.0;
uniform float pain = 0.0;
uniform float blackout = 0.0;
uniform float lens = 0.0;                          // water still running off the lens
uniform float wet = 0.0;                           // camera under water
uniform float vignette = 0.0;
uniform float pulse = 0.0;                         // 0..1 heartbeat envelope
uniform float t = 0.0;
uniform vec4 flash : source_color = vec4(0.0);

float hash1(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = (uv - 0.5) * asp;                          // -0.5..0.5 vertically
	float r = length((uv - 0.5) * vec2(1.25, 1.12)) * 1.42;   // 0 centre, about 1.1 corner

	// ---- where to look
	vec2 o = vec2(0.0);
	o += narcosis * 0.011 * vec2(sin(t * 0.53 + uv.y * 3.1) + 0.5 * sin(t * 0.91 + uv.y * 6.0), cos(t * 0.47 + uv.x * 2.7) + 0.5 * cos(t * 0.83 + uv.x * 5.0));
	o += tremor * 0.0022 * vec2(sin(t * 61.0) + sin(t * 47.0 + 1.0), sin(t * 53.0 + 2.0) + sin(t * 71.0));
	float beat = floor(t * 11.0);
	float jump = step(1.0 - 0.34 * cns, hash1(beat)) * cns;
	o += jump * 0.013 * vec2(hash1(beat + 3.0) - 0.5, hash1(beat + 7.0) - 0.5) * 2.0;
	o -= (uv - 0.5) * (co2 * 0.012 + pain * 0.006) * pulse;
	if (lens > 0.001) {                                  // runnels sliding down the faceplate
		vec2 q = vec2(p.x * 1.5, p.y * 0.38 - t * 0.13);
		float n = textureLod(noise_tex, q, 2.6).r; float n2 = textureLod(noise_tex, q + vec2(0.02, 0.0), 2.6).r; float n3 = textureLod(noise_tex, q + vec2(0.0, 0.02), 2.6).r;
		float m = smoothstep(0.72 - 0.42 * lens, 0.86 - 0.36 * lens, n);
		o += vec2(n2 - n, n3 - n) * 0.055 * m * smoothstep(0.0, 0.5, lens);
	}
	uv = clamp(uv + o, vec2(0.001), vec2(0.999));

	// ---- how sharp
	float lod = co2 * (0.9 + 1.5 * pulse) * smoothstep(0.1, 0.9, r + 0.25 * co2) + hypoxia * 1.6 * smoothstep(0.35, 1.0, r) + narcosis * 1.1 * smoothstep(0.3, 1.1, r) + blackout * 3.0 + cold * 0.8 * smoothstep(0.6, 1.0, r);
	vec3 c = textureLod(screen, uv, lod).rgb;
	if (lod > 0.4) {                                     // soften the box pattern of the mips
		vec2 s = SCREEN_PIXEL_SIZE * exp2(lod) * 0.7;
		c = (c + textureLod(screen, uv + s * vec2(1.0, 0.4), lod).rgb + textureLod(screen, uv + s * vec2(-0.4, 1.0), lod).rgb + textureLod(screen, uv - s * vec2(1.0, 0.4), lod).rgb + textureLod(screen, uv - s * vec2(-0.4, 1.0), lod).rgb) * 0.2;
	}
	if (narcosis > 0.01) {                               // two eyes that no longer agree
		float ang = t * 0.31;
		vec2 dv = vec2(cos(ang), sin(ang) * 0.45) * 0.026 * narcosis * (0.7 + 0.3 * sin(t * 0.7));
		vec3 g = textureLod(screen, clamp(uv + dv, 0.001, 0.999), lod + 0.6).rgb;
		c = mix(c, g, 0.48 * smoothstep(0.05, 0.6, narcosis));
		vec3 b = textureLod(screen, uv, 5.0).rgb;
		c += b * b * vec3(1.0, 0.72, 0.42) * narcosis * 0.9;   // warm bloom, everything is lovely
		float l = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(vec3(l), c, 1.0 + 0.45 * narcosis);
	}

	// ---- colour and edges
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l) * vec3(0.96, 0.99, 1.04), clamp(hypoxia * 0.85 + cold * 0.25 + blackout * 0.6, 0.0, 1.0));
	c *= 1.0 - cns * 0.35 * step(0.86, hash1(floor(t * 23.0))) * step(0.25, cns);
	float tun = mix(1.75, 0.42, hypoxia);                 // radius of what is left of the view
	c *= mix(1.0, 1.0 - smoothstep(tun * 0.45, tun, r), smoothstep(0.0, 0.25, hypoxia));
	c *= 1.0 - co2 * 0.55 * smoothstep(0.35, 1.15, r) * (0.55 + 0.45 * pulse);
	c = mix(c, c * vec3(1.05, 0.42, 0.34) + vec3(0.16, 0.006, 0.0) * smoothstep(0.45, 1.1, r), clamp(pain * smoothstep(0.18, 0.95, r) * (0.8 + 0.5 * pulse), 0.0, 1.0));
	if (cold > 0.01) {                                   // frost creeping in from the rim
		float n = texture(noise_tex, p * 1.7).r * 0.6 + texture(noise_tex, p * 4.3 + 0.3).r * 0.4;
		float ridge = 1.0 - abs(texture(noise_tex, p * 5.0 + n * 0.35).r * 2.0 - 1.0);
		float f = smoothstep(1.28 - 0.62 * cold, 1.42 - 0.25 * cold, r + (n - 0.5) * 0.55);
		c = mix(c, vec3(0.62, 0.74, 0.80) * (0.30 + 0.55 * l + 0.38 * pow(ridge, 7.0)), f * 0.8);
	}
	c *= 1.0 - vignette * smoothstep(0.45, 1.25, r);
	c *= 1.0 - smoothstep(0.0, 1.0, blackout * 1.35 - 0.35 + smoothstep(0.2, 1.0, r) * blackout * 0.5);
	c = mix(c, flash.rgb, flash.a);
	COLOR = vec4(c, 1.0);
}
