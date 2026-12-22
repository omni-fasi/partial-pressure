extends Node
## Pictures of the main menu and of every window it owns, over a small working base. PPSHOT=name,name renders only those.
const OUT := "user://shots/menus/"
const Kit := preload("res://main/menu_kit.gd")
const Recorder := preload("res://main/recorder.gd")
const Autosave := preload("res://main/autosave.gd")
var T
var host: Kit.Host
var only: PackedStringArray

static func wire(s: Structure, type: String, a: Device, ap: String, b: Device, bp: String) -> void:
	var i := -1; var j := -1
	for k in a.ports().size(): if a.ports()[k].name == ap: i = k
	for k in b.ports().size(): if b.ports()[k].name == bp: j = k
	s.add_line(type, 0, {"dev": a.uid, "port": i}, {"dev": b.uid, "port": j}, PackedVector3Array([s.port_local(a, i), s.port_local(b, j)]))

## A lived-in base: two rooms and an airlock, power, gas, a controller. Returns the machines by name.
static func stage() -> Dictionary:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Sim.time = 4.4 * Defs.DAY_LENGTH
	var s := Sim.base; var rooms := [[], [], []]
	for x in 3: for z in 2: rooms[0].append(Vector3i(x, 0, z))
	for x in 2: for z in 2: rooms[1].append(Vector3i(x + 3, 0, z))
	rooms[2].append(Vector3i(-1, 0, 0))
	for r: Array in rooms:
		for c: Vector3i in r:
			for d in Structure.DIRS:
				if not r.has(c + d) and not s.panels.has(Structure.face_key(c, d)): s.set_panel(Structure.face_key(c, d), "window" if d.z == 1 and c.x % 2 == 0 else "hull")
	for k: Vector4i in [Structure.face_key(Vector3i(2, 0, 0), Vector3i.RIGHT), Structure.face_key(Vector3i(-1, 0, 0), Vector3i.RIGHT), Structure.face_key(Vector3i(-1, 0, 0), Vector3i.LEFT)]: s.set_panel(k, "door")
	s.rebuild_compartments()
	for c in s.compartments: c.water = 0.0; c.temp = 293.0; c.mix = GasMix.air(Defs.ATM, c.volume, 293.0)
	var a := s.comp_at_local(Vector3(1, 1, 1)); a.name = "Main room"; a.mix.add(Defs.Gas.CO2, 28.0)
	var b := s.comp_at_local(Vector3(9, 1, 1)); b.name = "Workshop"; b.mix.add(Defs.Gas.CO2, 62.0); b.water = 1.2; b.temp = 299.0
	s.comp_at_local(Vector3(-1, 1, 1)).name = "Airlock"
	var o := {}
	var add := func(n: String, id: String, p: Vector3) -> void: o[n] = s.add_device(id, Transform3D(Basis.IDENTITY, p))
	add.call("bat", "battery_small", Vector3(1, 0, 0.5)); add.call("tur", "turbine_small", Vector3(20, 0, 8)); add.call("mon", "wall_monitor", Vector3(2, 1.5, 0.1)); add.call("mon2", "wall_monitor", Vector3(9, 1.5, 0.1))
	add.call("scr", "scrubber_lime", Vector3(3, 1.2, 0.1)); add.call("scr2", "scrubber_lime", Vector3(8, 1.2, 0.1)); add.call("ele", "electrolyzer", Vector3(5, 0, 1)); add.call("o2", "tank_gas", Vector3(4, 0, 4)); add.call("h2", "tank_gas", Vector3(5, 0, 4)); add.call("he", "tank_gas", Vector3(6, 0, 4))
	add.call("vent", "room_vent", Vector3(1, 1.5, 0.1)); add.call("chip", "logic_chip", Vector3(1.6, 1.4, 0.1)); add.call("con", "console", Vector3(2, 0, 4)); add.call("bed", "bed", Vector3(1, 0, 3)); add.call("lock", "airlock_panel", Vector3(-1.2, 1.4, 0.1))
	add.call("lamp", "light_wall", Vector3(2, 2.1, 0.1)); add.call("lamp2", "light_wall", Vector3(4, 2.1, 0.1)); add.call("pump", "bilge_pump", Vector3(9, 0, 3)); add.call("alarm", "alarm", Vector3(3, 2.0, 0.1)); add.call("wt", "tank_water", Vector3(6.6, 0, 1)); add.call("heat", "heater", Vector3(5, 0.8, 0.1))
	for n: String in ["tur", "mon", "mon2", "scr", "scr2", "ele", "vent", "chip", "con", "lock", "lamp", "lamp2", "pump", "alarm", "heat"]: wire(s, "power", o.bat, "power", o[n], "power")
	wire(s, "gas", o.ele, "O2", o.o2, "gas"); wire(s, "gas", o.ele, "H2", o.h2, "gas"); wire(s, "gas", o.o2, "gas", o.vent, "gas")
	for n: String in ["mon", "alarm", "con"]: wire(s, "data", o.chip, "data", o[n], "data")
	s.rebuild_nets()
	o.bat.state.charge = 2.6e6; o.o2.net(0).mix.add(Defs.Gas.O2, 640.0); o.h2.net(0).mix.add(Defs.Gas.H2, 1180.0); o.he.net(0).mix.add(Defs.Gas.HE, 210.0); o.wt.net(0).water = 0.8
	o.vent.on = false
	for i in 30: Sim.step()
	return o

