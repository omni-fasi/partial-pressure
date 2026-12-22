// The water behind Haldane, seen from outside: a faint cold bloom that never quite goes (bacteria over the leaking wells, the
// vents beyond), and a dirty warm stain when lamps burn. It hangs beyond the town from wherever it is looked at, so hulls and
// rigging stand black against it. It does its own dimming: the sea's fog would swallow it long before a glow this size is gone.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_t : repeat_enable, filter_linear_mipmap;
uniform vec3 cold : source_color = vec3(0.16, 0.42, 0.44);
uniform vec3 warm : source_color = vec3(0.90, 0.58, 0.32);
uniform vec3 ember : source_color = vec3(0.75, 0.24, 0.10);
uniform float reach = 135.0;
instance uniform float power = 0.0;           // warm, how much of the town has light
instance uniform float idle = 0.0;            // cold
instance uniform float heat = 0.0;            // share of vent glow in the cold bloom
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); vec3 o = MODEL_MATRIX[3].xyz; vec3 away = o - CAMERA_POSITION_WORLD; away.y = 0.0;
	o += normalize(away + 1e-3) * 46.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s * 0.62, INV_VIEW_MATRIX[2] * s, vec4(o, 1.0));
}
void fragment() {
	float d = clamp(length(UV - 0.5) * 2.0, 0.0, 1.0); float a = exp(-3.6 * d * d) * (1.0 - d * d); float far = length(VERTEX);
	float m = 0.72 + 0.56 * texture(noise_t, UV * 0.6 + vec2(TIME * 0.0016, 0.0)).r;
	ALBEDO = warm * power + mix(cold, ember, heat * (1.0 - UV.y * 0.4)) * idle;
	ALPHA = a * m * exp(-far / reach);
}
