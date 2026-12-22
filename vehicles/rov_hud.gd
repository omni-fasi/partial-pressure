extends CanvasLayer
## What the ROV's console shows over the picture, on one enamel desk: depth and seabed on the left, tether, battery and basket on the
## right, the sonar strip and heading in the middle; and in the view what the claw or the scanner is on. The picture itself gets the corners and lines of a small tube.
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

class Face extends "res://vehicles/helm_hud.gd".Plate:
	const Dock := preload("res://sim/devices/rov_dock.gd")
	const STRIP := Vector2(480, 74)
	const DESK := Vector2(1030, 196)                  ## one console: where it is, what is ahead, what is left
	var rov: Node3D

	func _draw() -> void:
		if rov == null or not is_instance_valid(rov) or rov.dock == null: return
		var d: Node = rov; var o := Vector2(maxf((size.x - DESK.x) * 0.5, minf(442.0, size.x - DESK.x - 14.0)), size.y - DESK.y - 16.0)
		_aim(Vector2(size.x * 0.5, size.y * 0.5)); _sheet(Rect2(o, DESK))
		# left: depth, in the tube
		_well(Rect2(o + Vector2(22, 20), Vector2(206, 132))); var v := "%.1f" % maxf(0.0, -d.global_position.y); _text("Depth", o.x + 36, o.y + 46, "label", 18, UITheme.TUBE_DIM)
		_text(v, o.x + 36, o.y + 86, "mono_bold", 34, UITheme.TUBE); _text("m", o.x + 41 + _wide(v, "mono_bold", 34), o.y + 86, "label", 20, UITheme.TUBE_DIM)
		var alt: float = d.altitude(); _text("%.0f m to the seabed" % alt if alt > 0.0 else "Under the rock", o.x + 36, o.y + 132, "label", 18, UITheme.WARN if alt > 0.0 and alt < 1.5 else UITheme.TUBE_DIM)
		_sonar(o + Vector2(240, 20))
		# right: tether, battery, basket
		var out: float = d.tether_out(); var f := out / Dock.TETHER; var c: float = d.dock.charge(); var x := o.x + 784.0
		_needle(x, o.y + 62, "Tether", "%d m" % int(Dock.TETHER - out), 1.0 - f, 0.12, 2 if f > 0.97 else (1 if f > 0.8 else 0)); _needle(x + 96, o.y + 62, "Battery", "%d%%" % int(c * 100.0), c, 0.1, 2 if c < 0.1 else (1 if c < 0.25 else 0))
		var n: int = d.dock.basket.slots.size(); _text("Basket", x + 148, o.y + 42, "label", 18, UITheme.INK_DIM)
		for i in n: _lamp(Vector2(x + 158 + (i % 3) * 25.0, o.y + 62 + (i / 3) * 25.0), UITheme.ACCENT if not (d.dock.basket.slots[i] as Dictionary).is_empty() else UITheme.BG_3)
		var keys := "%s claw    %s scan    %s %s    %s leave the console" % [InputActions.key_name("primary"), InputActions.key_name("secondary"), InputActions.key_name("alt_interact"), "stop the winch" if d.reeling else "reel in", InputActions.key_name("interact")]
		_text(keys, o.x + 28, o.y + DESK.y - 16.0, "label", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, 690.0)

	## Bearings across, range up: a bar is something in the way, taller is nearer. Above it the heading, with the dock marked.
	func _sonar(o: Vector2) -> void:
		var d: Node = rov; var n: int = d.sonar.size(); var w := (STRIP.x - 24.0) / n; var near := INF; var at := o + Vector2(0, 56); var foot := at.y + STRIP.y - 6.0
		_well(Rect2(o, Vector2(STRIP.x, 132)))
		for i in n:
			var r: float = d.sonar[i]; var h := clampf(1.0 - r / d.SONAR, 0.0, 1.0); near = minf(near, r) if absi(i - n / 2) <= 2 else near
			if h <= 0.0: continue
			var col := UITheme.BAD if r < 1.2 else (UITheme.WARN if r < 5.0 else UITheme.TUBE_DIM); var t := (STRIP.y - 12.0) * h
			draw_rect(Rect2(at.x + 12 + i * w + 1, foot - t, w - 2, t), Color(col, 0.5)); draw_rect(Rect2(at.x + 12 + i * w + 1, foot - t, w - 2, 2), col)
		for k in 3: draw_line(at + Vector2(12, 6 + (STRIP.y - 12) * (k + 1) / 4.0), at + Vector2(STRIP.x - 12, 6 + (STRIP.y - 12) * (k + 1) / 4.0), Color(UITheme.TUBE_DIM, 0.25))
		_text("Ahead %d m" % int(near) if near < d.SONAR else "Clear ahead", at.x + 14, at.y + 16, "label", 18, UITheme.TUBE if near > 3.0 else UITheme.WARN)
		var h: float = d.heading(); var mid := at.x + STRIP.x * 0.5; var px := 2.3; var g := ceilf((h - 96.0) / 15.0) * 15.0; var y := o.y + 36.0
		draw_line(Vector2(at.x + 12, y), Vector2(at.x + STRIP.x - 12, y), UITheme.TUBE_DIM)
		while g < h + 96.0:
			var x := mid + (g - h) * px; var k := posmod(int(g), 360); draw_line(Vector2(x, y), Vector2(x, y - (4 if k % 45 else 8)), UITheme.TUBE_DIM)
			if k % 45 == 0: _text(["N", "NE", "E", "SE", "S", "SW", "W", "NW"][k / 45], x - 20, y - 12, "label", 18, UITheme.TUBE, HORIZONTAL_ALIGNMENT_CENTER, 40)
			g += 15.0
		var b := wrapf(d.home_bearing() - h, -180.0, 180.0); var hx := mid + clampf(b, -96.0, 96.0) * px
		draw_colored_polygon(PackedVector2Array([Vector2(hx, y + 1), Vector2(hx + 8, y + 13), Vector2(hx - 8, y + 13)]), UITheme.ACCENT)
		draw_line(Vector2(mid, y - 10), Vector2(mid, y + 3), UITheme.TEXT, 2.0)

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
		var w := maxf(_wide(a, "body", 20), _wide(b, "body", 18)) + 32.0; draw_style_box(UITheme.box(UITheme.PLATE, UITheme.PLATE_LINE, 1, 4, 0), Rect2((size.x - w) * 0.5, y - 24.0, w, 62.0 if b != "" else 36.0))
		_text(a, 0, y, "body", 20, col, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		if b != "": _text(b, 0, y + 27.0, "body", 18, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x)
