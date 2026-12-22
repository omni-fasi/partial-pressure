extends Node
## Progression: blueprint locks, learning unlocks the build and fabricator lists, the research bench reads tapes through the pool,
## the finds banner, the journal pages, places and marks on the map, and saving all of it.
var T
const UI := preload("res://tests/test_ui.gd")
const Progress := preload("res://data/items/progress.gd")
const Recorder := preload("res://main/recorder.gd")
## The table in docs/ROUND3.md for ids that exist now, plus the research pool.
const TABLE := {"scooter": "bp_scooter", "rebreather": "bp_rebreather", "suit_thermal": "bp_thermal", "suit_hard": "bp_hardsuit", "reactor": "bp_reactor", "fuel_pellet": "bp_reactor",
	"composite": "bp_composite", "hull_syn": "bp_composite", "bottle_twin": "bp_twin_set", "locker_large": "bp_cargo_rack", "battery_bank": "bp_battery_bank", "cutter_mk2": "bp_plasma_cutter",
	"scrubber_amine": "bp_amine", "auto_miner": "bp_seabed_miner", "drill_arm": "bp_drill_arm"}
## What the first hour and the trip to KESTREL need: never locked.
const OPEN := ["steel_plate", "copper_wire", "glass", "pipe", "mechanical_parts", "electronics", "polymer", "soda_lime", "titanium_plate", "battery_cell", "acrylic", "sapphire_glass",
	"bottle_small", "fins", "flare", "scanner", "cutter", "welder", "speargun", "medkit", "hull", "hull_ti", "window", "window_ti", "door", "door_ti", "hatch", "hatch_ti", "moonpool", "deck", "ladder",
	"battery_small", "crank", "turbine_small", "turbine_large", "electrolyzer", "scrubber_lime", "room_vent", "sea_vent", "gas_mixer", "bottle_filler", "tank_gas", "bilge_pump", "desalinator",
	"airlock_panel", "fabricator", "fabricator_mk2", "smelter", "chem_bench", "galley", "locker", "bed", "helm", "thruster", "thruster_large", "ballast_tank", "dock_collar", "sub_keel", "sub_lamp",
	"thermo_vent", "vent_collector", "sonar_station", "research_bench", "wall_monitor", "logic_chip", "console", "fuel_cell"]

var ui: Node
var p: Player
var o: Dictionary
var base: Structure
var world: Node3D
var heard: Array = []

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame
func press(action: String) -> void:
	var e: InputEvent = InputActions.event_for(InputActions.LIST[action][1]); e.pressed = true; get_viewport().push_input(e); await frames()
	var u: InputEvent = e.duplicate(); u.pressed = false; get_viewport().push_input(u); await frames()

func run() -> void:
	Game.creative = false; Game.known = {}; Game.flags = {}; Game.seed_ = 1337
	if Recorder.it == null: var r: Node = load("res://main/recorder.gd").new(); r.name = "Recorder"; Game.add_child(r)
	var f := func(bp: String, from: String) -> void: heard.append([bp, from])
	Events.learned.connect(f)
	_locks()
	var w := UI.make_world(); base = w.base; o = w.o
	world = Node3D.new(); world.set_script(UI.FakeWorld); add_child(world); Game.world = world
	p = UI.make_player(o.fab.world_pos() + Vector3(0, 0, 1.6)); world.add_child(p); Game.player = p
	ui = load("res://ui/ui_root.gd").new(); world.add_child(ui); Game.ui = ui; world.sys["ui"] = ui; world.sys["player"] = p; Game.state = Game.State.PLAYING; ui.start(true)
	for i in 50: Sim.step(0.1)
	p.medium = Sim.sample(p.eye_pos()); await frames(3)
	await _crafting(); await _building(); await _bench(); await _banner(); await _journal(); await _map(); await _saving()
	Events.learned.disconnect(f)
	ui.close_all(); await frames()
	Game.player = null; Game.ui = null; Game.world = null; Game.state = Game.State.MENU; world.queue_free(); await frames(3); Sim.reset()
	Game.known = {}; Game.flags = {}

