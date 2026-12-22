extends Node
## Pictures of progression: the journal pages, the sonar map with places found and heard of, a locked part in the build menu and
## in a fabricator, the research bench window and the plate that goes up when a blueprint is found. PPSHOT=name,name renders some.
## Shots go to user://shots/progression/.
const OUT := "user://shots/progression/"
const UI := preload("res://tests/test_ui.gd")
const Menus := preload("res://tests/shot_menus.gd")
const Recorder := preload("res://main/recorder.gd")
var T
var ui: Node
var world: Node3D
var p: Player
var only: PackedStringArray

class Places extends Node:
	var items: Array = []
	func list() -> Array: return items
class FakeStory extends Node:
	var current := {}
	var chapter := 2
	var done := {"gauge": true, "air": true, "power": true}
	var _objectives: Array = [{"id": "gauge", "title": "Read the air"}, {"id": "air", "title": "Keep the air clean"}, {"id": "power", "title": "Keep the lights on"}, {"id": "sink", "title": "The Sink"}]

func want(id: String) -> bool: return only.is_empty() or id in only
func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT); only = OS.get_environment("PPSHOT").split(",", false)
	Settings.path = "user://test_settings_progression.cfg"; Settings.put("video/mode", "windowed"); Settings.apply()
	var bg := ColorRect.new(); bg.color = Color("0b1f26"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var under := CanvasLayer.new(); under.layer = -5; under.add_child(bg); add_child(under)
	Game.creative = false; Game.known = {}; Game.flags = {}
	var o := Menus.stage(); Game.difficulty = "standard"
	var rb := Sim.base.add_device("research_bench", Transform3D(Basis.IDENTITY, Vector3(7.4, 0, 3.4))); Menus.wire(Sim.base, "power", o.bat, "power", rb, "power"); Sim.base.rebuild_nets()
	var fab := Sim.base.add_device("fabricator", Transform3D(Basis.IDENTITY, Vector3(3.6, 0, 3.4))); Menus.wire(Sim.base, "power", o.bat, "power", fab, "power"); Sim.base.rebuild_nets()
	world = Node3D.new(); world.set_script(UI.FakeWorld); add_child(world); Game.world = world
	p = UI.make_player(Sim.base.to_world(Vector3(2.0, 0.1, 2.0))); world.add_child(p); Game.player = p; p.set_process(false); p.set_physics_process(false)
	p.global_position = Sim.base.to_world(Vector3(2.0, 0.1, 2.0)); p.inventory.add("data_tape", 2); p.inventory.add("titanium_plate", 2); p.inventory.add("battery_cell", 4)
	ui = load("res://ui/ui_root.gd").new(); world.add_child(ui); Game.ui = ui; world.sys["ui"] = ui; world.sys["player"] = p; Game.state = Game.State.PLAYING; ui.start(true)
	_places(p.global_position)
	# a few days in: plans from the Sink and off tapes, two fragments, some scans
	Sim.time = 4.4 * Defs.DAY_LENGTH
	Game.known["bp_battery_bank"] = {"from": "A data tape", "t": 2.2 * Defs.DAY_LENGTH}; Game.known["bp_cargo_rack"] = {"from": "A data tape", "t": 3.1 * Defs.DAY_LENGTH}
	Game.known["bp_scooter"] = {"from": "the Sink rim", "t": 4.1 * Defs.DAY_LENGTH}
	var Progress := load("res://data/items/progress.gd"); Progress.read_log("tape_payroll"); Progress.read_log("tape_survey")
	for id: String in ["bass", "perch", "kelp", "fan", "ore_copper", "ore_iron", "quartz_sand", "ore_titanium"]: Events.scanned.emit(id)
	rb.inventory().add("data_tape", 3)
	for i in 40: Sim.step(0.1)
	rb.state.progress = 0.62; Sim.step(0.1)
	Recorder.it.markers.clear(); Recorder.it.markers.append({"name": "Copper ridge", "x": p.global_position.x + 70.0, "z": p.global_position.z - 30.0, "kind": 1})
	for i in 30: Recorder.it.reveal(p.global_position + Vector3(i * 9.0, 0, -i * 8.0), 80)
	for i in 20: Recorder.it.reveal(p.global_position + Vector3(-i * 8.0, 0, i * 6.0), 60)
	var ui_frames := 16
	if want("journal"):
		var w: UIWindow = ui.open("journal", {"tab": "goals"}); await T.shot(OUT + "journal_goals.png", ui_frames)
		for t: String in ["places", "blueprints", "logs", "life"]: w._go(t); await T.shot(OUT + "journal_%s.png" % t, 8)
		ui.close_all(); await frames()
	if want("map"):
		var w: UIWindow = ui.open("map", {"at": p.global_position}); w._chart.zoom_to(0.7); await T.shot(OUT + "map.png", 70)
		ui.close_all(); await frames()
	if want("build"):
		var w: UIWindow = ui.open("build"); await frames(3); w._go("power"); await frames()
		for x: Dictionary in w._parts: if x.id == "reactor": w._show(x)
		await T.shot(OUT + "build_locked.png", ui_frames); ui.close_all(); await frames()
	if want("crafter"):
		var w: UIWindow = ui.open_device(fab); await frames(3); w._select("rebreather"); await T.shot(OUT + "crafter_locked.png", ui_frames); ui.close_all(); await frames()
	if want("bench"):
		ui.open_device(rb); await T.shot(OUT + "bench_window.png", ui_frames); ui.close_all(); await frames()
	if want("banner"):
		Game.learn("bp_rebreather", "Sink, deepest gallery"); await get_tree().create_timer(0.9).timeout; await T.shot(OUT + "banner.png", 2)
		await get_tree().create_timer(7.0).timeout
	ui.close_all(); await frames()
	Game.player = null; Game.ui = null; Game.world = null; Game.state = Game.State.MENU; world.queue_free(); await frames(3)
	Game.known = {}; Game.flags = {}
	DirAccess.remove_absolute("user://test_settings_progression.cfg")

## Places around the diver, as the sites, caves and pois systems would list them, and an objective.
func _places(at: Vector3) -> void:
	var y := func(dx: float, dz: float) -> Vector3: return Vector3(at.x + dx, WorldGen.height(at.x + dx, at.z + dz), at.z + dz)
	var sites := Places.new(); sites.items = [{"id": "supply_boat", "name": "MV Corrie", "pos": y.call(140.0, -110.0), "found": true, "radius": 14.0}, {"id": "lab", "name": "Haldane", "pos": y.call(-700.0, 900.0), "found": false, "heard": true, "radius": 120.0}]
	var caves := Places.new(); caves.items = [{"id": "sink", "name": "The Sink", "kind": "karst", "pos": y.call(-180.0, -210.0), "radius": 30.0, "found": false, "heard": true}]
	var pois := Places.new(); pois.items = [{"id": "camp_1", "name": "Survey camp", "kind": "survey_camp", "pos": y.call(-90.0, 60.0), "radius": 10.0, "found": true}, {"id": "plane", "name": "Light aircraft", "kind": "aircraft", "pos": y.call(60.0, 140.0), "radius": 10.0, "found": true},
		{"id": "barge_1", "name": "Large metal echo", "kind": "salvage_barge", "pos": y.call(260.0, 60.0), "radius": 15.0, "found": false, "heard": true}]
	var story := FakeStory.new(); story.current = {"id": "sink", "title": "The Sink", "text": "The boat crew talked about a blue hole on the shelf where the cave divers went. Find it and see what they left.", "progress": 1, "goal": 3, "pos": caves.items[0].pos}
	for e: Array in [["sites", sites], ["caves", caves], ["pois", pois], ["story", story]]: world.add_child(e[1]); world.sys[e[0]] = e[1]
