extends RefCounted
## Pieces shared by the menus and the big windows on top of UITheme, plus Host: a minimal window manager for places without a UIRoot
## (the main menu and the tests). It offers the same calls: open, close_all, is_open, toast.

# ------------------------------------------------------------------------------------------------- pieces
static func pad(h := 8.0) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(h, h); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
static func grow(c: Control, h := true, v := false, ratio := 1.0) -> Control:
	if h: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if v: c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c
## Engraved heading over a group, with a line to the edge.
static func section(text: String, size := 22, above := 6) -> MarginContainer:
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_top", above)
	var h := UITheme.hbox(12); m.add_child(h); h.add_child(UITheme.label(text, "head", size, UITheme.TEXT))
	var l := ColorRect.new(); l.color = Color(UITheme.LINE, 0.75); l.custom_minimum_size.y = 1.5; grow(l); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(l)
	return m
## A label of fixed width, for table rows.
static func cell(text: String, width: float, kind := "mono", size := 16, color := UITheme.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UITheme.label(text, kind, size, color); l.custom_minimum_size.x = width; l.horizontal_alignment = align; l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l
static func put(l: Label, text: String, color := UITheme.TEXT) -> void:      ## only touches the label when something changed
	if l.text != text: l.text = text
	if l.get_theme_color("font_color") != color: l.add_theme_color_override("font_color", color)
static func toggle(value: bool, changed: Callable, text := "") -> CheckButton:
	var b := CheckButton.new(); b.button_pressed = value; b.text = text
	b.toggled.connect(func(on: bool) -> void: Sfx.play("ui_click"); changed.call(on))
	return b
## Row of mutually exclusive buttons. options: [[value, text], ...]
static func choice(options: Array, value: Variant, changed: Callable) -> HBoxContainer:
	var h := UITheme.hbox(4); var g := ButtonGroup.new()
	for o: Array in options:
		var b := Button.new(); b.text = o[1]; b.toggle_mode = true; b.button_group = g; b.button_pressed = o[0] == value; grow(b)
		b.toggled.connect(func(on: bool) -> void: if on: Sfx.play("ui_click"); changed.call(o[0]))
		h.add_child(b)
	return h
## Slider with its value printed. show: Callable(float) -> String
static func slider(lo: float, hi: float, step: float, value: float, show: Callable, changed: Callable) -> HBoxContainer:
	var h := UITheme.hbox(14); var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = value; grow(s)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.custom_minimum_size = Vector2(200, 26); h.add_child(s)
	var l := cell(show.call(value), 78, "mono", 17, UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT); h.add_child(l)
	s.value_changed.connect(func(v: float) -> void: l.text = show.call(v); changed.call(v))
	return h
static func dropdown(items: Array, selected: int, picked: Callable, width := 0.0) -> OptionButton:
	var o := OptionButton.new(); o.custom_minimum_size.x = width; o.clip_text = width > 0.0; o.fit_to_longest_item = width <= 0.0
	for t in items: o.add_item(str(t))
	o.selected = selected
	o.item_selected.connect(func(i: int) -> void: Sfx.play("ui_click"); picked.call(i))
	return o

## Small round indicator lamp.
class Lamp extends Control:
	var color := UITheme.OK:
		set(c):
			if c != color: color = c; queue_redraw()
	var lit := true:
		set(v):
			if v != lit: lit = v; queue_redraw()
	func _init(c := UITheme.OK, px := 16.0) -> void:
		color = c; custom_minimum_size = Vector2(px, px); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5; var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, UITheme.LINE, true, -1.0, true); draw_circle(c, r - 1.5, UITheme.BG, true, -1.0, true); draw_circle(c, r - 3.0, color if lit else color.darkened(0.75), true, -1.0, true)

# ------------------------------------------------------------------------------------------------- dialogs
## Asks before something that cannot be undone. `host` is any control on screen.
## `alt` adds a second, harmless way on (shown in orange).
static func ask(host: Control, title: String, text: String, yes: String, act: Callable, danger := true, alt_text := "", alt := Callable()) -> Control:
	var layer := CanvasLayer.new(); layer.layer = 90; layer.name = "Ask"; layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new(); shade.color = Color(0, 0.01, 0.015, 0.72); shade.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(shade)
	var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); shade.add_child(mid)
	var p := PanelContainer.new(); p.theme = UITheme.enamel(); var face := UITheme.Bevel.make(UITheme.Bevel.PLATE, UITheme.FACE, 40.0, 30.0, 7); face.screws = 7.0; p.add_theme_stylebox_override("panel", face); p.custom_minimum_size = Vector2(620, 0); mid.add_child(p)
	var v := UITheme.vbox(14); p.add_child(v)
	v.add_child(UITheme.label(title, "head", 30, UITheme.INK)); v.add_child(UITheme.text(text, 18, UITheme.INK)); v.add_child(pad(2))
	var h := UITheme.hbox(10); h.alignment = BoxContainer.ALIGNMENT_END; v.add_child(h)
	var no := UITheme.button("Cancel", layer.queue_free); h.add_child(no)
	h.add_child(UITheme.button(yes, func() -> void: layer.queue_free(); act.call(), "danger" if danger else "primary"))
	if alt_text != "": h.add_child(UITheme.button(alt_text, func() -> void: layer.queue_free(); alt.call(), "primary"))
	shade.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed: layer.queue_free())
	var esc := EscCatcher.new(); esc.act = layer.queue_free; layer.add_child(esc)
	host.get_tree().root.add_child(layer); host.tree_exiting.connect(layer.queue_free)
	no.grab_focus()
	return p
