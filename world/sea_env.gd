extends Node3D
## The look of the water: sun and daylight by depth, haze by the exact length of water in front of the eye, lamp beams, caustics,
## marine snow, the sea surface, clear rooms, and what the diver's body does to the picture.
##
## For other systems:
##   set_effects({narcosis, hypoxia, co2, cns, tremor, cold, pain, blackout})   flash(color, strength)   set_quality("low"|"medium"|"high"|"ultra")
##   set_reflections("off"|"screen"|"hybrid"|"auto")   set_ao("off"|"low"|"high")   set_indirect(bool)   set_volumetric("low"|"medium"|"high")
##   graphics() -> Dictionary of what runs now   rt_ready() -> the hardware ray tracer (system "rt") is there and works
##   Inside a cave (Game.sys("caves").inside(camera)) daylight, sunbeams and the blue ambient fade out: lamps, glow and the diver light it.
##   effect_strength (0..1, accessibility)   set_storm(0..1)   set_murk(0..1)   surface_height(pos)   visibility()   daylight(pos)
##   feed(material): keeps the uniforms of art/shaders/underwater_common.gdshaderinc current on your own ShaderMaterial
##   Any SpotLight3D / OmniLight3D near the camera lights up the water by itself; light_volumetric_fog_energy scales its beam (0 = none).
##   Lit windows and hydrothermal vents (WorldGen.vents()) glow into the water by themselves, from up to 80 and 110 m.
##   Bright emissive surfaces (above about 1, linear) carry further through the water than lit ones: that is how lights read from afar.
##   Transparent StandardMaterial3D do not receive haze: call haze_fade(material) once so that they fade out with the visibility instead.

const Surface := preload("res://world/sea_surface.gd")
const EFFECTS: Array[StringName] = [&"narcosis", &"hypoxia", &"co2", &"cns", &"tremor", &"cold", &"pain", &"blackout"]
const MAX_LAMPS := 14
const MAX_HULLS := 3
const TEX_W := 256
const TEX_H := 256
const HULL_BUDGET := 21000                 ## cells of one hull on the GPU; beyond that only the part around the camera

## ext = beam attenuation per metre (r, g, b), tint = colour scattered back, snow = share of flakes, low = extra murk near the ground.
## Deep water is clear: down there darkness limits sight, not murk, so a lamp reaches 20-25 m and a light shows from 60-80 m.
## Red is lost about twice as fast as green, so lamp-lit things are warm close up and turn teal with distance.
const WATERS := {
	&"shelf": {"ext": Vector3(0.096, 0.053, 0.050), "tint": Vector3(0.014, 0.165, 0.225), "snow": 0.55, "low": 0.1},
	&"slope": {"ext": Vector3(0.098, 0.052, 0.046), "tint": Vector3(0.010, 0.120, 0.215), "snow": 0.6, "low": 0.1},
	&"plain": {"ext": Vector3(0.080, 0.042, 0.040), "tint": Vector3(0.010, 0.110, 0.180), "snow": 0.8, "low": 0.35},
	&"vents": {"ext": Vector3(0.084, 0.046, 0.046), "tint": Vector3(0.030, 0.110, 0.105), "snow": 1.0, "low": 1.0},
	&"wall": {"ext": Vector3(0.074, 0.038, 0.034), "tint": Vector3(0.008, 0.100, 0.180), "snow": 0.7, "low": 0.0},
	&"trench": {"ext": Vector3(0.076, 0.040, 0.036), "tint": Vector3(0.010, 0.090, 0.150), "snow": 0.9, "low": 0.3},
}
const VENT_GLOW := Color(8.0, 2.1, 0.40)      ## shimmer of hot water over a vent throat, linear rgb * energy
const VENT_REACH := 11.0
const VENT_CORE := 7.0                         ## m2: the glow is a soft body of water, not a bulb
const VENT_SEEN := 110.0                       ## m: the glow is handed to the water this far out
const SILT := Vector3(0.060, 0.092, 0.080)    ## what stirred-up silt scatters back: grey-brown, not sea blue
const KD := Vector3(0.076, 0.044, 0.030)   ## daylight lost per metre of depth; red is gone first
## Tiers. lamps/windows/vents: lights the water knows about; soft: lamp shadows blur with distance (PCSS, 3 ms in a lit base); ssr: steps of the screen-space
## reflection march, half: at half resolution; ssao/ssil: engine quality (RenderingServer.ENV_SSAO_QUALITY_*); limiter: screen-space
## roughness limiter (keeps glossy metal from sparkling); probes: see art/reflection_probes.gd.
const QUALITY := {
	"low": {"lamps": 4, "windows": 2, "vents": 1, "snow": 2500, "shadow": 28.0, "splits": 1, "shadow_px": 1024,
		"ssr": 16, "half": true, "ssao": 0, "ssil": 0, "limiter": false, "glow_hq": false, "soft": false},
	"medium": {"lamps": 6, "windows": 3, "vents": 2, "snow": 5000, "shadow": 45.0, "splits": 2, "shadow_px": 2048,
		"ssr": 24, "half": true, "ssao": 1, "ssil": 0, "limiter": true, "glow_hq": false, "soft": false},
	"high": {"lamps": 8, "windows": 4, "vents": 2, "snow": 9000, "shadow": 65.0, "splits": 2, "shadow_px": 4096,
		"ssr": 40, "half": true, "ssao": 2, "ssil": 1, "limiter": true, "glow_hq": true, "soft": false},
	"ultra": {"lamps": 10, "windows": 4, "vents": 3, "snow": 12000, "shadow": 80.0, "splits": 4, "shadow_px": 4096,
		"ssr": 64, "half": false, "ssao": 3, "ssil": 2, "limiter": true, "glow_hq": true, "soft": true},
}
## Volumetric light: steps of the lamp beams and of the sunbeams in the sea pass.
const VOLUMETRIC := {"low": [3, 0], "medium": [5, 8], "high": [8, 16]}
const CAMERA_ONLY := 1 << 18               ## art/reflection_probes.gd: things no reflection probe may capture
const SSR_NEAR := 22.0                     ## m from a hull: farther out, the haze eats every reflection, so SSR rests
const BUDGET_MS := 16.0                    ## GPU ms per frame that "auto" reflections may use before ray tracing is given up

