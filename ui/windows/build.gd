extends UIWindow
## The parts list of the builder. Choosing a part puts it in the builder and closes the list.
## Parts whose blueprint has not been found stay on the list, greyed and marked, with a line on where such plans are found.
const Show := preload("res://ui/widgets/show.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const CostRow := preload("res://ui/widgets/cost_row.gd")
const Progress := preload("res://data/items/progress.gd")
const LINE_ITEM := {"power": "copper_wire", "data": "copper_wire", "gas": "pipe", "water": "pipe"}
const LINE_DESC := {"power": "Joins machines into one circuit. Carries %s before it burns.", "gas": "Joins gas ports. Holds %s before it bursts.", "water": "Joins water ports.", "data": "Lets controllers read and switch machines."}
const TABS := [["fav", "Favourites"], ["hull", "Hull"], ["power", "Power"], ["gas", "Air and gas"], ["water", "Water and heat"], ["living", "Living"], ["industry", "Making things"], ["control", "Control"], ["submarine", "Submarine"], ["lines", "Pipes and cables"], ["decor", "Furnishings"], ["remove", "Take apart"]]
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
var _tick := 0.0

func _init() -> void: super(); window_title = "Build"; min_size = Vector2(1480, 800); toggle_action = "build_menu"

func open(args: Dictionary) -> void:
	Progress.ensure_locks(); _collect()
	if args.has("tab"): _tab = args.tab
	_search = LineEdit.new(); _search.placeholder_text = "Search   /"; _search.clear_button_enabled = true; _search.custom_minimum_size.x = 320; add_header(_search)
	_search.text_changed.connect(func(_t: String) -> void: _fill()); _search.text_submitted.connect(func(_t: String) -> void: if _cards.size() > 0: _choose(_cards[0].part))
	var cols := UITheme.hbox(18); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(cols)
	var side := UITheme.vbox(3); side.custom_minimum_size.x = 210; cols.add_child(side); var i := 0
	for t: Array in TABS:
		i += 1; var b := Tab.new(); b.setup(t[1], str(i % 10) if i <= 10 else ("X" if t[0] == "remove" else "")); b.pressed.connect(func() -> void: _go(t[0]); Sfx.play("ui_click")); side.add_child(b); _tabs[t[0]] = b
	var mid := UITheme.vbox(10); mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(mid)
	_head = UITheme.heading(""); mid.add_child(_head); _grid = HFlowContainer.new(); _grid.add_theme_constant_override("h_separation", 8); _grid.add_theme_constant_override("v_separation", 8); mid.add_child(UITheme.scroll(_grid))
	var block := UITheme.block(18.0); block.custom_minimum_size.x = 350; cols.add_child(block); _detail = UITheme.vbox(12); _detail.custom_minimum_size.x = 310; block.add_child(_detail)
	_go(_tab)

func _collect() -> void:
	for id: String in Registry.panels: var p: Dictionary = Registry.panels[id]; _add("panel", id, 0, p.name, p.desc, "hull", p.cost)
	for id: String in Registry.devices: var d: Dictionary = Registry.devices[id]; _add("device", id, 0, d.name, d.desc, d.cat, d.cost)
	for t: String in ["power", "gas", "water", "data"]:
		for k in Line.TIERS[t].size():
			var l: Dictionary = Line.TIERS[t][k]; var desc: String = LINE_DESC[t]
			if desc.contains("%s"): desc = desc % (Fmt.watts(l.cap) if t == "power" else Fmt.bar(l.cap))
			_add("line", t, k, l.name, desc, "lines", {LINE_ITEM[t]: l.cost})
	_add("remove", "", 0, "Take apart", "Point at a plate, a machine or a pipe and it comes apart. Everything it cost comes back.", "remove", {})
func _add(kind: String, id_: String, tier: int, name_: String, desc: String, cat: String, cost: Dictionary) -> void:
	var locked := (kind == "panel" or kind == "device") and not Game.knows(id_)
	_parts.append({"kind": kind, "id": id_, "tier": tier, "name": name_, "desc": desc, "cat": cat, "cost": cost, "key": "%s/%s/%d" % [kind, id_, tier], "locked": locked})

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
	if list.is_empty(): _grid.add_child(UITheme.label("Nothing here yet. Press F over a part to keep it here." if _tab == "fav" and t == "" else "No part is called that.", "body", 17, UITheme.DIM)); _show({})
	else: _show(list[0])
	_afford()

func _have(id_: String) -> int: return Game.player.inventory.count(id_) if Game.player and "inventory" in Game.player else 0
func _enough(cost: Dictionary) -> bool:
	if Game.creative: return true
	for i: String in cost:
		if _have(i) < int(cost[i]): return false
	return true
func _afford() -> void: for c in _cards: c.set_ready(not c.part.locked and _enough(c.part.cost))
func _process(dt: float) -> void:
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5; _afford()
		if _cost and is_instance_valid(_cost) and not _shown.is_empty(): _cost.put(_shown.cost, _have)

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
	_shown = p; UITheme.clear(_detail); _cost = null
	if p.is_empty(): return
	var top := UITheme.hbox(0); _detail.add_child(top); top.add_child(UITheme.gap())
	if p.kind == "remove": top.add_child(Glyph.make("remove", 120, UITheme.ACCENT))
	else: top.add_child(IconView.make(p.kind, p.id, 170))
	top.add_child(UITheme.gap()); _detail.add_child(UITheme.text(p.name, 27, UITheme.TEXT, "head")); _detail.add_child(UITheme.text(p.desc, 16))
	if p.get("locked", false):
		var lock := UITheme.block(12.0, Color(UITheme.WARN, 0.10)); _detail.add_child(lock); var lv := UITheme.vbox(6); lock.add_child(lv)
		var lh := UITheme.hbox(10); lv.add_child(lh); lh.add_child(Glyph.make("lock", 20, UITheme.WARN)); lh.add_child(UITheme.label("Blueprint not found", "head", 22, UITheme.WARN))
		lv.add_child(UITheme.text(Progress.hint_for(p.id), 16, UITheme.TEXT))
	if not p.cost.is_empty():
		_detail.add_child(UITheme.rule()); var h := UITheme.hbox(8); _detail.add_child(h); h.add_child(UITheme.label("Cost per metre" if p.kind == "line" else ("Free in creative" if Game.creative else "Cost"), "head", 19)); h.add_child(UITheme.label("" if Game.creative else "have / need", "body", 15, UITheme.DIM))
		_cost = CostRow.new(); _cost.names = true; _cost.icon_px = 38.0; _detail.add_child(_cost); _cost.put(p.cost, null if Game.creative else _have as Variant)
	var facts := _facts(p)
	if not facts.is_empty():
		_detail.add_child(UITheme.rule()); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 5); _detail.add_child(g)
		for f: Array in facts: g.add_child(UITheme.label(f[0], "body", 15, UITheme.DIM)); g.add_child(UITheme.text(f[1], 15))
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; _detail.add_child(fill)
	var fav := _saved("ui_fav").has(p.key); var row := UITheme.hbox(8); _detail.add_child(row)
	row.add_child(UITheme.button("Remove favourite  F" if fav else "Favourite  F", func() -> void: _star(p), "quiet"))
	if p.kind == "device" and ResourceLoader.exists("res://ui/windows/handbook.gd"): row.add_child(UITheme.button("Handbook", func() -> void: root.open("handbook", {"article": p.id}), "quiet"))