class EscCatcher extends Node:
	var act: Callable
	func _input(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE: get_viewport().set_input_as_handled(); act.call()

const TIPS: Array[String] = [
	"CO2 gets you long before the oxygen runs out.", "A moon pool only stays open while the room pushes back as hard as the sea.", "Slack water comes four times a day. Turbines stop. Machines do not.",
	"A short dive is free. Living deep is not.", "Below 40 m, plain air makes you stupid. You will not notice.", "Weld it while it only drips.",
	"The crank needs no power. That is the point of it.", "If a machine will not run, look at it. It says why.", "Heat leaves through every window.",
]
const DEV_KIT := "res://art/devices/lib/dev_kit.gd"
## The loading screen, from the menu to the first good frame. `act` starts the scene change. Behind the cover the scene is built,
## the seabed and plants around the diver stream in, every machine model is made once (DevKit.prewarm, a few per frame) and the first
## frames are drawn until they come steadily. The simulation holds still meanwhile, so nobody breathes while the screen is black.
static func veil(text: String, act: Callable) -> void:
	var layer := CanvasLayer.new(); layer.layer = 100; layer.name = "Veil"; layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new(); black.color = Color(0.006, 0.014, 0.02); black.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(black)
	var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); black.add_child(mid)
	var v := UITheme.vbox(14); v.custom_minimum_size.x = 620; mid.add_child(v)
	var title := UITheme.label(text, "head", 36, UITheme.TEXT); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(title)
	var bar := ProgressBar.new(); bar.name = "Progress"; bar.max_value = 1.0; bar.show_percentage = false; bar.custom_minimum_size = Vector2(620, 6); bar.theme = UITheme.theme(); v.add_child(bar)
	var step := UITheme.label("", "body", 17, UITheme.DIM); step.name = "Step"; step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(step)
	v.add_child(pad(18)); var tip := UITheme.text(TIPS.pick_random(), 18, UITheme.TEXT.darkened(0.2)); tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(tip)
	Game.add_child(layer)
	var tree := Game.get_tree(); var seen := {"up": false}
	var cold := first_start()
	var put := func(p: float, what: String) -> void: bar.value = maxf(bar.value, p); step.text = "First dive on this computer. Preparing the graphics can take two minutes" if cold else what
	var up := func(_is_new: bool) -> void: seen.up = true
	Events.game_started.connect(up, CONNECT_ONE_SHOT)
	put.call(0.04, "Building the world")
	tree.root.set_disable_input(true)                 # keys wait: nothing may open or close behind the cover
	for i in 3: await tree.process_frame              # let it be drawn before the main thread is busy
	var before := tree.current_scene
	if act.is_valid(): act.call()
	var t0 := Time.get_ticks_msec(); var n := 0
	while not seen.up and Time.get_ticks_msec() - t0 < 60000:
		await tree.process_frame; n += 1
		if n == 10 and is_instance_valid(before) and tree.current_scene == before: break        # nothing was started (an unreadable save)
	if Events.game_started.is_connected(up): Events.game_started.disconnect(up)
	var was := Sim.running
	if seen.up:
		Sim.running = false
		await _settle_world(tree, put)
		await _make_models(tree, put)
		await _first_frames(tree, put)
		if Game.state == Game.State.PLAYING and not Sim.running: Sim.running = was
	put.call(1.0, "")
	tree.root.set_disable_input(false)
	var tw := layer.create_tween(); tw.tween_property(black, "modulate:a", 0.0, 0.7)
	await tw.finished
	layer.queue_free()

## Has this computer never drawn the game world? Then the graphics driver still has to translate every shader, once, and the bar stands
## still meanwhile. The engine keeps the result in user://vulkan (about 40 MB after a first game, next to nothing after the menu).
static func first_start() -> bool:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null: return false
	for f in DirAccess.get_files_at("user://vulkan"):
		var h := FileAccess.open("user://vulkan/" + f, FileAccess.READ)
		if h and h.get_length() > 20000000: return false
	return true

