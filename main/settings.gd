class_name Settings
extends RefCounted
## The player's preferences, kept in user://settings.cfg. Settings.apply() at boot also starts the helpers that live as long as the program
## (autosave, recorder), and everything is applied again whenever a game scene has started.
##   Settings.value("comfort/subtitles")    Settings.put("video/fov", 80.0)    Settings.save()
## Sound buses are found by name, so a new bus gets its own slider by itself.
## Graphics: video/quality is a preset (low medium high ultra) that also sets the detail options of PRESETS; each can then be changed alone.
##   reflections: auto (ray traced while the frame budget holds, else screen space) | off | screen | hybrid (screen space + ray tracing)
##   ao: off | low (contact shading) | high (SSAO)    indirect: SSIL    volumetric: low | medium | high    probes: room reflection probes
##   scale: share of the screen's resolution the 3D picture is drawn at; every preset has its own (a lit base costs per pixel)
##   upscale: off | fsr1 | fsr2, how it is brought back up    aa: off | fxaa | smaa | taa | msaa2 | msaa4
const DEFAULTS := {
	"video/mode": "fullscreen", "video/vsync": true, "video/fps_cap": 0, "video/scale": 0.77, "video/quality": "high", "video/fov": 75.0, "video/brightness": 1.0, "video/ui_scale": 1.0,
	"video/reflections": "auto", "video/ao": "high", "video/indirect": false, "video/volumetric": "high", "video/probes": true, "video/upscale": "fsr1", "video/aa": "smaa",
	"video/graphics": 3,
	"controls/sensitivity": 1.0, "controls/invert_y": false,
	"game/quick_build": false,
	"comfort/effects": 1.0, "comfort/motion": 1.0, "comfort/subtitles": true,
}
const PRESETS := {
	"low": {"video/reflections": "off", "video/ao": "off", "video/indirect": false, "video/volumetric": "low", "video/probes": true, "video/aa": "fxaa", "video/scale": 0.5},
	"medium": {"video/reflections": "screen", "video/ao": "low", "video/indirect": false, "video/volumetric": "medium", "video/probes": true, "video/aa": "fxaa", "video/scale": 0.62},
	"high": {"video/reflections": "auto", "video/ao": "high", "video/indirect": false, "video/volumetric": "high", "video/probes": true, "video/aa": "smaa", "video/scale": 0.77},
	"ultra": {"video/reflections": "auto", "video/ao": "high", "video/indirect": true, "video/volumetric": "high", "video/probes": true, "video/aa": "smaa", "video/scale": 1.0},
}
const RT_PATH := "res://render/rt/rt_reflections.gd"
const SENSITIVITY := 0.0022                   ## radians per pixel at 1.0, the player's own default
const HELPERS := {"Autosave": "res://main/autosave.gd", "Recorder": "res://main/recorder.gd"}      ## children of Game

static var path := "user://settings.cfg"
static var _v := {}
static var _keys := {}                        ## action -> code as in InputActions.LIST, only what differs from the default
static var _loaded := false
static var _bus_db := {}                      ## bus name -> volume the sound designer gave it

static func load() -> void:
	_v = DEFAULTS.duplicate(); _keys = {}; _loaded = true
	var c := ConfigFile.new()
	if c.load(path) != OK: return
	for s in c.get_sections():
		for k in c.get_section_keys(s):
			var v: Variant = c.get_value(s, k)
			if s == "keys":
				if InputActions.LIST.has(k) and v is int: _keys[k] = v
				continue
			var id := "%s/%s" % [s, k]
			if s == "sound" or (DEFAULTS.has(id) and (typeof(v) == typeof(DEFAULTS[id]) or v is int and DEFAULTS[id] is float)): _v[id] = v
	# files from before the graphics page wrote the old default, medium, without anybody choosing it; older pages had no scale per preset
	if int(c.get_value("video", "graphics", 0)) < 3:
		var level: String = _v["video/quality"]; var scale: float = _v["video/scale"]
		if not c.has_section_key("video", "graphics") and level == "medium" or not PRESETS.has(level): level = DEFAULTS["video/quality"]
		_loaded = true; set_preset(level); _v["video/scale"] = minf(scale, _v["video/scale"]) if c.has_section_key("video", "scale") else _v["video/scale"]
		_v["video/graphics"] = 3
	for id: String in ["video/quality", "video/reflections", "video/ao", "video/volumetric", "video/upscale", "video/aa"]:
		if not String(_v[id]) in _choices(id): _v[id] = DEFAULTS[id]

