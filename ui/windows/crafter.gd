extends "res://ui/widgets/machine_window.gd"
## Fabricators, smelter, chemistry bench, galley: recipes on the left, the chosen one in the middle, queue and tray on the right.
const Items := preload("res://ui/widgets/items.gd")
const Stock := preload("res://ui/widgets/stock.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const CostRow := preload("res://ui/widgets/cost_row.gd")
const CostLine := preload("res://ui/widgets/cost_line.gd")
const KEEP_FIRST := 2                      ## how many a new line of "Keep in stock" asks for
const ROW := 62.0                          ## a line of the recipe list with its gap
const ROWS := 8
const Grid := preload("res://ui/widgets/slot_grid.gd")
const ListRow := preload("res://ui/widgets/list_row.gd")
const Progress := preload("res://data/items/progress.gd")

var stock := Stock.new()
var _search: LineEdit
var _only: CheckBox
var _list: VBoxContainer
var _entries := {}                         ## recipe id -> Entry
var _none: Label
var _chosen := ""
var _detail: VBoxContainer
var _cost: Control
var _make: Array[Button] = []
var _note: Label
var _queue: VBoxContainer
var _queue_head: Label
var _queue_sig := ""
var _progress: ProgressBar
var _tray: Control
var _keep: VBoxContainer                   ## only on fabricators
var _keep_sig := ""
var _take: Button

func _init() -> void: super(); min_size = Vector2(1320, 0); tall = 860.0

func _build() -> void:
	content.add_child(status_block())
	var cols := UITheme.hbox(20); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(cols)
	# recipes
	var a := UITheme.vbox(8); a.custom_minimum_size.x = 390; cols.add_child(a)
	_search = LineEdit.new(); _search.placeholder_text = "Search, or an ingredient"; _search.clear_button_enabled = true; _search.text_changed.connect(func(_t: String) -> void: _filter()); a.add_child(_search)
	_search.text_submitted.connect(func(_t: String) -> void: _first())
	_only = CheckBox.new(); _only.text = "Only what I can make now"; _only.add_theme_font_size_override("font_size", 18); _only.toggled.connect(func(_on: bool) -> void: _filter()); a.add_child(_only)
	var lh := UITheme.hbox(8); a.add_child(lh); var lt := UITheme.label("Recipe", "body", 15, UITheme.INK_DIM); lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lh.add_child(lt); lh.add_child(UITheme.label("Can make", "body", 15, UITheme.INK_DIM)); var sp := Control.new(); sp.custom_minimum_size.x = 14; lh.add_child(sp)
	_list = UITheme.vbox(2); a.add_child(UITheme.fit(_list, ROW * ROWS, ROW, 2.0)); _none = UITheme.text("Nothing matches.", 16, UITheme.INK_DIM); _list.add_child(_none)
	for id in _sorted(): _add_entry(id, true)
	for id in _locked(): _add_entry(id, false)
	# the chosen one
	_detail = UITheme.vbox(14); _detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var block := UITheme.block(20.0); block.size_flags_horizontal = Control.SIZE_EXPAND_FILL; block.add_child(_detail); cols.add_child(block)
	# queue and tray
	var c := UITheme.vbox(8); c.custom_minimum_size.x = 340; cols.add_child(c)
	var qh := UITheme.hbox(8); c.add_child(qh); qh.add_child(UITheme.heading("Queue")); _queue_head = UITheme.label("", "body", 16, UITheme.INK_DIM); _queue_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _queue_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; qh.add_child(_queue_head)
	_queue = UITheme.vbox(6); var qs := UITheme.scroll(_queue); qs.custom_minimum_size.y = 118; c.add_child(qs)
	if device.has_method("set_keep") and device.station() == "fabricator": c.add_child(UITheme.heading("Keep in stock")); _keep = UITheme.vbox(5); c.add_child(_keep)
	var th := UITheme.hbox(8); c.add_child(th); var t := UITheme.heading("Tray"); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; th.add_child(t)
	_take = UITheme.button("Take all", _take_all); th.add_child(_take)
	_tray = Grid.new(); c.add_child(_tray); _tray.setup(device.inventory(), 4, 68.0, 0, -1, {"take_only": true}); _tray.picked.connect(_take_one); _tray.quick.connect(_take_one); _tray.used.connect(_take_one)
	content.add_child(footer())
	stock.scan(pockets(), device); _update_entries(); _filter(); _first()
	if _entries.has(_chosen): _entries[_chosen].grab_focus()

func _sorted() -> Array[String]:
	var ids: Array[String] = device.recipes()
	return ids
## Recipes of this station it cannot make now: a better machine first, then those still waiting for a blueprint.
func _locked() -> Array[String]:
	var out: Array[String] = []; var have: Array[String] = device.recipes(); var plans: Array[String] = []
	for id: String in Registry.recipes:
		if Registry.recipes[id].at != device.station() or have.has(id): continue
		if Progress.locked(id): plans.append(id)
		else: out.append(id)
	out.append_array(plans)
	return out
static func out_id(id: String) -> String: return Registry.recipes[id].out.keys()[0]

func _add_entry(id: String, open_: bool) -> void:
	var r: Dictionary = Registry.recipes[id]; var e := Entry.new(); e.setup(id, out_id(id), int(r.out[out_id(id)]), r["in"], open_); _entries[id] = e; _list.add_child(e)
	if not open_ and Progress.locked(id): e.no_plan()
	e.chosen.connect(func() -> void: _select(id)); e.twice.connect(func() -> void: _select(id); _craft(1))

func _filter() -> void:
	var t := _search.text.strip_edges().to_lower(); var shown := 0
	for id: String in _entries:
		var r: Dictionary = Registry.recipes[id]; var e: Control = _entries[id]; var hit := t == ""
		if not hit:
			for i: String in r.out.keys() + r["in"].keys(): hit = hit or Registry.item_name(i).to_lower().contains(t)
		e.visible = hit and (not _only.button_pressed or e.ready_ > 0); shown += int(e.visible)
	_none.visible = shown == 0
	if t != "" and not (_entries.has(_chosen) and _entries[_chosen].visible): _first()
func _first() -> void:
	for id: String in _entries:
		if _entries[id].visible: _select(id); return

func _select(id: String) -> void:
	if _entries.has(_chosen): _entries[_chosen].on = false
	_chosen = id; _entries[id].on = true; (_list.get_parent().get_parent() as ScrollContainer).ensure_control_visible.call_deferred(_entries[id]); UITheme.clear(_detail); _make.clear()
	var r: Dictionary = Registry.recipes[id]; var main := out_id(id); var it := Registry.item(main)
	var h := UITheme.hbox(18); _detail.add_child(h); h.add_child(IconView.make("item", main, 104))
	var v := UITheme.vbox(4); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v); v.add_child(UITheme.text(it.get("name", main), 28, UITheme.INK, "head"))
	v.add_child(UITheme.text(it.get("desc", ""), 16, UITheme.INK))
	var makes := []
	for o: String in r.out: makes.append(Fmt.low(Registry.item_name(o)) + (" × %d" % int(r.out[o]) if int(r.out[o]) > 1 else ""))
	_detail.add_child(UITheme.text("Makes %s in %s at full power." % [" and ".join(PackedStringArray(makes)), _secs(device.duration(id))], 16, UITheme.INK_DIM))
	_detail.add_child(UITheme.rule())
	var ch := UITheme.hbox(8); _detail.add_child(ch); ch.add_child(UITheme.label("Needs", "head", 20)); var src := UITheme.label("have / need", "body", 15, UITheme.INK_DIM); ch.add_child(src)
	_cost = CostRow.new(); _cost.names = true; _cost.icon_px = 46.0; _detail.add_child(_cost)
	_note = UITheme.text("", 16, UITheme.INK_DIM); _detail.add_child(_note)
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; _detail.add_child(fill)
	if not _entries[id].open_ and Progress.locked(id):
		var lh := UITheme.hbox(10); _detail.add_child(lh); lh.add_child(Glyph.make("lock", 20, UITheme.INK_WARN)); lh.add_child(UITheme.label("Blueprint not found", "head", 22, UITheme.INK_WARN))
		_detail.add_child(UITheme.text(Progress.hint_for(id), 17, UITheme.INK))
		if int(r.get("tier", 0)) > device.tier(): _detail.add_child(UITheme.text("It also needs a %s." % _better(int(r.get("tier", 0))), 16, UITheme.INK_DIM))
	elif not _entries[id].open_:
		_detail.add_child(UITheme.text("This needs a %s." % _better(int(r.get("tier", 0))), 17, UITheme.INK_WARN))
	else:
		var b := UITheme.hbox(8); _detail.add_child(b)
		for n in [1, 5, 0]:
			var x := UITheme.button("Make 1" if n == 1 else ("Make 5" if n == 5 else "Make all"), func() -> void: _craft(n), "primary" if n == 1 else "normal"); x.custom_minimum_size = Vector2(118, 44); b.add_child(x); _make.append(x)
	_refresh_detail()
	if _keep: _show_keep()
