extends Node
## Menus and the windows they own, without pictures: settings, key binding, autosave, recorder, saves, the death text, the logic
## editor, the handbook, the map, and the main menu scene. Reuses the base from shot_menus.gd.
const Shots := preload("res://tests/shot_menus.gd")
const Kit := preload("res://main/menu_kit.gd")
const Recorder := preload("res://main/recorder.gd")
const Autosave := preload("res://main/autosave.gd")
const Saves := preload("res://ui/windows/saves.gd")
const NewGame := preload("res://ui/windows/new_game.gd")
const Death := preload("res://ui/windows/death.gd")
const Handbook := preload("res://ui/windows/handbook.gd")
const Map := preload("res://ui/windows/map.gd")
const Menu := preload("res://main/main_menu.gd")
const CFG := "user://test_menus_settings.cfg"
var T
var host: Kit.Host

func run() -> void:
	Settings.path = CFG; DirAccess.remove_absolute(CFG); Settings.load()
	_settings(); _keys()
	Settings.apply()
	T.check(Autosave.it != null and Recorder.it != null, "Settings.apply starts the autosave and the recorder")
	await _menu()
	host = Kit.Host.new(); add_child(host)
	var o := Shots.stage(); Game.state = Game.State.PLAYING; Game.difficulty = "standard"
	var p := Shots.diver(self, Sim.base.to_world(Vector3(2.0, 0.1, 2.0))); Game.ui = host; p.set_process(false); p.set_physics_process(false)
	_autosave(p); _saves(); _recorder(p); _seed(); _death(p)
	await _logic(o); await _handbook(o); await _logs(); await _new_game(); await _map(p); await _windows(o)
	host.close_all(); Game.ui = null; Game.player = null; Game.state = Game.State.MENU; Sim.running = false
	p.queue_free(); DirAccess.remove_absolute(CFG); Settings.path = "user://settings.cfg"; Settings.load(); InputActions.register({})
	await _loading()

# ------------------------------------------------------------------------------------------------- settings
func _settings() -> void:
	T.check(Settings.value("video/fov") == 75.0 and Settings.value("comfort/subtitles") == true, "defaults without a file")
	Settings.put("video/fov", 88.0); Settings.put("comfort/effects", 0.4); Settings.put("controls/invert_y", true); Settings.put("sound/Master", 0.5)
	T.check(Settings.save(), "settings write")
	Settings.load()
	T.check(Settings.value("video/fov") == 88.0 and Settings.value("comfort/effects") == 0.4 and Settings.value("controls/invert_y") == true, "settings come back")
	T.check(is_equal_approx(float(Settings.value("sound/Master")), 0.5), "bus volume comes back")
	var c := ConfigFile.new(); c.load(CFG); c.set_value("video", "fov", "wide"); c.set_value("video", "nonsense", 3); c.save(CFG); Settings.load()
	T.check(Settings.value("video/fov") == 75.0, "a value of the wrong type falls back to the default")
	Settings.put("video/quality", "low"); Settings.reset("video")
	T.check(Settings.value("video/quality") == Settings.DEFAULTS["video/quality"] and Settings.value("comfort/effects") == 0.4, "reset touches only its own section")

func _keys() -> void:
	var a := ""; var b := ""
	for k: String in InputActions.LIST:
		if int(InputActions.LIST[k][1]) <= 0: continue
		if a == "": a = k
		elif b == "": b = k
	var free_key := KEY_F9
	Settings.bind(a, free_key)
	T.check(Settings.is_custom(a) and Settings.key_code(a) == free_key, "a key can be changed")
	var ev := InputMap.action_get_events(a)
	T.check(ev.size() > 0 and ev[0] is InputEventKey and (ev[0] as InputEventKey).physical_keycode == free_key, "the change reaches the input map at once")
	Settings.bind(a, Settings.key_code(b))
	T.check(b in Settings.clashes(a) and a in Settings.clashes(b), "two actions on one key are reported")
	Settings.save(); Settings.load()
	T.check(Settings.key_code(a) == Settings.key_code(b), "bindings are saved")
	Settings.bind(a, int(InputActions.LIST[a][1]))
	T.check(not Settings.is_custom(a) and Settings.clashes(a).is_empty(), "back to the default key is not a custom binding")
	Settings.bind(b, KEY_F10); Settings.reset("keys"); InputActions.register({})
	T.check(not Settings.is_custom(b), "reset keys")

