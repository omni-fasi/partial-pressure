extends UIWindow
## The journal: what the diver knows so far, on five pages.
##   Goals       the story's chapter and objective, and leads: places heard of, tapes to read, plans still missing
##   Places      wrecks, sites and caves found or heard of, with depth, distance and bearing (Progress.places())
##   Blueprints  known x of y, where each was found; the rest as "Unknown" with a line on where such plans are found
##   Logs        what was read, filed by the place it was found
##   Life        creatures, plants and minerals scanned (Game.flags.scanned, kept by the finds banner)
## Keys 1 to 5 change the page; the journal key or Esc closes. open("journal", {tab, log}) opens a page or a log.
const Kit := preload("res://ui/widgets/kit.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const IconView := preload("res://ui/widgets/icon_view.gd")
const Progress := preload("res://data/items/progress.gd")
const TABS := [["goals", "Goals"], ["places", "Places"], ["blueprints", "Blueprints"], ["logs", "Logs"], ["life", "Life and minerals"]]
const CHAPTERS := ["Survive", "Look around", "Deeper", "Haldane", "KESTREL"]
const FAUNA := "res://world/fauna.gd"
const PLANTS := "res://world/creatures/plant_models.gd"
const PAPER := Color(0.93, 0.91, 0.84, 0.97)
const PAPER_INK := Color(0.11, 0.11, 0.10)
const PAPER_DIM := Color(0.36, 0.34, 0.30)
const NOT_MINERALS := ["salvage", "kelp_fiber", "data_tape"]
static var _tab := "goals"                ## remembered between openings

var _tabs := {}
var _body: VBoxContainer
var _sum: Label
var _log := ""                            ## log open on the Logs page
var _paper: VBoxContainer
var _log_buttons := {}
var _t := 0.0
var _sig := ""

func _init() -> void: super(); window_title = "Journal"; min_size = Vector2(1520, 0); tall = 760.0; toggle_action = "journal"

func open(args: Dictionary) -> void:
	Progress.ensure_locks()
	if args.has("tab"): _tab = String(args.tab)
	if args.has("log"): _tab = "logs"; _log = String(args.log)
	_sum = UITheme.label("", "body", 16, UITheme.INK_DIM); add_header(_sum)
	var cols := UITheme.hbox(20); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(cols)
	var side := UITheme.vbox(3); side.custom_minimum_size.x = 260; cols.add_child(side)
	for i in TABS.size():
		var t: Array = TABS[i]; var b := Tab.new(); b.setup(t[1], str(i + 1)); b.pressed.connect(func() -> void: _go(t[0]); Sfx.play("ui_click")); side.add_child(b); _tabs[t[0]] = b
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(fill)
	side.add_child(UITheme.text("Keys 1 to 5 change the page.", 15, UITheme.INK_DIM))
	_body = UITheme.vbox(12); Kit.grow(_body, true, true); cols.add_child(_body)
	_go(_tab if _tabs.has(_tab) else "goals")
	if _tabs.has(_tab): (_tabs[_tab] as Control).grab_focus()

func _go(tab: String) -> void:
	_tab = tab; _sig = _signature()
	for k: String in _tabs: _tabs[k].set_on(k == tab)
	var at: Control = _tabs.get(tab)
	if at and at.is_inside_tree() and get_viewport().gui_get_focus_owner() is Tab: at.grab_focus()
	UITheme.clear(_body); _log_buttons.clear(); _paper = null
	match tab:
		"goals": _goals()
		"places": _places()
		"blueprints": _blueprints()
		"logs": _logs()
		"life": _life()
	_summary()

## Pages are rebuilt only when what they show has changed.
func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 1.0
	var s := _signature()
	if s != _sig: _go(_tab)
func _signature() -> String:
	var st := Game.sys("story"); var cur: Variant = st.get("current") if st else null
	return "%d|%d|%d|%d|%s" % [Game.known.size(), _all_logs().size(), (Game.flags.get("scanned", {}) as Dictionary).size(), Progress.places().size(), str(cur.get("id", "")) + str(cur.get("progress", 0)) if cur is Dictionary else ""]

func _summary() -> void:
	var bps := Progress.all_blueprints(); var known := bps.filter(func(b: String) -> bool: return Game.known.has(b)).size()
	_sum.text = "Day %d    %d of %d blueprints    %d places    %d logs" % [Game.day(), known, bps.size(), Progress.places().filter(func(x: Dictionary) -> bool: return x.found).size(), _all_logs().size()]
	for i in TABS.size():
		var id: String = TABS[i][0]; var n := ""
		match id:
			"places": n = str(Progress.places().size())
			"blueprints": n = "%d/%d" % [known, bps.size()]
			"logs": n = str(_all_logs().size())
			"life": n = str(_scanned_count())
		_tabs[id].count(n)

# ------------------------------------------------------------------------------------------------- where things are
func me() -> Vector3:
	var p: Node = Game.player
	if p and is_instance_valid(p) and p is Node3D and (p as Node3D).is_inside_tree(): return (p as Node3D).global_position
	return Sim.base.xform.origin if Sim.base else Vector3.ZERO
static func bearing(from: Vector3, to: Vector3) -> int: return int(fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0))
static func flat(a: Vector3, b: Vector3) -> float: return Vector2(b.x - a.x, b.z - a.z).length()
static func far_text(from: Vector3, to: Vector3) -> String: return "%d m, bearing %03d" % [int(flat(from, to)), bearing(from, to)]
static func kind_name(kind: String) -> String: return String(Progress.KIND_NAMES.get(kind, kind.replace("_", " ").capitalize()))
func _map_button(at: Vector3) -> Button:
	var b := UITheme.button("Map", func() -> void: if root: root.open("map", {"at": at}), "quiet"); b.tooltip_text = "Show it on the sonar map"
	return b
