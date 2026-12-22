extends Control
## One item slot: picture, count, a small meter for bottles. Knows drag and drop; everything else it tells its window through signals.
## Either (`inv`, `index`) or, for something worn, (`suit`, `gear`).
signal picked(slot: Control)               ## left click or Enter
signal quick(slot: Control)                ## shift-click or shift-Enter: send it to the other side
signal used(slot: Control)                 ## right click
const Items := preload("res://ui/widgets/items.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
var inv: Inventory
var index := 0
var suit: Suit
var gear := ""
var key_text := ""                         ## hotbar number in the corner
var ghost := ""                            ## faint symbol while a gear slot is empty
var take_only := false                     ## a tray: things come out, nothing goes in
var accept: Array = []                     ## item ids that fit, [] = everything
var selected := false:
	set(v):
		if v != selected: selected = v; queue_redraw()
static var _trays := {}
var _hot := false
var _drop_ok := false

static func make(inv_: Inventory, index_: int, px := 68.0) -> Control:
	var s: Control = load("res://ui/widgets/slot.gd").new(); s.inv = inv_; s.index = index_; s.custom_minimum_size = Vector2(px, px)
	return s
static func worn(suit_: Suit, gear_: String, px := 68.0) -> Control:
	var s: Control = load("res://ui/widgets/slot.gd").new(); s.suit = suit_; s.gear = gear_; s.custom_minimum_size = Vector2(px, px)
	return s
func _init() -> void: focus_mode = Control.FOCUS_ALL
func _ready() -> void:
	mouse_entered.connect(func() -> void: _hot = true; queue_redraw()); mouse_exited.connect(func() -> void: _hot = false; _drop_ok = false; queue_redraw())
	focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
	if inv: inv.changed.connect(queue_redraw)
	if suit: suit.changed.connect(queue_redraw)
func slot() -> Dictionary:
	if suit: return suit.gear.get(gear, {})
	return inv.slots[index] if inv and index < inv.slots.size() else {}

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.shift_pressed: quick.emit(self)
			else: picked.emit(self)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_RIGHT: used.emit(self); accept_event()
	elif e.is_action_pressed("ui_accept"):
		if e is InputEventWithModifiers and e.shift_pressed: quick.emit(self)
		else: picked.emit(self)
		accept_event()
func _get_tooltip(_at: Vector2) -> String: return Items.tip(slot())

func _get_drag_data(_at: Vector2) -> Variant:
	if slot().is_empty(): return null
	var half := Input.is_key_pressed(KEY_CTRL)
	var hold := Control.new(); var v := IconView.make("item", slot().id, 60); v.position = Vector2(-30, -30); hold.add_child(v)
	if int(slot().count) > 1:
		var l := UITheme.label(str(int(slot().count) / 2 if half else int(slot().count)), "mono_bold", 17); l.position = Vector2(12, 8); l.add_theme_constant_override("outline_size", 5); l.add_theme_color_override("font_outline_color", UITheme.BG); hold.add_child(l)
	set_drag_preview(hold)
	return {"from": self, "half": half}
func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or not (data as Dictionary).has("from"): return false
	var s: Dictionary = data.from.slot()
	_drop_ok = not s.is_empty() and data.from != self and (Suit.accepts(gear, s.id) if suit else not take_only and Items.accepts(s.id, accept)); queue_redraw()
	return _drop_ok
func _drop_data(_at: Vector2, data: Variant) -> void:
	_drop_ok = false
	if Items.drop(data.from, self, data.half): Sfx.play("ui_click"); picked.emit(self)
	else: Sfx.play("ui_error")
	queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size); var s := slot()
	draw_style_box(_tray(_hot, UITheme.ACCENT if selected else (UITheme.INK_OK if _drop_ok else (Color(UITheme.ACCENT, 0.75) if has_focus() else Color.TRANSPARENT))), r)
	if s.is_empty():
		if ghost != "": Glyph.draw_on(self, ghost, Rect2(size * 0.5 - Vector2(13, 13), Vector2(26, 26)), Color(UITheme.INK_DIM, 0.6))
	else: paint_item(self, r, s, 1.0, true)
	if key_text != "": draw_string(UITheme.font("bold"), Vector2(6, 20), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.INK_DIM)
## A tray stamped into the panel. The ring marks what is chosen, or where a dragged thing may go.
static func _tray(hot: bool, ring: Color) -> StyleBox:
	var k := "%d%s" % [int(hot), ring.to_html()]
	if not _trays.has(k): _trays[k] = UITheme.well_box(UITheme.FACE_3 if hot else UITheme.TRAY, 0, 0, ring)
	return _trays[k]

## Shared with the hotbar on the HUD, which is dark; `light` is a tray on enamel.
static func paint_item(c: CanvasItem, r: Rect2, s: Dictionary, alpha := 1.0, light := false) -> void:
	IconView.paint(c, r.grow(-r.size.x * 0.10), "item", s.id, alpha)
	if int(s.count) > 1:
		var t := str(int(s.count)); var f := UITheme.font("mono_bold"); var at := Vector2(r.position.x, r.end.y - 6.0)
		c.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6.0, 19, 7, Color(UITheme.CAP if light else UITheme.BG, alpha)); c.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6.0, 19, Color(UITheme.INK if light else UITheme.TEXT, alpha))
	var m := Items.meter(s)
	if m >= 0.0:
		var b := Rect2(r.position.x + 7.0, r.end.y - 10.0, r.size.x - 14.0, 4.0)
		c.draw_rect(b.grow(1.0), Color(UITheme.BG, alpha)); c.draw_rect(Rect2(b.position, Vector2(b.size.x * m, b.size.y)), Color(UITheme.OK if m > 0.35 else (UITheme.WARN if m > 0.12 else UITheme.BAD), alpha))
