extends Control
## Everything drawn over the view while playing. Corners: goal top left, messages top right, what you breathe bottom left,
## what is around you bottom right. The middle stays free except for the prompt beside the crosshair.
## While a window is open only the slim line at the bottom stays, so nobody suffocates inside a menu.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Compass := preload("res://ui/widgets/compass.gd")
const Crosshair := preload("res://ui/widgets/crosshair.gd")
const Prompt := preload("res://ui/widgets/prompt.gd")
const Warnings := preload("res://ui/widgets/warnings.gd")
const Toasts := preload("res://ui/widgets/toasts.gd")
const Hotbar := preload("res://ui/widgets/hotbar.gd")
const Life := preload("res://ui/widgets/life.gd")
const Around := preload("res://ui/widgets/around.gd")
const Hint := preload("res://ui/widgets/hint.gd")
const EDGE := 34.0
const TICK := 0.1
enum Mode { PLAY, WINDOW, HIDDEN }

var mode := Mode.PLAY
var player: Node                       ## looked up from Game.player unless a test sets it
var compass: Control
var crosshair: Control
var prompt: Control
var warnings: Control
var toasts: Control
var hotbar: Control
var life: Control
var around: Control
var hint: Control
var marks := {}                        ## id -> {pos, text, glyph, color}: anyone may add marks to the compass

var _low: VBoxContainer
var _lift: Control                              ## holds the subtitles above the instruments of a helm
var _held_name: Label
var _held_for := 0.0
var _held_id := ""
var _tool_row: HBoxContainer
var _tool_sig := ""
var _tool_for := 0.0
var _say: PanelContainer
var _say_who: Label
var _say_text: Label
var _say_queue: Array = []
var _say_left := 0.0
var _goal: PanelContainer
var _goal_title: Label
var _goal_text: Label
var _goal_bar: ProgressBar
var _goal_num: Label
var _goal_sig := ""
var _goal_for := 0.0
var _mode_label: Label
var _strip: PanelContainer
var _strip_box: HBoxContainer
var _segs := {}
var _alarms := {}                      ## room alarms: id -> {id, text, level, eta}
var _tick := 0.0
var _slow := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; theme = UITheme.theme(); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	compass = Compass.new(); _pin(compass, Control.PRESET_CENTER_TOP, Vector2(0, 20))
	warnings = Warnings.new(); _pin(warnings, Control.PRESET_CENTER_TOP, Vector2(0, 92))
	toasts = Toasts.new(); _pin(toasts, Control.PRESET_TOP_RIGHT, Vector2(-EDGE, 24))
	life = Life.new(); _pin(life, Control.PRESET_BOTTOM_LEFT, Vector2(EDGE, -EDGE + 6)); around = Around.new(); _pin(around, Control.PRESET_BOTTOM_RIGHT, Vector2(-EDGE, -EDGE + 6))
	_build_goal(); _build_low(); _build_strip()
	crosshair = Crosshair.new(); add_child(crosshair)
	prompt = Prompt.new(); add_child(prompt); prompt.anchor_left = 0.5; prompt.anchor_right = 0.5; prompt.offset_left = 38.0; prompt.offset_right = 38.0
	_mode_label = UITheme.label("", "head", 21, UITheme.TEXT); _mode_label.add_theme_stylebox_override("normal", UITheme.plate()); _mode_label.visible = false; _mode_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; _low.add_child(_mode_label); _low.move_child(_mode_label, _low.get_child_count() - 4)
	Events.toast.connect(func(t: String, k: String) -> void: toasts.say(t, k)); Events.item_gained.connect(func(id: String, n: int) -> void: toasts.gained(id, n))
	Events.radio.connect(_on_radio); Events.alarm.connect(_on_alarm); Events.objective_changed.connect(_on_goal)
	Events.game_loading.connect(func(_d: Dictionary) -> void: _alarms.clear())

