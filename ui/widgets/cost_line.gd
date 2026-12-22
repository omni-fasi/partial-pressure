extends Control
## A cost in one line of small pictures with numbers, painted by one node: lists show a hundred of these.
const IconView := preload("res://ui/widgets/icon_view.gd")
var px := 24.0
var tint := UITheme.INK_DIM
var fade := 1.0
var cost := {}
var middle := false                    ## centred instead of from the left
var short := {}                         ## items that are missing: their number turns red
static func make(cost_: Dictionary, px_ := 24.0) -> Control:
	var c: Control = load("res://ui/widgets/cost_line.gd").new(); c.px = px_; c.cost = cost_; c.custom_minimum_size.y = px_ + 2.0; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.clip_contents = true
	return c
func put(short_: Dictionary) -> void:
	if short_ != short: short = short_; queue_redraw()
func _draw() -> void:
	var f := UITheme.font("body"); var x := 0.0; var p := px; var gap := 10.0; var all := 0.0
	for k in 2:                              # a long bill moves closer together before anything is left out
		all = -gap
		for id: String in cost: all += p + 3.0 + gap + f.get_string_size(str(int(cost[id])), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		if k == 0 and all > size.x: p = px * 0.8; gap = 4.0
	if middle: x = maxf(0.0, (size.x - all) * 0.5)
	for id: String in cost:
		var t := str(int(cost[id])); var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		if x + p + 3.0 + w > size.x + 2.0: return
		IconView.paint(self, Rect2(x, (size.y - p) * 0.5, p, p), "item", id, fade)
		draw_string(f, Vector2(x + p + 3.0, size.y * 0.5 + 6.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.INK_BAD if short.has(id) else tint); x += p + w + 3.0 + gap
