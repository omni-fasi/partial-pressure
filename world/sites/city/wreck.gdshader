// Everything in Haldane that people made: steel, paint and cloth after decades under water. One shader for the hull plates, the
// loose modules, the rigging and the furniture, so the town is a handful of draw calls and all of it aged in the same sea.
// Vertex colour = what it was painted (sRGB), alpha = class / 7: 0 paint, 1 bare metal, 2 stone, cloth and living crust, 3 rubber,
// 4 tread plate, 5 open grating, 6 dead lamp, 7 hazard stripes.
// Nothing is dirty evenly: growth is thick on tops and on the side the current comes from, paint is blown off where the well gas
// came past, rust runs down from edges and seams, silt lies on whatever faces up.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D crack_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D rust_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D paint_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform mat4 to_town;                         // world to the town's frame
uniform vec3 flow = vec3(1.0, 0.0, 0.0);      // world, where the current runs to
uniform vec3 blow = vec3(0.0);                // world, where the well came up
uniform float blow_r = 26.0;
uniform float inside = 0.0;                   // 1 for the inner faces of rooms and what stands in them
uniform vec4 tide_lo[3];                      // rooms with gas in them, town frame: low corner, w = height of the water line
uniform vec4 tide_hi[3];

varying vec3 wp;
varying vec3 wn;
varying flat vec2 cu;                         // plates: own seed, damage

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	cu = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 n = normalize(wn); vec3 tp = (to_town * vec4(wp, 1.0)).xyz; vec3 tn = mat3(to_town) * n; vec3 an = abs(tn);
	vec2 uv; vec3 t; vec3 b;
	mat3 back = transpose(mat3(to_town));                               // a rotation: town to world
	if (an.y > 0.72) { uv = tp.xz; t = back[0]; b = back[2]; }
	else if (an.z >= an.x) { uv = vec2(tp.x, -tp.y); t = back[0]; b = -back[1]; }
	else { uv = vec2(tp.z, -tp.y); t = back[2]; b = -back[1]; }
	int k = int(COLOR.a * 7.0 + 0.5);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float n0 = texture(noise_t, uv * 0.041 + 0.3).r; float n1 = texture(noise_t, uv * 0.23).r; float n2 = texture(noise_t, uv * 0.9 + 0.5).r; vec2 tw = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * uv;                // two turned layers each, or the eye finds the tile
	float n3 = clamp((texture(noise_t, tw * 2.31).r + texture(noise_t, uv.yx * 3.83 + 0.4).r - 1.0) * 0.72 + 0.5, 0.0, 1.0);
	float n4 = clamp((texture(noise_t, tw.yx * 7.13).r + texture(noise_t, uv * 11.7 + 0.2).r - 1.0) * 0.72 + 0.5, 0.0, 1.0);
	float up = n.y; float wall = 1.0 - smoothstep(0.35, 0.8, abs(up));
	float rough = 0.78; float metal = 0.0; vec2 nm = (texture(paint_n, uv * 0.8).xy * 2.0 - 1.0) * 0.35; float ao = 1.0;
	vec3 rust = texture(rust_a, uv * 0.7).rgb ; rust = mix(vec3(dot(rust, vec3(0.35, 0.5, 0.15))), rust, 0.62) * mix(vec3(0.50, 0.44, 0.40), vec3(0.24, 0.19, 0.17), smoothstep(0.35, 0.65, n1 * 0.6 + n3 * 0.4)) * (0.7 + 0.6 * n4);
	float streak = texture(noise_t, vec2(uv.x * 1.7, uv.y * 0.10 + 0.2)).r; float fine = texture(noise_t, vec2(uv.x * 5.1 + 0.4, uv.y * 0.22)).r;
	float seam = 0.0;                                                  // hull plates bleed from their edges, every 2.5 m
	{ vec2 q = abs(fract(vec2(uv.x, uv.y) / 2.5) - 0.5) * 2.0; seam = smoothstep(0.80, 1.0, max(q.x, q.y)) * step(0.0001, cu.x); }
	vec3 to_b = blow - wp; float bd = length(to_b);
	float blast = (1.0 - inside) * smoothstep(blow_r, 5.0, bd) * smoothstep(-0.1, 0.7, dot(n, to_b / max(bd, 0.1)));
	bool plate = cu.x > 0.0; bool steel = plate || k == 0 || k == 1 || k == 4 || k == 5 || k == 7;

	if (k == 7) c = mix(vec3(0.02), vec3(0.50, 0.30, 0.05), step(0.5, fract((tp.x + tp.y + tp.z) * 5.0)));
	if (k == 0 || k == 7) {                                            // dead paint: chalked, blistered, gone in sheets
		float l = dot(c, vec3(0.3, 0.6, 0.1)); c = mix(vec3(l), c, 0.55) * (0.50 + 0.30 * n1); c = mix(c, vec3(0.21, 0.20, 0.17), 0.18 + 0.22 * n2);
		float left = n0 * 0.28 + n1 * 0.34 + n2 * 0.24 + n3 * 0.17 + n4 * 0.13 + seam * 0.10 + blast * 0.34 + (cu.x - 0.5) * 0.10 * step(0.0001, cu.x) + wall * (streak - 0.5) * 0.30 - inside * 0.06;
		float bare = smoothstep(0.575, 0.625, left); float lip = smoothstep(0.52, 0.585, left) * (1.0 - bare);
		c = mix(c, c * 0.45, lip * 0.7);
		c = mix(c, rust, bare); rough = mix(rough, 0.95, bare); nm = mix(nm, (texture(rock_n, uv * 0.9).xy * 2.0 - 1.0) * 0.6, bare);
	} else if (k == 1) { c = mix(c * 0.16, rust, smoothstep(0.42, 0.58, n1 * 0.6 + n2 * 0.5)); rough = 0.85; metal = 0.15; }
	else if (k == 2 && plate) { float gone = smoothstep(0.50, 0.56, n0 * 0.4 + n1 * 0.4 + n3 * 0.22); c = mix(c * 0.42 * (0.5 + n2), vec3(0.030, 0.027, 0.022), gone); rough = 0.95; }      // lining: sodden, sagged, gone in places
	else if (k == 2) { nm = (texture(rock_n, uv * 1.1).xy * 2.0 - 1.0) * 0.8; rough = 0.95; c *= 0.72 + 0.5 * n2; }
	else if (k == 3) { rough = 0.9; c = mix(c, vec3(0.05, 0.047, 0.04), 0.5 * n1); }
	else if (k == 4) { c = mix(c * 0.35, rust * 0.8, smoothstep(0.4, 0.6, n1 * 0.7 + n2 * 0.4)); rough = 0.92; }
	else if (k == 5) {
		vec2 g = vec2(uv.x / 0.07, uv.y / 0.21); vec2 f = abs(fract(g) - 0.5); vec2 w = fwidth(g);
		float bar = max(smoothstep(0.30 - w.x, 0.30 + w.x, f.x), smoothstep(0.38 - w.y, 0.38 + w.y, f.y));
		bar = mix(bar, 0.5, clamp(max(w.x, w.y) * 1.6 - 0.4, 0.0, 1.0));
		bar = max(bar, smoothstep(0.60, 0.68, n1 * 0.6 + n2 * 0.5)); c = mix(vec3(0.012), rust * 0.9, bar); ao = mix(0.3, 1.0, bar); rough = 0.95;
	} else if (k == 6) { c = vec3(0.05, 0.055, 0.05); rough = 0.35; }

	if (steel) {
		float run = wall * smoothstep(0.52, 0.74, streak * 0.62 + fine * 0.34 + seam * 0.16);
		c = mix(c, rust * vec3(0.95, 0.70, 0.55), run * mix(0.75, 0.55, inside));
		c = mix(c, vec3(0.018, 0.015, 0.012), wall * smoothstep(0.60, 0.80, fine * 0.7 + n0 * 0.3) * 0.5);
	}
	if (cu.y > 0.02) {                                                  // a plate the diver could weld shows its cracks
		float cr = texture(crack_t, uv * 0.55 + cu.x).r + (n2 - 0.5) * 0.06; float sp = smoothstep(0.75, 0.25, n1 - cu.y * 0.35);
		c = mix(c, vec3(0.004), smoothstep(0.03 + 0.075 * cu.y, 0.0, cr) * sp);
	}

	// growth: a crust of worm tubes, sponge film and shell. Upstream faces and top edges feed best; undersides stay bare.
	float feed = 0.5 - 0.5 * dot(normalize(vec3(n.x, 0.0, n.z) + 1e-4), flow);
	float thick = mix(0.10 + 0.34 * feed * wall + 0.30 * smoothstep(0.2, 0.9, up) - 0.35 * smoothstep(-0.2, -0.8, up), 0.02 + 0.10 * smoothstep(0.3, 0.9, up), inside);
	if (cu.x > 0.0) thick += 0.16 * smoothstep(-0.5, 1.2, fract(tp.y / 2.5) * 2.0 - 1.0) * wall * (1.0 - inside);
	float field = n1 * 0.42 + n2 * 0.27 + n3 * 0.20 + n4 * 0.17; float body = thick + field - 0.80; float crust = smoothstep(0.0, 0.16, body) * (0.55 + 0.45 * smoothstep(0.38, 0.55, n4 + body)) * (k == 2 && !plate ? 0.0 : 1.0);
	float slime = smoothstep(-0.28, 0.05, body) * (1.0 - crust) * (k == 2 && !plate ? 0.0 : 1.0); c = mix(c, vec3(0.050, 0.046, 0.032) * (0.7 + 0.6 * n3), slime * 0.55); rough = mix(rough, 0.92, slime);
	vec3 gc = mix(vec3(0.075, 0.064, 0.047), vec3(0.215, 0.195, 0.155), smoothstep(0.30, 0.75, n3 * 0.5 + n4 * 0.5));
	gc = mix(gc, vec3(0.17, 0.066, 0.042), smoothstep(0.52, 0.70, n0 * 0.5 + n2 * 0.5) * 0.6); gc = mix(gc, vec3(0.20, 0.17, 0.065), smoothstep(0.50, 0.70, texture(noise_t, uv * 0.37 + 0.7).r) * 0.4);
	c = mix(c, gc, crust); rough = mix(rough, 0.97, crust); metal *= 1.0 - crust; nm = mix(nm, (texture(rock_n, uv * 1.6).xy * 2.0 - 1.0) * 1.3, crust); ao *= 1.0 - 0.35 * crust * (1.0 - n3);

	if (inside > 0.5) {                                                // rooms: soot-dark film, mould and a tide line where gas was left
		c *= 0.55 + 0.35 * n1;
		for (int i = 0; i < 3; i++) {
			if (tide_hi[i].w < 0.5 || any(lessThan(tp, tide_lo[i].xyz)) || any(greaterThan(tp, tide_hi[i].xyz))) continue;
			float y = tp.y - tide_lo[i].w + (n2 - 0.5) * 0.05;
			float ring = smoothstep(0.045, 0.0, abs(y)) + 0.6 * smoothstep(0.02, 0.0, abs(y - 0.13)) + 0.5 * smoothstep(0.03, 0.0, abs(y + 0.16));
			float above = smoothstep(0.0, 0.03, y); vec3 paint = mix(c, pow(COLOR.rgb, vec3(2.2)) * 0.42 * (0.7 + 0.5 * n1), k == 0 ? 0.55 : 0.0);
			c = mix(c * 0.6, paint, above);
			float mould = above * smoothstep(0.44, 0.68, n1 * 0.30 + n2 * 0.28 + n3 * 0.20 + n4 * 0.24 + (up < -0.5 ? 0.03 : 0.0)) * (0.55 + 0.45 * smoothstep(0.40, 0.56, n4)); c = mix(c, vec3(0.024, 0.027, 0.019), mould * 0.92);
			float drip = above * wall * smoothstep(0.54, 0.62, fine); c = mix(c, vec3(0.10, 0.06, 0.028), drip * 0.55);
			c = mix(c, vec3(0.045, 0.034, 0.020), clamp(ring, 0.0, 1.0) * 0.85); rough = mix(rough, 0.45, above * 0.6 * n1);
		}
	}
	// silt on whatever faces up, blown thin where the current is strongest
	float silt = smoothstep(0.45, 0.85, up) * smoothstep(0.16, 0.34, n1 * 0.6 + n2 * 0.25 + 0.10 * inside);
	c = mix(c, vec3(0.115, 0.098, 0.076) * (0.75 + 0.5 * n2), silt * 0.93); rough = mix(rough, 0.97, silt); metal *= 1.0 - silt; nm *= 1.0 - 0.6 * silt;

	vec3 bump = normalize(n + (t * nm.x + b * nm.y) * 0.75);
	NORMAL = normalize((VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = c; ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.25; AO = ao; AO_LIGHT_AFFECT = 0.3;
}
