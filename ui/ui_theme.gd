class_name UITheme
extends RefCounted
## Look: the panels on the lander's wall. Two surfaces, and every colour belongs to one of them:
##   enamel (windows)  cream sheet, dark ink, orange trim, raised keys:  FACE FACE_2 FACE_3 SEAM INK INK_DIM INK_OK INK_WARN INK_BAD
##   bakelite (HUD, screens, slots)  near-black, cream lettering:        BG BG_2 BG_3 LINE TEXT DIM OK WARN BAD
## Orange = you can act here. Green runs, amber waits, red stopped. How to use it all: docs/round4/UI_KIT.md
const FACE := Color("e8dfc8")          ## enamel
const FACE_2 := Color("ddd2b7")        ## a sheet or field set into it
const FACE_3 := Color("f6f0df")        ## under the mouse, or chosen
const SEAM := Color("9d947a")
const INK := Color("1a1b18")
const INK_DIM := Color("403d32")
const INK_OK := Color("14462a")
const INK_WARN := Color("5a3500")
const INK_BAD := Color("7a1107")
const INK_ACTION := Color("8a3204")    ## orange lettering
const BG := Color("141716")            ## bakelite
const BG_2 := Color("1f2322")
const BG_3 := Color("2f3532")
const LINE := Color("515a54")
const TEXT := Color("efe7d2")
const DIM := Color("b3b09c")
const ACCENT := Color("f2762e")
const OK := Color("76d694")
const WARN := Color("f4b93a")
const BAD := Color("ff6a55")
const TUBE_BG := Color("06130c")       ## the green screens
const TUBE := Color("6df59b")
const TUBE_DIM := Color("45b872")
const BRASS := Color("c39a45")
const PLATE := Color(0.055, 0.062, 0.058, 0.88)      ## behind HUD text, so it reads over sand and over black water
const PLATE_LINE := Color(0.62, 0.60, 0.50, 0.30)
const AUTO := Color(0, 0, 0, 0)        ## label colour: whatever the surface it stands on uses
const SMALLEST := 18                   ## no text below this, whatever is asked for
## Line and port colours, the same hues as the pipes and cables in the world.
const NET_COLORS := {"power": Color("eab13c"), "gas": Color("6ea6ee"), "water": Color("3fbfae"), "data": Color("b9bfc4")}
const Bevel := preload("res://ui/widgets/bevel.gd")
const F := "res://assets/fonts/"
const FONTS := {"body": "B612-Regular.ttf", "bold": "B612-Bold.ttf", "mono": "B612-Regular.ttf", "mono_bold": "B612-Bold.ttf", "code": "B612Mono-Regular.ttf", "code_bold": "B612Mono-Bold.ttf", "head": "BarlowCondensed-SemiBold.ttf", "label": "BarlowCondensed-Medium.ttf"}
static var _dark: Theme
static var _light: Theme
static var _tube: Theme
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
## The same on enamel, where the bright colours cannot be read.
static func ink_level(level: int, fine := INK) -> Color: return INK_BAD if level >= 2 else (INK_WARN if level == 1 else fine)

## Dark surfaces: HUD, main menu, anything over the view.
static func theme() -> Theme:
	if _dark == null: _dark = _make(false)
	return _dark
## Enamel: every UIWindow.
static func enamel() -> Theme:
	if _light == null: _light = _make(true)
	return _light
## Green screens set into a panel: the dark theme with green lettering.
static func tube() -> Theme:
	if _tube == null:
		_tube = theme().duplicate() as Theme; _tube.set_color("font_color", "Label", TUBE); _tube.set_color("default_color", "RichTextLabel", TUBE); _tube.set_default_font(font("mono"))
	return _tube

const CAP := Color("f3ecd9")           ## a key cap, a little lighter than the panel
const WELL := Color("1a1e1c")          ## the inside of a field
const TRAY := Color("cdc2a6")          ## the bottom of an item slot, stamped into the enamel
static func key_box(face := CAP, down := false, ring := Color.TRANSPARENT, side := 14.0, top := 8.0) -> StyleBox:
	var b := Bevel.make(Bevel.KEY, face, side, top); b.down = down; b.ring = ring
	b.content_margin_top = top + (1.0 if down else -1.0); b.content_margin_bottom = top + (0.0 if down else 2.0)
	return b
static func well_box(face := WELL, side := 10.0, top := 8.0, ring := Color.TRANSPARENT) -> StyleBox:
	var b := Bevel.make(Bevel.WELL, face, side, top, 4); b.ring = ring
	return b
