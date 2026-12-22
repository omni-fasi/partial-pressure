extends UIWindow
## Seed, difficulty, creative, lessons. The descriptions say what the numbers in Game.need_scale really do.
const Kit := preload("res://ui/widgets/kit.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const LEVELS := [
	["relaxed", "Relaxed", 0.55, "Bad air works on you slowly and wounds heal faster. Animals and storms come less often and hit softer. A hull that is too weak still fails.", "Nothing"],
	["standard", "Standard", 1.0, "The way it was tuned. One person makes a small sealed room dangerous in 10 to 40 minutes. That is normal. Bring a scrubber.", "Nothing"],
	["hard", "Hard", 1.4, "The same sea with less time to think. Poisons act faster and wounds heal slower. Animals and storms come more often and hit harder.", "All but the builder"],
]
var _seed: LineEdit
var _level := "standard"
var _creative := false
var _skip := false                     ## start without the lessons: Game.flags.skip_tutorial
var _cards := {}

func _init() -> void:
	super(); window_title = "New game"; min_size = Vector2(1240, 680); show_strip = false

func open(_args: Dictionary) -> void:
	content.add_child(Kit.section("Difficulty"))
	var h := UITheme.hbox(12); Kit.grow(h, true, true); content.add_child(h)
	for l: Array in LEVELS: h.add_child(_card(l))
	_pick(_level)
	content.add_child(Kit.section("World"))
	var r := UITheme.hbox(10); content.add_child(r)
	r.add_child(Kit.cell("Seed", 150, "body", 18)); _seed = LineEdit.new(); _seed.custom_minimum_size.x = 260; _seed.max_length = 24; _seed.text = str(randi() % 1000000); _seed.add_theme_font_override("font", UITheme.font("mono")); r.add_child(_seed)
	r.add_child(UITheme.button("Another", func() -> void: _seed.text = str(randi() % 1000000)))
	r.add_child(UITheme.text("The same seed gives the same seabed. Words work too.", 16, UITheme.INK_DIM))
	var c := UITheme.hbox(10); content.add_child(c)
	c.add_child(Kit.cell("Creative", 150, "body", 18)); var sw := Kit.toggle(false, func(on: bool) -> void: _creative = on; h.modulate.a = 0.45 if on else 1.0); c.add_child(sw)
	c.add_child(UITheme.text("Building is free and nothing can hurt you. Rooms, gas and power still behave. Good for trying things out.", 16, UITheme.INK_DIM))
	var k := UITheme.hbox(10); content.add_child(k)
	k.add_child(Kit.cell("Skip the lessons", 150, "body", 18)); var ks := Kit.toggle(false, func(on: bool) -> void: _skip = on); ks.name = "Skip"; k.add_child(ks)
	k.add_child(UITheme.text("The first hour teaches one system at a time. Skip it if you have been down before.", 16, UITheme.INK_DIM))
	content.add_child(Kit.pad(2))
	var b := UITheme.hbox(10); b.alignment = BoxContainer.ALIGNMENT_END; content.add_child(b)
	b.add_child(UITheme.button("Back", close))
	var go := UITheme.button("Start", begin, "primary"); go.custom_minimum_size = Vector2(180, 46); b.add_child(go)
	go.grab_focus.call_deferred()

func _card(l: Array) -> Button:
	var b := Button.new(); b.toggle_mode = true; Kit.grow(b, true, true); b.custom_minimum_size.y = 290
	b.add_theme_stylebox_override("pressed", UITheme.key_box(UITheme.FACE_3, false, UITheme.ACCENT)); b.add_theme_stylebox_override("hover_pressed", UITheme.key_box(UITheme.FACE_3, false, UITheme.ACCENT))
	var m := MarginContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT); m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 18)
	var v := UITheme.vbox(8); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.add_child(v); b.add_child(m)
	var t := UITheme.hbox(10); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(t); var lamp := Pilot.make(26.0); t.add_child(Kit.pad(2)); t.add_child(lamp); t.add_child(UITheme.label(l[1], "head", 30))
	v.add_child(UITheme.text(l[3], 16, UITheme.INK)); v.add_child(Kit.grow(Kit.pad(2), false, true))
	for f: Array in [["Gas, food and water", "%d%%" % roundi(float(l[2]) * 100.0)], ["Lost when you die", l[4]]]:
		var line := UITheme.hbox(8); line.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(line); line.add_child(UITheme.label(f[0], "body", 15, UITheme.INK_DIM)); line.add_child(UITheme.gap()); line.add_child(UITheme.label(f[1], "bold", 15))
	_cards[l[0]] = [b, lamp]
	b.pressed.connect(func() -> void: Sfx.play("ui_click"); _pick(l[0]))
	return b
func _pick(id_: String) -> void:
	_level = id_
	for k: String in _cards: (_cards[k][0] as Button).set_pressed_no_signal(k == id_); _cards[k][1].put(0 if k == id_ else -1)

## A number is used as it is, anything else is hashed, an empty field picks one.
static func seed_from(text: String) -> int:
	text = text.strip_edges()
	if text == "": return randi() % 1000000
	return text.to_int() if text.is_valid_int() else int(hash(text.to_lower()) % 1000000)
func begin() -> void:
	var s := seed_from(_seed.text); var l := _level; var c := _creative; var skip := _skip
	Kit.veil("Going down", func() -> void: start(s, l, c, skip))

## Game.start_new clears the flags; the scene is only built at the end of the frame, so the flag set after it is the one the story reads.
static func start(s: int, level: String, creative: bool, skip_lessons: bool) -> void:
	Game.start_new(s, level, creative)
	if skip_lessons: Game.flags["skip_tutorial"] = true
