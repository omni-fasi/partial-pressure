extends Control
## Small line symbols drawn in code: `Glyph.make("heart", 20, color)` for a node, `Glyph.draw_on(canvas, name, rect, color)` inside a _draw().
var glyph := "dot":
	set(v): glyph = v; queue_redraw()
var tint := UITheme.TEXT:
	set(v):
		if v != tint: tint = v; queue_redraw()

static func make(name_: String, size_ := 20.0, color := UITheme.TEXT) -> Control:
	var g: Control = load("res://ui/widgets/glyph.gd").new(); g.glyph = name_; g.tint = color; g.custom_minimum_size = Vector2(size_, size_)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g
func _draw() -> void:
	var s := minf(size.x, size.y); draw_on(self, glyph, Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s)), tint)

static func draw_on(c: CanvasItem, name_: String, r: Rect2, col: Color) -> void:
	var o := r.position; var s := r.size.x; var w := maxf(1.6, s * 0.095)
	var pt := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match name_:
		"heart":
			var p := PackedVector2Array()
			for i in 25:
				var a := TAU * i / 24.0; p.append(o + s * Vector2(0.5 + 0.0275 * 16.0 * pow(sin(a), 3.0), 0.46 - 0.0275 * (13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))))
			c.draw_colored_polygon(p.slice(0, 24), col)
		"food":
			c.draw_line(pt.call(0.32, 0.10), pt.call(0.32, 0.92), col, w, true); c.draw_arc(pt.call(0.32, 0.22), s * 0.15, 0.0, PI, 10, col, w * 0.8, true)
			for x: float in [0.17, 0.47]: c.draw_line(pt.call(x, 0.08), pt.call(x, 0.24), col, w * 0.8, true)
			c.draw_colored_polygon(PackedVector2Array([pt.call(0.66, 0.08), pt.call(0.80, 0.16), pt.call(0.84, 0.50), pt.call(0.66, 0.56)]), col); c.draw_line(pt.call(0.70, 0.40), pt.call(0.70, 0.92), col, w, true)
		"water":
			var p := PackedVector2Array([pt.call(0.5, 0.06)])
			for i in 15: var a := -0.42 + (PI + 0.84) * i / 14.0; p.append(pt.call(0.5 + 0.31 * cos(a), 0.62 + 0.31 * sin(a)))
			c.draw_colored_polygon(p, col)
		"warmth":
			c.draw_circle(pt.call(0.5, 0.76), s * 0.17, col); c.draw_line(pt.call(0.5, 0.36), pt.call(0.5, 0.7), col, w * 1.3, true)
			c.draw_polyline(PackedVector2Array([pt.call(0.38, 0.62), pt.call(0.38, 0.16), pt.call(0.44, 0.08), pt.call(0.56, 0.08), pt.call(0.62, 0.16), pt.call(0.62, 0.62)]), col, w * 0.7, true)
		"rest":
			var p := PackedVector2Array()
			for i in 17: var a := 0.9 + 4.2 * i / 16.0; p.append(pt.call(0.5 + 0.40 * cos(a), 0.5 + 0.40 * sin(a)))
			for i in 13: var a := 4.75 - 3.5 * i / 12.0; p.append(pt.call(0.66 + 0.30 * cos(a), 0.44 + 0.30 * sin(a)))
			c.draw_colored_polygon(p, col)
		"power":
			c.draw_colored_polygon(PackedVector2Array([pt.call(0.60, 0.04), pt.call(0.20, 0.56), pt.call(0.46, 0.56), pt.call(0.38, 0.96), pt.call(0.80, 0.40), pt.call(0.53, 0.40)]), col)
		"gas":
			c.draw_arc(pt.call(0.38, 0.62), s * 0.26, 0, TAU, 24, col, w * 0.9, true); c.draw_arc(pt.call(0.74, 0.32), s * 0.15, 0, TAU, 18, col, w * 0.9, true); c.draw_circle(pt.call(0.72, 0.80), s * 0.08, col)
		"data":
			for q: Vector2 in [Vector2(0.18, 0.5), Vector2(0.80, 0.2), Vector2(0.80, 0.8)]: c.draw_circle(o + q * s, s * 0.12, col); c.draw_line(pt.call(0.18, 0.5), o + q * s, col, w * 0.8, true)
		"helmet", "helmet_off":
			c.draw_arc(pt.call(0.5, 0.46), s * 0.38, PI * 0.8, PI * 2.2, 26, col, w, true); c.draw_line(pt.call(0.14, 0.86), pt.call(0.86, 0.86), col, w * 1.4, true)
			c.draw_line(pt.call(0.19, 0.68), pt.call(0.14, 0.86), col, w, true); c.draw_line(pt.call(0.81, 0.68), pt.call(0.86, 0.86), col, w, true)
			c.draw_arc(pt.call(0.5, 0.48), s * 0.20, 0, TAU, 22, col, w * 0.8, true)
			if name_ == "helmet_off": c.draw_line(pt.call(0.06, 0.96), pt.call(0.94, 0.06), col, w, true)
		"bottle":
			c.draw_style_box(_solid(col, s * 0.12), Rect2(o + Vector2(0.30, 0.26) * s, Vector2(0.40, 0.70) * s)); c.draw_line(pt.call(0.5, 0.08), pt.call(0.5, 0.28), col, w * 1.2); c.draw_line(pt.call(0.34, 0.11), pt.call(0.66, 0.11), col, w * 1.2)
		"up": c.draw_colored_polygon(PackedVector2Array([pt.call(0.5, 0.16), pt.call(0.90, 0.78), pt.call(0.10, 0.78)]), col)
		"down": c.draw_colored_polygon(PackedVector2Array([pt.call(0.5, 0.84), pt.call(0.90, 0.22), pt.call(0.10, 0.22)]), col)
		"base": c.draw_colored_polygon(PackedVector2Array([pt.call(0.5, 0.08), pt.call(0.96, 0.50), pt.call(0.80, 0.50), pt.call(0.80, 0.92), pt.call(0.20, 0.92), pt.call(0.20, 0.50), pt.call(0.04, 0.50)]), col)
		"sub": c.draw_style_box(_solid(col, s * 0.2), Rect2(o + Vector2(0.04, 0.40) * s, Vector2(0.92, 0.40) * s)); c.draw_rect(Rect2(o + Vector2(0.38, 0.20) * s, Vector2(0.24, 0.24) * s), col)
		"goal": c.draw_colored_polygon(PackedVector2Array([pt.call(0.5, 0.04), pt.call(0.92, 0.5), pt.call(0.5, 0.96), pt.call(0.08, 0.5)]), col)
		"warn":
			c.draw_polyline(PackedVector2Array([pt.call(0.5, 0.10), pt.call(0.95, 0.90), pt.call(0.05, 0.90), pt.call(0.5, 0.10), pt.call(0.95, 0.90)]), col, w, true); c.draw_line(pt.call(0.5, 0.38), pt.call(0.5, 0.64), col, w * 1.2); c.draw_circle(pt.call(0.5, 0.77), w * 0.75, col)
		"star", "star_off":
			var p := PackedVector2Array()
			for i in 11: var a := -PI * 0.5 + TAU * i / 10.0; p.append(o + s * (Vector2(0.5, 0.53) + Vector2(cos(a), sin(a)) * (0.47 if i % 2 == 0 else 0.20)))
			if name_ == "star": c.draw_colored_polygon(p.slice(0, 10), col)
			else: c.draw_polyline(p, col, w * 0.7, true)
		"cross": c.draw_line(pt.call(0.2, 0.2), pt.call(0.8, 0.8), col, w, true); c.draw_line(pt.call(0.8, 0.2), pt.call(0.2, 0.8), col, w, true)
		"remove":
			c.draw_arc(pt.call(0.5, 0.5), s * 0.40, 0, TAU, 32, col, w, true); c.draw_line(pt.call(0.30, 0.5), pt.call(0.70, 0.5), col, w * 1.4, true)
		"lock": c.draw_rect(Rect2(o + Vector2(0.2, 0.46) * s, Vector2(0.6, 0.46) * s), col); c.draw_arc(pt.call(0.5, 0.46), s * 0.20, PI, TAU, 14, col, w, true)
		_: c.draw_circle(pt.call(0.5, 0.5), s * 0.28, col)
static func _solid(c: Color, radius: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(int(radius)); return b
