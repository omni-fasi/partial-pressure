extends UIWindow
## The parts list of the builder. Choosing a part puts it in the builder and closes the list.
## Counts the pockets and every locker of the base the diver stands in. Machines that are put together by hand list their frame and parts.
## Parts whose blueprint has not been found stay on the list, greyed and marked, with a line on where such plans are found.
const Show := preload("res://ui/widgets/show.gd")
const Kit := preload("res://ui/widgets/kit.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const CostRow := preload("res://ui/widgets/cost_row.gd")
const CostLine := preload("res://ui/widgets/cost_line.gd")
const Progress := preload("res://data/items/progress.gd")
const LINE_ITEM := {"power": "copper_wire", "data": "copper_wire", "gas": "pipe", "water": "pipe"}
const LINE_DESC := {"power": "Joins machines into one circuit. Carries %s before it burns.", "gas": "Joins gas ports. Holds %s before it bursts.", "water": "Joins water ports.", "data": "Lets controllers read and switch machines."}
## [id, title, key]
const TABS := [["sets", "Ready-made", "R"], ["fav", "Favourites", "1"], ["hull", "Hull", "2"], ["power", "Power", "3"], ["gas", "Air and gas", "4"], ["water", "Water and heat", "5"], ["living", "Living", "6"], ["industry", "Making things", "7"], ["control", "Control", "8"],
	["submarine", "Submarine", "9"], ["lines", "Pipes and cables", "0"], ["decor", "Furnishings", "D"], ["remove", "Take apart", "X"]]
const MOUNTS := {"floor": "Stands on a floor", "wall": "Hangs on a wall", "ceiling": "Hangs from a ceiling", "seabed": "Stands on the seabed", "any": "Goes anywhere"}
static var _tab := "hull"                  ## remembered between openings

var _parts: Array[Dictionary] = []         ## {kind, id, tier, name, desc, cat, cost, key, locked}
var _tabs := {}
var _search: LineEdit
var _head: Label
var _grid: HFlowContainer
var _cards: Array[Control] = []
var _detail: VBoxContainer
var _cost: Control
var _shown := {}
var _stock := {}                           ## item -> count, pockets and stores together
var _acts: HBoxContainer
var _fits: Array = []                      ## [label, part type, how many] for the parts rows
var _tick := 0.0

func _init() -> void: super(); window_title = "Build"; min_size = Vector2(1600, 0); tall = 910.0; toggle_action = "build_menu"

func open(args: Dictionary) -> void:
	Progress.ensure_locks(); _count(); _collect()
	if args.has("tab"): _tab = args.tab
	_search = LineEdit.new(); _search.placeholder_text = "Search   /"; _search.clear_button_enabled = true; _search.custom_minimum_size.x = 320; add_header(_search)
	_search.text_changed.connect(func(_t: String) -> void: _fill()); _search.text_submitted.connect(func(_t: String) -> void: if _cards.size() > 0: _choose(_cards[0].part))
	var cols := UITheme.hbox(18); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(cols)
	var side := UITheme.vbox(3); side.custom_minimum_size.x = 224; cols.add_child(side)
	for t: Array in TABS:
		var b := Tab.new(); b.setup(t[1], t[2]); b.pressed.connect(func() -> void: _go(t[0]); Sfx.play("ui_click")); side.add_child(b); _tabs[t[0]] = b
	var mid := UITheme.vbox(10); mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(mid)
	_head = UITheme.heading(""); mid.add_child(_head); _grid = HFlowContainer.new(); _grid.add_theme_constant_override("h_separation", 10); _grid.add_theme_constant_override("v_separation", 10); mid.add_child(UITheme.fit(_grid, 786.0))
	var block := UITheme.block(18.0); block.custom_minimum_size.x = 396; cols.add_child(block); var bv := UITheme.vbox(8); block.add_child(bv)
	_detail = UITheme.vbox(10); _detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bv.add_child(UITheme.fit(_detail, 730.0)); bv.add_child(Kit.grow(Kit.pad(1), false, true)); _acts = UITheme.hbox(8); bv.add_child(_acts)
	_go(_tab)

func _collect() -> void:
	for id: String in Registry.panels: var p: Dictionary = Registry.panels[id]; _add("panel", id, 0, p.name, p.desc, "hull", p.cost)
	for id: String in Registry.devices: var d: Dictionary = Registry.devices[id]; _add("device", id, 0, d.name, d.desc, d.cat, _bill(id))
	for t: String in ["power", "gas", "water", "data"]:
		for k in Line.TIERS[t].size():
			var l: Dictionary = Line.TIERS[t][k]; var desc: String = LINE_DESC[t]
			if desc.contains("%s"): desc = desc % (Fmt.watts(l.cap) if t == "power" else Fmt.bar(l.cap))
			_add("line", t, k, l.name, desc, "lines", {LINE_ITEM[t]: l.cost})
	for id: String in Sets.NAMES: _add("set", id, 0, Sets.title(id), Sets.ABOUT[id], "sets", Sets.cost(id))
	_add("remove", "", 0, "Take apart", "Point at a plate, a machine or a pipe and it comes apart. Everything it cost comes back.", "remove", {})
func _add(kind: String, id_: String, tier: int, name_: String, desc: String, cat: String, cost: Dictionary) -> void:
	var locked := (kind == "panel" or kind == "device") and not Game.knows(id_)
	_parts.append({"kind": kind, "id": id_, "tier": tier, "name": name_, "desc": desc, "cat": cat, "cost": cost, "key": "%s/%s/%d" % [kind, id_, tier], "locked": locked})

## What the first click takes: the frame and the parts by name, or all of it in raw material when machines are built whole.
static func _bill(id_: String) -> Dictionary:
	if Assembly.quick() or not Assembly.is_assembly(id_): return Assembly.full_cost(id_)
	var c := Assembly.frame_cost(id_)
	for t: String in Assembly.slots(id_): var item := Assembly.standard(t); c[item] = int(c.get(item, 0)) + 1
	return c

static func _saved(what: String) -> Array:
	if not Game.flags.has(what): Game.flags[what] = []
	return Game.flags[what]

func _go(tab: String) -> void:
	if tab == "remove" and _tab_is_on(): _tab = "hull"; _choose(_parts[-1]); return
	_tab = tab
	if _search.text != "": _search.text = ""
	_fill()
	if not _search.has_focus() and _cards.size() > 0: _cards[0].grab_focus()
func _tab_is_on() -> bool: return is_inside_tree()

func _fill() -> void:
	var t := _search.text.strip_edges().to_lower(); UITheme.clear(_grid); _cards.clear(); var list: Array[Dictionary] = []
	for k: String in _tabs: _tabs[k].set_on(k == _tab and t == "")
	if t != "":
		_head.text = "Search"
		for pass_ in 2:                                       # names first, then descriptions
			for p in _parts:
				if (p.name as String).to_lower().contains(t) == (pass_ == 0) and (pass_ == 0 or (p.desc as String).to_lower().contains(t)): list.append(p)
	elif _tab == "fav":
		_head.text = "Favourites and what you built last"; var keys := _saved("ui_fav") + _saved("ui_recent").filter(func(k: String) -> bool: return not _saved("ui_fav").has(k))
		for k: String in keys:
			for p in _parts:
				if p.key == k: list.append(p)
	else:
		for e: Array in TABS: if e[0] == _tab: _head.text = e[1]
		for p in _parts: if p.cat == _tab: list.append(p)
	if _tab != "fav" or t != "":                               # what you can build first, then what waits for a blueprint
		var can: Array[Dictionary] = []; var shut: Array[Dictionary] = []
		for p in list: (shut if p.locked else can).append(p)
		can.append_array(shut); list = can
	for p in list:
		var c := PartCard.new(); c.setup(p, _saved("ui_fav").has(p.key)); _grid.add_child(c); _cards.append(c)
		c.chosen.connect(func() -> void: _choose(p)); c.looked.connect(func() -> void: _show(p)); c.starred.connect(func() -> void: _star(p))
	if list.is_empty(): _grid.add_child(UITheme.label("Nothing here yet. Press F over a part to keep it here." if _tab == "fav" and t == "" else "No part is called that.", "body", 17, UITheme.INK_DIM)); _show({})
	else: _show(list[0])
	_afford()

## Once per half second for the whole page; the cards only look it up.
func _count() -> void:
	_stock.clear(); var p := Game.player
	if p == null or not "inventory" in p: return
	var all: Array[Inventory] = [p.inventory]
	if p is Node3D and (p as Node3D).is_inside_tree(): all.append_array(Stores.near((p as Node3D).global_position))
	for v in all:
		for s in v.slots:
			if not s.is_empty(): _stock[s.id] = int(_stock.get(s.id, 0)) + int(s.count)
func _have(id_: String) -> int: return _stock.get(id_, 0)
func _short(cost: Dictionary) -> Dictionary:
	var out := {}
	if not Game.creative:
		for i: String in cost: if _have(i) < int(cost[i]): out[i] = true
	return out
## A frame can go up while its parts are still missing: only material keeps a card from being ready.
func _afford() -> void:
	for c in _cards: var short := _short(c.part.cost); c.set_ready(not c.part.locked and not short.keys().any(func(i: String) -> bool: return Assembly.part_type(i) == ""), short)
func _process(dt: float) -> void:
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5; _count(); _afford(); _amounts()

func _choose(p: Dictionary) -> void:
	if p.get("locked", false):
		Sfx.play("ui_error"); _show(p)
		if root and root.has_method("toast"): root.toast(Progress.lock_line(p.id), "warn")
		return
	var b := Game.sys("builder")
	var r := _saved("ui_recent"); r.erase(p.key); r.push_front(p.key)
	if r.size() > 10: r.resize(10)
	close()
	if b and b.has_method("select"): b.select(p.kind, p.id, p.tier); Sfx.play("ui_good")
	elif root: root.toast("The builder is not here.", "warn")
func _star(p: Dictionary) -> void:
	var f := _saved("ui_fav"); var on := not f.has(p.key)
	if on: f.append(p.key)
	else: f.erase(p.key)
	Sfx.play("ui_click")
	for c in _cards: if c.part.key == p.key: c.fav = on; c.queue_redraw()
	if _tab == "fav" and _search.text == "": _fill()
	elif _shown.get("key", "") == p.key: _shown = {}; _show(p)

func _show(p: Dictionary) -> void:
	if p.get("key", "") == _shown.get("key", "-"): return
	_shown = p; UITheme.clear(_detail); UITheme.clear(_acts); _cost = null; _fits.clear()
	if p.is_empty(): return
	var top := UITheme.hbox(0); _detail.add_child(top); top.add_child(UITheme.gap())
	if p.kind == "remove": top.add_child(Glyph.make("remove", 120, UITheme.ACCENT))
	else: top.add_child(IconView.make(p.kind, p.id, 168))
	top.add_child(UITheme.gap()); _detail.add_child(UITheme.text(p.name, 28, UITheme.INK, "head")); _detail.add_child(UITheme.text(p.desc))
	if p.get("locked", false):
		var lock := UITheme.block(12.0, Color(UITheme.INK_WARN, 0.10)); _detail.add_child(lock); var lv := UITheme.vbox(6); lock.add_child(lv)
		var lh := UITheme.hbox(10); lv.add_child(lh); lh.add_child(Glyph.make("lock", 20, UITheme.INK_WARN)); lh.add_child(UITheme.label("Blueprint not found", "head", 22, UITheme.INK_WARN))
		lv.add_child(UITheme.text(Progress.hint_for(p.id), 18, UITheme.INK))
	var by_hand: bool = p.kind == "device" and Assembly.is_assembly(p.id)
	if not p.cost.is_empty():
		_detail.add_child(UITheme.rule()); _shown.bill = Assembly.frame_cost(p.id) if by_hand and not Assembly.quick() else p.cost
		var h := UITheme.hbox(8); _detail.add_child(h); h.add_child(UITheme.label("Cost per metre" if p.kind == "line" else ("Free in creative" if Game.creative else ("Frame" if by_hand and not Assembly.quick() else "Cost")), "head", 22)); h.add_child(UITheme.label("" if Game.creative else "have / need", "body", 18, UITheme.INK_DIM))
		_cost = CostRow.new(); _cost.names = true; _cost.icon_px = 40.0; _detail.add_child(_cost)
	if by_hand: _parts_of(p.id)
	_amounts(); var facts := _facts(p)
	if not facts.is_empty():
		_detail.add_child(UITheme.rule()); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 5); _detail.add_child(g)
		for f: Array in facts: var l := UITheme.label(f[0], "body", 18, UITheme.INK_DIM); l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; g.add_child(l); g.add_child(UITheme.text(f[1]))
	_acts.add_child(UITheme.button("Not a favourite  F" if _saved("ui_fav").has(p.key) else "Favourite  F", func() -> void: _star(p), "quiet"))
	if p.kind == "device" and ResourceLoader.exists("res://ui/windows/handbook.gd"): _acts.add_child(UITheme.button("Handbook", func() -> void: root.open("handbook", {"article": p.id}), "quiet"))