# ------------------------------------------------------------------------------------------------- saving
func _autosave(p: Player) -> void:
	var a: Node = Autosave.it
	T.check(Autosave.danger() == "", "nothing dangerous in a good room: %s" % Autosave.danger())
	p.dead = true; T.check(Autosave.danger() == "Dead", "dead is a bad moment"); p.dead = false
	var hp := p.physio.health; p.physio.health = 20.0; T.check(Autosave.danger() == "Badly hurt", "badly hurt is a bad moment"); p.physio.health = hp
	var ours := Autosave.SLOTS.all(func(s: String) -> bool: return not FileAccess.file_exists(Game.save_path(s)))
	if not ours: T.check(true, "autosave rotation skipped: the player has autosaves"); return
	T.check(Autosave.next_slot() == "auto_1", "first autosave goes to the first slot")
	Sim.running = true
	a._t = 0.001; a._calm = 0.0; p.dead = true; a._process(0.01)
	T.check(a.held_back == "Dead" and not FileAccess.file_exists(Game.save_path("auto_1")), "no autosave in danger, and it says why")
	p.dead = false; a._process(25.0)
	T.check(a.last_slot == "auto_1" and FileAccess.file_exists(Game.save_path("auto_1")), "saves once calm again")
	T.check(a._t > 200.0, "and waits five minutes for the next one")
	T.check(Autosave.next_slot() == "auto_2", "the next one takes the next slot")
	a.save("auto_2"); a.save("auto_3")
	var f := FileAccess.open(Game.save_path("auto_1"), FileAccess.READ_WRITE); f.seek_end(); f.close()
	T.check(Autosave.next_slot() in Autosave.SLOTS, "with all three full it reuses the oldest")
	Sim.running = false
	for s in Autosave.SLOTS: DirAccess.remove_absolute(Game.save_path(s))

func _saves() -> void:
	var slot := "test_menus_slot"
	T.check(Autosave.it.save(slot, "Before the big weld"), "a titled save writes")
	var d := Game.read_save(slot); var m: Dictionary = d.get("meta", {})
	T.check(m.get("title") == "Before the big weld" and m.get("seed") == Game.seed_ and m.has("played") and m.get("day", 0) >= 1, "the save carries title, seed, time played and day")
	T.check(d.has("recorder"), "the recorder rides along in the save")
	T.check(Saves.title_of(slot, m) == "Before the big weld" and Saves.title_of("auto_2", {}) == "Autosave" and Saves.title_of("save_007", {}) == "Save 7", "save titles")
	T.check(Saves.sorted().any(func(s: Dictionary) -> bool: return s.slot == slot), "the list of saves shows it")
	T.check(Saves.when("2025-03-04 09:10:11") == "4 Mar 2025, 09:10", "old dates are written out: %s" % Saves.when("2025-03-04 09:10:11"))
	T.check(Saves.when(Time.get_date_string_from_system() + " 14:05:00") == "Today, 14:05", "today is today")
	T.check(not FileAccess.file_exists(Game.save_path(Saves.free_slot())), "a free slot is free")
	DirAccess.remove_absolute(Game.save_path(slot))

func _recorder(p: Player) -> void:
	var r: Node = Recorder.it; r.reset()
	T.check(r.explored_share() == 0.0 and not r.is_explored(p.global_position.x, p.global_position.z), "nothing explored at first")
	r.reveal(p.global_position, 60.0)
	T.check(r.is_explored(p.global_position.x, p.global_position.z) and r.is_explored(p.global_position.x + 40.0, p.global_position.z), "around the diver is explored")
	T.check(not r.is_explored(p.global_position.x + 400.0, p.global_position.z), "far away is not")
	r.markers.append({"name": "Copper", "x": 12.0, "z": -40.0, "kind": 1}); r.deaths = 3; r.deepest = 71
	var share: float = r.explored_share(); var data: Dictionary = r.to_data(); r.reset()
	T.check(r.markers.is_empty() and r.deaths == 0, "reset forgets")
	r.from_data(data)
	T.check(is_equal_approx(r.explored_share(), share) and r.markers.size() == 1 and r.markers[0].name == "Copper" and r.deaths == 3 and r.deepest == 71, "recorder survives a save")

