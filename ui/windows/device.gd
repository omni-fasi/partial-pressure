extends "res://ui/widgets/machine_window.gd"
## The window of any machine, generated from its readouts, controls and ports: one or two gauges for the numbers that matter,
## a green screen for the rest with the last two minutes of the chosen one, and on the right what you can change.
const Graph := preload("res://ui/widgets/graph.gd")
const Gauge := preload("res://ui/widgets/gauge.gd")
const Tube := preload("res://ui/widgets/tube.gd")
const Badge := preload("res://ui/widgets/badge.gd")
const Kit := preload("res://ui/widgets/kit.gd")
const CostRow := preload("res://ui/widgets/cost_row.gd")
const Yard := preload("res://sim/devices/sub_keel.gd")
const PROSE := 44                            ## a reading longer than this is a sentence and stands on the enamel
const TALLEST := 700.0                       ## the settings scroll beyond this
const LOW_IS_BAD := ["charge", "cartridge", "fuel", "battery"]
const MOST_GAUGES := 2

var Stock_ := preload("res://ui/widgets/stock.gd").new()
var _rows := {}                              ## key -> {dial: Dial or null, line: Line or null}
var _sig := ""
var _ctl: Array[Control] = []
var _ctl_sig := "-"                          ## never a real signature, so the first refresh builds the settings
var _dials: HBoxContainer
var _tube: PanelContainer
var _list: VBoxContainer
var _scope: Control
var _scope_name: Label
var _side: PanelContainer                     ## a second screen for the graph when the list is long and there is little to set
const LONG := 5
var _settings: VBoxContainer
var _settings_head: Label
var _chosen := ""
var _ports: Array = []
var _store: Button
var _say: Label
var _bill: Control                           ## the yard: what the chosen design costs, as pictures

func _init() -> void: super(); min_size = Vector2(1180, 0); tall = 760.0

