// Plants and other rooted things. Everything leans with the real tide, so the kelp shows when slack water is coming.
// UV2.x = height along the plant 0..1 (bends), UV2.y = blade weight 0..1 (streams). COLOR.a = glow mask.
// INSTANCE_CUSTOM: random, tint, growth 0..1, height in metres
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 flow = vec3(0.3, 0.0, 0.1);           // current, m/s
uniform float flow_clock = 0.0;                    // runs faster in a strong current
uniform float lean = 0.3;
uniform float wave = 0.08;
uniform float wave_len = 0.55;
uniform float stream = 0.35;                       // blade length that turns downstream, m
uniform float fade_from = 60.0;
uniform float fade_to = 80.0;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float through = 0.5;                       // light through the blade
uniform float rough = 0.6;
uniform float veins = 0.0;
uniform float mottle = 0.3;
uniform float up_light = 0.0;                      // blades take light like a lawn, not like cards
uniform vec3 glow_color : source_color = vec3(0.2, 0.8, 1.0);
uniform float glow_energy = 0.0;
uniform float shy = 0.0;                           // tube worms: pulls the soft part in when something comes close
uniform vec3 visitor = vec3(0.0, 9999.0, 0.0);
varying vec3 tint;
varying float pulse;
varying vec2 weight;
vec3 to_lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz; float h = UV2.x; float b = UV2.y; weight = UV2; vec4 k = INSTANCE_CUSTOM;
	float grow = k.z * smoothstep(fade_to, fade_from, distance(root, CAMERA_POSITION_WORLD));
	vec3 p = VERTEX - root; p *= vec3(mix(1.0, grow, 0.5), grow, mix(1.0, grow, 0.5)) * step(0.001, grow);
	float near = shy * smoothstep(3.4, 1.4, distance(root, visitor) + k.x * 0.6);
	p.xz *= 1.0 - 0.75 * near * b; p.y -= near * b * shy;
	float ph = k.x * 6.2832; float H = k.w * h; float speed = length(flow); vec3 dir = flow / max(speed, 0.001); vec3 side = vec3(-dir.z, 0.0, dir.x);
	float s = min(speed, 1.6);
	vec3 off = dir * lean * s * pow(h, 1.5) * k.w;
	float a = flow_clock - H * wave_len + ph - dot(root, dir) * 0.15;
	off += (dir * sin(a) * 0.7 + side * sin(a * 0.73 + 1.3)) * wave * (0.35 + 0.65 * s) * h * k.w;
	off.y -= dot(off.xz, off.xz) / max(2.0 * H, 0.2);
	vec3 st = dir * s * 0.75 + side * 0.28 * sin(a * 1.9 + H * 3.0) + vec3(0.0, 0.16 * sin(a * 2.3 + H * 2.0) - 0.1, 0.0);
	off += st * stream * b;
	VERTEX = root + p + off * grow;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_light));
	tint = mix(tint_a, tint_b, k.y);
	pulse = 0.45 + 0.55 * sin(TIME * 0.9 + ph + root.x * 0.13 + root.z * 0.09 - h * 2.0);
	pulse += 1.3 * smoothstep(7.0, 1.5, distance(root, visitor));
}
void fragment() {
	vec3 c = to_lin(COLOR.rgb) * tint; float n = texture(noise_tex, UV * vec2(1.7, 0.9) + weight.x * 3.0).r;
	c *= 1.0 + mottle * (n - 0.5) * 2.0;
	if (veins > 0.0) { float v = abs(UV.y - 0.5) * 2.0; c *= 0.82 + 0.3 * smoothstep(0.0, 0.16, v) + 0.12 * sin(UV.x * veins + v * 5.0) * v; }
	if (up_light > 0.0 && !FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = clamp(c, 0.0, 1.0); ROUGHNESS = rough; SPECULAR = 0.3; BACKLIGHT = c * through;
	EMISSION = glow_color * tint * COLOR.a * COLOR.a * glow_energy * max(pulse, 0.05);
}