## Anchors a block to an edge and lets it grow towards the middle.
func _pin(c: Control, preset: Control.LayoutPreset, off: Vector2) -> void:
	add_child(c); c.set_anchors_preset(preset)
	c.offset_left = off.x; c.offset_right = off.x; c.offset_top = off.y; c.offset_bottom = off.y
	c.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(c.anchor_left * 2.0)]
	c.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(c.anchor_top * 2.0)]

func _build_goal() -> void:
	_goal = PanelContainer.new(); _goal.add_theme_stylebox_override("panel", UITheme.plate()); _goal.mouse_filter = Control.MOUSE_FILTER_IGNORE; _goal.visible = false; _goal.custom_minimum_size.x = 372; _pin(_goal, Control.PRESET_TOP_LEFT, Vector2(EDGE, 20))
	var v := UITheme.vbox(5); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; _goal.add_child(v); var h := UITheme.hbox(9); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h)
	h.add_child(Glyph.make("goal", 15, UITheme.ACCENT)); _goal_title = UITheme.text("", 21, UITheme.TEXT, "head"); h.add_child(_goal_title); _goal_num = UITheme.label("", "mono_bold", 17); h.add_child(_goal_num)
	_goal_text = UITheme.text("", 16); _goal_text.custom_minimum_size.x = 344; v.add_child(_goal_text); _goal_bar = ProgressBar.new(); _goal_bar.show_percentage = false; _goal_bar.max_value = 1.0; _goal_bar.custom_minimum_size.y = 6; v.add_child(_goal_bar)

func _build_low() -> void:
	_low = UITheme.vbox(9); _low.mouse_filter = Control.MOUSE_FILTER_IGNORE; _low.alignment = BoxContainer.ALIGNMENT_END; _pin(_low, Control.PRESET_CENTER_BOTTOM, Vector2(0, -EDGE + 8))
	_say = PanelContainer.new(); _say.add_theme_stylebox_override("panel", UITheme.plate()); _say.mouse_filter = Control.MOUSE_FILTER_IGNORE; _say.visible = false; _say.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; _low.add_child(_say)
	var v := UITheme.vbox(1); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; _say.add_child(v); _say_who = UITheme.label("", "head", 18, UITheme.ACCENT); v.add_child(_say_who); _say_text = UITheme.label("", "body", 19); _say_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(_say_text)
	hint = Hint.new(); _low.add_child(hint)
	_tool_row = UITheme.hbox(18); _tool_row.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tool_row.alignment = BoxContainer.ALIGNMENT_CENTER; _low.add_child(_tool_row)
	_held_name = UITheme.label("", "head", 21); _held_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _outline(_held_name); _low.add_child(_held_name)
	hotbar = Hotbar.new(); _low.add_child(hotbar)
	_lift = Control.new(); _lift.custom_minimum_size.y = 250.0; _lift.mouse_filter = Control.MOUSE_FILTER_IGNORE; _lift.visible = false; _low.add_child(_lift)
static func _outline(l: Label) -> void: l.add_theme_constant_override("outline_size", 7); l.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.035, 0.75))

func _build_strip() -> void:
	_strip = PanelContainer.new(); _strip.add_theme_stylebox_override("panel", UITheme.box2(Color(UITheme.BG, 0.95), UITheme.LINE, 1, 18, 7)); _strip.mouse_filter = Control.MOUSE_FILTER_IGNORE; _strip.visible = false; _pin(_strip, Control.PRESET_CENTER_BOTTOM, Vector2(0, -16))
	_strip_box = UITheme.hbox(24); _strip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _strip.add_child(_strip_box)
	for e: Array in [["o2", "O2"], ["co2", "CO2"], ["gas", "Gas"], ["pressure", "Pressure"], ["health", "Health"], ["warn", ""]]:
		var h := UITheme.hbox(7); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; _strip_box.add_child(h); var cap := UITheme.label(e[1], "body", 16, UITheme.DIM); cap.visible = e[1] != ""; h.add_child(cap)
		var g := Glyph.make("up", 11); g.visible = false; var l := UITheme.label("", "mono_bold" if e[0] != "warn" else "bold", 18 if e[0] != "warn" else 17); h.add_child(l); h.add_child(g); _segs[e[0]] = [h, l, g]