func _head_row(text: String, size := 26) -> Label: var l := UITheme.label(text, "head", size); _body.add_child(l); return l

# ------------------------------------------------------------------------------------------------- goals
func _goals() -> void:
	var v := UITheme.vbox(14); _body.add_child(UITheme.fit(v, 640.0))
	var story := Game.sys("story"); var cur: Dictionary = story.get("current") if story and story.get("current") is Dictionary else {}
	var ch := chapter(story, cur)
	if not ch.is_empty():
		v.add_child(UITheme.label(("Chapter %d" % ch[0]) if int(ch[0]) > 0 else "Chapter", "label", 20, UITheme.INK_ACTION))
		if String(ch[1]) != "": v.add_child(UITheme.label(String(ch[1]), "head", 36))
	var b := UITheme.block(18.0); v.add_child(b); var bv := UITheme.vbox(8); b.add_child(bv)
	if cur.is_empty() or String(cur.get("title", "")) == "":
		bv.add_child(UITheme.label("No objective", "head", 26)); bv.add_child(UITheme.text("Nothing asks anything of you right now. The sea is yours.", 18, UITheme.INK_DIM))
	else:
		var h := UITheme.hbox(10); bv.add_child(h); h.add_child(Glyph.make("goal", 22, UITheme.INK_ACTION)); var t := UITheme.text(String(cur.title), 28, UITheme.INK, "head"); h.add_child(t)
		bv.add_child(UITheme.text(String(cur.get("text", "")), 18))
		var goal := float(cur.get("goal", 0.0))
		if goal > 1.0:
			var ph := UITheme.hbox(12); bv.add_child(ph); var bar := ProgressBar.new(); bar.max_value = 1.0; bar.show_percentage = false; bar.custom_minimum_size = Vector2(320, 8); bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.value = clampf(float(cur.get("progress", 0.0)) / goal, 0.0, 1.0); ph.add_child(bar); ph.add_child(UITheme.label("%d of %d" % [int(cur.get("progress", 0.0)), int(goal)], "mono", 16))
		if cur.get("pos") is Vector3:
			var at: Vector3 = cur.pos; var wh := UITheme.hbox(12); bv.add_child(wh)
			wh.add_child(UITheme.label("%s, %s down" % [far_text(me(), at), Fmt.depth(at.y)], "mono", 16, UITheme.INK_DIM)); wh.add_child(_map_button(at))
	# leads: what the journal can point at
	v.add_child(Kit.section("Leads", 22)); var leads := _leads()
	if leads.is_empty(): v.add_child(UITheme.text("Nothing open. Listen to the radio, read what you find, and watch the sonar.", 17, UITheme.INK_DIM))
	for l: Dictionary in leads:
		var h := UITheme.hbox(12); v.add_child(h); h.add_child(Pilot.make(22.0, l.lamp)); h.add_child(UITheme.text(l.text, 17))
		if l.has("at"): h.add_child(_map_button(l.at))
	var done := _done_titles()
	if not done.is_empty():
		v.add_child(Kit.section("Done", 22)); var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 22); g.add_theme_constant_override("v_separation", 6); v.add_child(g)
		for t: String in done: g.add_child(UITheme.label(t, "body", 16, UITheme.INK_DIM))

