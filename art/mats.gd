class_name Mats
extends RefCounted
## Shared material library. Always take materials from here so draw calls batch and the game has one look.
## Values are physically based: the albedo a surface ends up with (tint times the photo's mean, in linear light) stays between
## 0.03 (black rubber) and 0.9 for anything that does not glow; metals carry their colour in the specular (metallic near 1 and an
## albedo that is the metal's reflectance, 0.5 and up), everything else reflects about 4 % head-on. Paints wear a thin clear coat
## (1970s gloss enamel). Specular occlusion stays on everywhere (engine default, see tests/test_shading.gd).
const T := "res://assets/textures/"
static var _c := {}                       ## name -> Material (and the grime texture)

## Mean linear albedo of each photo, measured once (tests/test_shading.gd keeps these honest). A tint is the wanted linear albedo
## divided by this.
const PHOTO_MEAN := {
	"hull_bare": Color(0.288, 0.299, 0.314), "rust": Color(0.264, 0.074, 0.021), "insulation": Color(0.105, 0.104, 0.106),
	"concrete": Color(0.482, 0.482, 0.482), "floor_grate_ao": Color(0.833, 0.833, 0.833),
}
## Linear gain on every tint of a textured metal, so Mats.tint("steel", c) keeps meaning "steel of colour c" at the metal's
## real reflectance (bare steel reflects 0.55 of the light, the photo alone 0.30).
const GAIN := {"steel": 1.85, "steel_dark": 2.4}

## Names: paint_white paint_orange paint_yellow paint_teal paint_dark steel steel_dark rust grate rubber rubber_orange
## insulation concrete copper brass glass glass_dark black hazard
## also paint_green (electrical cabinets) paint_grey (castings) paint_red (danger parts) ceramic graphite
static func get_mat(name: String) -> StandardMaterial3D:
	if _c.has(name): return _c[name]
	var m: StandardMaterial3D
	match name:
		"paint_white": m = _paint(Color(0.86, 0.85, 0.80))
		"paint_orange": m = _paint(Color(0.93, 0.36, 0.09))
		"paint_yellow": m = _paint(Color(0.94, 0.68, 0.12))
		"paint_teal": m = _paint(Color(0.16, 0.36, 0.38))
		"paint_dark": m = _paint(Color(0.19, 0.21, 0.23))
		"paint_green": m = _paint(Color(0.40, 0.49, 0.42))
		"paint_grey": m = _paint(Color(0.40, 0.43, 0.44))
		"paint_red": m = _paint(Color(0.62, 0.07, 0.04))
		"ceramic": m = StandardMaterial3D.new(); m.albedo_color = Color(0.36, 0.17, 0.10); m.roughness = 0.18     # glazed: smooth dielectric
		"graphite": m = _pbr("rubber", Color(0.25, 0.25, 0.26), 0.0, 0.45); _flat(m); m.metallic_specular = 1.0      # n 2.7: reflects about 0.2
		"steel": m = _pbr("hull_bare", _gained("steel", Color(1.0, 0.99, 0.97)), 0.85, 0.85)          # the photo is cool: this lands on neutral
		"steel_dark": m = _pbr("hull_bare", _gained("steel_dark", Color(0.46, 0.49, 0.53)), 0.55, 1.0)   # oiled, blued: part oxide
		"rust": m = _pbr("rust", Color(0.8, 0.75, 0.7), 0.05, 0.9)                                         # an oxide: a dielectric
		"grate": m = _pbr("floor_grate", _lin(Color(0.52, 0.53, 0.54), PHOTO_MEAN.floor_grate_ao), 0.75, 0.8); m.albedo_texture = _tex("floor_grate_ao.jpg"); m.normal_scale = 1.0     # the photo is brown; its relief alone reads as galvanised steel
		"rubber": m = _pbr("rubber", Color(0.19, 0.19, 0.20), 0.0, 0.78); _flat(m)                       # black rubber: 0.03, matte
		"rubber_orange": m = _pbr("rubber", Color(0.86, 0.34, 0.1), 0.0, 0.72); _flat(m)
		"insulation": m = _pbr("insulation", Color(0.78, 0.74, 0.64), 0.0, 0.95)
		"concrete": m = _pbr("concrete", Color(0.6, 0.6, 0.58), 0.0, 0.9)
		"copper": m = _pbr("hull_bare", _lin(Color(0.78, 0.40, 0.22), PHOTO_MEAN.hull_bare), 0.9, 0.7)      # handled, a little tarnished
		"brass": m = _pbr("hull_bare", _lin(Color(0.78, 0.50, 0.14), PHOTO_MEAN.hull_bare), 0.9, 0.65)     # old yellow brass, warmer than new
		"black": m = StandardMaterial3D.new(); m.albedo_color = Color(0.19, 0.195, 0.205); m.roughness = 0.35   # bakelite, ink, black plastic
		"glass": m = _glass(Color(0.20, 0.30, 0.31, 0.07))
		"glass_dark": m = _glass(Color(0.05, 0.12, 0.14, 0.55))
		"hazard": m = _hazard()
		_: push_warning("Mats: unknown material " + name); m = StandardMaterial3D.new(); m.albedo_color = Color.MAGENTA
	m.resource_name = name; _c[name] = m
	return m

## Emissive material, shared per colour/energy. For anything that must switch on and off, duplicate() it.
static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var k := "glow%s%.2f" % [color.to_html(), energy]
	if _c.has(k): return _c[k]
	var m := StandardMaterial3D.new(); m.albedo_color = color * 0.25; m.emission_enabled = true; m.emission = color; m.emission_energy_multiplier = energy
	m.resource_name = k; _c[k] = m
	return m
