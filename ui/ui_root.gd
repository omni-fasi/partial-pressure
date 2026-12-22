extends CanvasLayer
## Owner of everything two-dimensional while playing: the HUD, the systems overlay and the stack of windows.
##   open(id, args)   close_top()   close_all()   is_open()   open_device(device)   toast(text, kind)
## Windows are ui/windows/<id>.gd. Time keeps running behind a machine window; a window with `pauses` stops the game.
signal changed()                          ## a window opened or closed

const Hud := preload("res://ui/hud.gd")
const Overlay := preload("res://ui/widgets/overlay.gd")
const History := preload("res://ui/widgets/history.gd")
const Hang := preload("res://ui/widgets/hang.gd")
const ALIAS := {"build_menu": "build", "pda": "handbook", "locker": "container", "fabricator": "crafter"}
## Machines with a window of their own, by simulation script. Everything else gets the generated one.
const FOR_SCRIPT := {"crafter": "crafter", "locker": "container", "bottle_filler": "bottle", "logic": "logic", "console": "console", "airlock": "airlock", "bed": "sleep"}
const KEYS := {"inventory": "inventory", "build_menu": "build", "pda": "handbook", "map": "map", "journal": "journal"}

var hud: Control
var overlay: Control
var history: Node
var stack: Array[UIWindow] = []
var _shade: ColorRect
var _paused_by_us := false
var _journal_at := -1                     ## ms when the journal key went down, -1 while it is up
const TAP_MS := 400

func _init() -> void:
	layer = 10; process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	history = History.new(); history.name = "History"; add_child(history)
	overlay = Overlay.new(); overlay.theme = UITheme.theme(); add_child(overlay)
	hud = Hud.new(); hud.name = "Hud"; add_child(hud)
	overlay.avoid.assign([hud.compass, hud.warnings, hud.life, hud.around, hud.prompt, hud.hotbar, hud.hint, hud.toasts, hud.crosshair, hud.get("_goal"), hud.get("_say"), hud.get("_mode_label")])
	_shade = Backdrop.new(); _shade.root = self; _shade.color = Color(0.004, 0.010, 0.012, 0.42); _shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _shade.visible = false; add_child(_shade)
	Events.player_died.connect(_on_died); Events.player_respawned.connect(func() -> void: if top() and top().id == "death": top().close())
	Events.game_loading.connect(func(_d: Dictionary) -> void: history.forget())
	if ResourceLoader.exists("res://ui/widgets/finds_banner.gd"): add_child(load("res://ui/widgets/finds_banner.gd").new())      # blueprint plate and journal records
func start(_is_new: bool) -> void: _update(); _warm()
## Behind the loading cover: scripts and pictures of the windows, or the first press of each key would hang for a fifth of a second.
static var _kept: Array = []
static func _warm() -> void:
	if not _kept.is_empty() or DisplayServer.get_name() == "headless": return
	for f: String in ResourceLoader.list_directory("res://ui/windows"): if f.get_extension() in ["gd", "gdc"]: _kept.append(load("res://ui/windows/" + f))
	load("res://ui/windows/handbook.gd").articles()
	for e: Array in [["item", Registry.items], ["device", Registry.devices], ["panel", Registry.panels]]: for id: String in e[1]: Icons.get_icon(e[0], id)
func _exit_tree() -> void:
	if _paused_by_us and get_tree(): get_tree().paused = false

# ---- windows ----------------------------------------------------------------------------------------------------------------
static func path_of(id: String) -> String: return "res://ui/windows/%s.gd" % ALIAS.get(id, id)
func has_window(id: String) -> bool: return ResourceLoader.exists(path_of(id))
func is_open() -> bool: return not stack.is_empty()
func top() -> UIWindow: return stack[-1] if not stack.is_empty() else null

## Opens a window on top of the others and returns it, or null when there is no such window.
func open(id: String, args := {}) -> UIWindow:
	id = ALIAS.get(id, id)
	if not has_window(id): push_warning("UIRoot: no window " + id); return null
	for w in stack:
		if w.id == id: w.close(); break                    # the same window again with new contents
	var script: GDScript = load(path_of(id))
	if script == null or not script.can_instantiate(): push_error("UIRoot: window is broken: " + id); return null
	var w: UIWindow = script.new(); w.id = id; w.root = self
	var mid := Hang.new(); mid.name = "W_" + id; mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.offset_bottom = -62.0 if w.show_strip else 0.0; add_child(mid)
	w.setup_frame(); mid.add_child(w); stack.append(w); w.closed.connect(_on_closed.bind(w, mid))
	if w.id == "device" or args.get("device") is Device: history.watch = args.get("device")
	w.open(args); Sfx.play("ui_open"); _update(); changed.emit()
	return w

func _on_closed(w: UIWindow, mid: Control) -> void:
	stack.erase(w); mid.queue_free()
	if stack.is_empty(): history.watch = null
	if w.id == "map": hud.peek_tape()
	_update(); changed.emit()
func close_top() -> void:
	if stack.is_empty(): return
	top().close(); Sfx.play("ui_close")
func close_all() -> void:
	while not stack.is_empty():
		var n := stack.size(); stack[-1].close()
		if stack.size() == n: stack.pop_back()

