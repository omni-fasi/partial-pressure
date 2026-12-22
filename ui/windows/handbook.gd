extends UIWindow
## The handbook. Articles come from data/handbook/*.gd; every machine without one gets a data sheet made from its definition.
## Links between articles, back and forward, search, and the machines of that kind you have built, live.
## The last section, Logs, holds what the diver has read at the sites (story.read_logs()); their ids here are "log:<id>".
const Kit := preload("res://ui/widgets/kit.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const CostRow := preload("res://ui/widgets/cost_row.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const Explain := preload("res://ui/widgets/explain.gd")
const MachineWindow := preload("res://ui/widgets/machine_window.gd")
const DIR := "res://data/handbook/"
const TABS := [["power", "Power"], ["gas", "Air and gas"], ["water", "Water and heat"], ["living", "Living"], ["industry", "Making things"], ["control", "Control"], ["submarine", "Submarine"], ["hull", "Hull"]]
const MOUNTS := {"floor": "Stands on a floor", "wall": "Hangs on a wall", "ceiling": "Hangs from a ceiling", "seabed": "Stands on the seabed"}
const PLACES := {"indoor": ", inside a dry room", "outdoor": ", out in the water", "any": ", inside or out"}
const LINES := {"power": "Power cable", "gas": "Gas pipe", "water": "Water pipe", "data": "Data cable"}
const LOGS := "Logs"
const HOME := "home"                    ## the front page: what to do now, eight pictures, the machines around you
const FRONT := [["fd_hour", "The first hour", "What to do first, step by step", "item", "scanner"], ["fd_built_by_hand", "Built by hand", "Frames, parts and the welder", "item", "part_motor"],
	["fd_first_room", "Your first room", "Seal it, drain it, breathe in it", "set", "set_room"], ["co2_first", "Good air", "CO2 gets you before the oxygen does", "device", "scrubber_lime"],
	["ch_power", "Power", "Tides, batteries, and what goes dark", "device", "turbine_small"], ["ch_submarines", "Submarines", "Build one, drive it, bring it home", "device", "helm"],
	["em_not_working", "It will not run", "Why a machine stops, and what to do", "device", "wall_monitor"], ["ch_emergencies", "Something is wrong", "Water, fire, no air, no power", "device", "alarm"]]
const GOAL_PAGE := {"gauge": "dev_wall_monitor", "air": "co2_first", "helmet": "fd_gas_clock", "dive": "fd_gas_clock", "ore": "fd_hour", "smelt": "dev_smelter", "stow": "hand_stores", "frame": "fd_built_by_hand", "fit": "fd_built_by_hand", "spin": "fd_built_by_hand", "wire": "circuits", "room": "fd_first_room", "drain": "fd_first_room", "breathe": "room_air", "pressure": "one_atm_vs_ambient",
	"bends": "bends", "airlock": "airlocks", "electrolyser": "dev_electrolyzer", "lime": "dev_scrubber_lime"}

static var _all := {}                   ## id -> {title, cat, body, links, device, plain, made}
static var _cats: Array[String] = []
static var _last := ""
var _id := ""
var _back: Array[String] = []
var _fwd: Array[String] = []
var _folded := {}
var _search: LineEdit
var _index: VBoxContainer
var _scroll: ScrollContainer
var _page: VBoxContainer
var _live: VBoxContainer
var _live_for := ""
var _cost: Control
var _focus: Device
var _prev: Button
var _next: Button
var _t := 0.0
var _logs: Array = []                   ## read logs, oldest first, as story.read_logs() gives them

func _init() -> void:
	super(); window_title = "Handbook"; min_size = Vector2(1500, 880); toggle_action = "pda"

# ------------------------------------------------------------------------------------------------- articles
static func articles() -> Dictionary:
	if _all.is_empty(): _gather()
	return _all
static func categories() -> Array[String]:
	articles(); return _cats
## The articles of one category in reading order.
static func in_cat(c: String) -> Array:
	var out := articles().keys().filter(func(id: String) -> bool: return _all[id].cat == c)
	out.sort_custom(func(a: String, b: String) -> bool: return _all[a].order < _all[b].order or _all[a].order == _all[b].order and _all[a].title < _all[b].title)
	return out

static func _gather() -> void:
	_all = {}; _cats = []
	var files := Array(ResourceLoader.list_directory(DIR)) if DirAccess.dir_exists_absolute(DIR) else []
	files.sort()
	for f: String in files:
		if not (f.ends_with(".gd") or f.ends_with(".gdc")): continue
		var s: Script = load(DIR + f)
		if s == null or not s.has_method("data"): continue
		var d: Dictionary = s.call("data")
		for id: String in d: _add(id, d[id], false)
	var with_sheet := {}
	for a: Dictionary in _all.values(): if String(a.device) != "": with_sheet[a.device] = true
	var ids := Registry.devices.keys(); ids.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
	for id: String in ids:
		if _all.has(id) or with_sheet.has(id): continue
		var def: Dictionary = Registry.devices[id]
		_add(id, {"title": def.get("name", id), "cat": _tab(def.get("cat", "")), "body": def.get("desc", ""), "links": [], "device": id}, true)
	if not _all.has("program_words"): _add("program_words", _words(), true)

static func _add(id: String, a: Dictionary, made: bool) -> void:
	var cat := cat_name(String(a.get("cat", "Other")))
	var e := {"title": String(a.get("title", id)), "cat": cat, "body": String(a.get("body", "")), "links": Array(a.get("links", [])), "device": String(a.get("device", "")), "made": made, "order": float(a.get("order", 1000.0))}
	e.plain = (e.title + " " + _strip(e.body)).to_lower()
	_all[id] = e
	if not cat in _cats: _cats.append(cat)
static func cat_name(c: String) -> String:
	for t: Array in TABS: if c == t[0]: return t[1]
	c = c.replace("_", " ").strip_edges()
	return c.left(1).to_upper() + c.substr(1) if c != "" else "Other"
static func _tab(cat: String) -> String:
	for t: Array in TABS: if cat == t[0]: return t[1]
	return "Machines"
static func _order(id: String) -> String:
	var def: Dictionary = Registry.devices[id]; var i := TABS.size()
	for k in TABS.size(): if TABS[k][0] == def.get("cat", ""): i = k
	return "%02d %02d %s" % [i, int(def.get("tier", 0)), def.get("name", id)]
static func _strip(bb: String) -> String:
	var r := RegEx.create_from_string("\\[[^\\]]*\\]"); return r.sub(bb, "", true)

## The program language, from the interpreter's own word list, so the page can not drift away from what the chip does.
static func _words() -> Dictionary:
	var b := "A logic controller runs a program of up to %d lines. It has %d registers, [code]r0[/code] to [code]r%d[/code], that each hold one number. Every tenth of a second it does up to %d steps of work; reading or writing a machine costs %d of them. A machine that is not there or has no such value reads as [code]nan[/code].\n\nThe rule editor is easier and covers most needs. Write a program when a rule cannot say it.\n\n" % [LogicVM.MAX_LINES, LogicVM.REGS, LogicVM.REGS - 1, LogicVM.BUDGET, LogicVM.DEVICE_COST]
	b += "[table=2]"
	for h: Array in LogicVM.HELP: b += "[cell][code]%s[/code]   [/cell][cell]%s[/cell]" % [String(h[0]).replace("[", "[lb]"), h[1]]
	b += "[/table]\n\n[b]Examples on the chip[/b]\n"
	for e: Dictionary in LogicVM.EXAMPLES: b += "[code]%s[/code]   %s\n" % [e.title, e.get("note", "")]
	var links := []
	for id: String in Registry.devices: if String(Registry.devices[id].get("script", "")).get_file() == "logic.gd": links.append(id)
	return {"title": "Program words", "cat": "Logic", "order": 25, "body": b, "links": links}

## Search: title hits first, then text hits. [[id, score]]
static func find(q: String) -> Array:
	q = q.strip_edges().to_lower(); var out := []
	if q == "": return out
	for id: String in articles():
		var a: Dictionary = _all[id]; var t: String = a.title.to_lower(); var s := 0
		if t.begins_with(q): s = 3
		elif t.contains(q): s = 2
		elif a.plain.contains(q): s = 1
		if s > 0: out.append([id, s])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1] or x[1] == y[1] and _all[x[0]].title < _all[y[0]].title)
	return out