static func save() -> bool:
	_ensure()
	var c := ConfigFile.new()
	for id: String in _v: c.set_value(id.get_slice("/", 0), id.get_slice("/", 1), _v[id])
	for a: String in _keys: c.set_value("keys", a, _keys[a])
	return c.save(path) == OK

static func _ensure() -> void: if not _loaded: Settings.load()
static func value(id: String) -> Variant:
	_ensure()
	return _v.get(id, DEFAULTS.get(id, 1.0))
static func put(id: String, v: Variant) -> void:
	_ensure(); _v[id] = v
static func reset(section: String) -> void:
	_ensure()
	if section == "keys": _keys = {}; return
	if section == "graphics":
		for id: String in PRESETS["high"].keys() + ["video/quality", "video/upscale"]: _v[id] = DEFAULTS[id]
		return
	for id: String in _v.keys():
		if id.begins_with(section + "/"): _v.erase(id)
	for id: String in DEFAULTS:
		if id.begins_with(section + "/"): _v[id] = DEFAULTS[id]

# ------------------------------------------------------------------------------------------------- graphics
static func _choices(id: String) -> Array:
	match id:
		"video/quality": return PRESETS.keys()
		"video/reflections": return ["auto", "off", "screen", "hybrid"]
		"video/ao": return ["off", "low", "high"]
		"video/volumetric": return ["low", "medium", "high"]
		"video/upscale": return ["off", "fsr1", "fsr2"]
		"video/aa": return ["off", "fxaa", "smaa", "taa", "msaa2", "msaa4"]
	return []

## Picks a quality preset: the detail options go to that preset's values.
static func set_preset(level: String) -> void:
	_ensure()
	if not PRESETS.has(level): return
	_v["video/quality"] = level
	for id: String in PRESETS[level]: _v[id] = PRESETS[level][id]

## Do the detail options still match the chosen preset?
static func preset_matches() -> bool:
	_ensure()
	var p: Dictionary = PRESETS.get(value("video/quality"), {})
	for id: String in p:
		if value(id) != p[id]: return false
	return true

## Can this machine trace rays in hardware (Vulkan ray tracing pipeline)?
static func rt_supported() -> bool:
	var rd := RenderingServer.get_rendering_device()
	return rd != null and rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE)

## Why ray traced reflections cannot run here, or "" when they can.
static func rt_reason() -> String:
	if RenderingServer.get_rendering_device() == null: return "Needs the Vulkan renderer."
	if not rt_supported(): return "This graphics card cannot trace rays."
	if not ResourceLoader.exists(RT_PATH): return "Not part of this build."
	var env: Node = Game.env
	if Game.sys("rt") != null and env and is_instance_valid(env) and env.has_method("rt_ready") and not bool(env.call("rt_ready")): return "The ray tracer did not start on this card."
	return ""

# ------------------------------------------------------------------------------------------------- keys
static func key_code(action: String) -> int:
	_ensure()
	return _keys.get(action, InputActions.LIST[action][1])
static func bind(action: String, code: int) -> void:
	_ensure()
	if code == int(InputActions.LIST[action][1]): _keys.erase(action)
	else: _keys[action] = code
	InputActions.register(_keys)
static func is_custom(action: String) -> bool: return _keys.has(action)
## Other actions on the same key.
static func clashes(action: String) -> Array[String]:
	var out: Array[String] = []; var c := key_code(action)
	for a: String in InputActions.LIST:
		if a != action and key_code(a) == c: out.append(a)
	return out

