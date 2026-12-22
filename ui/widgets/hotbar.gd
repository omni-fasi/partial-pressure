extends Control
## Eight things in reach, along the bottom. The name of what is in hand shows for a moment after changing.
const Slot := preload("res://ui/widgets/slot.gd")
const PX := 62.0
const GAP := 5.0
var inv: Inventory
var held := 0
var _sig := []
func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; custom_minimum_size = Vector2(PX * 8 + GAP * 7, PX + 2); size_flags_horizontal = Control.SIZE_SHRINK_CENTER
func put(inv_: Inventory, held_: int) -> void:
	inv = inv_; held = held_; var sig := [held]
	for i in 8:
		var s := inv.slots[i]; sig.append(s.get("id", "")); sig.append(s.get("count", 0)); sig.append(int(Slot.Items.meter(s) * 40.0))
	if sig != _sig: _sig = sig; queue_redraw()
static var _boxes: Array = []
static func _box(on: bool) -> StyleBox:
	if _boxes.is_empty(): _boxes = [UITheme.box(UITheme.PLATE, UITheme.PLATE_LINE, 1, 6), UITheme.box(Color(UITheme.BG_3, 0.95), UITheme.ACCENT, 3, 6)]
	return _boxes[int(on)]
func _draw() -> void:
	if inv == null: return
	for i in 8:
		var r := Rect2(i * (PX + GAP), 1, PX, PX); var on := i == held; var s := inv.slots[i]
		draw_style_box(_box(on), r)
		if not s.is_empty(): Slot.paint_item(self, r, s, 1.0 if on else 0.88)
		draw_string(UITheme.font("bold"), r.position + Vector2(6, 20), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT if on else UITheme.DIM)
