extends CanvasLayer
## Instruments beside the view while the player steers: depth and speed, three needles for what the hull, the air and the batteries have
## left, and a sonar scope that turns into a docking sight when a collar is close. A second plate asks for the start, a third follows the
## sea trial. Reads SubBody, changes nothing.
const W := 316.0
const H := 604.0
const HZ := 20.0
const TRIAL_STAYS := 14.0                          ## s the finished trial can still be read
var _face: Face
var _ask: Ask
var _card: Card
var _t := 0.0
var force: SubBody                                  ## shown whatever the player does (screenshots)

func _init() -> void: layer = 6

func _ready() -> void:
	_face = Face.new(); _put(_face, Control.PRESET_CENTER_RIGHT, Rect2(-W - 18.0, -H * 0.5, W, H))
	_ask = Ask.new(); _put(_ask, Control.PRESET_CENTER_BOTTOM, Rect2(-210.0, -300.0, 420.0, 104.0))
	_card = Card.new(); _put(_card, Control.PRESET_CENTER_LEFT, Rect2(24.0, -150.0, 372.0, 262.0))
func _put(c: Control, preset: Control.LayoutPreset, r: Rect2) -> void:
	add_child(c); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.visible = false; c.set_anchors_and_offsets_preset(preset)
	c.offset_left = r.position.x; c.offset_top = r.position.y; c.offset_right = r.end.x; c.offset_bottom = r.end.y

func _process(dt: float) -> void:
	var b := force; var h: Device = b.helm if b else null
	if b == null and Game.player and is_instance_valid(Game.player):
		var c: Variant = Game.player.get("controlling")
		if c is Device and (c as Device).def_id == "helm" and (c as Device).structure: h = c; b = SubBody.of(h.structure)
	var show := b != null and h != null and not (Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and bool(Game.ui.is_open())) and not get_tree().paused
	var up: bool = show and bool(h.state.get("started", true)); var going := show and b.starter.running()
	_face.visible = up or going; _ask.visible = show and not up and not going
	_card.visible = up and (b.trials.running() or b.trials.over < TRIAL_STAYS)
	if not show: _face.b = null; return
	_face.b = b; _ask.h = h; _card.b = b
	_t += dt
	if _t < 1.0 / HZ: return
	_t = 0.0
	for c: Control in [_face, _ask, _card]: if c.visible: c.queue_redraw()

## An enamel plate with an orange strip and four screws, like every panel of the lander, and the pens to write on it.
class Plate extends Control:
	func _text(s: String, x: float, y: float, kind := "label", px := 18, col := UITheme.INK, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		draw_string(UITheme.font(kind), Vector2(x, y), s, align, w, px, col)
	func _wide(s: String, kind: String, px: int) -> float: return UITheme.font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	func _plate() -> void: _sheet(Rect2(Vector2.ZERO, size))
	func _sheet(r: Rect2) -> void:
		draw_style_box(UITheme.box(UITheme.FACE, UITheme.SEAM, 2, 6, 0), r); draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, 7)), UITheme.ACCENT)
		for x: float in [r.position.x + 12.0, r.end.x - 12.0]: for y: float in [r.position.y + 20.0, r.end.y - 12.0]:
			draw_circle(Vector2(x, y), 4.0, UITheme.INK_DIM, true, -1.0, true); draw_line(Vector2(x - 2.4, y - 1.6), Vector2(x + 2.4, y + 1.6), UITheme.SEAM, 1.2, true)
	func _well(r: Rect2) -> void: draw_style_box(UITheme.box(UITheme.TUBE_BG, UITheme.INK_DIM, 2, 5, 0), r)
	func _lamp(at: Vector2, col: Color) -> void:
		draw_circle(at, 9.0, UITheme.INK_DIM, true, -1.0, true); draw_circle(at, 6.5, col, true, -1.0, true); draw_circle(at - Vector2(2, 2), 1.8, Color(1, 1, 1, 0.55), true, -1.0, true)
	## Round gauge: the needle, a red end where it gets serious, and the one number under it.
	func _needle(x: float, y: float, name_: String, value: String, f: float, red: float, level: int) -> void:
		var c := Vector2(x, y); var r := 38.0; var a0 := PI * 0.75; var sweep := PI * 1.5
		draw_circle(c, r + 4.0, UITheme.BRASS, true, -1.0, true); draw_circle(c, r, UITheme.FACE_3, true, -1.0, true)
		draw_arc(c, r - 6.0, a0, a0 + sweep * red, 14, UITheme.BAD, 5.0, true)
		for i in 6: var d := Vector2.from_angle(a0 + sweep * i / 5.0); draw_line(c + d * (r - 10.0), c + d * (r - 3.0), UITheme.INK, 1.8, true)
		var n := Vector2.from_angle(a0 + sweep * clampf(f, 0.0, 1.0)); draw_line(c - n * 8.0, c + n * (r - 9.0), UITheme.INK_BAD if level > 1 else UITheme.INK, 3.0, true); draw_circle(c, 5.0, UITheme.INK, true, -1.0, true)
		_text(name_, x - 48, y + r + 24, "label", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, 96.0)
		_text(value, x - 48, y + r + 46, "head", 22, UITheme.INK_BAD if level > 1 else (UITheme.INK_WARN if level == 1 else UITheme.INK), HORIZONTAL_ALIGNMENT_CENTER, 96.0)

