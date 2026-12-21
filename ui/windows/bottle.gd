extends "res://ui/widgets/machine_window.gd"
## Bottle station: which cylinder is on the hose, what is in the pipe, what the mix will be, and how deep it can be breathed.
const Items := preload("res://ui/widgets/items.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const MixBar := preload("res://ui/widgets/mix_bar.gd")
const DepthStrip := preload("res://ui/widgets/depth_strip.gd")
const GasRow := preload("res://ui/widgets/gas_row.gd")

var _racks: HBoxContainer
var _rack_sig := ""
var _slots: Array = []                    ## [{slot, where}]
var _cards: Array[Control] = []
var _pipe: Control
var _now: Control
var _after: Control
var _after_head: Label
var _pipe_text: Label
var _now_text: Label
var _verdict: Label
var _verdict_more: Label
var _strip: Control
var _at: Label
var _o2: Control
var _n2: Control
var _limit: Control
var _mode: Control
var _gauge: ProgressBar
var _gauge_text: Label
var _lasts: Label

func _init() -> void: super(); min_size = Vector2(1120, 0)

func _build() -> void:
	content.add_child(status_block())
	content.add_child(UITheme.heading("Cylinder on the hose")); _racks = UITheme.hbox(10); _racks.custom_minimum_size.y = 104; content.add_child(_racks)
	var cols := UITheme.hbox(28); content.add_child(cols)
	var a := UITheme.vbox(12); a.custom_minimum_size.x = 330; cols.add_child(a)
	a.add_child(UITheme.heading("Filling")); var gh := UITheme.hbox(10); a.add_child(gh)
	_gauge_text = UITheme.label("", "mono_bold", 30); gh.add_child(_gauge_text); _lasts = UITheme.text("", 15, UITheme.DIM); _lasts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; gh.add_child(_lasts)
	_gauge = ProgressBar.new(); _gauge.show_percentage = false; _gauge.custom_minimum_size.y = 16; _gauge.max_value = 1.0; a.add_child(_gauge)
	for c: Dictionary in device.controls():
		if c.key == "mode": _mode = ControlRow.make(device, c); a.add_child(_mode)
		elif c.key == "target_kpa": _limit = ControlRow.make(device, c); a.add_child(_limit)
	cols.add_child(VSeparator.new())
	var b := UITheme.vbox(7); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(b)
	_pipe_text = _bar_head(b, "In the pipe"); _pipe = MixBar.new(); _pipe.empty_text = "Nothing in the pipe"; b.add_child(_pipe)
	_now_text = _bar_head(b, "In the cylinder now"); _now = MixBar.new(); b.add_child(_now)
	_after_head = _bar_head(b, "When it is full"); _after = MixBar.new(); _after.empty_text = "Nothing to fill it with"; b.add_child(_after)
	content.add_child(UITheme.rule())
	var low := UITheme.hbox(28); content.add_child(low)
	var v := UITheme.vbox(4); v.custom_minimum_size.x = 330; low.add_child(v); _verdict = UITheme.label("", "head", 38); v.add_child(_verdict); _verdict_more = UITheme.text("", 16, UITheme.DIM); _verdict_more.custom_minimum_size.y = 62; v.add_child(_verdict_more)
	var w := UITheme.vbox(4); w.size_flags_horizontal = Control.SIZE_EXPAND_FILL; low.add_child(w)
	_strip = DepthStrip.new(); w.add_child(_strip); _strip.depth = clampf(roundf((device.outside_pressure() - Defs.ATM) / Defs.RHO_G), 0.0, 999.0); _strip.changed.connect(func(_d: float) -> void: _refresh())
	var g := UITheme.hbox(22); w.add_child(g); _at = UITheme.label("", "head", 21); _at.custom_minimum_size.x = 92; g.add_child(_at)
	_o2 = GasRow.make("o2", "O2"); _n2 = GasRow.make("n2", "N2")
	for r: Control in [_o2, _n2]: r.custom_minimum_size.x = 290; r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(r)

func _bar_head(to: Container, t: String) -> Label:
	var h := UITheme.hbox(8); to.add_child(h); h.add_child(UITheme.label(t, "body", 16, UITheme.DIM)); h.add_child(UITheme.gap()); var l := UITheme.label("", "mono", 16); h.add_child(l)
	return l

func _find() -> Array:
	var out := []; var p := Game.player
	if p == null: return out
	for k: String in ["tank", "tank2"]:
		var s: Dictionary = p.suit.gear.get(k, {})
		if Items.is_bottle(s): out.append({"slot": s, "where": Suit.SLOT_NAMES[k] + ", on your back"})
	for s: Dictionary in p.inventory.slots:
		if Items.is_bottle(s): out.append({"slot": s, "where": "In your pockets"})
	return out

func _refresh() -> void:
	if _racks == null: return
	_refresh_status()
	var found := _find(); var sig := ""
	for f: Dictionary in found: sig += f.slot.id + f.where + ","
	if sig != _rack_sig or _racks.get_child_count() == 0: _rack_sig = sig; _slots = found; _build_racks()
	for i in mini(_slots.size(), _cards.size()):
		_slots[i] = found[i]; _cards[i].put(found[i].slot, is_same(device.bottle, found[i].slot))
	var on: bool = not device.bottle.is_empty(); var pn := device.net_named("gas"); var linked := pn != null and not pn.lines.is_empty()
	var pm: GasMix = pn.mix if linked else null; _pipe.put(pm); _pipe_text.text = Fmt.bar(pn.pressure()) if linked else "No pipe"
	var bm: GasMix = Items.bottle_mix(device.bottle) if on else null; _now.empty_text = "Empty" if on else "No cylinder connected"; _now.put(bm); var p := Items.bottle_kpa(device.bottle) if on else 0.0
	_now_text.text = Fmt.bar(p) if on else ""; _gauge_text.text = Show.bar(p) + " bar" if on else "-"; var top: float = device.goal() if on else 1.0; _gauge.value = clampf(p / top, 0.0, 1.0)
	var fin := after(bm, pm, top) if on else null; _after.put(fin); _after_head.text = Fmt.bar(top) if on and fin and fin.total() > 0.01 else ""
	if _limit: _limit.refresh()
	if _mode: _mode.refresh()
	_judge(fin if fin and fin.total() > 0.01 else (pm if pm and pm.total() > 0.01 else null), on)

## What the cylinder holds once topped up from the pipe to `top` kPa.
func after(b: GasMix, pipe: GasMix, top: float) -> GasMix:
	var out := b.copy(); var v := float(Registry.item(device.bottle.id).get("litres", 12.0)) / 1000.0
	if device.settings.get("mode", "Fill") != "Fill" or pipe == null or pipe.total() < 0.01: return out
	var more := top * v / (Defs.R * maxf(b.temp, 200.0)) - b.total()
	if more > 0.0: out.merge(pipe.scaled(more / pipe.total()))
	return out

func _judge(m: GasMix, on: bool) -> void:
	var d: float = _strip.depth; var p := Defs.ATM + d * Defs.RHO_G; var here := (device.outside_pressure() - Defs.ATM) / Defs.RHO_G
	_at.text = "At %d m" % int(d)
	if m == null:
		_verdict.text = "Nothing to judge"; _verdict.add_theme_color_override("font_color", UITheme.DIM); _verdict_more.text = "Connect a cylinder, and a pipe with gas in it."
		_o2.put(0.0, 0, false); _n2.put(0.0, 0, false); _strip.limits = {}; _strip.here = here; _strip.queue_redraw(); _lasts.text = ""; return
	var l: Dictionary = device.limits(m); _strip.put(l, here)
	var o2 := m.fraction(Defs.Gas.O2) * p; var n2 := m.fraction(Defs.Gas.N2) * p; _o2.put(o2, 0); _n2.put(n2, 0)
	var safe := minf(l.max_m, l.clear_m); var t := "Safe to %d m" % int(minf(safe, 999.0)); var lv := 0; var why := ""
	if l.bad != "": t = "Do not breathe"; lv = 2; why = l.bad + "."
	elif safe <= l.min_m: t = "No safe depth"; lv = 2; why = "Where there is enough oxygen, something else is already too much."
	else:
		if l.min_m > 0.5: t = "Safe %d to %d m" % [ceili(l.min_m), int(minf(safe, 999.0))]
		if d < l.min_m: lv = 2; why = "At %d m it holds too little oxygen. You would black out." % int(d)
		elif d > l.max_m: lv = 2; why = "At %d m the oxygen is toxic. Convulsions within minutes." % int(d)
		elif d > l.clear_m: lv = 1; why = "At %d m the nitrogen makes you drunk. Add helium." % int(d)
		elif o2 > 50.0: why = "Good for a dive to %d m. Living on it for days hurts the lungs." % int(d)
		else: why = "Good at %d m, for as long as you like." % int(d)
	_verdict.text = t; _verdict.add_theme_color_override("font_color", UITheme.level_color(lv, UITheme.OK)); _verdict_more.text = why if on else "That is the gas in the pipe. " + why
	if on:
		var v := float(Registry.item(device.bottle.id).get("litres", 12.0)) / 1000.0; var kpa := Items.bottle_kpa(device.bottle); var use := p * Physiology.lpm_for(0.3) / 60000.0
		_lasts.text = "Now enough for about %d\u00a0min at %d\u00a0m" % [int(maxf(0.0, kpa - p) * v / maxf(use, 1e-9) / 60.0), int(d)]
	else: _lasts.text = ""

func _build_racks() -> void:
	UITheme.clear(_racks); _cards.clear()
	if _slots.is_empty(): _racks.add_child(UITheme.text("You carry no cylinder. The fabricator makes them.", 17, UITheme.DIM)); return
	for i in mini(_slots.size(), 4):
		var c := BottleCard.new(); c.setup(_slots[i]); _racks.add_child(c); _cards.append(c); c.chosen.connect(func() -> void: _connect(i))
func _connect(i: int) -> void:
	var s: Dictionary = _slots[i].slot
	if is_same(device.bottle, s): device.detach()
	else: device.attach(s)
	Sfx.play("valve", device.world_pos()); _refresh()

class BottleCard extends PanelContainer:
	signal chosen()
	var _mix: Label
	var _state: Label
	var _on := false
	var _hot := false
	func setup(f: Dictionary) -> void:
		custom_minimum_size = Vector2(262, 100); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := UITheme.hbox(10); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(h); h.add_child(IconView.make("item", f.slot.id, 72))
		var v := UITheme.vbox(1); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
		v.add_child(UITheme.label(f.where, "body", 15, UITheme.DIM)); _mix = UITheme.label("", "body", 17); v.add_child(_mix); _state = UITheme.label("", "body", 15); v.add_child(_state)
		mouse_entered.connect(func() -> void: _hot = true; _paint()); mouse_exited.connect(func() -> void: _hot = false; _paint()); focus_entered.connect(_paint); focus_exited.connect(_paint)
	func put(s: Dictionary, on: bool) -> void:
		_on = on; var m := Items.bottle_mix(s); _mix.text = Suit.mix_name(m.to_data()) + ("" if m.total() < 0.01 else ", %d bar" % int(Items.bottle_kpa(s) / 100.0))
		_state.text = "Connected" if on else "Connect"; _state.add_theme_color_override("font_color", UITheme.OK if on else UITheme.ACCENT); _paint()
	func _paint() -> void: add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_3 if _on or _hot else UITheme.BG_2, UITheme.OK if _on else (UITheme.ACCENT if _hot or has_focus() else UITheme.LINE), 2 if _on else 1, 3, 9))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_accept"): chosen.emit(); accept_event()