# ------------------------------------------------------------------------------------------------- locks
func _locks() -> void:
	Progress.ensure_locks()
	for id: String in TABLE:
		var bp: String = TABLE[id]
		T.check(Registry.blueprint_of(id) == bp, "%s is locked by %s (got %s)" % [id, bp, Registry.blueprint_of(id)])
		T.check(not Game.knows(id), "%s is unknown at the start" % id)
	for r: String in ["scooter", "rebreather", "suit_thermal", "suit_hard", "fuel_pellet", "composite", "bottle_twin", "cutter_mk2"]: T.check(Registry.recipes.has(r) and not Game.knows(r), "recipe %s is locked by what it makes" % r)
	for id: String in OPEN: T.check(Game.knows(id), "%s is known from the start" % id)
	for r: String in Registry.recipes:
		var out: Dictionary = Registry.recipes[r].out
		if out.keys().any(func(i: String) -> bool: return i in OPEN): T.check(Game.knows(r), "recipe %s for a first-hour thing is open" % r)
	# ids other files define later get their blueprint from the table
	var real_item: Variant = Registry.items.get("scooter_mk2"); var real_dev: Variant = Registry.devices.get("sonar_mast"); Progress._sig = -1
	Registry.items["scooter_mk2"] = {"id": "scooter_mk2", "name": "Sea scooter mk2", "cat": "gear", "stack": 1}
	Registry.devices["sonar_mast"] = {"id": "sonar_mast", "name": "Sonar mast", "cat": "control", "blueprint": "bp_own"}
	Progress.ensure_locks()
	T.check(Registry.blueprint_of("scooter_mk2") == "bp_scooter2" and not Game.knows("scooter_mk2"), "a late id gets the blueprint of the table")
	T.check(Registry.blueprint_of("sonar_mast") == "bp_own", "a late id keeps a blueprint of its own")
	Registry.items.erase("scooter_mk2"); Registry.devices.erase("sonar_mast")
	if real_item != null: Registry.items["scooter_mk2"] = real_item
	if real_dev != null: Registry.devices["sonar_mast"] = real_dev
	Progress._sig = -1; Progress.ensure_locks()
	# names, hints, lines
	var all := Progress.all_blueprints()
	T.check(all.size() >= 12 and all.has("bp_scooter") and all.has("bp_battery_bank") and all.has("bp_scooter2") == Registry.items.has("scooter_mk2"), "the blueprint list has what exists (%d)" % all.size())
	for bp: String in all:
		T.check(Progress.name_of(bp) != "" and Progress.hint_of(bp) != "" and not Progress.unlocks(bp).is_empty(), "%s has a name, a hint and something to unlock" % bp)
	T.check(Progress.lock_line("scooter").begins_with("Blueprint not found: sea scooter.") and Progress.lock_line("scooter").contains("Sink"), "a lock says what opens it: " + Progress.lock_line("scooter"))
	T.check(Progress.made_at("bp_scooter") == "Made at the fabricator.", "scooter: " + Progress.made_at("bp_scooter"))
	T.check(Progress.made_at("bp_reactor") == "In the build menu, and made at the chemistry bench.", "reactor: " + Progress.made_at("bp_reactor"))
	T.check(Progress.made_at("bp_plasma_cutter") == "Made at the precision fabricator.", "plasma cutter: " + Progress.made_at("bp_plasma_cutter"))
	T.check(Progress.made_at("bp_cargo_rack") == "In the build menu.", "cargo rack: " + Progress.made_at("bp_cargo_rack"))
	T.check(Registry.items.has("data_tape") and int(Registry.items.data_tape.stack) > 1 and Registry.devices.has("research_bench"), "the tape and the bench exist")
	Game.creative = true; T.check(Game.knows("scooter") and Game.knows("reactor"), "creative knows everything"); Game.creative = false

