extends VBoxContainer
## Bottom left: what you breathe, how long it lasts, and the body when it needs attention.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const GasRow := preload("res://ui/widgets/gas_row.gd")
const Trend := preload("res://ui/widgets/trend.gd")
const WIDE := 372.0

var _needs := {}
var _helmet: Control
var _source: Label
var _o2: Control
var _co2: Control
var _n2: Control
var _bottles: Array[Control] = []
var _to2 := Trend.new()
var _tco2 := Trend.new()
var _tn2 := Trend.new()
var _seen_health := 100.0
var _show_health := 0.0
var summary := {}                       ## the same numbers for the slim line under open windows

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 6); alignment = BoxContainer.ALIGNMENT_END; custom_minimum_size.x = WIDE
	var needs := PanelContainer.new(); needs.add_theme_stylebox_override("panel", UITheme.plate()); needs.mouse_filter = Control.MOUSE_FILTER_IGNORE; needs.name = "Needs"; add_child(needs); var nv := UITheme.vbox(5); nv.mouse_filter = Control.MOUSE_FILTER_IGNORE; needs.add_child(nv)
	for e: Array in [["health", "heart", "Health"], ["food", "food", "Food"], ["water", "water", "Water"], ["warmth", "warmth", "Warmth"], ["rest", "rest", "Rest"], ["bends", "gas", "Bends"], ["cns", "warn", "Oxygen dose"]]:
		var n := Need.new(); n.setup(e[1], e[2]); n.visible = false; nv.add_child(n); _needs[e[0]] = n
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UITheme.plate()); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(p); var v := UITheme.vbox(3); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(v)
	var h := UITheme.hbox(9); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h); _helmet = Glyph.make("helmet", 22, UITheme.DIM); h.add_child(_helmet); _source = UITheme.label("", "body", 17); h.add_child(_source)
	_o2 = GasRow.make("o2", "O2"); _co2 = GasRow.make("co2", "CO2"); _n2 = GasRow.make("n2", "N2")
	for r: Control in [_o2, _co2, _n2]: v.add_child(r)
	for i in 2: var b := Bottle.new(); v.add_child(b); _bottles.append(b)

func refresh(p: Node, dt: float) -> void:
	var suit: Suit = p.suit; var body: Physiology = p.physio; var m: Medium = p.medium; var b := suit.breath(m)
	var via: String = b.via; var none: bool = b.source == "none"; var tag := "%s%s%s" % [via, suit.active_tank if b.source == "tank" else "", m.comp.get_instance_id() if m.comp and b.source == "room" else 0]
	_helmet.glyph = "helmet" if suit.helmet else "helmet_off"
	var name_ := suit.bottle_name(suit.active_tank)
	var t: String = {"room": "Breathing %s" % ("the room" if m.comp else "open air"), "open": "Breathing %s from the bottle" % _low(name_), "semi": "Rebreather on %s" % _low(name_), "loop": "Rebreather, closed loop", "ampoule": "Breathing the ampoule"}.get(via, "Nothing to breathe")
	if via == "room" and suit.helmet: t = "Helmet valve open to the room"
	_source.text = t; _source.add_theme_color_override("font_color", UITheme.BAD if none else UITheme.TEXT); _helmet.tint = UITheme.BAD if none else (UITheme.TEXT if suit.helmet else UITheme.DIM)
	_o2.put(b.o2, _to2.feed(b.o2, dt, 0.12, tag), not none); _co2.put(b.co2, _tco2.feed(b.co2, dt, 0.012, tag), not none)
	_n2.visible = not none and (float(b.n2) > 190.0 or body.narcosis > 0.12); var ntr := _tn2.feed(b.n2, dt, 4.0, tag)
	if _n2.visible: _n2.put(b.n2, ntr)
	var bottle_used: bool = b.source == "tank" and via != "ampoule"; var first := suit.active_tank; var mins := suit.gas_minutes(m)
	_put_bottle(_bottles[0], suit, first, mins, bottle_used); _put_bottle(_bottles[1], suit, suit.other_tank(), suit.spare_minutes(m) if not suit.has_rebreather() else -1.0, false)
	_refresh_needs(body, dt)
	summary = {"o2": b.o2, "co2": b.co2, "o2_dir": _to2.dir, "co2_dir": _tco2.dir, "none": none, "minutes": mins if bottle_used else -1.0, "source": t, "health": body.health, "bottled": bottle_used}
static func _low(t: String) -> String: return "air" if t == "Air" else ("oxygen" if t == "Oxygen" else t)

func _put_bottle(row: Control, suit: Suit, slot: String, mins: float, used: bool) -> void:
	var g: Dictionary = suit.gear[slot]; row.visible = not g.is_empty() and suit.bottle_volume(slot) > 0.0
	if row.visible: row.put("A" if slot == "tank" else "B", suit.bottle_name(slot), suit.bottle_fraction(slot), suit.bottle_kpa(slot), mins, used)

