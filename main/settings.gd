class_name Settings
extends RefCounted
## The player's preferences, kept in user://settings.cfg. Settings.apply() at boot also starts the helpers that live as long as the program
## (autosave, recorder), and everything is applied again whenever a game scene has started.
##   Settings.value("comfort/subtitles")    Settings.put("video/fov", 80.0)    Settings.save()
## Sound buses are found by name, so a new bus gets its own slider by itself.
const DEFAULTS := {
	"video/mode": "fullscreen", "video/vsync": true, "video/fps_cap": 0, "video/scale": 1.0, "video/quality": "medium", "video/fov": 75.0, "video/brightness": 1.0, "video/ui_scale": 1.0,
	"controls/sensitivity": 1.0, "controls/invert_y": false,
	"comfort/effects": 1.0, "comfort/motion": 1.0, "comfort/subtitles": true,
}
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
	for id: String in _v.keys():
		if id.begins_with(section + "/"): _v.erase(id)
	for id: String in DEFAULTS:
		if id.begins_with(section + "/"): _v[id] = DEFAULTS[id]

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
	var s: float = value("video/scale")
	win.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	win.scaling_3d_scale = s; win.content_scale_factor = value("video/ui_scale")
	Engine.max_fps = value("video/fps_cap")
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value("video/vsync") else DisplayServer.VSYNC_DISABLED)
	var mode: int = {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "fullscreen": DisplayServer.WINDOW_MODE_FULLSCREEN, "exclusive": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}.get(value("video/mode"), DisplayServer.WINDOW_MODE_FULLSCREEN)
	var now := DisplayServer.window_get_mode()
	if now != mode and not (mode == DisplayServer.WINDOW_MODE_WINDOWED and now == DisplayServer.WINDOW_MODE_MAXIMIZED): DisplayServer.window_set_mode(mode)

## Hands the settings to the player and the sea, when there are any.
static func apply_world() -> void:
	var env: Node = Game.env
	if env and is_instance_valid(env):
		if env.has_method("set_quality") and env.get("quality") != value("video/quality"): env.call("set_quality", value("video/quality"))
		if "effect_strength" in env: env.set("effect_strength", value("comfort/effects"))
		var e: Environment = env.get("environment"); var b: float = value("video/brightness")
		if e: e.adjustment_enabled = absf(b - 1.0) > 0.01; e.adjustment_brightness = b
	var p: Node = Game.player
	if p and is_instance_valid(p):
		if "mouse_sensitivity" in p: p.set("mouse_sensitivity", SENSITIVITY * float(value("controls/sensitivity")))
		if "invert_y" in p: p.set("invert_y", value("controls/invert_y"))
		if "base_fov" in p: p.set("base_fov", value("video/fov"))
		if "motion_scale" in p: p.set("motion_scale", value("comfort/motion"))
