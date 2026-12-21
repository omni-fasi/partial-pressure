class_name UITheme
extends RefCounted
## Look: a 1970s saturation-diving control room. Dark slate-green enamel panels, engraved off-white labels, safety orange for
## "you can act here", amber = caution, red = danger. Numbers are B612 Mono (an aircraft cockpit face). No glow, no holograms.
const BG := Color("0c1718")            ## window body
const BG_2 := Color("142425")          ## raised blocks, slots
const BG_3 := Color("1d3233")          ## hover
const LINE := Color("35504f")
const TEXT := Color("e6e3d6")
const DIM := Color("93a5a0")
const ACCENT := Color("f2762e")
const OK := Color("7fc98f")
const WARN := Color("f0b63a")
const BAD := Color("ef5040")
const PLATE := Color(0.031, 0.070, 0.074, 0.80)      ## behind HUD text, so it reads over sand and over black water
const PLATE_LINE := Color(0.33, 0.47, 0.46, 0.34)
## Line and port colours, the same hues as the pipes and cables in the world.
const NET_COLORS := {"power": Color("eab13c"), "gas": Color("6ea6ee"), "water": Color("3fbfae"), "data": Color("b9bfc4")}
const F := "res://assets/fonts/"
const FONTS := {"body": "B612-Regular.ttf", "bold": "B612-Bold.ttf", "mono": "B612-Regular.ttf", "mono_bold": "B612-Bold.ttf", "code": "B612Mono-Regular.ttf", "code_bold": "B612Mono-Bold.ttf", "head": "BarlowCondensed-SemiBold.ttf", "label": "BarlowCondensed-Medium.ttf"}
static var _t: Theme
static var _fonts := {}
static var _boxes := {}

static func font(kind := "body") -> Font:
	if not _fonts.has(kind): _fonts[kind] = load(F + FONTS[kind])
	return _fonts[kind]
static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 3, pad := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(width); s.set_corner_radius_all(radius); s.set_content_margin_all(pad)
	return s
## Box with different side and top padding.
static func box2(bg: Color, border: Color, width: int, side: float, top: float, radius := 3) -> StyleBoxFlat:
	var s := box(bg, border, width, radius, side); s.content_margin_top = top; s.content_margin_bottom = top
	return s
## 0 fine, 1 caution, 2 danger.
static func level_color(level: int, fine := TEXT) -> Color: return BAD if level >= 2 else (WARN if level == 1 else fine)

