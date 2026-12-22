extends CanvasLayer
## What the ROV's console shows over the picture: depth and seabed on the left, tether, battery and basket on the right, the sonar strip
## and heading in the middle, and what the claw or the scanner is on. The picture itself gets the corners and lines of a small tube.
const HZ := 20.0
const TUBE := """
shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = (UV * 2.0 - 1.0); vec2 q = abs(p); float edge = pow(pow(q.x, 7.0) + pow(q.y, 7.0), 1.0 / 7.0);
	float a = 0.55 * smoothstep(0.80, 1.0, length(p) * 0.78) + smoothstep(0.965, 0.985, edge);
	float line = 0.5 + 0.5 * sin(UV.y / SCREEN_PIXEL_SIZE.y * 1.5708); a += 0.05 * line;
	float n = hash(floor(UV / SCREEN_PIXEL_SIZE / 2.0) + floor(TIME * 18.0)); a += 0.035 * n;
	COLOR = vec4(0.006, 0.012, 0.012, clamp(a, 0.0, 1.0));
}
"""
var rov: Node3D
var _tube: ColorRect
var _face: Face
var _t := 0.0

func _init() -> void: layer = 5
func _ready() -> void:
	_tube = ColorRect.new(); _tube.set_anchors_preset(Control.PRESET_FULL_RECT); _tube.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_tube)
	var m := ShaderMaterial.new(); var s := Shader.new(); s.code = TUBE; m.shader = s; _tube.material = m
	_face = Face.new(); _face.rov = rov; _face.set_anchors_preset(Control.PRESET_FULL_RECT); _face.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_face)
func _process(dt: float) -> void:
	var open := Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and bool(Game.ui.is_open())
	_face.visible = not open
	_t += dt
	if _t >= 1.0 / HZ and not open: _t = 0.0; _face.queue_redraw()