## [number, title] of the story's chapter, from whatever the story offers; [] when it says nothing about chapters.
static func chapter(story: Node, cur: Dictionary) -> Array:
	if story == null: return []
	var n := 0; var title := ""
	for v: Variant in [cur.get("chapter"), story.get("chapter")]:
		if v is int or v is float: n = int(v) if n == 0 else n
		elif v is Dictionary:
			n = int((v as Dictionary).get("n", (v as Dictionary).get("number", n))); title = String((v as Dictionary).get("title", title))
		elif v is String and String(v) != "": title = String(v)
	if title == "" and cur.get("chapter_title") is String: title = String(cur.chapter_title)
	if title == "" and story.has_method("chapter_title"): title = String(story.call("chapter_title"))
	if title == "" and n >= 1 and n <= CHAPTERS.size(): title = CHAPTERS[n - 1]
	if n == 0 and title == "": return []
	return [n, title]

func _leads() -> Array:
	var out: Array = []; var at := me()
	var heard := Progress.places().filter(func(x: Dictionary) -> bool: return not x.found)
	heard.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return flat(at, a.pos) < flat(at, b.pos))
	for x: Dictionary in heard.slice(0, 4):
		out.append({"text": "Heard of: %s. %s, about %s down." % [x.name, far_text(at, x.pos), Fmt.depth(x.pos.y)], "lamp": 1, "at": x.pos})
	var p: Node = Game.player; var inv: Inventory = p.get("inventory") as Inventory if p and is_instance_valid(p) else null
	var tapes := inv.count(Progress.TAPE) if inv else 0; var bench := _has_bench()
	if tapes > 0:
		out.append({"text": "You carry %d data %s. %s" % [tapes, "tape" if tapes == 1 else "tapes", "The research bench reads them." if bench else "A research bench reads them: build menu, Making things."], "lamp": 0})
	var left := Progress.research_left()
	if left > 0 and (bench or tapes > 0): out.append({"text": "Tapes still hold %d plans and fragments." % left, "lamp": -1})
	var missing := Progress.all_blueprints().filter(func(b: String) -> bool: return not Game.known.has(b)).size()
	if missing > 0: out.append({"text": "%d blueprints still to find. The Blueprints page says where such plans turn up." % missing, "lamp": -1})
	return out
static func _has_bench() -> bool:
	for s: Structure in Sim.structures.values():
		for d: Device in s.devices.values(): if d.def_id == "research_bench": return true
	return false
func _done_titles() -> Array[String]:
	var st := Game.sys("story"); var out: Array[String] = []
	if st == null: return out
	var done: Variant = st.get("done"); var list: Variant = st.get("_objectives")
	if not done is Dictionary or not list is Array: return out
	for o: Variant in list:
		if o is Dictionary and (done as Dictionary).has(o.get("id", "")): out.append(String(o.get("title", "")))
	return out