func _facts(p: Dictionary) -> Array:
	var out := []
	if p.kind == "panel":
		var d := Registry.panel(p.id); var r: float = d.get("rating", 0.0)
		if r < 1e6 and d.get("seals", true): out.append(["Holds", Fmt.bar(r)]); out.append(["At one atmosphere", "to %d m" % int(r / Defs.RHO_G)])
		elif not d.get("seals", true): out.append(["Seals", "No"])
		if d.get("orient", "any") != "any": out.append(["Fits", "Floors and ceilings" if d.orient == "floor" else "Walls"])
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
	elif k == KEY_X: _go("remove"); Sfx.play("ui_click")
	elif k >= KEY_0 and k <= KEY_9: var i := 9 if k == KEY_0 else k - KEY_1; _go(TABS[i][0]); Sfx.play("ui_click")
	else: return
	get_viewport().set_input_as_handled()

class Tab extends Button:
	func setup(t: String, key: String) -> void:
		alignment = HORIZONTAL_ALIGNMENT_LEFT; text = t; focus_mode = Control.FOCUS_ALL; custom_minimum_size.y = 42
		if key != "": var l := UITheme.label(key, "mono", 15, UITheme.DIM); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); l.position.x -= 14; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.name = "Key"; add_child(l)
		set_on(false)
	func set_on(on: bool) -> void:
		var s := UITheme.box2(UITheme.BG_3 if on else Color.TRANSPARENT, UITheme.ACCENT, 0, 14, 8); s.border_width_left = 3 if on else 0
		add_theme_stylebox_override("normal", s); add_theme_stylebox_override("hover", s if on else UITheme.box2(UITheme.BG_2, Color.TRANSPARENT, 0, 14, 8)); add_theme_stylebox_override("focus", UITheme.box2(Color.TRANSPARENT, Color(UITheme.ACCENT, 0.7), 1, 14, 8))
		add_theme_color_override("font_color", UITheme.TEXT if on else UITheme.DIM.lightened(0.15))