## Articles that link here, for "see also".
static func backlinks(id: String) -> Array:
	var out := []
	for k: String in articles(): if k != id and id in _all[k].links: out.append(k)
	return out

## The article for something: an id, a machine, or a kind of machine.
static func article_for(x: Variant) -> String:
	articles()
	if x is Device: x = (x as Device).def_id
	var id := String(x)
	if _all.has(id): return id
	for k: String in _all: if _all[k].device == id: return k
	return ""

## The logs the diver has read, oldest first: [{id, title, author, date, text, site}]. Empty outside a game.
static func read_logs() -> Array:
	var st := Game.sys("story")
	return st.read_logs() if st and st.has_method("read_logs") else []
func _log(id: String) -> Dictionary:
	if not id.begins_with("log:"): return {}
	for e: Dictionary in _logs: if "log:" + str(e.get("id", "")) == id: return e
	return {}
func _has(id: String) -> bool: return id == HOME or _all.has(id) or not _log(id).is_empty()

# ------------------------------------------------------------------------------------------------- window
func open(args: Dictionary) -> void:
	articles(); _logs = read_logs()
	_prev = UITheme.button("Back", go_back, "quiet"); _next = UITheme.button("Forward", go_forward, "quiet"); add_header(UITheme.button("Front page", go.bind(HOME), "quiet")); add_header(_prev); add_header(_next)
	_prev.tooltip_text = "Alt+Left"; _next.tooltip_text = "Alt+Right"
	var h := UITheme.hbox(22); Kit.grow(h, true, true); content.add_child(h)
	var left := UITheme.vbox(10); left.custom_minimum_size.x = 360; h.add_child(left)
	_search = LineEdit.new(); _search.placeholder_text = "Search"; _search.clear_button_enabled = true; _search.add_theme_font_size_override("font_size", 18); left.add_child(_search)
	_search.text_changed.connect(func(_t_: String) -> void: _fill_index())
	_search.text_submitted.connect(func(_t_: String) -> void: var r := find(_search.text); if r.size() > 0: go(r[0][0]))
	_index = UITheme.vbox(2); var sc := UITheme.scroll(_index); Kit.grow(sc, false, true); left.add_child(sc)
	_page = UITheme.vbox(14); _page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new(); pad.add_theme_constant_override("margin_right", 22); pad.add_child(_page); pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = UITheme.scroll(pad); _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; Kit.grow(_scroll, true, true); h.add_child(_scroll)
	if args.get("device") is Device: _focus = args.device
	var start := "log:" + str(args.log) if args.has("log") and _has("log:" + str(args.log)) else ""
	for k in ["article", "device"]:
		if start == "" and args.has(k): start = article_for(args[k])
	if start == "": start = _last if _has(_last) else HOME
	go(start, false)

