extends Control
## A dot in the middle of the screen, and a ring that fills while a key has to be held.
var progress := 0.0
var hot := false                       ## there is something to use
func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; custom_minimum_size = Vector2(64, 64)
	set_anchors_preset(Control.PRESET_CENTER); offset_left = -32.0; offset_top = -32.0; offset_right = 32.0; offset_bottom = 32.0      # no parent yet: the preset would put its corner in the middle
func put(p: float, hot_: bool) -> void:
	if absf(p - progress) > 0.004 or hot_ != hot or (p == 0.0) != (progress == 0.0): progress = p; hot = hot_; queue_redraw()
func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, 3.6 if hot else 3.0, Color(0, 0, 0, 0.55)); draw_circle(c, 2.3 if hot else 1.7, UITheme.ACCENT if hot else Color(UITheme.TEXT, 0.9))
	if progress > 0.0:
		draw_arc(c, 19.0, 0.0, TAU, 40, Color(0, 0, 0, 0.45), 6.0, true); draw_arc(c, 19.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 40, UITheme.ACCENT, 4.0, true)