## The dark helm: one thing to do.
class Ask extends Plate:
	var h: Device
	func _draw() -> void:
		if h == null or h.structure == null: return
		_plate(); var why := String(h.call("why_dead"))
		_text(h.structure.name, 28, 42, "head", 26); var w := size.x
		if why != "": _lamp(Vector2(38, 72), UITheme.BAD); _text(why.trim_suffix(".") + ".", 56, 79, "body", 20, UITheme.INK, HORIZONTAL_ALIGNMENT_LEFT, w - 80.0); return
		var f := clampf(float(h.get("held")) / 1.5, 0.0, 1.0); _well(Rect2(24, 54, w - 48, 36))
		if f > 0.0: draw_rect(Rect2(28, 58, (w - 56) * f, 28), Color(UITheme.ACCENT, 0.9))
		_text("Hold %s to start her" % InputActions.key_name("primary"), 24, 79, "bold", 18, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w - 48.0)

## The sea trial: what is still to be driven, and what came out of it.
class Card extends Plate:
	var b: SubBody
	func _draw() -> void:
		if b == null or b.structure == null: return
		var v := b.trial(); _plate(); _text("Sea trial", 28, 44, "head", 28); var y := 84.0; var i := 0
		if not v.running:
			var s: Dictionary = b.helm.state.sheet if b.helm else {}
			_text("%.1f m/s, half a circle in %d s" % [float(s.get("speed", 0.0)), roundi(float(s.get("turn_s", 0.0)))], 28, 70, "label", 20, UITheme.INK_DIM); y = 100.0
		for l: Dictionary in v.lines:
			var now: bool = v.running and i == int(v.step); var col: Color = (UITheme.OK if l.ok else UITheme.WARN) if l.done else (UITheme.ACCENT if now else UITheme.BG_3)
			_lamp(Vector2(32, y - 6), col)
			if l.done:
				var f := UITheme.font("label"); var room := size.x - 74.0
				draw_multiline_string(f, Vector2(52, y), l.text, HORIZONTAL_ALIGNMENT_LEFT, room, 20, 2, UITheme.INK if l.ok else UITheme.INK_BAD)
				if f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > room: y += 22.0
			else:
				_text(l.label, 52, y, "head" if now else "label", 22 if now else 20, UITheme.INK)
				if float(l.share) > 0.01: draw_rect(Rect2(52, y + 7, size.x - 80, 5), UITheme.SEAM); draw_rect(Rect2(52, y + 7, (size.x - 80) * float(l.share), 5), UITheme.ACCENT)
			y += 38.0; i += 1
		if not is_equal_approx(size.y, y + 2.0): offset_bottom = offset_top + y + 2.0

