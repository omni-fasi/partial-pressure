// Shared by every animal shader: skin, eyes, teeth, fins, glow, distance fade.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 glow_color : source_color = vec3(0.3, 0.9, 1.0);
uniform float glow_energy = 4.0;
uniform float mottle = 0.3;          // strength of blotches
uniform float mottle_scale = 0.8;    // blotches per metre, roughly
uniform float bump = 0.6;            // wrinkles
uniform float scales = 0.0;          // scale rows along the body, 0 = bare skin
uniform float shine = 0.0;           // silvering, 0..1
uniform float skin_rough = 0.55;
uniform float translucent = 0.25;    // how much light passes fins
uniform vec4 slits = vec4(0.0);      // gill slits: first z, spacing, count, half height
uniform float cover_z = -99.0;       // edge of a bony gill cover
uniform float cover_h = 0.1;
uniform vec3 iris : source_color = vec3(0.6, 0.5, 0.2);
uniform float slit_pupil = 0.0;
uniform float blind = 0.0;           // clouded eyes
uniform float spots = 0.0;           // pale dots on the back per metre
uniform float pleats = 0.0;          // grooves along the throat
varying vec3 opos;
varying flat float part;

float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
vec3 to_lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 bumped(vec3 n, vec3 vp, float h, float k) {
	vec3 px = dFdx(vp); vec3 py = dFdy(vp);
	vec3 r1 = cross(py, n); vec3 r2 = cross(n, px); float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - k * g + n * 1e-9);
}
void life_surface(float kind, vec3 op, vec2 uv, vec4 col, vec3 vp, inout vec3 n, out vec3 alb, out float ro, out float sp, out vec3 back) {
	vec3 c = to_lin(col.rgb); back = vec3(0.0); sp = 0.4; ro = skin_rough;
	if (kind < 0.5) {                                                       // skin
		vec2 q = vec2(op.z, op.y - abs(op.x) * 0.7) * mottle_scale;
		float b = texture(noise_tex, q).r; float f = texture(noise_tex, q * 5.3 + 0.37).r;
		c *= 1.0 + mottle * ((b - 0.5) * 2.4 + (f - 0.5) * 1.2);
		float h = f * 0.005 / max(mottle_scale, 0.05);
		if (spots > 0.0) {
			vec2 g = op.xz * spots + op.y * 0.7; vec2 id = floor(g); vec2 r = fract(sin(vec2(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)))) * 43758.5);
			float d = length(fract(g) - 0.3 - 0.4 * r); float dot_ = smoothstep(0.24 * r.x + 0.06, 0.02, d) * smoothstep(0.55, 0.3, uv.y) * step(0.3, r.y);
			c = mix(c, vec3(0.42, 0.45, 0.42), dot_ * 0.75);
		}
		if (pleats > 0.0) {
			float on = smoothstep(0.60, 0.68, uv.y) * smoothstep(1.0, -2.0, op.z); float g = abs(fract(uv.y * pleats) - 0.5) * 2.0;
			c *= 1.0 - 0.45 * on * smoothstep(0.55, 0.95, g); h -= on * smoothstep(0.4, 1.0, g) * 0.04;
		}
		if (scales > 0.0) {
			vec2 g = vec2(uv.x, uv.y * 0.42) * scales; g.x += 0.5 * mod(floor(g.y), 2.0);
			float keep = clamp(1.4 - fwidth(g.x) * 2.0 - fwidth(g.y) * 2.0, 0.0, 1.0);
			vec2 e = fract(g) - vec2(0.15, 0.5); float edge = smoothstep(0.42, 0.62, length(e * vec2(0.62, 0.95)));
			float cell = fract(sin(dot(floor(g), vec2(12.9, 78.2))) * 43758.5);
			c *= 1.0 + keep * (0.22 * (cell - 0.5) - 0.34 * edge);
			ro = mix(ro, ro * (0.7 + 0.5 * cell), keep);
		}
		if (slits.z > 0.0) {
			float k = (op.z - slits.x + (op.y * op.y) * 0.5) / slits.y; float w = abs(fract(k) - 0.5) * 2.0;
			float on = step(0.0, k) * step(k, slits.z) * smoothstep(slits.w, slits.w * 0.7, abs(op.y)) ;
			float cut = on * smoothstep(0.72, 0.95, w); c *= 1.0 - 0.8 * cut; h -= cut * 0.02;
		}
		float cv = op.z - cover_z + op.y * op.y / max(cover_h, 0.001) * 0.6;
		c *= 1.0 - 0.45 * smoothstep(cover_h * 0.12, 0.0, abs(cv)) * step(abs(op.y), cover_h);
		if (bump > 0.0) n = bumped(n, vp, h, bump);
		sp = mix(0.35, 0.9, shine); ro = mix(ro, 0.28, shine);
	} else if (kind < 1.5) {                                                // fin
		float r = abs(fract(uv.x) - 0.5) * 2.0;
		c *= mix(1.12, 0.62, smoothstep(0.55, 1.0, r) * (1.0 - 0.4 * uv.y)) * (0.8 + 0.4 * texture(noise_tex, op.zy * mottle_scale * 2.0 + op.x).r);
		back = c * translucent; ro = 0.6; sp = 0.3;
	} else if (kind < 2.5) {                                                // eye
		float a = uv.y; float pupil = 0.27 * mix(1.0, 0.35 + 0.65 * abs(uv.x * 2.0 - 1.0), slit_pupil);
		vec3 ir = iris * (0.65 + 0.7 * smoothstep(pupil, 0.42, a));
		c = mix(mix(vec3(0.002), ir * 0.8, blind), ir, smoothstep(pupil, pupil + 0.03, a));
		c = mix(c, to_lin(col.rgb) * 0.5, smoothstep(0.42, 0.47, a));
		ro = 0.06; sp = 0.8;
	} else if (kind < 3.5) { ro = 0.32; sp = 0.5; back = c * 0.2; }         // mouth lining
	else { ro = 0.25; sp = 0.55; back = c * 0.25; }                         // teeth
	alb = clamp(c, 0.0, 1.0);
}
