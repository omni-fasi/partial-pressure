extends Node
## Surface response, headless: the material palette is physically sensible, the photo means Mats relies on are true, every lit
## material keeps specular occlusion, and the shaders use the shared lighting include the way it expects.
var T
const NAMES := ["paint_white", "paint_orange", "paint_yellow", "paint_teal", "paint_dark", "paint_green", "paint_grey", "paint_red",
	"ceramic", "graphite", "steel", "steel_dark", "rust", "grate", "rubber", "rubber_orange", "insulation", "concrete", "copper",
	"brass", "black", "glass", "glass_dark", "hazard"]
const CORE := "res://art/shaders/lighting_core.gdshaderinc"
const LIGHT := "res://art/shaders/lighting_light.gdshaderinc"

static func _lum(c: Color) -> float: return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func run() -> void:
	_palette()
	_photos()
	_occlusion()
	_shaders()
	_formulas()

func _palette() -> void:
	for n: String in NAMES:
		var m := Mats.get_mat(n)
		T.check(m != null and m.resource_name == n, "%s exists" % n)
		if m.emission_enabled or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue     # glass colour is absorption, not reflectance
		var a := Mats.linear_albedo(n)
		if n == "hazard": a = Color(0.19, 0.19, 0.19).srgb_to_linear()      # its darker stripe
		T.check(_lum(a) >= 0.028, "%s is not darker than real black rubber (luminance %.3f)" % [n, _lum(a)])
		T.check(maxf(a.r, maxf(a.g, a.b)) <= 0.9, "%s reflects at most 90 %% diffusely (%s)" % [n, a])
		if m.metallic >= 0.7:
			T.check(_lum(a) >= 0.45, "%s is a metal with a bright, coloured reflectance, not a dark albedo (%.3f)" % [n, _lum(a)])
		T.check(m.roughness_texture != null or (m.roughness >= 0.04 and m.roughness <= 1.0), "%s has a sane roughness" % n)
	# the metals the look leans on
	var brass := Mats.linear_albedo("brass"); var copper := Mats.linear_albedo("copper"); var steel := Mats.linear_albedo("steel")
	T.check(brass.r > brass.g and brass.g > brass.b * 1.8, "brass reflects warm yellow (%s)" % brass)
	T.check(copper.r > copper.g * 1.4, "copper reflects red-orange (%s)" % copper)
	T.check(absf(steel.r - steel.b) < 0.08 and _lum(steel) > 0.5, "steel reflects neutral and bright (%s)" % steel)
	T.check(Mats.get_mat("rubber").roughness >= 0.7 and Mats.get_mat("rubber").metallic == 0.0, "rubber is matte and not a metal")
	for n in ["paint_white", "paint_orange", "paint_dark", "hazard"]:
		var m := Mats.get_mat(n)
		T.check(m.clearcoat_enabled and m.clearcoat > 0.2, "%s wears a clear coat" % n)
	# tints keep the meaning of the base
	var st := Mats.tint("steel", Color(1.0, 0.99, 0.97))
	T.near(st.albedo_color.r, Mats.get_mat("steel").albedo_color.r, 0.002, "a steel tint of the base colour is the base")
	var hot := Mats.tint("steel", Color(1.35, 0.95, 0.60))
	T.check(hot.albedo_color.srgb_to_linear().r * 0.33 <= 0.951, "a bright steel tint is capped below 0.95 reflectance")
	# glass blends premultiplied, so its reflection is not thinned by its alpha
	var g := Mats.get_mat("glass")
	T.check(g.blend_mode == BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA and g.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "glass blends premultiplied")
	var gt := Mats.tint("glass", Color(0.66, 0.92, 0.90, 0.42))
	T.near(gt.albedo_color.srgb_to_linear().g, Color(0.66, 0.92, 0.90).srgb_to_linear().g * 0.42, 0.003, "a glass tint is premultiplied by its alpha")
	T.near(gt.albedo_color.a, 0.42, 0.001, "a glass tint keeps its alpha")
	T.near(g.metallic_specular, 0.5, 0.001, "glass reflects 4 % head-on (specular 0.5)")
	T.check(Mats.tint("rubber", Color(0.5, 0.03, 0.02)).albedo_color.r > 0.4, "red rubber is red, not black: the rubber photo no longer darkens tints")