static func theme() -> Theme:
	if _t: return _t
	_t = Theme.new(); _t.default_font = font("body"); _t.default_font_size = 17
	for c in ["Label", "Button", "CheckButton", "CheckBox", "OptionButton", "LineEdit", "TextEdit", "RichTextLabel"]: _t.set_color("font_color", c, TEXT)
	_t.set_color("default_color", "RichTextLabel", TEXT)
	for k in ["bold_font", "mono_font"]: _t.set_font(k, "RichTextLabel", font("bold" if k == "bold_font" else "code"))
	for k in ["normal_font_size", "bold_font_size", "mono_font_size"]: _t.set_font_size(k, "RichTextLabel", 17)
	_t.set_stylebox("panel", "PanelContainer", box(BG, LINE, 1, 4, 14))
	for c in ["Button", "OptionButton"]:
		_t.set_stylebox("normal", c, box2(BG_2, LINE, 1, 13, 8)); _t.set_stylebox("hover", c, box2(BG_3, ACCENT, 1, 13, 8))
		_t.set_stylebox("pressed", c, box2(ACCENT, ACCENT, 1, 13, 8)); _t.set_stylebox("focus", c, box2(Color.TRANSPARENT, ACCENT, 2, 13, 8))
		_t.set_stylebox("hover_pressed", c, box2(ACCENT.lightened(0.12), ACCENT, 1, 13, 8))
		_t.set_stylebox("disabled", c, box2(BG, LINE.darkened(0.3), 1, 13, 8)); _t.set_color("font_disabled_color", c, DIM.darkened(0.25))
		_t.set_color("font_pressed_color", c, BG); _t.set_color("font_hover_pressed_color", c, BG); _t.set_color("font_hover_color", c, Color.WHITE); _t.set_color("font_focus_color", c, TEXT)
	for c in ["LineEdit", "TextEdit"]:
		_t.set_stylebox("normal", c, box(BG_2, LINE, 1, 3, 8)); _t.set_stylebox("focus", c, box(Color.TRANSPARENT, ACCENT, 1, 3, 8))
		_t.set_color("caret_color", c, ACCENT); _t.set_color("selection_color", c, Color(ACCENT, 0.4)); _t.set_color("font_placeholder_color", c, DIM.darkened(0.15))
	_t.set_font("font", "TextEdit", font("code"))
	_t.set_stylebox("read_only", "LineEdit", box(BG, LINE.darkened(0.3), 1, 3, 8))
	_t.set_stylebox("background", "ProgressBar", box(BG_2, LINE, 1, 2, 0)); _t.set_stylebox("fill", "ProgressBar", box(ACCENT, ACCENT, 0, 2, 0))
	_t.set_stylebox("panel", "TooltipPanel", box2(BG, LINE.lightened(0.15), 1, 12, 9)); _t.set_font_size("font_size", "TooltipLabel", 16); _t.set_color("font_color", "TooltipLabel", TEXT)
	_t.set_stylebox("panel", "PopupMenu", box(BG_2, LINE.lightened(0.15), 1, 3, 6)); _t.set_stylebox("hover", "PopupMenu", box(ACCENT, ACCENT, 0, 2, 4))
	_t.set_color("font_color", "PopupMenu", TEXT); _t.set_color("font_hover_color", "PopupMenu", BG); _t.set_constant("v_separation", "PopupMenu", 10)
	_t.set_stylebox("panel", "PopupPanel", box(BG_2, LINE.lightened(0.15), 1, 3, 10))
	# sliders, scroll bars, switches
	var track := box(BG_2, LINE, 1, 3, 0); track.content_margin_top = 4; track.content_margin_bottom = 4
	var fill := box(ACCENT.darkened(0.25), ACCENT.darkened(0.25), 0, 3, 0); fill.content_margin_top = 4; fill.content_margin_bottom = 4
	_t.set_stylebox("slider", "HSlider", track); _t.set_stylebox("grabber_area", "HSlider", fill); _t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	_t.set_icon("grabber", "HSlider", _pic("knob")); _t.set_icon("grabber_highlight", "HSlider", _pic("knob_hot")); _t.set_icon("grabber_disabled", "HSlider", _pic("knob_off"))
	for c in ["VScrollBar", "HScrollBar"]:
		_t.set_stylebox("scroll", c, box(Color(BG_2, 0.7), Color.TRANSPARENT, 0, 4, 4)); _t.set_stylebox("scroll_focus", c, box(Color(BG_2, 0.7), Color.TRANSPARENT, 0, 4, 4))
		_t.set_stylebox("grabber", c, box(LINE, Color.TRANSPARENT, 0, 4, 4)); _t.set_stylebox("grabber_highlight", c, box(LINE.lightened(0.2), Color.TRANSPARENT, 0, 4, 4)); _t.set_stylebox("grabber_pressed", c, box(ACCENT, Color.TRANSPARENT, 0, 4, 4))
	for c in ["CheckButton", "CheckBox"]:
		var sw := "switch" if c == "CheckButton" else "tick"
		_t.set_icon("checked", c, _pic(sw + "_on")); _t.set_icon("unchecked", c, _pic(sw + "_off")); _t.set_icon("checked_disabled", c, _pic(sw + "_on")); _t.set_icon("unchecked_disabled", c, _pic(sw + "_off"))
		for st in ["normal", "pressed", "hover", "hover_pressed", "disabled"]: _t.set_stylebox(st, c, box2(Color(BG_3, 0.6) if st.begins_with("hover") else Color.TRANSPARENT, Color.TRANSPARENT, 0, 6, 5))
		_t.set_stylebox("focus", c, box2(Color.TRANSPARENT, ACCENT, 2, 6, 5)); _t.set_color("font_pressed_color", c, TEXT); _t.set_color("font_hover_color", c, Color.WHITE); _t.set_color("font_hover_pressed_color", c, Color.WHITE)
		_t.set_constant("h_separation", c, 12)
	# tabs, lists
	for c in ["TabBar", "TabContainer"]:
		_t.set_stylebox("tab_selected", c, box2(BG_3, ACCENT, 0, 16, 9)); _t.set_stylebox("tab_unselected", c, box2(BG, LINE, 0, 16, 9)); _t.set_stylebox("tab_hovered", c, box2(BG_2, LINE, 0, 16, 9)); _t.set_stylebox("tab_focus", c, box2(Color.TRANSPARENT, ACCENT, 2, 16, 9))
		_t.set_color("font_selected_color", c, TEXT); _t.set_color("font_unselected_color", c, DIM); _t.set_color("font_hovered_color", c, TEXT)
	_t.set_stylebox("panel", "TabContainer", box(BG, LINE, 1, 3, 12))
	for c in ["ItemList", "Tree"]:
		_t.set_stylebox("panel", c, box(BG_2, LINE, 1, 3, 6)); _t.set_stylebox("focus", c, box(Color.TRANSPARENT, ACCENT, 1, 3, 6)); _t.set_color("font_color", c, TEXT); _t.set_color("font_selected_color", c, BG); _t.set_color("font_hovered_color", c, Color.WHITE)
		for k in ["selected", "selected_focus"]: _t.set_stylebox(k, c, box(ACCENT, ACCENT, 0, 2, 4))
		_t.set_stylebox("hovered", c, box(BG_3, BG_3, 0, 2, 4))
	var rule_box := StyleBoxLine.new(); rule_box.color = Color(LINE, 0.7); rule_box.thickness = 1
	var vrule := rule_box.duplicate() as StyleBoxLine; vrule.vertical = true
	_t.set_stylebox("separator", "HSeparator", rule_box); _t.set_stylebox("separator", "VSeparator", vrule); _t.set_constant("separation", "HSeparator", 9); _t.set_constant("separation", "VSeparator", 9)
	return _t

