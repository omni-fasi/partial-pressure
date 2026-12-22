extends CanvasLayer
## What the patient reads inside the recompression chamber: the pressure, the time left, and the way up drawn as stairs.
const HZ := 10.0
const Chamber := preload("res://sim/devices/recompression_chamber.gd")
var chamber: Device
var _face: Face
var _t := 0.0

func _init() -> void: layer = 6
func _ready() -> void:
	_face = Face.new(); _face.c = chamber; _face.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_face)
	_face.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); _face.offset_left = -290.0; _face.offset_right = 290.0; _face.offset_top = -286.0; _face.offset_bottom = -84.0
func _process(dt: float) -> void:
	_face.visible = not (Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and bool(Game.ui.is_open()))
	_t += dt
	if _t >= 1.0 / HZ and _face.visible: _t = 0.0; _face.queue_redraw()

class Face extends Control:
	var c: Device
	func _text(s: String, x: float, y: float, kind := "body", px := 16, col := UITheme.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void: draw_string(UITheme.font(kind), Vector2(x, y), s, align, w, px, col)
	func _draw() -> void:
		if c == null or c.cabin == null or c.body() == null: return
		var who: Physiology = c.body(); var done: bool = c.state.phase == "done"; var room_kpa: float = c.room().pressure() if c.room() else 0.0
		draw_style_box(UITheme.box(UITheme.PLATE, UITheme.PLATE_LINE, 1, 4, 0), Rect2(Vector2.ZERO, size))
		_text("Pressure", 18, 28, "label", 17, UITheme.DIM); _text(Fmt.bar(c.kpa()), 18, 64, "mono_bold", 32)
		_text("Clear in", 18, 96, "label", 17, UITheme.DIM); _text("Now" if done else Fmt.time(c.left), 18, 130, "mono_bold", 30, UITheme.OK if done else UITheme.TEXT)
		var word := "No symptoms" if who.bends < 0.02 else ("Aches easing" if who.supersaturation() < 1.0 else "Bubbles growing")
		_text("Bends", 18, 160, "label", 17, UITheme.DIM); _text(word, 18, 183, "body", 17, UITheme.OK if who.bends < 0.02 else UITheme.WARN)
		_stairs(Rect2(200, 40, 360, 112), room_kpa, done)
		_text(c.status, 200, 28, "body", 17, UITheme.TEXT if c.powered >= 0.3 else UITheme.BAD)
		var keys := "%s open the hatch" % InputActions.key_name("interact")
		if not done: keys = "Hold %s to doze    %s" % [InputActions.key_name("primary"), keys]
		if c.dozing: keys = "Dozing. Let go to wake"
		_text(keys, 200, 183, "label", 18, UITheme.TEXT if done or c.dozing else UITheme.DIM)
	## Pressure down, time to the right; stop widths are square-rooted so a long last stop does not hide the short ones.
	func _stairs(r: Rect2, room_kpa: float, done: bool) -> void:
		draw_rect(r, UITheme.BG); var top := maxf(float(c.state.peak), c.kpa()) + 10.0; var y := func(p: float) -> float: return r.position.y + 14.0 + (r.size.y - 30.0) * clampf((p - room_kpa) / maxf(top - room_kpa, 1.0), 0.0, 1.0)
		draw_line(Vector2(r.position.x, y.call(room_kpa)), Vector2(r.end.x, y.call(room_kpa)), Color(UITheme.LINE, 0.8)); _text("Room", r.position.x + 6, y.call(room_kpa) - 3.0, "body", 13, UITheme.DIM)
		if done or c.schedule.is_empty(): return
		var sum := 0.0
		for s: Array in c.schedule: sum += sqrt(maxf(float(s[1]), 1.0))
		var x := r.position.x + 48.0; var w := r.size.x - 60.0; var from: float = y.call(c.kpa()); draw_circle(Vector2(x, from), 5.0, UITheme.ACCENT); var pts := PackedVector2Array([Vector2(x, from)]); var last := -100.0
		for s: Array in c.schedule:
			var yy: float = y.call(float(s[0])); var wide := w * sqrt(maxf(float(s[1]), 1.0)) / sum
			pts.append(Vector2(x, yy)); pts.append(Vector2(x + wide, yy))
			if wide > 34.0 and x > last: _text(Fmt.time(float(s[1])), x + 2, yy + 15.0, "mono", 12, UITheme.DIM); last = x + 30.0
			x += wide
		draw_polyline(pts, UITheme.ACCENT, 2.5, true)