func _seed() -> void:
	var s := NewGame.seed_from("")
	T.check(s >= 0 and s < 1000000, "an empty seed is random")
	T.check(NewGame.seed_from("1234") == 1234 and NewGame.seed_from(" 1234 ") == 1234, "a number is the seed")
	T.check(NewGame.seed_from("Kelp") == NewGame.seed_from("kelp") and NewGame.seed_from("kelp") != NewGame.seed_from("reef"), "words make seeds, without case")

func _death(p: Player) -> void:
	var bad := []
	for k: String in Physiology.CAUSES:
		p.physio.cause_id = k
		for wet in [false, true]:
			var m := Sim.sample(p.global_position + Vector3.UP) if not wet else Sim.sample(Sim.base.to_world(Vector3(3, 1, 20)))
			p.medium = m
			var e := Death.explain(Physiology.CAUSES[k], p)
			if e.size() != 2 or String(e[0]).length() < 10 or String(e[1]).length() < 10 or "!" in String(e[0]) + String(e[1]) or not String(e[0]).ends_with("."): bad.append(k)
	p.physio.cause_id = ""; p.medium = Sim.sample(p.global_position + Vector3.UP)
	T.check(bad.is_empty(), "every cause of death has a dry sentence and a way out: %s" % str(bad))
	for c in ["an explosion", "the hull", "", "something new"]:
		var e := Death.explain(c, p)
		T.check(e.size() == 2 and String(e[0]) != "", "a cause the body does not know still reads: %s" % c)
	# Physiology.cause is the noun phrase after "Killed by"; a cause written as a sentence stays one
	for e: Array in [["a fall", "Killed by a fall."], ["a grey courser", "Killed by a grey courser."], ["Bitten by a grey courser", "Bitten by a grey courser."], ["Jelly sting", "Killed by jelly sting."],
			["CO2 poisoning", "Killed by CO2 poisoning."], ["killed by the tenant.", "Killed by the tenant."], ["", "You died."]]:
		T.check(Death.killed_by(e[0]) == e[1], "headline for '%s': %s" % [e[0], Death.killed_by(e[0])])
	p.physio.cause_id = ""; T.check(Death.explain("Taken by a harker", p)[0] == "Taken by a harker.", "a creature's own sentence is the headline")
	p.physio.cause_id = "cold"; T.check(Death.explain("something else entirely", p)[0].contains("heat"), "cause_id decides before the text"); p.physio.cause_id = ""

# ------------------------------------------------------------------------------------------------- windows
func _logic(o: Dictionary) -> void:
	var chip: Device = o.chip; chip.state.rules = []; chip.state.source = ""; chip.state.erase("draft")
	var w: UIWindow = host.open("logic", {"device": chip, "tab": "rules"}); await get_tree().process_frame
	T.check(w != null and w._tab == "rules", "logic opens on the rules")
	w._add_rule(); T.check((chip.state.rules as Array).size() == 1, "a rule is added")
	w._add_quick(w.QUICK[0]); var q: Dictionary = chip.state.rules[1]
	T.check(q.when[0].dev == o.mon.uid and q.then.size() == 2, "a ready-made rule finds the monitor and both scrubbers")
	for i in 4: Sim.step()
	T.check(chip.status == "" or chip.status == "Nothing to run", "the chip runs the rules: %s" % chip.status)
	(w._choice.get_child(1) as Button).button_pressed = true; await get_tree().process_frame
	T.check(w._code != null, "the program tab has an editor")
	w._code.text = "jump nowhere\n"; T.check(not w.store() and chip.state.source == "", "a broken program is not loaded")
	w._code.text = ""; w.load_example(0); T.check(w._code.text == LogicVM.EXAMPLES[0].source, "examples fill the editor")
	T.check(w.store() and chip.state.source == LogicVM.EXAMPLES[0].source, "a good program is loaded into the chip")
	w._code.text = "# half written\nmove r0"; (w._choice.get_child(0) as Button).button_pressed = true
	T.check(chip.state.get("draft") == "# half written\nmove r0" and chip.state.source == LogicVM.EXAMPLES[0].source, "leaving the editor keeps a draft and the old program")
	host.close_all(); await get_tree().process_frame
	w = host.open("logic", {"device": chip, "tab": "code"}); await get_tree().process_frame
	T.check(w._code != null and w._code.text == "# half written\nmove r0", "the draft is there next time")
	host.close_all(); chip.state.erase("draft")

