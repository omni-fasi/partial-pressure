shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// The waterline under a pocket of trapped gas, on a flat disc. From below, past the critical angle (48.6 degrees from straight
// up) the water reflects everything: a wobbling silver mirror that shows the cave and the diver's lamp under it. Inside that
// cone you look through into the gas and the domed roof. From above it is a dark, still water surface.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 gas_tint = vec3(0.92, 0.94, 0.9);     // what the gas does to the light through it (vent gas: a little yellow)
uniform float radius = 6.0;                         // fades out towards the disc's rim (the rock hides most of it anyway)

varying vec3 wpos;
varying vec2 lpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX.xz;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	vec2 a = texture(tex_noise, p * 0.11 + vec2(t * 0.011, t * 0.007)).rg - 0.5;
	vec2 b = texture(tex_noise, p * 0.37 - vec2(t * 0.019, -t * 0.013)).ba - 0.5;
	vec2 slope = a * 0.1 + b * 0.05;
	vec3 nw = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 nv = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? nw : -nw, 0.0)).xyz);
	float c = clamp(dot(nv, VIEW), 0.0, 1.0);
	float below = FRONT_FACING ? 0.0 : 1.0;
	// water to gas: total reflection outside the critical cone; gas to water: an ordinary, weak Fresnel
	float tir = below * smoothstep(0.70, 0.62, c);
	float f0 = 0.02;
	float fres = mix(f0 + (1.0 - f0) * pow(1.0 - c, 5.0), 1.0, tir);
	fres = max(fres, below * 0.08);
	// the reflection: the mirrored ray walked through the depth buffer; what it meets is looked up on screen. Where it meets
	// nothing on screen the mirror takes a blurred average of the last place it saw, dimmed: lit rock stays lit, dark stays dark.
	vec3 refl = vec3(0.0002, 0.0003, 0.00035);
	if (fres > 0.05) {
		vec3 r = reflect(-VIEW, nv);
		float tt = 0.25; vec2 last = SCREEN_UV; bool met = false;
		for (int i = 0; i < 14; i++) {
			vec3 q = VERTEX + r * tt;
			vec4 cp = PROJECTION_MATRIX * vec4(q, 1.0);
			if (cp.w <= 0.0) break;
			vec2 ruv = cp.xy / cp.w * 0.5 + 0.5;
			if (ruv.x < 0.0 || ruv.x > 1.0 || ruv.y < 0.0 || ruv.y > 1.0) { last = clamp(ruv, vec2(0.0), vec2(1.0)); break; }
			last = ruv;
			float d = textureLod(depth_tex, ruv, 0.0).r;
			vec4 sv = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, d, 1.0);
			float sz = sv.z / sv.w;
			if (q.z < sz && q.z > sz - 0.35 * tt - 0.5) {
				float edge = smoothstep(0.0, 0.1, ruv.x) * smoothstep(1.0, 0.9, ruv.x) * smoothstep(0.0, 0.1, ruv.y) * smoothstep(1.0, 0.9, ruv.y);
				refl += mix(textureLod(screen_tex, ruv, 5.0).rgb * 0.45, textureLod(screen_tex, ruv, 1.0).rgb, edge); met = true;
				break;
			}
			tt *= 1.33;
		}
		if (!met) refl += textureLod(screen_tex, mix(last, SCREEN_UV, 0.35), 5.0).rgb * 0.45;
	}
	vec3 thru = textureLod(screen_tex, SCREEN_UV + slope * 0.06, 0.0).rgb * gas_tint;
	vec3 col = mix(thru, refl * (below > 0.5 ? 1.1 : 0.9), fres);
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ROUGHNESS = 0.04;
	SPECULAR = 0.5;
	NORMAL = nv;
	float rim = 1.0 - smoothstep(radius * 0.8, radius, length(lpos));
	ALPHA = rim;
}