# ------------------------------------------------------------------------------------------------- crafting
func _crafting() -> void:
	var fab: Device = o.fab
	T.check(not fab.recipes().has("scooter") and fab.locked_recipes().has("scooter") and fab.recipes().has("pipe"), "the fabricator does not list a locked recipe")
	var bag := Inventory.new(12); bag.add("battery_cell", 3); bag.add("mechanical_parts", 3); bag.add("steel_plate", 3)
	T.check(not fab.start("scooter", bag), "a locked recipe cannot start"); T.check(bag.count("battery_cell") == 3, "and takes nothing")
	var w: UIWindow = ui.open_device(fab); await get_tree().create_timer(0.3).timeout
	T.check(w.id == "crafter" and w._entries.has("scooter") and not w._entries.scooter.open_, "the window still shows it, greyed")
	T.check(w._entries.scooter._need.text == "Blueprint not found", "its line says why: " + w._entries.scooter._need.text)
	w._select("scooter"); T.check(w._make.is_empty() and _texts(w._detail).contains("Blueprint not found") and _texts(w._detail).contains("Sink"), "the detail names the lock and where to look")
	w._select("cutter_mk2"); T.check(_texts(w._detail).contains("precision fabricator"), "a recipe locked twice also names the better machine")
	ui.close_all(); await frames()
	T.check(Game.learn("bp_scooter", "the Sink rim"), "learn the scooter")
	T.check(fab.recipes().has("scooter") and fab.start("scooter", bag), "learned: listed and it starts"); fab.cancel(0, bag)
	w = ui.open_device(fab); await get_tree().create_timer(0.3).timeout
	T.check(w._entries.scooter.open_ and w._entries.scooter._need.text != "Blueprint not found", "the window lists it as open now"); ui.close_all(); await frames()

func _texts(n: Node) -> String:
	var out := ""
	for l: Node in n.find_children("*", "Label", true, false): out += (l as Label).text + "\n"
	for b: Node in n.find_children("*", "Button", true, false): out += (b as Button).text + "\n"
	return out

# ------------------------------------------------------------------------------------------------- building
func _building() -> void:
	var b := UI.FakeBuilder.new(); add_child(b); world.sys["builder"] = b
	var w: UIWindow = ui.open("build_menu"); await frames(3)
	var reactor: Dictionary = {}; var hull: Dictionary = {}
	for x: Dictionary in w._parts:
		if x.id == "reactor": reactor = x
		if x.id == "hull": hull = x
	T.check(reactor.get("locked", false) and not hull.get("locked", true), "the reactor is locked on the parts list, the hull is not")
	w._go("power"); var ids: Array = w._cards.map(func(c: Control) -> String: return c.part.id)
	T.check(ids.has("reactor") and ids.find("reactor") > ids.find("battery_small") and ids.find("battery_bank") > ids.find("crank"), "locked parts stay listed, after the open ones")
	var card: Control
	for c: Control in w._cards: if c.part.id == "reactor": card = c
	T.check(card != null and not card._ready_, "the locked card is greyed")
	w._choose(reactor); await frames()
	T.check(b.got.is_empty() and ui.is_open() and ui.top() == w, "choosing a locked part does not hand it to the builder")
	T.check(_texts(w._detail).contains("Blueprint not found") and _texts(w._detail).contains("power house"), "the detail names the lock and the place")
	w._search.text = "reactor"; w._fill(); T.check(w._cards.size() > 0 and w._cards[0].part.id == "reactor", "search still finds locked parts")
	ui.close_all(); await frames()
	Game.learn("bp_reactor", "Haldane power house")
	w = ui.open("build_menu"); await frames(3)
	for x: Dictionary in w._parts: if x.id == "reactor": reactor = x
	T.check(not reactor.locked, "learned: the reactor is open"); w._choose(reactor); await frames()
	T.check(b.got == ["device", "reactor", 0] and not ui.is_open(), "and goes to the builder")
	b.cancel(); world.sys.erase("builder"); b.queue_free()

