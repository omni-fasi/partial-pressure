shader_type spatial;
// Water lying in a room or standing in an open floor. The sea pass (world/sea_env.gd) already draws murk, Fresnel and mirror for
// rooms, so with `detail` = 1 only the living parts are added: moving glints, scum at the walls, foam while water rushes in.
// With `detail` = 0 (no sea pass) it is a complete surface seen from above and below.
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_t : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_t : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float detail = 0.0;
instance uniform float rough_water = 0.0;    // 0 calm .. 1 flooding
varying vec3 wp;
varying float shore;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = COLOR.r;                         // 1 along walls
	float a = 0.008 + 0.05 * rough_water;
	VERTEX.y += a * (sin(wp.x * 2.6 + TIME * 1.7) + sin(wp.z * 3.1 - TIME * 1.4) + 0.6 * sin((wp.x + wp.z) * 4.3 + TIME * 2.9)) * 0.5;
}
void fragment() {
	vec2 p = wp.xz; float sp = 1.0 + 2.5 * rough_water;
	float a = texture(noise_t, p * 0.33 + TIME * vec2(0.021, 0.013) * sp).r; float b = texture(noise_t, p.yx * 0.57 - TIME * vec2(0.017, 0.026) * sp).r;
	float a2 = texture(noise_t, p * 0.33 + TIME * vec2(0.021, 0.013) * sp + vec2(0.03, 0.0)).r; float b2 = texture(noise_t, p.yx * 0.57 - TIME * vec2(0.017, 0.026) * sp + vec2(0.03, 0.0)).r;
	vec3 n = normalize(vec3((a - a2) * 3.4, 1.0, (b - b2) * 3.4) + vec3(0.0001));
	bool above = CAMERA_POSITION_WORLD.y > wp.y;
	vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); if (!above) { nv = -nv; }
	float cs = clamp(dot(normalize(VIEW), nv), 0.0, 1.0);
	float foam_n = texture(noise_t, p * 1.7 + n.xz * 0.3 + TIME * 0.02 * sp).r;
	float scum = smoothstep(0.66, 0.98, shore + (foam_n - 0.5) * 0.5) * 0.30;
	float foam = clamp(scum + rough_water * smoothstep(0.50, 0.68, foam_n + shore * 0.12) * 0.8, 0.0, 0.9);
	vec3 foam_c = vec3(0.50, 0.52, 0.46);
	NORMAL = nv; ROUGHNESS = 0.05; SPECULAR = 0.6;
	if (detail > 0.5) {
		ALBEDO = mix(vec3(0.02, 0.05, 0.05), foam_c, foam); ALPHA = clamp(foam + 0.05, 0.0, 0.9); ROUGHNESS = mix(0.06, 0.8, foam);
	} else {
		float f = 0.03 + 0.97 * pow(1.0 - cs, 5.0);
		vec2 uv = SCREEN_UV + nv.xy * 0.035;
		float d = texture(depth_t, uv).r; vec4 q = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d, 1.0); float back = -q.z / q.w; float here = -VERTEX.z;
		if (back < here) { uv = SCREEN_UV; d = texture(depth_t, uv).r; q = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d, 1.0); back = -q.z / q.w; }
		vec3 seen = textureLod(screen_t, uv, 0.0).rgb;
		vec3 c;
		if (above) {
			float len = clamp(back - here, 0.0, 30.0);
			vec3 t = exp(-vec3(0.55, 0.22, 0.20) * len);
			c = seen * t + vec3(0.010, 0.050, 0.055) * (1.0 - t); c = mix(c, vec3(0.10, 0.12, 0.115), f * 0.8);
		} else {
			float tir = 1.0 - smoothstep(0.62, 0.72, cs);       // past the critical angle the underside is a mirror
			c = mix(seen * vec3(0.8, 0.95, 0.95), vec3(0.014, 0.055, 0.06), clamp(max(tir, f), 0.0, 1.0));
		}
		EMISSION = c * (1.0 - foam); ALBEDO = foam_c * foam; ALPHA = 1.0;
	}
}