## Work the world still has queued around the diver: seabed tiles and colliders, plants. A system may answer pending() -> int itself;
## otherwise its queues are counted (only those the main thread touches).
static func streaming() -> int:
	var n := 0
	for id: String in ["terrain", "flora", "resources"]:
		var s := Game.sys(id)
		if s == null: continue
		if s.has_method("pending"): n += int(s.call("pending")); continue
		for k: String in ["_queue", "_tasks", "_jobs"]:
			var q: Variant = s.get(k)
			if q is Array or q is Dictionary: n += q.size()
	return n
static func _settle_world(tree: SceneTree, put: Callable) -> void:
	var most := maxi(streaming(), 1); var calm := 0; var t0 := Time.get_ticks_msec()
	while calm < 6 and Time.get_ticks_msec() - t0 < 8000:
		var n := streaming(); most = maxi(most, n); calm = calm + 1 if n == 0 else 0
		put.call(0.35 + 0.3 * (1.0 - float(n) / most), "Laying the seabed")
		await tree.process_frame
## Every machine model once, so the first ghost of a part or a new machine does not stop the game for a moment; then the window
## scripts and the item pictures, so the first inventory or machine window opens at once.
static func _make_models(tree: SceneTree, put: Callable) -> void:
	var kit: Script = load(DEV_KIT) if ResourceLoader.exists(DEV_KIT) else null
	var jobs: Array[Callable] = []
	if kit and kit.has_method("prewarm"):
		for id: String in Registry.devices: jobs.append(func() -> void: kit.call("prewarm", [id]))
	for f: String in ResourceLoader.list_directory("res://ui/windows/"):
		var path := "res://ui/windows/" + f.get_basename() + ".gd"
		if f.get_extension() in ["gd", "gdc"] and ResourceLoader.exists(path): jobs.append(func() -> void: load(path))
	for id: String in Registry.items: jobs.append(func() -> void: Icons.get_icon("item", id))
	var i := 0
	while i < jobs.size():
		var t := Time.get_ticks_usec()
		while i < jobs.size() and Time.get_ticks_usec() - t < 14000:
			jobs[i].call(); i += 1
		put.call(0.65 + 0.25 * float(i) / jobs.size(), "Warming up the machines")
		await tree.process_frame
## Draws behind the cover until ten frames in a row come in time (shaders compiled), or three seconds.
static func _first_frames(tree: SceneTree, put: Callable) -> void:
	var good := 0; var t0 := Time.get_ticks_msec(); var last := Time.get_ticks_usec()
	while good < 10 and Time.get_ticks_msec() - t0 < 3000:
		await tree.process_frame
		var now := Time.get_ticks_usec(); good = good + 1 if now - last < 34000 else 0; last = now
		put.call(0.9 + 0.1 * good / 10.0, "Opening the hatch")

# ------------------------------------------------------------------------------------------------- host
class Host extends CanvasLayer:
	signal changed()
	var stack: Array[UIWindow] = []
	var _toast: Label
	func _init() -> void: layer = 20; process_mode = Node.PROCESS_MODE_ALWAYS
	func open(id: String, args := {}) -> UIWindow:
		var path := "res://ui/windows/%s.gd" % id
		if not ResourceLoader.exists(path): return null
		return open_window(load(path).new(), id, args)
	## A window that is not a file of its own, such as the credits.
	func open_window(w: UIWindow, id: String, args := {}) -> UIWindow:
		var shade := ColorRect.new(); shade.color = Color(0, 0.01, 0.015, 0.55); shade.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(shade)
		var mid: Container = load("res://ui/widgets/hang.gd").new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); shade.add_child(mid)
		w.root = self; w.id = id; w.setup_frame(); mid.add_child(w); stack.append(w)
		w.closed.connect(func() -> void: stack.erase(w); shade.queue_free(); changed.emit())
		w.open(args); Sfx.play("ui_open"); changed.emit()
		return w
	func is_open() -> bool: return stack.size() > 0
	func close_top() -> void:
		if stack.size() > 0 and stack.back().esc_closes: stack.back().close(); Sfx.play("ui_close")
	func close_all() -> void:
		while stack.size() > 0: stack.back().close()
	func toast(text: String, kind := "info") -> void:
		if is_instance_valid(_toast): _toast.queue_free()
		_toast = UITheme.label(text, "body", 18, {"bad": UITheme.BAD, "warn": UITheme.WARN, "good": UITheme.OK}.get(kind, UITheme.TEXT))
		_toast.add_theme_stylebox_override("normal", UITheme.plate()); add_child(_toast); _toast.reset_size()
		_toast.position = Vector2((get_viewport().get_visible_rect().size.x - _toast.size.x) * 0.5, get_viewport().get_visible_rect().size.y - 110)
		var t := _toast.create_tween(); t.tween_interval(3.0); t.tween_callback(_toast.queue_free)
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and is_open(): get_viewport().set_input_as_handled(); close_top()
