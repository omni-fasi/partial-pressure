extends Control
## The diver seen from the front, drawn as a fitting chart: what is worn is solid, what is missing is an outline.
var suit: Suit
func _init() -> void: custom_minimum_size = Vector2(190, 400); mouse_filter = Control.MOUSE_FILTER_IGNORE
func put(s: Suit) -> void:
	suit = s; s.changed.connect(queue_redraw); queue_redraw()

func _limb(pts: Array, w: float, c: Color) -> void:
	var p := PackedVector2Array(pts); draw_polyline(p, c, w, true)
	for q in p: draw_circle(q, w * 0.5, c)
func _slab(r: Rect2, c: Color, radius: float, line := Color.TRANSPARENT) -> void:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(int(radius)); s.border_color = line; s.set_border_width_all(2 if line.a > 0.0 else 0); draw_style_box(s, r)

func _draw() -> void:
	if suit == null: return
	var k := minf(size.x / 190.0, size.y / 400.0); draw_set_transform(size * 0.5 - Vector2(95, 200) * k, 0.0, Vector2(k, k))
	var worn: String = suit.gear.body.get("id", ""); var hard := worn == "suit_hard"
	var cloth := {"suit_thermal": Color("a4503a"), "suit_hard": Color("b8913a")}.get(worn, Color("2f4a4b")) as Color
	var edge := UITheme.BG; var trim := cloth.lightened(0.18); var fat := 1.32 if hard else 1.0
	# bottles behind the shoulders
	for e: Array in [["tank", -1.0], ["tank2", 1.0]]:
		var on: bool = not (suit.gear[e[0]] as Dictionary).is_empty(); var x: float = 95.0 + e[1] * (30.0 if not hard else 40.0) - 11.0; var twin: bool = suit.gear[e[0]].get("id", "") == "bottle_twin"
		var live: bool = suit.active_tank == e[0] and on
		_slab(Rect2(x - (4.0 if twin else 0.0), 58, 30 if twin else 22, 104), Color("c9cfcd") if on else Color.TRANSPARENT, 9, UITheme.ACCENT if live else Color(UITheme.LINE.lightened(0.1), 1.0 if on else 0.8))
		if on: draw_rect(Rect2(x + 7.0, 48, 8, 11), Color("8a8f8d"))
	# legs, arms, body
	for m: float in [-1.0, 1.0]:
		_limb([Vector2(95 + m * 15, 222), Vector2(95 + m * 19, 290), Vector2(95 + m * 20, 352)], 27.0 * fat, edge); _limb([Vector2(95 + m * 15, 222), Vector2(95 + m * 19, 290), Vector2(95 + m * 20, 352)], 23.0 * fat, cloth)
		_limb([Vector2(95 + m * 36, 118), Vector2(95 + m * 53, 168), Vector2(95 + m * 58, 212)], 23.0 * fat, edge); _limb([Vector2(95 + m * 36, 118), Vector2(95 + m * 53, 168), Vector2(95 + m * 58, 212)], 19.0 * fat, cloth)
		draw_circle(Vector2(95 + m * 59, 222), 9.0 * fat, Color("1b2524")); draw_line(Vector2(95 + m * 59 - 9 * fat, 211), Vector2(95 + m * 59 + 9 * fat, 211), trim, 3.0)
		if hard:
			for y: float in [252.0, 318.0]: draw_line(Vector2(95 + m * 19 - 15, y), Vector2(95 + m * 19 + 15, y), edge, 3.0)
		if not (suit.gear.feet as Dictionary).is_empty():
			var f := PackedVector2Array([Vector2(95 + m * 12, 352), Vector2(95 + m * 28, 352), Vector2(95 + m * 40, 392), Vector2(95 + m * 12, 392)]); draw_colored_polygon(f, Color("56707c")); draw_line(f[0].lerp(f[1], 0.5), f[2].lerp(f[3], 0.5), Color("83a0ac"), 2.0, true)
		else: _slab(Rect2(95 + m * 20 - 12, 354, 24, 18), Color("1b2524"), 5)
	_slab(Rect2(95 - 38 * fat, 94, 76 * fat, 136), edge, 18); _slab(Rect2(95 - 36 * fat, 96, 72 * fat, 132), cloth, 17)
	draw_rect(Rect2(95 - 36 * fat, 196, 72 * fat, 9), Color("1b2524")); draw_rect(Rect2(88, 195, 14, 11), Color("c9a24a"))
	if worn == "suit_thermal":
		for x: float in [70.0, 82.0, 108.0, 120.0]: draw_line(Vector2(x, 160), Vector2(x, 190), trim, 2.0)
	if hard: draw_arc(Vector2(95, 140), 27, 0, TAU, 32, trim, 3.0, true)
	# breather on the chest
	if not (suit.gear.breather as Dictionary).is_empty():
		_slab(Rect2(70, 126, 50, 56), Color("4f8a6e"), 6, edge); draw_circle(Vector2(83, 142), 6, Color("dfe5e2")); draw_circle(Vector2(107, 142), 6, Color("dfe5e2")); draw_rect(Rect2(78, 158, 34, 14), Color("2b4a3c"))
		for m: float in [-1.0, 1.0]: draw_arc(Vector2(95 + m * 12, 104), 24, -PI * 0.5 if m > 0 else PI * 0.5, PI * 0.5 if m > 0 else PI * 1.5, 14, Color("232c2b"), 6.0, true)
	# head
	if suit.helmet:
		draw_circle(Vector2(95, 58), 37, edge); draw_circle(Vector2(95, 58), 34, Color("d8d5c8") if not hard else cloth.lightened(0.1)); draw_circle(Vector2(95, 60), 23, Color("8c7a45")); draw_circle(Vector2(95, 60), 19.5, Color("12262a"))
		draw_arc(Vector2(95, 60), 13, PI * 1.05, PI * 1.45, 10, Color("6fa0a8"), 3.0, true); _slab(Rect2(66, 88, 58, 11), Color("8c7a45"), 4)
	else:
		_slab(Rect2(84, 78, 22, 24), Color("a87f63"), 6); draw_circle(Vector2(95, 58), 23, Color("b98d6f")); draw_arc(Vector2(95, 56), 21, PI, TAU, 22, Color("3a2f28"), 9.0, true)
		_slab(Rect2(66, 92, 58, 9), Color("8c7a45"), 4); draw_arc(Vector2(95, 58), 34, 0, TAU, 40, Color(UITheme.LINE.lightened(0.1), 0.8), 1.5, true)
	draw_set_transform(Vector2.ZERO)
