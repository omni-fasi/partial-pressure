extends UIWindow
## The whole station at a glance: rooms, power with twenty minutes of history, gas in stock, and every machine that complains.
## Works for the base and for every submarine. args {device: a console, optional}
const Kit := preload("res://main/menu_kit.gd")
const Recorder := preload("res://main/recorder.gd")
const Reader := preload("res://sim/devices/console.gd")
const W := {"name": 160.0, "p": 92.0, "gas": 62.0, "t": 62.0, "water": 76.0}

var _src: Device                          ## a console that reads any structure; not part of it
var _s: Structure
var _verdict: Label
var _lamp: Control
var _rooms: VBoxContainer
var _room_rows := {}                      ## Compartment -> labels
var _graph: PowerGraph
var _circuits: VBoxContainer
var _stock: VBoxContainer
var _faults: VBoxContainer
var _head := {}
var _t := 0.0
var _sigs := {}

func _init() -> void:
	super(); window_title = "Station console"; min_size = Vector2(1560, 860)

func open(args: Dictionary) -> void:
	var d := args.get("device") as Device
	_src = Reader.new(); _src.def = {}
	_s = d.structure if d and d.structure else Sim.base
	var many := Sim.structures.values().filter(func(x: Structure) -> bool: return x.panels.size() > 0)
	if many.size() > 1:
		add_header(Kit.dropdown(many.map(func(x: Structure) -> String: return x.name), maxi(0, many.find(_s)), func(i: int) -> void: _s = many[i]; _sigs.clear(); _room_rows.clear(); UITheme.clear(_rooms); _refresh(), 220.0))
	var top := UITheme.block(14.0); content.add_child(top); var th := UITheme.hbox(14); top.add_child(th)
	_lamp = Kit.Lamp.new(UITheme.OK, 22.0); th.add_child(_lamp); _verdict = UITheme.label("", "head", 26); th.add_child(Kit.grow(_verdict))
	for f: Array in [["co2", "Highest CO2"], ["o2", "Lowest O2"], ["water", "Water aboard"], ["battery", "Batteries"]]:
		var v := UITheme.vbox(0); v.custom_minimum_size.x = 128; th.add_child(v); v.add_child(UITheme.label(f[1], "body", 15, UITheme.DIM)); var l := UITheme.label("", "mono_bold", 20); v.add_child(l); _head[f[0]] = l
	var h := UITheme.hbox(22); Kit.grow(h, true, true); content.add_child(h)
	var left := UITheme.vbox(10); Kit.grow(left, true, true, 1.42); h.add_child(left)
	left.add_child(Kit.section("Rooms"))
	var t := UITheme.hbox(8); left.add_child(t); t.add_child(Kit.pad(16))
	for c: Array in [["Name", "name"], ["Pressure", "p"], ["O2", "gas"], ["CO2", "gas"], ["N2", "gas"], ["He", "gas"], ["Temp", "t"], ["Water", "water"]]: t.add_child(Kit.cell(c[0], W[c[1]], "body", 15, UITheme.DIM, HORIZONTAL_ALIGNMENT_LEFT if c[1] == "name" else HORIZONTAL_ALIGNMENT_RIGHT))
	t.add_child(Kit.pad(10)); t.add_child(Kit.grow(UITheme.label("Air", "body", 15, UITheme.DIM)))
	_rooms = UITheme.vbox(3); var rs := UITheme.scroll(_rooms); rs.size_flags_stretch_ratio = 1.7; left.add_child(rs)
	left.add_child(Kit.section("Wants attention"))
	_faults = UITheme.vbox(3); left.add_child(UITheme.scroll(_faults))
	var right := UITheme.vbox(10); Kit.grow(right, true, true); h.add_child(right)
	right.add_child(Kit.section("Power"))
	_graph = PowerGraph.new(); _graph.custom_minimum_size.y = 250; right.add_child(_graph)
	_circuits = UITheme.vbox(2); right.add_child(_circuits)
	right.add_child(Kit.section("In stock"))
	_stock = UITheme.vbox(5); right.add_child(UITheme.scroll(_stock))
	_refresh()

func _exit_tree() -> void: if _src: _src.structure = null
func _process(dt: float) -> void:
	_t += dt
	if _t > 0.4: _t = 0.0; _refresh()

