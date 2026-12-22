// Shared surface response for PARTIAL PRESSURE materials: functions only, include it from any spatial shader.
// Every vector is unit length and in one space (view space inside fragment() and light()).
//
// What lives here and why:
//  - Fresnel with roughness: rough surfaces never turn into a mirror at grazing angles.
//  - Specular occlusion (Lagarde): a reflection cannot come out of a crack the ambient light cannot get into.
//  - Horizon occlusion: the reflected ray of a normal-mapped pixel may point into the surface it sits on.
//  - Micro-shadowing (Chan): the cavities in an AO map shadow themselves when light rakes across them. At depth the
//    diver's lamp is the main light, and rock and plate detail must read under it.
//  - GGX, Smith visibility and Burley diffuse, the same model the engine uses, for materials with their own light().
//  - The bent-normal encoder: hands the engine the geometric normal as the "open" direction, so its cone-based specular
//    occlusion also performs horizon occlusion for whatever the normal map does.

const float LS_PI = 3.14159265358979;

float ls_pow5(float x) { float x2 = x * x; return x2 * x2 * x; }

// Schlick with roughness (Lagarde 2011): the grazing-angle rise is capped at 1 - roughness.
vec3 ls_fresnel_rough(float nv, vec3 f0, float rough) {
	return f0 + (max(vec3(1.0 - rough), f0) - f0) * ls_pow5(1.0 - clamp(nv, 0.0, 1.0));
}
float ls_fresnel_rough1(float nv, float f0, float rough) {
	return f0 + (max(1.0 - rough, f0) - f0) * ls_pow5(1.0 - clamp(nv, 0.0, 1.0));
}

// Reflectance at normal incidence between two media: 0.04 for glass or enamel in air, about 0.003 for the same in sea water.
float ls_f0_ior(float n1, float n2) { float r = (n1 - n2) / (n1 + n2); return r * r; }

// Specular occlusion from ambient occlusion (Lagarde & de Rousiers 2014).
float ls_so_lagarde(float nv, float ao, float rough) {
	return clamp(pow(nv + ao, exp2(-16.0 * rough - 1.0)) - 1.0 + ao, 0.0, 1.0);
}

// Horizon occlusion: fades a reflection whose ray dips under the geometric surface (r = reflected view vector).
float ls_horizon(vec3 r, vec3 n_geo) {
	float h = clamp(1.0 + 1.1 * dot(r, n_geo), 0.0, 1.0);
	return h * h;
}

// Micro-shadowing from AO (Chan 2018): a cavity of this AO only sees light within its aperture.
float ls_micro_shadow(float nl, float ao) {
	return clamp(abs(nl) + 2.0 * ao * ao - 1.0, 0.0, 1.0);
}

// Soft terminator on the geometric normal: a bump of the normal map cannot catch light that sits behind the real surface.
float ls_terminator(vec3 n_geo, vec3 l) { return smoothstep(-0.15, 0.2, dot(n_geo, l)); }

float ls_d_ggx(float nh, float a) {
	float a2 = a * a; float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (LS_PI * d * d);
}
// Height-correlated Smith visibility, Hammon's fit (the engine's own V_GGX).
float ls_v_smith(float nl, float nv, float a) {
	return clamp(0.5 / mix(2.0 * nl * nv, nl + nv, a), 0.0, 1.0);
}
// Burley diffuse, includes N.L and 1/pi.
float ls_burley(float nl, float nv, float lh, float rough) {
	float fd90 = 2.0 * lh * lh * rough - 0.5;
	return (1.0 + fd90 * ls_pow5(1.0 - nv)) * (1.0 + fd90 * ls_pow5(1.0 - nl)) * nl * (1.0 / LS_PI);
}

// An orthonormal frame around n, for TANGENT and BINORMAL when a shader builds its own normals.
void ls_frame(vec3 n, out vec3 t, out vec3 b) {
	vec3 up = abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	t = normalize(cross(up, n)); b = cross(n, t);
}
// NORMAL_MAP value that turns the geometric normal n (with frame t, b) into the detailed normal d.
vec3 ls_normal_encode(vec3 d, vec3 t, vec3 b) {
	vec2 xy = vec2(dot(d, t), dot(d, b));
	float l = length(xy);
	xy *= min(1.0, 0.985 / max(l, 1e-5));             // keep a sliver of z: the engine rebuilds it from x and y
	return vec3(xy * 0.5 + 0.5, 1.0);
}
// BENT_NORMAL_MAP value that points the engine's visibility cone along the geometric normal, given the detailed normal
// that NORMAL_MAP produces (nm, its tangent-space x and y). The engine builds the bent normal in the frame (t, b, detailed n):
// the geometric normal is (-x, -y, 1) there, normalised.
vec3 ls_bent_geo(vec3 nm) {
	vec2 xy = nm.xy * 2.0 - 1.0;
	return vec3(-xy * inversesqrt(1.0 + dot(xy, xy)) * 0.5 + 0.5, 1.0);
}