static func _secs(s: float) -> String: return "%d s" % roundi(s) if s < 90.0 else Fmt.time(s)
func _better(tier: int) -> String:
	for id: String in Registry.devices:
		var d: Dictionary = Registry.devices[id]
		if d.get("station", "") == device.station() and int(d.get("station_tier", 0)) >= tier: return Fmt.low(d.name)
	return "better machine"

func _refresh_detail() -> void:
	if _chosen == "" or _cost == null: return
	var need: Dictionary = Registry.recipes[_chosen]["in"]; _cost.put(need, stock.count); var most := stock.times(need)
	for i in _make.size(): _make[i].disabled = most < [1, 5, 2][i]
	if _make.size() == 3:                    # Make 5 only while it is less than all of it, so the row never reads "Make 5, Make 4"
		_make[1].visible = most > 5; _make[2].text = "Make all" if most < 2 or Game.creative else "Make %d" % most
	_note.text = "Counts your pockets%s." % ("" if stock.stores.is_empty() else " and the base's lockers")
	var idle: int = _entries[_chosen].holds
	if idle > 0: _note.text += " You already have %d." % idle

func _craft(n: int) -> void:
	if _chosen == "" or not _entries[_chosen].open_: Sfx.play("ui_error"); return
	stock.scan(pockets(), device); var need: Dictionary = Registry.recipes[_chosen]["in"]
	if n <= 0: n = 10 if Game.creative else stock.times(need)
	var got := stock.gather(need, n) if n > 0 else null
	if got == null: Sfx.play("ui_error"); root.toast("Not enough material.", "warn"); return
	if not device.start(_chosen, got, n): Sfx.play("ui_error"); root.toast("The machine did not take it.", "warn")
	else: Sfx.play("ui_good")
	if not got.is_empty(): stock.give_back(got)
	_refresh()