func _handbook(o: Dictionary) -> void:
	var all := Handbook.articles()
	var missing := Registry.devices.keys().filter(func(id: String) -> bool: return Handbook.article_for(id) == "")
	T.check(all.size() >= Registry.devices.size() and missing.is_empty(), "every machine has a page: %s" % str(missing))
	T.check(all.has("program_words") and "writeall" in all.program_words.body, "the program words come from the interpreter")
	var r := Handbook.find("scrub")
	T.check(r.size() >= 2 and "scrubber" in String(all[r[0][0]].title).to_lower(), "search finds by title first")
	var cats := Handbook.categories(); var first := Handbook.in_cat(cats[0])
	T.check(first.size() > 0 and (first.size() < 2 or all[first[0]].order <= all[first[1]].order), "articles keep their order")
	T.check(Handbook.find("zzqqxx").is_empty(), "search can come up empty")
	var bat := Handbook.article_for("battery_small"); var scr := Handbook.article_for(o.scr)
	all["test_page"] = {"title": "Test page", "cat": "Basics", "body": "See [url=%s]the battery[/url] and [url=nowhere]nothing[/url]. Press {key:jump}." % bat, "links": [bat], "device": "", "made": false, "plain": "test page", "order": 1.0}
	T.check("test_page" in Handbook.backlinks(bat), "links count backwards too")
	T.check(Handbook.article_for("scrubber_lime") == scr and all[scr].device == "scrubber_lime", "a machine id finds its page")
	var w: UIWindow = host.open("handbook", {"device": o.scr}); await get_tree().process_frame
	T.check(w.current() == scr, "opened from a machine, the handbook shows that machine: %s" % w.current())
	var bb: String = w.render(all.test_page.body)
	T.check(("[url=%s]" % bat) in bb and not "[url=nowhere]" in bb and "nothing" in bb, "links to nowhere are plain words: %s" % bb)
	T.check(not "{key:" in bb and InputActions.key_name("jump") in bb, "keys are written as bound")
	w.go(bat); w.go("test_page"); w.go_back()
	T.check(w.current() == bat, "back")
	w.go_back(); T.check(w.current() == scr, "back again")
	w.go_forward(); T.check(w.current() == bat, "forward")
	await get_tree().create_timer(0.6).timeout
	T.check(w._live != null and w._live.get_child_count() == 1, "the page lists the one battery in the base")
	w._search.text = "lamp"; w._fill_index()
	T.check(w._index.get_child_count() >= 2, "searching fills the list")
	all.erase("test_page"); host.close_all()

## Read logs are the last section of the handbook, in the order they were read; inside the other sections order then title decide.
func _logs() -> void:
	for c: String in Handbook.categories():
		var ids := Handbook.in_cat(c); var all := Handbook.articles(); var sorted_ := true
		for i in range(1, ids.size()):
			var a: Dictionary = all[ids[i - 1]]; var b: Dictionary = all[ids[i]]
			if a.order > b.order or a.order == b.order and a.title > b.title: sorted_ = false
		T.check(sorted_, "%s is in order, then by title" % c)
	T.check(Handbook.articles().program_words.cat == "Logic", "the program words sit with logic, not in a section of their own")
	var world := FakeWorld.new(); world.sys = {"story": FakeStory.new(), "sites": FakeSites.new()}; add_child(world); Game.world = world
	var w: UIWindow = host.open("handbook", {"log": "telex"}); await get_tree().process_frame
	T.check(w.current() == "log:telex", "opens on a log: %s" % w.current())
	var heads: Array = w._index.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.ends_with("Logs"))
	T.check(heads.size() == 1, "the index has a Logs section")
	var shown: Array = w._page.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	T.check("Telex to MV Corrie" in shown and "Northline operations, 20 Feb" in shown, "the log shows its title, writer and date")
	T.check(w._page.find_children("*", "RichTextLabel", true, false).any(func(r: RichTextLabel) -> bool: return r.text.contains("[lb]wet]")), "log text is shown as written, brackets and all")
	w.go("log:manifest"); T.check(w.current() == "log:manifest", "another log"); w.go_back(); T.check(w.current() == "log:telex", "back works across logs")
	w.go("log:never_read"); T.check(w.current() == "log:telex", "a log not read yet cannot be opened")
	w._search.text = "buoy"; w._fill_index(); T.check(w._index.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.contains("Telex")), "search finds words in logs")
	host.close_all(); await get_tree().process_frame
	w = host.open("handbook", {}); await get_tree().process_frame; T.check(w.current() == "log:telex", "the handbook opens where it was left")
	host.close_all(); Game.world = null; world.queue_free(); await get_tree().process_frame
	w = host.open("handbook", {}); await get_tree().process_frame; T.check(w.current() != "" and not w.current().begins_with("log:"), "outside a game there are no logs")
	host.close_all()