func _refresh() -> void:
	if _s == null or not Sim.structures.has(_s.uid): _s = Sim.base; _sigs.clear()
	if _s == null: return
	_src.structure = _s
	var r := {}
	for x: Dictionary in _src.readouts(): r[x.key] = x
	Kit.put(_verdict, "%s. %s" % [_s.name, r.state.value]); var level := maxi(int(r.danger.value), 1 if r.state.warn else 0); _lamp.color = [UITheme.OK, UITheme.WARN, UITheme.BAD][level]
	var none: bool = _s.compartments.is_empty()
	Kit.put(_head.co2, "-" if none else "%.2f kPa" % float(r.co2.value), UITheme.WARN if r.co2.warn else UITheme.TEXT); Kit.put(_head.o2, "-" if none else "%.1f kPa" % float(r.o2.value), UITheme.WARN if r.o2.warn and not none else UITheme.TEXT)
	Kit.put(_head.water, "%d L" % int(r.water.value) if float(r.water.value) < 10000.0 else "%d m³" % int(float(r.water.value) / 1000.0)); Kit.put(_head.battery, "%d%%" % int(r.battery.value) if _any_battery() else "None")
	_fill_rooms(); _fill_circuits(); _fill_stock(); _fill_faults()
	_graph.data = (Recorder.it.power.get(_s.uid, PackedFloat32Array()) if Recorder.it else PackedFloat32Array()); _graph.queue_redraw()
func _any_battery() -> bool: return _s.nets.any(func(n: Net) -> bool: return n.stored_max > 0.0)

## Rebuilds a list only when its shape changed.
func _same(id_: String, sig: String) -> bool:
	if _sigs.get(id_, "?") == sig: return true
	_sigs[id_] = sig
	return false

func _fill_rooms() -> void:
	var rooms: Array = _src.call("rooms")
	if not _same("rooms", str(rooms.map(func(x: Dictionary) -> int: return (x.room as Object).get_instance_id()))):
		UITheme.clear(_rooms); _room_rows.clear()
		for x: Dictionary in rooms:
			var h := UITheme.hbox(8); _rooms.add_child(h); var lamp := Kit.Lamp.new(); h.add_child(lamp)
			var n := LineEdit.new(); n.text = x.name; n.flat = true; n.custom_minimum_size.x = W.name; n.max_length = 24; n.tooltip_text = "Click to rename"; n.add_theme_stylebox_override("normal", UITheme.box2(Color.TRANSPARENT, Color.TRANSPARENT, 0, 4, 4)); h.add_child(n)
			var room: Compartment = x.room
			var take := func(_v := "") -> void: if n.text.strip_edges() != "": room.name = n.text.strip_edges()
			n.text_submitted.connect(func(_v: String) -> void: take.call(); n.release_focus()); n.focus_exited.connect(take)
			var cells: Array = [lamp, n]
			for k: String in ["p", "gas", "gas", "gas", "gas", "t", "water"]: var l := Kit.cell("", W[k], "mono", 16, UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT); h.add_child(l); cells.append(l)
			h.add_child(Kit.pad(10)); var say := UITheme.label("", "body", 16); say.clip_text = true; say.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(Kit.grow(say)); cells.append(say); _room_rows[room] = cells
		if rooms.is_empty(): _rooms.add_child(UITheme.text("No sealed room yet. Close six faces of a cell and it appears here.", 16, UITheme.DIM))
	for x: Dictionary in rooms:
		var c: Array = _room_rows[x.room]; var wet: bool = (x.room as Compartment).flooded(); c[0].color = [UITheme.OK, UITheme.WARN, UITheme.BAD][int(x.level)]
		Kit.put(c[2], Fmt.bar(x.pressure))
		for i in 4: Kit.put(c[3 + i], "-" if wet else _pp([x.o2, x.co2, x.n2, x.he][i]), _gas_color(i, [x.o2, x.co2, x.n2, x.he][i]) if not wet else UITheme.DIM)
		Kit.put(c[7], Fmt.temp(x.temp), UITheme.WARN if x.temp < 278.0 or x.temp > 311.0 else UITheme.TEXT); Kit.put(c[8], "full" if wet else ("dry" if x.water < 0.005 else Fmt.litres(x.water)), UITheme.DIM if x.water < 0.005 else UITheme.WARN)
		Kit.put(c[9], x.verdict, UITheme.level_color(int(x.level), UITheme.DIM))