## Opened from the console or logic screens the machine may be far away; it is then looked at, not stood next to.
func open_device(d: Device) -> UIWindow:
	if d == null: return null
	var want: String = FOR_SCRIPT.get(String(d.def.get("script", "")).get_file().get_basename(), "device")
	var remote: bool = top() != null and top().id in ["console", "logic", "map"]
	return open(want if has_window(want) and not remote else "device", {"device": d, "remote": remote})      # from afar only what is wired: no trays, no lockers

## Pause, mouse, HUD: all follow from the stack.
func _update() -> void:
	var t := top(); var playing := Game.world != null and is_instance_valid(Game.world); var pause := false
	for w in stack: w.get_parent().visible = w == t; pause = pause or w.pauses
	_shade.visible = t != null; hud.set_mode(Hud.Mode.PLAY if t == null else (Hud.Mode.WINDOW if t.show_strip else Hud.Mode.HIDDEN)); overlay.visible = t == null and overlay.mode > 0
	if pause != _paused_by_us and is_inside_tree():
		_paused_by_us = pause; get_tree().paused = pause
		if pause and Game.state == Game.State.PLAYING: Game.state = Game.State.PAUSED
		elif not pause and Game.state == Game.State.PAUSED: Game.state = Game.State.PLAYING
	if t: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif playing and Game.state != Game.State.MENU: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_died(cause: String) -> void:
	close_all()
	await get_tree().create_timer(1.8).timeout            # let the screen go dark first
	if is_inside_tree() and Game.state == Game.State.DEAD and has_window("death"): open("death", {"cause": cause})

# ---- messages ---------------------------------------------------------------------------------------------------------------
func toast(text: String, kind := "info") -> void: hud.toasts.say(text, kind)
## The scanner identified something. Its own screen shows the text; this only says that the handbook has more.
func show_scan(info: Dictionary) -> void:
	if has_window("handbook") and info.has("title"): toast("Scanned: %s. %s opens the handbook." % [info.title, InputActions.key_name("pda")], "good")
## Puts a mark on the compass until clear_mark(id).
func add_mark(id: String, pos: Vector3, text := "", glyph := "goal", color := UITheme.ACCENT) -> void: hud.marks[id] = {"pos": pos, "text": text, "glyph": glyph, "color": color}
func clear_mark(id: String) -> void: hud.marks.erase(id)

# ---- keys -------------------------------------------------------------------------------------------------------------------
func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit and (f as LineEdit).editable or f is TextEdit and (f as TextEdit).editable
## The journal key: a tap opens the journal, holding it shows the goal. So it opens when the key comes up.
func _journal_up(e: InputEvent) -> bool:
	if _journal_at < 0 or not e.is_action_released("journal"): return false
	var short := Time.get_ticks_msec() - _journal_at < TAP_MS; _journal_at = -1; hud.goal_held = false; hud._layout()
	if short and top() == null and Game.state == Game.State.PLAYING and has_window("journal") and Game.player: _done(); open("journal")
	return true
func _input(e: InputEvent) -> void:
	if _journal_up(e): return
	if not e.is_pressed() or e.is_echo() or not (e is InputEventKey or e is InputEventMouseButton): return
	if e.is_action_pressed("pause"): _escape(); return
	if Game.world == null and not is_open(): return
	if e is InputEventMouseButton: return
	var t := top()
	if t:
		if _typing() or t.pauses: return
		if t.toggle_action != "" and e.is_action_pressed(t.toggle_action) or t.toggle_action != "" and e.is_action_pressed("inventory"): _done(); close_top(); return
		if t.toggle_action == "": return
		for k: String in KEYS:                                 # from one screen straight to another
			if e.is_action_pressed(k) and has_window(KEYS[k]): _done(); close_all(); open(KEYS[k]); return
		return
	if Game.state != Game.State.PLAYING or (Game.player and Game.player.get("dead")): return
	for k: String in KEYS:
		if e.is_action_pressed(k):
			if k == "journal": _journal_at = Time.get_ticks_msec(); hud.goal_held = true; hud._layout(); _done(); return
			if has_window(KEYS[k]) and Game.player: _done(); open(KEYS[k])
			return
	if e.is_action_pressed("overlay"): _done(); overlay.step(); hud.overlay_changed(overlay.MODES[overlay.mode])
	elif e.is_action_pressed("quicksave"):
		_done()
		if Game.save_game("quick"): toast("Saved.", "good")
		else: toast("Could not save now.", "warn")
func _done() -> void: get_viewport().set_input_as_handled()
func _escape() -> void:
	var t := top()
	if t:
		_done()
		if t.esc_closes: close_top()
		return
	if Game.world == null or Game.state == Game.State.MENU: return
	_done(); var b := Game.sys("builder")
	if b and b.get("active") and b.has_method("cancel"): b.cancel(); Sfx.play("ui_close")
	elif overlay.mode > 0: overlay.set_mode(0); hud.overlay_changed("")
	elif Game.state != Game.State.DEAD and has_window("pause"): open("pause")

## Darkens the view behind windows and catches things dragged out of them.
class Backdrop extends ColorRect:
	var root: Node
	func _can_drop_data(_at: Vector2, data: Variant) -> bool: return data is Dictionary and (data as Dictionary).has("from") and root.top() != null and root.top().has_method("dropped_outside")
	func _drop_data(_at: Vector2, data: Variant) -> void: root.top().dropped_outside(data)
