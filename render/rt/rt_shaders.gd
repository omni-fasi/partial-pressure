extends RefCounted
## GLSL for the ray-traced reflections. Compiled at runtime through RenderingDevice (glslang), so no .glsl import step.
##
## Frame order (render/rt/rt_effect.gd):
##   TRACE      ray generation at half resolution: one reflection ray per glossy pixel, glass in front of it, the metal and colour of the pixel itself
##   TEMPORAL   reprojection with the engine's motion vectors, neighbourhood clamp, per-roughness history length
##   SPATIAL    one edge-aware 3x3 pass whose step grows with roughness
##   COMPOSITE  full resolution: joint bilateral upsample, Fresnel with roughness, replaces the probe/sky part of the specular
##   GLASS      after the transparent pass: adds the reflection on window glass in front of everything
##
## Shared UBO "Params" (std140, 464 bytes), written by rt_effect.gd:_write_params().

const PARAMS := """
layout(set = 0, binding = 1, std140) uniform Params {
	mat4 inv_proj;            // clip (Vulkan, reversed z) -> view
	mat4 view_to_world;
	mat4 world_to_clip;
	mat4 prev_world_to_clip;
	vec4 cam;                 // xyz camera position, w frame number
	vec4 size;                // full w h, half w h
	vec4 ext;                 // water attenuation per metre, w: the camera is in water (0..1)
	vec4 tint;                // what the water scatters back, w: the camera is in a dry room (0..1)
	vec4 kd;                  // daylight lost per metre of depth, w: sea surface y
	vec4 down;                // daylight at the surface, w: ray length outside
	vec4 glow;                // deep water glow, w: ray length in rooms
	vec4 room;                // ambient light of the camera's room (linear), w: lamp count
	vec4 sun_dir;             // towards the sun, w: 1 when it lights anything
	vec4 sun_col;             // linear colour * energy, w: shadow ray length
	vec4 knobs;               // x roughness cut, y luminance clamp, z glass f0, w glass on
	vec4 knobs2;              // x debug view, y how much of the engine's indirect specular is replaced, z history scale, w engine SSR (1 half, 2 full)
	vec4 misc;                // x: the engine's motion vectors are there (TAA / FSR2), else the camera alone reprojects
} P;
"""

const AMBIENT := """
vec3 ambient_at(vec3 p) {
	vec3 here = P.down.xyz * exp(P.kd.xyz * min(p.y - P.kd.w, 0.0));
	vec3 sea = here * vec3(0.28, 0.44, 0.50) + vec3(0.0009, 0.0021, 0.0028);
	return mix(sea, P.room.xyz, P.tint.w);
}
"""

const LAMPS := """
struct Lamp { vec4 pos; vec4 col; vec4 dir; vec4 att; };   // pos.w range; col.w specular amount; dir.w cos(cone) or -2; att.x decay, att.y cone exponent
layout(set = 0, binding = 11, std430) readonly buffer Lamps { Lamp l[]; } lamps;
"""

const HIT := """
struct Hit {
	vec3 n; float t;          // t < 0: nothing was hit
	vec3 albedo; float rough;
	vec3 emission; float metal;
};
"""

