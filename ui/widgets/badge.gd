extends Control
## A socket: a round black plate with a small symbol in it, for pipes, cables and warnings on enamel, where bright colours need a dark ground.
const Glyph := preload("res://ui/widgets/glyph.gd")
var glyph := "dot"
var tint := UITheme.TEXT
static func make(glyph_: String, color: Color, px := 34.0) -> Control:
	var b: Control = load("res://ui/widgets/badge.gd").new(); b.glyph = glyph_; b.tint = color; b.custom_minimum_size = Vector2(px, px); return b
func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
func _draw() -> void:
	var c := size * 0.5; var r := minf(size.x, size.y) * 0.5; draw_circle(c, r, Color("0d0f0e"), true, -1.0, true); draw_circle(c, r * 0.90, UITheme.BG_3, true, -1.0, true); draw_circle(c + Vector2(0, 1), r * 0.80, UITheme.BG, true, -1.0, true)
	Glyph.draw_on(self, glyph, Rect2(c - Vector2(r, r) * 0.55, Vector2(r, r) * 1.1), tint)
