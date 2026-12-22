extends Control
## A cost in one line of small pictures with numbers, painted by one node: lists show a hundred of these.
const IconView := preload("res://ui/widgets/icon_view.gd")
var px := 24.0
var tint := UITheme.INK_DIM
var fade := 1.0
var cost := {}
var rows := 1                          ## a long bill may break into a second line
var more := ""                         ## a word after the pictures, such as "2 parts"
var middle := false                    ## centred instead of from the left
var short := {}                         ## items that are missing: their number turns red
static func make(cost_: Dictionary, px_ := 24.0) -> Control:
	var c: Control = load("res://ui/widgets/cost_line.gd").new(); c.px = px_; c.cost = cost_; c.custom_minimum_size.y = px_ + 2.0; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.clip_contents = true
	return c
func put(short_: Dictionary) -> void:
	if short_ != short: short = short_; queue_redraw()
func _draw() -> void:
	var f := UITheme.font("body"); var p := px; var gap := 12.0; var ids: Array = cost.keys(); var lines: Array = [ids]; var tail := f.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x if more != "" else 0.0
	if rows > 1 and _long(f, ids, p, gap) > size.x: lines = [ids.slice(0, ceili(ids.size() * 0.5)), ids.slice(ceili(ids.size() * 0.5))]
	elif _long(f, ids, p, gap) + (tail + gap if tail > 0.0 else 0.0) > size.x: p = px * 0.8; gap = 5.0      # closer together before anything is left out
	for i in lines.size():
		var y := size.y * (i + 0.5) / lines.size(); var last: bool = tail > 0.0 and i == lines.size() - 1; var x := maxf(0.0, (size.x - _long(f, lines[i], p, gap) - (tail + gap if last else 0.0)) * 0.5) if middle else 0.0
		for id: String in lines[i]:
			var t := str(int(cost[id])); var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			if x + p + 3.0 + w > size.x + 2.0: break
			IconView.paint(self, Rect2(x, y - p * 0.5, p, p), "item", id, fade)
			draw_string(f, Vector2(x + p + 3.0, y + 6.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.INK_BAD if short.has(id) else tint); x += p + w + 3.0 + gap
		if last: draw_string(f, Vector2(x, y + 6.5), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)
func _long(f: Font, ids: Array, p: float, gap: float) -> float:
	var all := -gap
	for id: String in ids: all += p + 3.0 + gap + f.get_string_size(str(int(cost[id])), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	return maxf(all, 0.0)
