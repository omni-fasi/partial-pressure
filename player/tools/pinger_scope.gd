class_name PingerScope
extends Control
## The pinger's picture on the HUD: a round green phosphor scope, the diver in the middle and the way they face at the top.
## Rock returns are dots the sweep paints in, openings get a bracket, metal echoes are amber blips with range and depth, caves are rings.
## In the view, each metal or cave echo gets a pair of small brackets with its range while the scope is up.

const RADIUS := 158.0
const INK := Color(0.42, 0.95, 0.55)
const AMBER := Color(1.0, 0.70, 0.25)
var tool: Node                                ## ToolPinger
var alpha := 0.0
var _font: Font
var _mono: Font

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = UITheme.font("label"); _mono = UITheme.font("mono")

func centre() -> Vector2: return Vector2(size.x - RADIUS - 46.0, size.y * 0.5 - 30.0)

func _draw() -> void:
	if tool == null or alpha <= 0.01: return
	var pl: Player = tool.player
	if pl == null: return
	var c := centre(); var a := alpha; var range_m: float = tool.RANGE; var k := RADIUS / range_m
	var me := pl.global_position; var f := -pl.global_basis.z; var yaw := atan2(f.x, -f.z)      # bearing the diver faces
	var fw := Vector2(sin(yaw), -cos(yaw)); var rt := Vector2(cos(yaw), sin(yaw))                # forward and right on the sea floor (x, z)
	# the tube
	draw_circle(c, RADIUS + 14.0, Color(0.06, 0.06, 0.05, 0.92 * a)); draw_arc(c, RADIUS + 13.0, 0, TAU, 72, Color(0.62, 0.50, 0.26, 0.9 * a), 3.0, true)
	draw_circle(c, RADIUS + 2.0, Color(0.012, 0.045, 0.030, 0.9 * a))
	for r in [20.0, 40.0, 60.0, 80.0]: draw_arc(c, r * k, 0, TAU, 64, Color(INK, 0.16 * a), 1.0, true)
	draw_line(c + Vector2(0, -RADIUS), c + Vector2(0, RADIUS), Color(INK, 0.08 * a), 1.0); draw_line(c + Vector2(-RADIUS, 0), c + Vector2(RADIUS, 0), Color(INK, 0.08 * a), 1.0)
	# sweep
	var sw: float = tool.sweep_bearing()
	if sw >= 0.0:
		var d := Vector2(sin(sw - yaw), -cos(sw - yaw)); draw_line(c, c + d * RADIUS, Color(INK, 0.55 * a), 2.0, true)
	# rock
	var rock: PackedVector3Array = tool.rock; var lvl: PackedFloat32Array = tool.level
	for i in rock.size():
		var p := rock[i] - me; var q := _screen(p, fw, rt) * k
		if q.length() > RADIUS: continue
		var dy := absf(p.y); var b := clampf(1.15 - dy / 14.0, 0.25, 1.0) * (1.0 if lvl[i] > 0.5 else 0.7)
		draw_rect(Rect2(c + q - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), Color(INK, b * a))
	# echoes
	for e: Dictionary in tool.echoes:
		var pos: Vector3 = e.pos; var p := pos - me; var q := _screen(p, fw, rt) * k; var out := q.length() > RADIUS
		if out: q = q.normalized() * RADIUS
		var kind: String = e.kind; var col := AMBER if kind == "metal" else INK.lerp(Color.WHITE, 0.3)
		match kind:
			"metal": draw_rect(Rect2(c + q - Vector2(4.5, 4.5), Vector2(9, 9)), Color(col, a)); draw_rect(Rect2(c + q - Vector2(7, 7), Vector2(14, 14)), Color(col, 0.5 * a), false, 1.5)
			"cave": draw_arc(c + q, maxf(6.0, float(e.get("radius", 6.0)) * k), 0, TAU, 24, Color(col, 0.9 * a), 1.8, true)
			_: _bracket(c + q, 9.0, Color(col, 0.9 * a), 1.6)
		var label := "%s  %d m" % [e.label, int(p.length())]
		if absf(p.y) >= 3.0: label += "  %d %s" % [absi(int(p.y)), "up" if p.y > 0.0 else "down"]
		draw_string(_mono, c + q + Vector2(10, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(col, 0.95 * a))
	draw_circle(c, 3.5, Color(INK, a)); draw_line(c, c + Vector2(0, -12), Color(INK, a), 2.0)
	draw_string(_font, c + Vector2(-RADIUS, -RADIUS - 22.0), "SONAR  80 M", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, 0.8 * a))
	draw_string(_mono, c + Vector2(RADIUS - 120.0, RADIUS + 34.0), ToolPinger.count(tool.echoes.size()), HORIZONTAL_ALIGNMENT_RIGHT, 120, 15, Color(INK, 0.7 * a))
	_in_view(pl, a)

## Brackets round each echo where it lies in the view, with its range.
func _in_view(pl: Player, a: float) -> void:
	var cam := pl.camera
	if cam == null: return
	for e: Dictionary in tool.echoes:
		var pos: Vector3 = e.pos
		if cam.is_position_behind(pos): continue
		var s := cam.unproject_position(pos)
		if not Rect2(Vector2.ZERO, size).grow(-20.0).has_point(s): continue
		var col := AMBER if e.kind == "metal" else INK
		_bracket(s, 14.0, Color(col, 0.75 * a), 2.0)
		draw_string(_mono, s + Vector2(18, 5), "%d m" % int(pos.distance_to(pl.global_position)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(col, 0.85 * a))

## Sea-floor offset to scope coordinates: forward is up, right is right.
static func _screen(p: Vector3, fw: Vector2, rt: Vector2) -> Vector2:
	var flat := Vector2(p.x, p.z)
	return Vector2(flat.dot(rt), -flat.dot(fw))

func _bracket(at: Vector2, r: float, c: Color, w: float) -> void:
	var l := r * 0.55
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p := at + Vector2(sx * r, sy * r); draw_line(p, p - Vector2(sx * l, 0), c, w); draw_line(p, p - Vector2(0, sy * l), c, w)