const RAYGEN := """#version 460
#extension GL_EXT_ray_tracing : require
""" + HIT + """
layout(location = 0) rayPayloadEXT Hit hit;
layout(set = 0, binding = 0) uniform accelerationStructureEXT tlas;
""" + PARAMS + """
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(set = 0, binding = 3) uniform sampler2D normal_tex;
layout(set = 0, binding = 4) uniform sampler2D color_tex;
layout(set = 0, binding = 5, rg16f) uniform restrict writeonly image2D out_metal;
layout(set = 0, binding = 6, rgba16f) uniform restrict writeonly image2D out_trace;
layout(set = 0, binding = 7, rgba16f) uniform restrict writeonly image2D out_aux;
layout(set = 0, binding = 8, rgba16f) uniform restrict writeonly image2D out_guide;
layout(set = 0, binding = 9, rgba16f) uniform restrict writeonly image2D out_glass;
""" + AMBIENT + LAMPS + """
const float PI = 3.14159265;
const uint SOLID = 0x01u;
const uint GLASS = 0x02u;

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 view_pos(vec2 uv, float d) { vec4 p = P.inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0); return p.xyz / p.w; }
float rough_of(float w) { if (w > 0.5) { w = 1.0 - w; } return w / (127.0 / 255.0); }
vec2 oct_enc(vec3 n) {
	n /= abs(n.x) + abs(n.y) + abs(n.z);
	vec2 o = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	return o;
}
uint pcg(uint v) { uint s = v * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
vec2 rand2(uvec2 p, uint f) {
	uint a = pcg(p.x + pcg(p.y + pcg(f)));
	uint b = pcg(a);
	return vec2(float(a & 0xFFFFFFu), float(b & 0xFFFFFFu)) / 16777216.0;
}
// Visible GGX normals (Heitz 2018). ve: view direction in tangent space. u.x is shrunk by the caller to trim the lobe's tail.
vec3 sample_vndf(vec3 ve, float a, vec2 u) {
	vec3 vh = normalize(vec3(a * ve.x, a * ve.y, ve.z));
	float l2 = vh.x * vh.x + vh.y * vh.y;
	vec3 t1 = l2 > 0.0 ? vec3(-vh.y, vh.x, 0.0) * inversesqrt(l2) : vec3(1.0, 0.0, 0.0);
	vec3 t2 = cross(vh, t1);
	float r = sqrt(u.x);
	float phi = 2.0 * PI * u.y;
	float p1 = r * cos(phi);
	float p2 = r * sin(phi);
	float s = 0.5 * (1.0 + vh.z);
	p2 = (1.0 - s) * sqrt(max(1.0 - p1 * p1, 0.0)) + s * p2;
	vec3 nh = p1 * t1 + p2 * t2 + sqrt(max(0.0, 1.0 - p1 * p1 - p2 * p2)) * vh;
	return normalize(vec3(a * nh.x, a * nh.y, max(nh.z, 1e-4)));
}

// The water between two points: what is lost and what the water itself scatters in (same model as the sea pass).
void water(vec3 ro, vec3 rd, float l, inout vec3 T, inout vec3 S) {
	vec3 k = max(P.ext.xyz - P.kd.xyz * rd.y, P.ext.xyz * 0.45);
	vec3 L = P.down.xyz * exp(P.kd.xyz * min(ro.y - P.kd.w, 0.0));
	vec3 e = exp(-P.ext.xyz * l);
	S += T * (P.tint.xyz * L * P.ext.xyz * (1.0 - exp(-k * l)) / k + P.glow.xyz * (1.0 - e));
	T *= e;
}


float visible(vec3 o, vec3 d, float tmax) {
	hit.t = 1.0;
	traceRayEXT(tlas, gl_RayFlagsOpaqueEXT | gl_RayFlagsTerminateOnFirstHitEXT | gl_RayFlagsSkipClosestHitShaderEXT, SOLID, 0, 0, 0, o, 0.02, d, max(tmax, 0.03), 0);
	return hit.t < 0.0 ? 1.0 : 0.0;
}

// Light at a point the camera cannot see: ambient for its depth (or the room), the strongest lamps with a shadow ray each, the sun.
vec3 shade(vec3 p, Hit h, int rays) {
	vec3 n = h.n;
	vec3 light = ambient_at(p);
	vec3 o = p + n * 0.03;
	int count = min(int(P.room.w), 8);
	vec4 got[8];                                             // light, distance; no unshadowed light, it would leak through walls
	float weight[8];
	for (int i = 0; i < count; i++) {
		weight[i] = 0.0;
		Lamp L = lamps.l[i];
		vec3 tl = L.pos.xyz - p;
		float d = length(tl);
		if (d >= L.pos.w || d < 1e-3) { continue; }
		tl /= d;
		float ndl = dot(n, tl);
		if (ndl <= 0.0) { continue; }
		float nd = d / L.pos.w; nd *= nd; nd *= nd; nd = max(1.0 - nd, 0.0); nd *= nd;
		float a = nd * pow(max(d, 1e-4), -L.att.x);
		if (L.dir.w > -1.5) {
			float rim = max(1e-4, (1.0 - dot(-tl, L.dir.xyz)) / max(1.0 - L.dir.w, 1e-4));
			a *= max(0.0, 1.0 - pow(rim, L.att.y));
		}
		vec3 c = L.col.rgb * (a * ndl) * mix(vec3(1.0), exp(-P.ext.xyz * d), P.ext.w);
		got[i] = vec4(c, d);
		weight[i] = lum(c);
	}
	for (int k = 0; k < rays; k++) {
		int best = -1;
		float bw = 0.04 * lum(light) + 1e-4;                 // weaker lamps would not be seen
		for (int i = 0; i < count; i++) { if (weight[i] > bw) { bw = weight[i]; best = i; } }
		if (best < 0) { break; }
		weight[best] = 0.0;
		vec3 tl = (lamps.l[best].pos.xyz - p) / got[best].w;
		light += got[best].rgb * visible(o, tl, got[best].w - 0.08);
	}
	if (P.sun_dir.w > 0.0) {
		float ndl = dot(n, P.sun_dir.xyz);
		if (ndl > 0.0) { light += P.sun_col.rgb * ndl * visible(o, P.sun_dir.xyz, P.sun_col.w); }
	}
	return h.albedo * (1.0 - 0.75 * h.metal) * light + h.emission;
}

// The lit surface as the camera sees it, when the hit point is on screen and not hidden. Returns how much of it to trust.
float from_screen(vec3 hp, out vec3 L) {
	L = vec3(0.0);
	vec4 c = P.world_to_clip * vec4(hp, 1.0);
	if (c.w <= 0.05) { return 0.0; }
	vec2 suv = c.xy / c.w * 0.5 + 0.5;
	vec2 edge = min(suv, 1.0 - suv);
	float f = clamp(min(edge.x, edge.y) * 20.0, 0.0, 1.0);
	if (f <= 0.0) { return 0.0; }
	ivec2 sq = clamp(ivec2(suv * P.size.xy), ivec2(0), ivec2(P.size.xy) - 1);
	float sd = texelFetch(depth_tex, sq, 0).r;
	if (sd <= 0.0) { return 0.0; }
	float sz = -view_pos(suv, sd).z;
	if (abs(sz - c.w) > 0.025 * c.w + 0.04) { return 0.0; }
	L = texelFetch(color_tex, sq, 0).rgb;
	return f;
}

// One reflection ray. rgb: light arriving along it, a: how far the engine's probe/sky term should give way. hd: distance.
vec4 reflect_ray(vec3 o, vec3 rd, float len, int rays, out float hd) {
	float wet = P.ext.w;
	hit.t = -1.0;
	// from inside a room a pane ends the ray: behind it is the sea, which the picture shows through its haze only
	traceRayEXT(tlas, gl_RayFlagsOpaqueEXT, P.tint.w > 0.5 ? SOLID | GLASS : SOLID, 0, 0, 0, o, 0.01, rd, len, 0);
	vec3 T = vec3(1.0);
	vec3 S = vec3(0.0);
	if (hit.t < 0.0) {
		hd = len;
		water(o, rd, 400.0, T, S);                          // open water all the way: the colour of the sea in that direction
		return vec4(S * wet, wet * (1.0 - P.tint.w));       // in air and in rooms the probes and the sky answer
	}
	Hit h = hit;
	hd = h.t;
	if (h.rough < 0.0) {
		water(o + rd * h.t, rd, 400.0, T, S);
		return vec4(S, 1.0);
	}
	vec3 hp = o + rd * h.t;
	vec3 seen;
	float f = from_screen(hp, seen);
	vec3 L = seen;
	if (f < 1.0) { L = mix(shade(hp, h, rays), seen, f); }
	water(o, rd, h.t, T, S);
	T = mix(vec3(1.0), T, wet);
	return vec4(L * T + S * wet, 1.0);
}

vec3 clamp_lum(vec3 c, float m) { float l = lum(c); return l > m ? c * (m / l) : c; }

void main() {
	ivec2 hpix = ivec2(gl_LaunchIDEXT.xy);
	ivec2 full = ivec2(P.size.xy);
	ivec2 q = min(hpix * 2, full - 1);
	vec2 uv = (vec2(q) + 0.5) / P.size.xy;
	float d = texelFetch(depth_tex, q, 0).r;
	vec3 cam = P.cam.xyz;
	vec3 vdir = normalize(mat3(P.view_to_world) * view_pos(uv, 1.0));
	vec3 vp = d > 0.0 ? view_pos(uv, d) : vec3(0.0, 0.0, -1e5);
	float dist = length(vp);
	float wet = P.ext.w;
	float len = mix(P.down.w, P.glow.w, P.tint.w);

	// window glass in front of whatever is behind it (few panes: a cheap ray)
	vec4 glass = vec4(0.0);
	float slack = 0.04 + dist * 0.01;
	if (P.knobs.w > 0.5) {
		hit.t = -1.0;
		traceRayEXT(tlas, gl_RayFlagsOpaqueEXT, GLASS, 0, 0, 0, cam, 0.05, vdir, clamp(dist - 0.02, 0.06, 60.0), 0);
		if (hit.t > 0.0) {
			Hit g = hit;
			vec3 gp = cam + vdir * g.t;
			float hd;
			vec4 r = reflect_ray(gp + g.n * 0.01, reflect(vdir, g.n), len, 2, hd);
			float c = clamp(1.0 - dot(-vdir, g.n), 0.0, 1.0);
			float c2 = c * c;
			float fr = P.knobs.z + (1.0 - P.knobs.z) * c2 * c2 * c;
			vec3 seen = mix(vec3(1.0), exp(-P.ext.xyz * g.t), wet);
			// the pane's own shader already mirrors its probe, a blurred average of the room: add only what stands out from that
			float lr = lum(r.rgb);
			vec3 more = r.rgb * (r.a * max(lr - lum(ambient_at(gp)), 0.0) / max(lr, 1e-4));
			glass = vec4(clamp_lum(more, P.knobs.y) * fr * seen, g.t);
		}
	}
	imageStore(out_glass, hpix, glass);

	if (d <= 0.0) {
		imageStore(out_trace, hpix, vec4(0.0));
		imageStore(out_aux, hpix, vec4(0.0));
		imageStore(out_metal, hpix, vec4(0.0));                // every way out writes it: what is left unwritten is old graphics memory, seen as glowing specks
		imageStore(out_guide, hpix, vec4(0.0));
		return;
	}
	vec4 nr = texelFetch(normal_tex, q, 0);
	vec3 n = normalize(mat3(P.view_to_world) * normalize(nr.xyz * 2.0 - 1.0));
	float rough = rough_of(nr.w);
	vec3 p = (P.view_to_world * vec4(vp, 1.0)).xyz;
	float lin = -vp.z;
	imageStore(out_guide, hpix, vec4(oct_enc(n), lin, rough));
	float cut = P.knobs.x;
	if (P.knobs2.x > 1.5) {                                  // debug 2: why a pixel has no reflection
		vec3 st = vec3(0.0);
		if (rough >= cut) { st = vec3(0.0, 0.0, 0.3 + 0.7 * min(rough, 1.0)); }
		else if (dot(n, -vdir) <= 0.0) { st = vec3(1.0, 0.0, 1.0); }
		else {
			hit.t = -3.0;
			traceRayEXT(tlas, gl_RayFlagsOpaqueEXT, SOLID, 0, 0, 0, p + n * 0.02, 0.01, reflect(vdir, n), 60.0, 0);
			st = hit.t > 0.0 ? vec3(0.0, 1.0, 0.0) * (0.3 + 0.7 * exp(-hit.t * 0.2)) : (hit.t > -2.5 ? vec3(1.0, 0.0, 0.0) : vec3(1.0, 1.0, 0.0));
		}
		if (P.knobs2.x > 2.5) { st = n * 0.5 + 0.5; }                         // 3: world normal
		if (P.knobs2.x > 3.5) { st = fract(p); }                              // 4: world position
		if (P.knobs2.x > 4.5) { st = vdir * 0.5 + 0.5; }                      // 5: view ray
		imageStore(out_trace, hpix, vec4(st, 1.0));
		imageStore(out_aux, hpix, vec4(0.0, 0.0, 0.0, 1.0));
		return;
	}
	if (rough >= cut || dot(n, -vdir) <= 0.0) {
		imageStore(out_trace, hpix, vec4(0.0));
		imageStore(out_aux, hpix, vec4(0.0));
		imageStore(out_metal, hpix, vec4(0.0));
		return;
	}
	// half of the glossy (not mirror-like) pixels rest every other frame, in a checkerboard: the history carries them
	if (rough > 0.2 && P.knobs2.z > 0.0 && ((hpix.x + hpix.y + int(P.cam.w)) & 1) == 1) {
		imageStore(out_trace, hpix, vec4(0.0, 0.0, 0.0, -1.0));
		imageStore(out_aux, hpix, vec4(0.0));
		imageStore(out_metal, hpix, vec4(-1.0));
		return;
	}
	// metal and its colour are in no engine buffer: a very short ray along the view finds what this pixel shows
	hit.t = -1.0;
	traceRayEXT(tlas, gl_RayFlagsOpaqueEXT, SOLID, 0, 0, 0, cam, max(dist - slack, 0.01), vdir, dist + slack, 0);
	if (hit.t < 0.0) {                                       // not a surface the rays know (a creature, a plant, water): leave it alone
		imageStore(out_trace, hpix, vec4(0.0));
		imageStore(out_aux, hpix, vec4(0.0));
		imageStore(out_metal, hpix, vec4(0.0));
		return;
	}
	vec3 albedo = hit.albedo;
	if (hit.metal < 0.1) { cut *= 0.72; }                    // dull paint gives back a few per cent, spread wide: probes and SSR do that well
	if (rough >= cut) {
		imageStore(out_trace, hpix, vec4(0.0));
		imageStore(out_aux, hpix, vec4(0.0));
		imageStore(out_metal, hpix, vec4(0.0));
		return;
	}
	// metal shows its grain only through its reflection: keep the mean brightness around, the composite puts the grain back
	float metal = hit.metal;
	float mean = 0.0;
	if (metal > 0.1) {
		float w = 0.0;
		for (int i = 0; i < 12; i++) {
			float r = 1.5 + float(i) * 0.75;
			float ph = float(i) * 2.39996;
			ivec2 s = clamp(q + ivec2(round(vec2(cos(ph), sin(ph)) * r)), ivec2(0), full - 1);
			float sz = -view_pos(uv, texelFetch(depth_tex, s, 0).r).z;
			if (abs(sz - lin) > 0.02 * lin + 0.01) { continue; }
			mean += lum(texelFetch(color_tex, s, 0).rgb); w += 1.0;
		}
		mean /= max(w, 1.0);
	}
	imageStore(out_metal, hpix, vec4(metal, mean, 0.0, 0.0));
	float a = rough * rough;
	vec3 rd = reflect(vdir, n);
	if (a > 0.002) {
		vec3 up = abs(n.z) < 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 tx = normalize(cross(up, n));
		vec3 ty = cross(n, tx);
		vec3 v = -vdir;
		vec3 ve = vec3(dot(v, tx), dot(v, ty), dot(v, n));
		vec2 u = rand2(uvec2(hpix), uint(P.cam.w));
		vec3 hn = sample_vndf(ve, a, vec2(u.x * 0.7, u.y));       // the far tail of the lobe only adds noise
		vec3 h = tx * hn.x + ty * hn.y + n * hn.z;
		vec3 s = reflect(vdir, h);
		if (dot(s, n) > 0.01) { rd = s; }
	}
	vec3 o = p + n * (0.012 + lin * 0.0012);
	float hd;
	vec4 r = reflect_ray(o, rd, len, rough < 0.2 ? 3 : (rough < 0.35 ? 2 : 1), hd);
	float fade = 1.0 - smoothstep(cut * 0.75, cut, rough);
	float m = mix(P.knobs.y, P.knobs.y * 0.2, clamp(rough / cut, 0.0, 1.0));
	imageStore(out_trace, hpix, vec4(clamp_lum(r.rgb, m), r.a * fade));
	imageStore(out_aux, hpix, vec4(albedo, hd));
}
"""

