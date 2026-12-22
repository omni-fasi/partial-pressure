extends Control
## Heading tape with marks for the base, boats and goals. North is -Z.
const Glyph := preload("res://ui/widgets/glyph.gd")
const WIDE := 100.0                    ## degrees shown
const NAMES := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
var heading := 0.0
var marks: Array = []                  ## [{bearing, glyph, color, text}]
var _drawn := -999.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; custom_minimum_size = Vector2(520, 60); clip_contents = true
static func bearing(from: Vector3, to: Vector3) -> float: return fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0)
func put(h: float) -> void:
	heading = fposmod(h, 360.0)
	if absf(angle_difference(deg_to_rad(heading), deg_to_rad(_drawn))) > 0.0018: _drawn = heading; queue_redraw()
func set_marks(m: Array) -> void: marks = m; queue_redraw()

func _x(b: float) -> float: return size.x * 0.5 + rad_to_deg(angle_difference(deg_to_rad(heading), deg_to_rad(b))) / WIDE * size.x
func _fade(x: float) -> float: return clampf((size.x * 0.5 - absf(x - size.x * 0.5)) / 60.0, 0.0, 1.0)
func _draw() -> void:
	var tape := 34.0; draw_style_box(UITheme.plate(), Rect2(0, 0, size.x, tape)); var f := UITheme.font("head"); var mono := UITheme.font("mono")
	var first := int(ceilf((heading - WIDE * 0.5) / 5.0)) * 5
	for i in int(WIDE / 5.0) + 1:
		var b := posmod(first + i * 5, 360); var x := _x(b); var a := _fade(x)
		if a <= 0.0 or absf(x - size.x * 0.5) < 33.0: continue
		if NAMES.has(b): draw_string(f, Vector2(x - 20.0, 25.0), NAMES[b], HORIZONTAL_ALIGNMENT_CENTER, 40.0, 22 if b % 90 == 0 else 18, Color(UITheme.TEXT if b % 90 == 0 else UITheme.DIM, a))
		elif b % 15 == 0: draw_line(Vector2(x, 12), Vector2(x, 24), Color(UITheme.DIM, a * 0.9), 1.5)
		else: draw_line(Vector2(x, 16), Vector2(x, 21), Color(UITheme.DIM, a * 0.55), 1.0)
	draw_rect(Rect2(size.x * 0.5 - 30.0, 1, 60, tape - 2), Color(UITheme.BG, 0.92)); draw_string(UITheme.font("mono_bold"), Vector2(size.x * 0.5 - 30.0, 24), "%03d" % (roundi(heading) % 360), HORIZONTAL_ALIGNMENT_CENTER, 60, 21, UITheme.TEXT)
	draw_rect(Rect2(size.x * 0.5 - 1.0, tape - 1.0, 2.0, 5.0), UITheme.ACCENT)
	for m: Dictionary in marks:
		var off := rad_to_deg(angle_difference(deg_to_rad(heading), deg_to_rad(m.bearing))); var out := absf(off) > WIDE * 0.46
		var x := size.x * 0.5 + clampf(off / WIDE, -0.46, 0.46) * size.x; var c := Color(m.color, 0.55 if out else 1.0); var r := Rect2(x - 7.0, tape + 6.0, 14.0, 14.0)
		Glyph.draw_on(self, m.glyph, r.grow(1.6), Color(0, 0, 0, 0.5)); Glyph.draw_on(self, m.glyph, r, c)
		if m.get("text", "") != "" and not out:
			var w := mono.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x; var tx := x + 12.0 if x + 14.0 + w < size.x else x - 12.0 - w
			draw_string_outline(mono, Vector2(tx, tape + 19.0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.6)); draw_string(mono, Vector2(tx, tape + 19.0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c)
