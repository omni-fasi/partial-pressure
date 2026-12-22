extends UIWindow
## Preferences. Every change is applied at once and written when the window closes.
const Kit := preload("res://ui/widgets/kit.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const PAGES := [["game", "Game"], ["video", "Picture"], ["graphics", "Graphics"], ["sound", "Sound"], ["keys", "Controls"], ["comfort", "Comfort"]]
const GROUPS := [["Moving", ["move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "sprint"]], ["Hands", ["interact", "alt_interact", "primary", "secondary", "rotate", "build_menu"]],
	["Suit", ["flashlight", "suit_gas", "helmet"]], ["Windows", ["inventory", "pda", "journal", "map", "overlay", "pause", "quicksave"]], ["Hotbar", ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "slot_7", "slot_8", "slot_next", "slot_prev"]]]
const BUS_NAMES := {"Master": "Everything", "SFX": "Machines and tools", "Sfx": "Machines and tools", "Effects": "Machines and tools", "World": "The sea and the base", "Ambience": "The sea and the base", "Ambient": "The sea and the base", "UI": "Menus and alarms", "Alerts": "Alarms",
	"Alarm": "Alarms", "Alarms": "Alarms", "Player": "Your body", "Body": "Your body", "Voice": "Radio", "Radio": "Radio", "Music": "Music", "Creatures": "Animals", "Machines": "Machines", "Suit": "Suit and breathing"}
var _page := "video"
var _tabs: VBoxContainer
var _body: VBoxContainer
var _wait := ""                          ## action waiting for a key
var _wait_btn: Button
var _key_btns := {}
var _warn: Label
var _preset_note: Label                  ## graphics page: says when the details no longer match the preset
var _frame: Label                        ## graphics page: what a frame costs the graphics card now
var _frame_t: Timer

func _init() -> void:
	super(); window_title = "Settings"; min_size = Vector2(1240, 0); tall = 800.0; pauses = true; show_strip = false

func open(args: Dictionary) -> void:
	var h := UITheme.hbox(24); Kit.grow(h, true, true); content.add_child(h)
	_tabs = UITheme.vbox(6); _tabs.custom_minimum_size.x = 190; h.add_child(_tabs)
	var g := ButtonGroup.new()
	for p: Array in PAGES:
		var b := UITheme.button(p[1], show_page.bind(p[0])); b.toggle_mode = true; b.button_group = g; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 44; b.name = p[0]; _tabs.add_child(b)
	_tabs.add_child(Kit.grow(Kit.pad(2), false, true))
	_tabs.add_child(UITheme.button("Back to defaults", _defaults, "quiet"))
	_body = UITheme.vbox(12); h.add_child(UITheme.fit(_body, 680.0))
	show_page(args.get("page", "video"))
	tree_exiting.connect(func() -> void: Settings.save(); Settings.apply_video())      # the text size waits until now, or the slider would run away

func show_page(id_: String) -> void:
	_page = id_; _stop_waiting()
	(_tabs.get_node(id_) as Button).button_pressed = true
	UITheme.clear(_body); _key_btns.clear(); _warn = null; _preset_note = null; _frame = null
	if _frame_t: _frame_t.queue_free(); _frame_t = null
	match id_:
		"game": _game()
		"video": _video()
		"graphics": _graphics()
		"sound": _sound()
		"keys": _controls()
		"comfort": _comfort()

func _row(name_: String, c: Control, note := "") -> void:
	var h := UITheme.hbox(18); var l := UITheme.vbox(2); l.custom_minimum_size.x = 430; l.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(l)
	l.add_child(UITheme.label(name_, "body", 17))
	if note != "": l.add_child(UITheme.text(note, 15, UITheme.INK_DIM))
	Kit.grow(c); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(c); h.custom_minimum_size.y = 44; _body.add_child(h)
func _set_video(id_: String, v: Variant) -> void: Settings.put(id_, v); Settings.apply_video()
func _set_world(id_: String, v: Variant) -> void: Settings.put(id_, v); Settings.apply_world()
static func _percent(v: float) -> String: return "%d%%" % roundi(v * 100.0)

func _game() -> void:
	_body.add_child(Kit.section("Building"))
	_row("Quick building", Kit.toggle(Settings.value("game/quick_build"), func(on: bool) -> void: Settings.put("game/quick_build", on)), "One click builds a machine whole, holding places its frame. Off, it is the other way round")
	var b := UITheme.block(16.0); _body.add_child(b); var h := UITheme.hbox(16); b.add_child(h); h.add_child(IconView.make("item", "part_motor", 72))
	h.add_child(Kit.grow(UITheme.text("Machines go up as a frame, then you fit the parts and weld it shut. Building one whole costs the same material. Your first machine teaches it either way.", 18, UITheme.INK_DIM)))

func _video() -> void:
	_body.add_child(Kit.section("Window"))
	_row("Mode", Kit.choice([["windowed", "Window"], ["fullscreen", "Fullscreen"], ["exclusive", "Exclusive"]], Settings.value("video/mode"), func(v: String) -> void: _set_video("video/mode", v)))
	_row("Wait for the screen", Kit.toggle(Settings.value("video/vsync"), func(on: bool) -> void: _set_video("video/vsync", on)), "V-sync. No tearing, a little more lag")
	_row("Frame limit", Kit.choice([[0, "None"], [60, "60"], [90, "90"], [120, "120"], [144, "144"]], Settings.value("video/fps_cap"), func(v: int) -> void: _set_video("video/fps_cap", v)))
	_row("Text and window size", Kit.slider(0.8, 1.3, 0.05, Settings.value("video/ui_scale"), _percent, func(v: float) -> void: Settings.put("video/ui_scale", v)), "Applies when you close this window")
	_body.add_child(Kit.section("Picture"))
	_row("Field of view", Kit.slider(60.0, 105.0, 1.0, Settings.value("video/fov"), func(v: float) -> String: return "%d°" % int(v), func(v: float) -> void: _set_world("video/fov", v)))
	_row("Brightness", Kit.slider(0.8, 1.5, 0.05, Settings.value("video/brightness"), _percent, func(v: float) -> void: _set_world("video/brightness", v)), "The deep is meant to be dark. Not this dark")

# ------------------------------------------------------------------------------------------------- graphics
func _graphics() -> void:
	_body.add_child(Kit.section("Preset"))
	_row("Quality", Kit.choice([["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]], Settings.value("video/quality"), _preset),
		"Sets every option below. Ultra is for stronger graphics cards")
	_preset_note = UITheme.text("", 15, UITheme.INK_DIM); _body.add_child(_preset_note); _note_preset()
	_body.add_child(Kit.section("Light"))
	var refl := Kit.choice([["auto", "Automatic"], ["off", "Off"], ["screen", "Screen space"], ["hybrid", "Ray traced (hybrid)"]], Settings.value("video/reflections"), func(v: String) -> void: _set_graphics("video/reflections", v))
	var why := Settings.rt_reason()
	if why != "":
		var b := refl.get_child(3) as Button; b.disabled = true; b.tooltip_text = why
	_row("Reflections", refl, "Metal and wet floors mirror what is around them. Screen space about 1 ms, ray traced 1 to 3 ms more" +
		("" if why == "" else ". Ray traced: unavailable. " + why))
	_row("Room probes", Kit.toggle(Settings.value("video/probes"), func(on: bool) -> void: _set_graphics("video/probes", on)),
		"Each room keeps a picture of itself: light from its own lamps, reflections that fit its walls. Almost free once taken")
	_row("Ambient occlusion", Kit.choice([["off", "Off"], ["low", "Low"], ["high", "High"]], Settings.value("video/ao"), func(v: String) -> void: _set_graphics("video/ao", v)),
		"Shade in corners, under machines and between pipes. About half a ms")
	_row("Indirect light", Kit.toggle(Settings.value("video/indirect"), func(on: bool) -> void: _set_graphics("video/indirect", on)),
		"Lit walls pass some of their light to what stands next to them. About 1.5 ms")
	_row("Volumetric light", Kit.choice([["low", "Low"], ["medium", "Medium"], ["high", "High"]], Settings.value("video/volumetric"), func(v: String) -> void: _set_graphics("video/volumetric", v)),
		"Lamp beams and sunbeams in the water. Low has no sunbeams. High about 1 ms")
	_body.add_child(Kit.section("Sharpness"))
	_row("Anti-aliasing", Kit.choice([["off", "Off"], ["fxaa", "FXAA"], ["smaa", "SMAA"], ["taa", "TAA"], ["msaa2", "MSAA 2x"], ["msaa4", "MSAA 4x"]], Settings.value("video/aa"), func(v: String) -> void: _set_graphics("video/aa", v)),
		"Smooths stair-stepped edges. FXAA and SMAA cost little, TAA smears drifting snow, MSAA costs the most")
	_row("Upscaling", Kit.choice([["off", "Off"], ["fsr1", "FSR 1"], ["fsr2", "FSR 2"]], Settings.value("video/upscale"), func(v: String) -> void: _set_graphics("video/upscale", v)),
		"How a smaller picture is brought up to the screen. FSR 2 also smooths edges and ignores the setting above")
	_row("Render scale", Kit.slider(0.5, 1.0, 0.05, Settings.value("video/scale"), _percent, func(v: float) -> void: _set_graphics("video/scale", v)),
		"How finely the sea and the base are drawn. Text stays sharp. 77% looks nearly the same as 100% and saves a quarter of the frame")
	_frame = UITheme.text("", 16, UITheme.INK_DIM); _body.add_child(Kit.pad(4)); _body.add_child(_frame)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_frame_t = Timer.new(); _frame_t.wait_time = 0.5; _frame_t.autostart = true; _frame_t.process_mode = Node.PROCESS_MODE_ALWAYS
	_frame_t.timeout.connect(_show_frame); add_child(_frame_t); _show_frame()

func _preset(level: String) -> void:
	Settings.set_preset(level); Settings.apply_video(); Settings.apply_world()
	show_page("graphics")                                   # every detail row moves with the preset

func _set_graphics(id_: String, v: Variant) -> void:
	Settings.put(id_, v); Settings.apply_video(); Settings.apply_world(); _note_preset()

func _note_preset() -> void:
	if _preset_note == null: return
	var t := "" if Settings.preset_matches() else "Changed below. Pick a preset to undo the changes."
	var env: Node = Game.env
	if env and is_instance_valid(env) and env.get("reflections") == "auto" and env.get("reflections_now") is String:
		t += ("  " if t != "" else "") + "Automatic reflections run %s." % {"hybrid": "ray traced", "screen": "in screen space", "off": "off"}.get(env.get("reflections_now"), "in screen space")
	Kit.put(_preset_note, t, UITheme.INK_DIM)

func _show_frame() -> void:
	if _frame == null: return
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	Kit.put(_frame, "Graphics card: %.1f ms a frame. 60 frames a second needs under 16.7." % ms if ms > 0.05 else "", UITheme.INK_WARN if ms > 16.7 else UITheme.INK_DIM)
	_note_preset()

func _sound() -> void:
	_body.add_child(Kit.section("Loudness"))
	var shown := {}
	for b in Settings.buses():
		var i := AudioServer.get_bus_index(b); var known: bool = BUS_NAMES.has(b)
		if b.begins_with("_") or i > 0 and not known and AudioServer.get_bus_send(i) != &"Master": continue       # effect returns of the mixer are not for people
		var n: String = BUS_NAMES.get(b, b.capitalize())
		if shown.has(n): n = b.capitalize()
		shown[n] = true
		_row(n, Kit.slider(0.0, 1.0, 0.02, Settings.value("sound/" + b), _percent, func(v: float) -> void: Settings.put("sound/" + b, v); Settings.apply_sound()))
	_body.add_child(Kit.section("Words"))
	_row("Subtitles", Kit.toggle(Settings.value("comfort/subtitles"), func(on: bool) -> void: Settings.put("comfort/subtitles", on)), "For the radio and recordings")

func _comfort() -> void:
	_body.add_child(Kit.section("What your body does to the picture"))
	_row("Strength", Kit.slider(0.0, 1.0, 0.05, Settings.value("comfort/effects"), _percent, func(v: float) -> void: _set_world("comfort/effects", v)), "Narcosis, bad air, cold. The gauges warn you all the same")
	_row("Camera movement", Kit.slider(0.0, 1.0, 0.05, Settings.value("comfort/motion"), _percent, func(v: float) -> void: _set_world("comfort/motion", v)), "Bob, sway and shaking")
	_body.add_child(UITheme.text("Going dark is never switched off: it is information. Everything else here only changes how it looks, not how it works.", 16, UITheme.INK_DIM))

# ------------------------------------------------------------------------------------------------- controls
func _controls() -> void:
	_body.add_child(Kit.section("Mouse"))
	_row("Sensitivity", Kit.slider(0.2, 3.0, 0.05, Settings.value("controls/sensitivity"), _percent, func(v: float) -> void: _set_world("controls/sensitivity", v)))
	_row("Up is down", Kit.toggle(Settings.value("controls/invert_y"), func(on: bool) -> void: _set_world("controls/invert_y", on)), "Invert the vertical axis")
	_warn = UITheme.text("Click a key to change it. Esc keeps the old one.", 16, UITheme.INK_DIM); _body.add_child(_warn)
	for g: Array in GROUPS:
		_body.add_child(Kit.section(g[0]))
		var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 26); grid.add_theme_constant_override("v_separation", 6); _body.add_child(grid)
		for a: String in g[1]:
			var h := UITheme.hbox(10); Kit.grow(h); grid.add_child(h)
			h.add_child(Kit.grow(UITheme.label(InputActions.LIST[a][0], "body", 17)))
			var b := Button.new(); b.custom_minimum_size = Vector2(150, 38); b.clip_text = true; b.pressed.connect(_listen.bind(a, b)); h.add_child(b); _key_btns[a] = b
	for a: String in InputActions.LIST:                       # an action somebody added later still gets a row
		if not _key_btns.has(a): _row(InputActions.LIST[a][0], _extra(a))
	_label_keys()
func _extra(a: String) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(150, 38); b.pressed.connect(_listen.bind(a, b)); _key_btns[a] = b
	return b
func _label_keys() -> void:
	for a: String in _key_btns:
		var b: Button = _key_btns[a]; var c := Settings.clashes(a)
		b.text = InputActions.key_name(a); b.tooltip_text = "" if c.is_empty() else "Also: " + ", ".join(c.map(func(x: String) -> String: return InputActions.LIST[x][0]))
		b.add_theme_color_override("font_color", UITheme.INK_WARN if c.size() > 0 else (UITheme.INK if Settings.is_custom(a) else UITheme.INK_DIM))
func _listen(action: String, b: Button) -> void:
	_stop_waiting(); _wait = action; _wait_btn = b; b.text = "Press a key"; b.add_theme_color_override("font_color", UITheme.INK_ACTION); b.release_focus()
func _stop_waiting() -> void:
	if _wait == "": return
	_wait = ""; _wait_btn = null; _label_keys()

func _input(e: InputEvent) -> void:
	if _wait == "" or not e.is_pressed() or e.is_echo(): return
	var code := 0
	if e is InputEventKey:
		code = int(e.physical_keycode) if e.physical_keycode != 0 else int(e.keycode)
		if code == KEY_ESCAPE and _wait != "pause": code = 0
	elif e is InputEventMouseButton: code = -int(e.button_index)
	else: return
	get_viewport().set_input_as_handled()
	if code != 0: rebind(_wait, code)
	_stop_waiting()
func rebind(action: String, code: int) -> void:
	Settings.bind(action, code); Sfx.play("ui_good")
	var c := Settings.clashes(action)
	if _warn == null: return
	if c.is_empty(): Kit.put(_warn, "%s is now %s." % [InputActions.LIST[action][0], InputActions.key_name(action)], UITheme.INK_OK)
	else: Kit.put(_warn, "%s is also used for: %s." % [InputActions.key_name(action), ", ".join(c.map(func(x: String) -> String: return String(InputActions.LIST[x][0]).to_lower()))], UITheme.INK_WARN)

func _defaults() -> void:
	Kit.ask(self, "Back to defaults?", "This page only. The others keep what you set.", "Reset", func() -> void:
		match _page:
			"keys": Settings.reset("keys"); Settings.reset("controls")
			"video": for id_: String in ["video/mode", "video/vsync", "video/fps_cap", "video/fov", "video/brightness", "video/ui_scale"]: Settings.put(id_, Settings.DEFAULTS[id_])
			_: Settings.reset(_page)
		Settings.apply(); show_page(_page))
