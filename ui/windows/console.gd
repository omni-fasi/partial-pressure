extends UIWindow
## The station board, a page at a time: what runs out first, power with its three shelves, rooms, tanks and circuits.
## Works for the base and for every submarine. args {device: a console, optional; page}
const Kit := preload("res://ui/widgets/kit.gd")
const Recorder := preload("res://main/recorder.gd")
const Reader := preload("res://sim/devices/console.gd")
const Gauge := preload("res://ui/widgets/gauge.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const Tube := preload("res://ui/widgets/tube.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const PAGES := [["first", "Runs out first"], ["power", "Power"], ["rooms", "Rooms"], ["tanks", "Tanks and circuits"]]
const SHELVES := [["Life support", "Fed first, always"], ["Normal", "Fed next"], ["First to go", "Dark first when power runs short"]]
const W := {"name": 210.0, "p": 104.0, "gas": 84.0, "t": 84.0, "water": 96.0}

const LIVES_ON := [["oxygen", "Oxygen"], ["co2", "CO2"], ["battery", "Battery"], ["water", "Drinking water"], ["food", "Food"]]

static var _page := "first"               ## remembered between openings
var _src: Device                          ## a console that reads any structure; not part of it
var _s: Structure
var _verdict: Label
var _lamp: Control
var _choice: Control
var _body: Control
var _rooms: VBoxContainer
var _room_rows := {}                      ## Compartment -> labels
var _graph: PowerGraph
var _circuits: VBoxContainer
var _stock: VBoxContainer
var _tanks: VBoxContainer
var _faults: VBoxContainer
var _lines: VBoxContainer                 ## page one
var _made: Control
var _used: Control
var _charge: Control
var _until: Control
var _makers: HFlowContainer
var _shelf: Array[VBoxContainer] = []
var _users: Array = []                    ## [lamp, watts label, devices] per row on the shelves
var _t := 0.0
var _sigs := {}

func _init() -> void:
	super(); window_title = "Station board"; min_size = Vector2(1560, 0); tall = 760.0

func open(args: Dictionary) -> void:
	var d := args.get("device") as Device
	_src = Reader.new(); _src.def = {}
	_s = d.structure if d and d.structure else Sim.base
	var many := Sim.structures.values().filter(func(x: Structure) -> bool: return x.panels.size() > 0)
	if many.size() > 1:
		add_header(Kit.dropdown(many.map(func(x: Structure) -> String: return x.name), maxi(0, many.find(_s)), func(i: int) -> void: _s = many[i]; _show(_page), 260.0))
	var top := UITheme.hbox(14); content.add_child(top)
	_lamp = Pilot.make(34.0); _lamp.pulse = true; top.add_child(_lamp); _verdict = UITheme.label("", "head", 26); _verdict.clip_text = true; _verdict.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; top.add_child(Kit.grow(_verdict))
	if args.has("page"): _page = args.page
	_choice = Kit.choice(PAGES, _page, _show); _choice.custom_minimum_size.x = 880; top.add_child(_choice)
	_body = MarginContainer.new(); Kit.grow(_body, true, true); content.add_child(_body); _show(_page)

func _exit_tree() -> void: if _src: _src.structure = null
func _process(dt: float) -> void:
	_t += dt
	if _t > 0.4: _t = 0.0; _refresh()

func _show(page: String) -> void:
	_page = page; UITheme.clear(_body); _sigs.clear(); _room_rows.clear(); _users.clear(); _shelf.clear()
	for i in PAGES.size(): (_choice.get_child(i) as Button).set_pressed_no_signal(PAGES[i][0] == page)
	match page:
		"power": _build_power()
		"rooms": _build_rooms()
		"tanks": _build_tanks()
		_: _build_first()
	_refresh()

func _refresh() -> void:
	if _s == null or not Sim.structures.has(_s.uid): _s = Sim.base; _sigs.clear()
	if _s == null: return
	_src.structure = _s
	var r := {}
	for x: Dictionary in _src.readouts(): r[x.key] = x
	Kit.put(_verdict, "%s. %s" % [_s.name, r.state.value]); _lamp.put(maxi(int(r.danger.value), 1 if r.state.warn else 0))
	match _page:
		"power": _fill_power()
		"rooms": _fill_rooms()
		"tanks": _fill_circuits(); _fill_stock()
		_: _fill_first(); _fill_faults()

## Rebuilds a list only when its shape changed.
func _same(id_: String, sig: String) -> bool:
	if _sigs.get(id_, "?") == sig: return true
	_sigs[id_] = sig
	return false

# ------------------------------------------------------------------------------------------------- page one
func _build_first() -> void:
	var h := UITheme.hbox(26); _body.add_child(h)
	var a := UITheme.vbox(10); Kit.grow(a, true, true, 1.5); h.add_child(a); a.add_child(Kit.section("Runs out first")); _lines = UITheme.vbox(10); a.add_child(UITheme.fit(_lines, 640.0))
	var b := UITheme.vbox(10); Kit.grow(b, true, true); h.add_child(b); b.add_child(Kit.section("Wants attention")); _faults = UITheme.vbox(6); b.add_child(UITheme.fit(_faults, 640.0))
func _fill_first() -> void:
	var rows := Forecast.base(_s)
	if not _same("first", str(rows.map(func(x: Dictionary) -> String: return "%s%s%s" % [x.id, x.label, x.advice]))):
		UITheme.clear(_lines)
		for x: Dictionary in rows:
			var p := UITheme.block(12.0); _lines.add_child(p); var h := UITheme.hbox(18); p.add_child(h); h.add_child(Pilot.make(38.0))
			var v := UITheme.vbox(0); v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(Kit.grow(v)); v.add_child(UITheme.label(x.label, "head", 28)); v.add_child(UITheme.text(x.advice))
			var t := Tube.make("", 6.0); t.custom_minimum_size = Vector2(190, 58); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(t); var l := UITheme.label("", "mono_bold", 28, UITheme.TUBE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t.body.add_child(l); t.body.alignment = BoxContainer.ALIGNMENT_CENTER
		if _s.kind == "base" and not _s.compartments.is_empty() and not Game.creative and not rows.is_empty(): _good_for_now(rows)
		if rows.is_empty(): _calm(_lines, "Nothing runs out within three days.", "Air, water, food and power all keep up.")
	for i in rows.size():
		var h := _lines.get_child(i).get_child(0); h.get_child(0).put(int(rows[i].level)); var l: Label = h.get_child(2).body.get_child(1)
		Kit.put(l, "now" if rows[i].eta < 1.0 else Fmt.time(rows[i].eta), Tube.tone(rows[i].level))
## What a base lives on and that keeps up, so a short list reads as good news and not as a hole.
func _good_for_now(rows: Array) -> void:
	var fine := LIVES_ON.filter(func(e: Array) -> bool: return not rows.any(func(x: Dictionary) -> bool: return x.id == e[0]) and (e[0] != "battery" or Forecast.power(_s).stored_max > 0.0))
	if fine.is_empty(): return
	var p := UITheme.block(14.0); _lines.add_child(p); var v := UITheme.vbox(8); p.add_child(v); v.add_child(UITheme.label("Good for three days or more", "head", 24)); var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 26); f.add_theme_constant_override("v_separation", 8); v.add_child(f)
	for e: Array in fine: var h := UITheme.hbox(10); f.add_child(h); h.add_child(Pilot.make(22.0, 0)); h.add_child(UITheme.label(e[1]))
## A green lamp and a sentence, where an empty list would look broken.
func _calm(to: Container, title: String, text: String) -> void:
	var p := UITheme.block(16.0); to.add_child(p); var h := UITheme.hbox(18); p.add_child(h); h.add_child(Pilot.make(38.0, 0)); var v := UITheme.vbox(0); h.add_child(Kit.grow(v)); v.add_child(UITheme.text(title, 24, UITheme.INK, "head"))
	if text != "": v.add_child(UITheme.text(text, 18, UITheme.INK_DIM))
func _fill_faults() -> void:
	var fs: Array = _src.call("faults")
	if _same("faults", str(fs.map(func(f: Dictionary) -> String: return "%d%s" % [(f.device as Device).uid, f.text]))): return
	UITheme.clear(_faults)
	for f: Dictionary in fs:
		var d: Device = f.device; var p := UITheme.block(8.0); _faults.add_child(p); var h := UITheme.hbox(12); p.add_child(h); h.add_child(IconView.make("device", d.def_id, 50))
		var v := UITheme.vbox(0); v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(Kit.grow(v)); v.add_child(UITheme.text(f.name, 18, UITheme.INK, "bold")); v.add_child(UITheme.text(f.text, 18, UITheme.INK_WARN))
		if root.has_method("open_device"): var b := UITheme.button("Work it from here", func() -> void: root.open_device(d)); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	if fs.is_empty(): _calm(_faults, "Every machine is doing its job.", "")

# ------------------------------------------------------------------------------------------------- page two
func _build_power() -> void:
	var v := UITheme.vbox(10); _body.add_child(v); var h := UITheme.hbox(18); v.add_child(h)
	_made = Gauge.make("Made", 0.0, 1.0, "kW", 176.0); _used = Gauge.make("Used", 0.0, 1.0, "kW", 176.0); _charge = Gauge.make("Stored", 0.0, 100.0, "%", 176.0); _charge.bands = [[0.0, 15.0, 2], [15.0, 30.0, 1]]
	h.add_child(_made); h.add_child(_used); h.add_child(_charge); _until = Tube.make("", 12.0); _until.custom_minimum_size = Vector2(292, 0); _until.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(_until)
	_graph = PowerGraph.new(); _graph.custom_minimum_size.y = 200; var glass := PanelContainer.new(); glass.add_theme_stylebox_override("panel", UITheme.well_box(UITheme.BG, 12.0, 10.0)); glass.add_child(_graph); h.add_child(Kit.grow(glass))
	_makers = HFlowContainer.new(); _makers.add_theme_constant_override("h_separation", 26); _makers.add_theme_constant_override("v_separation", 4); v.add_child(_makers)
	var cols := UITheme.hbox(16); Kit.grow(cols, true, true); v.add_child(cols)
	for s: Array in SHELVES:
		var p := UITheme.block(12.0); Kit.grow(p, true, true); cols.add_child(p); var c := UITheme.vbox(5); p.add_child(c); c.add_child(UITheme.heading(s[0])); c.add_child(UITheme.label(s[1], "body", 18, UITheme.INK_DIM)); c.add_child(UITheme.rule())
		var list := UITheme.vbox(3); c.add_child(UITheme.fit(list, 412.0)); _shelf.append(list)
func _fill_power() -> void:
	var p := Forecast.power(_s); var top := PowerGraph.nice(maxf(maxf(p.made, p.used) * 1.15, 400.0)) / 1000.0
	for g: Array in [[_made, p.made], [_used, p.used]]: g[0].scale_to(0.0, top, []); g[0].put(float(g[1]) / 1000.0)
	var full: float = 0.0 if p.stored_max <= 0.0 else 100.0 * p.stored / p.stored_max; _charge.put(full)
	var steady: bool = is_inf(p.eta) or absf(p.eta) > Forecast.HORIZON
	var spare: float = p.made - p.used; var w := Fmt.watts(absf(spare)).split(" ")
	_until.lines([["To spare" if spare >= 0.0 else "Short by", w[0], w[1], 0 if spare >= 0.0 else 1],
		["Battery", "none", "", 1] if p.stored_max <= 0.0 else (["Battery", "full" if full > 97.0 else "lasts for days", ""] if steady else (["Full in", Fmt.time(p.eta), ""] if p.eta > 0.0 else ["Flat in", Fmt.time(-p.eta), "", 2 if p.eta > -180.0 else 1]))])
	if not _same("makers", str(p.makers.map(func(m: Dictionary) -> int: return m.device.uid))):
		UITheme.clear(_makers)
		for m: Dictionary in p.makers:
			var h := UITheme.hbox(9); _makers.add_child(h); h.add_child(IconView.make("device", m.device.def_id, 44)); h.add_child(UITheme.label(m.device.display_name())); h.add_child(UITheme.label("", "bold", 18))
		if p.makers.is_empty(): _makers.add_child(UITheme.label("Nothing makes power yet. A tidal turbine outside is a good start.", "body", 18, UITheme.INK_WARN))
	for i in p.makers.size(): Kit.put(_makers.get_child(i).get_child(2), Fmt.watts(p.makers[i].w), UITheme.INK if p.makers[i].w > 1.0 else UITheme.INK_WARN)
	var by := {}; var order: Array = []                    # six lamps are one line, unless somebody gave one a name
	for u: Dictionary in p.users:
		var d: Device = u.device; var k := "%d/%s" % [d.priority, d.def_id if d.label == "" else str(d.uid)]
		if not by.has(k): by[k] = {"key": k, "devices": [], "shelf": clampi(d.priority, 0, 2), "w": 0.0, "shed": false}; order.append(by[k])
		by[k].devices.append(d); by[k].w += u.w; by[k].shed = by[k].shed or u.shed
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.key < b.key)
	if not _same("users", str(order.map(func(o: Dictionary) -> String: return "%s %d" % [o.key, o.devices.size()]))):
		_users.clear()
		for l in _shelf: UITheme.clear(l)
		for o: Dictionary in order: _users.append(_user_row(o))
		for i in 3: if _shelf[i].get_child_count() == 0: _shelf[i].add_child(UITheme.text("Empty shelf.", 18, UITheme.INK_DIM))
	for i in order.size():
		var on: bool = order[i].devices.any(func(d: Device) -> bool: return d.on); _users[i][0].put(1 if order[i].shed else (0 if order[i].w > 0.0 else -1))
		Kit.put(_users[i][1], "Waiting for power" if order[i].shed else (Fmt.watts(order[i].w) if order[i].w > 0.0 else ("Resting" if on else "Off")), UITheme.INK_WARN if order[i].shed else UITheme.INK_DIM)
	_graph.data = (Recorder.it.power.get(_s.uid, PackedFloat32Array()) if Recorder.it else PackedFloat32Array()); _graph.queue_redraw()
