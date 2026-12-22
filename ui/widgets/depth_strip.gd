extends Control
## Depth from the surface down, coloured by what a breathing mix does to you there. Drag or use the arrow keys to choose a depth.
signal changed(depth: float)
const GREY := Color("4a5a58")
var limits := {}                          ## BottleFiller.limits()
var depth := 30.0
var here := -1.0                          ## depth of the station
var span := 100.0

func _init() -> void: custom_minimum_size = Vector2(300, 88); size_flags_horizontal = Control.SIZE_EXPAND_FILL; focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_HSIZE
func put(l: Dictionary, here_: float) -> void:
	limits = l; here = here_
	var far := maxf(maxf(depth, here) * 1.25, minf(minf(l.max_m, 900.0) * 1.35, 1000.0))
	for s: float in [60.0, 100.0, 200.0, 400.0, 600.0, 1000.0]:
		if far <= s or s == 1000.0: span = s; break
	queue_redraw()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed: _to(e.position.x); accept_event()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: _to(e.position.x); accept_event()
	elif e.is_action_pressed("ui_right", true): _choose(depth + span * 0.01); accept_event()
	elif e.is_action_pressed("ui_left", true): _choose(depth - span * 0.01); accept_event()
func _to(x: float) -> void: _choose(clampf(x / size.x, 0.0, 1.0) * span)
func _choose(d: float) -> void: depth = roundf(clampf(d, 0.0, span)); changed.emit(depth); queue_redraw()

func _draw() -> void:
	var y := 22.0; var h := 26.0; var bad: bool = limits.get("bad", "x") != ""
	if limits.is_empty() or bad: draw_rect(Rect2(0, y, size.x, h), UITheme.BAD.darkened(0.45) if not limits.is_empty() else UITheme.BG)
	else:
		var x := func(d: float) -> float: return clampf(d / span, 0.0, 1.0) * size.x
		var a: float = x.call(limits.min_m); var ox: float = x.call(limits.max_m); var n: float = minf(x.call(limits.clear_m), ox)
		draw_rect(Rect2(0, y, size.x, h), UITheme.BAD.darkened(0.35))
		if ox > a: draw_rect(Rect2(a, y, ox - a, h), UITheme.WARN.darkened(0.15))
		if n > a: draw_rect(Rect2(a, y, n - a, h), UITheme.OK.darkened(0.12))
		var f := UITheme.font("bold")
		for z: Array in [[0.0, a, "Too little O2"], [a, n, "Safe"], [maxf(n, a), ox, "Narcosis"], [maxf(ox, a), size.x, "O2 toxic"]]:
			if z[1] - z[0] > f.get_string_size(z[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 14.0: draw_string(f, Vector2(z[0] + 7.0, y + 19.0), z[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("07100f"))
	draw_rect(Rect2(0, y, size.x, h).grow(-0.5), Color("2b2820"), false, 2.0)
	var mono := UITheme.font("mono")
	for i in 5:
		var tx := size.x * i / 4.0; draw_line(Vector2(clampf(tx, 0.5, size.x - 0.5), y + h), Vector2(clampf(tx, 0.5, size.x - 0.5), y + h + 6.0), UITheme.INK_DIM, 1.0)
		var t := "%d m" % int(span * i / 4.0); var w := mono.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(mono, Vector2(clampf(tx - w * 0.5, 0.0, size.x - w), y + h + 26.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.INK_DIM)
	if here >= 0.0:
		var hx := here / span * size.x; draw_line(Vector2(hx, y - 2.0), Vector2(hx, y + h + 2.0), UITheme.INK, 2.0); draw_string(UITheme.font("body"), Vector2(clampf(hx - 16.0, 0.0, size.x - 34.0), 16.0), "here", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.INK_DIM)
	var mx := depth / span * size.x
	draw_rect(Rect2(mx - 5.0, y - 5.0, 10.0, h + 10.0), UITheme.BG); draw_rect(Rect2(mx - 3.0, y - 4.0, 6.0, h + 8.0), UITheme.ACCENT if has_focus() else UITheme.TEXT)