const MISS := """#version 460
#extension GL_EXT_ray_tracing : require
""" + HIT + """
layout(location = 0) rayPayloadInEXT Hit hit;
void main() { hit.t = -2.0; }
"""

const CLOSEST_HIT := """#version 460
#extension GL_EXT_ray_tracing : require
#extension GL_EXT_buffer_reference : require
#extension GL_EXT_buffer_reference_uvec2 : require
""" + HIT + """
layout(location = 0) rayPayloadInEXT Hit hit;
hitAttributeEXT vec2 bary;
// One record per surface of a mesh kind: buffer addresses, vertex count, flags, material.
struct Rec { uvec4 addr; uvec4 info; vec4 albedo; vec4 emission; };
layout(set = 0, binding = 10, std430) readonly buffer Records { Rec r[]; } recs;
layout(buffer_reference, std430, buffer_reference_align = 4) readonly buffer U32s { uint v[]; };
layout(buffer_reference, std430, buffer_reference_align = 4) readonly buffer F32s { float v[]; };

void main() {
	Rec rc = recs.r[gl_InstanceCustomIndexEXT + gl_GeometryIndexEXT];
	uint pr = uint(gl_PrimitiveID) * 3u;
	uvec3 id = uvec3(pr, pr + 1u, pr + 2u);
	if ((rc.info.y & 1u) != 0u) {
		U32s ib = U32s(rc.addr.zw);
		id = uvec3(ib.v[id.x], ib.v[id.y], ib.v[id.z]);
	}
	F32s vb = F32s(rc.addr.xy);
	vec3 w = vec3(1.0 - bary.x - bary.y, bary.x, bary.y);
	mat3 nm = transpose(mat3(gl_WorldToObjectEXT));
	vec3 n = vec3(0.0);
	if ((rc.info.y & 4u) == 0u) {
		uint nb = rc.info.x * 3u;
		for (int k = 0; k < 3; k++) {
			uint b = nb + id[k] * 3u;
			n += w[k] * vec3(vb.v[b], vb.v[b + 1u], vb.v[b + 2u]);
		}
	}
	if (dot(n, n) < 1e-8) {
		vec3 p0 = vec3(vb.v[id.x * 3u], vb.v[id.x * 3u + 1u], vb.v[id.x * 3u + 2u]);
		vec3 p1 = vec3(vb.v[id.y * 3u], vb.v[id.y * 3u + 1u], vb.v[id.y * 3u + 2u]);
		vec3 p2 = vec3(vb.v[id.z * 3u], vb.v[id.z * 3u + 1u], vb.v[id.z * 3u + 2u]);
		n = cross(p1 - p0, p2 - p0);
	}
	n = normalize(nm * n);
	if (dot(n, gl_WorldRayDirectionEXT) > 0.0) { n = -n; }
	vec3 alb = rc.albedo.rgb;
	vec3 emi = rc.emission.rgb;
	float met = rc.albedo.w;
	if ((rc.info.y & 10u) != 0u) {
		uint c0 = rc.info.x * 6u;
		vec4 c = vec4(0.0);
		for (int k = 0; k < 3; k++) {
			uint b = c0 + id[k] * 4u;
			c += w[k] * vec4(vb.v[b], vb.v[b + 1u], vb.v[b + 2u], vb.v[b + 3u]);
		}
		if ((rc.info.y & 40u) != 0u) { c.rgb = pow(c.rgb, vec3(2.2)); }
		alb *= c.rgb;
		if ((rc.info.y & 8u) != 0u) {                        // hull plate: alpha is the kind of material (build/panel.gdshader)
			int k = int(c.a * 7.0 + 0.5);
			if (k == 1) { met = 0.78; alb *= 0.93; }
			else if (k == 4) { alb *= 0.85; }
			else if (k == 5) { met = 0.35; alb *= 0.5; }
			else if (k == 6) { emi = alb * 2.4; alb *= 0.2; }
			else { alb *= 0.9; }
		}
	}
	hit.n = n;
	hit.t = gl_HitTEXT;
	hit.albedo = alb;
	hit.rough = (rc.info.y & 64u) != 0u ? -1.0 : rc.emission.w;      // below zero: a glass pane
	hit.emission = emi;
	hit.metal = met;
}
"""

