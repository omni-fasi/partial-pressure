extends Node
## The goal as the diver sees it, on a light stage (the lander, the HUD and the windows; no 3D world, so it stays small):
## chapter 2 on the HUD, the journal's Goals page, and chapter 4 with the town's power half done.
## PNGs go to user://shots/story/ as ch2_hud.png, ch2_journal.png, ch4_hud.png, ch4_journal.png, end_card.png.
var T
const OUT := "user://shots/story/%s.png"
const UI := preload("res://tests/test_ui.gd")
const Starter := preload("res://main/starter_base.gd")

class Places extends Node:
	var items: Array = []
	func list() -> Array: return items
	func hear(id: String) -> void:
		for e: Dictionary in items: if e.id == id and not e.found: e.heard = true

## Enough of Haldane for the story to read: where it is, whether it is found, how far the turbine set is mended.
class FakeTown extends Node:
	const DO := {"bearing": "Fit a new bearing", "exciter": "Fit an exciter board", "windings": "Rewind the stator"}
	const NEEDS := {"bearing": {"mechanical_parts": 4}, "exciter": {"electronics": 2}, "windings": {"copper_wire": 6}}
	var title := "Haldane"
	var pos := Vector3.ZERO
	var found := true
	var fixed := {"bearing": true}
	var bore_open := false
	func next_stage() -> String:
		for st: String in ["bearing", "exciter", "windings"]: if not fixed.get(st, false): return st
		return ""
	func generator_on() -> bool: return false
	func lit_count() -> int: return 0
class FakeSites extends Places:
	var town: FakeTown
	func site(id: String) -> Node: return town if id == "city" else null
	func logs_read() -> Array: return []
	func log_count() -> int: return 40

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func run() -> void:
	Settings.path = "user://test_settings_story.cfg"; Settings.put("video/mode", "windowed"); Settings.apply()
	var bg := ColorRect.new(); bg.color = Color("0b1f26"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var under := CanvasLayer.new(); under.layer = -5; under.add_child(bg); add_child(under)
	Game.seed_ = 1337; WorldGen.setup(1337); Game.creative = false; Game.known = {}; Game.flags = {"skip_tutorial": true}; Game.difficulty = "standard"
	Sim.running = false; Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base); Sim.time = 0.3 * Defs.DAY_LENGTH
	var world := Node3D.new(); world.set_script(UI.FakeWorld); add_child(world); Game.world = world
	var home := Sim.base.to_world(Structure.cell_center(Starter.CELLS[1]))
	var p := UI.make_player(home + Vector3(0, -0.9, 0)); world.add_child(p); Game.player = p; p.set_process(false); p.set_physics_process(false)
	p.inventory.add("data_tape", 2)
	var y := func(dx: float, dz: float) -> Vector3: return Vector3(home.x + dx, WorldGen.height(home.x + dx, home.z + dz), home.z + dz)
	var caves := Places.new(); caves.items = [{"id": "sink", "name": "The Sink", "kind": "karst", "pos": y.call(-260.0, -310.0), "radius": 30.0, "found": false, "heard": false}]
	var town := FakeTown.new(); town.pos = y.call(440.0, 910.0); town.found = false
	var sites := FakeSites.new(); sites.town = town; sites.items = [{"id": "city", "name": "Haldane", "kind": "town", "pos": town.pos, "radius": 56.0, "found": false, "heard": false}]
	for e: Array in [["caves", caves], ["sites", sites], ["town", town]]: world.add_child(e[1]); world.sys[e[0]] = e[1]
	var ui: Node = load("res://ui/ui_root.gd").new(); world.add_child(ui); Game.ui = ui; world.sys["ui"] = ui; world.sys["player"] = p
	var st: Node = load("res://main/story.gd").new(); world.add_child(st); world.sys["story"] = st
	Game.state = Game.State.PLAYING; ui.start(true); st.start(true)
	await frames(4)
	print("  goal: %s (chapter %d %s): %s" % [st.current.get("id"), st.chapter, st.chapter_title(), st.current.get("text")])
	T.check(st.chapter == 2 and st.current.get("id") == "sink", "chapter 2 opens on the Sink (%s)" % st.current.get("id"))
	T.check(caves.items[0].heard, "the Sink is heard of, so the journal lists it")
	await T.shot(OUT % "ch2_hud", 24)
	ui.open("journal", {"tab": "goals"})
	await T.shot(OUT % "ch2_journal", 16)
	ui.close_all(); await frames()
	# a while later: the Sink, the bench and the tubes done, the town found and its turbine set half mended
	for o: Dictionary in st._objectives: if int(o.ch) <= 3: st.done[o.id] = true
	town.found = true; sites.items[0].found = true
	st._advance(); await frames(4)
	print("  goal: %s (chapter %d): %s %.0f/%.0f" % [st.current.get("id"), st.chapter, st.current.get("text"), st.current.get("progress", 0.0), st.current.get("goal", 0.0)])
	T.check(st.chapter == 4 and st.current.get("id") == "power" and st.current.get("progress") == 1.0, "chapter 4: Haldane's power, one step done (%s)" % st.current.get("id"))
	await T.shot(OUT % "ch4_hud", 24)
	ui.open("journal", {"tab": "goals"})
	await T.shot(OUT % "ch4_journal", 16)
	ui.close_all(); await frames()
	st.ending = "open"; st._advance(); st._show_end("open")
	await T.shot(OUT % "end_card", 24)
	Game.player = null; Game.ui = null; Game.world = null; Game.state = Game.State.MENU; world.queue_free(); await frames(3)
	Game.known = {}; Game.flags = {}
	DirAccess.remove_absolute("user://test_settings_story.cfg")