class Hull:
	var s: Structure
	var lo := Vector3i.ZERO
	var dim := Vector3i.ZERO
	var off := 0
	var cropped := false
	var anchor := Vector3i.ZERO
## A window or open floor that lets room light out into the sea.
class Pane:
	var s: Structure
	var room: Compartment
	var at := Vector3.ZERO                 ## structure-local centre
	var out := Vector3.ZERO                ## towards the sea

var effect_strength := 1.0
var quality := "medium"
var reflections := "screen"                ## what was asked for: off | screen | hybrid | auto
var reflections_now := "screen"            ## what runs: off | screen | hybrid (auto picks; hybrid falls back without ray tracing)
var ao := "low"                            ## off | low | high: engine SSAO at half resolution, more samples on high
var indirect := false                      ## engine SSIL: light bouncing between nearby surfaces
var volumetric := "medium"                 ## low | medium | high
var cave := 0.0                            ## 0..1, the camera is inside a cave: no daylight reaches it
var storm := 0.0                           ## what the sea shows now, follows set_storm()
var underwater := 1.0                      ## 0..1, the camera is in water (sea or flooded room)
var indoors := 0.0                         ## 0..1, the camera is in the air of a room
var sun: DirectionalLight3D
var environment: Environment

var _world_env: WorldEnvironment
var _pass: MeshInstance3D
var _sea: ShaderMaterial
var _surface: MeshInstance3D
var _snow: MeshInstance3D
var _snow_mat: ShaderMaterial
var _post_layer: CanvasLayer
var _post: ColorRect
var _post_mat: ShaderMaterial
var _caustics: SubViewport
var _caustic_mat: ShaderMaterial
var _fed: Array[ShaderMaterial] = []       ## every material that reads the common uniforms
var _faders: Array[BaseMaterial3D] = []

var _clock := 0.0
var _storm_to := 0.0
var _murk_to := 0.0
var _murk := 0.0
var _drift := Vector3.ZERO
var _ext := Vector3(0.2, 0.078, 0.074)
var _tint := Vector3(0.014, 0.165, 0.225)
var _snow_amt := 0.55
var _down := Vector3.ONE
var _cam_pos := Vector3.INF
var _slow_t := 0.0
var _target := {}

var _fx := PackedFloat32Array()            ## shown strength per EFFECTS entry
var _fx_to := PackedFloat32Array()
var _flash := Color(0, 0, 0, 0)
var _beat := 0.0
var _lens := 0.0
var _wet_t := 0.0                                 ## s the camera has been under water
var _was_wet := true
var _cave_to := 0.0
var _hull_near := INF                      ## m to the nearest hull, from the slow pass
var _watch_t := 0.0                        ## s left of watching the frame time for "auto" reflections
var _watch_ms := 0.0
var _watch_n := 0

var _lights: Array[Light3D] = []           ## every spot and omni light in the tree
var _near: Array[Light3D] = []
var _near_dry := PackedFloat32Array()
var _score := PackedFloat32Array()
var _panes: Array[Pane] = []
var _lit_panes: Array[Pane] = []
var _glow_vents: Array[Vector3] = []       ## vents whose glow the water shows, nearest first
var _room_light := {}                      ## Compartment -> Vector4(light colour * energy, energy)
var _lamp_fx := PackedVector4Array()
var _lamp_n := 0
var _cam_room: Compartment
var _lamp_pos := PackedVector4Array()
var _lamp_dir := PackedVector4Array()
var _lamp_col := PackedVector4Array()
var _room_lit := 0.0
var _room_col := Color(1.0, 0.86, 0.68)

var _hulls: Array[Hull] = []
var _hulls_dirty := true
var _watched: Array[Structure] = []
var _flood_near := false                   ## a room close by holds water: its walls need the caustics too
var _levels := {}                          ## Compartment -> shown local water level
var _cells := PackedFloat32Array()         ## fill, is-room per texel
var _cell_img: Image
var _cell_tex: ImageTexture
var _rows := PackedVector4Array()
var _dims := PackedVector4Array()

# ------------------------------------------------------------------------------------------------- building
func _ready() -> void:
	process_priority = 100                 # after the player and the subs moved the camera
	_fx.resize(EFFECTS.size()); _fx_to.resize(EFFECTS.size())
	_lamp_pos.resize(MAX_LAMPS); _lamp_dir.resize(MAX_LAMPS); _lamp_col.resize(MAX_LAMPS); _lamp_fx.resize(MAX_LAMPS)
	_near_dry.resize(MAX_LAMPS); _score.resize(MAX_LAMPS)
	_rows.resize(MAX_HULLS * 3); _dims.resize(MAX_HULLS)
	_cells.resize(TEX_W * TEX_H * 2)
	_cell_img = Image.create_from_data(TEX_W, TEX_H, false, Image.FORMAT_RGF, _cells.to_byte_array())
	_cell_tex = ImageTexture.create_from_image(_cell_img)
	_make_environment(); _make_sun(); _make_caustics(); _make_sea(); _make_snow(); _make_post()
	haze_fade(Mats.get_mat("glass")); haze_fade(Mats.get_mat("glass_dark"))
	get_tree().node_added.connect(_on_node_added); get_tree().node_removed.connect(_on_node_removed)
	for n in get_tree().root.find_children("*", "Light3D", true, false): _on_node_added(n)
	Events.structure_added.connect(_watch); Events.structure_removed.connect(_unwatch)
	for s: Structure in Sim.structures.values(): _watch(s)
	set_quality(quality)
	_target = WATERS[&"shelf"]
	_process(0.0)

func start(_is_new: bool) -> void:
	_hulls_dirty = true; _cam_pos = Vector3.INF

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added); get_tree().node_removed.disconnect(_on_node_removed)