## Temporal accumulation at half resolution.
const TEMPORAL := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D trace_tex;
layout(set = 0, binding = 2) uniform sampler2D guide_tex;
layout(set = 0, binding = 3) uniform sampler2D hist_tex;
layout(set = 0, binding = 4) uniform sampler2D hguide_tex;
layout(set = 0, binding = 5) uniform sampler2D hcount_tex;
layout(set = 0, binding = 6) uniform sampler2D velocity_tex;
layout(set = 0, binding = 7, rgba16f) uniform restrict writeonly image2D out_hist;
layout(set = 0, binding = 8, r16f) uniform restrict writeonly image2D out_count;
""" + PARAMS + """
vec3 view_pos(vec2 uv, float d) { vec4 p = P.inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0); return p.xyz / p.w; }
vec3 oct_dec(vec2 o) {
	vec3 n = vec3(o, 1.0 - abs(o.x) - abs(o.y));
	if (n.z < 0.0) { n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); }
	return normalize(n);
}
vec3 to_ycocg(vec3 c) { return vec3(0.25 * c.r + 0.5 * c.g + 0.25 * c.b, 0.5 * c.r - 0.5 * c.b, -0.25 * c.r + 0.5 * c.g - 0.25 * c.b); }
vec3 from_ycocg(vec3 c) { return vec3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z); }

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = ivec2(P.size.zw);
	if (any(greaterThanEqual(p, hs))) { return; }
	vec4 g = texelFetch(guide_tex, p, 0);
	if (g.z <= 0.0) { imageStore(out_hist, p, vec4(0.0)); imageStore(out_count, p, vec4(0.0)); return; }
	vec4 cur = texelFetch(trace_tex, p, 0);
	// neighbourhood of this frame's rays, in YCoCg
	vec3 m1 = vec3(0.0); vec3 m2 = vec3(0.0); float wsum = 0.0; float wmin = 1.0; float wmax = 0.0; float amean = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 s = clamp(p + ivec2(x, y), ivec2(0), hs - 1);
			vec4 t = texelFetch(trace_tex, s, 0);
			if (t.a < 0.0) { continue; }                     // rested this frame
			vec3 c = to_ycocg(t.rgb);
			wsum += 1.0; amean += t.a; m1 += c; m2 += c * c; wmin = min(wmin, t.a); wmax = max(wmax, t.a);
		}
	}
	if (wsum < 0.5) { imageStore(out_hist, p, vec4(0.0)); imageStore(out_count, p, vec4(0.0)); return; }
	m1 /= wsum; m2 /= wsum;
	bool rested = cur.a < 0.0;
	if (rested) { cur = vec4(max(from_ycocg(m1), vec3(0.0)), amean / wsum); }      // stands in where there is no history
	vec3 sigma = sqrt(max(m2 - m1 * m1, 0.0));
	ivec2 q = min(p * 2, ivec2(P.size.xy) - 1);
	vec2 uv = (vec2(q) + 0.5) / P.size.xy;
	vec3 n = oct_dec(g.xy);
	// where this point was last frame, if it did not move
	vec3 vp = view_pos(uv, 0.0);
	vp = vp / max(-vp.z, 1e-4) * g.z;
	vec3 wp = (P.view_to_world * vec4(vp, 1.0)).xyz;
	vec4 pc = P.prev_world_to_clip * vec4(wp, 1.0);
	vec2 suv = pc.xy / pc.w * 0.5 + 0.5;
	// moving things: the engine's motion vectors when it keeps them, else the camera's motion alone (the clamp limits ghosts)
	vec2 puv = P.misc.x > 0.5 ? uv + texelFetch(velocity_tex, q, 0).xy : suv;
	bool still = length((suv - puv) * P.size.xy) < 1.5;
	float zexp = still ? pc.w : g.z;
	float tol = still ? 0.03 : 0.1;
	vec2 hp = puv * P.size.zw - 0.5;
	ivec2 b = ivec2(floor(hp));
	vec2 f = hp - vec2(b);
	vec4 hist = vec4(0.0); float hw = 0.0; float hn = 0.0;
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		ivec2 s = b + o;
		if (any(lessThan(s, ivec2(0))) || any(greaterThanEqual(s, hs))) { continue; }
		vec4 hg = texelFetch(hguide_tex, s, 0);
		if (hg.z <= 0.0 || abs(hg.z - zexp) > tol * zexp + 0.03) { continue; }
		if (dot(oct_dec(hg.xy), n) < 0.85) { continue; }
		float bw = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
		hist += texelFetch(hist_tex, s, 0) * bw;
		hn += texelFetch(hcount_tex, s, 0).r * bw;
		hw += bw;
	}
	float count = 0.0;
	if (hw > 0.05 && P.knobs2.z > 0.0) {
		hist /= hw; hn /= hw;
		float k = mix(1.0, 2.2, clamp(g.w * 3.0, 0.0, 1.0));  // rough surfaces may keep more of their history
		vec3 c = clamp(to_ycocg(hist.rgb), m1 - sigma * k - 1e-4, m1 + sigma * k + 1e-4);
		hist.rgb = max(from_ycocg(c), vec3(0.0));
		hist.a = clamp(hist.a, wmin, wmax);
		count = hn;
	}
	float most = mix(3.0, 24.0, smoothstep(0.02, 0.3, g.w)) * P.knobs2.z;
	count = min(count + 1.0, max(most, 1.0));
	vec4 res = mix(hist, cur, 1.0 / count);
	if (rested && count > 1.5) { res = hist; count -= 1.0; }
	imageStore(out_hist, p, res);
	imageStore(out_count, p, vec4(count));
}
"""

## One edge-aware pass at half resolution; the step grows with roughness and with the distance to what is reflected.
const SPATIAL := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D hist_tex;
layout(set = 0, binding = 2) uniform sampler2D guide_tex;
layout(set = 0, binding = 3) uniform sampler2D aux_tex;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image2D out_filtered;
""" + PARAMS + """
vec3 oct_dec(vec2 o) {
	vec3 n = vec3(o, 1.0 - abs(o.x) - abs(o.y));
	if (n.z < 0.0) { n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); }
	return normalize(n);
}
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = ivec2(P.size.zw);
	if (any(greaterThanEqual(p, hs))) { return; }
	vec4 g = texelFetch(guide_tex, p, 0);
	vec4 c = texelFetch(hist_tex, p, 0);
	if (g.z <= 0.0 || g.w < 0.04) { imageStore(out_filtered, p, c); return; }
	vec3 n = oct_dec(g.xy);
	float hd = texelFetch(aux_tex, p, 0).a;
	if (hd <= 0.0) { hd = texelFetch(aux_tex, ivec2(min(p.x + 1, hs.x - 1), p.y), 0).a; }      // rested: its neighbour did not
	// size of the glossy footprint on screen, in half-res pixels
	float spread = g.w * g.w * hd / max(hd + g.z, 0.1) * P.size.w * 0.9;
	float st = clamp(spread, 1.0, 3.0);
	vec4 sum = c; float ws = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			if (x == 0 && y == 0) { continue; }
			ivec2 s = p + ivec2(round(vec2(x, y) * st));
			if (any(lessThan(s, ivec2(0))) || any(greaterThanEqual(s, hs))) { continue; }
			vec4 sg = texelFetch(guide_tex, s, 0);
			if (sg.z <= 0.0) { continue; }
			float w = (x == 0 || y == 0) ? 0.6 : 0.36;
			w *= exp(-abs(sg.z - g.z) / (0.02 * g.z + 0.02));
			w *= pow(max(dot(oct_dec(sg.xy), n), 0.0), 24.0);
			w *= exp(-abs(sg.w - g.w) * 12.0);
			sum += texelFetch(hist_tex, s, 0) * w; ws += w;
		}
	}
	imageStore(out_filtered, p, sum / ws);
}
"""