# ---- state ---------------------------------------------------------------------------------------------------------------
func set_mode(m: Mode) -> void:
	if m == mode: return
	mode = m; _layout(); _tick = 0.0
func _layout() -> void:
	var play := mode == Mode.PLAY; var steering: bool = player != null and is_instance_valid(player) and player.get("mode") == Player.Mode.HELM
	for c: Control in [compass, warnings, life, around, crosshair, _low]: c.visible = play
	if steering and Game.sys("subs"): compass.visible = false; hotbar.visible = false; around.visible = not Game.sys("subs").get("hud") is Node; crosshair.visible = false      # the helm has instruments of its own
	else: hotbar.visible = true
	_lift.visible = not hotbar.visible
	toasts.visible = mode != Mode.HIDDEN; _strip.visible = mode == Mode.WINDOW; _goal.visible = play and _goal_sig != ""
	if not play: prompt.visible = false
	_mode_label.visible = play and _mode_label.text != ""

func overlay_changed(name_: String) -> void:
	_mode_label.text = "" if name_ == "" else "Systems: %s   %s next" % [name_, InputActions.key_name("overlay")]; _layout()

func _process(dt: float) -> void:
	if player == null or not is_instance_valid(player): player = Game.player
	if player == null or not is_instance_valid(player) or not player.is_inside_tree(): _strip.visible = false; return
	_speech(dt)
	if mode == Mode.HIDDEN: return
	if mode == Mode.PLAY:
		var cam: Camera3D = player.camera
		if cam: var f := -cam.global_basis.z; if Vector2(f.x, f.z).length_squared() > 0.0004: compass.put(rad_to_deg(atan2(f.x, -f.z)))
		var foc: Dictionary = player.focus; var tool: Dictionary = player.tool_info; var b := Game.sys("builder"); var bh: Dictionary = b.hint if b and "hint" in b else {}
		crosshair.put(maxf(maxf(foc.get("progress", 0.0), tool.get("progress", 0.0)), 0.0), not foc.get("actions", []).is_empty())
		if hint.visible and not bh.is_empty(): hint.put(bh, _have)
	_tick -= dt
	if _tick > 0.0: return
	_tick = TICK; _refresh(TICK)
	_slow -= TICK
	if _slow <= 0.0: _slow = 0.5; _refresh_slow()

func _have(id: String) -> int: return player.inventory.count(id)
func _refresh(dt: float) -> void:
	if player.get("medium") == null or player.medium == null: return
	var rows: Array = [] if player.get("dead") else (player.physio.warnings() as Array).duplicate(); var ids := {}
	for w: Dictionary in rows: ids[w.id] = true
	life.refresh(player, dt); around.refresh(player, dt, ids)
	for a: Dictionary in _alarms.values(): rows.append(a)
	if rows.size() > 1: rows.sort_custom(_worse)
	warnings.put(rows, dt, Game.state != Game.State.MENU)
	if mode == Mode.WINDOW: _refresh_strip(rows); return
	_layout(); hotbar.put(player.inventory, player.held_slot)
	var b := Game.sys("builder"); var bh: Dictionary = b.hint if b and "hint" in b and b.get("active") else {}
	hint.put(bh, _have); _refresh_prompt(bh.is_empty()); _refresh_held(dt)
static func _worse(a: Dictionary, b: Dictionary) -> bool:
	if a.level != b.level: return a.level > b.level
	var x: float = a.get("eta", -1.0); var y: float = b.get("eta", -1.0)
	return (x if x >= 0.0 else 1e6) < (y if y >= 0.0 else 1e6)