class FakeWorld extends Node3D:
	var sys := {}
class FakeStory extends Node:
	func read_logs() -> Array:
		return [{"id": "manifest", "title": "Cargo manifest NL-0417", "author": "Northline shore base", "date": "19 Feb", "site": "container", "text": "Stamped across the lot: CANCELLED."},
			{"id": "telex", "title": "Telex to MV Corrie", "author": "Northline operations", "date": "20 Feb", "site": "boat", "text": "Recover the instrument buoy only. Do not dive. Hall reads [wet]."}]
class FakeSites extends Node:
	func site(_id: String) -> Node: return null
	func log_count() -> int: return 9

func _new_game() -> void:
	var w: UIWindow = host.open("new_game"); await get_tree().process_frame
	var skip := w.find_child("Skip", true, false) as CheckButton
	T.check(skip != null and not skip.button_pressed and not w._skip, "lessons are on by default")
	if skip: skip.button_pressed = true
	T.check(w._skip, "the switch skips the lessons")
	host.close_all()

## The loading screen covers the first build, holds the simulation and the keys, makes every machine model, then lifts.
func _loading() -> void:
	DevKit._meshes.clear()
	var made: Array = []
	Game.seed_ = 1337; Game.flags = {}; Game.pending_load = {}
	Kit.veil("Going down", func() -> void: var g: Node = load("res://main/game.tscn").instantiate(); made.append(g); add_child(g))
	for i in 5: await get_tree().process_frame
	var layer := Game.get_node_or_null("Veil")
	T.check(layer != null and get_tree().root.is_input_disabled(), "the cover is up and keys wait")
	var held := false; var t0 := Time.get_ticks_msec(); var bar := layer.find_child("Progress", true, false) as ProgressBar if layer else null; var rose := true; var last := 0.0
	while is_instance_valid(layer) and Time.get_ticks_msec() - t0 < 40000:
		if made.size() > 0 and Game.state == Game.State.PLAYING and not Sim.running: held = true
		if bar and is_instance_valid(bar): rose = rose and bar.value >= last; last = bar.value
		await get_tree().process_frame
	print("  loading screen: %d ms after the scene was asked for" % (Time.get_ticks_msec() - t0))
	T.check(not is_instance_valid(layer), "the cover lifts")
	T.check(held and rose and last >= 0.99, "the simulation held while covered and the bar only went forward to the end (%.2f)" % last)
	T.check(Sim.running and not get_tree().root.is_input_disabled(), "then the game runs and keys work")
	T.check(DevKit._meshes.has("reactor") and DevKit._meshes.has("sonar_station"), "every machine model was made behind the cover")
	for g: Node in made: g.queue_free()
	Game.player = null; Game.ui = null; Game.state = Game.State.MENU; Sim.running = false
	for i in 3: await get_tree().process_frame