## Full resolution: upsample, weigh by Fresnel with roughness, take the place of the probe/sky part of the specular.
const COMPOSITE := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D filt_tex;
layout(set = 0, binding = 2) uniform sampler2D guide_tex;
layout(set = 0, binding = 3) uniform sampler2D aux_tex;
layout(set = 0, binding = 4) uniform sampler2D depth_tex;
layout(set = 0, binding = 5) uniform sampler2D normal_tex;
layout(set = 0, binding = 6) uniform sampler2D metal_tex;
layout(set = 0, binding = 7, rgba16f) uniform restrict image2D color_img;
layout(set = 0, binding = 8) uniform sampler2D ssr_tex;
""" + PARAMS + AMBIENT + LAMPS + """
const float PI = 3.14159265;
vec3 view_pos(vec2 uv, float d) { vec4 p = P.inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0); return p.xyz / p.w; }
float rough_of(float w) { if (w > 0.5) { w = 1.0 - w; } return w / (127.0 / 255.0); }
vec3 oct_dec(vec2 o) {
	vec3 n = vec3(o, 1.0 - abs(o.x) - abs(o.y));
	if (n.z < 0.0) { n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); }
	return normalize(n);
}
// Split-sum environment BRDF, analytic fit (Karis 2014): Schlick Fresnel averaged over the GGX lobe of this roughness.
vec3 env_brdf(vec3 f0, float nv, float r) {
	const vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
	const vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
	vec4 k = r * c0 + c1;
	float a004 = min(k.x * k.x, exp2(-9.28 * nv)) * k.x + k.y;
	vec2 ab = vec2(-1.04, 1.04) * a004 + k.zw;
	return f0 * ab.x + ab.y;
}
// What the engine's lamps put into the specular buffer here (same GGX terms, no shadows), so that only the rest is replaced.
vec3 direct_spec(vec3 p, vec3 n, vec3 v, float r, vec3 f0, float metal) {
	float a = max(r * r, 0.002);
	float nv = max(dot(n, v), 1e-4);
	vec3 s = vec3(0.0);
	int count = int(P.room.w);
	for (int i = 0; i < count; i++) {
		Lamp L = lamps.l[i];
		vec3 tl = L.pos.xyz - p;
		float d = length(tl);
		if (d >= L.pos.w || d < 1e-3) { continue; }
		tl /= d;
		float nl = dot(n, tl);
		if (nl <= 0.0) { continue; }
		float nd = d / L.pos.w; nd *= nd; nd *= nd; nd = max(1.0 - nd, 0.0); nd *= nd;
		float att = nd * pow(max(d, 1e-4), -L.att.x);
		if (L.dir.w > -1.5) {
			float rim = max(1e-4, (1.0 - dot(-tl, L.dir.xyz)) / max(1.0 - L.dir.w, 1e-4));
			att *= max(0.0, 1.0 - pow(rim, L.att.y));
		}
		vec3 h = normalize(tl + v);
		float nh = max(dot(n, h), 0.0);
		float lh = max(dot(tl, h), 0.0);
		float k = a / (1.0 - nh * nh + nh * a * nh * a);
		float D = k * k / PI;
		float V = 0.5 / mix(2.0 * nl * nv, nl + nv, a);
		float f90 = clamp(dot(f0, vec3(50.0 * 0.33)), metal, 1.0);
		float c = 1.0 - lh; float c2 = c * c;
		vec3 F = f0 + (f90 - f0) * (c2 * c2 * c);
		s += F * (nl * min(D * V, 64.0) * att * L.col.w * PI) * L.col.rgb;
	}
	return s;
}
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	ivec2 full = ivec2(P.size.xy);
	if (any(greaterThanEqual(q, full))) { return; }
	float d = texelFetch(depth_tex, q, 0).r;
	if (d <= 0.0) { return; }
	if (P.knobs2.x > 1.5) {                                  // debug 2: the status the trace wrote, nearest
		vec4 c = imageLoad(color_img, q);
		c.rgb = texelFetch(filt_tex, min(q / 2, ivec2(P.size.zw) - 1), 0).rgb;
		imageStore(color_img, q, c);
		return;
	}
	vec4 nr = texelFetch(normal_tex, q, 0);
	float r = rough_of(nr.w);
	if (P.knobs2.x > 0.5) { vec4 c0 = imageLoad(color_img, q); imageStore(color_img, q, vec4(0.0, 0.0, 0.0, c0.a)); }
	if (r >= P.knobs.x) { return; }
	vec2 uv = (vec2(q) + 0.5) / P.size.xy;
	vec3 vp = view_pos(uv, d);
	float z = -vp.z;
	vec3 nv3 = normalize(nr.xyz * 2.0 - 1.0);                // view space
	vec3 n = normalize(mat3(P.view_to_world) * nv3);
	// joint bilateral upsample from the half-res result
	ivec2 hs = ivec2(P.size.zw);
	vec2 hp = (vec2(q) + 0.5) * 0.5 - 0.5;
	ivec2 b = ivec2(floor(hp));
	vec2 f = hp - vec2(b);
	vec4 refl = vec4(0.0); vec4 alb = vec4(0.0); float ws = 0.0;      // alb: colour, metal
	float aw = 0.0; float bt = -1.0; vec4 best = vec4(0.0); vec4 best_alb = vec4(0.0); float mean = 0.0; float mw = 0.0; float bw = -1.0;
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		ivec2 s = clamp(b + o, ivec2(0), hs - 1);
		vec4 g = texelFetch(guide_tex, s, 0);
		if (g.z <= 0.0) { continue; }
		// distance from this pixel's own plane: slanted walls stay whole, thin rods do not borrow from what is behind them
		vec2 suv = (vec2(min(s * 2, full - 1)) + 0.5) / P.size.xy;
		vec3 sv = view_pos(suv, d);
		sv *= g.z / max(-sv.z, 1e-4);
		float sim = exp(-abs(dot(nv3, sv - vp)) / (0.0025 * z + 0.004)) * pow(max(dot(oct_dec(g.xy), n), 0.0), 16.0);
		if (abs(g.w - r) > 0.25) { sim *= 0.1; }
		float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) * sim + 1e-5 * sim;
		vec2 mt = texelFetch(metal_tex, s, 0).rg;
		vec4 t = texelFetch(filt_tex, s, 0);
		refl += t * w; ws += w;
		if (sim > bt) { bt = sim; best = t; }
		if (mt.x < 0.0) { continue; }                        // rested: light but no material
		if (mt.y > 0.0) { mean += mt.y * w; mw += w; }
		vec4 al = vec4(texelFetch(aux_tex, s, 0).rgb, mt.x);
		alb += al * w; aw += w;
		if (sim > bw) { bw = sim; best_alb = al; }
	}
	if (bw <= 0.02 || bt <= 0.02) { return; }                // nothing here belongs to this surface: the engine's own light stays
	if (ws > 1e-4) { refl /= ws; } else { refl = best; }
	if (aw > 1e-4) { alb /= aw; } else { alb = best_alb; }
	float wgt = clamp(refl.a, 0.0, 1.0);
	if (wgt <= 0.001) { return; }
	float metal = alb.a;
	vec3 f0 = mix(vec3(0.04), alb.rgb, metal);
	wgt *= mix(mix(1.0, 0.55, smoothstep(0.1, 0.3, r)), 1.0, metal);     // dirt and brush marks swallow part of a paint film's sheen
	vec3 p = (P.view_to_world * vec4(vp, 1.0)).xyz;
	vec3 v = normalize(P.cam.xyz - p);
	float nv = max(dot(n, v), 1e-4);
	vec3 K = env_brdf(f0, nv, r);
	// the engine's SSR, where it ran: it keeps what it found
	vec4 ssr = vec4(0.0);
	if (P.knobs2.w > 0.5) {
		ssr = textureLod(ssr_tex, uv, 0.0);
		if (P.knobs2.w > 1.5) { ssr.rgb /= max(1.0 - dot(ssr.rgb, vec3(0.2126, 0.7152, 0.0722)), 1e-3); }
		ssr = clamp(ssr, vec4(0.0), vec4(64.0, 64.0, 64.0, 1.0));
	}
	// the engine's own probe/sky reflection in this pixel. Metal has no diffuse light: all but the lamps' highlights is it.
	// Paint and plastic: the ambient light through the same Fresnel (a small part of what is there).
	vec4 c = imageLoad(color_img, q);
	vec3 ind_metal = vec3(0.0);
	if (metal > 0.02) { ind_metal = max(c.rgb - direct_spec(p, n, v, r, f0, metal) - K * ssr.rgb, vec3(0.0)); }
	vec3 ind_paint = min(K * ambient_at(p) * (1.0 - ssr.a), c.rgb);
	vec3 ind = mix(ind_paint, ind_metal, metal) * P.knobs2.y;
	float grain = 1.0;
	if (mw > 1e-5) { grain = mix(1.0, clamp(dot(c.rgb, vec3(0.2126, 0.7152, 0.0722)) / max(mean / mw, 1e-4), 0.55, 1.6), metal); }
	vec3 add = (K * refl.rgb * (grain * (1.0 - ssr.a)) - ind) * wgt;
	if (P.knobs2.x > 0.5) { c.rgb = K * refl.rgb * wgt; }   // debug: the reflection alone
	else { c.rgb = max(c.rgb + add, vec3(0.0)); }
	imageStore(color_img, q, c);
}
"""

## After the transparent pass: the reflection on glass, which is in front of everything.
const GLASS := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D glass_tex;
layout(set = 0, binding = 7, rgba16f) uniform restrict image2D color_img;
""" + PARAMS + """
void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(q, ivec2(P.size.xy)))) { return; }
	ivec2 hs = ivec2(P.size.zw);
	vec2 hp = (vec2(q) + 0.5) * 0.5 - 0.5;
	ivec2 b = ivec2(floor(hp));
	vec2 f = hp - vec2(b);
	vec3 g = vec3(0.0); bool any_glass = false;
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		vec4 t = texelFetch(glass_tex, clamp(b + o, ivec2(0), hs - 1), 0);
		if (t.a <= 0.0) { continue; }
		g += t.rgb * ((o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y));
		any_glass = true;
	}
	if (!any_glass) { return; }
	vec4 c = imageLoad(color_img, q);
	c.rgb += g;
	imageStore(color_img, q, c);
}
"""