static func _pp(v: float) -> String: return "%.2f" % v if v < 10.0 else ("%.1f" % v if v < 100.0 else "%d" % int(v))
static func _gas_color(i: int, v: float) -> Color:
	match i:
		0: return UITheme.level_color(2 if v < 12.0 or v > 140.0 else (1 if v < 16.0 or v > 50.0 else 0))
		1: return UITheme.level_color(2 if v >= 4.0 else (1 if v >= 1.0 else 0))
		2: return UITheme.level_color(2 if v > 470.0 else (1 if v > 320.0 else 0))
	return UITheme.DIM if v < 0.01 else UITheme.TEXT

func _fill_circuits() -> void:
	var cs: Array = _src.call("circuits"); var w := [0.0, 190.0, 80.0]
	if not _same("circuits", str(cs.size())):
		UITheme.clear(_circuits)
		for c in cs:
			var h := UITheme.hbox(10); _circuits.add_child(h); h.add_child(Kit.Lamp.new(UITheme.OK, 14.0)); h.add_child(Kit.cell("", 104, "body", 16)); h.add_child(Kit.cell("", w[1], "mono", 16)); h.add_child(Kit.grow(Kit.cell("", 0, "body", 16, UITheme.DIM)))
		if cs.is_empty(): _circuits.add_child(UITheme.text("Nothing is wired to anything yet.", 16, UITheme.DIM))
	for i in cs.size():
		var c: Dictionary = cs[i]; var h := _circuits.get_child(i); var short_: bool = c.satisfaction < 0.98
		h.get_child(0).color = UITheme.BAD if short_ else (UITheme.WARN if c.overload else UITheme.OK)
		Kit.put(h.get_child(1), c.name); Kit.put(h.get_child(2), "%s of %s" % [Fmt.watts(c.supply), Fmt.watts(c.demand)])
		var t := ""
		if c.overload: t = "More current than the cable can take"
		elif short_: t = "Only %d%% of what is wanted" % int(c.satisfaction * 100.0)
		elif c.stored_max <= 0.0: t = "No battery" if c.demand > 0.0 else "Idle"
		else: t = "Battery %d%%" % int(100.0 * c.stored / c.stored_max) + (", empty in %s" % Fmt.time(c.eta) if c.battery > 1.0 else (", full in %s" % Fmt.time(c.eta) if c.battery < -1.0 and c.eta < 36000.0 else ""))
		Kit.put(h.get_child(3), t, UITheme.WARN if short_ or c.overload or c.battery > 1.0 and c.eta < 180.0 else UITheme.DIM)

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
		UITheme.clear(_stock)
		for i in 5: _stock.add_child(_bar_row())
		if tanks.size() > 0: _stock.add_child(Kit.pad(4))
		for t in tanks: _stock.add_child(_bar_row())
	var need := Physiology.REST_O2 * 1.6 * Game.need_scale(); var rows := [[0, "Oxygen", "%s for one person" % _hours(mol[0] / need)], [1, "Nitrogen", ""], [3, "Helium", ""], [4, "Hydrogen", "burns, and feeds fuel cells"]]
	for i in 4: _set_bar(_stock.get_child(i), rows[i][1], mol[rows[i][0]] / top, "%d mol" % int(mol[rows[i][0]]), rows[i][2] if mol[rows[i][0]] > 0.5 else "none in tanks", Defs.GAS_COLORS[rows[i][0]])
	_set_bar(_stock.get_child(4), "Fresh water", water / cap if cap > 0.0 else 0.0, "%d L" % int(water * 1000.0), "" if cap > 0.0 else "no tank", UITheme.NET_COLORS.water)
	for i in tanks.size():
		var t: Dictionary = tanks[i]; _set_bar(_stock.get_child(6 + i), t.name, t.fill, Fmt.bar(t.pressure) if t.type == Defs.NET_GAS else "%d%%" % int(float(t.fill) * 100.0), t.text, UITheme.DIM)
static func _hours(s: float) -> String: return "%d min" % int(s / 60.0) if s < 5400.0 else "%.1f h" % (s / 3600.0)
func _bar_row() -> Control:
	var h := UITheme.hbox(10); h.add_child(Kit.cell("", 140, "body", 16)); var b := ProgressBar.new(); b.show_percentage = false; b.custom_minimum_size = Vector2(150, 10); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.max_value = 1.0; b.step = 0.0; h.add_child(b)
	h.add_child(Kit.cell("", 100, "mono", 16, UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)); h.add_child(Kit.grow(Kit.cell("", 0, "body", 15, UITheme.DIM)))
	return h