# ------------------------------------------------------------------------------------------------- research bench
func _bench() -> void:
	var rb: Device = UI.put(base, "research_bench", Vector3(5.2, 0, 2.6)); Sim.step(0.1)
	T.check(rb.status == "No power cable", "no cable: " + rb.status)
	UI.wire(base, rb, "power", o.bat, "power", 1); Sim.step(0.1); Sim.step(0.1)
	T.check(rb.status == "Waiting for a tape" and not rb.active and rb.demand(0) < 20.0, "idle without a tape: %s, %.0f W" % [rb.status, rb.demand(0)])
	p.inventory.add("data_tape", 3)
	T.check(rb.on_use(p, "alt_interact") and rb.inventory().count("data_tape") == 3 and p.inventory.count("data_tape") == 0, "tapes go in by hand")
	T.check(rb.use_text("alt_interact") == "Load tapes", "the prompt says so")
	var known0 := Game.known.size()
	Sim.step(0.1); T.check(rb.active and rb.state.reading and rb.inventory().count("data_tape") == 2 and rb.demand(0) > 250.0, "starts reading the first tape at about 300 W")
	var t := 0.0
	while Game.known.size() == known0 and t < 400.0: Sim.step(0.1); t += 0.1
	T.check(Game.known.size() == known0 + 1, "a tape becomes a blueprint")
	T.near(t, 180.0, 2.0, "one tape takes about three minutes at full power")
	var first: String = heard[-1][0]
	T.check(first in Progress.POOL[0] and heard[-1][1] == Progress.TAPE_FROM, "the first plan is from the first tier: %s from %s" % heard[-1])
	T.check(String(rb.state.last).begins_with("Blueprint:"), "the bench says what it was: " + String(rb.state.last))
	# the rest through the pool, quickly: each tape set to its last moment
	var order: Array[String] = [first]
	rb.inventory().add("data_tape", 6)
	for i in 30:
		if rb.inventory().count("data_tape") == 0 and not rb.state.reading: rb.inventory().add("data_tape", 3)
		Sim.step(0.1)
		if rb.state.reading: rb.state.progress = 0.9995; Sim.step(0.1)
		if heard[-1][0] != order[-1]: order.append(heard[-1][0])
		if Progress.research_left() == 0: break
	var tiers: Array[int] = []
	for bp: String in order:
		for k in Progress.POOL.size(): if bp in Progress.POOL[k]: tiers.append(k)
	var rising := true
	for i in range(1, tiers.size()): rising = rising and tiers[i] >= tiers[i - 1]
	var pool := 0
	for tier: Array in Progress.POOL: for bp: String in tier: pool += int(Progress.table().has(bp))
	T.check(order.size() == pool and rising, "tapes give every plan of the pool, tier by tier: %s" % [order])
	T.check((Game.flags.get("tape_logs", {}) as Dictionary).size() == Progress.TAPE_LOGS.size(), "then the log fragments (%d)" % (Game.flags.get("tape_logs", {}) as Dictionary).size())
	T.check(Progress.next_research().kind == "none" and Progress.research_left() == 0, "and then nothing")
	rb.inventory().add("data_tape", 2); var n: int = rb.inventory().count("data_tape"); for i in 12: Sim.step(0.1)
	T.check(rb.status == "Nothing new on these tapes" and rb.inventory().count("data_tape") == n and not rb.active, "a read-out pool keeps the tapes and says so: " + rb.status)
	rb.set_control("unload", true); T.check(rb.inventory().count("data_tape") == 0 and p.inventory.count("data_tape") >= n, "tapes come out again")
	rb.set_control("load", true); T.check(rb.inventory().count("data_tape") == mini(n, 6) and p.inventory.count("data_tape") == maxi(0, n - 6), "and go in from the window")
	# saved with the base
	rb.state.reading = true; rb.state.progress = 0.4; rb.state.last = "Blueprint: Test"
	var d := rb.to_data(); var copy: Device = UI.put(base, "research_bench", Vector3(5.2, 0, 4.2)); copy.from_data(d)
	T.check(copy.state.reading and absf(float(copy.state.progress) - 0.4) < 0.001 and copy.inventory().count("data_tape") == rb.inventory().count("data_tape") and copy.state.last == "Blueprint: Test", "the bench keeps its tape, rack and last read in a save")
	var had := p.inventory.count("data_tape"); base.remove_device(copy.uid); T.check(p.inventory.count("data_tape") == had + 1, "taking it apart mid-tape gives the tape back")
	rb.state.reading = false; rb.state.progress = 0.0
	# the model builds, with and without a machine behind it
	var v := Visuals.create("research_bench", rb); add_child(v); v.refresh(0.5); T.check(v.get("reel_a") != null and v.get("panel") != null, "the bench model builds"); v.queue_free()
	var ghost := Visuals.create("research_bench"); add_child(ghost); T.check(ghost.get_child_count() > 3, "and as a ghost"); ghost.queue_free()
	o["bench"] = rb