func _take_one(s: Control) -> void:
	if s.slot().is_empty(): return
	if Items.send(s.inv, s.index, pockets()) > 0: Sfx.play("pickup")
	else: Sfx.play("ui_error"); root.toast("Your pockets are full.", "warn")
func _take_all() -> void:
	if Items.send_all(device.inventory(), pockets()) > 0: Sfx.play("pickup")
	elif not device.inventory().is_empty(): Sfx.play("ui_error"); root.toast("Your pockets are full.", "warn")

func _update_entries() -> void:
	for id: String in _entries:
		var e: Control = _entries[id]; e.put(stock.times(Registry.recipes[id]["in"]) if e.open_ else 0, stock.count(out_id(id)))
	if _only.button_pressed: _filter()
func _refresh() -> void:
	if _list == null: return
	_refresh_status(); stock.scan(pockets(), device); _update_entries(); _refresh_detail()
	_take.disabled = device.inventory().is_empty()
	var q: Array = device.queue; var sig := ""
	for j in q: sig += "%s%d," % [j.id, j.n]
	if sig != _queue_sig or _queue.get_child_count() == 0: _queue_sig = sig; _build_queue(q)
	if _progress and q.size() > 0: _progress.value = device.progress
	if _keep: _show_keep()
	_queue_head.text = "" if q.is_empty() else (Fmt.time(ceilf(device.time_left())) if device.active else "Waiting")

## Three lines the machine looks after by itself. The numbers of what is there follow without rebuilding the buttons.
func _show_keep() -> void:
	var lines: Array = device.settings.get("keep", []); var kept := lines.any(func(l: Dictionary) -> bool: return l.id == _chosen)
	var can: bool = _chosen != "" and _entries[_chosen].open_ and not kept and lines.size() < device.KEEP
	var sig := "%s %s" % [lines, _chosen if can else ""]
	if sig == _keep_sig:
		for i in lines.size(): _keep_have(_keep.get_child(i).box.get_child(1), lines[i])
		return
	_keep_sig = sig; UITheme.clear(_keep)
	for i in lines.size():
		var id: String = lines[i].id; var n: int = lines[i].n; var row := ListRow.make(48.0); row.on = id == _chosen; _keep.add_child(row); row.tooltip_text = Registry.item_name(out_id(id)); row.chosen.connect(_select.bind(id))
		row.box.add_child(IconView.make("item", out_id(id), 38)); var have := UITheme.label("", "body", 18); have.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.box.add_child(have); _keep_have(have, lines[i])
		for step in [-1, 0, 1]:
			if step == 0: var l := UITheme.label(str(n), "bold", 22); l.custom_minimum_size.x = 28; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; row.box.add_child(l); continue
			var b := UITheme.button("-" if step < 0 else "+", func() -> void: device.set_keep(i, id, n + step); Sfx.play("ui_click"); _show_keep.call_deferred(), "normal", ("Stop keeping it" if n == 1 else "Keep one less") if step < 0 else "Keep one more"); b.custom_minimum_size.x = 38; row.box.add_child(b)
	if can: _keep.add_child(UITheme.button("Keep %s" % Fmt.low(Registry.item_name(out_id(_chosen))), func() -> void: device.set_keep(lines.size(), _chosen, KEEP_FIRST); Sfx.play("ui_good"); _show_keep.call_deferred(), "normal", "Makes more by itself, from the lockers, whenever there are fewer than you ask for"))
	elif lines.is_empty(): _keep.add_child(UITheme.text("Choose a part first.", 18, UITheme.INK_DIM))
