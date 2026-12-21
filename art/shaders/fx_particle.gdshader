// Particles of art/fx.gd. One shader, four looks: soft puff, bubble, spark streak, droplet streak.
// Per-particle data comes from the spawner: COLOR.rgb = tint, COLOR.a = size factor; the age is INSTANCE_CUSTOM.y (0..1).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert;

uniform int style = 0;                    // 0 puff, 1 bubble, 2 spark, 3 streak
uniform float size = 0.2;                 // metres at COLOR.a = 1
uniform float grow = 1.0;                 // size at the end of life relative to the start
uniform float alpha = 0.5;
uniform float fade_in = 0.08;
uniform float fade_out = 0.5;             // share of the life spent fading away
uniform float soft = 0.6;                 // metres over which it melts into surfaces
uniform float floor_light = 0.05;         // never quite black, but nowhere near glowing
uniform float spin = 1.0;
uniform float stretch = 6.0;              // streak length in widths
uniform float wobble = 0.0;
uniform float hard = 0.45;                // edge of a puff: low = soft cloud, high = foam
uniform float near_fade = 0.35;
uniform float surface_y = 0.0;            // bubbles end at the sea surface
uniform bool cull_surface = false;
uniform float fog_k = 0.03;               // loss per metre in the haze of the water
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec4 v_col;
varying float v_age;
varying float v_seed;
varying float v_top;

float h11(float p) { return fract(sin(p * 12.9898) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float seed = h11(float(INSTANCE_ID) + 0.5);
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = size * COLOR.a * mix(0.7, 1.3, seed) * mix(1.0, grow, sqrt(age));
	if (wobble > 0.0) { c += vec3(sin(TIME * 3.1 + seed * 50.0), 0.0, cos(TIME * 2.4 + seed * 37.0)) * wobble * (0.25 + age) * (0.5 + seed); }
	v_col = vec4(COLOR.rgb, 1.0); v_age = age; v_seed = seed; v_top = cull_surface ? 1.0 - smoothstep(surface_y - 0.3, surface_y, c.y) : 1.0;
	if (style < 2) {
		float a = style == 0 ? seed * 6.2832 + age * spin * (seed - 0.5) * 3.0 : 0.0;
		vec3 r = INV_VIEW_MATRIX[0].xyz, u = INV_VIEW_MATRIX[1].xyz;
		vec3 r2 = r * cos(a) + u * sin(a), u2 = -r * sin(a) + u * cos(a);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r2 * s, 0.0), vec4(u2 * s, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * s, 0.0), vec4(c, 1.0));
	} else {
		vec3 y = MODEL_MATRIX[1].xyz; y = length(y) > 1e-4 ? normalize(y) : vec3(0.0, 1.0, 0.0);
		vec3 vd = normalize(c - INV_VIEW_MATRIX[3].xyz);
		vec3 x = cross(y, vd); x = length(x) > 1e-4 ? normalize(x) : INV_VIEW_MATRIX[0].xyz;
		vec3 z = cross(x, y);
		float len = s * stretch;
		c -= y * len * 0.5;                                     // the head sits on the particle, the tail trails behind it
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x * s, 0.0), vec4(y * len, 0.0), vec4(z, 0.0), vec4(c, 1.0));
	}
}

// Lamps and the sun light a puff softly: no dark side, and each light is squeezed so that a lamp a metre away cannot turn smoke into a white disc.
void light() {
	vec3 c = LIGHT_COLOR / PI * ATTENUATION;
	if (style == 1) {
		vec3 h = normalize(LIGHT + VIEW);
		float sp = pow(max(dot(NORMAL, h), 0.0), 90.0) * 1.6;
		vec3 q = c * sp; SPECULAR_LIGHT += q / (1.0 + q);
		c *= max(dot(NORMAL, LIGHT), 0.0) * 0.4;
	} else {
		c *= dot(NORMAL, LIGHT) * 0.4 + 0.6;
	}
	DIFFUSE_LIGHT += c / (1.0 + c * 1.5);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	float life = smoothstep(0.0, max(fade_in, 0.001), v_age) * (1.0 - smoothstep(1.0 - fade_out, 1.0, v_age));
	float a = 0.0;
	vec3 emit = vec3(0.0);
	if (style == 0) {
		float n = vnoise(q * 2.3 + v_seed * 31.0 + v_age * 0.8) * 0.65 + vnoise(q * 5.1 - v_seed * 17.0) * 0.35;
		a = 1.0 - smoothstep(hard, 1.0, d + (n - 0.5) * 0.75);
		a *= a * (1.0 - smoothstep(0.7, 1.0, d));                 // the noise must never reach the quad's edge
		NORMAL = normalize(vec3(q.x, -q.y, sqrt(max(1.0 - min(d * d, 1.0), 0.04))));
		ALBEDO = v_col.rgb * (0.82 + 0.36 * n) * 0.7;
		ROUGHNESS = 1.0; SPECULAR = 0.0;
		emit = ALBEDO * floor_light;
	} else if (style == 1) {
		float ring = smoothstep(0.58, 0.96, d) * (1.0 - smoothstep(0.96, 1.0, d));
		float spec = smoothstep(0.30, 0.02, length(q - vec2(-0.40, -0.40)));
		a = (ring * 0.42 + 0.04 + spec * 0.5) * (1.0 - smoothstep(0.98, 1.0, d));
		NORMAL = normalize(vec3(q.x, -q.y, sqrt(max(1.0 - min(d * d, 1.0), 0.04))));
		ALBEDO = v_col.rgb; ROUGHNESS = 0.08; SPECULAR = 0.9;
		emit = v_col.rgb * (floor_light * (0.4 + ring) + spec * 0.05);
	} else {
		float w = 1.0 - smoothstep(0.0, 1.0, abs(q.x));
		float t = UV.y;                                              // 0 head .. 1 tail
		a = w * w * pow(1.0 - t, style == 2 ? 1.2 : 0.8) * smoothstep(0.0, 0.04, t + 0.04);
		if (style == 2) {
			float heat = pow(1.0 - t, 3.0) * (1.0 - v_age * 0.7);
			vec3 hot = mix(vec3(1.0, 0.30, 0.05), vec3(1.0, 0.86, 0.55), heat);
			emit = hot * mix(5.0, 1.2, v_age) * v_col.rgb;
			ALBEDO = vec3(0.0);
		} else {
			NORMAL = vec3(0.0, 0.0, 1.0);
			ALBEDO = v_col.rgb; ROUGHNESS = 0.3; SPECULAR = 0.5;
			emit = v_col.rgb * floor_light;
		}
	}
	float dist = length(VERTEX);
	float sd = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 sp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, sd, 1.0);
	float gap = (-sp.z / sp.w) - (-VERTEX.z);
	float k = clamp(gap / soft, 0.0, 1.0) * smoothstep(0.04, near_fade, dist) * exp(-fog_k * dist) * v_top;
	ALPHA = clamp(a * alpha * life * k, 0.0, 1.0);
	EMISSION = emit * (style == 2 ? 1.0 : k);
}