func go(id: String, remember := true) -> void:
	if not _has(id): return
	if remember and _id != "" and _id != id: _back.append(_id); _fwd.clear()
	_id = id; _last = id; _show(); _fill_index()
func go_back() -> void:
	if _back.is_empty(): return
	_fwd.append(_id); _id = _back.pop_back(); _last = _id; _show(); _fill_index()
func go_forward() -> void:
	if _fwd.is_empty(): return
	_back.append(_id); _id = _fwd.pop_back(); _last = _id; _show(); _fill_index()
func current() -> String: return _id

func _fill_index() -> void:
	UITheme.clear(_index); var q := _search.text.strip_edges()
	if q != "":
		var r := find(q); var ql := q.to_lower()
		var logs := _logs.filter(func(e: Dictionary) -> bool: return (str(e.get("title", "")) + " " + str(e.get("author", "")) + " " + str(e.get("text", ""))).to_lower().contains(ql))
		if r.is_empty() and logs.is_empty(): _index.add_child(UITheme.text("Nothing about \"%s\"." % q, 16, UITheme.INK_DIM))
		for x: Array in r.slice(0, 60): _index.add_child(_entry(x[0], true))
		for e: Dictionary in logs: _index.add_child(_entry("log:" + str(e.id), true))
		return
	var here: String = _all[_id].cat if _all.has(_id) else (LOGS if _id.begins_with("log:") else "")
	for c in _cats:
		var ids := in_cat(c)
		if _fold(c, ids.size(), here): for id: String in ids: _index.add_child(_entry(id, false))
	if not _logs.is_empty() and _fold(LOGS, _logs.size(), here):
		for e: Dictionary in _logs: _index.add_child(_entry("log:" + str(e.id), false))

