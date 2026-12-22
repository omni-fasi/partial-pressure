extends Node
## Rough handling: a save written over, torn off, damaged or made in the middle of everything (a ready-made room going up, a frame half
## welded, a boat starting, a trial running, a salvage part under a lift bag on the line, a fabricator keeping parts in stock); three new
## worlds; ten times out and in again. Any script error or engine error on the way fails it.
var T
const Plans := preload("res://vehicles/templates.gd")
const Start := preload("res://vehicles/boat_start.gd")
const Autosave := preload("res://main/autosave.gd")
const SLOT := "test_rough"
var ear := Ear.new()

## Hears everything the engine reports while it is on.
class Ear extends Logger:
	var heard: Array[String] = []
	func _log_error(fn: String, file: String, line: int, code: String, why: String, _n: bool, type: int, _b: Array[ScriptBacktrace]) -> void:
		var s := "%s:%d %s: %s" % [file.get_file(), line, fn, why if why != "" else code]
		if not ("WARN " if type == ERROR_TYPE_WARNING else "") + s in heard: heard.append(("WARN " if type == ERROR_TYPE_WARNING else "") + s)
func quiet(what: String) -> void:
	T.check(ear.heard.is_empty(), "%s: no errors (%s)" % [what, " | ".join(ear.heard)]); ear.heard.clear()

func frames(n: int) -> void: for i in n: await get_tree().physics_frame
func play() -> Node: var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); return g
func leave(g: Node) -> void: Sim.running = false; Game.state = Game.State.MENU; g.queue_free(); await frames(2)
## What Game.start_load does, without changing the scene.
func load_up(slot: String) -> void:
	var d := Game.read_save(slot); Game.seed_ = d.seed; Game.difficulty = d.difficulty; Game.creative = d.creative; Game.flags = d.flags; Game.known = d.known; Game.pending_load = d; Game._ours = {}

func run() -> void:
	OS.add_logger(ear); var home: String = Game.save_dir; Game.save_dir = "user://saves_rough/"; DirAccess.make_dir_recursive_absolute(Game.save_dir)
	await files()
	if OS.get_environment("ROUGH") != "doors": await busy()
	for s: int in ([7, 90210] if OS.get_environment("ROUGH") != "doors" else []): await fresh(s)
	await doors()
	OS.remove_logger(ear); Game.save_dir = home
	Game.flags = {}; Game.known = {}; Game.pending_load = {}

# ------------------------------------------------------------------------------------------------- the files
func files() -> void:
	Game.delete_save(SLOT); Game.player = null; Game.creative = false; Game.flags = {}; Game.known = {}; Game.state = Game.State.PLAYING; Sim.reset()
	Game.seed_ = 11; T.check(Game.save_game(SLOT), "saves"); Game.seed_ = 12; T.check(Game.save_game(SLOT), "saves again")
	var path := Game.save_path(SLOT); var bak := path + Game.BACKUP
	T.check(Game.read_save(SLOT).seed == 12 and Game._read_file(bak).seed == 11 and not FileAccess.file_exists(path + ".tmp"), "the save before stays as a backup")
	var whole := FileAccess.get_file_as_bytes(path)
	for cut: int in [0, 3, 30, whole.size() / 2, whole.size() - 1]:                      # the power went while it was written
		var f := FileAccess.open(path, FileAccess.WRITE); f.store_buffer(whole.slice(0, cut)); f.close()
		T.check(Game.read_save(SLOT).get("seed", 0) == 11, "torn off after %d bytes: the backup is read" % cut)
	T.check(Game.list_saves().filter(func(s: Dictionary) -> bool: return s.slot == SLOT).size() == 1, "and listed once")
	Game.seed_ = 13; Game.save_game(SLOT); T.check(Game.read_save(SLOT).seed == 13 and Game._read_file(bak).seed == 11, "a damaged file does not push out the backup")
	DirAccess.remove_absolute(path); T.check(Game.read_save(SLOT).seed == 11 and Game.list_saves().any(func(s: Dictionary) -> bool: return s.slot == SLOT), "gone altogether: the backup is listed and read")
	Game.delete_save(SLOT); T.check(Game.read_save(SLOT).is_empty() and not FileAccess.file_exists(bak), "deleted is deleted")
	# the "Saved on leaving" of one game does not go under with the next
	Game.seed_ = 21; Game._ours = {}; Sim.time = 500.0; Game.save_game("exit"); Game.save_game("exit"); Game.save_game("exit")
	Game.seed_ = 22; Game._ours = {}; Sim.time = 5.0; Game.save_game("exit")
	var old := of(21)
	T.check(Game.read_save("exit").seed == 22 and old.size() == 1 and String(old[0]).begins_with("save_"), "the other game's last save moved to a slot of its own: %s" % [old])
	Sim.time = 900.0; Game.save_game("quick"); Game.seed_ = 23; Game._ours = {}; Game.save_game("exit")
	T.check(of(22) == ["quick"], "one that has a later save is not kept twice: %s" % [of(22)])
	for s: Dictionary in Game.list_saves(): Game.delete_save(s.slot)
	T.check(DirAccess.get_files_at(Game.save_dir).is_empty(), "nothing left behind: %s" % [DirAccess.get_files_at(Game.save_dir)])
	Game.state = Game.State.MENU; quiet("files")

