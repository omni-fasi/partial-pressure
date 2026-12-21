extends "res://ui/widgets/machine_window.gd"
## The window of any machine, generated from its readouts, controls and ports.
const Graph := preload("res://ui/widgets/graph.gd")

var _rows := {}                              ## key -> {value: Label, unit: Label, name: Label, graph: Control, bar: Control}
var _sig := ""
var _ctl: Array[Control] = []
var _ctl_sig := "-"                          ## never a real signature, so the first refresh builds the settings
var _list: VBoxContainer
var _list_box: ScrollContainer
var _settings: VBoxContainer
var _settings_head: Label
var _big: Control
var _big_name: Label
var _chosen := ""
var _ports: Array = []
var _store: Button

func _init() -> void: super(); min_size = Vector2(1120, 720)

func _build() -> void:
	content.add_child(status_block())
	var cols := UITheme.hbox(18); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(cols)
	# left: what it reports
	var left := UITheme.vbox(8); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left.size_flags_stretch_ratio = 1.5; cols.add_child(left)
	_big_name = UITheme.heading(""); left.add_child(_big_name)
	_big = Graph.new(); _big.large = true; _big.custom_minimum_size = Vector2(0, 168); _big.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left.add_child(_big)
	_list = UITheme.vbox(2); _list_box = UITheme.scroll(_list); left.add_child(_list_box)
	# right: what you can change, and what it is joined to
	var right := UITheme.vbox(14); var sc := UITheme.scroll(right); sc.size_flags_stretch_ratio = 1.0; cols.add_child(sc)
	_settings_head = UITheme.heading("Settings"); right.add_child(_settings_head); _settings = UITheme.vbox(14); right.add_child(_settings)
	if device.inventory():
		_store = UITheme.button("", func() -> void: root.open("container", {"device": device})); right.add_child(_store)
	if not device.ports().is_empty():
		right.add_child(UITheme.heading("Connections"))
		for i in device.ports().size():
			var h := UITheme.hbox(10); right.add_child(h); var t := device.port_type(i)
			h.add_child(Glyph.make(t, 20, UITheme.NET_COLORS[t]))
			var v := UITheme.vbox(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
			v.add_child(UITheme.label(port_name(device.ports()[i]), "body", 16)); var l := UITheme.text("", 15, UITheme.DIM); v.add_child(l); _ports.append(l)
	right.add_child(UITheme.text(device.def.get("desc", ""), 16, UITheme.DIM))
	content.add_child(UITheme.rule()); content.add_child(footer())

const PORT_NAMES := {"power": "Power", "gas": "Gas", "water": "Water", "data": "Data", "in": "In", "out": "Out", "a": "Inlet A", "b": "Inlet B", "O2": "Oxygen", "H2": "Hydrogen", "CO2": "Carbon dioxide", "air": "Air", "coolant": "Coolant water", "filtered": "Filtered gas", "rest": "Everything else"}
static func port_name(p: Dictionary) -> String: return PORT_NAMES.get(p.name, String(p.name).capitalize())

func _refresh() -> void:
	if device == null: return
	_refresh_status()
	var rs := device.readouts().filter(func(r: Dictionary) -> bool: return not r.get("hidden", false))
	var sig := ",".join(PackedStringArray(rs.map(func(r: Dictionary) -> String: return r.key + str(Show.numeric(r)))))
	if sig != _sig: _sig = sig; _build_rows(rs)
	var hist: Node = root.history if root and "history" in root else null
	for r: Dictionary in rs:
		var w: Dictionary = _rows[r.key]; var p := Show.parts(r); var warn: bool = r.get("warn", false)
		w.value.text = p[0]; w.unit.text = p[1]; w.name.text = r.get("label", r.key); w.value.add_theme_color_override("font_color", UITheme.WARN if warn else UITheme.TEXT)
		if w.graph:
			var pts: PackedVector2Array = hist.series(device, r.key) if hist else PackedVector2Array(); var col := UITheme.WARN if warn else UITheme.OK
			w.graph.put(pts, r, col); w.graph.modulate.a = 1.0
			if r.key == _chosen: _big.put(pts, r, col); _big_name.text = r.get("label", r.key)
		if w.bar:
			var lo: float = r.get("min", 0.0); w.bar.put(clampf((float(r.value) - lo) / maxf(float(r.get("max", 100.0)) - lo, 1e-6), 0.0, 1.0), UITheme.WARN if warn else UITheme.OK)
	var cs := device.controls(); var csig := ",".join(PackedStringArray(cs.map(func(c: Dictionary) -> String: return "%s%s%s%s" % [c.key, c.type, c.get("max", ""), c.get("options", "")])))
	if csig != _ctl_sig: _ctl_sig = csig; _build_controls(cs)
	for c in _ctl: c.refresh()
	for i in _ports.size():
		var n := device.net(i); var t := Show.net_line(n); var l: Label = _ports[i]
		l.text = t; l.add_theme_color_override("font_color", UITheme.DIM if t != "Not connected" else UITheme.WARN)
	if _store:
		var inv := device.inventory(); var used := 0
		for s in inv.slots: used += int(not s.is_empty())
		_store.text = "%s, %d of %d slots" % [inv.title, used, inv.slots.size()]

func _build_rows(rs: Array) -> void:
	UITheme.clear(_list); _rows.clear(); var keys := []
	for r: Dictionary in rs:
		var row := Row.new(); _list.add_child(row); var h := UITheme.hbox(12); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(h)
		var name_ := UITheme.label(r.get("label", r.key), "body", 16, UITheme.DIM); name_.custom_minimum_size.x = 190; name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL; name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(name_)
		var num := Show.numeric(r); var w := {"name": name_, "graph": null, "bar": null}
		var val := UITheme.label("", "mono_bold" if num else "body", 19 if num else 16); val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(val); w["value"] = val
		var unit := UITheme.label("", "body", 15, UITheme.DIM); unit.custom_minimum_size.x = 58; unit.visible = num; h.add_child(unit); w["unit"] = unit
		if num:
			val.custom_minimum_size.x = 84; keys.append(r.key)
			if r.get("kind", "") == "bar": var b := Meter.new(); h.add_child(b); w.bar = b
			else: var g := Graph.new(); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(g); w.graph = g
			if w.bar: w.graph = _hidden_graph(row)
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; row.tooltip_text = "Show on the graph"
			row.chosen.connect(func() -> void: _choose(r.key); Sfx.play("ui_click"))
		else: val.size_flags_horizontal = Control.SIZE_SHRINK_END; row.focus_mode = Control.FOCUS_NONE
		w["row"] = row; _rows[r.key] = w
	_list_box.custom_minimum_size.y = mini(rs.size(), 10) * 40.0             # the window grows to show every reading; past ten they scroll
	if not keys.has(_chosen): _chosen = _best(rs, keys)
	_big.visible = not keys.is_empty(); _big_name.visible = _big.visible
	_choose(_chosen)
## Rows with a bar still feed the large graph.
func _hidden_graph(row: Control) -> Control:
	var g := Graph.new(); g.visible = false; row.add_child(g)
	return g
## The number worth looking at first: a rate or a pressure rather than a counter.
func _best(rs: Array, keys: Array) -> String:
	for want in ["bar", "pressure", "gas"]:
		for r: Dictionary in rs:
			if keys.has(r.key) and r.get("kind", "") == want: return r.key
	return keys[0] if keys.size() > 0 else ""
func _choose(key: String) -> void:
	_chosen = key
	for k in _rows: _rows[k].row.on = k == key

func _build_controls(cs: Array) -> void:
	UITheme.clear(_settings); _ctl.clear(); _settings_head.visible = not cs.is_empty(); _settings.visible = not cs.is_empty()
	var acts := HFlowContainer.new(); acts.add_theme_constant_override("h_separation", 8); acts.add_theme_constant_override("v_separation", 8)
	for c: Dictionary in cs:
		var r := ControlRow.make(device, c); _ctl.append(r)
		if c.type == "action": acts.add_child(r)
		else: _settings.add_child(r)
	if acts.get_child_count() > 0: _settings.add_child(acts)
	else: acts.free()

## A reading; click it to put it on the big graph.
class Row extends PanelContainer:
	signal chosen()
	var on := false:
		set(v): on = v; _paint()
	var _hot := false
	static var _s := {}
	func _init() -> void:
		focus_mode = Control.FOCUS_ALL; custom_minimum_size.y = 38
		mouse_entered.connect(func() -> void: _hot = true; _paint()); mouse_exited.connect(func() -> void: _hot = false; _paint()); focus_entered.connect(_paint); focus_exited.connect(_paint)
		_paint()
	func _paint() -> void:
		var k := "on" if on else ("hot" if _hot or has_focus() else "off")
		if not _s.has(k): _s[k] = UITheme.box2({"on": UITheme.BG_3, "hot": UITheme.BG_2, "off": Color.TRANSPARENT}[k], UITheme.ACCENT, 0, 10, 3); _s[k].border_width_left = 3 if k == "on" else 0
		add_theme_stylebox_override("panel", _s[k])
	func _gui_input(e: InputEvent) -> void:
		if focus_mode != Control.FOCUS_NONE and (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_accept")): chosen.emit(); accept_event()
## Level of something that has a top and a bottom.
class Meter extends Control:
	var part := 0.0
	var tint := UITheme.OK
	func _init() -> void: custom_minimum_size = Vector2(150, 12); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func put(p: float, c: Color) -> void:
		if absf(p - part) > 0.002 or c != tint: part = p; tint = c; queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.BG_2); draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), UITheme.LINE, false, 1.0); draw_rect(Rect2(2, 2, (size.x - 4) * part, size.y - 4), tint)