func _make_environment() -> void:
	var e := Environment.new(); environment = e
	e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK      # the sea pass paints the sky itself
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# a still, soft sky that only metal and glass see: without it every polished part is black
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.86, 0.84, 0.78); sm.sky_horizon_color = Color(0.30, 0.33, 0.34); sm.ground_horizon_color = Color(0.16, 0.18, 0.19)
	sm.ground_bottom_color = Color(0.05, 0.05, 0.05); sm.sun_angle_max = 0.0; sm.energy_multiplier = 1.0
	var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	e.sky = sky; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 5.0       # ACES turns safety orange into red
	e.glow_enabled = true; e.glow_normalized = false; e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.glow_hdr_threshold = 0.85; e.glow_hdr_scale = 2.0; e.glow_bloom = 0.0
	for i in 7: e.set_glow_level(i, [0.0, 0.5, 0.9, 1.0, 0.8, 0.5, 0.0][i])
	# screen-space light: switched on and off by set_quality / set_reflections / set_ao / set_indirect
	e.ssr_fade_in = 0.12; e.ssr_fade_out = 2.2; e.ssr_depth_tolerance = 0.25
	e.ssao_radius = 0.9; e.ssao_intensity = 1.6; e.ssao_power = 1.4; e.ssao_detail = 0.6; e.ssao_horizon = 0.06; e.ssao_sharpness = 0.98
	e.ssao_light_affect = 0.08; e.ssao_ao_channel_affect = 0.6
	e.ssil_radius = 3.0; e.ssil_intensity = 0.9; e.ssil_sharpness = 0.98; e.ssil_normal_rejection = 1.0
	_world_env = WorldEnvironment.new(); _world_env.environment = e; add_child(_world_env)
	get_viewport().use_debanding = true    # dark blue gradients band badly without it

func _make_sun() -> void:
	sun = DirectionalLight3D.new(); sun.name = "Sun"; sun.shadow_enabled = true; sun.shadow_blur = 1.6
	sun.light_angular_distance = 0.0; sun.shadow_opacity = 0.92; sun.directional_shadow_fade_start = 0.75
	sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.4; sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.layers = CAMERA_ONLY                # rooms capture their own lamps, not daylight leaking through the hull
	add_child(sun)

func _make_caustics() -> void:
	_caustics = SubViewport.new(); _caustics.name = "Caustics"; _caustics.size = Vector2i(512, 512); _caustics.disable_3d = true
	_caustics.use_hdr_2d = true; _caustics.transparent_bg = true; _caustics.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_caustics.gui_disable_input = true
	var n := 168; var v := PackedVector2Array(); var idx := PackedInt32Array(); var pos := PackedVector3Array()
	for y in n + 1: for x in n + 1:
		var p := Vector2(x, y) / n * 1.3 - Vector2.ONE * 0.15
		v.append(p); pos.append(Vector3(p.x, p.y, 0) * 512.0)
	for y in n: for x in n:
		var a := y * (n + 1) + x
		idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_TEX_UV] = v; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_caustic_mat = ShaderMaterial.new(); _caustic_mat.shader = load("res://art/shaders/caustics.gdshader")
	var q := MeshInstance2D.new(); q.mesh = m; q.material = _caustic_mat
	_caustics.add_child(q); add_child(_caustics)

func _make_sea() -> void:
	var fn := FastNoiseLite.new(); fn.seed = 11; fn.frequency = 0.016; fn.fractal_octaves = 4
	var img := fn.get_seamless_image(256, 256); img.generate_mipmaps()
	var noise := ImageTexture.create_from_image(img)
	_sea = ShaderMaterial.new(); _sea.shader = load("res://art/shaders/underwater.gdshader"); _sea.render_priority = -128
	_sea.set_shader_parameter("caustic_tex", _caustics.get_texture()); _sea.set_shader_parameter("noise_tex", noise)
	_pass = MeshInstance3D.new(); _pass.name = "SeaPass"
	var quad := QuadMesh.new(); quad.size = Vector2(2, 2); quad.flip_faces = true
	_pass.mesh = quad; _pass.material_override = _sea; _pass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pass.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)      # sits on the camera, so it is always in view
	_pass.layers = CAMERA_ONLY              # a reflection probe would paint the haze of the camera into its room
	add_child(_pass)
	_surface = Surface.new(); _surface.layers = CAMERA_ONLY; add_child(_surface)
	_surface.mat.set_shader_parameter("noise_tex", noise)
	feed(_sea); feed(_surface.mat)

func _make_snow() -> void:
	_snow_mat = ShaderMaterial.new(); _snow_mat.shader = load("res://art/shaders/underwater_snow.gdshader")
	_snow = MeshInstance3D.new(); _snow.name = "MarineSnow"; _snow.material_override = _snow_mat
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _snow.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0); _snow.layers = CAMERA_ONLY
	add_child(_snow); feed(_snow_mat)

func _snow_mesh(n: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	v.resize(n * 4); uv.resize(n * 4); uv2.resize(n * 4); idx.resize(n * 6)
	for i in n:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf()); var k := Vector2(rng.randf(), rng.randf())
		for j in 4:
			v[i * 4 + j] = p; uv2[i * 4 + j] = k
			uv[i * 4 + j] = Vector2(-1.0 if j == 0 or j == 3 else 1.0, -1.0 if j < 2 else 1.0)
		for j in 6: idx[i * 6 + j] = i * 4 + [0, 1, 2, 0, 2, 3][j]
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _make_post() -> void:
	_post_layer = CanvasLayer.new(); _post_layer.name = "Body"; _post_layer.layer = -10
	_post = ColorRect.new(); _post.set_anchors_preset(Control.PRESET_FULL_RECT); _post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new(); _post_mat.shader = load("res://art/shaders/post.gdshader"); _post.material = _post_mat
	_post_mat.set_shader_parameter("noise_tex", _sea.get_shader_parameter("noise_tex"))
	_post.visible = false
	_post_layer.add_child(_post); add_child(_post_layer)

# ------------------------------------------------------------------------------------------------- for others
func set_effects(e: Dictionary) -> void:
	for i in EFFECTS.size(): _fx_to[i] = clampf(float(e.get(EFFECTS[i], e.get(String(EFFECTS[i]), 0.0))), 0.0, 1.0)

func flash(color: Color, strength: float) -> void:
	var a := clampf(strength, 0.0, 1.0)
	if a >= _flash.a: _flash = Color(color.r, color.g, color.b, a)

func set_storm(amount: float) -> void: _storm_to = clampf(amount, 0.0, 1.0)
## Stirred-up silt everywhere (quakes, storms, blasts).
func set_murk(amount: float) -> void: _murk_to = clampf(amount, 0.0, 1.0)