## The sockets of a machine: one row per part with what is lying in the stores.
func _parts_of(id_: String) -> void:
	_detail.add_child(UITheme.label("Parts", "head", 22)); var n := {}
	for t: String in Assembly.slots(id_): n[t] = int(n.get(t, 0)) + 1
	for t: String in n:
		var h := UITheme.hbox(10); _detail.add_child(h); h.add_child(IconView.make("item", Assembly.standard(t), 42)); var l := UITheme.label(("%d × " % n[t] if n[t] > 1 else "") + Registry.item_name(Assembly.standard(t))); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l)
		var have := UITheme.label(""); h.add_child(have); _fits.append([have, t, n[t]])
	_detail.add_child(UITheme.text("One click builds it whole. Hold for only the frame, and fit the parts yourself." if Assembly.quick() else "Click places the frame, then you fit the parts and weld it. Hold to build it all at once; missing parts are paid in material.", 18, UITheme.INK_DIM))
func _amounts() -> void:
	if _cost and is_instance_valid(_cost) and _shown.has("bill"): _cost.put(_shown.bill, null if Game.creative else _have as Variant)
	for f: Array in _fits:
		var have := 0
		for id_: String in _stock: if Assembly.part_type(id_) == f[1]: have += int(_stock[id_])       # a salvaged part fits as well as a new one
		f[0].text = "" if Game.creative else ("%d in store" % have if have > 0 else "none yet"); f[0].add_theme_color_override("font_color", UITheme.INK_OK if have >= f[2] else UITheme.INK_WARN)