# ------------------------------------------------------------------------------------------------- places
func _places() -> void:
	var at := me(); var ps := Progress.places()
	ps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.found and not b.found or a.found == b.found and flat(at, a.pos) < flat(at, b.pos))
	var found := ps.filter(func(x: Dictionary) -> bool: return x.found).size()
	_head_row("%d found, %d heard of" % [found, ps.size() - found])
	if ps.is_empty():
		_body.add_child(UITheme.text("Nothing yet. Wrecks, caves and old works are listed here once you have seen them, or heard where they are on the radio, in a log or on the sonar.", 18, UITheme.INK_DIM)); return
	var hdr := UITheme.hbox(12); _body.add_child(hdr); hdr.add_child(Kit.pad(16))
	for c: Array in [["Place", 380], ["Kind", 210], ["Depth", 90], ["Distance", 110], ["Bearing", 90]]: hdr.add_child(Kit.cell(c[0], c[1], "body", 18, UITheme.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT if c[0] in ["Depth", "Distance", "Bearing"] else HORIZONTAL_ALIGNMENT_LEFT))
	var v := UITheme.vbox(4); _body.add_child(UITheme.fit(v, 640.0))
	for x: Dictionary in ps:
		var h := UITheme.hbox(12); v.add_child(h)
		if x.found: h.add_child(Kit.Lamp.new(Progress.place_color(x), 16.0))
		else: var q := UITheme.label("?", "head", 20, UITheme.INK_WARN); q.custom_minimum_size.x = 16; q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(q)
		h.add_child(Kit.cell(String(x.name), 380, "body", 18, UITheme.INK if x.found else UITheme.INK_WARN))
		h.add_child(Kit.cell(kind_name(String(x.kind)) + ("" if x.found else ", heard of"), 210, "body", 18, UITheme.INK_DIM))
		h.add_child(Kit.cell(Fmt.depth(x.pos.y), 90, "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(Kit.cell("%d m" % int(flat(at, x.pos)), 110, "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(Kit.cell("%03d" % bearing(at, x.pos), 90, "mono", 18, UITheme.INK, HORIZONTAL_ALIGNMENT_RIGHT))
		h.add_child(Kit.pad(6)); h.add_child(_map_button(x.pos))

# ------------------------------------------------------------------------------------------------- blueprints
func _blueprints() -> void:
	var all := Progress.all_blueprints(); var known := all.filter(func(b: String) -> bool: return Game.known.has(b)).size()
	var top := UITheme.hbox(16); _body.add_child(top); top.add_child(UITheme.label("%d of %d known" % [known, all.size()], "head", 26))
	var bar := ProgressBar.new(); bar.max_value = 1.0; bar.value = known / maxf(all.size(), 1.0); bar.show_percentage = false; bar.custom_minimum_size = Vector2(260, 8); bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(bar)
	var left := Progress.research_left(); top.add_child(UITheme.gap())
	top.add_child(UITheme.label("Still on data tapes: %d" % left if left > 0 else "The tapes hold nothing more", "body", 16, UITheme.INK_DIM))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); _body.add_child(UITheme.fit(g, 640.0))
	var order: Array[String] = []                       # known first, both halves in table order
	for k in 2: for bp: String in all: if Game.known.has(bp) == (k == 0): order.append(bp)
	for bp: String in order:
		var b := UITheme.block(12.0, UITheme.FACE_2 if Game.known.has(bp) else UITheme.FACE); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.x = 540; g.add_child(b)
		var h := UITheme.hbox(14); b.add_child(h); var v := UITheme.vbox(3); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if Game.known.has(bp):
			var u := Progress.unlocks(bp); var first := String(u[0]) if not u.is_empty() else ""
			if first != "": h.add_child(IconView.make(_icon_kind(first), first, 56))
			h.add_child(v); var e: Dictionary = Game.known[bp]
			var th := UITheme.hbox(8); v.add_child(th); var n := UITheme.label(Progress.name_of(bp), "head", 22); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; th.add_child(n); th.add_child(UITheme.label("Day %d" % (int(float(e.get("t", 0.0)) / Defs.DAY_LENGTH) + 1), "body", 15, UITheme.INK_DIM))
			var names := u.map(func(id: String) -> String: return Progress.thing_name(id)); var made := Progress.made_at(bp)
			if names.size() == 1 and String(names[0]).to_lower() == Progress.name_of(bp).to_lower(): v.add_child(UITheme.text(made, 16))
			elif not names.is_empty():
				var line := String(names[0])
				for i in range(1, names.size()): line += ", " + Fmt.low(names[i])
				v.add_child(UITheme.text("%s. %s" % [line, made], 16))
			var from := String(e.get("from", ""))
			v.add_child(UITheme.text("Read off a data tape." if from == Progress.TAPE_FROM else ("Found: %s." % from.trim_suffix(".") if from != "" else "Known."), 15, UITheme.INK_DIM))
		else:
			var lk := Control.new(); lk.custom_minimum_size = Vector2(56, 56); lk.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(lk); var gl := Glyph.make("lock", 26, UITheme.INK_DIM); gl.position = Vector2(15, 15); lk.add_child(gl)
			h.add_child(v); v.add_child(UITheme.label("Unknown", "head", 22, UITheme.INK_DIM)); v.add_child(UITheme.text(Progress.hint_of(bp), 16))
static func _icon_kind(id: String) -> String:
	if Registry.devices.has(id): return "device"
	if Registry.panels.has(id): return "panel"
	return "item"

# ------------------------------------------------------------------------------------------------- logs
## Every log read, from the sites and off the tapes, oldest first, each once.
static func _all_logs() -> Array:
	var out: Array = []; var seen := {}
	var s := Game.sys("sites")
	if s and s.has_method("logs_read"):
		for e: Dictionary in s.call("logs_read"): seen[e.get("id", "")] = true; out.append(e)
	for e: Dictionary in Progress.tape_logs_read():
		if not seen.has(e.id): seen[e.id] = true; out.append(e)
	return out
static func _log_total() -> int:
	var s := Game.sys("sites"); var n := 0
	if s and s.has_method("log_count"): n = int(s.call("log_count"))
	if s == null or not s.has_method("log_entry") or (s.call("log_entry", Progress.TAPE_LOGS[0]) as Dictionary).is_empty(): n += Progress.TAPE_LOGS.size()
	return n
## The place a log was found at, by its `site` (a site, poi or cave id, or "tapes").
static func place_name(site_id: String) -> String:
	if site_id == "tapes": return "Data tapes"
	if site_id == "": return "Elsewhere"
	var s := Game.sys("sites")
	if s and s.has_method("site"):
		var n: Variant = s.call("site", site_id)
		if n is Node and "title" in n: return String(n.title)
	for x: Dictionary in Progress.places(true): if x.id == site_id: return String(x.name)
	return site_id.replace("_", " ").capitalize()

func _logs() -> void:
	var logs := _all_logs()
	_head_row("%d of %d read" % [logs.size(), maxi(_log_total(), logs.size())])
	if logs.is_empty():
		_body.add_child(UITheme.text("Nothing read yet. Papers, boards and tapes in the wrecks are logs. What they say is kept here.", 18, UITheme.INK_DIM)); return
	var cols := UITheme.hbox(18); cols.size_flags_vertical = Control.SIZE_EXPAND_FILL; _body.add_child(cols)
	var list := UITheme.vbox(2); var sc := UITheme.fit(list, 640.0); sc.custom_minimum_size.x = 440; sc.size_flags_horizontal = Control.SIZE_FILL; cols.add_child(sc)
	var by := {}; var order: Array[String] = []
	for e: Dictionary in logs:
		var site := String(e.get("site", "")); if not by.has(site): by[site] = []; order.append(site)
		by[site].append(e)
	for site: String in order:
		list.add_child(Kit.section(place_name(site), 19, 8))
		for e: Dictionary in by[site]:
			var id := String(e.get("id", "")); var b := UITheme.button(String(e.get("title", id)), func() -> void: _show_log(id), "quiet"); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true
			b.add_theme_color_override("font_color", UITheme.INK); b.add_theme_font_size_override("font_size", 18); list.add_child(b); _log_buttons[id] = b
	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", UITheme.box(PAPER, Color(0.55, 0.5, 0.4), 1, 2, 28.0)); Kit.grow(card, true, false); card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; card.custom_minimum_size.y = 460; cols.add_child(card)      # a sheet as long as its text
	_paper = UITheme.vbox(10); card.add_child(_paper)
	if not _log_buttons.has(_log): _log = String(logs[-1].get("id", ""))
	_show_log(_log)
func _show_log(id: String) -> void:
	if _paper == null: return
	_log = id; UITheme.clear(_paper); var e: Dictionary = {}
	for x: Dictionary in _all_logs(): if String(x.get("id", "")) == id: e = x
	for k: String in _log_buttons: (_log_buttons[k] as Button).add_theme_color_override("font_color", UITheme.INK_ACTION if k == id else UITheme.INK)
	if e.is_empty(): return
	_paper.add_child(UITheme.label(String(e.get("title", "")), "head", 30, PAPER_INK))
	_paper.add_child(UITheme.label("%s  ·  %s  ·  %s" % [e.get("author", ""), e.get("date", ""), place_name(String(e.get("site", "")))], "body", 15, PAPER_DIM))
	var rule := ColorRect.new(); rule.color = Color(0.3, 0.27, 0.22, 0.4); rule.custom_minimum_size = Vector2(0, 1); _paper.add_child(rule)
	_paper.add_child(UITheme.text(String(e.get("text", "")), 19, PAPER_INK))

# ------------------------------------------------------------------------------------------------- life and minerals
## {id: [name, note]} of every creature and plant there is to scan.
static func life_table() -> Dictionary:
	var out := {}
	for e: Array in [[FAUNA, "INFO"], [PLANTS, "INFO"]]:
		if not ResourceLoader.exists(e[0]): continue
		var s := load(e[0]) as GDScript
		var info: Variant = s.get_script_constant_map().get(e[1]) if s else null
		if not info is Dictionary: continue
		for id: String in info:
			var d: Dictionary = info[id]
			if d.has("note"): out[id] = [String(d.get("name", id)), String(d.note)]
	return out
## {id: [name, note]} of every mineral: raw items, less salvage and kelp.
static func mineral_table() -> Dictionary:
	var out := {}
	for id: String in Registry.items:
		var d: Dictionary = Registry.items[id]
		if String(d.get("cat", "")) == "raw" and not NOT_MINERALS.has(id): out[id] = [String(d.get("name", id)), String(d.get("desc", ""))]
	return out
static func _scanned_count() -> int:
	var s: Dictionary = Game.flags.get("scanned", {}); var n := 0; var life := life_table(); var min_ := mineral_table()
	for id: String in s: n += int(life.has(id) or min_.has(id))
	return n

func _life() -> void:
	var s: Dictionary = Game.flags.get("scanned", {})
	var v := UITheme.vbox(12); _body.add_child(UITheme.fit(v, 640.0))
	v.add_child(UITheme.text("Hold the scanner on anything for a moment. What it learns is kept here.", 16, UITheme.INK_DIM))
	for part: Array in [["Life", life_table(), "item"], ["Minerals", mineral_table(), "item"]]:
		var table: Dictionary = part[1]; var have: Array = table.keys().filter(func(id: String) -> bool: return s.has(id))
		have.sort_custom(func(a: String, b: String) -> bool: return float(s[a]) < float(s[b]))
		v.add_child(Kit.section("%s   %d of %d" % [part[0], have.size(), table.size()], 22))
		if have.is_empty(): v.add_child(UITheme.text("Nothing scanned yet.", 16, UITheme.INK_DIM))
		var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 8); v.add_child(g)
		for id: String in have:
			var b := UITheme.block(10.0); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.x = 540; g.add_child(b); var h := UITheme.hbox(12); b.add_child(h)
			if part[0] == "Minerals": h.add_child(IconView.make("item", id, 44))
			var tv := UITheme.vbox(2); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(tv)
			tv.add_child(UITheme.label(String(table[id][0]), "head", 20)); tv.add_child(UITheme.text(String(table[id][1]), 15, UITheme.INK_DIM))
		var unknown := table.size() - have.size()
		if unknown > 0 and not have.is_empty(): v.add_child(UITheme.label("%d not yet scanned." % unknown, "body", 16, UITheme.INK_DIM))