func set_quality(level: String) -> void:
	if not QUALITY.has(level): level = "medium"
	var was := quality
	quality = level
	var q: Dictionary = QUALITY[level]
	if was != level or _snow.mesh == null: _snow.mesh = _snow_mesh(q.snow)
	RenderingServer.environment_glow_set_use_bicubic_upscale(q.glow_hq)
	RenderingServer.directional_shadow_atlas_set_size(q.shadow_px, true)
	match int(q.splits):
		1: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		2: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = q.shadow
	environment.ssr_max_steps = q.ssr
	RenderingServer.environment_set_ssr_half_size(q.half)
	RenderingServer.environment_set_ssil_quality(q.ssil, true, 0.5, 2 if q.ssil < 2 else 3, 30.0, 90.0)
	RenderingServer.screen_space_roughness_limiter_set_active(q.limiter, 0.25, 0.18)
	var probes := Game.sys("probes")
	if probes and probes.has_method("set_quality"): probes.call("set_quality", level)
	_apply_light()

## "off", "screen" (screen-space reflections), "hybrid" (screen space first, hardware ray tracing where the screen has no answer,
## the room probes and the sky last) or "auto" (hybrid while the frame stays within budget, else screen). Hybrid without a working
## ray tracer runs as screen.
func set_reflections(mode: String) -> void:
	if not mode in ["off", "screen", "hybrid", "auto"]: mode = "screen"
	reflections = mode
	var want := mode
	if mode == "auto": want = "hybrid"
	if want == "hybrid" and not rt_ready(): want = "screen"
	_run_reflections(want)
	_watch_t = 8.0 if mode == "auto" and want == "hybrid" else 0.0; _watch_ms = 0.0; _watch_n = 0
	if _watch_t > 0.0: RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

## Is the hardware ray tracer there and working?
func rt_ready() -> bool:
	var rt := Game.sys("rt")
	return rt != null and rt.has_method("supported") and rt.has_method("set_mode") and bool(rt.call("supported"))

func _run_reflections(mode: String) -> void:
	reflections_now = mode
	var rt := Game.sys("rt")
	if rt and rt.has_method("set_mode"): rt.call("set_mode", 1 if mode == "hybrid" else 0)
	_apply_light()

func set_ao(level: String) -> void:
	ao = level if level in ["off", "low", "high"] else "low"
	_apply_light()
func set_indirect(on: bool) -> void:
	indirect = on; _apply_light()
func set_volumetric(level: String) -> void:
	volumetric = level if VOLUMETRIC.has(level) else "medium"
	_apply_light()

## What the picture is running now, for the settings window and the tests.
func graphics() -> Dictionary:
	return {"quality": quality, "reflections": reflections, "reflections_now": reflections_now, "ao": ao, "indirect": indirect, "volumetric": volumetric,
		"ssr": environment.ssr_enabled, "ssao": environment.ssao_enabled, "ssil": environment.ssil_enabled, "cave": cave}

func _apply_light() -> void:
	var q: Dictionary = QUALITY[quality]
	environment.ssr_enabled = reflections_now != "off" and _hull_near < SSR_NEAR
	environment.ssao_enabled = ao != "off"
	RenderingServer.environment_set_ssao_quality(maxi(q.ssao, 2) if ao == "high" else 0, true, 0.5, 2 if ao == "high" else 1, 30.0, 90.0)
	environment.ssil_enabled = indirect
	var v: Array = VOLUMETRIC[volumetric]
	_sea.set_shader_parameter("lamp_steps", v[0]); _sea.set_shader_parameter("shaft_steps", v[1])

## World y of the sea surface over a point, waves included.
func surface_height(pos: Vector3) -> float: return _surface.height(pos.x, pos.z, _clock)
## Metres until things vanish in the haze.
func visibility() -> float: return 3.0 / maxf(_ext.y, 0.01)
## 0..1 daylight at a point right now.
func daylight(pos: Vector3) -> float: return clampf(exp(-KD.y * maxf(0.0, -pos.y)) * _down.y, 0.0, 1.0)

func feed(m: ShaderMaterial) -> void:
	if m in _fed: return
	_fed.append(m); m.set_shader_parameter("cell_tex", _cell_tex)
func unfeed(m: ShaderMaterial) -> void: _fed.erase(m)

func haze_fade(m: BaseMaterial3D) -> void:
	if m in _faders: return
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; _faders.append(m)
	m.distance_fade_min_distance = visibility(); m.distance_fade_max_distance = visibility() * 0.3

# ------------------------------------------------------------------------------------------------- lamps
func _on_node_added(n: Node) -> void:
	if (n is SpotLight3D or n is OmniLight3D) and not n in _lights: _lights.append(n)
func _on_node_removed(n: Node) -> void:
	if n is SpotLight3D or n is OmniLight3D: _lights.erase(n); _near.erase(n)

func _comp_at(p: Vector3) -> Compartment:
	for s: Structure in Sim.structures.values():
		if s.compartments.is_empty(): continue
		var c := s.comp_at_local(s.to_local(p))
		if c: return c
	return null

## Lamp visuals ask for soft (PCSS) shadows by themselves; here only the ultra tier pays for them.
func _soften(l: Light3D, on: bool) -> void:
	if l.light_size > 0.0:
		if on: return
		l.set_meta(&"soft_size", l.light_size); l.light_size = 0.0
	elif on and l.shadow_enabled and l.has_meta(&"soft_size"): l.light_size = l.get_meta(&"soft_size")

static func _range_of(l: Light3D) -> float: return (l as SpotLight3D).spot_range if l is SpotLight3D else (l as OmniLight3D).omni_range

