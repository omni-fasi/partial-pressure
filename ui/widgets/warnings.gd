extends VBoxContainer
## The dangers of the moment, worst first, each with the time that is left. Fed with Physiology.warnings() rows and room alarms.
const Glyph := preload("res://ui/widgets/glyph.gd")
const Lamp := preload("res://ui/widgets/lamp.gd")
const MOST := 4
var _rows: Array[Control] = []
var _known := {}                       ## id -> level, to sound off only when something is new or worse
var _again := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; alignment = BoxContainer.ALIGNMENT_BEGIN; add_theme_constant_override("separation", 5)
	for i in MOST: var r := Row.new(); r.visible = false; add_child(r); _rows.append(r)

## rows: [{id, text, level, eta}]. Returns nothing; plays the alarm sounds itself.
func put(rows: Array, dt: float, sound := true) -> void:
	for i in MOST:
		_rows[i].visible = i < rows.size()
		if i < rows.size(): _rows[i].put(rows[i], rows.size() - MOST if i == MOST - 1 else 0)
	var worse := 0; var now := {}
	for w: Dictionary in rows:
		now[w.id] = w.level
		if int(w.level) > int(_known.get(w.id, 0)): worse = maxi(worse, w.level)
	_again -= dt
	var danger: bool = rows.size() > 0 and int(rows[0].level) >= 2
	if sound and worse > 0: Sfx.play("alarm_danger" if worse >= 2 else "alarm_caution"); _again = 14.0
	elif sound and danger and _again <= 0.0: Sfx.play("alarm_danger"); _again = 14.0
	_known = now

class Row extends PanelContainer:
	var _bar: Control
	var _text: Label
	var _time: Label
	var _more: Label
	var _level := 0
	static var _boxes_ := {}
	static var _end_rx := RegEx.create_from_string("(?: in)? (\\d+:\\d\\d|\\d+h \\d\\dm)$")
	static var _any_rx := RegEx.create_from_string("\\d+:\\d\\d|\\d+h \\d\\dm")
	## "CO2 dangerous in 3:20" -> ["CO2 dangerous in", "3:20"], so the time can stand in large figures at the right.
	## The text already carries the time it was written with; the eta only stands in when the text has no time at all.
	static func split(w: Dictionary) -> Array:
		var t: String = w.text; var m := _end_rx.search(t)
		if m: return [t.left(m.get_start()) + (" in" if m.get_string().begins_with(" in") else ""), m.get_string(1)]
		var eta := float(w.get("eta", -1.0))
		return [t, Fmt.time(eta) if eta >= 0.0 and _any_rx.search(t) == null else ""]
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_SHRINK_CENTER; custom_minimum_size = Vector2(420, 44)
		var h := UITheme.hbox(12); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(h); _bar = Lamp.make(28.0, 1); _bar.pulse = true; h.add_child(_bar)
		_text = UITheme.label("", "bold", 20); _text.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; h.add_child(_text); _time = UITheme.label("", "bold", 26); h.add_child(_time); _more = UITheme.label("", "bold", 18, UITheme.DIM); _more.visible = false; h.add_child(_more)
		var e := Control.new(); e.custom_minimum_size.x = 1; e.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(e)
	func put(w: Dictionary, more: int) -> void:
		var p: Array = split(w); _text.text = p[0]; _more.text = "+%d more" % more; _more.visible = more > 0; _time.text = p[1]; _time.visible = p[1] != ""
		if int(w.level) == _level: return
		_level = w.level; var c := UITheme.level_color(_level); _bar.put(_level); _text.add_theme_color_override("font_color", UITheme.TEXT if _level >= 2 else c.lightened(0.15)); _time.add_theme_color_override("font_color", c.lightened(0.15))
		if not _boxes_.has(_level):
			var s := UITheme.box(Color("3a0f0b", 0.90) if _level >= 2 else UITheme.PLATE, Color(c, 0.55), 2, 7, 5.0); s.content_margin_left = 14.0; s.content_margin_right = 14.0; _boxes_[_level] = s
		add_theme_stylebox_override("panel", _boxes_[_level])