## Small pictures for controls that need a texture, drawn from distance fields at twice their size.
static func _pic(id: String) -> ImageTexture:
	match id:
		"knob": return _plot(22, 22, func(p: Vector2) -> Color: return _knob(p, TEXT))
		"knob_hot": return _plot(22, 22, func(p: Vector2) -> Color: return _knob(p, Color.WHITE))
		"knob_off": return _plot(22, 22, func(p: Vector2) -> Color: return _knob(p, DIM.darkened(0.3)))
		"switch_on": return _plot(46, 24, func(p: Vector2) -> Color: return _switch(p, true))
		"switch_off": return _plot(46, 24, func(p: Vector2) -> Color: return _switch(p, false))
		"tick_on": return _plot(22, 22, func(p: Vector2) -> Color: return _tick(p, true))
	return _plot(22, 22, func(p: Vector2) -> Color: return _tick(p, false))
static func _plot(w: int, h: int, f: Callable) -> ImageTexture:
	var img := Image.create_empty(w * 2, h * 2, false, Image.FORMAT_RGBA8)
	for y in h * 2: for x in w * 2: img.set_pixel(x, y, f.call(Vector2(x + 0.5, y + 0.5) * 0.5))
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)
static func _round(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	var q := (p - c).abs() - half + Vector2(r, r)
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - r
static func _ink(c: Color, d: float) -> Color: return Color(c, c.a * clampf(0.5 - d * 1.6, 0.0, 1.0))
static func _knob(p: Vector2, c: Color) -> Color:
	var d := _round(p, Vector2(11, 11), Vector2(6.5, 10), 2.5)
	return _ink(BG if absf(p.x - 11.0) < 0.9 and absf(p.y - 11.0) < 5.0 else c, d)
static func _switch(p: Vector2, on: bool) -> Color:
	var out := _round(p, Vector2(23, 12), Vector2(22, 11), 4.0); var k := _round(p, Vector2(33 if on else 13, 12), Vector2(9, 8), 2.5)
	if k < 0.0: return TEXT if on else DIM
	return _ink(ACCENT if on else (LINE if out > -1.6 else BG_2), out)
static func _tick(p: Vector2, on: bool) -> Color:
	var d := _round(p, Vector2(11, 11), Vector2(10, 10), 3.0)
	if on: return _ink(TEXT if _round(p, Vector2(11, 11), Vector2(5, 5), 1.5) < 0.0 else ACCENT, d)
	return _ink(LINE if d > -1.6 else BG_2, d)

# ---- building blocks ----------------------------------------------------------------------------------------------
static func label(text: String, kind := "body", size := 17, color := TEXT) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_override("font", font(kind)); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color)
	return l
