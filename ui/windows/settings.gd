extends UIWindow
## Preferences. Every change is applied at once and written when the window closes.
const Kit := preload("res://main/menu_kit.gd")
const PAGES := [["video", "Picture"], ["sound", "Sound"], ["keys", "Controls"], ["comfort", "Comfort"]]
const GROUPS := [["Moving", ["move_forward", "move_back", "move_left", "move_right", "jump", "crouch", "sprint"]], ["Hands", ["interact", "alt_interact", "primary", "secondary", "rotate", "build_menu"]],
	["Suit", ["flashlight", "suit_gas", "helmet"]], ["Windows", ["inventory", "pda", "map", "overlay", "pause", "quicksave"]], ["Hotbar", ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "slot_7", "slot_8", "slot_next", "slot_prev"]]]
const BUS_NAMES := {"Master": "Everything", "SFX": "Machines and tools", "Sfx": "Machines and tools", "Effects": "Machines and tools", "World": "The sea and the base", "Ambience": "The sea and the base", "Ambient": "The sea and the base", "UI": "Menus and alarms", "Alerts": "Alarms",
	"Alarm": "Alarms", "Alarms": "Alarms", "Player": "Your body", "Body": "Your body", "Voice": "Radio", "Radio": "Radio", "Music": "Music", "Creatures": "Animals", "Machines": "Machines", "Suit": "Suit and breathing"}
var _page := "video"
var _tabs: VBoxContainer
var _body: VBoxContainer
var _wait := ""                          ## action waiting for a key
var _wait_btn: Button
var _key_btns := {}
var _warn: Label

func _init() -> void:
	super(); window_title = "Settings"; min_size = Vector2(1060, 740); pauses = true; show_strip = false

func open(args: Dictionary) -> void:
	var h := UITheme.hbox(24); Kit.grow(h, true, true); content.add_child(h)
	_tabs = UITheme.vbox(6); _tabs.custom_minimum_size.x = 190; h.add_child(_tabs)
	var g := ButtonGroup.new()
	for p: Array in PAGES:
		var b := UITheme.button(p[1], show_page.bind(p[0])); b.toggle_mode = true; b.button_group = g; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 44; b.name = p[0]; _tabs.add_child(b)
	_tabs.add_child(Kit.grow(Kit.pad(2), false, true))
	_tabs.add_child(UITheme.button("Back to defaults", _defaults, "quiet"))
	_body = UITheme.vbox(12); h.add_child(UITheme.scroll(_body))
	show_page(args.get("page", "video"))
	tree_exiting.connect(func() -> void: Settings.save(); Settings.apply_video())      # the text size waits until now, or the slider would run away

func show_page(id_: String) -> void:
	_page = id_; _stop_waiting()
	(_tabs.get_node(id_) as Button).button_pressed = true
	UITheme.clear(_body); _key_btns.clear(); _warn = null
	match id_:
		"video": _video()
		"sound": _sound()
		"keys": _controls()
		"comfort": _comfort()

func _row(name_: String, c: Control, note := "") -> void:
	var h := UITheme.hbox(18); var l := UITheme.vbox(2); l.custom_minimum_size.x = 330; l.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(l)
	l.add_child(UITheme.label(name_, "body", 17))
	if note != "": l.add_child(UITheme.text(note, 15, UITheme.DIM))
	Kit.grow(c); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(c); h.custom_minimum_size.y = 44; _body.add_child(h)
func _set_video(id_: String, v: Variant) -> void: Settings.put(id_, v); Settings.apply_video()
func _set_world(id_: String, v: Variant) -> void: Settings.put(id_, v); Settings.apply_world()
static func _percent(v: float) -> String: return "%d%%" % roundi(v * 100.0)

func _video() -> void:
	_body.add_child(Kit.section("Window"))
	_row("Mode", Kit.choice([["windowed", "Window"], ["fullscreen", "Fullscreen"], ["exclusive", "Exclusive"]], Settings.value("video/mode"), func(v: String) -> void: _set_video("video/mode", v)))
	_row("Wait for the screen", Kit.toggle(Settings.value("video/vsync"), func(on: bool) -> void: _set_video("video/vsync", on)), "V-sync. No tearing, a little more lag")
	_row("Frame limit", Kit.choice([[0, "None"], [60, "60"], [90, "90"], [120, "120"], [144, "144"]], Settings.value("video/fps_cap"), func(v: int) -> void: _set_video("video/fps_cap", v)))
	_row("Text and window size", Kit.slider(0.8, 1.3, 0.05, Settings.value("video/ui_scale"), _percent, func(v: float) -> void: Settings.put("video/ui_scale", v)), "Applies when you close this window")
	_body.add_child(Kit.section("Picture"))
	_row("Quality", Kit.choice([["low", "Low"], ["medium", "Medium"], ["high", "High"]], Settings.value("video/quality"), func(v: String) -> void: _set_world("video/quality", v)), "Shadows, lamp beams, drifting snow")
	_row("Resolution", Kit.slider(0.5, 1.0, 0.05, Settings.value("video/scale"), _percent, func(v: float) -> void: _set_video("video/scale", v)), "Of the 3D picture. Text stays sharp")
	_row("Field of view", Kit.slider(60.0, 105.0, 1.0, Settings.value("video/fov"), func(v: float) -> String: return "%d°" % int(v), func(v: float) -> void: _set_world("video/fov", v)))
	_row("Brightness", Kit.slider(0.8, 1.5, 0.05, Settings.value("video/brightness"), _percent, func(v: float) -> void: _set_world("video/brightness", v)), "The deep is meant to be dark. Not this dark")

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
	_body.add_child(UITheme.text("Going dark is never switched off: it is information. Everything else here only changes how it looks, not how it works.", 16, UITheme.DIM))

# ------------------------------------------------------------------------------------------------- controls
func _controls() -> void:
	_body.add_child(Kit.section("Mouse"))
	_row("Sensitivity", Kit.slider(0.2, 3.0, 0.05, Settings.value("controls/sensitivity"), _percent, func(v: float) -> void: _set_world("controls/sensitivity", v)))
	_row("Up is down", Kit.toggle(Settings.value("controls/invert_y"), func(on: bool) -> void: _set_world("controls/invert_y", on)), "Invert the vertical axis")
	_warn = UITheme.text("Click a key to change it. Esc keeps the old one.", 16, UITheme.DIM); _body.add_child(_warn)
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
		b.add_theme_color_override("font_color", UITheme.WARN if c.size() > 0 else (UITheme.TEXT if Settings.is_custom(a) else UITheme.DIM.lightened(0.25)))
func _listen(action: String, b: Button) -> void:
	_stop_waiting(); _wait = action; _wait_btn = b; b.text = "Press a key"; b.add_theme_color_override("font_color", UITheme.ACCENT); b.release_focus()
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
	if c.is_empty(): Kit.put(_warn, "%s is now %s." % [InputActions.LIST[action][0], InputActions.key_name(action)], UITheme.OK)
	else: Kit.put(_warn, "%s is also used for: %s." % [InputActions.key_name(action), ", ".join(c.map(func(x: String) -> String: return String(InputActions.LIST[x][0]).to_lower()))], UITheme.WARN)

func _defaults() -> void:
	Kit.ask(self, "Back to defaults?", "This page only. The others keep what you set.", "Reset", func() -> void:
		match _page:
			"keys": Settings.reset("keys"); Settings.reset("controls")
			_: Settings.reset(_page)
		Settings.apply(); show_page(_page))
