extends VBoxContainer
## Bottom right: the room, on a green screen like the monitor on its wall. Comes up for a few seconds when you enter one
## and stays while something about it is wrong or its gas is not to be trusted. In open water there is nothing to show.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Trend := preload("res://ui/widgets/trend.gd")
const Tube := preload("res://ui/widgets/tube.gd")
const WIDE := 330.0
const STAY := 5.0

var _tube: PanelContainer
var _name: Label
var _sub: Label
var _cells: Array[Control] = []          ## pressure, sea outside, temperature, O2, CO2, water
var _notes: VBoxContainer
var _tp := Trend.new()
var _to2 := Trend.new()
var _tco2 := Trend.new()
var _tw := Trend.new()
var _load := {}                          ## {ratio, name, spare} of the room's most loaded plate
var _load_in := 0.0
var _last_comp: Compartment
var _seen: Compartment
var _left := 0.0                         ## s it stays up
var summary := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; alignment = BoxContainer.ALIGNMENT_END; custom_minimum_size.x = WIDE
	_tube = Tube.make(" ", 12.0); _tube.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tube.visible = false; add_child(_tube); _name = _tube._head
	for i in 6: _cells.append(Cell.new())
	for i in [3, 4, 0, 2, 5, 1]: _tube.body.add_child(_cells[i])                # what you breathe first
	_sub = UITheme.label("", "bold", 20); _sub.uppercase = true; _tube.body.add_child(_sub)
	_notes = UITheme.vbox(2); _notes.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tube.body.add_child(_notes)

func refresh(p: Node, dt: float, _warned := {}) -> void:
	var m: Medium = p.medium; var c := m.comp; var notes: Array = []; summary = {"pressure": m.pressure, "depth": maxf(0.0, -m.pos.y)}
	if c != _seen: _seen = c; _left = STAY
	_left -= dt
	if c == null: _load_in = 0.0; _last_comp = null; _tube.visible = false; return
	var aboard: bool = m.structure and m.structure.kind == "sub"; var tag: Variant = c.get_instance_id()
	_name.text = ("%s, %s" % [m.structure.name, _low(c.name)]) if aboard and m.structure.compartments.size() > 1 else (m.structure.name if aboard else c.name)
	var wet := c.water_depth(); var air := not c.flooded(); var o2 := c.partial(Defs.Gas.O2); var co2 := c.partial(Defs.Gas.CO2); var tc := Defs.k_to_c(c.temp)
	var bad := maxi(Show.level("o2", o2), Show.level("co2", co2)) if air else 2
	_cells[0].put("Pressure", Show.bar(m.pressure), "bar", 0, _tp.feed(m.pressure, dt, 1.2, tag)); _cells[1].put("Sea outside", Show.bar(Ocean.pressure(m.pos.y)), "bar", 0, 0); _cells[2].put("Temperature", "%d" % roundi(tc), "°C", 0 if tc > 9.0 and tc < 34.0 else 1, 0)
	_cells[3].put("O2", Show.pp(o2) if air else "-", "kPa", Show.level("o2", o2) if air else 2, _to2.feed(o2, dt, 0.12, tag)); _cells[4].put("CO2", Show.pp(co2) if air else "-", "kPa", Show.level("co2", co2) if air else 0, _tco2.feed(co2, dt, 0.012, tag))
	_cells[5].put("Water", ("%d" % int(wet * 100.0)) if wet < 1.0 else "%.1f" % wet, "cm" if wet < 1.0 else "m", 0 if wet < 0.03 else (1 if wet < 0.5 else 2), _tw.feed(wet * 100.0, dt, 0.4, tag))
	_cells[1].visible = false; _cells[5].visible = wet >= 0.03 and not m.in_pocket()
	var word: String = "Trapped gas" if m.in_pocket() else ("Flooded" if not air else (["Good air", "Air is off", "Bad air"][bad])); if _sub.text != word: _sub.text = word
	_tint(_sub, UITheme.level_color(bad, UITheme.TUBE))
	_room_notes(m, c, notes, dt); var worst := 0
	for x: Array in notes: worst = maxi(worst, x[1])
	_tube.visible = _left > 0.0 or bad > 0 or worst > 0 or m.in_pocket() or wet >= 0.03 or _cells[2]._s[3] > 0
	_write(notes.filter(func(x: Array) -> bool: return x[1] > 0))
static func _tint(l: Label, c: Color) -> void: if l.get_theme_color("font_color") != c: l.add_theme_color_override("font_color", c)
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

func _write(notes: Array) -> void:
	_notes.visible = not notes.is_empty()
	while _notes.get_child_count() < notes.size(): var l := UITheme.text(""); l.custom_minimum_size.x = 260; _notes.add_child(l)
	for i in _notes.get_child_count():
		var l := _notes.get_child(i) as Label; l.visible = i < notes.size()
		if l.visible: l.text = notes[i][0]; _tint(l, UITheme.level_color(notes[i][1], UITheme.TUBE))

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

## A caption, a number, and an arrow while it moves.
class Cell extends HBoxContainer:
	var _s := []
	var _row: Control
	var _g: Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 4); _row = Tube.Row.new(); _row.size_flags_horizontal = Control.SIZE_EXPAND_FILL; add_child(_row); _g = Glyph.make("up", 13); add_child(_g)
	func put(cap: String, num: String, unit: String, level: int, dir: int) -> void:
		var s := [cap, num, unit, level, dir]
		if s == _s: return
		_s = s; _row.put(cap, num, unit, level); _g.modulate.a = 1.0 if dir != 0 else 0.0
		if dir != 0: _g.glyph = "up" if dir > 0 else "down"; _g.tint = UITheme.level_color(level, UITheme.TUBE)