## The line of a list: `on` chosen, `hot` under the mouse. Shared so that every list looks alike.
static func row_box(on: bool, hot: bool, side := 10.0, top := 5.0) -> StyleBox:
	var k := "row%d%d%d%d" % [int(on), int(hot), side, top]
	if not _boxes.has(k):
		var s := box2(FACE_3 if on else (Color(FACE_3, 0.6) if hot else Color(FACE_3, 0.0)), ACCENT, 0, side, top, 4)
		if on: s.border_width_left = 6
		_boxes[k] = s
	return _boxes[k]

static func _make(light: bool) -> Theme:
	var t := Theme.new(); var ink := INK if light else TEXT; var soft := INK_DIM if light else DIM; var none := StyleBoxEmpty.new()
	t.default_font = font("body"); t.default_font_size = SMALLEST
	for c in ["Label", "CheckButton", "CheckBox"]: t.set_color("font_color", c, ink)
	t.set_color("default_color", "RichTextLabel", ink)
	for k in ["bold_font", "mono_font"]: t.set_font(k, "RichTextLabel", font("bold" if k == "bold_font" else "code"))
	for k in ["normal_font_size", "bold_font_size", "mono_font_size"]: t.set_font_size(k, "RichTextLabel", SMALLEST)
	t.set_stylebox("panel", "PanelContainer", block_box(14.0, FACE_2) if light else plate())
	# raised keys, the same on both surfaces
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, key_box()); t.set_stylebox("hover", c, key_box(Color("fffaf0"), false, ACCENT)); t.set_stylebox("pressed", c, key_box(ACCENT, true)); t.set_stylebox("hover_pressed", c, key_box(ACCENT.lightened(0.12), true))
		t.set_stylebox("disabled", c, box2(Color(SEAM, 0.28), Color(SEAM, 0.8 if light else 0.4), 1, 14, 8, 5)); t.set_stylebox("focus", c, _ring(5))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]: t.set_color(k, c, INK)
		t.set_color("font_disabled_color", c, INK_DIM if light else DIM)
	t.set_icon("arrow", "OptionButton", pic("arrow")); t.set_constant("arrow_margin", "OptionButton", 12)
	# a key without a cap: links and small extras
	t.set_type_variation("QuietButton", "Button")
	t.set_stylebox("normal", "QuietButton", box2(Color.TRANSPARENT, Color.TRANSPARENT, 0, 10, 6, 5)); t.set_stylebox("hover", "QuietButton", box2(Color(FACE_3 if light else BG_3, 0.9), Color.TRANSPARENT, 0, 10, 6, 5)); t.set_stylebox("pressed", "QuietButton", box2(Color(FACE_3 if light else BG_3, 0.9), Color.TRANSPARENT, 0, 10, 6, 5)); t.set_stylebox("disabled", "QuietButton", box2(Color.TRANSPARENT, Color.TRANSPARENT, 0, 10, 6, 5))
	for k in ["font_color", "font_disabled_color", "font_focus_color"]: t.set_color(k, "QuietButton", soft)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: t.set_color(k, "QuietButton", ink)
	# fields are little screens
	for c in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", c, well_box(TUBE_BG)); t.set_stylebox("focus", c, _ring(4)); t.set_color("font_color", c, TUBE); t.set_color("font_placeholder_color", c, TUBE_DIM); t.set_color("caret_color", c, ACCENT); t.set_color("selection_color", c, Color(ACCENT, 0.45))
		t.set_color("font_selected_color", c, Color.WHITE)
	t.set_color("font_uneditable_color", "LineEdit", TUBE_DIM); t.set_color("clear_button_color", "LineEdit", TUBE); t.set_color("clear_button_color_pressed", "LineEdit", ACCENT)
	t.set_font("font", "TextEdit", font("code")); t.set_stylebox("read_only", "LineEdit", well_box(TUBE_BG))
	t.set_stylebox("background", "ProgressBar", well_box(WELL, 0, 0)); t.set_stylebox("fill", "ProgressBar", box(ACCENT, Color(0, 0, 0, 0.6), 1, 4, 0)); t.set_color("font_color", "ProgressBar", TEXT)
	t.set_stylebox("panel", "TooltipPanel", box2(Color(BG, 0.97), LINE, 1, 13, 9, 5)); t.set_font_size("font_size", "TooltipLabel", SMALLEST); t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "PopupMenu", box(BG, LINE, 1, 5, 7)); t.set_stylebox("hover", "PopupMenu", box(ACCENT, ACCENT, 0, 4, 4)); t.set_color("font_color", "PopupMenu", TEXT); t.set_color("font_hover_color", "PopupMenu", INK); t.set_constant("v_separation", "PopupMenu", 10)
	t.set_stylebox("panel", "PopupPanel", box(BG, LINE, 1, 5, 10))
	# a fader in its groove
	var track := well_box(WELL, 0, 5); var fill := box(ACCENT, Color(0, 0, 0, 0.6), 1, 4, 0); fill.content_margin_top = 5; fill.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track); t.set_stylebox("grabber_area", "HSlider", fill); t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", pic("fader")); t.set_icon("grabber_highlight", "HSlider", pic("fader_hot")); t.set_icon("grabber_disabled", "HSlider", pic("fader"))
	for c in ["VScrollBar", "HScrollBar"]:
		for k in ["scroll", "scroll_focus"]: t.set_stylebox(k, c, box(Color(0, 0, 0, 0.16 if light else 0.4), Color.TRANSPARENT, 0, 6, 6))
		t.set_stylebox("grabber", c, box(Color("5f5a49") if light else LINE, Color.TRANSPARENT, 0, 6, 6)); t.set_stylebox("grabber_highlight", c, box(INK_DIM if light else DIM, Color.TRANSPARENT, 0, 6, 6)); t.set_stylebox("grabber_pressed", c, box(ACCENT, Color.TRANSPARENT, 0, 6, 6))
	for c in ["CheckButton", "CheckBox"]:
		var sw := "switch" if c == "CheckButton" else "tick"
		for k in ["checked", "unchecked"]: t.set_icon(k, c, pic(sw + ("_on" if k == "checked" else "_off"))); t.set_icon(k + "_disabled", c, pic(sw + ("_on" if k == "checked" else "_off")))
		for st in ["normal", "pressed", "hover", "hover_pressed", "disabled"]: t.set_stylebox(st, c, box2(Color(FACE_3 if light else BG_3, 0.8 if st.begins_with("hover") else 0.0), Color.TRANSPARENT, 0, 6, 4, 5))
		t.set_stylebox("focus", c, _ring(5)); t.set_constant("h_separation", c, 12); t.set_color("font_disabled_color", c, soft)
		for k in ["font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]: t.set_color(k, c, ink)
	t.set_type_variation("BigSwitch", "CheckButton")
	for k in ["checked", "unchecked"]: t.set_icon(k, "BigSwitch", pic("lever_on" if k == "checked" else "lever_off")); t.set_icon(k + "_disabled", "BigSwitch", pic("lever_off"))
	t.set_font("font", "BigSwitch", font("head")); t.set_font_size("font_size", "BigSwitch", 26)
	for c in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", c, key_box(ACCENT, true)); t.set_stylebox("tab_unselected", c, key_box()); t.set_stylebox("tab_hovered", c, key_box(Color("fffaf0"), false, ACCENT)); t.set_stylebox("tab_focus", c, _ring(5))
		for k in ["font_selected_color", "font_unselected_color", "font_hovered_color"]: t.set_color(k, c, INK)
	t.set_stylebox("panel", "TabContainer", none)
	for c in ["ItemList", "Tree"]:
		t.set_stylebox("panel", c, well_box(WELL)); t.set_stylebox("focus", c, _ring(4)); t.set_color("font_color", c, TEXT); t.set_color("font_selected_color", c, INK); t.set_color("font_hovered_color", c, Color.WHITE)
		for k in ["selected", "selected_focus"]: t.set_stylebox(k, c, box(ACCENT, ACCENT, 0, 3, 4))
		t.set_stylebox("hovered", c, box(BG_3, BG_3, 0, 3, 4))
	var rule_box := StyleBoxLine.new(); rule_box.color = Color(SEAM if light else LINE, 0.9); rule_box.thickness = 2
	var vrule := rule_box.duplicate() as StyleBoxLine; vrule.vertical = true
	t.set_stylebox("separator", "HSeparator", rule_box); t.set_stylebox("separator", "VSeparator", vrule); t.set_constant("separation", "HSeparator", 9); t.set_constant("separation", "VSeparator", 9)
	return t
static func _ring(radius: int) -> StyleBoxFlat:
	var s := box2(Color.TRANSPARENT, ACCENT, 3, 14, 8, radius + 1); s.set_expand_margin_all(2.0)
	return s

## Pictures for controls that need a texture. Vector, so they follow the window's scale.
const _PICS := {
	"arrow": [16, 16, "<path d='M3 5 L8 11 L13 5' fill='none' stroke='#1a1b18' stroke-width='2.6' stroke-linecap='round'/>"],
	"fader": [24, 32, "<rect x='1' y='2' width='22' height='29' rx='4' fill='#000' opacity='.4'/><rect x='1' y='1' width='22' height='28' rx='4' fill='#0f1110'/><rect x='2.5' y='2.5' width='19' height='23' rx='3' fill='#3a3f3c'/><path d='M4 7H20M4 10H20M4 18H20M4 21H20' stroke='#1a1d1b' stroke-width='1.6'/><rect x='3' y='12.6' width='18' height='3' fill='#f3ecd9'/>"],
	"fader_hot": [24, 32, "<rect x='1' y='2' width='22' height='29' rx='4' fill='#000' opacity='.4'/><rect x='1' y='1' width='22' height='28' rx='4' fill='#f2762e'/><rect x='2.5' y='2.5' width='19' height='23' rx='3' fill='#4a504c'/><path d='M4 7H20M4 10H20M4 18H20M4 21H20' stroke='#1a1d1b' stroke-width='1.6'/><rect x='3' y='12.6' width='18' height='3' fill='#f2762e'/>"],
	"tick_on": [28, 28, "<rect x='1' y='1' width='26' height='26' rx='5' fill='#2b2820'/><rect x='2.5' y='2.5' width='23' height='23' rx='4' fill='#1a1e1c'/><path d='M7 14.5 L12 20 L21 8' fill='none' stroke='#f2762e' stroke-width='4' stroke-linecap='round' stroke-linejoin='round'/>"],
	"tick_off": [28, 28, "<rect x='1' y='1' width='26' height='26' rx='5' fill='#2b2820'/><rect x='2.5' y='2.5' width='23' height='23' rx='4' fill='#1a1e1c'/>"],
}
static func pic(id: String) -> Texture2D:
	if _boxes.has("pic_" + id): return _boxes["pic_" + id]
	var p: Array = _PICS[id] if _PICS.has(id) else (_switch(id.ends_with("on")) if id.begins_with("switch") else _lever(id.ends_with("on")))
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %d %d'>%s</svg>" % [p[0], p[1], p[0], p[1], p[2]]
	_boxes["pic_" + id] = DPITexture.create_from_string(svg)
	return _boxes["pic_" + id]
## A slide switch: orange shows when it is on.
static func _switch(on: bool) -> Array:
	var x := 31 if on else 3
	return [58, 30, "<rect x='0' y='0' width='58' height='30' rx='6' fill='#2b2820'/><rect x='1.5' y='1.5' width='55' height='27' rx='5' fill='%s'/><rect x='1.5' y='1.5' width='55' height='5' rx='3' fill='#000' opacity='.35'/><rect x='%d' y='3' width='24' height='25' rx='4' fill='#6b6554'/><rect x='%d' y='3' width='24' height='22' rx='4' fill='#fffaf0'/><rect x='%d' y='4.5' width='24' height='20.5' rx='3.5' fill='#ded5bd'/><path d='M%d 9V20M%d 9V20M%d 9V20' stroke='#8d8570' stroke-width='2'/>" % ["#f2762e" if on else "#1a1e1c", x, x, x, x + 7, x + 12, x + 17]]
## The main switch of a machine: a steel lever in a black plate, thrown up when on.
static func _lever(on: bool) -> Array:
	var tip := "<path d='M27.5 34 L24 12 Q32 5 40 12 L36.5 34 Z' fill='#8b9091'/><path d='M29.5 32 L27 13 Q30 10 32 10 L32 33 Z' fill='#e9ecea'/><ellipse cx='32' cy='11' rx='9' ry='6.5' fill='#c9cecc'/><ellipse cx='31' cy='9.6' rx='6' ry='3.6' fill='#ffffff'/>" if on else "<path d='M27.5 38 L24 60 Q32 67 40 60 L36.5 38 Z' fill='#6f7475'/><path d='M29.5 40 L27 59 Q30 62 32 62 L32 39 Z' fill='#c5c9c7'/><ellipse cx='32' cy='61' rx='9' ry='6.5' fill='#a9aeac'/><ellipse cx='31' cy='59.8' rx='6' ry='3.6' fill='#e3e6e4'/>"
	return [64, 72, "<rect x='1' y='2' width='62' height='69' rx='8' fill='#000' opacity='.3'/><rect x='1' y='1' width='62' height='69' rx='8' fill='#0e100f'/><rect x='2.5' y='2.5' width='59' height='65' rx='7' fill='#2a2e2c'/><rect x='6' y='6' width='52' height='4' rx='2' fill='%s'/><circle cx='32' cy='36' r='15' fill='#0b0c0b'/><circle cx='32' cy='36' r='13' fill='#b98f3d'/><circle cx='32' cy='36' r='13' fill='none' stroke='#7a5c22' stroke-width='2'/><circle cx='32' cy='36' r='8' fill='#141615'/>%s" % ["#f2762e" if on else "#4a4f4c", tip]]

# ---- building blocks ----------------------------------------------------------------------------------------------
## Without a colour the label takes the one of its surface: ink on enamel, cream on bakelite, green on a tube.
static func label(text: String, kind := "body", size := 18, color := AUTO) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_override("font", font(kind)); l.add_theme_font_size_override("font_size", maxi(size, SMALLEST))
	if color.a > 0.0: l.add_theme_color_override("font_color", color)
	return l
## Text that breaks into lines.
static func text(t: String, size := 18, color := AUTO, kind := "body") -> Label:
	var l := label(t, kind, size, color); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
## Stencilled heading of a group.
static func heading(t: String) -> Label: var l := label(t, "head", 26); l.uppercase = true; return l
## Black plate with cream letters, as on the machines.
static func nameplate(t: String, size := 28) -> Label:
	var l := label(t, "head", size, TEXT); l.uppercase = true
	if not _boxes.has("name"): var b := Bevel.make(Bevel.PLATE, BG, 16, 3, 3); b.edge = Color("0a0b0a"); b.content_margin_top = 2; b.content_margin_bottom = 5; _boxes["name"] = b
	l.add_theme_stylebox_override("normal", _boxes["name"]); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l
static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep)
	return h
