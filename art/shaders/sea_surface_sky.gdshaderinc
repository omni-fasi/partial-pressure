// The sky as a function of direction: seen from a boat, and through Snell's window from below.
uniform vec3 sky_top = vec3(0.16, 0.34, 0.62);
uniform vec3 sky_hor = vec3(0.62, 0.74, 0.82);
uniform vec3 sky_sun = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);        // towards the sun, in air
uniform float night = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

vec3 sky_col(vec3 dir, float cloud_time, float overcast) {
	float up = max(dir.y, 0.0);
	vec3 c = mix(sky_hor, sky_top, pow(up, 0.45));
	float s = max(dot(dir, sun_dir), 0.0);
	c += sky_sun * (pow(s, 6.0) * 0.12 + pow(s, 90.0) * 0.5) * (1.0 - overcast * 0.85);
	vec3 disc = sky_sun * smoothstep(0.9994, 0.9998, s) * 14.0;
	if (night > 0.01 && dir.y > 0.0) {
		vec2 g = dir.xz / (1.0 + dir.y) * 210.0;
		float h = hash12(floor(g));
		disc += vec3(0.8, 0.9, 1.0) * step(0.985, h) * smoothstep(0.35, 0.0, length(fract(g) - 0.5)) * night * fract(h * 77.0) * 0.5;
	}
	vec2 q = dir.xz / (up + 0.12) * 0.11;
	float n = textureLod(noise_tex, q + cloud_time * vec2(0.0016, 0.0007), 0.0).r * 0.62 + textureLod(noise_tex, q * 2.7 - cloud_time * vec2(0.0011, 0.0019), 0.0).r * 0.38;
	float cover = smoothstep(mix(0.54, 0.22, overcast), mix(0.78, 0.6, overcast), n) * smoothstep(0.0, 0.16, dir.y);
	vec3 cloud = mix(sky_hor * 1.05 + sky_sun * 0.12 * pow(s, 3.0), sky_hor * mix(0.75, 0.42, overcast), smoothstep(0.55, 0.95, n));
	return mix(c + disc, cloud, cover);
}