func _build() -> void:
	content.add_child(status_block())
	var cols := UITheme.hbox(26); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(cols)
	# left: what it reports
	var left := UITheme.vbox(14); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left.size_flags_stretch_ratio = 1.35; cols.add_child(left)
	_dials = UITheme.hbox(20); _dials.alignment = BoxContainer.ALIGNMENT_CENTER; left.add_child(_dials)
	_tube = Tube.make("", 14.0); _tube.size_flags_vertical = Control.SIZE_EXPAND_FILL; left.add_child(_tube)
	_list = UITheme.vbox(0); _tube.body.add_child(_list)
	_scope_name = UITheme.label("", "mono", 18, UITheme.TUBE_DIM); _tube.body.add_child(_scope_name)
	_scope = Graph.new(); _scope.large = true; _scope.custom_minimum_size = Vector2(0, 128); _scope.size_flags_vertical = Control.SIZE_EXPAND_FILL; _tube.body.add_child(_scope)
	_say = UITheme.text("", 18, UITheme.INK); _say.visible = false; left.add_child(_say)
	if device is Yard: _bill = UITheme.vbox(10); left.add_child(_bill); _bill.add_child(UITheme.heading("To assemble it")); var row := CostRow.new(); row.names = true; row.icon_px = 38.0; _bill.add_child(row)
	# right: what you can change, and what it is joined to
	var right := UITheme.vbox(16); var sc := UITheme.fit(right, TALLEST); sc.custom_minimum_size.x = 440; sc.size_flags_horizontal = Control.SIZE_FILL
	var side := UITheme.vbox(14); cols.add_child(side); side.add_child(sc); _side = Tube.make("", 14.0); _side.custom_minimum_size.y = 210; _side.visible = false; side.add_child(_side)
	_settings_head = UITheme.heading("Settings"); right.add_child(_settings_head); _settings = UITheme.vbox(16); right.add_child(_settings)
	if remote: right.add_child(UITheme.text("From the station board. The switch and the settings work from here. What takes hands has to be done there.", 18, UITheme.INK_DIM))
	if device.inventory() and not remote:
		_store = UITheme.button("", func() -> void: root.open("container", {"device": device})); _store.custom_minimum_size.y = 46; right.add_child(_store)
	if not device.ports().is_empty():
		right.add_child(UITheme.heading("Connections"))
		for i in device.ports().size():
			var h := UITheme.hbox(12); right.add_child(h); var t := device.port_type(i)
			h.add_child(Badge.make(t, UITheme.NET_COLORS[t], 40.0))
			var v := UITheme.vbox(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
			v.add_child(UITheme.label(port_name(device.ports()[i]), "bold")); var l := UITheme.text(""); v.add_child(l); _ports.append(l)
	right.add_child(UITheme.text(device.def.get("desc", ""), 18, UITheme.INK_DIM))
	content.add_child(footer())

const PORT_NAMES := {"power": "Power", "gas": "Gas", "water": "Water", "data": "Data", "in": "In", "out": "Out", "a": "Inlet A", "b": "Inlet B", "O2": "Oxygen", "H2": "Hydrogen", "CO2": "Carbon dioxide", "air": "Air", "coolant": "Coolant water", "filtered": "Filtered gas", "rest": "Everything else"}
static func port_name(p: Dictionary) -> String: return PORT_NAMES.get(p.name, String(p.name).left(1).to_upper() + String(p.name).substr(1))

func _refresh() -> void:
	if device == null: return
	_refresh_status()
	var rs := device.readouts().filter(func(r: Dictionary) -> bool: return not r.get("hidden", false) and not (_bill and r.key == "cost"))
	var sig := ",".join(PackedStringArray(rs.map(func(r: Dictionary) -> String: return r.key + str(Show.numeric(r)) + str(_prose(r)))))
	if sig != _sig: _sig = sig; _build_rows(rs)
	var hist: Node = root.history if root and "history" in root else null
	for r: Dictionary in rs:
		var w: Dictionary = _rows[r.key]
		if w.dial: w.dial.put(r)
		elif w.line == null: Kit.put(_say, "%s. %s" % [r.get("label", ""), r.value])
		else: w.line.put(r)
		if r.key == _chosen:
			_scope.put(hist.series(device, r.key) if hist else PackedVector2Array(), r, UITheme.WARN if r.get("warn", false) else UITheme.TUBE); _scope_name.text = "%s, last two minutes" % r.get("label", r.key)
	var cs := device.controls(); var csig := ",".join(PackedStringArray(cs.map(func(c: Dictionary) -> String: return "%s%s%s%s" % [c.key, c.type, c.get("max", ""), c.get("options", "")])))
	if csig != _ctl_sig: _ctl_sig = csig; _build_controls(cs)
	for c in _ctl: c.refresh()
	for i in _ports.size():
		var n := device.net(i); var t := Show.net_line(n); var l: Label = _ports[i]
		if l.text != t: l.text = t; l.add_theme_color_override("font_color", UITheme.INK if t != "Not connected" else UITheme.INK_WARN)
	if _bill:
		var hull: Structure = (device as Yard).hull(); var id_: String = device.settings.design; var ask: bool = not device.busy() and (hull == null or hull.panels.is_empty() and hull.devices.is_empty()) and Yard.Plans.exists(id_)
		_bill.visible = ask; if ask: Stock_.scan(pockets(), device); _bill.get_child(1).put(Yard.Plans.cost(id_), null if Game.creative else Stock_.count as Variant)
	if _store:
		var inv := device.inventory(); var used := 0
		for s in inv.slots: used += int(not s.is_empty())
		_store.text = "%s, %d of %d slots" % [inv.title, used, inv.slots.size()]

static func _prose(r: Dictionary) -> bool: return r.get("value") is String and (r.value as String).length() > PROSE
## The numbers worth a gauge: a level first, then a pressure or anything else with a top.
static func dials_for(rs: Array) -> Array:
	var out := []
	for want: Callable in [func(r: Dictionary) -> bool: return r.get("kind", "") == "bar", func(r: Dictionary) -> bool: return r.get("kind", "") in ["pressure", "gas"], func(r: Dictionary) -> bool: return r.has("max")]:
		for r: Dictionary in rs:
			if out.size() < MOST_GAUGES and Show.numeric(r) and not out.has(r.key) and want.call(r): out.append(r.key)
	return out
func _build_rows(rs: Array) -> void:
	_say.visible = false; UITheme.clear(_list); UITheme.clear(_dials); _rows.clear(); var keys := []; var round_ := dials_for(rs)
	for r: Dictionary in rs:
		var num := Show.numeric(r); var dial: Control = null; var line: Control = null
		if num: keys.append(r.key)
		if _prose(r): _say.visible = true
		elif round_.has(r.key): dial = Dial.new(); dial.setup(r); _dials.add_child(dial); dial.chosen.connect(_pick.bind(r.key))
		else:
			line = Line_.new(); line.setup(num); _list.add_child(line)
			if num: line.chosen.connect(_pick.bind(r.key))
		_rows[r.key] = {"dial": dial, "line": line}
	_dials.visible = not round_.is_empty()
	if not keys.has(_chosen): _chosen = round_[0] if not round_.is_empty() else (keys[0] if not keys.is_empty() else "")
	_scope.visible = not keys.is_empty(); _scope_name.visible = _scope.visible; _tube.visible = _list.get_child_count() > 0 or _scope.visible; _tube.size_flags_vertical = Control.SIZE_EXPAND_FILL if _scope.visible else Control.SIZE_SHRINK_BEGIN
	var long: bool = not keys.is_empty() and _list.get_child_count() > LONG and device.controls().size() < 2; var home: Control = _side.body if long else _tube.body; _side.visible = long
	for c: Control in [_scope_name, _scope]: if c.get_parent() != home: c.reparent(home, false)
	_choose(_chosen)
func _pick(key: String) -> void: Sfx.play("ui_click"); _choose(key); _refresh()
func _choose(key: String) -> void:
	_chosen = key
	for k in _rows:
		if _rows[k].line: _rows[k].line.on = k == key

func _build_controls(cs: Array) -> void:
	UITheme.clear(_settings); _ctl.clear(); _settings_head.visible = not cs.is_empty(); _settings.visible = not cs.is_empty()
	var acts := HFlowContainer.new(); acts.add_theme_constant_override("h_separation", 8); acts.add_theme_constant_override("v_separation", 8)
	for c: Dictionary in cs:
		if remote and c.type == "action": continue        # a hatch, a crank or a launch wants somebody standing there
		var r := ControlRow.make(device, c); _ctl.append(r)
		if c.type == "action": acts.add_child(r)
		else: _settings.add_child(r)
	if acts.get_child_count() > 0: _settings.add_child(acts)
	else: acts.free()

## A gauge with its name and number underneath. Click it to see its last two minutes on the screen.
class Dial extends VBoxContainer:
	signal chosen()
	var _g: Control
	var _num: Label
	var _name: Label
	var _top := 0.0
	func setup(r: Dictionary) -> void:
		add_theme_constant_override("separation", 0); custom_minimum_size.x = 250; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; tooltip_text = "Show on the screen"
		var gas := _gas(r); var span := _span(r); _g = Gauge.make("", span.x, span.y, Show.parts(r)[1], 196.0); _top = span.y
		if gas != "":
			for i in Show.BANDS[gas].levels.size(): _g.bands.append([Show.BANDS[gas].marks[i], minf(Show.BANDS[gas].marks[i + 1], span.y), Show.BANDS[gas].levels[i]])
			_g.bands = _g.bands.filter(func(b: Array) -> bool: return b[0] < span.y)
		elif LOW_IS_BAD.has(r.key): _g.bands = [[0.0, span.y * 0.15, 2], [span.y * 0.15, span.y * 0.3, 1]]
		add_child(_g)
		_num = UITheme.label("", "bold", 28); _num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_num); _name = UITheme.label(r.get("label", r.key)); _name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_name)
		for l: Control in [_num, _name]: l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	static func _gas(r: Dictionary) -> String:
		var k := String(r.key); return k if r.get("unit", "") == "kPa" and r.get("kind", "") != "pressure" and k in ["o2", "co2"] else ""
	## Range of the dial in the units it is printed in. A pressure without a limit gets a round top above what it reads.
	static func _span(r: Dictionary) -> Vector2:
		var gas := _gas(r)
		if gas != "": return Vector2(0.0, 60.0 if gas == "o2" and float(r.value) < 55.0 else (200.0 if gas == "o2" else (4.0 if float(r.value) < 3.8 else 8.0)))
		var k := _scale(r); var hi := float(r.get("max", 0.0)) * k; var lo := minf(float(r.get("min", 0.0)) * k, 0.0)
		if hi <= 0.0: hi = _round_top(float(r.value) * k)
		elif r.get("unit", "") != "%": hi = _round_top(hi / 1.15)
		return Vector2(lo, hi)
	static func _scale(r: Dictionary) -> float: return 0.01 if r.get("kind", "") == "pressure" else (0.001 if r.get("unit", "") == "W" and maxf(absf(float(r.value)), float(r.get("max", 0.0))) >= 1000.0 else 1.0)
	static func _round_top(v: float) -> float:
		v = maxf(v * 1.15, 0.5); var p := pow(10.0, floorf(log(v) / log(10.0)))
		for k: float in [1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0]: if v <= k * p * 1.001: return k * p
		return 10.0 * p
	func put(r: Dictionary) -> void:
		var v := float(r.value) * _scale(r); var a := Show.parts(r); var t := ("%s %s" % a).strip_edges()
		var span := _span(r)
		if span.y > _top or span.y < _top * 0.3: _top = span.y; _g.unit = a[1]; _g.scale_to(span.x, span.y, _g.bands)
		_g.put(v)
		if _num.text != t: _num.text = t
		var c := UITheme.INK_BAD if r.get("warn", false) else UITheme.INK
		if _num.get_theme_color("font_color") != c: _num.add_theme_color_override("font_color", c)
	func _gui_input(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: chosen.emit(); accept_event()

## A reading on the green screen; click it to see its last two minutes below.
class Line_ extends PanelContainer:
	signal chosen()
	var on := false:
		set(v): on = v; _paint()
	var _r: Control
	var _hot := false
	static var _s := {}
	func setup(numeric: bool) -> void:
		_r = Tube.Row.new(); add_child(_r); custom_minimum_size.y = 34
		if numeric:
			focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			mouse_entered.connect(func() -> void: _hot = true; _paint()); mouse_exited.connect(func() -> void: _hot = false; _paint()); focus_entered.connect(_paint); focus_exited.connect(_paint)
		else:
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			_r.unit.visible = false; _r.value.add_theme_font_size_override("font_size", 19)
			_r.value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _r.value.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _r.value.size_flags_stretch_ratio = 2.4; _r.name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN      # a sentence wraps instead of widening the window
		_paint()
	func put(r: Dictionary) -> void: var p := Show.parts(r); _r.put(r.get("label", r.key), p[0], p[1], 1 if r.get("warn", false) else 0)
	func _paint() -> void:
		var k := "on" if on else ("hot" if _hot or has_focus() else "off")
		if not _s.has(k): _s[k] = UITheme.box2(Color(UITheme.TUBE, {"on": 0.16, "hot": 0.09, "off": 0.0}[k]), Color.TRANSPARENT, 0, 8, 2, 2)
		add_theme_stylebox_override("panel", _s[k])
	func _gui_input(e: InputEvent) -> void:
		if focus_mode != Control.FOCUS_NONE and (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_accept")): chosen.emit(); accept_event()
