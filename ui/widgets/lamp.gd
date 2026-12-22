extends Control
## A pilot lamp behind a bezel. put(0 runs green, 1 waits amber, 2 stopped red, -1 dark). A red one breathes slowly when `pulse` is set.
var level := -1
var pulse := false
static func make(px := 26.0, level_ := -1) -> Control:
	var l: Control = load("res://ui/widgets/lamp.gd").new(); l.custom_minimum_size = Vector2(px, px); l.level = level_; return l
func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; set_process(false)
func put(l: int) -> void:
	if l != level: level = l; queue_redraw(); set_process(pulse and l >= 2); modulate.a = 1.0
func _process(_dt: float) -> void: modulate.a = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.006)
func _draw() -> void:
	var c := size * 0.5; var r := minf(size.x, size.y) * 0.5; var col: Color = [Color("46e07c"), Color("ffb528"), Color("ff3f2b")][clampi(level, 0, 2)] if level >= 0 else Color("3b3a33")
	if level >= 0: for i in 3: draw_circle(c, r * (1.25 + i * 0.22), Color(col, 0.10), true, -1.0, true)
	draw_circle(c + Vector2(0, 1), r, Color(0, 0, 0, 0.4), true, -1.0, true); draw_circle(c, r, Color("191a17"), true, -1.0, true); draw_circle(c, r * 0.86, UITheme.BRASS.darkened(0.25), true, -1.0, true)
	draw_arc(c, r * 0.8, PI * 0.9, PI * 1.7, 16, UITheme.BRASS.lightened(0.5), r * 0.10, true)
	draw_circle(c, r * 0.68, col.darkened(0.45), true, -1.0, true); draw_circle(c + Vector2(0, r * 0.05), r * 0.56, col, true, -1.0, true)
	draw_circle(c + Vector2(-0.16, -0.20) * r, r * 0.22, Color(1, 1, 1, 0.75 if level >= 0 else 0.18), true, -1.0, true)