func _user_row(o: Dictionary) -> Array:
	var d: Device = o.devices[0]; var n: int = o.devices.size(); var h := UITheme.hbox(9); _shelf[o.shelf].add_child(h); var lamp := Pilot.make(24.0); h.add_child(Kit.pad(1)); h.add_child(lamp); h.add_child(IconView.make("device", d.def_id, 46))
	var v := UITheme.vbox(-2); v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(Kit.grow(v)); var name_ := UITheme.label(d.display_name() + (" × %d" % n if n > 1 else ""), "body", 18); name_.clip_text = true; name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; name_.tooltip_text = name_.text; v.add_child(name_); var w := UITheme.label("", "body", 18, UITheme.INK_DIM); v.add_child(w)
	for to: int in [o.shelf - 1, o.shelf + 1]:
		var b := UITheme.button("", _move.bind(o.devices, to), "normal", "To %s" % String(SHELVES[to][0]).to_lower() if to in [0, 1, 2] else ""); b.custom_minimum_size = Vector2(38, 38); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.disabled = not to in [0, 1, 2]; h.add_child(b); b.add_child(Arrow.new(1.0 if to > o.shelf else -1.0))
	return [lamp, w, o.devices]
func _move(devices: Array, shelf: int) -> void:
	for d: Device in devices: d.priority = shelf
	Sfx.play("relay"); Forecast.clear(); _refresh()