func _photos() -> void:
	for k: String in Mats.PHOTO_MEAN:
		var path := "res://assets/textures/%s.jpg" % (k if k.ends_with("_ao") else k + "_albedo")
		var img := Image.new()
		var ok := img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK
		T.check(ok and not img.is_empty(), "photo %s loads" % path)
		if not ok or img.is_empty(): continue
		img.convert(Image.FORMAT_RGB8); img.resize(64, 64, Image.INTERPOLATE_BILINEAR)
		var sum := Vector3.ZERO
		for y in 64: for x in 64:
			var c := img.get_pixel(x, y).srgb_to_linear(); sum += Vector3(c.r, c.g, c.b)
		sum /= 64.0 * 64.0
		var want: Color = Mats.PHOTO_MEAN[k]
		T.check(absf(sum.x - want.r) < 0.03 + want.r * 0.08 and absf(sum.y - want.g) < 0.03 + want.g * 0.08 and absf(sum.z - want.b) < 0.03 + want.b * 0.08,
			"Mats.PHOTO_MEAN[%s] matches the photo (%s against %s)" % [k, sum, want])

func _occlusion() -> void:
	var key := "rendering/reflections/specular_occlusion/enabled"
	T.check(not ProjectSettings.has_setting(key) or bool(ProjectSettings.get_setting(key)), "the engine's specular occlusion is on")
	for n: String in NAMES:
		var m := Mats.get_mat(n)
		T.check(not m.get_flag(BaseMaterial3D.FLAG_DISABLE_SPECULAR_OCCLUSION), "%s keeps specular occlusion" % n)
	T.check(not Mats.tint("paint_white", Color(0.5, 0.5, 0.5)).get_flag(BaseMaterial3D.FLAG_DISABLE_SPECULAR_OCCLUSION), "tinted copies keep it too")

func _shaders() -> void:
	T.check(ResourceLoader.exists(CORE) and ResourceLoader.exists(LIGHT), "the shared lighting includes exist")
	var core := FileAccess.get_file_as_string(CORE)
	for f in ["ls_fresnel_rough", "ls_so_lagarde", "ls_horizon", "ls_micro_shadow", "ls_d_ggx", "ls_v_smith", "ls_burley", "ls_bent_geo", "ls_normal_encode"]:
		T.check(core.contains("float " + f) or core.contains("vec3 " + f), "lighting_core offers %s" % f)
	T.check(not core.contains("void light()") and not core.contains("uniform "), "lighting_core is functions only: safe to include anywhere")
	var lit := FileAccess.get_file_as_string(LIGHT)
	T.check(lit.contains("void light()") and lit.contains("ATTENUATION") and lit.contains("SPECULAR_AMOUNT") and lit.contains("ls_micro_shadow"),
		"lighting_light shades with shadows, the lamp's specular share and micro-shadowing")
	for p in ["res://build/panel.gdshader", "res://world/terrain.gdshader"]:
		var s := FileAccess.get_file_as_string(p)
		T.check(s.contains(CORE) and s.contains(LIGHT), "%s uses the shared lighting" % p.get_file())
		T.check(s.contains("BENT_NORMAL_MAP") and s.contains("NORMAL_MAP =") and s.contains("TANGENT ="), "%s hands the engine a bent normal for horizon occlusion" % p.get_file())
		T.check(s.contains("AO_LIGHT_AFFECT = 0.0"), "%s leaves direct-light AO to the micro-shadowing" % p.get_file())
		for v in ["ls_cavity =", "ls_f0 =", "ls_coat =", "ls_geo ="]:
			T.check(s.contains(v), "%s sets %s" % [p.get_file(), v.trim_suffix(" =")])
		T.check(not s.contains("specular_occlusion_disabled"), "%s keeps specular occlusion" % p.get_file())
	var panel := FileAccess.get_file_as_string("res://build/panel.gdshader")
	T.check(panel.contains("ls_coat = coat"), "enamel wears a clear coat (in light())")
	T.check(not panel.contains("CLEARCOAT ="), "plates skip the engine's clear coat, a second reflection lookup on the biggest surface in a base")
	var w := FileAccess.get_file_as_string("res://build/window_glass.gdshader")
	T.check(w.contains("blend_premul_alpha") and w.contains("ls_fresnel_rough1"), "windows blend premultiplied with a Fresnel curve")
	T.check(FileAccess.get_file_as_string("res://art/devices/lib_b_glass.gdshader").contains("ls_fresnel_rough1"), "liquid behind glass loses the reflected share")
	for p in ["res://build/panel.gdshader", "res://world/terrain.gdshader", "res://build/window_glass.gdshader", "res://art/devices/lib_b_glass.gdshader",
			"res://art/shaders/sway.gdshader", "res://art/shaders/glow.gdshader", "res://build/weld.gdshader", "res://build/ghost.gdshader"]:
		var sh: Shader = load(p)
		T.check(sh != null and sh.code.length() > 100, "%s loads" % p.get_file())