static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep)
	return v
## The same, but only as high as what is in it, up to `most`; with `step` (row and gap) it shows whole rows. For everything that is not a page by itself.
static func fit(child: Control, most: float, step := 0.0, gap_ := 0.0) -> ScrollContainer: return (load("res://ui/widgets/fit_scroll.gd") as GDScript).call("make", child, most, step, gap_)
## A sheet set into the panel, to hold things that belong together.
static func block(pad := 14.0, bg := FACE_2) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", block_box(pad, bg))
	return p
static func block_box(pad: float, bg: Color) -> StyleBox:
	if bg.a < 0.5 or bg.v < 0.4: return box(bg, Color(LINE, 0.7), 1, 4, pad)
	var b := Bevel.make(Bevel.WELL, bg, pad, pad, 5); b.edge = SEAM
	return b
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
		"primary": _caps(b, ACCENT, INK); b.add_theme_font_override("font", font("bold"))
		"danger": _caps(b, Color("a3261a"), Color("fff4e4"))
		"quiet": b.theme_type_variation = "QuietButton"
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))
	if on_press.is_valid(): b.pressed.connect(on_press)
	return b
static func _caps(b: Button, c: Color, ink: Color) -> void:
	var k := "caps" + c.to_html()
	if not _boxes.has(k): _boxes[k] = [key_box(c, false, Color.TRANSPARENT, 18), key_box(c.lightened(0.12), false, INK, 18), key_box(c.darkened(0.12), true, Color.TRANSPARENT, 18)]
	var three: Array = _boxes[k]; b.add_theme_stylebox_override("normal", three[0]); b.add_theme_stylebox_override("hover", three[1]); b.add_theme_stylebox_override("pressed", three[2])
	for x in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]: b.add_theme_color_override(x, ink)
## A key as it looks on the keyboard.
static func keycap(key: String, size := 18) -> Label:
	var l := label(key, "bold", size, INK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.x = size + 13
	if not _boxes.has("key"): var b := key_box(CAP, false, Color.TRANSPARENT, 7, 2); b.content_margin_top = 0; b.content_margin_bottom = 4; _boxes["key"] = b
	l.add_theme_stylebox_override("normal", _boxes["key"])
	return l
## Shared style behind HUD blocks: a black engraved plate.
static func plate() -> StyleBoxFlat:
	if not _boxes.has("plate"): _boxes["plate"] = box2(PLATE, PLATE_LINE, 1, 14, 9, 6)
	return _boxes["plate"]
## Removes all children now, so a rebuilt list can be measured in the same frame.
static func clear(n: Node) -> void:
	for c in n.get_children(): n.remove_child(c); c.queue_free()
