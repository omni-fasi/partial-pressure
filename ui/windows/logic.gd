extends UIWindow
## Logic controller: rule rows made from drop-downs, or a program with live registers. args {device}
const Kit := preload("res://ui/widgets/kit.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const OPS := [">", "<", ">=", "<=", "=", "!="]
const OP_TEXT := ["above", "below", "at least", "at most", "is", "is not"]
## Ready-made rows, offered when both machines are in reach: [title, watched machine, key, op, value, band, switched machine, key, value, otherwise]
const QUICK := [
	["Scrub CO2 only when needed", "wall_monitor", "co2", ">", 0.6, 0.35, "scrubber_lime", "On", 1.0, 0.0], ["Scrub CO2 only when needed (amine)", "wall_monitor", "co2", ">", 0.6, 0.35, "scrubber_amine", "On", 1.0, 0.0],
	["Pump when there is water", "wall_monitor", "water", ">", 3.0, 2.0, "bilge_pump", "On", 1.0, 0.0], ["Heat below 18 degrees", "wall_monitor", "temp", "<", 18.0, 2.0, "heater", "On", 1.0, 0.0],
	["Lamps off on low battery", "battery_small", "charge", "<", 25.0, 15.0, "light_wall", "On", 0.0, 1.0], ["Floodlight off on low battery", "battery_small", "charge", "<", 40.0, 15.0, "light_flood", "On", 0.0, 1.0],
	["Fuel cell on low battery", "battery_small", "charge", "<", 30.0, 30.0, "fuel_cell", "On", 1.0, 0.0], ["Alarm on bad air", "wall_monitor", "co2", ">", 2.0, 0.5, "alarm", "trip", 1.0, 0.0],
]
var _dev: Device
var _page: Control
var _choice: HBoxContainer
var _tab := "rules"
var _state: Label
var _lamp: Control
# rules
var _list: VBoxContainer
var _live: Array = []                     ## [lamp, value label, row, rule] refreshed while open
var _reach: Array = []
var _sig := ""
# program
var _code: CodeEdit
var _msg: Label
var _regs: Array[Label] = []
var _probe := LogicVM.new()               ## compiles what is typed without touching the chip
var _error_line := -1
var _run_line := -1
var _side: VBoxContainer
var _ctx: Label
var _t := 0.0

func _init() -> void:
	super(); window_title = "Logic controller"; min_size = Vector2(1500, 0); tall = 760.0

func open(args: Dictionary) -> void:
	_dev = args.get("device") as Device
	if _dev == null or not _dev.has_method("data_devices"): content.add_child(UITheme.text("No controller here.")); _dev = null; return
	set_title(_dev.display_name())
	var top := UITheme.hbox(14); content.add_child(top)
	_lamp = Pilot.make(28.0); top.add_child(_lamp); _state = UITheme.label("", "body", 17); top.add_child(Kit.grow(_state))
	_choice = Kit.choice([["rules", "Rules"], ["code", "Program"]], "", _show); _choice.custom_minimum_size.x = 340; top.add_child(_choice)
	_page = MarginContainer.new(); Kit.grow(_page, true, true); content.add_child(_page)
	var first: String = "code" if String(_dev.state.get("source", "")) != "" and (_dev.state.rules as Array).is_empty() else "rules"
	(_choice.get_child(0 if args.get("tab", first) == "rules" else 1) as Button).button_pressed = true
	_tick()

func _show(tab: String) -> void:
	if _dev == null: return
	_keep_draft(); _tab = tab; UITheme.clear(_page); _live.clear(); _regs.clear(); _code = null; _list = null
	if tab == "rules": _build_rules()
	else: _build_code()
func close() -> void:
	_keep_draft(); super.close()
func _process(dt: float) -> void:
	if _dev == null: return
	if _dev.structure == null: _code = null; close(); return
	_t += dt
	if _t > 0.15: _t = 0.0; _tick()

func _tick() -> void:
	var s := _dev.status; var bad := s != "" and s != "Nothing to run" and s != "Program finished"
	Kit.put(_state, s if s != "" else "Running. %d machine%s in reach" % [_reach_now().size(), "" if _reach_now().size() == 1 else "s"], UITheme.INK_WARN if bad else (UITheme.INK_DIM if s != "" else UITheme.INK)); _lamp.put(1 if bad else (0 if _dev.active else -1))
	if _tab == "rules": _tick_rules()
	else: _tick_code()
func _reach_now() -> Array: return _dev.call("data_devices")

# ------------------------------------------------------------------------------------------------- what can be read and set
static func readable(d: Device) -> Array:                 ## [[key, label, unit, control or {}], ...]
	var out := [["On", "switched on", "", {"type": "toggle"}], ["Active", "working", "", {"type": "toggle"}]]
	var seen := {"On": true, "Active": true}
	for r: Dictionary in d.readouts():
		if (r.value is float or r.value is int or r.value is bool) and not seen.has(r.key): seen[r.key] = true; out.append([r.key, r.get("label", r.key), r.get("unit", ""), {"type": "toggle"} if r.value is bool else {}])
	for c: Dictionary in d.controls():
		if c.type != "action" and not seen.has(c.key): seen[c.key] = true; out.append([c.key, c.get("label", c.key), c.get("unit", ""), c])
	return out
static func writable(d: Device) -> Array:
	var out := [["On", "switched on", "", {"type": "toggle"}]]
	for c: Dictionary in d.controls(): out.append([c.key, c.get("label", c.key), c.get("unit", ""), c])
	return out
func name_of(d: Device) -> String:
	var slug := String(_dev.call("device_name", d)) if d != _dev else ""; var tail := slug.get_slice("_", slug.get_slice_count("_") - 1)
	return ("This controller" if d == _dev else d.display_name()) + (" " + tail if tail.is_valid_int() and not d.display_name().ends_with(tail) else "")
func _find(row: Dictionary) -> Device:
	var id_: Variant = row.get("dev", 0)
	if id_ is String: return _dev.call("find_device", id_) as Device
	if int(id_) == _dev.uid: return _dev
	for d: Device in _reach: if d.uid == int(id_): return d
	return null
static func show_number(v: float) -> String:
	if is_nan(v): return "nan"
	if absf(v) >= 100000.0: return String.num_scientific(snappedf(v, pow(10.0, floorf(log(absf(v)) / log(10.0)) - 3.0)))
	return String.num(v, 3 if absf(v) < 10.0 else (2 if absf(v) < 100.0 else 1)).trim_suffix(".0")

# ------------------------------------------------------------------------------------------------- rules
func _build_rules() -> void:
	_reach = _reach_now(); _sig = str(_reach.map(func(d: Device) -> int: return d.uid))
	var v := UITheme.vbox(12); _page.add_child(v)
	var bar := UITheme.hbox(10); v.add_child(bar)
	bar.add_child(UITheme.button("Add a rule", _add_rule, "primary"))
	var quick := QUICK.filter(func(q: Array) -> bool: return _first(q[1]) != null and _first(q[6]) != null)
	if quick.size() > 0:
		var m := MenuButton.new(); m.text = "Ready-made"; m.flat = false; for st in ["normal", "hover", "pressed"]: m.add_theme_stylebox_override(st, UITheme.theme().get_stylebox(st, "Button"))
		for q: Array in quick: m.get_popup().add_item(q[0])
		m.get_popup().index_pressed.connect(func(i: int) -> void: _add_quick(quick[i])); bar.add_child(m)
	bar.add_child(UITheme.text("Every row is checked ten times a second. When two rows want different things, the lower one wins.", 16, UITheme.INK_DIM))
	_list = UITheme.vbox(12); v.add_child(UITheme.fit(_list, 640.0)); _fill_rules()
func _first(def_id: String) -> Device:
	for d: Device in _reach: if d.def_id == def_id: return d
	return null

func _add_rule() -> void:
	var r: Dictionary = _dev.call("new_rule"); r.when.append(_blank(false)); r.then.append(_blank(true)); _dev.state.rules.append(r); _fill_rules()
func _add_quick(q: Array) -> void:
	var many := func(def_id: String, value: float) -> Array:
		var out := []
		for d: Device in _reach: if d.def_id == def_id: out.append({"dev": d.uid, "key": q[7], "value": value})
		return out
	_dev.state.rules.append({"on": true, "when": [{"dev": _first(q[1]).uid, "key": q[2], "op": q[3], "value": q[4], "band": q[5]}], "then": many.call(q[6], q[8]), "else": many.call(q[6], q[9])}); _fill_rules()
func _blank(write: bool) -> Dictionary:
	var d: Device = null
	for x: Device in _reach:                                # a gauge for the condition, a machine with a switch for the action
		if (x.def_id == "wall_monitor") != write and (d == null or not write): d = x
	if d == null: d = _reach[0] if _reach.size() > 0 else _dev
	if write: return {"dev": d.uid, "key": "On", "value": 1.0}
	var keys := readable(d); var key: String = keys[mini(3, keys.size() - 1)][0]
	for k: Array in keys: if k[0] == "co2": key = "co2"
	return {"dev": d.uid, "key": key, "op": ">", "value": 1.0, "band": 0.2}

func _fill_rules() -> void:
	UITheme.clear(_list); _live.clear()
	var rules: Array = _dev.state.rules
	if rules.is_empty():
		var t := "No machine in reach. Run a data cable to the monitors and machines, or put the controller on their power circuit." if _reach.is_empty() else "No rules yet. A rule watches a number and switches machines: if the CO2 goes above 0.6 kPa, turn the scrubber on."
		var l := UITheme.text(t, 18, UITheme.INK_DIM); l.custom_minimum_size.y = 160; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _list.add_child(l)
	for i in rules.size(): _list.add_child(_rule_card(i, rules[i]))

func _rule_card(i: int, r: Dictionary) -> Control:
	var p := UITheme.block(12.0); var v := UITheme.vbox(7); p.add_child(v)
	var h := UITheme.hbox(10); v.add_child(h); var lamp := Kit.Lamp.new(UITheme.ACCENT, 18.0); h.add_child(lamp); _live.append([lamp, null, r, r])
	h.add_child(UITheme.label("Rule %d" % (i + 1), "head", 22)); h.add_child(UITheme.gap())
	h.add_child(Kit.toggle(r.get("on", true), func(on: bool) -> void: r.on = on, "In use"))
	var up := UITheme.button("Up", _move.bind(i, -1), "quiet"); up.disabled = i == 0; h.add_child(up); var down := UITheme.button("Down", _move.bind(i, 1), "quiet"); down.disabled = i == _dev.state.rules.size() - 1; h.add_child(down)
	h.add_child(UITheme.button("Delete", func() -> void: _dev.state.rules.erase(r); _fill_rules(), "quiet"))
	var parts := [["when", "If", "and", "Add a condition"], ["then", "then", "and", "Add an action"], ["else", "otherwise", "and", "Add an otherwise"]]
	for part: Array in parts:
		var list: Array = r.get(part[0], [])
		for k in list.size(): v.add_child(_line(r, part[0], list, k, part[1] if k == 0 else part[2]))
	var a := UITheme.hbox(4); v.add_child(a); var ind := Control.new(); ind.custom_minimum_size.x = 92; a.add_child(ind)
	for part: Array in parts: a.add_child(UITheme.button(part[3], func() -> void: _add_part(r, part[0]), "quiet"))
	return p
func _add_part(r: Dictionary, part: String) -> void:
	if not r.has(part): r[part] = []
	var row := _blank(part != "when")
	if part == "else" and (r.then as Array).size() > 0: row = (r.then[0] as Dictionary).duplicate(); row.value = 0.0 if float(row.value) > 0.5 else 1.0
	(r[part] as Array).append(row); _fill_rules()
func _move(i: int, by: int) -> void:
	var a: Array = _dev.state.rules; var r: Variant = a[i]; a.remove_at(i); a.insert(i + by, r); _fill_rules()

func _line(r: Dictionary, part: String, list: Array, k: int, word: String) -> Control:
	var row: Dictionary = list[k]; var d := _find(row); var write := part != "when"
	var h := UITheme.hbox(8); h.add_child(Kit.cell(word, 96, "body", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	var devs: Array = _reach.duplicate(); devs.append(_dev); var names := devs.map(name_of); var at := devs.find(d)
	if d == null: devs.append(null); names.append("Out of reach"); at = devs.size() - 1
	h.add_child(Kit.dropdown(names, at, func(n: int) -> void:
		if devs[n] == null: return
		row.dev = devs[n].uid; var ks := writable(devs[n]) if write else readable(devs[n])
		if not ks.any(func(x: Array) -> bool: return x[0] == row.key): row.key = ks[0][0]
		_fill_rules(), 250.0))
	if d == null: h.add_child(UITheme.label("Was it removed, or is the cable gone?", "body", 16, UITheme.INK_WARN)); h.add_child(UITheme.gap()); h.add_child(UITheme.button("Remove", func() -> void: list.remove_at(k); _fill_rules(), "quiet")); return h
	var keys := writable(d) if write else readable(d); var pick := 0
	for j in keys.size(): if keys[j][0] == row.key: pick = j
	h.add_child(Kit.dropdown(keys.map(func(x: Array) -> String: return String(x[1]).left(1).to_lower() + String(x[1]).substr(1) if not String(x[1]).left(2).to_upper() == String(x[1]).left(2) else x[1]), pick, func(n: int) -> void: row.key = keys[n][0]; row.value = 1.0 if keys[n][3].get("type", "") in ["toggle", "action"] else float(row.value); _fill_rules(), 250.0))
	var c: Dictionary = keys[pick][3]; var unit: String = keys[pick][2]; var type: String = c.get("type", "number")
	if write: h.add_child(UITheme.label("to" if type != "action" else "press", "body", 17, UITheme.INK_DIM))
	elif type == "toggle" or type == "enum":
		if not row.get("op", "") in ["=", "!="]: row.op = "="
		h.add_child(Kit.dropdown(["is", "is not"], 1 if row.op == "!=" else 0, func(n: int) -> void: row.op = ["=", "!="][n], 104.0))
	else:
		h.add_child(Kit.dropdown(OP_TEXT, maxi(0, OPS.find(row.get("op", ">"))), func(n: int) -> void: row.op = OPS[n], 116.0))
	match type:
		"toggle": h.add_child(Kit.dropdown(["no", "yes"] if not write else ["off", "on"], int(float(row.value) > 0.5), func(n: int) -> void: row.value = float(n), 90.0))
		"enum": h.add_child(Kit.dropdown((c.options as Array).map(func(x: Variant) -> String: return str(x).capitalize()), clampi(int(row.value), 0, (c.options as Array).size() - 1), func(n: int) -> void: row.value = float(n), 170.0))
		"action": row.value = 1.0
		_:
			h.add_child(_number(float(row.value), func(v: float) -> void: row.value = clampf(v, c.get("min", -1e9), c.get("max", 1e9)) if write else v, 92.0))
			if unit != "": h.add_child(UITheme.label(unit, "body", 16, UITheme.INK_DIM))
			if not write and row.get("op", ">") in [">", "<", ">=", "<="]: h.add_child(UITheme.label("slack", "body", 16, UITheme.INK_DIM)); var g := _number(absf(row.get("band", 0.0)), func(v: float) -> void: row.band = absf(v), 72.0); g.tooltip_text = "How far it must swing back before the rule lets go. Stops machines from chattering."; h.add_child(g)
	h.add_child(UITheme.gap())
	var now := Kit.cell("", 170, "mono", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT); h.add_child(now); _live.append([null, now, row, r, d, unit, type, c, write])
	h.add_child(UITheme.button("Remove", func() -> void: list.remove_at(k); _fill_rules(), "quiet"))
	return h
func _number(v: float, set_: Callable, w: float) -> LineEdit:
	var e := LineEdit.new(); e.text = show_number(v); e.custom_minimum_size.x = w; e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; e.add_theme_font_override("font", UITheme.font("mono")); e.select_all_on_focus = true
	var take := func() -> void:
		var t := e.text.replace(",", ".").strip_edges()
		if t.is_valid_float(): set_.call(t.to_float())
		else: e.text = show_number(v)
	e.text_submitted.connect(func(_t: String) -> void: take.call(); e.release_focus()); e.focus_exited.connect(take)
	return e

func _tick_rules() -> void:
	var reach := _reach_now(); var sig := str(reach.map(func(d: Device) -> int: return d.uid))
	if sig != _sig: _show("rules"); return                  # a machine was built, removed or cut off
	for l: Array in _live:
		if l[1] == null: l[0].lit = l[2].get("lit", false) and l[2].get("on", true) and _dev.is_running(); continue
		var d: Device = l[4]; var row: Dictionary = l[2]; var type: String = l[6]
		if d.structure == null: continue
		if type == "action": Kit.put(l[1], "", UITheme.INK_DIM); continue
		var v := d.logic_get(row.key); var t := show_number(v)
		if type == "toggle": t = "yes" if v > 0.5 else "no"
		elif type == "enum": t = str(d.get_control(row.key)).capitalize()
		elif is_nan(v): t = "no reading"
		Kit.put(l[1], "now " + t, UITheme.INK_OK if not l[8] and row.get("lit", false) and _dev.is_running() else UITheme.INK_DIM)

# ------------------------------------------------------------------------------------------------- program
func _build_code() -> void:
	var h := UITheme.hbox(18); h.custom_minimum_size.y = 690.0; _page.add_child(h)
	var left := UITheme.vbox(8); Kit.grow(left, true, true, 1.5); h.add_child(left)
	var bar := UITheme.hbox(10); left.add_child(bar)
	var ex := MenuButton.new(); ex.text = "Examples"; ex.flat = false; for st in ["normal", "hover", "pressed"]: ex.add_theme_stylebox_override(st, UITheme.theme().get_stylebox(st, "Button"))
	for e: Dictionary in LogicVM.EXAMPLES: ex.get_popup().add_item(e.title)
	ex.get_popup().index_pressed.connect(load_example); bar.add_child(ex)
	bar.add_child(UITheme.gap()); bar.add_child(Kit.toggle(_dev.settings.get("run", true), func(on: bool) -> void: _dev.set_control("run", on), "Run"))
	bar.add_child(UITheme.button("Restart", func() -> void: _dev.set_control("restart", true))); bar.add_child(UITheme.button("Load into the chip", store, "primary", "Ctrl+Enter"))
	_code = CodeEdit.new(); Kit.grow(_code, true, true); left.add_child(_code); _dress_code()
	_code.text = _dev.state.get("draft", _dev.state.get("source", "")); _code.clear_undo_history()
	_code.text_changed.connect(_check); _code.caret_changed.connect(_explain_word)
	_ctx = UITheme.text("", 15, UITheme.INK_DIM); _ctx.custom_minimum_size.y = 22; left.add_child(_ctx)
	_msg = UITheme.text("", 17); left.add_child(_msg)
	var right := UITheme.vbox(10); Kit.grow(right, true, true); right.custom_minimum_size.x = 480; h.add_child(right)
	right.add_child(Kit.section("Registers"))
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 3); right.add_child(g)
	for i in LogicVM.REGS:
		var c := UITheme.hbox(4); Kit.grow(c); g.add_child(c); c.add_child(Kit.cell("r%d" % i, 32, "mono", 18, UITheme.INK_DIM)); var l := Kit.cell("0", 60, "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT); c.add_child(Kit.grow(l)); _regs.append(l)
	var pick := Kit.choice([["machines", "Machines"], ["words", "Words"]], "machines", _fill_side); right.add_child(pick)
	_side = UITheme.vbox(10); right.add_child(UITheme.scroll(_side)); _fill_side("machines")
	_check(); _code.grab_focus.call_deferred()

func _dress_code() -> void:
	var c := _code; c.gutters_draw_line_numbers = true; c.gutters_line_numbers_min_digits = 2; c.highlight_current_line = true; c.indent_size = 2; c.indent_use_spaces = true; c.draw_tabs = false; c.caret_blink = true
	c.add_theme_font_override("font", UITheme.font("mono")); c.add_theme_font_size_override("font_size", 18); c.add_theme_constant_override("line_spacing", 5)
	c.add_theme_stylebox_override("normal", UITheme.box(Color("081112"), UITheme.LINE, 2, 3, 8)); c.add_theme_stylebox_override("focus", UITheme.box(Color.TRANSPARENT, UITheme.LINE.lightened(0.25), 1, 3, 8))
	for k: Array in [["background_color", Color("081112")], ["font_color", UITheme.TEXT], ["line_number_color", UITheme.DIM.darkened(0.35)], ["current_line_color", Color(UITheme.BG_3, 0.45)], ["caret_color", UITheme.ACCENT], ["selection_color", Color(UITheme.ACCENT, 0.35)]]: c.add_theme_color_override(k[0], k[1])
	var s := CodeHighlighter.new(); s.number_color = Color("f0b63a"); s.symbol_color = UITheme.DIM; s.function_color = UITheme.TEXT; s.member_variable_color = UITheme.TEXT
	for w: String in LogicVM.WORDS: s.add_keyword_color(w, Color("8fc7e8") if not w.begins_with("j") else Color("f2976a"))
	for w in ["alias", "define"]: s.add_keyword_color(w, Color("c9a6e0"))
	for w in ["halt", "yield", "sleep", "call", "ret"]: s.add_keyword_color(w, Color("f2976a"))
	for i in LogicVM.REGS: s.add_keyword_color("r%d" % i, Color("7fc98f"))
	s.add_color_region("#", "", UITheme.DIM.darkened(0.15), true); s.add_color_region("\"", "\"", Color("d9c27a")); c.syntax_highlighter = s

func _check() -> void:
	var err := _probe.compile(_code.text); _mark(_error_line, Color.TRANSPARENT); _error_line = -1
	var lines := _code.text.strip_edges(false, true).split("\n").size() if _code.text.strip_edges() != "" else 0
	if err != "":
		_error_line = err.get_slice(" ", 1).trim_suffix(":").to_int() - 1; _mark(_error_line, Color(UITheme.INK_BAD, 0.22)); Kit.put(_msg, err + ".", UITheme.INK_BAD)
	elif lines == 0: Kit.put(_msg, "Empty. Start with an example.", UITheme.INK_DIM)
	elif _code.text == _dev.state.get("source", ""): Kit.put(_msg, "%d of %d lines, on the chip." % [lines, LogicVM.MAX_LINES], UITheme.INK_OK)
	else: Kit.put(_msg, "%d of %d lines, no mistakes. Not on the chip yet." % [lines, LogicVM.MAX_LINES], UITheme.INK)
func _mark(line: int, c: Color) -> void: if _code and line >= 0 and line < _code.get_line_count(): _code.set_line_background_color(line, c)

## Puts the text on the chip. A program with a mistake stays in the editor.
func store() -> bool:
	if _code == null: return false
	if _probe.compile(_code.text) != "": Sfx.play("ui_error"); _check(); _code.set_caret_line(maxi(0, _error_line)); return false
	_dev.state.source = _code.text; _dev.state.erase("draft"); _dev.call("compile"); Sfx.play("ui_good"); _check()
	return true
func _keep_draft() -> void:
	if _code == null or _dev == null or _code.text == _dev.state.get("source", ""):
		if _code and _dev: _dev.state.erase("draft")
		return
	_dev.state["draft"] = _code.text
	if root and root.has_method("toast"): root.toast("Program kept as a draft. The chip still runs the old one.", "info")
func load_example(i: int) -> void:
	var e: Dictionary = LogicVM.EXAMPLES[i]
	var go := func() -> void: _code.text = e.source; _check(); Kit.put(_ctx, e.get("note", ""))
	if _code.text.strip_edges() != "" and _code.text != _dev.state.get("source", ""): Kit.ask(self, "Replace what you wrote?", "The example takes its place in the editor.", "Replace", go)
	else: go.call()

func _explain_word() -> void:
	if _code == null: return
	var line := _code.get_line(_code.get_caret_line()).strip_edges(); var w := line.get_slice(" ", 0).to_lower()
	for row: Array in LogicVM.HELP:
		var first := String(row[0]).get_slice(" ", 0)
		if first == w or w != "" and LogicVM.WORDS.has(w) and (" %s" % w in String(row[1]).replace(",", " ").replace(".", " ")) and first in LogicVM.WORDS: Kit.put(_ctx, "%s    %s" % row, UITheme.INK_DIM); return
	Kit.put(_ctx, "")

func _fill_side(what: String) -> void:
	UITheme.clear(_side)
	if what == "words":
		for row: Array in LogicVM.HELP: var v := UITheme.vbox(1); _side.add_child(v); v.add_child(UITheme.label(row[0], "mono", 18, UITheme.INK_ACTION)); v.add_child(UITheme.text(row[1], 15, UITheme.INK_DIM))
		return
	_reach = _reach_now()
	if _reach.is_empty(): _side.add_child(UITheme.text("No machine in reach. Use a data cable.", 16, UITheme.INK_DIM))
	for d: Device in _reach + [_dev]:
		var slug: String = "self" if d == _dev else _dev.call("device_name", d); var v := UITheme.vbox(3); _side.add_child(v)
		var h := UITheme.hbox(8); v.add_child(h); var b := UITheme.button(slug, _insert.bind(slug), "quiet", "Insert"); b.add_theme_font_override("font", UITheme.font("mono_bold")); b.add_theme_color_override("font_color", UITheme.INK); h.add_child(b); h.add_child(UITheme.label(name_of(d), "body", 15, UITheme.INK_DIM))
		var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 2); f.add_theme_constant_override("v_separation", 0); v.add_child(f)
		var words := {}
		for r: Dictionary in d.readouts(): if r.value is String: words[r.key] = true
		for k: String in d.logic_keys():
			if words.has(k): continue                       # text means nothing to a chip
			var key := UITheme.button(k, _insert.bind(k), "quiet"); key.add_theme_font_override("font", UITheme.font("mono")); key.add_theme_font_size_override("font_size", 18); f.add_child(key)
			for c: Dictionary in d.controls(): if c.key == k: key.add_theme_color_override("font_color", UITheme.INK_ACTION); key.tooltip_text = "Can be written. " + ("0 to %d: %s" % [(c.options as Array).size() - 1, ", ".join((c.options as Array).map(func(x: Variant) -> String: return str(x)))] if c.type == "enum" else String(c.get("label", "")))
			for r: Dictionary in d.readouts(): if r.key == k and key.tooltip_text == "": key.tooltip_text = "%s%s" % [r.get("label", k), ", " + String(r.unit) if String(r.get("unit", "")) != "" else ""]
func _insert(text: String) -> void: _code.insert_text_at_caret(text + " "); _code.grab_focus()

func _tick_code() -> void:
	if _code == null: return
	var vm: LogicVM = _dev.get("vm")
	for i in _regs.size(): var v := vm.reg(i); Kit.put(_regs[i], show_number(v), UITheme.INK_WARN if is_nan(v) else (UITheme.INK_DIM if v == 0.0 else UITheme.INK))
	var at := vm.current_line() - 1 if vm.size() > 0 and _code.text == _dev.state.get("source", "") and _dev.is_running() and _dev.settings.get("run", true) else -1
	if at != _run_line:
		if _run_line != _error_line: _mark(_run_line, Color.TRANSPARENT)
		_run_line = at
		if at != _error_line: _mark(at, Color(UITheme.INK_BAD, 0.22) if vm.fault != "" else Color(UITheme.INK_OK, 0.13))

func _input(e: InputEvent) -> void:
	if _code and e is InputEventKey and e.pressed and e.ctrl_pressed and (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER) and _code.has_focus(): get_viewport().set_input_as_handled(); store()