class Face extends Control:
	const Dock := preload("res://sim/devices/rov_dock.gd")
	const STRIP := Vector2(470, 74)
	const SIDE := 204.0
	var rov: Node3D

	func _text(s: String, x: float, y: float, kind := "body", px := 16, col := UITheme.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		draw_string_outline(UITheme.font(kind), Vector2(x, y), s, align, w, px, 5, Color(0, 0.02, 0.02, 0.7)); draw_string(UITheme.font(kind), Vector2(x, y), s, align, w, px, col)
	func _plate(r: Rect2) -> void: draw_style_box(UITheme.box(UITheme.PLATE, UITheme.PLATE_LINE, 1, 4, 0), r)
	func _wide(s: String, kind: String, px: int) -> float: return UITheme.font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	func _bar(label: String, value: String, f: float, col: Color, x: float, y: float, w: float) -> void:
		_text(label, x, y, "label", 17, UITheme.DIM); _text(value, x + w - 180.0, y, "mono", 16, col if col != UITheme.OK else UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 180.0)
		draw_rect(Rect2(x, y + 7, w, 5), Color(UITheme.LINE, 0.55)); draw_rect(Rect2(x, y + 7, w * clampf(f, 0.0, 1.0), 5), col)

	func _draw() -> void:
		if rov == null or not is_instance_valid(rov) or rov.dock == null: return
		var mid := size.x * 0.5; var low := size.y - 150.0
		_aim(Vector2(mid, size.y * 0.5)); _sonar(Vector2(mid - STRIP.x * 0.5, low - STRIP.y + 60.0))
		# left: where it is
		var d: Node = rov; var x := mid - STRIP.x * 0.5 - SIDE - 10.0; var y := low - 38.0
		_plate(Rect2(x, y, SIDE, 98)); _text("Depth", x + 14, y + 25, "label", 17, UITheme.DIM)
		var v := "%.1f" % maxf(0.0, -d.global_position.y); _text(v, x + 14, y + 60, "mono_bold", 32); _text("m", x + 20 + _wide(v, "mono_bold", 32), y + 60, "mono", 16, UITheme.DIM)
		var alt: float = d.altitude(); _text("Seabed %.0f m below" % alt if alt > 0.0 else "Under the rock", x + 14, y + 85, "body", 16, UITheme.DIM)
		# right: what is left
		x = mid + STRIP.x * 0.5 + 10.0; _plate(Rect2(x, y, SIDE, 98))
		var out: float = d.tether_out(); var f := out / Dock.TETHER; _bar("Tether", "%d of %d m" % [int(out), int(Dock.TETHER)], f, UITheme.BAD if f > 0.97 else (UITheme.WARN if f > 0.8 else UITheme.OK), x + 14, y + 25, SIDE - 28.0)
		var c: float = d.dock.charge(); _bar("Battery", "%d%%" % int(c * 100.0), c, UITheme.BAD if c < 0.1 else (UITheme.WARN if c < 0.25 else UITheme.OK), x + 14, y + 54, SIDE - 28.0)
		var used := 0
		for s: Dictionary in d.dock.basket.slots: used += int(not s.is_empty())
		_text("Basket", x + 14, y + 85, "label", 17, UITheme.DIM)
		for i in d.dock.basket.slots.size(): var r := Rect2(x + SIDE - 14.0 - (d.dock.basket.slots.size() - i) * 20.0, y + 73, 14, 14); draw_rect(r, UITheme.ACCENT if i < used else Color(UITheme.LINE, 0.6), i < used, -1.0 if i < used else 1.5)
		var keys := "%s claw    %s scan    %s %s    %s leave the console" % [InputActions.key_name("primary"), InputActions.key_name("secondary"), InputActions.key_name("alt_interact"), "stop the winch" if d.reeling else "reel in", InputActions.key_name("interact")]
		var wide := _wide(keys, "label", 17) + 28.0; _plate(Rect2((size.x - wide) * 0.5, size.y - 71.0, wide, 28.0)); _text(keys, 0, size.y - 52.0, "label", 17, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x)

	## Bearings across, range up: a bar is something in the way, taller is nearer. Above it the heading, with the dock marked.
	func _sonar(at: Vector2) -> void:
		var d: Node = rov; _plate(Rect2(at - Vector2(0, 24), STRIP + Vector2(0, 24))); var n: int = d.sonar.size(); var w := (STRIP.x - 20.0) / n; var near := INF
		for i in n:
			var r: float = d.sonar[i]; var h := clampf(1.0 - r / d.SONAR, 0.0, 1.0); near = minf(near, r) if absi(i - n / 2) <= 2 else near
			if h <= 0.0: continue
			var col := UITheme.BAD if r < 1.2 else (UITheme.WARN if r < 5.0 else Color(UITheme.OK, 0.75)); var t := (STRIP.y - 12.0) * h
			draw_rect(Rect2(at.x + 10 + i * w + 1, at.y + STRIP.y - 6 - t, w - 2, t), Color(col, 0.55)); draw_rect(Rect2(at.x + 10 + i * w + 1, at.y + STRIP.y - 6 - t, w - 2, 2), col)
		for k in 3: draw_line(at + Vector2(10, 6 + (STRIP.y - 12) * (k + 1) / 4.0), at + Vector2(STRIP.x - 10, 6 + (STRIP.y - 12) * (k + 1) / 4.0), Color(UITheme.LINE, 0.35))
		_text("Ahead %d m" % int(near) if near < d.SONAR else "Clear ahead", at.x + 12, at.y + 14, "body", 15, UITheme.TEXT if near > 3.0 else UITheme.WARN)
		var h: float = d.heading(); var mid := at.x + STRIP.x * 0.5; var px := 2.3; var g := ceilf((h - 98.0) / 15.0) * 15.0
		while g < h + 98.0:
			var x := mid + (g - h) * px; var k := posmod(int(g), 360); draw_line(Vector2(x, at.y - 4), Vector2(x, at.y - (10 if k % 45 else 6)), Color(UITheme.DIM, 0.7))
			if k % 45 == 0: _text(["N", "NE", "E", "SE", "S", "SW", "W", "NW"][k / 45], x - 20, at.y - 9, "label", 15, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 40)
			g += 15.0
		var b := wrapf(d.home_bearing() - h, -180.0, 180.0); var hx := mid + clampf(b, -98.0, 98.0) * px
		draw_colored_polygon(PackedVector2Array([Vector2(hx, at.y - 1), Vector2(hx + 7, at.y - 12), Vector2(hx - 7, at.y - 12)]), UITheme.ACCENT)
		draw_line(Vector2(mid, at.y - 24), Vector2(mid, at.y - 18), UITheme.TEXT, 2.0)

	func _aim(c: Vector2) -> void:
		var d: Node = rov; var t: Dictionary = d.target; var hot: bool = not t.is_empty() and (t.claw or t.scan); var col := UITheme.ACCENT if hot and t.claw else (UITheme.TEXT if hot else Color(UITheme.TEXT, 0.5)); var r := 26.0
		for s in 4: var a := Vector2(1 if s % 2 else -1, 1 if s > 1 else -1); draw_line(c + a * r, c + a * r - Vector2(a.x * 10, 0), col, 2.0); draw_line(c + a * r, c + a * r - Vector2(0, a.y * 10), col, 2.0)
		if d.progress > 0.0: draw_arc(c, r * 0.62, -PI * 0.5, -PI * 0.5 + TAU * d.progress, 40, UITheme.ACCENT, 3.0, true)
		var y := c.y + r + 28.0
		if d.strain > 0.0: _tag("Tether taut. Ease off or it parts", "", y, UITheme.BAD); return
		if d.reeling: _tag("The winch is bringing it home", "", y); return
		if d.said_for > 0.0: _tag(d.said, "", y); return
		if not hot or t.title == "": return
		_tag(t.title, "Hold %s to take it" % InputActions.key_name("primary") if t.claw else (t.why if t.why != "" else ("Hold %s to scan" % InputActions.key_name("secondary") if t.scan else "")), y)
	func _tag(a: String, b: String, y: float, col := UITheme.TEXT) -> void:
		var w := maxf(_wide(a, "body", 19), _wide(b, "body", 16)) + 28.0; _plate(Rect2((size.x - w) * 0.5, y - 22.0, w, 56.0 if b != "" else 33.0))
		_text(a, 0, y, "body", 19, col, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if b != "": _text(b, 0, y + 23.0, "body", 16, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x)