## The lamps and lit windows that matter most for the view; also how well every room is lit.
func _pick_lamps(cam: Vector3, room: Compartment) -> void:
	var limit: int = QUALITY[quality].lamps; var soft: bool = QUALITY[quality].soft
	var reach := visibility() * 1.6 + 12.0
	_near.clear(); _room_light.clear()
	for l in _lights:
		_soften(l, soft)
		if l.light_energy <= 0.01 or not l.is_visible_in_tree(): continue
		var at := l.global_position; var d := at.distance_to(cam); var r := _range_of(l)
		if d - r > reach: continue
		var c := _comp_at(at); var dry := c != null and not c.flooded()
		if l is OmniLight3D and c:
			var lc := l.light_color.srgb_to_linear(); var e := l.light_energy
			_room_light[c] = _room_light.get(c, Vector4.ZERO) + Vector4(lc.r * e, lc.g * e, lc.b * e, e) * minf(1.0, r / 5.0)
			if dry and c != room: continue               # stays behind its walls; its windows are handled below
		if l.distance_fade_enabled and d > l.distance_fade_begin + l.distance_fade_length: continue
		var sc := l.light_energy * r * r / (d * d + 9.0) * (1.6 if l is SpotLight3D else 1.0)
		var i := _near.size()
		if i >= limit:
			if sc <= _score[limit - 1]: continue
			i = limit - 1; _near.resize(limit - 1)
		while i > 0 and _score[i - 1] < sc: _score[i] = _score[i - 1]; i -= 1
		_near.insert(i, l); _score[i] = sc
	for i in _near.size():
		var c := _comp_at(_near[i].global_position)
		_near_dry[i] = 1.0 if c and not c.flooded() else 0.0
	var here: Vector4 = _room_light.get(room, Vector4.ZERO) if room else Vector4.ZERO
	var size_ := pow(maxf(1.0, room.cells.size()), 0.6) if room else 1.0
	_room_lit = lerpf(_room_lit, clampf(here.w * 1.1 / size_, 0.0, 1.0), 0.35)
	if here.w > 0.02: _room_col = _room_col.lerp(Color(here.x / here.w, here.y / here.w, here.z / here.w), 0.35)
	_pick_panes(cam); _pick_vents(cam)

func _pick_vents(cam: Vector3) -> void:
	_glow_vents.clear()
	var limit: int = QUALITY[quality].vents; var far := PackedFloat32Array()
	for v in WorldGen.vents():
		var d := v.distance_squared_to(cam)
		if d > VENT_SEEN * VENT_SEEN: continue
		var i := 0
		while i < _glow_vents.size() and far[i] < d: i += 1
		if i >= limit: continue
		_glow_vents.insert(i, v); far.insert(i, d)
		if _glow_vents.size() > limit: _glow_vents.resize(limit); far.resize(limit)

func _pick_panes(cam: Vector3) -> void:
	_lit_panes.clear()
	var limit: int = QUALITY[quality].windows; var far := PackedFloat32Array()
	for p in _panes:
		if not _room_light.has(p.room): continue
		var w := p.s.xform * p.at; var d := w.distance_squared_to(cam)
		if d > 6400.0: continue                                                     # a lit window shows from 80 m in the dark
		d *= 1.0 if (p.s.xform.basis * p.out).dot(cam - w) > -1.0 else 3.0        # windows we can look at come first
		var i := 0
		while i < _lit_panes.size() and far[i] < d: i += 1
		if i >= limit: continue
		_lit_panes.insert(i, p); far.insert(i, d)
		if _lit_panes.size() > limit: _lit_panes.resize(limit); far.resize(limit)

func _fill_lamps(cam: Vector3) -> void:
	var n := 0
	for l in _near:
		var p := l.global_position; var c := l.light_color.srgb_to_linear(); var e := l.light_energy
		var mine := lerpf(0.018, 1.0, smoothstep(0.6, 6.0, p.distance_to(cam)))     # a lamp on your own helmet must not blind you
		var fog := l.light_volumetric_fog_energy
		if l is SpotLight3D:
			var s := l as SpotLight3D; var f := -s.global_basis.z.normalized(); var a := deg_to_rad(minf(s.spot_angle, 85.0) * (0.66 if s.light_projector else 1.0))   # a shaped beam: its weak skirt shows on rock, not in the water
			_lamp_pos[n] = Vector4(p.x, p.y, p.z, s.spot_range); _lamp_dir[n] = Vector4(f.x, f.y, f.z, cos(a))
			_lamp_col[n] = Vector4(c.r * e, c.g * e, c.b * e, cos(a * 0.35)); _lamp_fx[n] = Vector4(mine * fog, 1.0, 0, 0)
		else:
			_lamp_pos[n] = Vector4(p.x, p.y, p.z, (l as OmniLight3D).omni_range); _lamp_dir[n] = Vector4(0, 0, 0, -2.0)
			var open := 1.0 - _near_dry[n]
			_lamp_col[n] = Vector4(c.r * e, c.g * e, c.b * e, 0.25); _lamp_fx[n] = Vector4(mine * fog * open, open, 0, 0)
		n += 1
	for p in _lit_panes:
		if not _room_light.has(p.room) or n >= MAX_LAMPS: continue
		var q: Vector4 = _room_light[p.room]; var k := 1.1 / pow(maxf(1.0, p.room.cells.size()), 0.6)
		var o := (p.s.xform.basis * p.out).normalized(); var at := p.s.xform * (p.at - p.out * 1.1)
		k *= lerpf(0.85, 0.25, daylight(at))              # nobody sees a lit window glow at noon
		if p.room == _cam_room: k *= 0.06                  # you do not see your own light leave
		_lamp_pos[n] = Vector4(at.x, at.y, at.z, 9.0); _lamp_dir[n] = Vector4(o.x, o.y, o.z, 0.72)
		_lamp_col[n] = Vector4(q.x * k * 2.4, q.y * k * 1.0, q.z * k * 0.5, 0.98); _lamp_fx[n] = Vector4(1.0, 1.0, 0, 0)
		n += 1
	for v in _glow_vents:
		if n >= MAX_LAMPS: break
		var at := v + Vector3(0, 1.1, 0); var flick := 0.86 + 0.09 * sin(_clock * 1.7 + v.x) + 0.05 * sin(_clock * 4.3 + v.z)
		flick *= 1.0 - 0.8 * clampf(daylight(at) * 4.0, 0.0, 1.0)                  # lost in daylight
		_lamp_pos[n] = Vector4(at.x, at.y, at.z, VENT_REACH); _lamp_dir[n] = Vector4(0, 0, 0, -2.0)
		_lamp_col[n] = Vector4(VENT_GLOW.r * flick, VENT_GLOW.g * flick, VENT_GLOW.b * flick, VENT_CORE); _lamp_fx[n] = Vector4(1.0, 1.0, 0, 0)
		n += 1
	_lamp_n = n