static func fake_history(uid: int) -> PackedFloat32Array:
	var h := PackedFloat32Array(); var q := 0.8
	for i in 330:
		var made := maxf(0.0, 1500.0 * absf(sin(i * 0.0125 + 0.6)) - 160.0) * (0.92 + 0.08 * sin(i * 0.7)); var want := 620.0 + (900.0 if i % 90 > 52 else 0.0) + 25.0 * sin(i * 1.3)
		q = clampf(q + (made - want) * 3.0 / 3.6e6 * 1.0, 0.05, 1.0); h.append(made); h.append(want); h.append(q)
	Recorder.it.power[uid] = h
	return h

static func diver(parent: Node, at: Vector3) -> Player:
	var p := Player.new(); parent.add_child(p); Game.player = p; p.global_position = at; p.medium = Sim.sample(at + Vector3.UP); p.inventory.add("cutter"); p.inventory.add("ration", 3)
	return p

func want(id: String) -> bool: return only.is_empty() or id in only
func pic(id: String, w: String, args := {}, frames := 14) -> UIWindow:
	host.close_all(); await get_tree().process_frame
	var win := host.open(w, args); await T.shot(OUT + id + ".png", frames)
	return win

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT); only = OS.get_environment("PPSHOT").split(",", false)
	Settings.path = "user://test_settings.cfg"; Settings.put("video/mode", "windowed")
	if want("menu"): await _menu()
	Settings.apply()
	var bg := ColorRect.new(); bg.color = Color("0b1f26"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var under := CanvasLayer.new(); under.layer = -5; under.add_child(bg); add_child(under)
	host = Kit.Host.new(); add_child(host)
	var o := stage(); Game.state = Game.State.PLAYING; Game.difficulty = "standard"
	var p := diver(self, Sim.base.to_world(Vector3(2.0, 0.1, 2.0))); Game.ui = host; p.set_process(false)
	fake_history(Sim.base.uid); Recorder.it.deepest = 62; Recorder.it.reveal(p.global_position, 120)
	await _windows(o, p)
	Game.ui = null; Game.player = null; Game.state = Game.State.MENU
	DirAccess.remove_absolute("user://test_settings.cfg")

func _menu() -> void:
	var m: Node = load("res://main/main.tscn").instantiate(); add_child(m)
	for i in 150: await get_tree().process_frame
	await T.shot(OUT + "menu.png", 4)
	m.queue_free(); await get_tree().process_frame

func _windows(o: Dictionary, p: Player) -> void:
	if want("pause"): await pic("pause", "pause")
	if want("new_game"): await pic("new_game", "new_game")
	if want("settings"):
		var s: UIWindow = await pic("settings", "settings"); s.show_page("keys"); await T.shot(OUT + "settings_keys.png", 6); s.show_page("sound"); await T.shot(OUT + "settings_sound.png", 6); s.show_page("game"); await T.shot(OUT + "settings_game.png", 6); s._defaults(); await T.shot(OUT + "ask.png", 6); get_tree().root.get_node("Ask").queue_free()
	if want("credits"): host.close_all(); host.open_window(load("res://main/main_menu.gd").Credits.new(), "credits"); await T.shot(OUT + "credits.png", 6)
	if want("saves"):
		Autosave.it.save("test_one", "Before the big weld"); Autosave.it.save("auto_2_test"); await pic("saves", "saves", {"mode": "load"}); await pic("saves_save", "saves", {"mode": "save"})
		for s in ["test_one", "auto_2_test"]: DirAccess.remove_absolute(Game.save_path(s))
	if want("death"):
		Recorder.it.log = [[Sim.time - 412.0, "Air is stale. CO2 rising", 1], [Sim.time - 230.0, "CO2 high. Dangerous in 2:40", 1], [Sim.time - 95.0, "CO2 critical. Unconscious in 1:20", 2], [Sim.time - 12.0, "CO2 deadly. Get to clean air", 2]]
		p.dead = true; p.physio.cause_id = "co2"; p.death_cause = "carbon dioxide"; Recorder.it.deaths = 2; await pic("death", "death", {"cause": "carbon dioxide"}); p.dead = false; p.physio.cause_id = ""
	if want("sleep"):
		var w := await pic("sleep", "sleep", {"device": o.bed})
		for i in 80: Sim.step()
		w._refresh(); await T.shot(OUT + "sleep.png", 4)
	if want("airlock"):
		for i in 40: Sim.step()
		await pic("airlock", "airlock", {"device": o.lock}); o.lock.start("out")
		for i in 45: Sim.step()
		await T.shot(OUT + "airlock_run.png", 30)
	if want("console"):
		for pg: String in ["first", "power", "rooms", "tanks"]: await pic("console_" + pg, "console", {"device": o.con, "page": pg}, 40)
	if want("logic"):
		o.chip.state.rules = []; var w := await pic("logic_empty", "logic", {"device": o.chip, "tab": "rules"}); w._add_quick(w.QUICK[0]); w._add_quick(w.QUICK[7]); w._add_rule()
		for i in 12: Sim.step()
		await T.shot(OUT + "logic.png", 20)
		o.chip.state.source = LogicVM.EXAMPLES[0].source; o.chip.compile(); w._choice.get_child(1).button_pressed = true
		for i in 12: Sim.step()
		await T.shot(OUT + "logic_code.png", 20); w._code.text = w._code.text.replace("jgt r0 HIGH shut", "jgt r0 HIGH shoot"); w._check(); w._fill_side("words"); await T.shot(OUT + "logic_error.png", 6); w._code.text = o.chip.state.source
	if want("map"):
		var at := p.global_position
		for i in 36: Recorder.it.reveal(at + Vector3(i * 11.0, 0, -i * 7.0 + sin(i * 0.3) * 40.0), 70)
		for i in 20: Recorder.it.reveal(at + Vector3(-i * 9.0, 0, i * 12.0), 55)
		Recorder.it.markers.clear(); Recorder.it.markers.append_array([{"name": "Copper ridge", "x": at.x + 260.0, "z": at.z - 190.0, "kind": 1}, {"name": "Strong current", "x": at.x - 120.0, "z": at.z + 170.0, "kind": 2}])
		var w := await pic("map", "map", {}, 60)
		w._chart.show_all(); await T.shot(OUT + "map_all.png", 40)
	if want("handbook"): await pic("handbook", "handbook"); await pic("handbook_dev", "handbook", {"device": o.scr}); await pic("handbook_words", "handbook", {"article": "program_words"})
	host.close_all()
