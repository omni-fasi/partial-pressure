// What a surviving work lamp looks like across the lane or from the slope: a hard small star and the water it lights around itself.
// Takes over from the near halo as the diver backs away.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth_t : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint : source_color = vec3(1.0);
uniform float reach = 95.0;
instance uniform float power = 0.0;
varying flat float far;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 to = CAMERA_POSITION_WORLD - o; far = length(to); o += to / max(far, 0.1) * 0.7;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * 15.0, INV_VIEW_MATRIX[1] * 15.0, INV_VIEW_MATRIX[2] * 15.0, vec4(o, 1.0));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0; vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_t, SCREEN_UV).r, 1.0);
	float skirt = pow(max(1.0 - d, 0.0), 2.4) * 0.34 * smoothstep(-0.5, 3.0, VERTEX.z - behind.z / behind.w);
	float core = 2.6 * exp(-d * d * 1400.0) + 0.55 * exp(-d * d * 90.0);
	ALBEDO = tint * power; ALPHA = min(1.0, (skirt + core) * exp(-far / reach) * smoothstep(20.0, 48.0, far));
}