# ------------------------------------------------------------------------------------------------- hull interiors on the GPU
func _watch(s: Structure) -> void:
	if s in _watched: return
	_watched.append(s); s.compartments_changed.connect(_mark_hulls); _hulls_dirty = true
func _unwatch(s: Structure) -> void:
	_watched.erase(s); _hulls_dirty = true
	if s.compartments_changed.is_connected(_mark_hulls): s.compartments_changed.disconnect(_mark_hulls)
func _mark_hulls() -> void: _hulls_dirty = true

func _hull_distance(s: Structure, cam: Vector3) -> float:
	var best := INF
	for c in s.compartments:
		best = minf(best, (s.xform * Structure.cell_center(c.cells[0])).distance_squared_to(cam))
	return sqrt(best)

## Picks the nearest hulls; rebuilds the cell texture when the choice or a room changed.
func _pick_hulls(cam: Vector3) -> void:
	var best: Array[Structure] = []; var dist := PackedFloat32Array()
	var nearest := INF
	for s: Structure in Sim.structures.values():
		if s.compartments.is_empty(): continue
		var d := _hull_distance(s, cam)
		nearest = minf(nearest, d)
		if d > 260.0: continue
		var i := 0
		while i < best.size() and dist[i] < d: i += 1
		best.insert(i, s); dist.insert(i, d)
	if best.size() > MAX_HULLS: best.resize(MAX_HULLS)
	var ssr_was := _hull_near < SSR_NEAR
	_hull_near = nearest
	if ssr_was != (_hull_near < SSR_NEAR): _apply_light()
	var same := best.size() == _hulls.size()
	for h in _hulls:
		if not h.s in best: same = false
		elif h.cropped:
			var off := (Structure.cell_of(h.s.to_local(cam)) - h.anchor).abs()
			if maxi(off.x, off.z) > 6 or off.y > 3: same = false
	if same and not _hulls_dirty: return
	_hulls_dirty = false; _hulls.clear(); _panes.clear(); _cells.fill(0.0)
	var used := 0; var old := _levels; _levels = {}
	for s in best:
		var h := Hull.new(); h.s = s
		var lo := Vector3i.ONE * (1 << 20); var hi := -lo
		for c: Vector3i in s.cell_comp: lo = lo.min(c); hi = hi.max(c)
		lo -= Vector3i.ONE; hi += Vector3i.ONE                # a rim of sea, so that moon pools and hatches show their surface
		var n := hi - lo + Vector3i.ONE
		if n.x * n.y * n.z > HULL_BUDGET:
			h.cropped = true; h.anchor = Structure.cell_of(s.to_local(cam))
			lo = lo.max(h.anchor - Vector3i(18, 7, 18)); hi = hi.min(h.anchor + Vector3i(18, 7, 18)); n = hi - lo + Vector3i.ONE
			if n.x < 1 or n.y < 1 or n.z < 1: continue
		if used + n.x * n.y * n.z > TEX_W * TEX_H: continue
		h.lo = lo; h.dim = n; h.off = used; used += n.x * n.y * n.z
		_hulls.append(h)
		for c in s.compartments:
			_levels[c] = old.get(c, _level_of(c)); _write_room(h, c)
		_find_panes(s)
	_upload_cells()

func _find_panes(s: Structure) -> void:
	for key: Vector4i in s.panels:
		var d: Dictionary = (s.panels[key] as Panel3).def
		if not d.get("transparent", false) and not d.get("always_open", false): continue
		var c := Structure.face_cells(key); var a := s.comp_at_local(Structure.cell_center(c[0])); var b := s.comp_at_local(Structure.cell_center(c[1]))
		if (a == null) == (b == null): continue
		var p := Pane.new(); p.s = s; p.room = a if a else b; p.at = Structure.face_center(key)
		p.out = Vector3(Structure.axis_vec(key.w)) * (1.0 if a else -1.0); _panes.append(p)

func _level_of(c: Compartment) -> float:
	if c.flooded(): return (c.y_min + c.layers.size()) * Defs.CELL
	return c.level() if c.water > 0.02 else c.y_min * Defs.CELL
func _write_room(h: Hull, comp: Compartment) -> void:
	var level: float = _levels[comp]
	for c in comp.cells:
		var q := c - h.lo
		if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= h.dim.x or q.y >= h.dim.y or q.z >= h.dim.z: continue
		var i := (h.off + q.x + (q.y + q.z * h.dim.y) * h.dim.x) * 2
		_cells[i] = clampf(level / Defs.CELL - c.y, 0.0, 1.0); _cells[i + 1] = 1.0
func _upload_cells() -> void:
	_cell_img.set_data(TEX_W, TEX_H, false, Image.FORMAT_RGF, _cells.to_byte_array()); _cell_tex.update(_cell_img)

## Water in rooms rises smoothly between simulation steps.
func _move_levels(dt: float) -> void:
	var changed := false; _flood_near = false
	for h in _hulls:
		for c in h.s.compartments:
			if not _levels.has(c): continue
			if c.water > 0.2: _flood_near = true
			var cur: float = _levels[c]; var to := _level_of(c)
			if absf(to - cur) < 0.0015: continue
			_levels[c] = to if absf(to - cur) > 2.0 else lerpf(cur, to, minf(1.0, dt * 9.0))
			_write_room(h, c); changed = true
	if changed: _upload_cells()

func _fill_hulls() -> void:
	for i in _hulls.size():
		var h := _hulls[i]; var t := h.s.xform.affine_inverse(); var k := 1.0 / Defs.CELL
		for r in 3: _rows[i * 3 + r] = Vector4(t.basis.x[r] * k, t.basis.y[r] * k, t.basis.z[r] * k, t.origin[r] * k - h.lo[r])
		_dims[i] = Vector4(h.dim.x, h.dim.y, h.dim.z, h.off)

