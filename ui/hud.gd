extends Control
## Everything drawn over the view while playing. Air and depth stand bottom left, always. The rest comes when it matters and leaves again:
## warnings top middle, the goal top left for a few seconds, messages top right, the room bottom right, the things in reach at the bottom.
## While a window is open only a warning line stays, and only when there is something to warn about.
const Show := preload("res://ui/widgets/show.gd")
const Glyph := preload("res://ui/widgets/glyph.gd")
const Compass := preload("res://ui/widgets/compass.gd")
const Crosshair := preload("res://ui/widgets/crosshair.gd")
const Spot := preload("res://ui/widgets/spot.gd")
const Prompt := preload("res://ui/widgets/prompt.gd")
const Warnings := preload("res://ui/widgets/warnings.gd")
const Toasts := preload("res://ui/widgets/toasts.gd")
const Hotbar := preload("res://ui/widgets/hotbar.gd")
const Life := preload("res://ui/widgets/life.gd")
const Around := preload("res://ui/widgets/around.gd")
const Hint := preload("res://ui/widgets/hint.gd")
const PowerWatch := preload("res://ui/widgets/power_watch.gd")
const Lamp := preload("res://ui/widgets/lamp.gd")
const EDGE := 30.0
const GOAL_FOR := 8.0                  ## s the goal stays after it changed
const TAPE_FOR := 5.0                  ## s the heading tape stays after looking at the map
const HOT_FOR := 2.0                   ## s the things in reach stay after a change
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
var _goal_step := ""
var _goal_for := 0.0
var _mode_label: Label
var _goal_key: HBoxContainer
var goal_held := false                 ## the journal key is down: show the goal
var _spot: Spot
var _top: VBoxContainer                 ## where the radio is read at a helm: low down it would lie over the instruments
var _strip: PanelContainer             ## the worst warning, under an open window
var _strip_row: Control
var _tape_for := 0.0
var _tape_wanted := false
var _hot_for := 6.0
var _hot_sig := []
var _power := PowerWatch.new()
var _alarms := {}                      ## room alarms: id -> {id, text, level, eta}
var _tick := 0.0
var _slow := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; theme = UITheme.theme(); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	compass = Compass.new(); _pin(compass, Control.PRESET_CENTER_TOP, Vector2(0, 20))
	warnings = Warnings.new(); _pin(warnings, Control.PRESET_CENTER_TOP, Vector2(0, 92))
	toasts = Toasts.new(); _pin(toasts, Control.PRESET_TOP_RIGHT, Vector2(-EDGE, 24))
	life = Life.new(); _pin(life, Control.PRESET_BOTTOM_LEFT, Vector2(EDGE, -EDGE + 4)); around = Around.new(); _pin(around, Control.PRESET_BOTTOM_RIGHT, Vector2(-EDGE, -EDGE + 4))
	_build_goal(); _build_low(); _build_strip()
	_spot = Spot.new(); add_child(_spot); _top = UITheme.vbox(0); _top.mouse_filter = Control.MOUSE_FILTER_IGNORE; _pin(_top, Control.PRESET_CENTER_TOP, Vector2(0, 20))
	crosshair = Crosshair.new(); add_child(crosshair)
	prompt = Prompt.new(); add_child(prompt); prompt.anchor_left = 0.5; prompt.anchor_right = 0.5; prompt.offset_left = 38.0; prompt.offset_right = 38.0
	_mode_label = UITheme.label("", "head", 24, UITheme.TEXT); _mode_label.add_theme_stylebox_override("normal", UITheme.plate()); _mode_label.visible = false; _mode_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; _low.add_child(_mode_label); _low.move_child(_mode_label, _low.get_child_count() - 4)
	Events.toast.connect(func(t: String, k: String) -> void: toasts.say(t, k)); Events.item_gained.connect(func(id: String, n: int) -> void: toasts.gained(id, n))
	Events.radio.connect(_on_radio); Events.alarm.connect(_on_alarm); Events.objective_changed.connect(_on_goal)
	Events.game_loading.connect(func(_d: Dictionary) -> void: _alarms.clear())
	Events.game_started.connect(func(is_new: bool) -> void: if is_new: _power._low = true)       # the lander's battery starts low, no news

