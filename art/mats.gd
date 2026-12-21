class_name Mats
extends RefCounted
## Shared material library. Always take materials from here so draw calls batch and the game has one look.
const T := "res://assets/textures/"
static var _c := {}                       ## name -> Material (and the grime texture)

## Names: paint_white paint_orange paint_yellow paint_teal paint_dark steel steel_dark rust grate rubber rubber_orange
## insulation concrete copper brass glass glass_dark black hazard
## also paint_green (electrical cabinets) paint_grey (castings) paint_red (danger parts) ceramic graphite
static func get_mat(name: String) -> StandardMaterial3D:
	if _c.has(name): return _c[name]
	var m: StandardMaterial3D
	match name:
		"paint_white": m = _pbr("hull_paint", Color(0.86, 0.85, 0.80), 0.0, 0.62)
		"paint_orange": m = _pbr("hull_paint", Color(0.93, 0.36, 0.09), 0.0, 0.58)
		"paint_yellow": m = _pbr("hull_paint", Color(0.95, 0.68, 0.12), 0.0, 0.58)
		"paint_teal": m = _pbr("hull_paint", Color(0.16, 0.36, 0.38), 0.0, 0.6)
		"paint_dark": m = _pbr("hull_paint", Color(0.13, 0.15, 0.17), 0.0, 0.6)
		"paint_green": m = _pbr("hull_paint", Color(0.40, 0.49, 0.42), 0.0, 0.6)
		"paint_grey": m = _pbr("hull_paint", Color(0.40, 0.43, 0.44), 0.0, 0.6)
		"paint_red": m = _pbr("hull_paint", Color(0.62, 0.07, 0.04), 0.0, 0.55)
		"ceramic": m = StandardMaterial3D.new(); m.albedo_color = Color(0.36, 0.17, 0.10); m.roughness = 0.18
		"graphite": m = _pbr("rubber", Color(0.30, 0.30, 0.32), 0.3, 0.7)
		"steel": m = _pbr("hull_bare", Color(1.0, 1.02, 1.05), 0.45, 0.45)
		"steel_dark": m = _pbr("hull_bare", Color(0.46, 0.49, 0.53), 0.4, 0.55)
		"rust": m = _pbr("rust", Color(0.8, 0.75, 0.7), 0.2, 0.9)
		"grate": m = _pbr("floor_grate", Color(0.44, 0.46, 0.48), 0.4, 0.6); m.albedo_texture = _tex("floor_grate_ao.jpg"); m.normal_scale = 1.0     # the photo is brown; its relief alone reads as steel
		"rubber": m = _pbr("rubber", Color(0.10, 0.10, 0.11), 0.0, 0.85)
		"rubber_orange": m = _pbr("rubber", Color(0.86, 0.34, 0.1), 0.0, 0.75); m.albedo_texture = null    # the rubber albedo is near black
		"insulation": m = _pbr("insulation", Color(0.78, 0.74, 0.64), 0.0, 0.95)
		"concrete": m = _pbr("concrete", Color(0.6, 0.6, 0.58), 0.0, 0.9)
		"copper": m = _pbr("hull_bare", Color(1.3, 0.62, 0.34), 0.5, 0.38)
		"brass": m = _pbr("hull_bare", Color(1.25, 0.92, 0.38), 0.5, 0.38)
		"black": m = StandardMaterial3D.new(); m.albedo_color = Color(0.02, 0.022, 0.025); m.roughness = 0.35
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
static func tint(name: String, color: Color) -> StandardMaterial3D:
	var k := name + color.to_html()
	if not _c.has(k):
		var m: StandardMaterial3D = get_mat(name).duplicate(); m.albedo_color = color; m.resource_name = k; _c[k] = m
	return _c[k]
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
static func _glass(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06; m.metallic_specular = 0.7; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
static func _hazard() -> StandardMaterial3D:
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in 64: for x in 64: img.set_pixel(x, y, Color(0.95, 0.62, 0.06) if ((x + y) / 16) % 2 == 0 else Color(0.05, 0.05, 0.05))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.6
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 4.0
	return m