# ------------------------------------------------------------------------------------------------- banner
func _banner() -> void:
	var fb: Node = ui.get_node_or_null("FindsBanner")
	T.check(fb != null, "the UI root has a finds banner")
	if fb == null: return
	fb._queue.clear(); fb._next(); T.check(fb.showing == "" and not fb._box.visible, "the plate is down with nothing waiting")
	Game.known.erase("bp_rebreather"); Game.learn("bp_rebreather", "Sink, deepest gallery"); await frames(2)
	T.check(fb.showing == "bp_rebreather" and fb._box.visible, "a new blueprint goes up on the plate")
	T.check(fb._title.text == "Rebreather" and fb._made.text == "Made at the fabricator." and fb._from.text.begins_with("Found: Sink, deepest gallery."), "plate: %s / %s / %s" % [fb._title.text, fb._made.text, fb._from.text])
	T.check(fb._from.text.contains(InputActions.key_name("journal")), "it names the journal key")
	Game.learn("bp_thermal", "lava tubes"); T.check(fb._queue.size() == 1, "a second one waits its turn")
	await get_tree().create_timer(fb.HOLD + fb.FADE_OUT + 0.3).timeout
	T.check(fb.showing == "bp_thermal", "then shows")
	await get_tree().create_timer(fb.HOLD + fb.FADE_OUT + 0.3).timeout
	T.check(fb.showing == "" and not fb._box.visible, "and the plate goes away")
	Events.scanned.emit("bass"); Events.scanned.emit("ore_copper"); Events.scanned.emit("bass")
	T.check((Game.flags.get("scanned", {}) as Dictionary).size() == 2, "scans are kept for the journal")
	Game.flags.erase("seen_tape"); Events.item_gained.emit("data_tape", 1); Events.item_gained.emit("data_tape", 1); await frames()
	var said: Array = ui.hud.toasts._live.filter(func(t: Control) -> bool: return String(t.key).contains("research bench"))
	T.check(Game.flags.get("seen_tape", false) and said.size() == 1 and said[0]._n == 1, "the first tape says what it is for, once")

# ------------------------------------------------------------------------------------------------- journal
class Places extends Node:
	var items: Array = []
	func list() -> Array: return items
class FakeStory extends Node:
	var current := {"id": "sink", "title": "The Sink", "text": "Divers went down a blue hole on the shelf. Find it.", "progress": 1.0, "goal": 3.0, "pos": Vector3(120, -38, -260), "chapter": 2}
	var done := {"gauge": true, "air": true}
	var _objectives: Array = [{"id": "gauge", "title": "Read the air"}, {"id": "air", "title": "Keep the air"}, {"id": "sink", "title": "The Sink"}]