func of(seed_: int) -> Array: return Game.list_saves().map(func(s: Dictionary) -> String: return s.slot).filter(func(k: String) -> bool: return Game.read_save(k).seed == seed_)

# ------------------------------------------------------------------------------------------------- in the middle of everything
func _find(s: Structure, id: String) -> Device:
	for d: Device in s.devices.values(): if d.def_id == id: return d
	return null
func busy() -> void:
	Game.seed_ = 1337; Game.difficulty = "standard"; Game.pending_load = {}
	var g := play(); await frames(40); var base := Sim.base; var p: Player = Game.player; var b: Node = Game.sys("builder"); var P: Node = Game.sys("pois")
	# a ready-made room, a third of the way up
	var door := Vector3i(8, 1, 6); var job: Dictionary = {}
	for x in range(8, 24, 2): if job.is_empty(): door.x = x; job = Sets.begin(base, "set_air", door, 0)
	T.check(not job.is_empty(), "room for a set"); Sets.step(job, 14); b.add_job(job)
	# a frame half welded, another with one part in
	var tb := base.add_device("turbine_small", Transform3D(Basis.IDENTITY, Vector3(-14, 0, 4))); Assembly.begin(tb); Assembly.fit(tb, "part_rotor_aircraft"); Assembly.fit(tb, "part_motor"); Assembly.weld(tb, 0.5)
	var th := base.add_device("fabricator_mk2", Transform3D(Basis.IDENTITY, Vector3(-18, 0, 4))); Assembly.begin(th); Assembly.fit(th, "part_motor_winch")
	# keep in stock, with a job of its own and one ordered
	var fab := _find(base, "fabricator"); var from := Inventory.new(32); fab.call("set_keep", 0, "copper_wire", 5)
	var r: String = fab.call("recipes")[1]; var need: Dictionary = fab.call("missing", r, from, 2)
	for id: String in need: from.add(id, int(need[id]))
	fab.call("start", r, from, 2); fab.state.progress = 0.4
	# two boats: one in the middle of its first start, one on trial
	var o := Vector3(60, -8, 0); o.y = maxf(WorldGen.height(o.x, o.z), WorldGen.height(o.x + 14, o.z)) + 7.0; var boats: Array[SubBody] = []
	for i in 2:
		var s := Sim.add_structure("sub", "MINNOW", Transform3D(Basis.IDENTITY, o + Vector3(14.0 * i, 0, 0))); Plans.build(s, "MINNOW"); s.name = "BOAT %d" % i; s.rebuild_nets()
		var q := SubBody.of(s); q.survey(); q.launch(); boats.append(q)
	Start.put_to_sleep(boats[0]); await frames(10); T.check(boats[0].starter.begin() == "", "she starts"); boats[1].helm.set_control("trial", true)
	# a heavy part on the line
	var tid: String = P.salvage.part_propeller_brass; P.build_now(tid); await frames(2); var prop: Node3D = P._parts.part_propeller_brass
	p.suit.helmet = true; p.suit.gear.tank = Suit.filled("bottle_small", [0.21, 0.79, 0.0, 0.0, 0.0], 20000.0); p.suit.active_tank = "tank"
	p.teleport(prop.global_position + Vector3(-2, 1, 0)); await frames(3); prop.call("interact", p, "interact"); var cid := "salvage:part_propeller_brass:" + tid; var c := HeavyCrate.live(cid)
	p.inventory.add("lift_bag", 1); T.check(c != null and c.lift(p), "the part hangs from its bag"); c.tow(p); await frames(30)
	T.check(boats[0].starter.running(), "still starting"); T.check(not b.jobs.is_empty(), "still building (%d)" % b.jobs.size())
	var at := c.global_position; var parts := base.panels.size(); T.check(Game.save_game(SLOT), "saves in the middle of it"); quiet("busy")
	var left: Array = [Sim.structures.size(), base.devices.size()]
	await leave(g); load_up(SLOT); g = play()
	base = Sim.base; b = Game.sys("builder"); T.check([Sim.structures.size(), base.devices.size()] == left and base.panels.size() == parts, "all there: %s" % [left])
	tb = base.devices[tb.uid]; th = base.devices[th.uid]; T.near(tb.weld, 0.5, 0.001, "half a weld"); T.check(not tb.finished() and tb.fit[0] == "part_rotor_aircraft" and th.fit[0] == "part_motor_winch" and Assembly.missing(th).size() == 3, "frames keep their parts")
	Assembly.weld(tb, 0.5); T.check(tb.finished() and tb.mod("output") > 1.2, "the rest of the weld finishes it")
	fab = base.devices[fab.uid]; T.check(fab.settings.keep.size() == 1 and fab.state.queue.size() >= 1 and fab.state.progress >= 0.4, "the fabricator keeps its orders")
	var one: Structure = null; var two: Structure = null
	for s: Structure in Sim.structures.values(): if s.name == "BOAT 0": one = s
	for s: Structure in Sim.structures.values(): if s.name == "BOAT 1": two = s
	var b0 := SubBody.of(one); var b1 := SubBody.of(two); await frames(20)
	T.check(not b0.starter.running() and not bool(b0.helm.state.started), "the boat that was starting waits for another go"); T.check(b1.trial().running, "the trial goes on")
	var why := b0.starter.begin(); T.check(why == "", "and can be started again: %s" % why)
	await frames(330); T.check(bool(b0.helm.state.started), "she runs"); T.check(b.jobs.is_empty(), "the room is finished after loading (%d of a job left)" % b.jobs.size())
	T.check(one.devices.values().all(func(d: Device) -> bool: return d.def_id != "light_ceiling" or d.on), "with her lights on")
	Game.sys("pois").build_now(tid); await frames(3); c = HeavyCrate.live(cid); T.check(c != null and c.global_position.distance_to(at) < 25.0 and not c.hanging, "the part floats where it was left")
	T.check((Game.sys("pois")._parts.part_propeller_brass as Node).get("gone") == true, "and is not on the wreck as well"); quiet("loaded")
	# out and in again, ten times, each time saving what it finds
	var uids := base.devices.keys(); var objects := 0.0; var ms: Array[int] = []
	for i in 10:
		T.check(Game.save_game(SLOT), "save %d" % i); await leave(g); Sim.reset(); await frames(3)
		if i == 2: objects = Performance.get_monitor(Performance.OBJECT_COUNT)
		if i == 9: var more: float = Performance.get_monitor(Performance.OBJECT_COUNT) - objects; print("  objects after 3 games %d, after 10: %+d" % [objects, more]); T.check(more < 2500, "seven more games leave little behind (%d objects)" % more)
		load_up(SLOT); var t := Time.get_ticks_msec(); g = play(); ms.append(Time.get_ticks_msec() - t); await frames(8)
	print("  loads took ms ", ms); T.check(Sim.base.devices.keys() == uids and Sim.structures.size() == left[0], "ten times out and in: the same base"); quiet("ten times")
	await leave(g); Game.delete_save(SLOT)