## Heading of one section of the index; true when it is open.
func _fold(c: String, n: int, here: String) -> bool:
	var open_: bool = not _folded.get(c, c != here)
	var b := Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = ("-  " if open_ else "+  ") + c
	b.add_theme_font_override("font", UITheme.font("head")); b.add_theme_font_size_override("font_size", 21); b.add_theme_color_override("font_color", UITheme.INK if open_ else UITheme.INK_DIM)
	b.pressed.connect(func() -> void: _folded[c] = open_; _fill_index()); var row := UITheme.hbox(4); row.add_child(Kit.grow(b)); row.add_child(UITheme.label(str(n), "mono", 15, UITheme.INK_DIM)); _index.add_child(row)
	return open_

func _entry(id: String, with_cat: bool) -> Control:
	var l := _log(id); var a: Dictionary = _all[id] if l.is_empty() else {"title": str(l.get("title", "")), "cat": LOGS, "made": false}
	var b := Button.new(); b.toggle_mode = true; b.button_pressed = id == _id; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true
	b.text = ("    " if not with_cat else "") + a.title + ("   " + a.cat if with_cat else ""); b.add_theme_font_size_override("font_size", 18); b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UITheme.box2(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 8, 4)); b.add_theme_stylebox_override("hover", UITheme.box2(UITheme.FACE_3, Color(0, 0, 0, 0), 0, 8, 4))
	var on := UITheme.box2(UITheme.FACE_3, UITheme.ACCENT, 0, 8, 4); on.border_width_left = 3; b.add_theme_stylebox_override("pressed", on); b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	b.add_theme_color_override("font_color", UITheme.INK if not a.made else UITheme.INK); b.add_theme_color_override("font_pressed_color", UITheme.INK); b.add_theme_color_override("font_hover_pressed_color", UITheme.INK)
	b.pressed.connect(go.bind(id)); return b

func _show() -> void:
	UITheme.clear(_page); _live = null; _cost = null; _live_for = ""
	_prev.disabled = _back.is_empty(); _next.disabled = _fwd.is_empty()
	if _id == HOME: _show_home(); return
	if _id.begins_with("log:"): _show_log(_log(_id)); return
	var a: Dictionary = _all[_id]
	var top := UITheme.vbox(0); _page.add_child(top)
	top.add_child(UITheme.label(a.cat, "label", 16, UITheme.INK_ACTION)); top.add_child(UITheme.label(a.title, "head", 38))
	var def: Dictionary = Registry.device(a.device) if a.device != "" else {}
	var body := _body()
	body.text = render(a.body)
	if a.made and not def.is_empty(): body.text = render(a.body) + ("\n\n[color=#%s]No guide has been written for this machine yet. The figures below come from its build sheet.[/color]" % UITheme.INK_DIM.to_html(false))
	_page.add_child(body)
	if not def.is_empty(): _sheet(a.device, def)
	var also := []
	for l in a.links + backlinks(_id): if _all.has(l) and l != _id and not l in also: also.append(l)
	if also.size() > 0:
		_page.add_child(Kit.section("See also")); var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 8); f.add_theme_constant_override("v_separation", 8); _page.add_child(f)
		for l: String in also: f.add_child(UITheme.button(_all[l].title, go.bind(l)))
	_page.add_child(Kit.pad(10))
	_scroll.scroll_vertical = 0; _refresh()