## Anchors a block to an edge and lets it grow towards the middle.
func _pin(c: Control, preset: Control.LayoutPreset, off: Vector2) -> void:
	add_child(c); c.set_anchors_preset(preset)
	c.offset_left = off.x; c.offset_right = off.x; c.offset_top = off.y; c.offset_bottom = off.y
	c.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(c.anchor_left * 2.0)]
	c.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][int(c.anchor_top * 2.0)]

func _build_goal() -> void:
	_goal = PanelContainer.new(); var box := UITheme.plate().duplicate() as StyleBoxFlat; box.border_width_left = 7; box.border_color = UITheme.ACCENT; box.set_content_margin_all(14.0); box.content_margin_left = 20; _goal.add_theme_stylebox_override("panel", box)
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE; _goal.visible = false; _goal.custom_minimum_size.x = 430; _pin(_goal, Control.PRESET_TOP_LEFT, Vector2(EDGE, 24))
	var v := UITheme.vbox(7); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; _goal.add_child(v); var h := UITheme.hbox(9); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h)
	_goal_title = UITheme.text("", 27, UITheme.TEXT, "head"); h.add_child(_goal_title); _goal_num = UITheme.label("", "bold", 22, UITheme.ACCENT); h.add_child(_goal_num)
	_goal_text = UITheme.text("", 19); _goal_text.custom_minimum_size.x = 390; v.add_child(_goal_text); _goal_bar = ProgressBar.new(); _goal_bar.show_percentage = false; _goal_bar.max_value = 1.0; _goal_bar.custom_minimum_size.y = 10; v.add_child(_goal_bar)
	_goal_key = Prompt.key_row(InputActions.key_name("journal"), "Hold to see this again"); (_goal_key.get_child(1) as Label).add_theme_color_override("font_color", UITheme.DIM); (_goal_key.get_child(1) as Label).add_theme_font_size_override("font_size", 18); v.add_child(_goal_key)

func _build_low() -> void:
	_low = UITheme.vbox(9); _low.mouse_filter = Control.MOUSE_FILTER_IGNORE; _low.alignment = BoxContainer.ALIGNMENT_END; _pin(_low, Control.PRESET_CENTER_BOTTOM, Vector2(0, -EDGE + 8))
	_say = PanelContainer.new(); _say.add_theme_stylebox_override("panel", UITheme.plate()); _say.mouse_filter = Control.MOUSE_FILTER_IGNORE; _say.visible = false; _say.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; _low.add_child(_say)
	var v := UITheme.vbox(1); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; _say.add_child(v); _say_who = UITheme.label("", "head", 22, UITheme.ACCENT); v.add_child(_say_who); _say_text = UITheme.label("", "body", 21); _say_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(_say_text)
	hint = Hint.new(); _low.add_child(hint)
	_tool_row = UITheme.hbox(18); _tool_row.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tool_row.alignment = BoxContainer.ALIGNMENT_CENTER; _low.add_child(_tool_row)
	_held_name = UITheme.label("", "head", 25); _held_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _outline(_held_name); _low.add_child(_held_name)
	hotbar = Hotbar.new(); _low.add_child(hotbar)
	_lift = Control.new(); _lift.custom_minimum_size.y = 250.0; _lift.mouse_filter = Control.MOUSE_FILTER_IGNORE; _lift.visible = false; _low.add_child(_lift)
static func _outline(l: Label) -> void: l.add_theme_constant_override("outline_size", 7); l.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.035, 0.75))

func _build_strip() -> void:
	_strip = PanelContainer.new(); _strip.add_theme_stylebox_override("panel", StyleBoxEmpty.new()); _strip.mouse_filter = Control.MOUSE_FILTER_IGNORE; _strip.visible = false; _pin(_strip, Control.PRESET_CENTER_BOTTOM, Vector2(0, -8)); _strip.z_index = 1      # over the shade of the window
	_strip_row = Warnings.Row.new(); _strip.add_child(_strip_row)

# ---- state ---------------------------------------------------------------------------------------------------------------
func set_mode(m: Mode) -> void:
	if m == mode: return
	mode = m; _layout(); _tick = 0.0
