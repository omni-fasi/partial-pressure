extends VBoxContainer
## Bottom right: the water or the room around you, and what is about to go wrong with either.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Trend := preload("res://ui/widgets/trend.gd")
const WIDE := 372.0

var _name: Label
var _sub: Label
var _cells: Array[Control] = []
var _notes: VBoxContainer
var _tp := Trend.new()
var _to2 := Trend.new()
var _tco2 := Trend.new()
var _tw := Trend.new()
var _load := {}                          ## {ratio, name, spare} of the room's most loaded plate
var _load_in := 0.0
var _last_comp: Compartment
var summary := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; alignment = BoxContainer.ALIGNMENT_END; custom_minimum_size.x = WIDE
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UITheme.plate()); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(p); var v := UITheme.vbox(8); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(v)
	var h := UITheme.hbox(9); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h); _name = UITheme.label("", "head", 22); _name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(_name); _sub = UITheme.label("", "body", 16, UITheme.DIM); h.add_child(_sub)
	var g := GridContainer.new(); g.columns = 3; g.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); v.add_child(g)
	for i in 6: var c := Cell.new(); c.small = i >= 3; c.custom_minimum_size = Vector2(110, 48 if i < 3 else 42); g.add_child(c); _cells.append(c)
	_notes = UITheme.vbox(3); _notes.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(_notes)

func refresh(p: Node, dt: float, warned := {}) -> void:
	var m: Medium = p.medium; var c := m.comp; var notes: Array = []; var body: Physiology = p.physio; var suit: Suit = p.suit
	var depth := maxf(0.0, -m.pos.y); var tag: Variant = c.get_instance_id() if c else 0; var out := Ocean.pressure(m.pos.y)
	summary = {"pressure": m.pressure, "depth": depth}
	if c:
		var aboard: bool = m.structure and m.structure.kind == "sub"
		_name.text = ("%s, %s" % [m.structure.name, _low(c.name)]) if aboard and m.structure.compartments.size() > 1 else (m.structure.name if aboard else c.name)
		var wet := c.water_depth(); var air := not c.flooded(); _sub.text = "Trapped gas" if m.in_pocket() else "Flooded" if c.flooded() else ("In the water" if m.wet else ("" if wet < 0.02 else "Wet floor")); _sub.add_theme_color_override("font_color", UITheme.WARN if c.flooded() or wet > 0.3 else UITheme.DIM)
		var o2 := c.partial(Defs.Gas.O2); var co2 := c.partial(Defs.Gas.CO2)
		_cells[0].put("Pressure", Show.bar(m.pressure), "bar", 0, _tp.feed(m.pressure, dt, 1.2, tag)); _cells[1].put("Sea outside", Show.bar(out), "bar", 0, 0); var tc := Defs.k_to_c(c.temp); _cells[2].put("Air", "%d" % roundi(tc), "°C", 0 if tc > 9.0 and tc < 34.0 else 1, 0)
		_cells[3].put("O2", Show.pp(o2) if air else "-", "kPa", Show.level("o2", o2), _to2.feed(o2, dt, 0.12, tag)); _cells[4].put("CO2", Show.pp(co2) if air else "-", "kPa", Show.level("co2", co2), _tco2.feed(co2, dt, 0.012, tag))
		_cells[5].put("Water", ("%d" % int(wet * 100.0)) if wet < 1.0 else "%.1f" % wet, "cm" if wet < 1.0 else "m", 0 if wet < 0.03 else (1 if wet < 0.5 else 2), _tw.feed(wet * 100.0, dt, 0.4, tag))
		if m.in_pocket(): _cells[5].put("Depth", "%d" % roundi(depth), "m", 0, 0)      # its floor is the sea
		_room_notes(m, c, notes, dt)
	else:
		_name.text = "Open water" if m.wet else "On the surface"; _sub.text = ""; _load_in = 0.0; _last_comp = null
		var bed := -WorldGen.height(m.pos.x, m.pos.z) - depth; var cur := Ocean.current(m.pos, Sim.time).length() if m.wet else 0.0; var tc := Defs.k_to_c(m.temp)
		_cells[0].put("Depth", "%d" % roundi(depth), "m", 0, 0); _cells[1].put("Pressure", Show.bar(m.pressure), "bar", 0, 0); _cells[2].put("Water", "%d" % roundi(tc), "°C", 0, 0)
		_cells[3].put("Current", "%.1f" % cur, "m/s", 0, 0); _cells[4].put("Seabed", "%d" % maxi(0, roundi(bed)), "m down", 0, 0); _cells[5].put("Day %d" % Game.day(), clock(), "", 0, 0)
	_body_notes(p, m, body, suit, notes, warned); _write(notes)
static func clock() -> String: var t := Game.day_phase() * 24.0; return "%02d:%02d" % [int(t), int(fmod(t, 1.0) * 60.0)]
static func _low(t: String) -> String: return t.left(1).to_lower() + t.substr(1)