## The formulas the include implements, mirrored here so their shape is pinned: occlusion falls where it should and only there.
func _formulas() -> void:
	# Lagarde specular occlusion: open surfaces keep their reflection, deep cavities lose it, grazing views lose it first
	T.near(_so(1.0, 1.0, 0.5), 1.0, 0.001, "SO: no occlusion, no loss")
	T.check(_so(0.9, 0.3, 0.4) < 0.45, "SO: a deep cavity seen head-on keeps under half its reflection (%.2f)" % _so(0.9, 0.3, 0.4))
	T.check(_so(0.15, 0.6, 0.3) < _so(0.9, 0.6, 0.3), "SO: grazing views are occluded first")
	# micro-shadowing: open AO never darkens a lit face; a crack only sees light that looks into it
	T.near(_ms(0.3, 1.0), 1.0, 0.001, "micro-shadow: open surface fully lit")
	T.near(_ms(0.3, 0.5), 0.0, 0.001, "micro-shadow: a half-occluded crack is dark under raking light")
	T.check(_ms(0.9, 0.5) > 0.35, "micro-shadow: the same crack lit straight on (%.2f)" % _ms(0.9, 0.5))
	# Fresnel with roughness: 4 % head-on, near mirror at grazing when smooth, capped when rough
	T.near(_fr(1.0, 0.04, 0.05), 0.04, 0.001, "Fresnel head-on is F0")
	T.check(_fr(0.05, 0.04, 0.05) > 0.7, "smooth glass is nearly a mirror at a grazing angle (%.2f)" % _fr(0.05, 0.04, 0.05))
	T.check(_fr(0.05, 0.04, 0.8) < 0.3, "rough rubber is not (%.2f)" % _fr(0.05, 0.04, 0.8))
	T.near(_f0(1.49, 1.0), 0.0387, 0.001, "acrylic in air reflects 3.9 %")
	T.check(_f0(1.49, 1.33) < 0.004, "the same acrylic in sea water reflects under 0.4 %")
	# the bent-normal encoding gives back the geometric normal
	for v: Vector2 in [Vector2(0.3, -0.2), Vector2(-0.6, 0.1), Vector2(0.0, 0.0)]:
		var z := sqrt(maxf(0.0, 1.0 - v.length_squared()))
		var s := 1.0 / sqrt(1.0 + v.length_squared())
		var bx := -v.x * s; var by := -v.y * s; var bz := sqrt(maxf(0.0, 1.0 - bx * bx - by * by))
		var bent := Vector3(bx, by, 0) + Vector3(v.x, v.y, z) * bz          # t*bx + b*by + nmapped*bz in the (t, b, g) frame
		T.check(bent.normalized().distance_to(Vector3(0, 0, 1)) < 1e-4, "bent normal decodes to the geometric normal for %s" % v)

static func _so(nv: float, ao: float, r: float) -> float: return clampf(pow(nv + ao, pow(2.0, -16.0 * r - 1.0)) - 1.0 + ao, 0.0, 1.0)
static func _ms(nl: float, ao: float) -> float: return clampf(absf(nl) + 2.0 * ao * ao - 1.0, 0.0, 1.0)
static func _fr(nv: float, f0: float, r: float) -> float: return f0 + (maxf(1.0 - r, f0) - f0) * pow(1.0 - nv, 5.0)
static func _f0(a: float, b: float) -> float: return pow((a - b) / (a + b), 2.0)