func _layout() -> void:
	var play := mode == Mode.PLAY; var steering: bool = player != null and is_instance_valid(player) and player.get("mode") == Player.Mode.HELM
	for c: Control in [warnings, life, around, crosshair, _low]: c.visible = play
	compass.visible = play and (_tape_wanted or _tape_for > 0.0); hotbar.visible = _hot_for > 0.0 or hint.visible; life.show_depth = true
	if steering and Game.sys("subs"): compass.visible = false; hotbar.visible = false; around.visible = not Game.sys("subs").get("hud") is Node; life.show_depth = around.visible; crosshair.visible = false      # the helm has instruments of its own
	_lift.visible = steering; _top.visible = play; warnings.offset_top = 150.0 if steering else 92.0; warnings.offset_bottom = warnings.offset_top
	var at: Control = _top if steering else _low
	if _say.get_parent() != at: _say.reparent(at, false); at.move_child(_say, 0)
	toasts.visible = mode != Mode.HIDDEN; if mode != Mode.WINDOW: _strip.visible = false
	_goal.visible = play and _goal_sig != "" and (_goal_for > 0.0 or goal_held)
	if not play: prompt.visible = false; _spot.visible = false
	_mode_label.visible = play and _mode_label.text != ""
## A wrapping label asks for its height at the width it had last, so the card is fitted once more after the layout.
func _fit_goal() -> void:
	_goal_text.size.x = 390.0; _goal.reset_size(); await get_tree().process_frame
	if is_inside_tree(): _goal.reset_size()
## The map was just closed: the heading stays up while you turn towards what you saw on it.
func peek_tape() -> void: _tape_for = TAPE_FOR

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
		var story := Game.sys("story"); _spot.put(cam, story.current.get("pos") if _goal_sig != "" and story and "current" in story and player.get("mode") != Player.Mode.HELM else null)
	_tick -= dt
	if _tick > 0.0: return
	_tick = TICK; _tape_for -= TICK; _hot_for -= TICK; _goal_for -= TICK; _refresh(TICK)
	_slow -= TICK
	if _slow <= 0.0: _slow = 0.5; _refresh_slow()

func _have(id: String) -> int: return player.inventory.count(id)
func _refresh(dt: float) -> void:
	if player.get("medium") == null or player.medium == null: return
	var rows: Array = [] if player.get("dead") else (player.physio.warnings() as Array).duplicate(); var ids := {}
	for w: Dictionary in rows: ids[w.id] = float(w.get("eta", -1.0))
	life.refresh(player, dt, ids); around.refresh(player, dt, ids)
	for a: Dictionary in _alarms.values(): rows.append(a)
	var aboard: Variant = player.get("aboard"); rows.append_array(_power.step(dt, aboard if aboard is Structure else null))
	if rows.size() > 1: rows.sort_custom(_worse)
	warnings.put(rows, dt, Game.state != Game.State.MENU)
	if mode == Mode.WINDOW: _refresh_strip(rows); return
	_refresh_hot(); _layout()
	if _goal.visible and _goal.size.y > _goal.get_combined_minimum_size().y + 1.0: _goal.reset_size()      # it changed while hidden
	var b := Game.sys("builder"); var bh: Dictionary = b.hint if b and "hint" in b and b.get("active") else {}
	hint.put(bh, _have); _refresh_prompt(bh.is_empty()); _refresh_held(dt)
## The things in reach come up when the hand changes or something goes into or out of them.
func _refresh_hot() -> void:
	var sig := [player.held_slot]
	for i in 8: var x: Dictionary = player.inventory.slots[i]; sig.append(x.get("id", "")); sig.append(x.get("count", 0))
	if sig != _hot_sig:
		if not _hot_sig.is_empty(): _hot_for = HOT_FOR
		_hot_sig = sig
	if hotbar.visible: hotbar.put(player.inventory, player.held_slot)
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
	prompt.stand_beside(player.camera, f.get("device") as Device)