func _refresh_needs(b: Physiology, dt: float) -> void:
	if absf(b.health - _seen_health) > 0.4: _show_health = 5.0; _seen_health = b.health
	_show_health -= dt
	var c := Defs.k_to_c(b.core_temp)
	_need("health", b.health < 70.0 or (_show_health > 0.0 and b.health < 99.5), b.health / 100.0, "%d" % int(b.health), 2 if b.health < 30.0 else (1 if b.health < 60.0 else 0))
	_need("food", b.food < 25.0, b.food / 100.0, "%d" % int(b.food), 2 if b.food < 5.0 else 1); _need("water", b.water < 25.0, b.water / 100.0, "%d" % int(b.water), 2 if b.water < 5.0 else 1)
	_need("warmth", c < 36.3 or c > 38.0, clampf((c - 32.0) / 5.0, 0.0, 1.0), "%.1f °C" % c, 2 if c < 34.0 or c > 39.5 else 1); _need("rest", b.fatigue > 0.75, 1.0 - b.fatigue, "%d" % int((1.0 - b.fatigue) * 100.0), 1)
	_need("bends", b.bends > 0.05, b.bends, "%d%%" % int(b.bends * 100.0), 2 if b.bends > 0.4 else 1); _need("cns", b.cns > 0.15, b.cns, "%d%%" % int(b.cns * 100.0), 2 if b.cns > 0.6 else 1)
	var any := false
	for k in _needs: any = any or _needs[k].visible
	get_node("Needs").visible = any
func _need(k: String, on: bool, part: float, t: String, level: int) -> void:
	_needs[k].visible = on
	if on: _needs[k].put(part, t, level)

class Need extends HBoxContainer:
	var _g: Control
	var _v: Label
	var _bar: Control
	var _part := 0.0
	var _c := UITheme.TEXT
	func setup(glyph: String, t: String) -> void:
		add_theme_constant_override("separation", 10); mouse_filter = Control.MOUSE_FILTER_IGNORE; _g = Glyph.make(glyph, 18, UITheme.TEXT); add_child(_g); var l := UITheme.label(t, "body", 16); l.custom_minimum_size.x = 104; add_child(l)
		_bar = Control.new(); _bar.custom_minimum_size = Vector2(120, 8); _bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_bar)
		_bar.draw.connect(func() -> void: _bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), Color("4a5a58", 0.45)); _bar.draw_rect(Rect2(0, 0, _bar.size.x * _part, _bar.size.y), _c))
		_v = UITheme.label("", "mono_bold", 17); _v.custom_minimum_size.x = 66; _v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; add_child(_v)
	func put(p: float, t: String, level: int) -> void:
		_v.text = t; var c := UITheme.level_color(level)
		if c != _c or absf(p - _part) > 0.004: _c = c; _part = clampf(p, 0.0, 1.0); _g.tint = c; _v.add_theme_color_override("font_color", c); _bar.queue_redraw()

## Letter, mix, level, minutes.
class Bottle extends Control:
	var _s := []
	func _init() -> void: custom_minimum_size = Vector2(344, 32); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func put(letter: String, mix: String, part: float, kpa: float, mins: float, used: bool) -> void:
		var s := [letter, mix, snappedf(part, 0.005), int(kpa / 100.0), Show.minutes(mins) if mins >= 0.0 else "", used, 0 if mins < 0.0 or mins >= 4.0 else (1 if mins >= 1.25 else 2)]
		if s != _s: _s = s; queue_redraw()
	func _draw() -> void:
		if _s.is_empty(): return
		var used: bool = _s[5]; var lv: int = _s[6]; var c := UITheme.level_color(lv, UITheme.TEXT if used else UITheme.DIM); var y := size.y * 0.5
		if not used and lv > 0: c = UITheme.level_color(lv).lerp(UITheme.DIM, 0.35)
		Glyph.draw_on(self, "bottle", Rect2(0, y - 10, 20, 20), c); draw_string(UITheme.font("head"), Vector2(23, y + 7), _s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, c)
		var num := UITheme.font("mono_bold") if used else UITheme.font("mono"); var x := 38.0
		if _s[4] != "":
			var clock: bool = (_s[4] as String).contains(":"); draw_string(num, Vector2(x, y + 9), _s[4], HORIZONTAL_ALIGNMENT_RIGHT, 72, 24 if used else 18, c); draw_string(UITheme.font("body"), Vector2(115, y + 8), "" if clock else "min", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM)
		var r := Rect2(176, y + 3, size.x - 176, 6); draw_rect(r, Color("4a5a58", 0.45)); draw_rect(Rect2(r.position, Vector2(r.size.x * float(_s[2]), r.size.y)), c if used or lv > 0 else UITheme.DIM.darkened(0.2))
		var kpa := "%d bar" % _s[3]; var kw := UITheme.font("mono").get_string_size(kpa, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(UITheme.font("body"), Vector2(176, y - 2), _s[1], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - kw - 10.0, 15, UITheme.DIM); draw_string(UITheme.font("mono"), Vector2(176, y - 2), kpa, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, 15, UITheme.DIM)
