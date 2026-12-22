extends Control
## The last two minutes of one number. Small (a line in a row) or large (with scale and time). Hover to read a moment.
const Show := preload("res://ui/widgets/show.gd")
const SPAN := 120.0
var points := PackedVector2Array()
var row := {}                          ## the readout, for units and fixed limits
var large := false
var tint := UITheme.TUBE

func _init() -> void:
	custom_minimum_size = Vector2(150, 30); mouse_filter = Control.MOUSE_FILTER_PASS; clip_contents = true
	mouse_exited.connect(queue_redraw)
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion: queue_redraw()
func put(p: PackedVector2Array, r: Dictionary, color: Color) -> void: points = p; row = r; tint = color; queue_redraw()

func _limits(now: float) -> Vector2:
	var lo := INF; var hi := -INF
	for p in points:
		if now - p.x > SPAN: continue
		lo = minf(lo, p.y); hi = maxf(hi, p.y)
	if lo == INF: return Vector2(0, 1)
	if row.get("kind", "") == "bar" and row.has("max"): return Vector2(minf(lo, float(row.get("min", 0.0))), maxf(hi, float(row.max)))     # a gauge: its own scale, no 112 %
	var pad := maxf((hi - lo) * 0.12, maxf(absf(hi) * 0.015, 0.01))
	return Vector2(maxf(lo - pad, 0.0) if lo >= 0.0 else lo - pad, hi + pad)
func _text(v: float) -> String:
	var r := row.duplicate(); r["value"] = v; var a := Show.parts(r)
	return (a[0] + " " + a[1]).strip_edges()

func _draw() -> void:
	var f := UITheme.font("mono"); var r := Rect2(Vector2.ZERO, size); var now := Sim.time
	if large: r = Rect2(0, 6, size.x - 104, size.y - 34)
	if r.size.x < 8.0 or r.size.y < 8.0: return
	draw_rect(r, UITheme.TUBE_BG if large else Color.TRANSPARENT)
	var lim := _limits(now)
	if large:
		for i in 5: var x := r.position.x + r.size.x * i / 4.0; draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(UITheme.TUBE_DIM, 0.28), 1.0)
		for i in 3:
			var y := r.position.y + r.size.y * i / 2.0; draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(UITheme.TUBE_DIM, 0.28), 1.0)
			draw_string(f, Vector2(r.end.x + 8, clampf(y + 5, r.position.y + 13, r.end.y + 1)), _text(lerpf(lim.y, lim.x, i / 2.0)), HORIZONTAL_ALIGNMENT_LEFT, 96, 18, UITheme.TUBE_DIM)
		draw_string(f, Vector2(r.position.x, r.end.y + 22), "2 min ago", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TUBE_DIM)
		draw_string(f, Vector2(r.position.x, r.end.y + 22), "now", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, 18, UITheme.TUBE_DIM)
	var line := PackedVector2Array(); var step := 1.0 / maxf(lim.y - lim.x, 1e-9)
	for p in points:
		var x := 1.0 - (now - p.x) / SPAN
		if x < 0.0: continue
		line.append(r.position + Vector2(x * (r.size.x - 3.0), (1.0 - (p.y - lim.x) * step) * (r.size.y - 4.0) + 2.0))
	if line.size() < 2:
		if large: draw_string(UITheme.font("body"), r.position + Vector2(0, r.size.y * 0.5 + 6), "Collecting", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, UITheme.TUBE_DIM)
		return
	var v2 := PackedVector2Array(); var ix := PackedInt32Array()              # filled as strips: a polygon that touches its own base line cannot be triangulated
	for i in line.size():
		v2.append(line[i]); v2.append(Vector2(line[i].x, r.end.y))
		if i > 0: ix.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), ix, v2, PackedColorArray([Color(tint, 0.14)]))
	draw_polyline(line, tint, 2.0 if large else 1.6, true)
	draw_circle(line[-1], 3.4 if large else 2.6, tint)
	var m := get_local_mouse_position()
	if large and r.has_point(m):
		var best := line[0]
		for q in line:
			if absf(q.x - m.x) < absf(best.x - m.x): best = q
		draw_line(Vector2(best.x, r.position.y), Vector2(best.x, r.end.y), Color(UITheme.TUBE, 0.5), 1.0); draw_circle(best, 4.0, UITheme.TUBE)
		var v := lerpf(lim.y, lim.x, (best.y - r.position.y - 2.0) / (r.size.y - 4.0)); var ago := (1.0 - (best.x - r.position.x) / (r.size.x - 3.0)) * SPAN
		var t := "%s, %d s ago" % [_text(v), int(ago)]; var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 16.0
		var at := Vector2(clampf(best.x - w * 0.5, r.position.x, r.end.x - w), r.position.y + 4.0)
		draw_rect(Rect2(at, Vector2(w, 28)), UITheme.BG_3); draw_string(f, at + Vector2(8, 20), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TUBE)