func _keep_have(l: Label, line: Dictionary) -> void:
	var n := Stores.count(null, stock.stores, out_id(line.id)); l.text = "%d in store" % n; l.add_theme_color_override("font_color", UITheme.INK if n >= int(line.n) else UITheme.INK_WARN)

func _build_queue(q: Array) -> void:
	UITheme.clear(_queue); _progress = null
	if q.is_empty(): _queue.add_child(UITheme.text("Nothing queued. Cancel gives the material back.", 16, UITheme.INK_DIM)); return
	for i in q.size():
		var id: String = q[i].id; var b := UITheme.block(7.0); _queue.add_child(b); var v := UITheme.vbox(5); b.add_child(v); var h := UITheme.hbox(9); v.add_child(h)
		h.add_child(IconView.make("item", out_id(id), 34)); var l := UITheme.label("%d × %s" % [int(q[i].n), Registry.item_name(out_id(id))], "body", 16); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(l)
		var x := UITheme.button("Cancel", func() -> void: device.cancel(i, pockets()); _refresh(), "quiet"); x.add_theme_font_size_override("font_size", 18); h.add_child(x)
		if i == 0: _progress = ProgressBar.new(); _progress.max_value = 1.0; _progress.show_percentage = false; _progress.custom_minimum_size.y = 7; v.add_child(_progress)

## A line in the recipe list.
class Entry extends PanelContainer:
	signal chosen()
	signal twice()
	var open_ := true
	var ready_ := 0
	var holds := 0
	var on := false:
		set(v): on = v; _paint()
	var _hot := false
	var _name: Label
	var _need: Label
	var _line: Control
	var _count: Label
	static var _s := {}
	var _id_ := ""
	func setup(id: String, item: String, n: int, need: Dictionary, available: bool) -> void:
		_id_ = id; open_ = available; focus_mode = Control.FOCUS_ALL; custom_minimum_size.y = ROW - 2.0; var h := UITheme.hbox(11); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(h)
		var ic := IconView.make("item", item, 42); ic.fade = 1.0 if available else 0.4; h.add_child(ic)
		var v := UITheme.vbox(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(v)
		_name = UITheme.label(Registry.item_name(item) + (" × %d" % n if n > 1 else ""), "body", 17); v.add_child(_name)
		_need = UITheme.label("", "body", 18, UITheme.INK_DIM); _need.visible = false; v.add_child(_need)
		_line = CostLine.make(need, 26.0); _line.fade = ic.fade; v.add_child(_line)
		_count = UITheme.label("", "mono", 16, UITheme.INK_OK); _count.tooltip_text = "How many you can make now"; h.add_child(_count)
		mouse_entered.connect(func() -> void: _hot = true; _paint()); mouse_exited.connect(func() -> void: _hot = false; _paint()); focus_entered.connect(func() -> void: chosen.emit()); _paint()
	## Locked by a blueprint: the line says so instead of listing the cost.
	func no_plan() -> void:
		_line.visible = false; _need.visible = true; _need.text = "Blueprint not found"; _need.add_theme_color_override("font_color", UITheme.INK_WARN); tooltip_text = Progress.hint_for(_id_)
	func put(n: int, have: int) -> void:
		ready_ = n; holds = have
		_count.text = "" if n <= 0 else ("" if Game.creative else str(n)); _name.add_theme_color_override("font_color", UITheme.INK if n > 0 else UITheme.INK_DIM)
	func _paint() -> void:
		var k := "on" if on else ("hot" if _hot else "off")
		if not _s.has(k): _s[k] = UITheme.box2({"on": UITheme.FACE_3, "hot": UITheme.FACE_2, "off": Color.TRANSPARENT}[k], UITheme.ACCENT, 0, 9, 4); _s[k].border_width_left = 3 if k == "on" else 0
		add_theme_stylebox_override("panel", _s[k])
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click: twice.emit()
			else: chosen.emit(); grab_focus()
			accept_event()
		elif e.is_action_pressed("ui_accept"): twice.emit(); accept_event()