func _facts(p: Dictionary) -> Array:
	var out := []
	if p.kind == "panel":
		var d := Registry.panel(p.id); var r: float = d.get("rating", 0.0)
		if r < 1e6 and d.get("seals", true): out.append(["Holds", Fmt.bar(r)]); out.append(["At one atmosphere", "to %d m" % int(r / Defs.RHO_G)])
		elif not d.get("seals", true): out.append(["Seals", "No"])
		if d.get("orient", "any") != "any": out.append(["Fits", "Floors and ceilings" if d.orient == "floor" else "Walls"])
	elif p.kind == "set":
		var plan := Sets.plan(p.id); var names := {}
		for e: Array in plan.parts: if e[0] == "device": var word: String = Registry.device(e[2]).name; names[word] = int(names.get(word, 0)) + 1
		out.append(["Inside", ", ".join(PackedStringArray(names.keys().map(func(w: String) -> String: return w + (" × %d" % names[w] if names[w] > 1 else ""))))])
		out.append(["Size", "%d room%s of 2.5 m" % [plan.cells.size(), "" if plan.cells.size() == 1 else "s"]]); out.append(["Placing", "The door goes against a wall of your base."])
	elif p.kind == "device":
		var d := Registry.device(p.id); var w: float = d.get("watts", 0.0)
		if d.has("rated"): out.append(["Makes up to", Fmt.watts(d.rated)])
		if w > 0.0: out.append(["Uses up to", Fmt.watts(w)])
		if d.has("capacity"): out.append(["Stores", Fmt.energy(d.capacity)])
		if d.has("volume"): out.append(["Holds", "%s of %s" % [Fmt.litres(d.volume), "water" if d.ports[0].type == "water" else "pipe space"]])
		if d.has("slots"): out.append(["Slots", str(int(d.slots))])
		out.append(["Placing", MOUNTS.get(d.get("mount", "floor"), "") + {"outdoor": ", outside", "indoor": ", in a dry room", "any": ""}.get(d.get("place", "indoor"), "")]); var ports := []
		if d.get("sub_only", false): out.append(["Only on", "submarines"])
		if d.get("needs_vent", false): out.append(["Needs", "a hydrothermal vent"])
		for q: Dictionary in d.get("ports", []): var t: String = {"power": "power", "data": "data", "water": "water", "gas": "gas"}[q.type]; if not ports.has(t): ports.append(t)
		if not ports.is_empty(): out.append(["Connects to", ", ".join(PackedStringArray(ports))])
	return out

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.is_pressed() or e.is_echo() or not (e is InputEventKey): return
	var k: int = (e as InputEventKey).keycode
	if k == KEY_SLASH or k == KEY_KP_DIVIDE or (k == KEY_F and e.ctrl_pressed): _search.grab_focus(); _search.select_all()
	elif k == KEY_F and not _shown.is_empty(): _star(_shown)
	else:
		var to: Array = TABS.filter(func(t: Array) -> bool: return t[2] == OS.get_keycode_string(k))
		if to.is_empty(): return
		_go(to[0][0]); Sfx.play("ui_click")
	get_viewport().set_input_as_handled()

