extends VBoxContainer
## Short messages and things picked up, top right. The same message twice counts up instead of stacking.
const IconView := preload("res://ui/widgets/icon_view.gd")
const MOST := 6
var _live: Array[Control] = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 5)
func say(text: String, kind := "info") -> void:
	if text.strip_edges() == "": return
	for t: Control in _live:
		if t.key == text: t.again(1); return
	_add(text, text, kind, "", 1)
func gained(id: String, n: int) -> void:
	for t: Control in _live:
		if t.key == "+" + id: t.again(n); return
	_add("+" + id, Registry.item_name(id), "item", id, n)
func _add(key: String, text: String, kind: String, item: String, n: int) -> void:
	while _live.size() >= MOST: var old: Control = _live.pop_front(); old.queue_free()
	var t := Toast.new(); t.setup(key, text, kind, item, n); add_child(t); _live.append(t)
	if kind == "bad": Sfx.play("ui_error")
func _process(dt: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var t := _live[i]; t.left -= dt; t.modulate.a = clampf(t.left / 0.6, 0.0, 1.0)
		if t.left <= 0.0: _live.remove_at(i); t.queue_free()

class Toast extends PanelContainer:
	var key := ""
	var left := 4.0
	var _n := 1
	var _item := ""
	var _text := ""
	var _l: Label
	func setup(key_: String, text: String, kind: String, item: String, n: int) -> void:
		key = key_; _item = item; _n = n; _text = text; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_SHRINK_END; left = clampf(2.6 + text.length() * 0.05, 3.5, 8.0)
		var c: Color = {"good": UITheme.OK, "warn": UITheme.WARN, "bad": UITheme.BAD, "item": UITheme.LINE.lightened(0.2)}.get(kind, UITheme.DIM)
		var s := UITheme.box2(UITheme.PLATE, UITheme.PLATE_LINE, 1, 12, 6); s.border_width_right = 4; s.border_color = Color(c, 0.9); s.border_width_left = 0; s.border_width_top = 0; s.border_width_bottom = 0; add_theme_stylebox_override("panel", s)
		var h := UITheme.hbox(9); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(h)
		if item != "": h.add_child(IconView.make("item", item, 28))
		_l = UITheme.label("", "body", 16); h.add_child(_l); _write()
		if text.length() > 46: _l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _l.custom_minimum_size.x = 400
	func again(n: int) -> void: _n += n; left = maxf(left, 3.0); _write()
	func _write() -> void: _l.text = ("+%d  %s" % [_n, _text]) if _item != "" else (_text + ("  × %d" % _n if _n > 1 else ""))
