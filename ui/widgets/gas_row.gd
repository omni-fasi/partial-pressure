extends Control
## One gas on the HUD: name, partial pressure, trend arrow and a scale with coloured bands.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
var gas := "o2"
var label := "O2"
var kpa := 0.0
var dir := 0
var known := true                      ## false: not breathing anything
var _shown := []

static func make(gas_: String, label_: String) -> Control:
	var g: Control = load("res://ui/widgets/gas_row.gd").new(); g.gas = gas_; g.label = label_; g.custom_minimum_size = Vector2(344, 34); g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g
func put(kpa_: float, dir_: int, known_ := true) -> void:
	kpa = kpa_; dir = dir_; known = known_
	var now := [Show.pp(kpa), dir, known, int(Show.along(gas, kpa) * 150.0)]
	if now != _shown: _shown = now; queue_redraw()

func _draw() -> void:
	var lv := Show.level(gas, kpa) if known else 2; var col := UITheme.level_color(lv); var y := size.y * 0.5
	draw_string(UITheme.font("head"), Vector2(0, y + 7), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UITheme.DIM)
	var num := UITheme.font("mono_bold")
	draw_string(num, Vector2(38, y + 9), Show.pp(kpa) if known else "-", HORIZONTAL_ALIGNMENT_RIGHT, 72, 24, col)
	draw_string(UITheme.font("body"), Vector2(115, y + 8), "kPa", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM)
	if dir != 0 and known: Glyph.draw_on(self, "up" if dir > 0 else "down", Rect2(151, y - 6, 13, 13), col if lv > 0 else UITheme.TEXT)
	draw_scale(self, Rect2(176, y - 4, size.x - 176, 8), gas, kpa if known else -1.0, 0.8)

## The band scale on its own, also used by windows. A negative value draws no marker.
static func draw_scale(c: CanvasItem, r: Rect2, gas_: String, kpa_: float, alpha := 1.0) -> void:
	var b: Dictionary = Show.BANDS[gas_]; var at: Array = b.at; var here := clampf(Show.along(gas_, kpa_), 0.0, 1.0)
	for i in b.levels.size():
		var x0 := r.position.x + r.size.x * float(at[i]); var x1 := r.position.x + r.size.x * float(at[i + 1])
		var on: bool = kpa_ >= 0.0 and here >= float(at[i]) and (here < float(at[i + 1]) or i == b.levels.size() - 1 and here >= float(at[i]))
		var base := UITheme.level_color(b.levels[i], UITheme.OK)
		c.draw_rect(Rect2(x0, r.position.y, maxf(1.0, x1 - x0 - 2.0), r.size.y), Color(base, alpha) if on else Color(base.lerp(Color("4a5a58"), 0.45), 0.42 * alpha))
	if kpa_ < 0.0: return
	var x := r.position.x + here * (r.size.x - 2.0)
	c.draw_rect(Rect2(x - 3.5, r.position.y - 5.0, 7.0, r.size.y + 10.0), Color(0.02, 0.05, 0.05, 0.9)); c.draw_rect(Rect2(x - 1.5, r.position.y - 4.0, 3.0, r.size.y + 8.0), UITheme.TEXT)