func _places_setup() -> void:
	var sites := Places.new(); sites.items = [{"id": "supply_boat", "name": "MV Corrie", "pos": Vector3(80, -40, -120), "found": true, "radius": 14.0}, {"id": "kestrel", "name": "Station KESTREL", "pos": Vector3(0, -900, 900), "found": false, "radius": 30.0}]
	var caves := Places.new(); caves.items = [{"id": "sink", "name": "The Sink", "kind": "karst", "pos": Vector3(120, -38, -260), "radius": 30.0, "found": false, "heard": true}, {"id": "tubes", "name": "Unknown echo", "kind": "lava", "pos": Vector3(-200, -250, 300), "radius": 40.0, "found": false, "heard": false}]
	var pois := Places.new(); pois.items = [{"id": "camp_1", "name": "Survey camp", "kind": "survey_camp", "pos": Vector3(-60, -45, -80), "radius": 10.0, "found": true, "heard": false}, {"id": "barge_1", "name": "Large metal echo", "kind": "salvage_barge", "pos": Vector3(300, -110, 100), "radius": 15.0, "found": false, "heard": true}]
	for e: Array in [["sites", sites], ["caves", caves], ["pois", pois], ["story", FakeStory.new()]]: world.add_child(e[1]); world.sys[e[0]] = e[1]

func _journal() -> void:
	var w: UIWindow = ui.open("journal"); await frames(3)
	T.check(w != null and w.id == "journal", "the journal opens with no places, story or sites")
	for t: Array in w.TABS: w._go(t[0]); await frames(); T.check(w._body.get_child_count() > 0, "empty page %s still says something" % t[0])
	ui.close_all(); await frames()
	_places_setup()
	var ps := Progress.places()
	T.check(ps.size() == 4 and ps.filter(func(x: Dictionary) -> bool: return x.found).size() == 2, "places: found and heard, not the unheard (%d)" % ps.size())
	T.check(Progress.places(true).size() == 6, "all of them on request")
	T.check(ps.any(func(x: Dictionary) -> bool: return x.id == "sink" and x.heard and x.kind == "karst" and x.system == "caves"), "a heard cave keeps its kind and system")
	await press("journal"); T.check(ui.top() != null and ui.top().id == "journal", "the journal key opens it")
	w = ui.top(); w._go("goals"); await frames()
	var g := _texts(w._body)
	T.check(g.contains("Chapter 2") and g.contains("Look around") and g.contains("The Sink") and g.contains("1 of 3"), "goals: chapter, objective and count")
	T.check(g.contains("Heard of: Large metal echo") and g.contains("Read the air"), "goals: leads and what is done")
	w._go("places"); await frames(); var pl := _texts(w._body)
	T.check(pl.contains("2 found, 2 heard of") and pl.contains("MV Corrie") and pl.contains("Survey camp") and pl.contains("Cave, heard of") and not pl.contains("Station KESTREL"), "places page")
	T.check(pl.contains("%03d" % w.bearing(w.me(), Vector3(80, -40, -120))) and pl.contains("40 m"), "places give bearing and depth")
	w._go("blueprints"); await frames(); var bp := _texts(w._body)
	var all := Progress.all_blueprints(); var known := all.filter(func(b: String) -> bool: return Game.known.has(b)).size()
	T.check(bp.contains("%d of %d known" % [known, all.size()]) and bp.contains("Unknown") and bp.contains("Read off a data tape.") and bp.contains("Found: Haldane power house."), "blueprints page: count, unknown, where found")
	T.check(bp.contains(Progress.hint_of("bp_hardsuit")), "an unknown one gives its hint")
	w._go("logs"); await frames(); var lg := _texts(w._body)
	T.check(lg.contains("Data tapes") and lg.contains(Progress.log_entry("tape_payroll").title), "logs page files the tape fragments")
	w._show_log("tape_survey"); T.check(_texts(w._paper).contains("crack system") and _texts(w._paper).contains("Survey grid 7"), "a log opens on the paper")
	w._go("life"); await frames(); var lf := _texts(w._body)
	T.check(lf.contains("Ledge bass") and lf.contains("Copper ore") and lf.contains("Life   1 of") and lf.contains("Minerals   1 of"), "life and minerals page")
	var e := InputEventKey.new(); e.keycode = KEY_3; e.physical_keycode = KEY_3; e.pressed = true; get_viewport().push_input(e); await frames()
	T.check(w._tab == "blueprints", "number keys change the page")
	var small := 0
	for l: Node in w.find_children("*", "Label", true, false): if (l as Label).is_visible_in_tree() and (l as Label).get_theme_font_size("font_size") < 15: small += 1
	T.check(small == 0, "no text under 15 px (%d)" % small)
	await press("journal"); T.check(not ui.is_open(), "the journal key closes it")
	ui.open("journal", {"log": "tape_relay"}); await frames(2); T.check(ui.top()._tab == "logs" and ui.top()._log == "tape_relay", "a log can be opened directly"); ui.close_all(); await frames()