class Arrow extends Control:
	var dir := 1.0
	func _init(d: float) -> void: dir = d; mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void: var c := size * 0.5 + Vector2(0, -1); draw_colored_polygon(PackedVector2Array([c + Vector2(6 * dir, 0), c + Vector2(-5 * dir, -7), c + Vector2(-5 * dir, 7)]), Color(UITheme.INK, 0.25 if (get_parent() as Button).disabled else 1.0))

# ------------------------------------------------------------------------------------------------- rooms
func _build_rooms() -> void:
	var v := UITheme.vbox(8); _body.add_child(v); var t := UITheme.hbox(8); v.add_child(t); t.add_child(Kit.pad(28))
	for c: Array in [["Room", "name"], ["Pressure", "p"], ["O2 kPa", "gas"], ["CO2 kPa", "gas"], ["N2 kPa", "gas"], ["He kPa", "gas"], ["Heat", "t"], ["Water", "water"]]: t.add_child(Kit.cell(c[0], W[c[1]], "body", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_LEFT if c[1] == "name" else HORIZONTAL_ALIGNMENT_RIGHT))
	t.add_child(Kit.pad(16)); t.add_child(Kit.grow(UITheme.label("The air says", "body", 18, UITheme.INK_DIM))); v.add_child(UITheme.rule())
	_rooms = UITheme.vbox(5); v.add_child(UITheme.fit(_rooms, 600.0)); v.add_child(UITheme.label("Click a name to change it.", "body", 18, UITheme.INK_DIM))