func _show_home() -> void:
	_page.add_child(UITheme.label("What do you want to know?", "head", 38)); var story := Game.sys("story"); var goal: Dictionary = story.get("current") if story and story.get("current") is Dictionary else {}
	if String(goal.get("title", "")) != "":
		var now := UITheme.block(16.0, UITheme.FACE_3); _page.add_child(now); var h := UITheme.hbox(18); now.add_child(h); h.add_child(Glyph.make("goal", 34, UITheme.INK_ACTION)); var v := UITheme.vbox(2); h.add_child(Kit.grow(v))
		v.add_child(UITheme.label("Now: %s" % goal.title, "head", 26)); v.add_child(UITheme.text(str(goal.get("text", "")))); var to: String = GOAL_PAGE.get(goal.get("id", ""), "")
		if _all.has(to): var b := UITheme.button("Read about it", go.bind(to), "primary"); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(b)
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12); _page.add_child(g)
	for e: Array in FRONT:
		if not _all.has(e[0]): continue
		var b := UITheme.button("", go.bind(e[0])); b.custom_minimum_size = Vector2(0, 222); g.add_child(Kit.grow(b)); var v := UITheme.vbox(0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12); v.alignment = BoxContainer.ALIGNMENT_CENTER
		var pic := IconView.make(e[3], e[4], 112); pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(pic)
		for t: Array in [[e[1], "head", 25, UITheme.INK], [e[2], "body", 18, UITheme.INK_DIM]]: var l := UITheme.text(t[0], t[2], t[3], t[1]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var near := _around()
	if not near.is_empty():
		_page.add_child(Kit.section("Around you")); var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 10); f.add_theme_constant_override("v_separation", 10); _page.add_child(f)
		for id: String in near:
			var b := UITheme.button("", go.bind(article_for(id))); b.custom_minimum_size = Vector2(242, 62); f.add_child(b); var h := UITheme.hbox(10); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h); h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8); h.add_child(IconView.make("device", id, 46))
			var l := UITheme.text(Registry.device(id).name); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(l)
	if not _logs.is_empty():
		var l: Dictionary = _logs[-1]; _page.add_child(Kit.section("Last thing you read")); var row := UITheme.hbox(8); _page.add_child(row); row.add_child(UITheme.button(str(l.get("title", "")), go.bind("log:" + str(l.id))))
	_page.add_child(Kit.pad(10)); _scroll.scroll_vertical = 0
## Kinds of machine within a few steps, nearest first.
func _around() -> Array:
	var p := Game.player; var by := {}
	if p == null or not is_instance_valid(p) or not p.is_inside_tree(): return []
	for s: Structure in Sim.structures.values():
		for d: Device in s.devices.values():
			var m := p.global_position.distance_to(d.world_pos())
			if m < 9.0 and article_for(d.def_id) != "" and m < float(by.get(d.def_id, INF)): by[d.def_id] = m
	var out := by.keys(); out.sort_custom(func(a: String, b: String) -> bool: return by[a] < by[b])
	return out.slice(0, 8)

func _body() -> RichTextLabel:
	var body := RichTextLabel.new(); body.bbcode_enabled = true; body.fit_content = true; body.scroll_active = false; body.selection_enabled = true; body.custom_minimum_size.x = 600
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; body.meta_underlined = false; body.meta_clicked.connect(func(m: Variant) -> void: go(String(m)))
	body.add_theme_font_override("normal_font", UITheme.font("body")); body.add_theme_font_override("bold_font", UITheme.font("bold")); body.add_theme_font_override("mono_font", UITheme.font("mono"))
	body.add_theme_font_override("italics_font", UITheme.font("body")); body.add_theme_font_override("bold_italics_font", UITheme.font("bold"))
	for k in ["normal_font_size", "bold_font_size", "mono_font_size", "italics_font_size", "bold_italics_font_size"]: body.add_theme_font_size_override(k, 19)
	body.add_theme_color_override("default_color", UITheme.INK); body.add_theme_constant_override("line_separation", 7); body.add_theme_constant_override("table_h_separation", 10); body.add_theme_constant_override("table_v_separation", 6)
	return body

