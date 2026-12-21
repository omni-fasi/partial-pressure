shader_type spatial;
// Placement preview: a chalk-line drawing of the part. Also used for the short glow of a fresh weld (heat > 0).
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.5, 0.9, 0.55);
uniform float strength = 1.0;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ln = NORMAL; VERTEX += NORMAL * 0.004; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(VIEW), normalize(NORMAL)), 0.0, 1.0), 2.0);
	float d = (lp.x + lp.y + lp.z) * 7.0; float w = fwidth(d);
	float hatch = smoothstep(0.36 - w, 0.36 + w, abs(fract(d) - 0.5)); hatch = mix(hatch, 0.28, clamp(w * 1.4 - 0.3, 0.0, 1.0));
	float edge = smoothstep(0.08, 0.3, 1.0 - max(abs(ln.x), max(abs(ln.y), abs(ln.z))));
	float pulse = 0.88 + 0.12 * sin(TIME * 5.0);
	ALBEDO = tint * (0.55 + 0.55 * rim + 0.5 * edge);
	ALPHA = clamp((0.20 + 0.20 * hatch + 0.35 * rim + 0.45 * edge) * pulse * strength, 0.0, 0.9);
}