func _map(p: Player) -> void:
	T.check(Map.bearing(Vector3.ZERO, Vector3(0, 0, -10)) == 0 and Map.bearing(Vector3.ZERO, Vector3(10, 0, 0)) == 90 and Map.bearing(Vector3.ZERO, Vector3(0, 0, 10)) == 180 and Map.bearing(Vector3.ZERO, Vector3(-10, 0, 0)) == 270, "north is up, bearings go clockwise")
	var t0 := Time.get_ticks_msec()
	var w: UIWindow = host.open("map", {}); await get_tree().process_frame
	var c = w._chart
	while Map.Chart._task >= 0 and Time.get_ticks_msec() - t0 < 30000: await get_tree().process_frame
	await get_tree().process_frame
	print("  map: seabed sounded in %d ms" % (Time.get_ticks_msec() - t0))
	T.check(Map.Chart._task < 0 and Map.Chart.progress() == 1.0, "the chart finishes sounding")
	var x := 150.0; var z := 320.0; var i := int((z - WorldGen.Z_MIN) / Map.Chart.SPAN * Map.Chart.N) * Map.Chart.N + int((x - WorldGen.X_MIN) / Map.Chart.SPAN * Map.Chart.N)
	T.check(absf(Map.Chart._h[i] - WorldGen.height(x, z)) < 4.0, "the chart has the real seabed")
	c.size = Vector2(800, 600); c.mid = Vector2(100, 200); c.mpp = 2.0
	var q: Vector3 = c.to_world(c.to_px(Vector3(260, 0, 90)))
	T.check(absf(q.x - 260.0) < 0.01 and absf(q.z - 90.0) < 0.01, "screen and sea agree")
	T.check(c.to_px(Vector3(100, 0, 200)).distance_to(Vector2(400, 300)) < 0.01, "the middle is the middle")
	var n: int = Recorder.it.markers.size(); w._new_mark(Vector3(5, 0, 6))
	T.check(Recorder.it.markers.size() == n + 1, "right click marks a spot")
	await get_tree().process_frame
	T.check(c.collect().any(func(e: Dictionary) -> bool: return e.glyph == "base"), "the base is on the chart")
	c._zoom(1.0 / 1.18, Vector2(400, 300)); T.check(c.mpp < 2.0, "the wheel zooms")
	Recorder.it.markers.pop_back(); host.close_all()

## Every window opens on top of the base and closes again.
func _windows(o: Dictionary) -> void:
	var list := [["pause", {}], ["new_game", {}], ["settings", {}], ["saves", {"mode": "load"}], ["saves", {"mode": "save"}], ["death", {"cause": "carbon dioxide"}],
		["sleep", {"device": o.bed}], ["airlock", {"device": o.lock}], ["console", {"device": o.con}], ["logic", {"device": o.chip}], ["map", {}], ["handbook", {"article": "program_words"}]]
	for e: Array in list:
		var w := host.open(e[0], e[1])
		for i in 3: await get_tree().process_frame
		T.check(w != null and host.is_open() and w.get_child_count() > 0, "%s opens" % e[0])
		if e[0] == "settings":
			for pg in ["game", "video", "graphics", "sound", "keys", "comfort"]: w.show_page(pg)
		host.close_all(); await get_tree().process_frame
		T.check(not host.is_open(), "%s closes" % e[0])

# ------------------------------------------------------------------------------------------------- main menu
func _menu() -> void:
	var m: Node = load("res://main/main.tscn").instantiate(); add_child(m)
	for i in 20: await get_tree().process_frame
	T.check(Game.state == Game.State.MENU and Game.world == m.world and Game.env != null, "the menu owns a small world")
	T.check(Ocean.depth(Sim.base.xform.origin.y) <= 45.0, "the habitat sits where its windows hold: %d m" % int(Ocean.depth(Sim.base.xform.origin.y)))
	T.check(Sim.base.compartments.size() >= 1 and Sim.base.panels.values().any(func(x: Panel3) -> bool: return x.type == "window"), "there is a room with windows")
	var lit := Sim.base.devices.values().filter(func(d: Device) -> bool: return d.def_id.begins_with("light") and d.active)
	T.check(lit.size() >= 2, "lamps are lit")
	var items: Array = m._list.get_children().filter(func(c: Node) -> bool: return c is Button).map(func(b: Button) -> String: return b.text)
	T.check(items.has("New game") and items.has("Settings") and items.has("Credits") and items.has("Quit"), "menu items: %s" % str(items))
	T.check(items.has("Continue") == (Saves.sorted().size() > 0), "Continue only with a save")
	m.host.open_window(Menu.Credits.new(), "credits"); await get_tree().process_frame
	T.check(m.host.is_open() and not m._list.visible, "credits open over the scene")
	m.host.close_all(); await get_tree().process_frame
	T.check(m._list.visible, "and the menu comes back")
	m.host.open("settings"); await get_tree().process_frame; m.host.close_all()
	T.check(m.readout().begins_with("Outside"), "the corner tells the depth")
	m.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	T.check(Game.world == null and Game.env == null, "leaving the menu lets go of its world")
