extends CanvasLayer
## Instruments beside the view while the player steers: depth and speed, what the hull and the tanks have left, and a sonar scope
## that turns into a docking sight when a collar is close. Reads SubBody, changes nothing.
const W := 292.0
const HZ := 20.0
var _face: Face
var _t := 0.0
var force: SubBody                                  ## shown whatever the player does (screenshots)

func _init() -> void: layer = 6

func _ready() -> void:
	_face = Face.new(); add_child(_face); _face.mouse_filter = Control.MOUSE_FILTER_IGNORE; _face.visible = false
	_face.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_face.offset_left = -W - 18.0; _face.offset_right = -18.0; _face.offset_top = -318.0; _face.offset_bottom = 196.0

func _process(dt: float) -> void:
	var b := force
	if b == null and Game.player and is_instance_valid(Game.player):
		var c: Variant = Game.player.get("controlling")
		if c is Device and (c as Device).def_id == "helm" and (c as Device).structure: b = SubBody.of((c as Device).structure)
	var open := Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and bool(Game.ui.is_open())
	_face.visible = b != null and not open and not get_tree().paused; _face.b = b
	if not _face.visible: return
	_t += dt
	if _t >= 1.0 / HZ: _t = 0.0; _face.queue_redraw()

class Face extends Control:
	var b: SubBody
	var _y := 0.0

	func _text(s: String, x: float, y: float, kind := "body", px := 15, col := UITheme.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		draw_string(UITheme.font(kind), Vector2(x, y), s, align, w, px, col)
	func _right(s: String, y: float, kind := "mono", px := 15, col := UITheme.TEXT, x := W - 14.0) -> void: _text(s, x - 200.0, y, kind, px, col, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
	func _wide(s: String, kind: String, px: int) -> float: return UITheme.font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	## A big number with its unit after it, left or right aligned.
	func _big(v: String, unit: String, y: float, right: bool) -> void:
		var w := _wide(v, "mono_bold", 30); var u := _wide(unit, "mono", 14) + 4.0; var x := W - 14.0 - u - w if right else 14.0
		_text(v, x, y, "mono_bold", 30); _text(unit, x + w + 4.0, y, "mono", 14, UITheme.DIM)
	func _bar(label: String, value: String, f: float, col: Color) -> void:
		_text(label, 14, _y + 11, "label", 16, UITheme.DIM); _right(value, _y + 11, "mono", 14, col if col != UITheme.OK else UITheme.TEXT)
		draw_rect(Rect2(14, _y + 17, W - 28, 4), Color(UITheme.LINE, 0.55)); draw_rect(Rect2(14, _y + 17, (W - 28) * clampf(f, 0.0, 1.0), 4), col)
		_y += 29.0

	func _draw() -> void:
		if b == null or b.structure == null: return
		draw_style_box(UITheme.box(UITheme.PLATE, UITheme.PLATE_LINE, 1, 4, 0), Rect2(Vector2.ZERO, size))
		var live := b.has_power(); var word := "Dead helm" if not live else ("Drydock" if b.clamped else ("Docked" if b.is_docked() else ("Silent" if bool(b.setting("silent", false)) else "Under way")))
		_text(b.structure.name, 14, 27, "head", 22); _right(word, 26, "label", 17, UITheme.BAD if not live else UITheme.DIM)
		# depth and speed, the two that matter
		_text("Depth", 14, 52, "label", 16, UITheme.DIM); _big("%.1f" % b.depth(), "m", 84, false)
		if absf(b.climb) > 0.08: var up := b.climb > 0.0; var x := 26.0 + _wide("%.1f m" % b.depth(), "mono_bold", 30); draw_colored_polygon(PackedVector2Array([Vector2(x, 62), Vector2(x + 7, 74), Vector2(x - 7, 74)]) if up else PackedVector2Array([Vector2(x, 82), Vector2(x + 7, 70), Vector2(x - 7, 70)]), UITheme.ACCENT)
		_right("Speed", 52, "label", 16, UITheme.DIM); _big("%.1f" % absf(b.speed), "m/s", 84, true)
		var hold := "Holding %d m" % roundi(-b.hold_y) if bool(b.setting("depth_hold", true)) else "Ballast by hand"
		_text(hold if live and not b.clamped else "Seabed %d m below" % int(b.altitude), 14, 104, "body", 14, UITheme.DIM); _right("astern" if b.speed < -0.15 else "%.0f m under keel" % b.altitude, 104, "body", 14, UITheme.WARN if b.altitude < 4.0 and not b.clamped else UITheme.DIM)
		_compass(118.0)
		_y = 160.0
		var m := minf(b.margin, b.margin_up); var up_ := b.margin_up < b.margin
		_bar("Room to rise" if up_ and m < 30.0 else "Hull margin", "%d m" % int(minf(m, 999.0)) if m < INF else "-", m / 80.0, UITheme.BAD if m < 3.0 else (UITheme.WARN if m < 14.0 else UITheme.OK))
		var a := b.air(); _bar("Blowing air", "%.1f blows" % a.blows, a.blows / 6.0, UITheme.BAD if a.blows < 1.0 else (UITheme.WARN if a.blows < 2.0 else UITheme.OK))
		var e := b.energy(); _bar("Batteries", "%d%%  %s" % [int(e.charge * 100.0), Fmt.time(e.left) if e.left < 36000.0 else "charging" if e.flow < -5.0 else ""], e.charge, UITheme.BAD if e.charge < 0.08 else (UITheme.WARN if e.charge < 0.2 else UITheme.OK))
		_bar("Ballast water", "%d%%" % int(b.ballast_fill() * 100.0), b.ballast_fill(), Color(UITheme.NET_COLORS.water))
		if b.flood_kg > 60.0: _text("Water aboard", 14, _y + 9, "label", 16, UITheme.DIM); _right("%.1f t" % (b.flood_kg / 1000.0), _y + 9, "mono", 14, UITheme.WARN if b.flood_kg < 3000.0 else UITheme.BAD)
		else: var t := b.trim_angles(); _text("Trim", 14, _y + 9, "label", 16, UITheme.DIM); _right("nose %+.0f°  list %+.0f°" % [t.x, t.y], _y + 9, "mono", 14)
		var c := Vector2(W * 0.5, 382)
		if not b.dock_view.is_empty() and float(b.dock_view.distance) < 14.0: _sight(c)
		else: _scope(c)
		_keys()

	func _compass(y: float) -> void:
		var h := rad_to_deg(b.heading()); var mid := W * 0.5; var px := 1.55
		draw_line(Vector2(14, y + 30), Vector2(W - 14, y + 30), UITheme.PLATE_LINE)
		var d := ceilf((h - 80.0) / 15.0) * 15.0
		while d < h + 80.0:
			var x := mid + (d - h) * px; var k := posmod(int(d), 360); var big := k % 45 == 0; var fade := 1.0 - absf(d - h) / 90.0
			draw_line(Vector2(x, y + 30), Vector2(x, y + (22 if big else 26)), Color(UITheme.DIM, fade))
			if big: _text(["N", "NE", "E", "SE", "S", "SW", "W", "NW"][k / 45], x - 20, y + 17, "label", 16, Color(UITheme.TEXT, fade), HORIZONTAL_ALIGNMENT_CENTER, 40)
			d += 15.0
		draw_colored_polygon(PackedVector2Array([Vector2(mid, y + 31), Vector2(mid + 5, y + 38), Vector2(mid - 5, y + 38)]), UITheme.ACCENT)

	## Bow up. Rock at the boat's own depth is a wall, so what is drawn solid is what you would hit.
	func _scope(c: Vector2) -> void:
		var r := 84.0; var s: Dictionary = b.sonar; var far: float = s.range; var h := b.heading()
		draw_circle(c, r, Color(UITheme.BG, 0.7))
		for i in [1, 2]: draw_arc(c, r * i / 2.0, 0, TAU, 48, Color(UITheme.LINE, 0.7), 1.0, true)
		draw_line(c + Vector2(0, -r), c + Vector2(0, -r + 6), UITheme.ACCENT, 2.0)
		var rays: PackedFloat32Array = s.rays; var age := Sim.time - float(s.time); var here := b.structure.xform.origin
		if rays.is_empty(): _text("Ping to look around", c.x - r, c.y - 18, "label", 16, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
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
			if near != "": _text("%s, %d m" % [near, int(nd)], 14, c.y + r + 18, "body", 14, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 28)
			if age < 1.6: draw_arc(c, r * minf(1.0, age / 1.5), 0, TAU, 48, Color(UITheme.TEXT, 0.5 * (1.0 - age / 1.6)), 1.5, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(4, 5), c + Vector2(-4, 5)]), UITheme.TEXT)

	## Crosshair = the other collar, ring = ours. Bring them together.
	func _sight(c: Vector2) -> void:
		var r := 84.0; var v := b.dock_view; var k := r / 4.0; var at := Vector2(clampf(float(v.side) * k, -r, r), clampf(-float(v.up) * k, -r, r)).limit_length(r)
		var good := at.length() < 12.0 and float(v.angle) < 12.0; var col := UITheme.OK if good or v.get("pulling", false) else UITheme.WARN
		draw_circle(c, r, Color(UITheme.BG, 0.7)); draw_arc(c, r, 0, TAU, 48, Color(UITheme.LINE, 0.8), 1.0, true)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(UITheme.LINE, 0.8)); draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(UITheme.LINE, 0.8)); draw_arc(c, 15, 0, TAU, 28, UITheme.TEXT, 1.5, true)
		draw_arc(c + at, clampf(8.0 + float(v.distance) * 2.2, 8.0, 34.0), 0, TAU, 28, col, 2.5, true); draw_circle(c + at, 2.5, col)
		_text("%.1f m" % float(v.distance), 14, c.y - r + 6, "mono", 15); _right("%d°" % int(v.angle), c.y - r + 6)
		var word := "Magnets have it. Let go of the controls" if v.get("pulling", false) else ("Turn the collar towards it" if float(v.angle) > 60.0 else "%s collar" % v.other.structure.name)
		_text(word, 8, c.y + r + 18, "body", 14, col if v.get("pulling", false) else UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 16)

	func _keys() -> void:
		var out: Array[String] = ["%s ping" % InputActions.key_name("secondary")]
		if not b._drills.is_empty(): out.append("%s drill" % InputActions.key_name("primary"))
		out.append("%s settings" % InputActions.key_name("alt_interact")); out.append("%s stand up" % InputActions.key_name("interact"))
		if b.is_docked(): out = ["Hold a direction to cast off", "%s stand up" % InputActions.key_name("interact")]
		var p := b.cast_off_progress()
		if p > 0.05: draw_rect(Rect2(14, size.y - 28, (W - 28) * p, 3), UITheme.ACCENT)
		_text("  ".join(out), 8, size.y - 10, "label", 15, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 16)