func _fill_rooms() -> void:
	var rooms: Array = _src.call("rooms")
	if not _same("rooms", str(rooms.map(func(x: Dictionary) -> int: return (x.room as Object).get_instance_id()))):
		UITheme.clear(_rooms); _room_rows.clear()
		for x: Dictionary in rooms:
			var h := UITheme.hbox(8); _rooms.add_child(h); var lamp := Pilot.make(28.0); h.add_child(lamp)
			var n := LineEdit.new(); n.text = x.name; n.flat = true; n.custom_minimum_size.x = W.name; n.max_length = 24; n.tooltip_text = "Click to rename"; for c: String in ["font_color", "caret_color"]: n.add_theme_color_override(c, UITheme.INK)
			n.add_theme_stylebox_override("normal", UITheme.box2(Color.TRANSPARENT, Color.TRANSPARENT, 0, 4, 4)); h.add_child(n)
			var room: Compartment = x.room
			var take := func(_v := "") -> void: if n.text.strip_edges() != "": room.name = n.text.strip_edges()
			n.text_submitted.connect(func(_v: String) -> void: take.call(); n.release_focus()); n.focus_exited.connect(take)
			var cells: Array = [lamp, n]
			for k: String in ["p", "gas", "gas", "gas", "gas", "t", "water"]: var l := Kit.cell("", W[k], "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT); h.add_child(l); cells.append(l)
			h.add_child(Kit.pad(16)); var say := UITheme.label("", "body", 16); say.clip_text = true; say.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(Kit.grow(say)); cells.append(say); _room_rows[room] = cells
		if rooms.is_empty(): _calm(_rooms, "No sealed room yet.", "Close all six faces of a cell with plates and it appears here.")
	for x: Dictionary in rooms:
		var c: Array = _room_rows[x.room]; var wet: bool = (x.room as Compartment).flooded(); c[0].put(int(x.level))
		Kit.put(c[2], Fmt.bar(x.pressure))
		for i in 4: Kit.put(c[3 + i], "-" if wet else _pp([x.o2, x.co2, x.n2, x.he][i]), _gas_color(i, [x.o2, x.co2, x.n2, x.he][i]) if not wet else UITheme.INK_DIM)
		Kit.put(c[7], Fmt.temp(x.temp), UITheme.INK_WARN if x.temp < 278.0 or x.temp > 311.0 else UITheme.INK); Kit.put(c[8], "full" if wet else ("dry" if x.water < 0.005 else Fmt.litres(x.water)), UITheme.INK_DIM if x.water < 0.005 else UITheme.INK_WARN)
		Kit.put(c[9], x.verdict, UITheme.ink_level(int(x.level), UITheme.INK_DIM))
static func _pp(v: float) -> String: return "%.2f" % v if v < 10.0 else ("%.1f" % v if v < 100.0 else "%d" % int(v))
static func _gas_color(i: int, v: float) -> Color:
	match i:
		0: return UITheme.ink_level(2 if v < 12.0 or v > 140.0 else (1 if v < 16.0 or v > 50.0 else 0))
		1: return UITheme.ink_level(2 if v >= 4.0 else (1 if v >= 1.0 else 0))
		2: return UITheme.ink_level(2 if v > 470.0 else (1 if v > 320.0 else 0))
	return UITheme.INK_DIM if v < 0.01 else UITheme.INK

# ------------------------------------------------------------------------------------------------- tanks and circuits
func _build_tanks() -> void:
	var h := UITheme.hbox(28); _body.add_child(h)
	var a := UITheme.vbox(8); Kit.grow(a, true, true); h.add_child(a); a.add_child(Kit.section("In stock")); _stock = UITheme.vbox(10); a.add_child(_stock); a.add_child(Kit.section("Circuits", 26, 14)); _circuits = UITheme.vbox(8); a.add_child(UITheme.fit(_circuits, 280.0))
	var b := UITheme.vbox(8); Kit.grow(b, true, true); h.add_child(b); b.add_child(Kit.section("Tanks")); _tanks = UITheme.vbox(10); b.add_child(UITheme.fit(_tanks, 600.0))
func _fill_circuits() -> void:
	var cs: Array = _src.call("circuits"); var w := 190.0
	if not _same("circuits", str(cs.size())):
		UITheme.clear(_circuits)
		for c in cs:
			var h := UITheme.hbox(10); _circuits.add_child(h); h.add_child(Pilot.make(24.0)); h.add_child(Kit.cell("", 104, "body", 18)); h.add_child(Kit.cell("", w, "mono", 18)); h.add_child(Kit.grow(Kit.cell("", 0, "body", 18, UITheme.INK_DIM)))
		if cs.is_empty(): _circuits.add_child(UITheme.text("Nothing is wired to anything yet.", 18, UITheme.INK_DIM))
	for i in cs.size():
		var c: Dictionary = cs[i]; var h := _circuits.get_child(i); var short_: bool = c.satisfaction < 0.98
		h.get_child(0).put(2 if short_ else (1 if c.overload else 0))
		Kit.put(h.get_child(1), c.name); Kit.put(h.get_child(2), "%s of %s" % [Fmt.watts(c.supply), Fmt.watts(c.demand)])
		var t := ""
		if c.overload: t = "The cable is at its limit"
		elif short_: t = "Only %d%% of what is wanted" % int(c.satisfaction * 100.0)
		elif c.stored_max <= 0.0: t = "No battery" if c.demand > 0.0 else "Idle"
		else: t = "Battery %d%%" % int(100.0 * c.stored / c.stored_max) + (", empty in %s" % Fmt.time(c.eta) if c.battery > 1.0 else (", full in %s" % Fmt.time(c.eta) if c.battery < -1.0 and c.eta < 36000.0 else ""))
		Kit.put(h.get_child(3), t, UITheme.INK_WARN if short_ or c.overload or c.battery > 1.0 and c.eta < 180.0 else UITheme.INK_DIM)

func _fill_stock() -> void:
	var tanks: Array = _src.call("tanks"); var mol := PackedFloat64Array(); mol.resize(Defs.GAS_COUNT); var water := 0.0; var cap := 0.0; var seen := {}
	for t: Dictionary in tanks:
		var n: Net = (t.device as Device).net(int((t.device as Device).def.get("volume_port", 0)))
		if n == null or seen.has(n): continue
		seen[n] = true
		if n.type == Defs.NET_GAS: for i in Defs.GAS_COUNT: mol[i] += n.mix.n[i]
		else: water += n.water; cap += n.volume
	var top := maxf(200.0, maxf(mol[0], maxf(mol[1], maxf(mol[3], mol[4]))))
	if not _same("stock", str(tanks.map(func(t: Dictionary) -> int: return (t.device as Device).uid))):
		UITheme.clear(_stock); UITheme.clear(_tanks)
		for i in 5: _stock.add_child(_bar_row())
		for t in tanks: _tanks.add_child(_bar_row())
		if tanks.is_empty(): _tanks.add_child(UITheme.text("No tank yet. One keeps the oxygen you make for a bad day.", 18, UITheme.INK_DIM))
	var need := Physiology.REST_O2 * 1.6 * Game.need_scale(); var rows := [[0, "Oxygen", "%s for one person" % _hours(mol[0] / need)], [1, "Nitrogen", ""], [3, "Helium", ""], [4, "Hydrogen", "burns, and feeds fuel cells"]]
	for i in 4: _set_bar(_stock.get_child(i), rows[i][1], mol[rows[i][0]] / top, "%d mol" % int(mol[rows[i][0]]), rows[i][2] if mol[rows[i][0]] > 0.5 else "none in tanks", Defs.GAS_COLORS[rows[i][0]])
	_set_bar(_stock.get_child(4), "Fresh water", water / cap if cap > 0.0 else 0.0, "%d L" % int(water * 1000.0), "" if cap > 0.0 else "no tank", UITheme.NET_COLORS.water)
	for i in tanks.size():
		var t: Dictionary = tanks[i]; _set_bar(_tanks.get_child(i), t.name, t.fill, Fmt.bar(t.pressure) if t.type == Defs.NET_GAS else "%d%%" % int(float(t.fill) * 100.0), t.text, UITheme.ACCENT)
static func _hours(s: float) -> String: return "%d min" % int(s / 60.0) if s < 5400.0 else "%.1f h" % (s / 3600.0)
func _bar_row() -> Control:
	var h := UITheme.hbox(10); h.add_child(Kit.cell("", 170, "body", 18)); var b := ProgressBar.new(); b.show_percentage = false; b.custom_minimum_size = Vector2(170, 16); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.max_value = 1.0; b.step = 0.0; h.add_child(b)
	h.add_child(Kit.cell("", 100, "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT)); h.add_child(Kit.grow(Kit.cell("", 0, "body", 18, UITheme.INK_DIM)))
	return h
func _set_bar(h: Node, name_: String, fill: float, value: String, text: String, color: Color) -> void:
	Kit.put(h.get_child(0), name_); var b: ProgressBar = h.get_child(1); b.value = fill
	if b.get_meta("c", Color.BLACK) != color: b.set_meta("c", color); b.add_theme_stylebox_override("fill", UITheme.box(color, color, 0, 2, 0))
	Kit.put(h.get_child(2), value); Kit.put(h.get_child(3), text, UITheme.INK_DIM)

## Made and wanted watts over the last twenty minutes, battery charge in a strip of its own below. One scale per plot.
class PowerGraph extends Control:
	var data := PackedFloat32Array()
	const MADE := Color("eab13c")
	const WANT := Color("e6e3d6")
	const CHARGE := Color("7fc98f")
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_PASS; mouse_exited.connect(queue_redraw)
	func _gui_input(e: InputEvent) -> void: if e is InputEventMouseMotion: queue_redraw()
	static func nice(v: float) -> float:                    ## next round number for the top of the scale
		var p := pow(10.0, floorf(log(maxf(v, 1.0)) / log(10.0)))
		for k in [1.0, 2.0, 5.0, 10.0]: if v <= k * p: return k * p
		return 10.0 * p
	func _draw() -> void:
		var f := UITheme.font("mono"); var b := UITheme.font("body"); var n := data.size() / 3; var right := 80.0
		var a := Rect2(0, 26, size.x - right, size.y - 26 - 66); var c := Rect2(0, a.end.y + 14, size.x - right, 30)
		var top := 100.0
		for i in n: top = maxf(top, maxf(data[i * 3], data[i * 3 + 1]))
		top = nice(top * 1.04)
		for r: Rect2 in [a, c]: draw_rect(r, UITheme.BG_2)
		for i in 3: var y := a.end.y - a.size.y * i / 2.0; draw_line(Vector2(0, y), Vector2(a.end.x, y), Color(UITheme.LINE, 0.55)); draw_string(f, Vector2(a.end.x + 8, y + (12 if i == 2 else (0 if i == 0 else 5))), Fmt.watts(top * i / 2.0), HORIZONTAL_ALIGNMENT_LEFT, right, 18, UITheme.DIM)
		for i in 5: var x := a.size.x * i / 4.0; draw_line(Vector2(x, a.position.y), Vector2(x, a.end.y), Color(UITheme.LINE, 0.35)); draw_line(Vector2(x, c.position.y), Vector2(x, c.end.y), Color(UITheme.LINE, 0.35))
		draw_string(f, Vector2(0, size.y - 3), "20 min ago", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.DIM); draw_string(f, Vector2(0, size.y - 3), "now", HORIZONTAL_ALIGNMENT_RIGHT, a.size.x, 18, UITheme.DIM)
		var x0 := 0.0                                       # legend, with the values of now or under the mouse
		var pick := n - 1; var m := get_local_mouse_position(); var step := a.size.x / (KEEP - 1)
		var hover := n > 1 and Rect2(Vector2.ZERO, size).has_point(m) and m.x <= a.end.x
		if hover: pick = clampi(n - 1 - roundi((a.end.x - m.x) / step), 0, n - 1)
		for e: Array in [["Made", MADE, 0], ["Wanted", WANT, 1]]:
			draw_line(Vector2(x0, 11), Vector2(x0 + 18, 11), e[1], 3.0); var t := "%s %s" % [e[0], Fmt.watts(data[pick * 3 + int(e[2])]) if n > 0 else "-"]
			draw_string(b, Vector2(x0 + 25, 18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT); x0 += b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 54.0
		if n > 0:
			var q := data[pick * 3 + 2]; draw_line(Vector2(x0, 11), Vector2(x0 + 18, 11), CHARGE, 3.0); draw_string(b, Vector2(x0 + 25, 18), "Battery %d%%" % int(q * 100.0) if q >= 0.0 else "No battery", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT)
			if hover: draw_string(b, Vector2(a.end.x - 120, 18), "%s ago" % Fmt.time((n - 1 - pick) * 3.0), HORIZONTAL_ALIGNMENT_RIGHT, 120, 18, UITheme.DIM)
		draw_string(f, Vector2(c.end.x + 8, c.position.y + 12), "100%", HORIZONTAL_ALIGNMENT_LEFT, right, 18, UITheme.DIM)
		if n < 2: draw_string(b, Vector2(0, a.get_center().y + 6), "Collecting", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 18, UITheme.DIM); return
		var made := PackedVector2Array(); var want := PackedVector2Array(); var charge := PackedVector2Array(); var ix := PackedInt32Array(); var strip := PackedVector2Array()
		for i in n:
			var x := a.end.x - (n - 1 - i) * step
			made.append(Vector2(x, a.end.y - a.size.y * data[i * 3] / top)); want.append(Vector2(x, a.end.y - a.size.y * data[i * 3 + 1] / top))
			var q := maxf(data[i * 3 + 2], 0.0); charge.append(Vector2(x, c.end.y - c.size.y * q)); strip.append(charge[i]); strip.append(Vector2(x, c.end.y))
			if i > 0: ix.append_array([i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), ix, strip, PackedColorArray([Color(CHARGE, 0.2)]))
		draw_polyline(charge, CHARGE, 2.0, true); draw_polyline(made, MADE, 2.0, true); draw_polyline(want, WANT, 2.0, true)
		if hover: var x := made[pick].x; draw_line(Vector2(x, a.position.y), Vector2(x, c.end.y), Color(UITheme.TEXT, 0.5)); draw_circle(made[pick], 4.0, MADE); draw_circle(want[pick], 4.0, WANT)
	const KEEP := 400