func _room_notes(m: Medium, c: Compartment, notes: Array, dt: float) -> void:
	_load_in -= dt
	if _load_in <= 0.0 or c != _last_comp: _load_in = 1.0; _last_comp = c; _load = worst_plate(m.structure, c)
	if not _load.is_empty():
		var r: float = _load.ratio
		if _load.torn: notes.append(["Hull is open to the sea", 2])
		elif _load.hp < 0.6: notes.append(["%s leaks, %d%% left" % [_load.name, int(_load.hp * 100.0)], 2])
		elif r > 1.0: notes.append(["%s over its rating, %d%%" % [_load.name, int(r * 100.0)], 2])
		elif r > 0.6: notes.append(["%s carries %d%% of its rating" % [_load.name, int(r * 100.0)], 1 if r > 0.85 else 0])
	if c.vent_out > 0.2: notes.append(["Air is escaping into the sea", 1])
	if m.structure and m.structure.kind == "sub" and not _load.is_empty() and float(_load.spare) < 400.0: notes.append(["Hull is good for %d m deeper" % int(_load.spare), 2 if _load.spare < 5.0 else (1 if _load.spare < 25.0 else 0)])

func _body_notes(_p: Node, m: Medium, b: Physiology, suit: Suit, notes: Array, warned: Dictionary) -> void:
	var c := b.ceiling_kpa()
	if c > Defs.ATM * 1.02 and not warned.has("ceiling"):
		var wait := b.wait_until_safe(); var over := b.supersaturation() > 1.0
		var t := "Stay below %d m" % ceili(b.ceiling_depth() + 0.4) if m.in_sea() or m.in_pocket() else "Stay above %s" % Fmt.bar(c * 1.02)
		notes.append([t + (", clear in %s" % Fmt.time(wait) if wait > 0.0 else ""), 2 if over else (1 if m.pressure < c * 1.25 else 0)])
	if m.in_sea() and suit.is_hard() and suit.helmet and m.wet:
		var left := Suit.HARD_DEPTH + m.pos.y; notes.append(["Hard suit good for %d m more" % int(left) if left > 0.0 else "Hard suit past its rating", 0 if left > 60.0 else (1 if left > 0.0 else 2)])
	if Game.creative: notes.append(["Creative", 0])

func _write(notes: Array) -> void:
	_notes.visible = not notes.is_empty()
	while _notes.get_child_count() < notes.size(): var l := UITheme.label("", "body", 16); l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.clip_text = true; _notes.add_child(l)
	for i in _notes.get_child_count():
		var l := _notes.get_child(i) as Label; l.visible = i < notes.size()
		if l.visible: l.text = notes[i][0]; l.add_theme_color_override("font_color", UITheme.level_color(notes[i][1], UITheme.TEXT.darkened(0.08)))

## The plate around a room that is closest to giving way. `spare` = metres of extra depth it stands.
static func worst_plate(s: Structure, c: Compartment) -> Dictionary:
	var out := {}; var worst := -1.0
	if s == null: return out
	for cell in c.cells:
		for d in Structure.DIRS:
			var p: Panel3 = s.panels.get(Structure.face_key(cell, d))
			if p == null or p.rating() > 1e8 and not p.ruptured: continue
			var side: Compartment = s.cell_comp.get(cell + d)
			if side == c: continue
			var bad := p.stress_ratio() + (10.0 if p.ruptured else 0.0) + (5.0 if p.hp < 0.6 else 0.0)
			if bad > worst: worst = bad; out = {"ratio": p.stress_ratio(), "name": p.def.get("name", "Plate"), "hp": p.hp, "torn": p.ruptured, "spare": INF}
			if side == null: out.spare = minf(out.get("spare", INF), (p.rating() - (Ocean.pressure((s.xform * Structure.cell_center(cell)).y) - c.pressure())) / Defs.RHO_G)
	return out

## A caption with a number under it.
class Cell extends Control:
	var small := false
	var _s := []
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func put(cap: String, num: String, unit: String, level: int, dir: int) -> void:
		var s := [cap, num, unit, level, dir]
		if s != _s: _s = s; queue_redraw()
	func _draw() -> void:
		if _s.is_empty(): return
		var c := UITheme.level_color(_s[3]); var f := UITheme.font("mono_bold"); var fs := 20 if small else 26; var y := 38.0 if small else 43.0
		draw_string(UITheme.font("body"), Vector2(0, 13), _s[0], HORIZONTAL_ALIGNMENT_LEFT, size.x, 15, UITheme.DIM); draw_string(f, Vector2(0, y), _s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		var w := f.get_string_size(_s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x; draw_string(UITheme.font("body"), Vector2(w + 5, y), _s[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM)
		if _s[4] != 0: var cw := UITheme.font("body").get_string_size(_s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x; Glyph.draw_on(self, "up" if _s[4] > 0 else "down", Rect2(cw + 7, 2, 11, 11), c)
