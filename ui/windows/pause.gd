extends UIWindow
## The game stands still behind this one. Left what you can do, right where things stand.
const Kit := preload("res://ui/widgets/kit.gd")
const Pilot := preload("res://ui/widgets/lamp.gd")
const Autosave := preload("res://main/autosave.gd")
const Recorder := preload("res://main/recorder.gd")
var _saved: Label

func _init() -> void:
	super(); window_title = "Paused"; min_size = Vector2(1080, 640); pauses = true; show_strip = false

func open(_args: Dictionary) -> void:
	if Autosave.it: Autosave.it.snapshot()               # the frame before this window appeared
	var h := UITheme.hbox(26); Kit.grow(h, true, true); content.add_child(h)
	var left := UITheme.vbox(8); left.custom_minimum_size.x = 290; h.add_child(left)
	var go := UITheme.button("Resume", close, "primary"); left.add_child(go)
	left.add_child(Kit.pad(4))
	left.add_child(UITheme.button("Save", root.open.bind("saves", {"mode": "save"}))); left.add_child(UITheme.button("Load", root.open.bind("saves", {"mode": "load"})))
	left.add_child(Kit.pad(4))
	left.add_child(UITheme.button("Handbook", root.open.bind("handbook", {}))); left.add_child(UITheme.button("Settings", root.open.bind("settings", {})))
	left.add_child(Kit.grow(Kit.pad(4), false, true))
	left.add_child(UITheme.button("Quit to main menu", _quit.bind(false))); left.add_child(UITheme.button("Quit the game", _quit.bind(true)))
	for b in left.get_children():
		if b is Button: b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.y = 44
	h.add_child(Kit.grow(_state(), true, true)); go.grab_focus()

func _state() -> Control:
	var p := UITheme.block(20.0); var v := UITheme.vbox(12); p.add_child(v)
	var t := Game.day_phase() * 24.0
	var top := UITheme.hbox(20); v.add_child(top); var tv := UITheme.vbox(4); tv.alignment = BoxContainer.ALIGNMENT_CENTER; top.add_child(Kit.grow(tv))
	tv.add_child(UITheme.label("Day %d, %02d:%02d" % [Game.day(), int(t), int(fposmod(t, 1.0) * 60.0)], "head", 40))
	var shot := Image.new()                                  # the view you left, through a porthole
	if Autosave.it and not Autosave.it._thumb.is_empty() and shot.load_jpg_from_buffer(Autosave.it._thumb) == OK:
		var well := PanelContainer.new(); well.add_theme_stylebox_override("panel", UITheme.well_box(UITheme.BG, 4.0, 4.0)); top.add_child(well)
		var pic := TextureRect.new(); pic.texture = ImageTexture.create_from_image(shot); pic.custom_minimum_size = Vector2(288, 162); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; well.add_child(pic)
	tv.add_child(UITheme.label(("Creative" if Game.creative else String(Game.difficulty).capitalize()) + ", seed %d" % Game.seed_, "body", 16, UITheme.INK_DIM))
	var story := Game.sys("story"); var goal: Dictionary = story.get("current") if story and story.get("current") is Dictionary else {}
	if goal.get("title", "") != "":
		v.add_child(Kit.section("Objective")); v.add_child(UITheme.text(goal.title, 18, UITheme.INK, "bold"))
		if goal.get("text", "") != "": v.add_child(UITheme.text(goal.text, 16, UITheme.INK_DIM))
	v.add_child(Kit.section("So far"))
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 18); g.add_theme_constant_override("v_separation", 8); v.add_child(g)
	var rooms := 0; var machines := 0; var sites := Game.sys("sites")
	for s: Structure in Sim.structures.values():
		if sites and sites.has_method("owns") and sites.owns(s): continue          # wrecks and KESTREL are not what you built
		rooms += s.compartments.size(); machines += s.devices.values().filter(func(d: Device) -> bool: return d.finished()).size()
	var rec: Node = Recorder.it; var here := -Game.player.global_position.y if Game.player and Game.player.is_inside_tree() else 0.0
	var facts := [["Depth now", Fmt.depth(-here)], ["Deepest", "%d m" % maxi(rec.deepest if rec else 0, int(here))], ["Rooms", str(rooms)], ["Machines", str(machines)],
		["Charted", "%.1f%%" % (rec.explored_share() * 100.0 if rec else 0.0)], ["Deaths", str(rec.deaths if rec else 0)]]
	for f: Array in facts: g.add_child(UITheme.label(f[0], "body", 16, UITheme.INK_DIM)); g.add_child(Kit.grow(UITheme.label(f[1], "mono", 18)))
	var body: Physiology = Game.player.get("physio") as Physiology if Game.player else null
	var now: Array = body.warnings().slice(0, 3) if body else []
	if now.size() > 0:
		v.add_child(Kit.section("Waiting for you"))
		for w: Dictionary in now: var h := UITheme.hbox(10); h.add_child(Pilot.make(24.0, int(w.level))); h.add_child(UITheme.text(w.text, 17)); v.add_child(h)
	v.add_child(Kit.grow(Kit.pad(2), false, true))
	_saved = UITheme.text("", 16, UITheme.INK_DIM); v.add_child(_saved); _tell_saved()
	var t2 := Timer.new(); t2.wait_time = 5.0; t2.autostart = true; t2.process_mode = Node.PROCESS_MODE_ALWAYS; t2.timeout.connect(_tell_saved); add_child(t2)
	return p

static func ago(s: float) -> String: return "%d s" % int(s) if s < 90.0 else ("%d min" % roundi(s / 60.0) if s < 5400.0 else "%.1f h" % (s / 3600.0))
func _tell_saved() -> void:
	var s: float = Autosave.it.since() if Autosave.it else -1.0
	var t := "Not saved yet." if s < 0.0 else "Last saved %s ago." % ago(s)
	if Autosave.it and Autosave.it.held_back != "": t += " Autosave is waiting: %s." % String(Autosave.it.held_back).to_lower()
	_saved.text = t

func _quit(all: bool) -> void:
	var leave := func() -> void: get_tree().quit() if all else Game.to_menu()
	var s: float = Autosave.it.since() if Autosave.it else -1.0
	var save_first := func() -> void:
		if Autosave.it and Autosave.it.save("exit"): leave.call()
		elif Game.save_game("exit"): leave.call()
	Kit.ask(self, "Quit the game?" if all else "Back to the main menu?", "You have not saved yet." if s < 0.0 else "Last saved %s ago. Anything after that is lost." % ago(s), "Quit without saving", leave, true, "Save and quit", save_first)
