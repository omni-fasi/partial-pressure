extends VBoxContainer
## Bottom left, always there and nothing else is: the air gauge with the minutes it lasts, and the depth.
## Above it, only while it matters: health after it dropped, and the depth your blood holds you to.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Trend := preload("res://ui/widgets/trend.gd")
const Gauge := preload("res://ui/widgets/gauge.gd")
const Lamp := preload("res://ui/widgets/lamp.gd")
const NEAR_CEILING := 10.0              ## m: closer than this to it, the ceiling is worth a line

var _gauge: Control
var _helmet: Control
var _source: Label
var _air: Reading
var _depth: Reading
var _notes: PanelContainer
var _health: Label
var _hold: Label
var _to2 := Trend.new()
var _tco2 := Trend.new()
var _seen_health := 100.0
var _show_health := 0.0
var show_depth := true                  ## the helm has a depth gauge of its own
var summary := {}                       ## what is breathed, as numbers

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 8); alignment = BoxContainer.ALIGNMENT_END
	_notes = PanelContainer.new(); _notes.add_theme_stylebox_override("panel", UITheme.plate()); _notes.mouse_filter = Control.MOUSE_FILTER_IGNORE; _notes.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; _notes.visible = false; add_child(_notes)
	var nv := UITheme.vbox(3); nv.mouse_filter = Control.MOUSE_FILTER_IGNORE; _notes.add_child(nv); _health = UITheme.label("", "bold", 20); nv.add_child(_health); _hold = UITheme.label("", "bold", 20); nv.add_child(_hold)
	var p := PanelContainer.new(); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; add_child(p)
	var b := UITheme.Bevel.make(UITheme.Bevel.PLATE, UITheme.BG_2, 12, 8, 14); b.edge = Color("0a0b0a"); b.screws = 4.5; b.screw_in = Vector2(12, 12); b.content_margin_left = 16; b.content_margin_right = 26; p.add_theme_stylebox_override("panel", b)
	var h := UITheme.hbox(18); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(h)
	_gauge = Gauge.make("air", 0.0, 230.0, "bar", 146.0); h.add_child(_gauge)
	var v := UITheme.vbox(0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.alignment = BoxContainer.ALIGNMENT_CENTER; v.custom_minimum_size.x = 200; h.add_child(v)
	var top := UITheme.hbox(8); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(top); _helmet = Glyph.make("helmet", 22, UITheme.DIM); top.add_child(_helmet); _source = UITheme.label("", "body", 18, UITheme.DIM); top.add_child(_source)
	_air = Reading.new(); v.add_child(_air); _depth = Reading.new(); v.add_child(_depth)

func refresh(p: Node, dt: float, warned := {}) -> void:
	var suit: Suit = p.suit; var body: Physiology = p.physio; var m: Medium = p.medium; var b := suit.breath(m)
	var via: String = b.via; var none: bool = b.source == "none"; var tag := "%s%s%s" % [via, suit.active_tank if b.source == "tank" else "", m.comp.get_instance_id() if m.comp and b.source == "room" else 0]
	_to2.feed(b.o2, dt, 0.12, tag); _tco2.feed(b.co2, dt, 0.012, tag)
	var t: String = {"room": "Breathing the room" if m.comp else "Open air", "open": "On the bottle", "semi": "On the rebreather", "loop": "On the rebreather", "ampoule": "On the ampoule"}.get(via, "Nothing to breathe")
	if _source.text != t: _source.text = t
	_tint(_source, UITheme.BAD if none else UITheme.DIM); _helmet.glyph = "helmet" if suit.helmet else "helmet_off"; _helmet.tint = UITheme.BAD if none else (UITheme.TEXT if suit.helmet else UITheme.DIM)
	var used: bool = b.source == "tank" and via != "ampoule"; var slot := suit.active_tank; var has: bool = not (suit.gear[slot] as Dictionary).is_empty() and suit.bottle_volume(slot) > 0.0
	var mins := suit.gas_minutes(m) if has or suit.has_rebreather() else 0.0; var kpa := suit.bottle_kpa(slot) if has else 0.0; var full := float(Registry.item(suit.gear[slot].id).get("max_kpa", 23000.0)) / 100.0 if has else float(_gauge.hi)
	if used and float(warned.get("gas", -1.0)) > 0.0: mins = float(warned.gas) / 60.0      # the warning and the dial never disagree
	_gauge.scale_to(0.0, full, [[0.0, full * 0.12, 2], [full * 0.12, full * 0.25, 1]]); _gauge.put(kpa / 100.0)
	var lv := 0 if mins >= 4.0 else (1 if mins >= 1.25 else 2)
	if has: _air.put(Show.minutes(mins), "" if mins < 10.0 else "min", UITheme.level_color(lv) if used else UITheme.TEXT.darkened(0.18))
	else: _air.put("No bottle", "", UITheme.DIM)
	var depth := maxf(0.0, -m.pos.y); _depth.visible = show_depth; _depth.put("%d" % roundi(depth), "m deep", UITheme.TEXT)
	_refresh_notes(body, m, dt, depth, warned)
	summary = {"o2": b.o2, "co2": b.co2, "o2_dir": _to2.dir, "co2_dir": _tco2.dir, "none": none, "minutes": mins if used else -1.0, "source": t, "health": body.health, "bottled": used, "depth": depth}

func _refresh_notes(b: Physiology, m: Medium, dt: float, depth: float, warned: Dictionary) -> void:
	if b.health < _seen_health - 0.4: _show_health = 5.0
	_seen_health = b.health; _show_health -= dt; _health.visible = b.health < 35.0 or _show_health > 0.0 and b.health < 99.0
	if _health.visible: _health.text = "Health %d" % ceili(b.health); _tint(_health, UITheme.level_color(2 if b.health < 35.0 else (1 if b.health < 70.0 else 0)))
	var c := b.ceiling_kpa(); var say := ""
	if c > Defs.ATM * 1.02 and not warned.has("ceiling") and not warned.has("bends"):
		var sea := m.in_sea() or m.in_pocket(); var at := b.ceiling_depth()
		if sea and depth - at < NEAR_CEILING or not sea and m.pressure < c * 1.12:
			var wait := b.wait_until_safe(); say = ("Stay below %d m" % ceili(at + 0.4) if sea else "Stay above %s" % Fmt.bar(c * 1.02)) + (", clear in %s" % Fmt.time(wait) if wait > 0.0 else "")
			_tint(_hold, UITheme.WARN if m.pressure < c * 1.25 else UITheme.TEXT)
	if _hold.text != say: _hold.text = say
	_hold.visible = say != ""; _notes.visible = _hold.visible or _health.visible
static func _tint(l: Label, c: Color) -> void: if l.get_theme_color("font_color") != c: l.add_theme_color_override("font_color", c)

## A large number with its unit.
class Reading extends HBoxContainer:
	var num: Label
	var unit: Label
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; add_theme_constant_override("separation", 7); num = UITheme.label("", "bold", 34, UITheme.TEXT); num.add_theme_constant_override("line_spacing", 0); add_child(num); unit = UITheme.label("", "body", 19, UITheme.DIM); unit.size_flags_vertical = Control.SIZE_SHRINK_END; add_child(unit)
	func put(n: String, u: String, c: Color) -> void:
		if num.text != n: num.text = n; num.add_theme_font_size_override("font_size", 34 if n.length() < 7 else 24)
		if unit.text != u: unit.text = u
		if num.get_theme_color("font_color") != c: num.add_theme_color_override("font_color", c)