## A log as it was found: who wrote it and when, the text on paper, where it lay, and the ones before and after it.
func _show_log(e: Dictionary) -> void:
	var top := UITheme.vbox(0); _page.add_child(top)
	top.add_child(UITheme.label(LOGS, "label", 16, UITheme.INK_ACTION)); top.add_child(UITheme.label(str(e.get("title", "")), "head", 38))
	top.add_child(UITheme.label("%s, %s" % [e.get("author", ""), e.get("date", "")], "body", 17, UITheme.INK_DIM))
	var paper := UITheme.block(26.0, Color(0.93, 0.91, 0.84)); _page.add_child(paper)
	var body := _body(); body.add_theme_color_override("default_color", Color(0.1, 0.1, 0.1)); body.add_theme_font_override("normal_font", UITheme.font("mono")); body.add_theme_font_size_override("normal_font_size", 18)
	body.text = str(e.get("text", "")).replace("[", "[lb]"); paper.add_child(body)
	var sites := Game.sys("sites"); var where: Node = sites.site(str(e.get("site", ""))) if sites and sites.has_method("site") else null
	var foot := "Found at %s." % where.get("title") if where and str(where.get("title")) != "" else ""
	if sites and sites.has_method("log_count"): foot += ("   " if foot != "" else "") + "%d of %d logs found." % [_logs.size(), int(sites.log_count())]
	if foot != "": _page.add_child(UITheme.text(foot, 16, UITheme.INK_DIM))
	var i := _logs.find(e); var row := UITheme.hbox(8); _page.add_child(row)
	if i > 0: row.add_child(UITheme.button("Earlier: " + str(_logs[i - 1].get("title", "")), go.bind("log:" + str(_logs[i - 1].id))))
	row.add_child(UITheme.gap())
	if i >= 0 and i < _logs.size() - 1: row.add_child(UITheme.button("Later: " + str(_logs[i + 1].get("title", "")), go.bind("log:" + str(_logs[i + 1].id))))
	_page.add_child(Kit.pad(10)); _scroll.scroll_vertical = 0

## BBCode for display: links coloured, links to nowhere left as plain words, {key:action} as the key you bound.
func render(bb: String) -> String:
	var keys := RegEx.create_from_string("\\{key:([a-z_]+)\\}")
	for m in keys.search_all(bb): bb = bb.replace(m.get_string(), "[bgcolor=#%s][color=#%s][code] %s [/code][/color][/bgcolor]" % [UITheme.FACE_3.to_html(false), UITheme.INK.to_html(false), InputActions.key_name(m.get_string(1)) if InputMap.has_action(m.get_string(1)) else m.get_string(1)])
	var links := RegEx.create_from_string("\\[url=([^\\]]+)\\](.*?)\\[/url\\]")
	var out := ""; var at := 0
	for m in links.search_all(bb):
		out += bb.substr(at, m.get_start() - at); at = m.get_end()
		var to := m.get_string(1).trim_prefix("\"").trim_suffix("\"")
		out += "[url=%s][color=#%s]%s[/color][/url]" % [to, UITheme.INK_ACTION.to_html(false), m.get_string(2)] if _all.has(to) else m.get_string(2)
	return out + bb.substr(at)

## Build sheet of a machine: what it takes, what it needs, where it goes, where its lines attach, and the ones you have.
func _sheet(id: String, def: Dictionary) -> void:
	_page.add_child(Kit.section("Build sheet"))
	var h := UITheme.hbox(22); _page.add_child(h)
	var pic := UITheme.block(10.0); pic.add_child(IconView.make("device", id, 128.0)); pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(pic)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 8); h.add_child(Kit.grow(g))
	var w := float(def.get("watts", 0.0)); var sz: Vector3 = def.get("size", Vector3.ONE)
	var facts := [["Power", "Uses %s when it runs" % Fmt.watts(w) if w > 0.0 else "Needs none"]]
	if def.has("rated"): facts.append(["Makes", "Up to %s" % Fmt.watts(float(def.rated))])
	if def.has("capacity"): facts.append(["Stores", Fmt.energy(float(def.capacity))])
	if def.has("volume"): facts.append(["Holds", Fmt.litres(float(def.volume))])
	if def.has("lumens"): facts.append(["Light", "%d lumens" % int(def.lumens)])
	if def.has("max_depth"): facts.append(["Rated to", "%d m" % int(def.max_depth)])
	facts.append(["Size", "%.1f by %.1f m, %.1f m tall" % [sz.x, sz.z, sz.y]])
	facts.append(["Goes", MOUNTS.get(def.get("mount", ""), "Anywhere") + PLACES.get(def.get("place", "indoor"), "")])
	if def.get("needs_vent", false): facts.append(["Needs", "A hydrothermal vent under it"])
	if def.get("sub_only", false): facts.append(["Only", "Inside a submarine"])
	for f: Array in facts:
		g.add_child(UITheme.label(f[0], "body", 17, UITheme.INK_DIM)); g.add_child(UITheme.text(f[1], 17))
	var ports: Array = def.get("ports", [])
	if ports.size() > 0:
		g.add_child(UITheme.label("Connections", "body", 17, UITheme.INK_DIM)); var pv := UITheme.vbox(4); g.add_child(pv)
		for p: Dictionary in ports:
			var r := UITheme.hbox(8); r.add_child(Kit.Lamp.new(UITheme.NET_COLORS.get(p.type, UITheme.DIM), 12.0)); r.add_child(UITheme.label("%s, %s" % [LINES.get(p.type, p.type), String(p.name)] if String(p.name).to_lower() != String(p.type) else LINES.get(p.type, p.type), "body", 17)); pv.add_child(r)
	var cost := Assembly.full_cost(id)
	if cost.size() > 0:
		_page.add_child(UITheme.label("Made from", "bold", 17, UITheme.INK_DIM)); var c := CostRow.new(); c.names = true; _page.add_child(c); _cost = c
	_page.add_child(Kit.section("In your base")); _live = UITheme.vbox(4); _page.add_child(_live); _live_for = id

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.5; _refresh()