class PartCard extends Control:
	signal chosen()
	signal looked()
	signal starred()
	var part := {}
	var fav := false
	var _ready_ := true
	var _hot := false
	func setup(p: Dictionary, fav_: bool) -> void:
		part = p; fav = fav_; custom_minimum_size = Vector2(152, 146); focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var l := UITheme.label(p.name, "body", 15); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.add_theme_constant_override("line_spacing", 0)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); l.offset_top = 100; l.offset_left = 5; l.offset_right = -5; l.offset_bottom = -4; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.name = "Name"; add_child(l)
		mouse_entered.connect(func() -> void: _hot = true; looked.emit(); queue_redraw()); mouse_exited.connect(func() -> void: _hot = false; queue_redraw()); focus_entered.connect(func() -> void: looked.emit(); queue_redraw()); focus_exited.connect(queue_redraw)
	func set_ready(on: bool) -> void:
		if on != _ready_: _ready_ = on; queue_redraw(); (get_node("Name") as Label).add_theme_color_override("font_color", UITheme.TEXT if on else UITheme.DIM)
		if part.get("locked", false): tooltip_text = "Blueprint not found. " + Progress.hint_for(part.id)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e.is_action_pressed("ui_accept"): accept_event(); chosen.emit()
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: accept_event(); starred.emit()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); draw_rect(r, UITheme.BG_3 if _hot else UITheme.BG_2); draw_rect(r.grow(-0.5), UITheme.ACCENT if _hot or has_focus() else Color(UITheme.LINE, 0.6), false, 1.0)
		var at := Rect2((size.x - 88.0) * 0.5, 9.0, 88.0, 88.0)
		if part.kind == "remove": Glyph.draw_on(self, "remove", at.grow(-14.0), UITheme.ACCENT)
		elif part.get("locked", false): IconView.paint(self, at, part.kind, part.id, 0.22); Glyph.draw_on(self, "lock", Rect2(9.0, 8.0, 18.0, 18.0), UITheme.WARN)
		else: IconView.paint(self, at, part.kind, part.id, 1.0 if _ready_ else 0.42)
		if fav: Glyph.draw_on(self, "star", Rect2(size.x - 24.0, 7.0, 16.0, 16.0), UITheme.WARN)
		if part.tier > 0: draw_string(UITheme.font("bold"), Vector2(9, 22), "II", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM)