# ------------------------------------------------------------------------------------------------- every frame
static func _exp3(v: Vector3) -> Vector3: return Vector3(exp(v.x), exp(v.y), exp(v.z))
static func _srgb(v: Vector3) -> Color: return Color(maxf(v.x, 0.0), maxf(v.y, 0.0), maxf(v.z, 0.0)).linear_to_srgb()
static func _peak(v: Vector3) -> float: return maxf(maxf(v.x, v.y), maxf(v.z, 1e-6))

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var at := cam.global_position
	var jumped := _cam_pos == Vector3.INF or at.distance_to(_cam_pos) > 25.0
	_cam_pos = at
	_clock += dt; _drift += Ocean.current(at, Sim.time) * dt * 0.35
	storm = _storm_to if jumped else move_toward(storm, _storm_to, dt * 0.12)
	_murk = _murk_to if jumped else move_toward(_murk, _murk_to, dt * 0.25)
	_surface.set_storm(storm)

	var m := Sim.sample(at)
	var sea_y := surface_height(at)
	var wet := m.wet if m.comp else at.y < sea_y
	var room := m.comp; _cam_room = room
	_slow_t -= dt
	if _slow_t <= 0.0 or jumped:
		_slow_t = 0.12
		_target = WATERS[WorldGen.biome(at.x, at.z)]
		_pick_hulls(at); _pick_lamps(at, room)
		var caves := Game.sys("caves")
		_cave_to = 1.0 if caves and caves.has_method("inside") and bool(caves.call("inside", at)) else 0.0
	cave = _cave_to if jumped else move_toward(cave, _cave_to, dt * 0.7)
	if _watch_t > 0.0: _watch_budget(dt)
	_move_levels(dt)
	_blend_water(at, dt, jumped)
	_state(wet, room != null, dt, jumped)
	_daylight(at, sea_y)
	_push(at, sea_y, m.surface_y if room else sea_y)
	_body(dt)

## "auto" reflections: after a settling moment, the GPU time of a few seconds decides whether ray tracing stays.
func _watch_budget(dt: float) -> void:
	_watch_t -= dt
	if _watch_t < 5.0:
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		if ms > 0.0: _watch_ms += ms; _watch_n += 1
	if _watch_t > 0.0: return
	if _watch_n > 30 and _watch_ms / _watch_n > BUDGET_MS and reflections == "auto": _run_reflections("screen")

func _blend_water(at: Vector3, dt: float, jumped: bool) -> void:
	var k := 1.0 if jumped else 1.0 - exp(-dt * 0.5)
	var dep := maxf(0.0, -at.y)
	var near := exp(-maxf(0.0, at.y - WorldGen.height(at.x, at.z)) / 22.0)
	var low: float = _target.low * near
	var thick := 1.0 + low * 0.35 + storm * 0.9 * exp(-dep / 40.0) + _murk * (1.3 + 2.4 * near)      # silt hangs low
	_ext = _ext.lerp((_target.ext as Vector3) * thick, k)
	_tint = _tint.lerp((_target.tint as Vector3).lerp(SILT, minf(_murk * 0.75, 0.75)), k)
	_snow_amt = lerpf(_snow_amt, clampf(_target.snow + storm * 0.2 + _murk * 0.4, 0.0, 1.0), k)
	for f in _faders: f.distance_fade_min_distance = visibility(); f.distance_fade_max_distance = visibility() * 0.3

func _state(wet: bool, in_room: bool, dt: float, jumped: bool) -> void:
	var k := 1.0 if jumped else 1.0 - exp(-dt * 7.0)
	underwater = lerpf(underwater, 1.0 if wet else 0.0, k)
	indoors = lerpf(indoors, 1.0 if in_room and not wet else 0.0, k)
	if _was_wet and not wet and not jumped and _wet_t > 0.4: _lens = 1.0       # a real swim, not one frame of water
	_wet_t = minf(_wet_t + dt, 10.0) if wet else 0.0
	_was_wet = wet
	_lens = 0.0 if wet else maxf(0.0, _lens - dt * 0.42)

## Sun, ambient light and exposure from the time of day, the depth and where the camera is.
func _daylight(at: Vector3, sea_y: float) -> void:
	var day := Game.sun(); var ph := Game.day_phase(); var dep := maxf(0.0, sea_y - at.y)
	var el := (ph - 0.25) * TAU
	var alt := maxf(sin(el), 0.0)
	var air := Vector3(cos(el) * 0.85, maxf(sin(el), 0.06), 0.42).normalized() if sin(el) > -0.05 else Vector3(-0.35, 0.8, -0.3).normalized()
	var h := Vector2(air.x, air.z) / 1.33                       # sunlight is always steep once it is in the water
	var uw := Vector3(h.x, sqrt(maxf(0.0, 1.0 - h.length_squared())), h.y)
	var warm := Vector3(1.0, 0.94, 0.84).lerp(Vector3(1.0, 0.62, 0.36), clampf(1.0 - alt * 2.4, 0.0, 1.0))
	var clear := 1.0 - 0.62 * storm
	_down = warm * day * 1.5 * clear + Vector3(0.007, 0.014, 0.020)
	var lit := 1.0 - 0.985 * cave                                # a cave is lit by lamps, glow and the diver alone
	var here := _down * _exp3(-KD * dep) * lit
	var dir := uw if at.y < sea_y else air
	sun.basis = Basis.looking_at(-dir, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)
	var beam := here * 1.9 * (1.0 - storm * 0.5)
	sun.light_color = _srgb(beam / _peak(beam)); sun.light_energy = _peak(beam)
	sun.visible = sun.light_energy > 0.004
	sun.shadow_enabled = sun.light_energy > 0.02
	# ambient: scattered daylight outside, lamp bounce inside
	var sky := here * Vector3(0.28, 0.44, 0.50) + Vector3(0.0009, 0.0021, 0.0028) * (1.0 - 0.8 * cave)
	if at.y > sea_y: sky = (_down * Vector3(0.42, 0.5, 0.6)) * (1.0 - storm * 0.3)
	var rc := _room_col.srgb_to_linear()
	var inside := Vector3(rc.r, rc.g, rc.b).lerp(Vector3(0.8, 0.8, 0.78), 0.45) * (0.012 + 0.15 * _room_lit) + Vector3(0.006, 0.008, 0.009) + here * 0.05
	var amb := sky.lerp(inside, indoors)
	environment.ambient_light_color = _srgb(amb / _peak(amb)); environment.ambient_light_energy = _peak(amb)
	environment.background_energy_multiplier = lerpf(minf(_peak(here) * 0.5 + 0.02, 0.6), 0.05 + 0.32 * _room_lit, indoors)
	# the eye opens as the daylight goes, so a lamp reads in the deep; the dark water stays dark because nothing lights it
	var open := clampf(pow(0.55 / (here.y + 0.012), 0.28), 1.0, 2.5)
	environment.tonemap_exposure = lerpf(open, 0.95, indoors)
	environment.glow_intensity = lerpf(0.34, 0.2, indoors)
	# sky colours
	var dusk := clampf(1.0 - absf(sin(el)) * 3.2, 0.0, 1.0) * (1.0 - storm)
	var lum := clampf(day * 1.1, 0.0, 1.0)
	var top := Vector3(0.06, 0.20, 0.52) * lum + Vector3(0.002, 0.004, 0.009)
	var hor := (Vector3(0.40, 0.60, 0.76) * lum + Vector3(0.004, 0.008, 0.014)).lerp(Vector3(0.85, 0.36, 0.14) * maxf(lum, 0.25), dusk * 0.75)
	var grey := (hor.x + hor.y + hor.z) / 3.0
	top = top.lerp(Vector3.ONE * grey * 0.42, storm * 0.85); hor = hor.lerp(Vector3.ONE * grey * 0.6, storm * 0.85)
	for sm: ShaderMaterial in [_sea, _surface.mat]:
		sm.set_shader_parameter("sky_top", top); sm.set_shader_parameter("sky_hor", hor); sm.set_shader_parameter("sun_dir", air)
		sm.set_shader_parameter("sky_sun", warm * day * 2.2); sm.set_shader_parameter("night", clampf(1.0 - day * 6.0, 0.0, 1.0) * (1.0 - storm))
	for fm in _fed:
		fm.set_shader_parameter("sun_uw", uw)
	# things only daylight can do
	var bright := clampf(_down.y / 1.4, 0.0, 1.0)
	var near_top := dep < 48.0 and bright > 0.03 and cave < 0.98
	_caustics.render_target_update_mode = SubViewport.UPDATE_ALWAYS if near_top or _flood_near else SubViewport.UPDATE_DISABLED
	_sea.set_shader_parameter("caustic", 0.95 * smoothstep(0.03, 0.4, bright) * clear * (1.0 - cave) if near_top else 0.0)
	var rays: bool = dep < 125.0 and bright > 0.03 and VOLUMETRIC[volumetric][1] > 0 and cave < 0.98     # sunbeams show far deeper than the net on the floor
	_sea.set_shader_parameter("shafts", 0.55 * (1.0 - smoothstep(60.0, 125.0, dep)) * clear * smoothstep(0.05, 0.5, bright) * (1.0 - cave) if rays else 0.0)
	_surface.visible = dep < 130.0 and cave < 0.98