## The thing under the crosshair first; what the tool reports only when there is nothing there.
func _refresh_prompt(free: bool) -> void:
	var f: Dictionary = player.focus; var t: Dictionary = player.tool_info
	if not f.is_empty(): prompt.put(f)
	elif free and str(t.get("title", "")) != "" and (t.get("title") != "Builder" or not t.get("lines", []).is_empty()): prompt.put({"title": t.title, "lines": t.get("lines", [])})
	else: prompt.put({})
func _refresh_held(dt: float) -> void:
	var s: Dictionary = player.held(); var id: String = s.get("id", "") + str(player.held_slot)
	if id != _held_id: _held_id = id; _held_for = 2.6; _held_name.text = Registry.item_name(s.id) if s.has("id") else ""
	_held_for -= dt; _held_name.modulate.a = clampf(_held_for / 0.5, 0.0, 1.0)
	var acts: Array = player.tool_info.get("actions", []) if not hint.visible else []; var sig := str(acts)
	if sig != _tool_sig:
		_tool_sig = sig; _tool_for = 9.0; UITheme.clear(_tool_row)
		for a: Dictionary in acts: var r := Prompt.key_row(a.get("key", "?"), a.get("text", ""), float(a.get("hold", 0.0)) > 0.0); _outline(r.get_child(1)); _tool_row.add_child(r)
	_tool_for -= dt; _tool_row.modulate.a = clampf(_tool_for / 0.6, 0.0, 1.0); _tool_row.visible = not acts.is_empty()
	_held_name.visible = _held_for > 0.0 or not hint.visible

func _refresh_slow() -> void:
	var m := []; var at: Vector3 = player.global_position; var home := home_pos()
	var aboard: Variant = player.get("aboard")
	if home != Vector3.INF and Vector2(home.x - at.x, home.z - at.z).length() > 14.0: m.append(_mark(at, home, "base", UITheme.TEXT, ""))
	for s: Structure in Sim.structures.values():
		if s.kind != "sub" or s == aboard or s.panels.is_empty(): continue
		var p: Vector3 = s.body.global_position if s.body and is_instance_valid(s.body) and s.body.is_inside_tree() else s.xform.origin
		if p.distance_to(at) > 12.0: m.append(_mark(at, p, "sub", UITheme.NET_COLORS.gas, ""))
	var story := Game.sys("story"); var goal: Dictionary = story.current if story and "current" in story and story.current is Dictionary else {}
	if goal.get("pos") is Vector3: m.append(_mark(at, goal.pos, "goal", UITheme.ACCENT, ""))
	if _goal_sig == "" and not goal.is_empty(): _on_goal(goal)
	for k in marks: m.append(_mark(at, marks[k].pos, marks[k].get("glyph", "dot"), marks[k].get("color", UITheme.WARN), marks[k].get("text", "")))
	var rec := Game.get_node_or_null("Recorder")
	if rec and "markers" in rec:
		for k: Dictionary in rec.markers:
			var p := Vector3(k.get("x", 0.0), at.y, k.get("z", 0.0))
			if p.distance_to(at) < 600.0: m.append(_mark(at, p, "dot", UITheme.WARN, k.get("name", "")))
	compass.set_marks(m); _goal_for -= 0.5
	if _goal.visible: _goal_text.visible = _goal_text.text != "" and _goal_for > 0.0; _goal.modulate.a = 1.0 if _goal_for > 0.0 else 0.82; _goal.reset_size()
func _mark(from: Vector3, to: Vector3, glyph: String, c: Color, text: String) -> Dictionary:
	var d := int(from.distance_to(to)); return {"bearing": Compass.bearing(from, to), "glyph": glyph, "color": c, "text": ("%s %d m" % [text, d]).strip_edges()}
## Middle of the base, or INF while there is none.
static func home_pos() -> Vector3:
	if Sim.base == null or Sim.base.compartments.is_empty(): return Vector3.INF
	var c := Sim.base.compartments[0]
	return Sim.base.to_world(Structure.cell_center(c.cells[0]))