func _set_bar(h: Node, name_: String, fill: float, value: String, text: String, color: Color) -> void:
	Kit.put(h.get_child(0), name_); var b: ProgressBar = h.get_child(1); b.value = fill
	if b.get_meta("c", Color.BLACK) != color: b.set_meta("c", color); b.add_theme_stylebox_override("fill", UITheme.box(color, color, 0, 2, 0))
	Kit.put(h.get_child(2), value); Kit.put(h.get_child(3), text, UITheme.DIM)

func _fill_faults() -> void:
	var fs: Array = _src.call("faults")
	if _same("faults", str(fs.map(func(f: Dictionary) -> String: return "%d%s" % [(f.device as Device).uid, f.text]))): return
	UITheme.clear(_faults)
	for f: Dictionary in fs:
		var d: Device = f.device; var h := UITheme.hbox(10); _faults.add_child(h); h.add_child(Kit.Lamp.new(UITheme.WARN, 14.0)); h.add_child(Kit.cell(f.name, 210, "body", 16)); h.add_child(Kit.grow(Kit.cell(f.text, 0, "body", 16, UITheme.WARN)))
		if root.has_method("open_device"): h.add_child(UITheme.button("Look", func() -> void: root.open_device(d), "quiet"))
	if fs.is_empty(): _faults.add_child(UITheme.text("Every machine is doing its job.", 16, UITheme.DIM))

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
		var f := UITheme.font("mono"); var b := UITheme.font("body"); var n := data.size() / 3; var right := 74.0
		var a := Rect2(0, 26, size.x - right, size.y - 26 - 66); var c := Rect2(0, a.end.y + 14, size.x - right, 30)
		var top := 100.0
		for i in n: top = maxf(top, maxf(data[i * 3], data[i * 3 + 1]))
		top = nice(top * 1.04)
		for r: Rect2 in [a, c]: draw_rect(r, UITheme.BG_2)
		for i in 3: var y := a.end.y - a.size.y * i / 2.0; draw_line(Vector2(0, y), Vector2(a.end.x, y), Color(UITheme.LINE, 0.55)); draw_string(f, Vector2(a.end.x + 8, y + (12 if i == 2 else (0 if i == 0 else 5))), Fmt.watts(top * i / 2.0), HORIZONTAL_ALIGNMENT_LEFT, right, 15, UITheme.DIM)
		for i in 5: var x := a.size.x * i / 4.0; draw_line(Vector2(x, a.position.y), Vector2(x, a.end.y), Color(UITheme.LINE, 0.35)); draw_line(Vector2(x, c.position.y), Vector2(x, c.end.y), Color(UITheme.LINE, 0.35))
		draw_string(f, Vector2(0, size.y - 3), "20 min ago", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM); draw_string(f, Vector2(0, size.y - 3), "now", HORIZONTAL_ALIGNMENT_RIGHT, a.size.x, 15, UITheme.DIM)
		var x0 := 0.0                                       # legend, with the values of now or under the mouse
		var pick := n - 1; var m := get_local_mouse_position(); var step := a.size.x / (KEEP - 1)
		var hover := n > 1 and Rect2(Vector2.ZERO, size).has_point(m) and m.x <= a.end.x
		if hover: pick = clampi(n - 1 - roundi((a.end.x - m.x) / step), 0, n - 1)
		for e: Array in [["Made", MADE, 0], ["Wanted", WANT, 1]]:
			draw_line(Vector2(x0, 11), Vector2(x0 + 18, 11), e[1], 3.0); var t := "%s %s" % [e[0], Fmt.watts(data[pick * 3 + int(e[2])]) if n > 0 else "-"]
			draw_string(b, Vector2(x0 + 25, 17), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT); x0 += b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 54.0
		if n > 0:
			var q := data[pick * 3 + 2]; draw_line(Vector2(x0, 11), Vector2(x0 + 18, 11), CHARGE, 3.0); draw_string(b, Vector2(x0 + 25, 17), "Battery %d%%" % int(q * 100.0) if q >= 0.0 else "No battery", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT)
			if hover: draw_string(b, Vector2(a.end.x - 120, 17), "%s ago" % Fmt.time((n - 1 - pick) * 3.0), HORIZONTAL_ALIGNMENT_RIGHT, 120, 15, UITheme.DIM)
		draw_string(f, Vector2(c.end.x + 8, c.position.y + 12), "100%", HORIZONTAL_ALIGNMENT_LEFT, right, 15, UITheme.DIM)
		if n < 2: draw_string(b, Vector2(0, a.get_center().y + 6), "Collecting", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 16, UITheme.DIM); return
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
