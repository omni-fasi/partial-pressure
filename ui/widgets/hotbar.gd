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
func _draw() -> void:
	if inv == null: return
	for i in 8:
		var r := Rect2(i * (PX + GAP), 1, PX, PX); var on := i == held; var s := inv.slots[i]
		draw_rect(r, Color(UITheme.BG_3, 0.92) if on else UITheme.PLATE); draw_rect(r.grow(-0.5), UITheme.ACCENT if on else UITheme.PLATE_LINE, false, 2.0 if on else 1.0)
		if not s.is_empty(): Slot.paint_item(self, r, s, 1.0 if on else 0.88)
		draw_string(UITheme.font("mono"), r.position + Vector2(5, 16), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT if on else UITheme.DIM)