# ------------------------------------------------------------------------------------------------- map
func _map() -> void:
	var w: UIWindow = ui.open("map"); await frames(3)
	var things: Array = w._chart.collect()
	var by := {}
	for x: Dictionary in things: by[x.name] = x
	T.check(by.has("MV Corrie") and by["MV Corrie"].glyph == "site" and by.has("Survey camp") and by["Survey camp"].glyph == "poi", "found places on the chart by name")
	T.check(by.has("? The Sink") and by["? The Sink"].glyph == "heard" and float(by["? The Sink"].range) >= 45.0, "a heard place is a ? in a ring")
	T.check(by.has("?") and not by.has("Unknown echo") and not by.has("Station KESTREL"), "a heard echo without a name is just ?, unheard places are not there")
	T.check(things.any(func(x: Dictionary) -> bool: return x.glyph == "base"), "the base is still on the chart")
	var n: int = Recorder.it.markers.size(); w._new_mark(Vector3(50, 0, 60)); await frames()
	T.check(Recorder.it.markers.size() == n + 1, "right click places a mark")
	for c in w.get_children(): if c is PopupPanel: (c as PopupPanel).hide()
	await frames()
	w._chart.size = Vector2(800, 600); w._chart.mid = Vector2(50, 60); w._chart.mpp = 1.0
	var at: Vector2 = w._chart.to_px(Vector3(Recorder.it.markers[-1].x, 0, Recorder.it.markers[-1].z)) + Vector2(0, -2)
	var click := InputEventMouseButton.new(); click.button_index = MOUSE_BUTTON_RIGHT; click.pressed = true; click.position = at
	w._chart._gui_input(click); await frames()
	T.check(Recorder.it.markers.size() == n, "right click on a mark takes it away")
	w._chart.redraw(); await frames(2)
	ui.close_all(); await frames()

# ------------------------------------------------------------------------------------------------- saving
func _saving() -> void:
	Recorder.it.markers.append({"name": "Cave mouth", "x": 120.0, "z": -250.0, "kind": 3})
	var slot := "test_progression"
	T.check(Game.save_game(slot), "the game saves")
	var d := Game.read_save(slot)
	T.check((d.get("known", {}) as Dictionary).has("bp_scooter") and String(d.known.bp_reactor.from) == "Haldane power house", "learned blueprints are saved with where they came from")
	T.check((d.flags.get("scanned", {}) as Dictionary).has("bass") and (d.flags.get("tape_logs", {}) as Dictionary).size() == Progress.TAPE_LOGS.size() and d.flags.get("seen_tape", false), "scans, fragments and the first-tape note are saved")
	T.check((d.get("recorder", {}).get("markers", []) as Array).any(func(m: Dictionary) -> bool: return m.name == "Cave mouth"), "marks are saved")
	var bench := false
	for s: Dictionary in d.sim.structures:
		for dv: Dictionary in s.devices: if dv.id == "research_bench" and (dv.inv as Array).size() > 0: bench = true
	T.check(bench, "the bench and its tape rack are in the save")
	var keep := Game.known.duplicate(true); var flags := Game.flags.duplicate(true)
	Game.known = {}; Game.flags = {}; Game.known = d.known; Game.flags = d.flags
	T.check(Game.known == keep and (Game.flags.scanned as Dictionary) == (flags.scanned as Dictionary), "and come back the same")
	T.check(Game.knows("scooter") and not Game.knows("suit_hard"), "what was learned stays learned")
	Recorder.it.markers.pop_back()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path(slot)))