class Face extends Plate:
	var b: SubBody
	func _right(s: String, y: float, kind := "label", px := 18, col := UITheme.INK, x := W - 28.0) -> void: _text(s, x - 200.0, y, kind, px, col, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
	## A big number with its unit after it, left or right aligned.
	func _big(v: String, unit: String, y: float, right: bool) -> void:
		var w := _wide(v, "mono_bold", 34); var u := _wide(unit, "label", 20) + 5.0; var x := W - 26.0 - u - w if right else 26.0
		_text(v, x, y, "mono_bold", 34, UITheme.TUBE); _text(unit, x + w + 5.0, y, "label", 20, UITheme.TUBE_DIM)
	func _glass(c: Vector2, r: float) -> void:
		draw_circle(c, r + 8.0, UITheme.INK_DIM, true, -1.0, true); draw_circle(c, r + 4.0, UITheme.BRASS, true, -1.0, true); draw_circle(c, r + 1.0, UITheme.TUBE_BG, true, -1.0, true)
	func _draw() -> void:
		if b == null or b.structure == null: return
		_plate()
		var live := b.has_power(); var going := b.starter.running(); var silent := bool(b.setting("silent", false))
		var word := "Starting" if going else ("Dead helm" if not live else ("Drydock" if b.clamped else ("Docked" if b.is_docked() else ("Silent" if silent else ""))))
		_text(b.structure.name, 28, 42, "head", 26); _right(word, 42, "label", 20, UITheme.INK_BAD if not live and not going else UITheme.INK_DIM)
		# depth and speed, the two that matter, and under them the heading
		_well(Rect2(14, 54, W - 28, 134)); _text("Depth", 26, 78, "label", 18, UITheme.TUBE_DIM); _right("Speed", 78, "label", 18, UITheme.TUBE_DIM)
		if not going or b.starter.share() > 0.3: _big("%.1f" % b.depth(), "m", 112, false); _big("%.1f" % absf(b.speed), "m/s", 112, true)
		var held := bool(b.setting("depth_hold", true)); var low := b.altitude < 4.0 and not b.clamped
		if low: _text("%.0f m to the seabed" % maxf(b.altitude, 0.0), 26, 138, "label", 18, UITheme.WARN)
		elif live and not b.clamped: _text(("Diving" if b.climb < 0.0 else "Rising") if absf(b.climb) > 0.25 else ("Holding depth" if held else "Ballast by hand"), 26, 138, "label", 18, UITheme.TUBE_DIM)
		if b.speed < -0.15: _right("Astern", 138, "label", 18, UITheme.TUBE_DIM)
		_compass(144.0)
		var m := minf(b.margin, b.margin_up); var a := b.air(); var e := b.energy()
		_needle(62, 240, "Hull", "%d m" % int(clampf(m, 0.0, 999.0)) if m < INF else "-", _swing(m / 80.0), 0.17, 2 if m < 3.0 else (1 if m < 14.0 else 0))
		_needle(W * 0.5, 240, "Ballast air", "%d blows" % int(a.blows), _swing(a.blows / 6.0), 0.2, 2 if a.blows < 1.0 else (1 if a.blows < 2.0 else 0))
		_needle(W - 62, 240, "Battery", "%d%%" % int(e.charge * 100.0), _swing(e.charge), 0.15, 2 if e.charge < 0.08 else (1 if e.charge < 0.2 else 0))
		var c := Vector2(W * 0.5, 434)
		if not b.dock_view.is_empty() and float(b.dock_view.distance) < 14.0: _sight(c)
		else: _scope(c)
		if b.flood_kg > 60.0: _lamp(Vector2(26, 342), UITheme.BAD); _text("%.1f t of water aboard" % (b.flood_kg / 1000.0), 42, 348, "label", 18, UITheme.INK_BAD)
		_keys()

	## During the start the needles go over to the stop and back.
	func _swing(f: float) -> float: return b.starter.needle(f) if b.starter.running() else f

	func _compass(y: float) -> void:
		var h := rad_to_deg(b.heading()); var mid := W * 0.5; var px := 1.65
		draw_line(Vector2(24, y + 30), Vector2(W - 24, y + 30), UITheme.TUBE_DIM)
		var d := ceilf((h - 80.0) / 15.0) * 15.0
		while d < h + 80.0:
			var x := mid + (d - h) * px; var k := posmod(int(d), 360); var big := k % 45 == 0; var fade := 1.0 - absf(d - h) / 90.0
			draw_line(Vector2(x, y + 30), Vector2(x, y + (22 if big else 26)), Color(UITheme.TUBE_DIM, fade))
			if big: _text(["N", "NE", "E", "SE", "S", "SW", "W", "NW"][k / 45], x - 20, y + 17, "label", 18, Color(UITheme.TUBE, fade), HORIZONTAL_ALIGNMENT_CENTER, 40)
			d += 15.0
		draw_colored_polygon(PackedVector2Array([Vector2(mid, y + 31), Vector2(mid + 5, y + 38), Vector2(mid - 5, y + 38)]), UITheme.ACCENT)

	## Bow up. Rock at the boat's own depth is a wall, so what is drawn solid is what you would hit.
	func _scope(c: Vector2) -> void:
		var r := 88.0; var s: Dictionary = b.sonar; var far: float = s.range; var h := b.heading()
		_glass(c, r)
		for i in [1, 2]: draw_arc(c, r * i / 2.0, 0, TAU, 48, Color(UITheme.LINE, 0.7), 1.0, true)
		draw_line(c + Vector2(0, -r), c + Vector2(0, -r + 6), UITheme.ACCENT, 2.0)
		var rays: PackedFloat32Array = s.rays; var age := Sim.time - float(s.time); var here := b.structure.xform.origin
		if rays.is_empty(): _text("Ping to look around", c.x - r, c.y - 22, "label", 18, UITheme.TUBE_DIM, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
		else:
			var glow := clampf(1.15 - age / 45.0, 0.25, 1.0); var o: Vector3 = s.origin; var off := Vector2(o.x - here.x, o.z - here.z); var prev := Vector2.INF
			for i in rays.size() + 1:
				var d := rays[i % rays.size()]; var a := TAU * i / rays.size()
				if d < 0.0 or d >= far: prev = Vector2.INF; continue
				var q := (off + Vector2(sin(a), -cos(a)) * d).rotated(-h) / far * r
				if q.length() > r - 1.0: prev = Vector2.INF; continue
				if prev != Vector2.INF: draw_line(c + prev, c + q, Color(UITheme.WARN, 0.9 * glow), 2.0, true)
				else: draw_circle(c + q, 1.2, Color(UITheme.WARN, 0.9 * glow))
				prev = q
			var near := ""; var nd := INF
			for k: Dictionary in s.contacts:
				var q := Vector2(k.pos.x - here.x, k.pos.z - here.z).rotated(-h) / far * r
				if q.length() > r - 3.0: continue
				var col: Color = {"creature": UITheme.BAD, "site": UITheme.ACCENT, "vent": UITheme.WARN}.get(k.kind, UITheme.OK)
				draw_circle(c + q, 3.4, Color(col, glow))
				var dist := here.distance_to(k.pos)
				if k.kind != "creature" and dist < nd: nd = dist; near = k.name
			if near != "": _text("%s, %d m" % [near, int(nd)], 14, c.y + r + 24, "label", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_CENTER, W - 28)
			if age < 1.6: draw_arc(c, r * minf(1.0, age / 1.5), 0, TAU, 48, Color(UITheme.TEXT, 0.5 * (1.0 - age / 1.6)), 1.5, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(4, 5), c + Vector2(-4, 5)]), UITheme.TEXT)

	## Crosshair = the other collar, ring = ours. Bring them together.
	func _sight(c: Vector2) -> void:
		var r := 88.0; var v := b.dock_view; var k := r / 4.0; var at := Vector2(clampf(float(v.side) * k, -r, r), clampf(-float(v.up) * k, -r, r)).limit_length(r)
		var good := at.length() < 12.0 and float(v.angle) < 12.0; var col := UITheme.OK if good or v.get("pulling", false) else UITheme.WARN
		_glass(c, r); draw_arc(c, r, 0, TAU, 48, Color(UITheme.LINE, 0.8), 1.0, true)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(UITheme.LINE, 0.8)); draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(UITheme.LINE, 0.8)); draw_arc(c, 15, 0, TAU, 28, UITheme.TEXT, 1.5, true)
		draw_arc(c + at, clampf(8.0 + float(v.distance) * 2.2, 8.0, 34.0), 0, TAU, 28, col, 2.5, true); draw_circle(c + at, 2.5, col)
		_text("%.1f m" % float(v.distance), 16, c.y - r + 14, "head", 22, UITheme.INK); _right("%d°" % int(v.angle), c.y - r + 14, "head", 22, UITheme.INK)
		var word := "Magnets have it. Let go of the controls" if v.get("pulling", false) else ("Turn the collar towards it" if float(v.angle) > 60.0 else "%s collar" % v.other.structure.name)
		_text(word, 8, c.y + r + 24, "label", 18, UITheme.INK_OK if v.get("pulling", false) else UITheme.INK, HORIZONTAL_ALIGNMENT_CENTER, W - 16)

	func _keys() -> void:
		var out: Array[String] = ["%s ping" % InputActions.key_name("secondary")]
		if not b._drills.is_empty(): out.append("%s drill" % InputActions.key_name("primary"))
		var low := "%s settings   %s stand up" % [InputActions.key_name("alt_interact"), InputActions.key_name("interact")]
		if b.is_docked(): out = ["Hold a direction to cast off"]
		var p := b.cast_off_progress()
		if p > 0.05: draw_rect(Rect2(24, size.y - 50, (W - 48) * p, 4), UITheme.ACCENT)
		_text("   ".join(out), 20, size.y - 33, "label", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 40); _text(low, 20, size.y - 12, "label", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 40)