## Text that breaks into lines.
static func text(t: String, size := 17, color := TEXT, kind := "body") -> Label:
	var l := label(t, kind, size, color); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
static func heading(t: String) -> Label: return label(t, "head", 22, TEXT)
static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep)
	return h
static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep)
	return v
## Raised block inside a window.
static func block(pad := 14.0, bg := BG_2) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(bg, Color(LINE, 0.55), 1, 3, pad))
	return p
static func rule() -> HSeparator: return HSeparator.new()
static func gap() -> Control:
	var c := Control.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.follow_focus = true
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_right", 12); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m.add_child(child); s.add_child(m)
	return s
## kind: normal | primary (the one thing to do here) | danger | quiet
static func button(t: String, on_press := Callable(), kind := "normal", tip := "") -> Button:
	var b := Button.new(); b.text = t; b.tooltip_text = tip
	match kind:
		"primary":
			b.add_theme_stylebox_override("normal", box2(ACCENT, ACCENT, 1, 16, 8)); b.add_theme_stylebox_override("hover", box2(ACCENT.lightened(0.15), ACCENT.lightened(0.3), 1, 16, 8))
			b.add_theme_stylebox_override("focus", box2(Color.TRANSPARENT, TEXT, 2, 16, 8)); b.add_theme_stylebox_override("pressed", box2(ACCENT.darkened(0.2), ACCENT, 1, 16, 8))
			for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]: b.add_theme_color_override(c, Color("140a04"))
			b.add_theme_font_override("font", font("bold"))
		"danger":
			b.add_theme_stylebox_override("normal", box2(BG_2, BAD.darkened(0.35), 1, 13, 8)); b.add_theme_stylebox_override("hover", box2(BAD.darkened(0.55), BAD, 1, 13, 8)); b.add_theme_color_override("font_color", BAD.lightened(0.25))
		"quiet":
			b.add_theme_stylebox_override("normal", box2(Color.TRANSPARENT, Color.TRANSPARENT, 0, 9, 5)); b.add_theme_stylebox_override("hover", box2(BG_3, Color.TRANSPARENT, 0, 9, 5)); b.add_theme_color_override("font_color", DIM)
			b.add_theme_stylebox_override("disabled", box2(Color.TRANSPARENT, Color.TRANSPARENT, 0, 9, 5)); b.add_theme_stylebox_override("focus", box2(Color.TRANSPARENT, ACCENT, 2, 9, 5))
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))
	if on_press.is_valid(): b.pressed.connect(on_press)
	return b
## A key as it looks on the keyboard.
static func keycap(key: String, size := 15) -> Label:
	var l := label(key, "bold", size, TEXT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.x = size + 11
	if not _boxes.has("key"):
		var s := box2(Color(BG_3, 0.95), Color("5d7a77"), 1, 6, 1); s.border_width_bottom = 2; _boxes["key"] = s
	l.add_theme_stylebox_override("normal", _boxes["key"])
	return l
## Shared style behind HUD blocks.
static func plate() -> StyleBoxFlat:
	if not _boxes.has("plate"): _boxes["plate"] = box2(PLATE, PLATE_LINE, 1, 14, 10)
	return _boxes["plate"]
## Removes all children now, so a rebuilt list can be measured in the same frame.
static func clear(n: Node) -> void:
	for c in n.get_children(): n.remove_child(c); c.queue_free()