func _refresh_strip(rows: Array) -> void:
	var s: Dictionary = life.summary; var a: Dictionary = around.summary
	if s.is_empty(): return
	_seg("o2", Show.pp(s.o2) + " kPa" if not s.none else "none", Show.level("o2", s.o2) if not s.none else 2, s.o2_dir); _seg("co2", Show.pp(s.co2) + " kPa" if not s.none else "-", Show.level("co2", s.co2), s.co2_dir)
	_segs.gas[0].visible = s.bottled; _seg("gas", Show.minutes(s.minutes) + ("" if s.minutes < 10.0 else " min"), 0 if s.minutes > 4.0 else (1 if s.minutes > 1.25 else 2), 0); _seg("pressure", Fmt.bar(a.pressure), 0, 0)
	_segs.health[0].visible = s.health < 95.0; _seg("health", "%d" % int(s.health), 0 if s.health > 60.0 else (1 if s.health > 30.0 else 2), 0); _segs.warn[0].visible = not rows.is_empty()
	if not rows.is_empty(): _seg("warn", rows[0].text + ("  +%d" % (rows.size() - 1) if rows.size() > 1 else ""), rows[0].level, 0)
	_strip.reset_size()
func _seg(id: String, t: String, level: int, dir: int) -> void:
	var l: Label = _segs[id][1]; var g: Control = _segs[id][2]; var c := UITheme.level_color(level); l.text = t; l.add_theme_color_override("font_color", c); g.visible = dir != 0
	if dir != 0: g.glyph = "up" if dir > 0 else "down"; g.tint = c

# ---- events ---------------------------------------------------------------------------------------------------------------
func _on_alarm(id: String, text: String, level: int) -> void:
	if level <= 0: _alarms.erase(id)
	else: _alarms[id] = {"id": "room_" + id, "text": text.trim_suffix("."), "level": level, "eta": -1.0}
func _on_radio(who: String, text: String) -> void:
	if _say_queue.size() < 12: _say_queue.append([who, text])
func _speech(dt: float) -> void:
	_say_left -= dt
	if _say_left > 0.0: _say.modulate.a = clampf(_say_left / 0.35, 0.0, 1.0); return
	if _say_queue.is_empty(): _say.visible = false; return
	var s: Array = _say_queue.pop_front(); var on := true
	if ResourceLoader.exists("res://main/settings.gd"): on = load("res://main/settings.gd").value("comfort/subtitles") != false
	_say_who.text = s[0]; _say_who.visible = s[0] != ""; _say_text.text = s[1]; _say_text.custom_minimum_size.x = clampf(UITheme.font("body").get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 4.0, 120.0, 760.0)
	_say.visible = on; _say.modulate.a = 1.0; _say_left = clampf(1.8 + (s[1] as String).length() * 0.058, 2.8, 12.0)
func _on_goal(o: Dictionary) -> void:
	if o.is_empty() or str(o.get("title", "")) == "": _goal_sig = ""; _goal.visible = false; return
	var sig := str(o.get("id", "")) + str(o.get("title", ""))
	if sig != _goal_sig or _goal_text.text != str(o.get("text", "")): _goal_sig = sig; _goal_for = 22.0
	_goal_title.text = o.title; _goal_text.text = o.get("text", ""); var top := float(o.get("goal", 0.0)); var now := float(o.get("progress", 0.0)); _goal_bar.visible = top > 1.0; _goal_num.visible = top > 1.0
	if top > 1.0: _goal_bar.value = clampf(now / top, 0.0, 1.0); _goal_num.text = "%s/%s" % [Show.plain(now), Show.plain(top)]
	_goal.visible = mode == Mode.PLAY; _goal_text.visible = _goal_text.text != "" and _goal_for > 0.0; _goal.reset_size()