# ------------------------------------------------------------------------------------------------- applying
static func apply() -> void:
	_ensure()
	InputActions.register(_keys)
	for h: String in HELPERS:
		if not Game.has_node(NodePath(h)):
			var script: GDScript = ResourceLoader.load(HELPERS[h])
			var n: Node = script.new(); n.name = h; Game.add_child(n)
	if not Events.game_started.is_connected(_on_started): Events.game_started.connect(_on_started)
	apply_sound(); apply_video(); apply_world()

static func _on_started(_is_new: bool) -> void: apply_world()

static func buses() -> Array[String]:
	var out: Array[String] = []
	for i in AudioServer.bus_count: out.append(AudioServer.get_bus_name(i))
	return out
static func apply_sound() -> void:
	for i in AudioServer.bus_count:
		var n := AudioServer.get_bus_name(i)
		if not _bus_db.has(n): _bus_db[n] = AudioServer.get_bus_volume_db(i)
		var v: float = value("sound/" + n)
		AudioServer.set_bus_volume_db(i, float(_bus_db[n]) + linear_to_db(maxf(v * v, 0.0001))); AudioServer.set_bus_mute(i, v <= 0.001)     # squared: the slider then feels even

static func apply_video() -> void:
	var win := Game.get_tree().root
	apply_picture(win)
	win.content_scale_factor = value("video/ui_scale")
	Engine.max_fps = value("video/fps_cap")
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value("video/vsync") else DisplayServer.VSYNC_DISABLED)
	var mode: int = {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "fullscreen": DisplayServer.WINDOW_MODE_FULLSCREEN, "exclusive": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}.get(value("video/mode"), DisplayServer.WINDOW_MODE_FULLSCREEN)
	var now := DisplayServer.window_get_mode()
	if now != mode and not (mode == DisplayServer.WINDOW_MODE_WINDOWED and now == DisplayServer.WINDOW_MODE_MAXIMIZED): DisplayServer.window_set_mode(mode)

## Upscaling and anti-aliasing of a viewport's 3D picture.
static func apply_picture(vp: Viewport) -> void:
	var s: float = value("video/scale"); var up: String = value("video/upscale"); var aa: String = value("video/aa")
	match up:
		"fsr2": vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2           # temporal: it smooths edges itself
		"fsr1": vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		_: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = s
	var temporal := up == "fsr2"
	vp.use_taa = aa == "taa" and not temporal
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa == "smaa" else (Viewport.SCREEN_SPACE_AA_FXAA if aa == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED)
	vp.msaa_3d = Viewport.MSAA_DISABLED if temporal else ({"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X}.get(aa, Viewport.MSAA_DISABLED) as Viewport.MSAA)

## Hands the settings to the player and the sea, when there are any.
static func apply_world() -> void:
	var env: Node = Game.env
	if env and is_instance_valid(env):
		if env.has_method("set_quality") and env.get("quality") != value("video/quality"): env.call("set_quality", value("video/quality"))
		if env.has_method("set_reflections") and env.get("reflections") != value("video/reflections"): env.call("set_reflections", value("video/reflections"))
		if env.has_method("set_ao") and env.get("ao") != value("video/ao"): env.call("set_ao", value("video/ao"))
		if env.has_method("set_indirect") and env.get("indirect") != value("video/indirect"): env.call("set_indirect", value("video/indirect"))
		if env.has_method("set_volumetric") and env.get("volumetric") != value("video/volumetric"): env.call("set_volumetric", value("video/volumetric"))
		if "effect_strength" in env: env.set("effect_strength", value("comfort/effects"))
		var e: Environment = env.get("environment"); var b: float = value("video/brightness")
		if e: e.adjustment_enabled = absf(b - 1.0) > 0.01; e.adjustment_brightness = b
	var probes: Node = Game.sys("probes")
	if probes and probes.has_method("set_enabled"): probes.call("set_enabled", value("video/probes"))
	var p: Node = Game.player
	if p and is_instance_valid(p):
		if "mouse_sensitivity" in p: p.set("mouse_sensitivity", SENSITIVITY * float(value("controls/sensitivity")))
		if "invert_y" in p: p.set("invert_y", value("controls/invert_y"))
		if "base_fov" in p: p.set("base_fov", value("video/fov"))
		if "motion_scale" in p: p.set("motion_scale", value("comfort/motion"))
