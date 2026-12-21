// A soft halo around a living light: water scatters it. Always faces the camera.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 glow_color : source_color = vec3(0.4, 0.9, 1.0);
uniform float haze = 0.075;
instance uniform float power = 1.0;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0; float a = pow(max(1.0 - d, 0.0), 2.6) + 1.6 * pow(max(1.0 - d * 3.2, 0.0), 2.0);
	ALBEDO = glow_color * power; ALPHA = clamp(a, 0.0, 1.0) * min(power, 1.0) * exp(-haze * length(VERTEX)) * smoothstep(0.4, 1.6, length(VERTEX));
}