func _push(at: Vector3, sea_y: float, lens_y: float) -> void:
	_fill_lamps(at); _fill_hulls()
	var glow := Vector3(0.00035, 0.0013, 0.0019) * (1.0 - 0.7 * cave)
	var down := _down * (1.0 - 0.985 * cave)                                     # cave water scatters no daylight back
	for m in _fed:
		m.set_shader_parameter("ext", _ext); m.set_shader_parameter("kd", KD); m.set_shader_parameter("down", down); m.set_shader_parameter("tint", _tint)
		m.set_shader_parameter("deep_glow", glow); m.set_shader_parameter("sea_h", sea_y); m.set_shader_parameter("wtime", _clock); m.set_shader_parameter("storm", storm)
		m.set_shader_parameter("waves", _surface.waves)
		m.set_shader_parameter("lamp_pos", _lamp_pos); m.set_shader_parameter("lamp_dir", _lamp_dir); m.set_shader_parameter("lamp_col", _lamp_col); m.set_shader_parameter("lamp_fx", _lamp_fx)
		m.set_shader_parameter("lamp_n", _lamp_n)
		m.set_shader_parameter("st_row", _rows); m.set_shader_parameter("st_dim", _dims); m.set_shader_parameter("st_n", _hulls.size())
	var rc := _room_col.srgb_to_linear(); var lit := maxf(_room_lit, 0.25)
	_sea.set_shader_parameter("room_water", Vector3(0.022, 0.085, 0.066) * lit * Vector3(rc.r, 1.0, 1.0) + Vector3(0.001, 0.0025, 0.003))
	_sea.set_shader_parameter("room_air", Vector3(rc.r, rc.g, rc.b) * (0.02 + 0.45 * _room_lit))
	_sea.set_shader_parameter("lens_y", lens_y)
	_sea.set_shader_parameter("outside_dim", 0.7)
	_surface.global_position = Vector3(at.x, 0.0, at.z); _pass.global_position = at; _snow.global_position = at
	_snow.visible = at.y < sea_y + 14.0
	_snow_mat.set_shader_parameter("cam", at); _snow_mat.set_shader_parameter("drift", _drift); _snow_mat.set_shader_parameter("amount", _snow_amt)
	_snow_mat.set_shader_parameter("glow", smoothstep(150.0, 420.0, -at.y))
	_caustic_mat.set_shader_parameter("t", _clock)

func _body(dt: float) -> void:
	var any := _lens > 0.01 or _flash.a > 0.004
	for i in EFFECTS.size():
		_fx[i] = lerpf(_fx[i], _fx_to[i], 1.0 - exp(-dt * 3.5)) if dt > 0.0 else _fx_to[i]
		if _fx[i] > 0.004: any = true
	_flash.a = maxf(0.0, _flash.a * exp(-dt * 4.0) - dt * 0.02)
	_post.visible = any
	if not any: return
	_beat = fposmod(_beat + dt * (1.05 + _fx[2] * 0.8 + _fx[6] * 0.5), 1.0)
	_post_mat.set_shader_parameter("pulse", exp(-_beat * 5.0) + 0.6 * exp(-absf(_beat - 0.27) * 14.0))
	_post_mat.set_shader_parameter("t", fposmod(_clock, 3600.0))
	for i in EFFECTS.size():
		var keep := 1.0 if EFFECTS[i] == &"blackout" else effect_strength     # going dark is information, not a visual nuisance
		_post_mat.set_shader_parameter(EFFECTS[i], _fx[i] * keep)
	_post_mat.set_shader_parameter("lens", _lens * effect_strength)
	var fc := _flash; fc.a *= lerpf(0.35, 1.0, effect_strength)
	_post_mat.set_shader_parameter("flash", fc)