func _refresh_held(dt: float) -> void:
	var s: Dictionary = player.held(); var id: String = s.get("id", "") + str(player.held_slot)
	if id != _held_id: _held_id = id; _held_for = 2.4; _held_name.text = Registry.item_name(s.id) if s.has("id") else ""
	_held_for -= dt; _held_name.modulate.a = clampf(_held_for / 0.5, 0.0, 1.0)
	var acts: Array = player.tool_info.get("actions", []) if not hint.visible else []; var sig := str(acts)
	if sig != _tool_sig:
		_tool_sig = sig; _tool_for = 9.0; UITheme.clear(_tool_row)
		for a: Dictionary in acts: var r := Prompt.key_row(a.get("key", "?"), a.get("text", ""), float(a.get("hold", 0.0)) > 0.0); _outline(r.get_child(1)); _tool_row.add_child(r)
	_tool_for -= dt; _tool_row.modulate.a = clampf(_tool_for / 0.6, 0.0, 1.0); _tool_row.visible = not acts.is_empty()
	_held_name.visible = _held_for > 0.0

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
	var near_mark := false; var rec := Game.get_node_or_null("Recorder")
	if rec and "markers" in rec:
		for k: Dictionary in rec.markers:
			var p := Vector3(k.get("x", 0.0), at.y, k.get("z", 0.0))
			if p.distance_to(at) < 600.0: near_mark = true; m.append(_mark(at, p, "dot", UITheme.WARN, k.get("name", "")))
	var low: bool = player.medium != null and player.medium.wet and life.summary.get("bottled", false) and float(life.summary.minutes) < 4.0      # short of air: the way home
	_tape_wanted = low or goal.get("pos") is Vector3 or not marks.is_empty() or near_mark
	compass.set_marks(m)
func _mark(from: Vector3, to: Vector3, glyph: String, c: Color, text: String) -> Dictionary:
	var d := int(from.distance_to(to)); return {"bearing": Compass.bearing(from, to), "glyph": glyph, "color": c, "text": ("%s %d m" % [text, d]).strip_edges()}
## Middle of the base, or INF while there is none.
static func home_pos() -> Vector3:
	if Sim.base == null or Sim.base.compartments.is_empty(): return Vector3.INF
	var c := Sim.base.compartments[0]
	return Sim.base.to_world(Structure.cell_center(c.cells[0]))

## Under an open window: nothing while all is well, else the worst warning and how many more there are.
func _refresh_strip(rows: Array) -> void:
	_strip.visible = not rows.is_empty()
	if not rows.is_empty(): _strip_row.put(rows[0], rows.size() - 1); _strip.reset_size(); _strip.offset_left = -_strip.size.x * 0.5; _strip.offset_right = _strip.size.x * 0.5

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
	_say_who.text = s[0]; _say_who.visible = s[0] != ""; _say_text.text = s[1]; _say_text.custom_minimum_size.x = clampf(UITheme.font("body").get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 4.0, 120.0, 820.0)
	_say.visible = on; _say.modulate.a = 1.0; _say_left = clampf(1.8 + (s[1] as String).length() * 0.062, 2.8, 16.0)
func _on_goal(o: Dictionary) -> void:
	if o.is_empty() or str(o.get("title", "")) == "": _goal_sig = ""; _goal.visible = false; return
	var sig := str(o.get("id", "")) + str(o.get("title", ""))
	var step := "%s/%s" % [Show.plain(floorf(float(o.get("progress", 0.0)))), Show.plain(float(o.get("goal", 0.0)))] if float(o.get("goal", 0.0)) <= 20.0 else ""
	if sig != _goal_sig or step != _goal_step: _goal_sig = sig; _goal_step = step; _goal_for = GOAL_FOR + minf(str(o.get("text", "")).length() * 0.03, 5.0)
	_goal_title.text = o.title; _goal_text.text = o.get("brief", o.get("text", ""));      # the journal has the long version
	var top := float(o.get("goal", 0.0)); var now := float(o.get("progress", 0.0)); _goal_bar.visible = top > 1.0; _goal_num.visible = top > 1.0
	if top > 1.0: _goal_bar.value = clampf(now / top, 0.0, 1.0); _goal_num.text = "%s/%s" % [Show.plain(now), Show.plain(top)]
	_goal.visible = mode == Mode.PLAY and (_goal_for > 0.0 or goal_held); _goal_text.visible = _goal_text.text != ""; _fit_goal()