func fresh(seed_: int) -> void:
	Game.seed_ = seed_; Game.flags = {}; Game.known = {}; Game.pending_load = {}; var g := play(); await frames(90)
	T.check(Game.state == Game.State.PLAYING and Game.player.dead == false and Sim.base.devices.size() > 8 and Game.sys("ui") != null, "seed %d: a new game" % seed_)
	Game.player.teleport(Vector3(40, WorldGen.height(40, 60) + 4.0, 60)); await frames(60); quiet("seed %d" % seed_); await leave(g)

## The way a player goes: main menu, new game, save and quit, continue, out of the middle of a sleep, continue.
func doors() -> void:
	var tree := get_tree(); var us := tree.current_scene; tree.current_scene = null
	Game.to_menu(); await frames(20); Game.start_new(5); await frames(60); T.check(tree.current_scene != null and Game.state == Game.State.PLAYING, "a new game from the menu"); var id: String = Game.flags.get("game", "")
	Game.player.inventory.add("copper_wire", 7); var had: int = Game.player.inventory.count("copper_wire")
	for i in 3:
		T.check(Autosave.it.save("exit"), "save and quit %d" % i)
		if i == 1: Game.skip_time(600.0)
		Game.to_menu(); await frames(30)
		T.check(not Sim.running and Game.state == Game.State.MENU and tree.current_scene.scene_file_path.ends_with("main.tscn"), "back in the menu %d" % i)
		T.check(Game.start_load("exit"), "continue %d" % i); await frames(60)
		T.check(Game.state == Game.State.PLAYING and Sim.running and Game.player.inventory.count("copper_wire") == had and Game.flags.get("game", "") == id and id != "", "the same game %d" % i)
	T.check(Game.list_saves().size() == 1, "one save, not three: %d" % Game.list_saves().size())
	Game.player.set("dead", true); Autosave.it.notification(NOTIFICATION_WM_CLOSE_REQUEST); Game.player.set("dead", false)
	Game.player.inventory.remove("copper_wire", 1); Autosave.it.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	Game.to_menu(); await frames(5); Game.start_load("exit"); await frames(20); T.check(Game.player.inventory.count("copper_wire") == had - 1, "closing the window saves")
	Game.to_menu(); await frames(5); var menu := tree.current_scene; tree.current_scene = null; menu.queue_free(); await frames(2); tree.current_scene = us
	Game.delete_save("exit"); quiet("through the doors")
