// Murk between the buildings, seen from the slope: one soft low bank behind each hull, so its shape stands dark against it and the
// one behind stands paler. Fades out as a diver comes near. Like sky.gdshader it does its own dimming.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_t : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 cold : source_color = vec3(0.16, 0.42, 0.44);
uniform vec3 warm : source_color = vec3(0.90, 0.58, 0.32);
uniform vec3 ember : source_color = vec3(0.75, 0.24, 0.10);
uniform float reach = 120.0;
instance uniform float power = 0.0;           // warm, how much of the town has light
instance uniform float idle = 0.0;
varying flat vec4 own;                        // noise offset, strength, share of vent glow, -
varying flat float far;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 away = o - CAMERA_POSITION_WORLD; far = length(away); away.y = 0.0; own = INSTANCE_CUSTOM;
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0); o += normalize(away + 1e-3) * 9.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size.x, vec4(0.0, size.y, 0.0, 0.0), INV_VIEW_MATRIX[2], vec4(o, 1.0));
}
void fragment() {
	vec2 c = (UV - 0.5) * 2.0; float d = clamp(length(c), 0.0, 1.0); float a = exp(-2.4 * d * d) * (1.0 - d * d);
	a *= 0.45 + 1.1 * texture(noise_t, UV * vec2(0.5, 0.28) + own.x + vec2(TIME * 0.0022, 0.0)).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_t, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.0, 5.0, VERTEX.z - behind.z / behind.w);                     // no hard line where it meets the silt
	ALBEDO = warm * power + mix(cold, ember, own.z * 0.6) * idle;
	ALPHA = a * own.y * exp(-far / reach) * smoothstep(24.0, 50.0, far);
}