## The named material in another colour (sRGB, as for albedo_color). Textured metals keep their real reflectance, glass its blending.
static func tint(name: String, color: Color) -> StandardMaterial3D:
	var k := name + color.to_html()
	if not _c.has(k):
		var m: StandardMaterial3D = get_mat(name).duplicate()
		m.albedo_color = _gained(name, color)
		if m.blend_mode == BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA: m.albedo_color = _premul(color)
		m.resource_name = k; _c[k] = m
	return _c[k]

## The albedo the surface ends up with, in linear light (tint times the photo mean), for checks and tools.
static func linear_albedo(name: String) -> Color:
	var m := get_mat(name)
	var c := m.albedo_color.srgb_to_linear()
	var mean := Color.WHITE
	if m.albedo_texture:
		var f := m.albedo_texture.resource_path.get_file().get_basename().trim_suffix("_albedo")
		if PHOTO_MEAN.has(f): mean = PHOTO_MEAN[f]
	if m.blend_mode == BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA and c.a > 0.0: c = Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a)
	return Color(c.r * mean.r, c.g * mean.g, c.b * mean.b, c.a)

static func _gained(name: String, c: Color) -> Color:
	var g: float = GAIN.get(name, 1.0)
	if g == 1.0: return c
	var l := c.srgb_to_linear()
	# keep the brightest pixel of the photo (0.33) under 0.95 whatever the caller asks for
	var cap := 0.95 / 0.33
	return Color(minf(l.r * g, cap), minf(l.g * g, cap), minf(l.b * g, cap), c.a).linear_to_srgb()
## sRGB tint that makes a photo of this mean come out at `want` (linear).
static func _lin(want: Color, mean: Color) -> Color: return Color(want.r / mean.r, want.g / mean.g, want.b / mean.b).linear_to_srgb()
static func _premul(c: Color) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * c.a, l.g * c.a, l.b * c.a, c.a).linear_to_srgb()
static func _flat(m: StandardMaterial3D) -> void:          ## the rubber photo is near black and its roughness map too shiny: colour and roughness come from the values
	m.albedo_texture = null; m.roughness_texture = null

static func _tex(p: String) -> Texture2D: return load(T + p) if ResourceLoader.exists(T + p) else null
static func _pbr(tex: String, tint_: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint_; m.metallic = metal; m.roughness = rough
	m.albedo_texture = _tex(tex + "_albedo.jpg") if tex != "hull_paint" else _grime()     # paint colour comes from the tint, dirt from the texture
	m.roughness_texture = _tex(tex + "_rough.jpg")
	var n := _tex(tex + "_normal.jpg")
	if n: m.normal_enabled = true; m.normal_texture = n; m.normal_scale = 0.3 if tex == "hull_paint" else 0.7     # enamel, not plaster
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 0.8            # local triplanar: no UVs needed, stable on moving subs
	return m
## Gloss enamel: semi-gloss pigment under a thin hard coat that keeps its own sharp reflection on the smooth (vertex) normal.
static func _paint(c: Color) -> StandardMaterial3D:
	var m := _pbr("hull_paint", c, 0.0, 0.8)
	m.clearcoat_enabled = true; m.clearcoat = 0.6; m.clearcoat_roughness = 0.3
	return m
## Handling marks and run-down dirt, multiplied into every paint. Made once from noise, 256 px over 1.25 m.
static func _grime() -> Texture2D:
	if _c.has("_grime"): return _c["_grime"]
	var n := FastNoiseLite.new(); n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; n.fractal_octaves = 5; n.frequency = 0.012; n.seed = 7
	var blot := n.get_seamless_image(256, 256).get_data()
	n.frequency = 0.05; n.seed = 21; n.fractal_octaves = 3
	var streak := n.get_seamless_image(256, 32); streak.resize(256, 256, Image.INTERPOLATE_CUBIC); var run := streak.get_data()
	n.frequency = 0.11; n.seed = 3; var speck := n.get_seamless_image(256, 256).get_data()
	var out := PackedByteArray(); out.resize(256 * 256 * 3)
	for i in 256 * 256:
		var d := clampf(blot[i] / 255.0 * 1.7 - 0.85, 0.0, 1.0) * 0.36 + clampf(run[i] / 255.0 * 2.2 - 1.30, 0.0, 1.0) * 0.36 + clampf(speck[i] / 255.0 * 6.0 - 4.9, 0.0, 1.0) * 0.5
		d = minf(d, 1.0)
		out[i * 3] = int(255.0 * (1.0 - 0.34 * d)); out[i * 3 + 1] = int(255.0 * (1.0 - 0.42 * d)); out[i * 3 + 2] = int(255.0 * (1.0 - 0.54 * d))
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, out); img.generate_mipmaps()
	_c["_grime"] = ImageTexture.create_from_image(img)
	return _c["_grime"]
## Glass blends premultiplied: its reflection (Fresnel, from the engine) is added in full, alpha only dims what is behind it.
static func _glass(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = _premul(c); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
	m.roughness = 0.06; m.metallic_specular = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
static func _hazard() -> StandardMaterial3D:
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in 64: for x in 64: img.set_pixel(x, y, Color(0.95, 0.62, 0.06) if ((x + y) / 16) % 2 == 0 else Color(0.19, 0.19, 0.19))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.6
	m.clearcoat_enabled = true; m.clearcoat = 0.4; m.clearcoat_roughness = 0.35
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 4.0
	return m