func _refresh() -> void:
	if _cost:
		var inv: Inventory = Game.player.get("inventory") as Inventory if Game.player and is_instance_valid(Game.player) else null
		(_cost as CostRow).put(Assembly.full_cost(_live_for), inv)
	if _live == null: return
	var mine: Array[Device] = []
	for s: Structure in Sim.structures.values():
		for d: Device in s.devices.values(): if d.def_id == _live_for and d.finished(): mine.append(d)
	if _live.get_child_count() != maxi(mine.size(), 1) or _live.get_meta("n", -1) != mine.size():
		UITheme.clear(_live); _live.set_meta("n", mine.size())
		if mine.is_empty(): _live.add_child(UITheme.text("You have not built one.", 17, UITheme.INK_DIM))
		for d in mine:
			var r := UITheme.hbox(12); _live.add_child(r); r.add_child(Pilot.make(24.0)); r.add_child(Kit.cell("", 260, "bold", 18)); r.add_child(Kit.grow(UITheme.label("", "body", 17, UITheme.INK_DIM))); r.add_child(Kit.cell("", 120, "mono", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT))
			r.add_child(UITheme.button("Open", func() -> void: if is_instance_valid(d) and _near(d) and root and root.has_method("open_device"): root.call("open_device", d), "quiet"))
	var me: Vector3 = Game.player.global_position if Game.player and is_instance_valid(Game.player) and Game.player.is_inside_tree() else Vector3.INF
	for i in mine.size():
		var d := mine[i]; var r := _live.get_child(i); var y := Explain.why(d)
		r.get_child(0).put(int(y.level) if int(y.level) > 0 or d.active else -1)
		Kit.put(r.get_child(1), d.display_name() + ("  (this one)" if d == _focus else ""), UITheme.INK_ACTION if d == _focus else UITheme.INK); Kit.put(r.get_child(2), "%s. %s" % [y.text, d.structure.name], UITheme.INK_DIM)
		Kit.put(r.get_child(3), "%d m away" % int(me.distance_to(d.world_pos())) if me != Vector3.INF else "", UITheme.INK_DIM)
		var o := r.get_child(4) as Button; o.disabled = not _near(d) or root == null or not root.has_method("open_device")
		o.tooltip_text = "Go to it, or look at it from a station console." if not _near(d) else ""

## Machines are worked where they stand; the handbook is not a remote control.
func _near(d: Device) -> bool:
	var p := Game.player
	if p == null or not is_instance_valid(p) or not p.is_inside_tree(): return false
	return p.global_position.distance_to(d.world_pos()) <= MachineWindow.REACH + Vector3(d.def.get("size", Vector3.ONE)).length() * 0.5
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or not e is InputEventKey: return
	var k := e as InputEventKey
	if k.alt_pressed and k.keycode == KEY_LEFT: go_back(); accept_event()
	elif k.alt_pressed and k.keycode == KEY_RIGHT: go_forward(); accept_event()
	elif k.ctrl_pressed and k.keycode == KEY_F: _search.grab_focus(); _search.select_all(); accept_event()
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and is_visible_in_tree():
		if e.button_index == MOUSE_BUTTON_XBUTTON1: go_back(); get_viewport().set_input_as_handled()
		elif e.button_index == MOUSE_BUTTON_XBUTTON2: go_forward(); get_viewport().set_input_as_handled()