# ------------------------------------------------------------------------------------------------- keys
func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.is_pressed() or e.is_echo() or not (e is InputEventKey): return
	var k: int = (e as InputEventKey).keycode
	if k >= KEY_1 and k < KEY_1 + TABS.size(): _go(TABS[k - KEY_1][0]); Sfx.play("ui_click"); get_viewport().set_input_as_handled()

class Tab extends Button:
	var _count: Label
	func setup(t: String, key: String) -> void:
		alignment = HORIZONTAL_ALIGNMENT_LEFT; text = "%s   %s" % [key, t]; focus_mode = Control.FOCUS_ALL; custom_minimum_size.y = 46
		_count = UITheme.label("", "mono", 15, UITheme.INK_DIM); _count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); _count.position.x -= 14; _count.mouse_filter = Control.MOUSE_FILTER_IGNORE; _count.grow_horizontal = Control.GROW_DIRECTION_BEGIN; add_child(_count)
		set_on(false)
	func count(n: String) -> void: _count.text = n; _count.reset_size(); _count.position.x = size.x - _count.size.x - 14.0 if size.x > 0.0 else _count.position.x
	func set_on(on: bool) -> void:
		var s := UITheme.box2(UITheme.FACE_3 if on else Color.TRANSPARENT, UITheme.ACCENT, 0, 14, 8); s.border_width_left = 3 if on else 0
		add_theme_stylebox_override("normal", s); add_theme_stylebox_override("hover", s if on else UITheme.box2(UITheme.FACE_2, Color.TRANSPARENT, 0, 14, 8)); add_theme_stylebox_override("focus", UITheme.box2(Color.TRANSPARENT, Color(UITheme.ACCENT, 0.7), 1, 14, 8))
		add_theme_color_override("font_color", UITheme.INK if on else UITheme.INK_DIM)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and _count: _count.position.x = size.x - _count.size.x - 14.0