class Tab extends Button:
	func setup(t: String, key: String) -> void:
		alignment = HORIZONTAL_ALIGNMENT_LEFT; text = t; focus_mode = Control.FOCUS_ALL; custom_minimum_size.y = 42
		if key != "": var l := UITheme.label(key, "mono", 18, UITheme.INK_DIM); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); l.position.x -= 14; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.name = "Key"; add_child(l)
		set_on(false)
	func set_on(on: bool) -> void:
		var s := UITheme.box2(UITheme.FACE_3 if on else Color.TRANSPARENT, UITheme.ACCENT, 0, 14, 8); s.border_width_left = 3 if on else 0
		add_theme_stylebox_override("normal", s); add_theme_stylebox_override("hover", s if on else UITheme.box2(UITheme.FACE_2, Color.TRANSPARENT, 0, 14, 8)); add_theme_stylebox_override("focus", UITheme.box2(Color.TRANSPARENT, Color(UITheme.ACCENT, 0.7), 1, 14, 8))
		add_theme_color_override("font_color", UITheme.INK if on else UITheme.INK_DIM)

class PartCard extends Control:
	signal chosen()
	signal looked()
	signal starred()
	const PIC := 118.0
	var _pic := PIC                          ## a ready-made room gets a picture twice as big
	static var _box := {}
	var part := {}
	var fav := false
	var _ready_ := true
	var _hot := false
	var _line: Control
	func setup(p: Dictionary, fav_: bool) -> void:
		part = p; fav = fav_; if p.kind == "set": _pic = 252.0
		custom_minimum_size = Vector2(204, 214) if p.kind != "set" else Vector2(418, 384); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var l := UITheme.label(p.name, "body", 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.add_theme_constant_override("line_spacing", -2)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); l.offset_top = _pic + 10.0; l.offset_left = 6; l.offset_right = -6; l.offset_bottom = -36; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.name = "Name"; add_child(l)
		var bill := {}; var n := 0
		for i: String in p.cost if not Game.creative else {}:            # parts are one word: seven little pictures say nothing
			if Assembly.part_type(i) == "": bill[i] = p.cost[i]
			else: n += int(p.cost[i])
		var set_: bool = p.kind == "set"; _line = CostLine.make(bill, 32.0 if set_ else (28.0 if bill.size() < 4 else 25.0)); _line.more = "" if n == 0 else ("1 part" if n == 1 else "%d parts" % n); _line.rows = 2 if set_ else 1
		if set_: l.offset_bottom = -82.0
		add_child(_line); _line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); _line.offset_top = -82.0 if set_ else -36.0; _line.offset_bottom = -6; _line.offset_left = 8; _line.offset_right = -8; _line.middle = true
		mouse_entered.connect(func() -> void: _hot = true; looked.emit(); queue_redraw()); mouse_exited.connect(func() -> void: _hot = false; queue_redraw()); focus_entered.connect(func() -> void: looked.emit(); queue_redraw()); focus_exited.connect(queue_redraw)
	func set_ready(on: bool, short := {}) -> void:
		_line.put(short)
		if on != _ready_: _ready_ = on; queue_redraw(); (get_node("Name") as Label).add_theme_color_override("font_color", UITheme.INK if on else UITheme.INK_DIM)
		if part.get("locked", false): tooltip_text = "Blueprint not found. " + Progress.hint_for(part.id)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_accept"): accept_event(); chosen.emit()
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: accept_event(); starred.emit()
	func _draw() -> void:
		var k := "hot" if _hot or has_focus() else ("on" if _ready_ else "off")
		if not _box.has(k): _box[k] = UITheme.key_box(UITheme.FACE_3 if k == "hot" else (UITheme.CAP if k == "on" else UITheme.FACE_2), false, UITheme.ACCENT if k == "hot" else Color.TRANSPARENT)
		draw_style_box(_box[k], Rect2(Vector2.ZERO, size)); var at := Rect2((size.x - _pic) * 0.5, 10.0, _pic, _pic)
		if part.kind == "remove": Glyph.draw_on(self, "remove", at.grow(-14.0), UITheme.INK_ACTION)
		elif part.get("locked", false): IconView.paint(self, at, part.kind, part.id, 0.3); Glyph.draw_on(self, "lock", Rect2(12.0, 11.0, 22.0, 22.0), UITheme.INK_WARN)
		else: IconView.paint(self, at, part.kind, part.id, 1.0 if _ready_ else 0.72)
		if fav: Glyph.draw_on(self, "star", Rect2(size.x - 32.0, 10.0, 20.0, 20.0), UITheme.INK_ACTION)
		if part.tier > 0: draw_string(UITheme.font("bold"), Vector2(12, 28), "II", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.INK_DIM)
