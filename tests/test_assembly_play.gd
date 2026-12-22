extends Node3D
## Building machines by hand as it is played: a real diver with real buttons, the real build tool, on the seabed, in a room and on a boat.
var T
var sys := {}
var s: Structure
var p: Player
var b: Node
var man: Node
const V := preload("res://build/structure_view.gd")
const NodeS := preload("res://build/device_node.gd")
const FRAME_AT := Vector3(3.75, 0.07, 1.25)
var said: Array[String] = []
var dropped := 0

func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func ticks(n := 2) -> void: for i in n: await get_tree().physics_frame
func hold(a: String, on := true) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)
func tap(a: String) -> void: hold(a); await ticks(2); hold(a, false); await ticks(2)
func shell(st: Structure, size: Vector3i) -> void:
	for x in size.x: for y in size.y: for z in size.z:
		for d in Structure.DIRS:
			var q := Vector3i(x, y, z) + d
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z: st.set_panel(face(Vector3i(x, y, z), d), "hull")
	st.rebuild_compartments()
	for c in st.compartments: c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(st.xform.origin.y), c.volume); c.temp = 293.0
## Stands the diver at a point of a structure, looking at another.
func stand(at: Vector3, to: Vector3, st: Structure = null) -> void:
	var q := st if st else s
	p.teleport(q.to_world(at)); await ticks(3); look(to, q)
func look(to: Vector3, st: Structure = null) -> void:
	var q := st if st else s; var d := (q.to_world(to) - p.eye_pos()).normalized()
	if p.aboard: d = p._frame().inverse() * d; p.rotation.y = 0.0
	p.rotation.y = atan2(-d.x, -d.z); p._pitch = asin(clampf(d.y, -1.0, 1.0))
func pockets(d: Dictionary) -> void:
	for i in p.inventory.slots.size(): p.inventory.slots[i] = {}
	for i: String in d: p.inventory.add(i, d[i])
	p.inventory.changed.emit(); p.select_slot(0); await ticks(30)
func frame(id: String, at := FRAME_AT, st: Structure = null) -> Device:
	var d := (st if st else s).add_device(id, Transform3D(Basis.IDENTITY, at)); Assembly.begin(d); return d
func has(text: String) -> bool: return str(p.focus.get("lines", [])).contains(text) or str(p.focus.get("actions", [])).contains(text)
func all_items() -> Dictionary:
	var out := {}
	for e: Dictionary in p.inventory.slots: if not e.is_empty(): out[e.id] = int(out.get(e.id, 0)) + int(e.count)
	return out
func fresh() -> void:
	for a: String in InputActions.LIST: Input.action_release(a)
	b.cancel(); b._last = []; said.clear(); Game.creative = false; Game.flags = {}
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; s.xform.origin.y += 1.4; man.start(true); shell(s, Vector3i(3, 1, 2)); await get_tree().process_frame; s.body.flush(); await ticks(2)

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Game.world = self; Sim.running = false; Game.creative = false; Game.flags = {}; Sim.reset(Vector3(0, -30, 0))
	Engine.physics_ticks_per_second = 240; Engine.time_scale = 4.0; Engine.max_physics_steps_per_frame = 32
	man = load("res://build/structure_manager.gd").new(); sys["structures"] = man; add_child(man)
	p = Player.new(); add_child(p); Game.player = p; sys["player"] = p
	b = load("res://build/builder.gd").new(); sys["builder"] = b; add_child(b)
	Events.toast.connect(_heard)
	p.start(true)
	for part: Callable in [_by_hand, _one_long_press, _near_enough, _words, _out_again, _full_pockets, _stacks, _swapping, _broken_off, _tool_click, _tool_hold, _from_lockers, _quick, _apart, _on_a_boat, _in_the_sea, _save, _creative]:
		print("  -- ", part.get_method()); await fresh(); await part.call()
	for a: String in InputActions.LIST: Input.action_release(a)
	Events.toast.disconnect(_heard); b.cancel(); Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0; Engine.max_physics_steps_per_frame = 8
	# waking up after a death puts the game into play; left like that, the next test's diver breathes the room instead of his chamber
	Game.state = Game.State.MENU; Game.player = null; Game.world = null; Game.flags = {}; Sim.reset(Vector3.ZERO)
func _heard(t: String, _k: String) -> void: said.append(t)

const EYE := Vector3(3.75, 0.1, 3.6)
const MID := Vector3(3.75, 0.9, 1.25)
## The whole thing, one step at a time.
func _by_hand() -> void:
	var d := frame("fabricator"); await pockets({"cutter": 1, "part_board": 1, "part_motor": 1, "part_gearbox": 1, "welder": 1}); await stand(EYE, MID); await ticks(20)
	T.check(has("Needs motor, gearbox, switchboard") and has("Take the motor in hand"), "a frame says what it wants and offers the next part: %s" % [p.focus])
	await tap("interact"); await ticks(30); T.check(p.held().get("id", "") == "part_motor" and p.hands.tool is PartHand, "the motor comes to hand: %s" % [p.held()])
	T.check(has("Fit motor"), "and can be fitted: %s" % [p.focus.get("actions")]); var n := NodeS.of(d); T.check(int(n.frame._lit.get(0, -1)) == 0, "its socket is green")
	p.select_slot(1); await ticks(30); await tap("primary"); T.check(d.fit[2] == "part_board" and p.inventory.count("part_board") == 0, "any order: the switchboard first"); await ticks(40)
	T.check(p.held().get("id", "") == "part_motor", "the next part comes by itself: %s" % [p.held()]); await tap("primary"); await ticks(40); await tap("primary")
	T.check(Assembly.missing(d).is_empty() and not d.finished(), "all three are in: %s" % [d.fit]); await ticks(40); T.check(p.held().get("id", "") == "welder" and has("Weld the casing shut"), "then the welder: %s" % [p.focus])
	hold("primary"); await ticks(60); T.check(d.weld > 0.2 and d.weld < 0.7 and float(p.tool_info.get("progress", 0.0)) > 0.1, "one second in: %.2f" % d.weld); hold("primary", false); var w := d.weld; await ticks(30)
	T.check(d.weld == w, "letting go loses nothing"); hold("primary"); await ticks(130); hold("primary", false); T.check(d.finished() and n.visual != null and n.frame == null, "the casing is shut, the machine stands there")
	T.check(said.any(func(t: String) -> bool: return t.contains("is done. Run a cable")), "and the next step is said: %s" % [said]); T.check(Game.flags.get("hand_built") == 1, "counted as built by hand")
	await ticks(20); T.check(all_items() == {"cutter": 1, "welder": 1}, "nothing left, nothing lost: %s" % [all_items()])

func _one_long_press() -> void:
	var d := frame("fabricator"); await pockets({"part_motor": 1, "part_board": 1, "part_gearbox": 1, "welder": 1}); await stand(EYE, MID); await ticks(20)
	hold("primary"); var n := 0
	while not d.finished() and n < 600: await ticks(1); n += 1
	T.check(d.finished(), "keeping the button down does it all"); print("     whole fabricator by hand in %.1f s" % (n / 60.0)); T.check(n < 330, "in under five and a half seconds: %.1f" % (n / 60.0)); await ticks(20); hold("primary", false)

func _near_enough() -> void:
	var d := frame("fabricator"); await pockets({"part_motor": 1}); await stand(EYE, MID + Vector3(1.42, 0.3, 0)); await ticks(20)
	T.check(p.interactor.target == null and p.hands.bench == d and has("Fit motor"), "beside the frame is near enough: %s %s" % [p.interactor.target, p.focus]); await tap("primary"); T.check(d.fit[0] == "part_motor", "and it goes in")
	await ticks(20); look(Vector3(1.0, 1.2, 1.0)); await ticks(20); T.check(p.hands.bench == null and p.focus.is_empty(), "well away is away: %s" % [p.focus])

func _words() -> void:
	var d := frame("fabricator"); await pockets({"part_propeller": 1}); await stand(EYE, MID); await ticks(20)
	T.check(has("Not a part of this") and has("Make a motor at the fabricator"), "wrong part, and where to get the right one: %s" % [p.focus.get("lines")])
	await tap("primary"); T.check(p.inventory.count("part_propeller") == 1 and d.fit == ["", "", ""], "it stays in the hand")
	var l := s.add_device("locker", V.mount(face(Vector3i(0, 0, 1), Vector3i(-1, 0, 0)), 1)); l.label = "Locker 04"; l.inventory().add("part_motor", 1); await ticks(160)
	T.check(has("Motor: in Locker 04"), "a locker that has it is named: %s" % [p.focus.get("lines")])
	for i in ["part_motor", "part_gearbox", "part_board"]: Assembly.fit(d, i)
	await pockets({"cutter": 1}); await ticks(40); T.check(has("Weld the casing shut") and has("Make a welder at the fabricator"), "no welder: %s" % [p.focus.get("lines")])
	await tap("primary"); T.check(not d.finished(), "a cutter closes nothing")

func _out_again() -> void:
	var d := frame("fabricator"); await pockets({"part_motor": 1, "part_board": 1}); await stand(EYE, MID); await ticks(20)
	await tap("primary"); await ticks(40); await tap("primary"); await ticks(40); T.check(d.fit == ["part_motor", "", "part_board"] and p.held().is_empty(), "two in, hands empty: %s" % [d.fit])
	T.check(has("Take the switchboard out"), "the last one can come out: %s" % [p.focus.get("actions")]); await tap("secondary"); T.check(d.fit[2] == "" and p.inventory.count("part_board") == 1, "and does")
	await ticks(30); await tap("secondary"); T.check(d.fit == ["", "", ""] and p.inventory.count("part_motor") == 1, "with a part in hand too, nothing dropped: %s" % [all_items()])
	await ticks(30); T.check(NodeS.of(d)._air == 0 and NodeS.of(d).get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D and not c.is_queued_for_deletion()).size() == 0, "no part left hanging in the air")

func _full_pockets() -> void:
	var d := frame("fabricator"); Assembly.fit(d, "part_motor"); await pockets({}); for i in range(1, 32): p.inventory.slots[i] = {"id": "ore_iron", "count": 50}
	p.inventory.slots[0] = {"id": "welder", "count": 1}; p.inventory.changed.emit(); await stand(EYE, MID); await ticks(30)
	var had := get_tree().get_nodes_in_group("drops").size(); await tap("secondary"); T.check(d.fit[0] == "" and p.inventory.count("part_motor") == 0 and said.any(func(t: String) -> bool: return t.contains("Dropped 1 motor")), "full pockets: it falls at the feet and says so %s %d" % [said, had])
	Assembly.fit(d, "part_board"); Assembly.fit(d, "part_gearbox"); Assembly.fit(d, "part_motor"); Assembly.finish(d); said.clear()
	p.inventory.slots[0] = {"id": "part_motor_winch", "count": 1}; p.inventory.changed.emit(); await ticks(40); hold("primary"); await ticks(100); hold("primary", false)
	T.check(d.fit[0] == "part_motor_winch" and p.inventory.slots[0].get("id", "") == "part_motor", "a swap with full pockets uses the free hand: %s" % [p.inventory.slots[0]])

func _stacks() -> void:
	var d := frame("reactor", Vector3(3.75, 0.07, 1.3)); await pockets({"part_pump": 4, "part_gauges": 1, "part_board": 1}); await stand(Vector3(3.75, 0.1, 4.4), MID); await ticks(20)
	await tap("primary"); await ticks(30); T.check(p.held().get("id", "") == "part_pump" and has("Fit pump"), "one of a stack: the next pump is in hand"); await tap("primary"); await ticks(40)
	T.check(d.fit == ["part_pump", "part_pump", "", ""] and p.inventory.count("part_pump") == 2, "two pumps in, two left: %s" % [d.fit]); T.check(p.held().get("id", "") == "part_board", "a full socket passes the hand on: %s" % [p.held()])

func _swapping() -> void:
	var d := frame("fabricator"); Assembly.finish(d); await pockets({"part_motor_winch": 1, "part_motor": 1, "part_propeller": 1}); await stand(EYE, MID); await ticks(30)
	T.check(has("Swap motor") and has("Winch motor: works faster, uses more power"), "the better motor says what it does: %s" % [p.focus]); await tap("primary"); T.check(d.fit[0] == "part_motor", "a tap changes nothing")
	hold("primary"); await ticks(40); T.check(d.fit[0] == "part_motor" and p.tool_info.progress > 0.3, "half way %.2f" % p.tool_info.progress); await ticks(50); T.check(d.fit[0] == "part_motor_winch" and p.inventory.count("part_motor") == 2 and p.inventory.count("part_motor_winch") == 0, "swapped, the old one is in the pockets")
	T.check(d.finished() and is_equal_approx(d.mod("speed"), 1.3), "the machine ran on"); await ticks(120); T.check(d.fit[0] == "part_motor_winch", "keeping the button down does not swap it back"); hold("primary", false)
	p.select_slot(1); await ticks(40); T.check(p.held().get("id", "") == "part_motor" and has("Motor: works slower"), "the old one says it is worse: %s" % [p.focus.get("lines")])
	p.select_slot(2); await ticks(40); T.check(not has("Swap"), "a propeller has no place in it")

## The machine goes away, the diver looks away, dies or opens a window in the middle of it.
func _broken_off() -> void:
	var d := frame("fabricator"); Assembly.finish(d); await pockets({"part_motor_winch": 1}); await stand(EYE, MID); await ticks(30)
	hold("primary"); await ticks(50); look(Vector3(0.6, 1.2, 1.0)); await ticks(5); look(MID); await ticks(30); T.check(d.fit[0] == "part_motor" and p.tool_info.get("progress", 1.0) < 0.7, "looking away starts the swap again: %s" % [p.tool_info]); hold("primary", false); await ticks(5)
	hold("primary"); await ticks(40); s.remove_device(d.uid); await ticks(40); hold("primary", false); T.check(p.inventory.count("part_motor_winch") == 1 and p.hands.bench == null, "a machine that goes away takes nothing with it")
	d = frame("fabricator"); for i in ["part_motor", "part_gearbox", "part_board"]: Assembly.fit(d, i)
	await pockets({"welder": 1}); hold("primary"); await ticks(50); var w := d.weld; T.check(w > 0.05, "welding %.2f" % w); p.die("test"); await ticks(60); T.check(d.weld <= w + 0.02 and not d.finished(), "a dead diver stops welding"); hold("primary", false)
	p.respawn(); await ticks(10); await stand(EYE, MID); await pockets({"part_motor": 1}); T.check(p.hands.tool is PartHand, "and works on after waking")

# ------------------------------------------------------------------------------------------------- the build tool
func pick(id: String) -> void: b.select("device", id); await ticks(40)
func _tool_click() -> void:
	await pockets({"builder": 1, "steel_plate": 2, "electronics": 3, "part_gearbox": 1, "welder": 1}); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3)); await pick("fabricator")
	T.check(b.hint.valid and b.hint.cost_items == {"steel_plate": 2, "electronics": 3}, "the frame alone is what a click costs: %s" % [b.hint]); T.check(str(b.hint.lines).contains("Parts: motor, gearbox, switchboard") and str(b.hint.lines).contains("Whole: need"), "the parts are named, and what whole would take: %s" % [b.hint.lines])
	hold("primary"); await ticks(5); T.check(s.devices.is_empty(), "nothing while the button is down"); hold("primary", false); await ticks(3)
	T.check(s.devices.size() == 1 and not s.devices.values()[0].finished() and p.inventory.count("steel_plate") == 0, "a frame, paid"); await ticks(40)
	T.check(p.held().get("id", "") == "part_gearbox" and not b.active, "the part in the pockets comes to hand: %s" % [p.held()]); look(MID); await ticks(20); await tap("primary"); await ticks(20)
	T.check(s.devices.values()[0].fit[1] == "part_gearbox", "and goes in"); p.select_slot(0); await ticks(40); T.check(b.active and not b.hint.reason.contains("way") and not b._tool._model.visible, "no ghost over a frame: %s" % [b.hint])
	hold("primary"); await ticks(5); b._physics_process(0.01); hold("primary", false); await ticks(5); T.check(s.devices.size() == 1, "and no second one")

func _tool_hold() -> void:
	var cost := Assembly.full_cost("fabricator"); var all := cost.duplicate(); all["builder"] = 1; await pockets(all); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3)); await pick("fabricator")
	T.check(str(b.hint.lines).contains("Hold: build it whole"), "whole can be paid: %s" % [b.hint.lines]); hold("primary"); await ticks(30); T.check(b.hint.hold > 0.3 and s.devices.is_empty(), "the ring fills"); await ticks(30); hold("primary", false)
	T.check(s.devices.size() == 1 and all_items() == {"builder": 1}, "paid with exactly the full cost: %s" % [all_items()]); var d: Device = s.devices.values()[0]; T.check(not d.finished() and Assembly.missing(d).is_empty() and NodeS.of(d).rising, "it goes together"); T.check(not has("Weld"), "by itself: %s" % [p.focus])
	await ticks(100); T.check(d.finished() and Game.flags.get("hand_built", 0) == 0, "and is a machine a moment later, not counted as handwork")
	b.cancel(); await pockets(all); var dead: int = s.devices.size(); await stand(Vector3(6.2, 0.1, 3.9), Vector3(6.2, 0.07, 2.2)); await pick("fabricator"); hold("primary"); await ticks(20); p.die("test"); await ticks(60); hold("primary", false); await ticks(5)
	T.check(s.devices.size() == dead, "dying in the middle of a press builds nothing"); p.respawn(); await ticks(10)

func _from_lockers() -> void:
	var l := s.add_device("locker", V.mount(face(Vector3i(0, 0, 1), Vector3i(-1, 0, 0)), 1)); var inv := l.inventory(); inv.add("steel_plate", 6); inv.add("electronics", 3); inv.add("mechanical_parts", 2); inv.add("part_motor_winch", 1); inv.add("part_motor", 1); inv.add("part_board", 1)
	await pockets({"builder": 1}); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3)); await pick("fabricator"); T.check(b.hint.valid and str(b.hint.lines).contains("Your winch motor stays out of it"), "lockers count, and the good motor is spared and mentioned: %s" % [b.hint])
	T.check(b.have("steel_plate") == 6, "have() counts them"); hold("primary"); await ticks(60); hold("primary", false); await ticks(100); var d: Device = s.devices.values().back()
	T.check(d.def_id == "fabricator" and d.finished() and d.fit == ["part_motor", "part_gearbox", "part_board"], "the plain motor, the gearbox made of its inputs: %s" % [d.fit]); T.check(inv.count("steel_plate") == 3 and inv.count("mechanical_parts") == 0 and inv.count("electronics") == 0 and inv.count("part_board") == 0 and inv.count("part_motor") == 0 and inv.count("part_motor_winch") == 1, "paid from the locker: %s" % [inv.slots.slice(0, 6)])

func _quick() -> void:
	Settings.put("game/quick_build", true); var all := Assembly.full_cost("fabricator"); all["builder"] = 1; all["steel_plate"] += 2; all["electronics"] += 3; await pockets(all); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3)); await pick("fabricator")
	T.check(b.hint.cost_items == Assembly.full_cost("fabricator"), "quick building shows the whole price: %s" % [b.hint.cost_items]); await tap("primary"); await ticks(100); T.check(s.devices.size() == 1 and s.devices.values()[0].finished(), "a click builds it whole")
	await stand(Vector3(6.2, 0.1, 3.9), Vector3(6.2, 0.07, 2.0)); await pick("fabricator"); T.check(b.hint.state == 1 and b.hint.reason.contains("whole"), "only enough for a frame: amber %s" % [b.hint]); await tap("primary"); T.check(s.devices.size() == 1, "a click that cannot be paid builds nothing")
	hold("primary"); await ticks(60); hold("primary", false); await ticks(5); T.check(s.devices.size() == 2 and not s.devices.values()[1].finished(), "a hold stands up the frame"); Settings.put("game/quick_build", false)
	Game.flags = {"hand_built": 2}; Assembly.fit(s.devices.values()[1], "part_motor"); Assembly.finish(s.devices.values()[1]); T.check(said.has("Too fiddly? Hold the button to build it whole."), "after three by hand it is mentioned"); said.clear(); Assembly.finish(frame("smelter", Vector3(1.2, 0.07, 1.2))); T.check(said.is_empty(), "once")

func _apart() -> void:
	var d := frame("fabricator"); Assembly.fit(d, "part_motor_winch"); await pockets({"builder": 1}); await stand(EYE, MID); b.select("remove", ""); await ticks(40)
	T.check(str(b.hint.lines).contains("Hold: take apart"), "parts inside ask for a hold: %s" % [b.hint]); await tap("primary"); T.check(s.devices.size() == 1, "a tap is not enough"); hold("primary"); await ticks(60); hold("primary", false)
	T.check(s.devices.is_empty() and all_items() == {"builder": 1, "steel_plate": 2, "electronics": 3, "part_motor_winch": 1}, "frame and part come back: %s" % [all_items()])
	frame("fabricator"); await ticks(5); await tap("primary"); T.check(s.devices.is_empty(), "an empty frame goes with a click"); var had := all_items(); d = frame("fabricator"); Assembly.finish(d); await ticks(5); hold("primary"); await ticks(60); hold("primary", false)
	var now := all_items(); T.check(s.devices.is_empty() and now.get("part_motor", 0) == 1 and now.get("part_board", 0) == 1 and now.get("part_gearbox", 0) == 1 and now.steel_plate == had.steel_plate + 2, "a finished one gives its parts: %s" % [now])

func _on_a_boat() -> void:
	var sub := Sim.add_structure("sub", "Test boat", Transform3D(Basis(Vector3.UP, 0.7), s.to_world(Vector3(-14, 6, -14)))); shell(sub, Vector3i(3, 1, 2)); await get_tree().process_frame; sub.body.flush(); await ticks(3)
	var all := Assembly.frame_cost("helm"); all["builder"] = 1; all["part_board"] = 1; all["part_gauges"] = 1; all["welder"] = 1; await pockets(all); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3), sub); await ticks(20); T.check(p.aboard == sub, "aboard"); look(FRAME_AT + Vector3(0, 0, 0.3), sub); await pick("helm")
	await tap("primary"); await ticks(40); T.check(sub.devices.size() == 1 and not sub.devices.values()[0].finished(), "a frame on a boat: %s" % [b.hint]); if sub.devices.is_empty(): return
	var d: Device = sub.devices.values()[0]; look(d.xform.origin + Vector3(0, 0.6, 0), sub); hold("primary"); await ticks(40); sub.xform = Transform3D(Basis.from_euler(Vector3(0.05, 0.9, 0.03)), sub.xform.origin + Vector3(0.4, 0.2, 0.3)); await ticks(4); look(d.xform.origin + Vector3(0, 0.6, 0), sub)
	for i in 300: if not d.finished(): await ticks(1)
	T.check(d.finished(), "goes together while the boat moves: %s %.2f %s" % [d.fit, d.weld, p.focus]); hold("primary", false); p.teleport(s.to_world(EYE)); await ticks(5); Sim.remove_structure(sub); await ticks(3)

func _in_the_sea() -> void:
	var g := s.to_local(Vector3(12, WorldGen.height(12, 9), 9)); var d := frame("turbine_small", g); await pockets({"part_rotor": 1, "part_motor": 1, "welder": 1}); await stand(g + Vector3(0, 0.8, 3.0), g + Vector3(0, 1.5, 0)); await ticks(30)
	T.check(p.swimming, "in the water"); hold("primary"); var n := 0
	while not d.finished() and n < 600: await ticks(1); n += 1            # nobody corrects the aim: the tide carries the diver
	hold("primary", false); T.check(d.finished(), "a turbine under water, %.1f s: %s %s" % [n / 60.0, d.fit, p.focus])

func _save() -> void:
	var sub := Sim.add_structure("sub", "Test boat", Transform3D(Basis.IDENTITY, s.to_world(Vector3(-14, 6, -14)))); shell(sub, Vector3i(2, 1, 1))
	var a := frame("fabricator"); Assembly.fit(a, "part_motor"); var c := frame("battery_bank", Vector3(1.2, 0.07, 1.2)); for i in ["part_cells_lander", "part_cells", "part_board"]: Assembly.fit(c, i)
	Assembly.weld(c, 0.4); var h := frame("helm", Vector3(1.2, 0.07, 1.2), sub); var w: Device = b.stand(s, "smelter", Transform3D(Basis.IDENTITY, Vector3(6.2, 0.07, 1.2)), Assembly.standard_fit("smelter")); var d := {}; await ticks(5)
	Events.game_saving.emit(d); var data: Dictionary = bytes_to_var(var_to_bytes({"sim": Sim.to_data(), "b": d.builder})); await ticks(100); Sim.from_data(data.sim); s = Sim.base; Events.game_loading.emit({"builder": data.b}); man.start(false); await ticks(3)
	var a2: Device = s.devices[a.uid]; var c2: Device = s.devices[c.uid]; var h2: Device = Sim.structures[sub.uid].devices[h.uid]
	T.check(a2.fit == ["part_motor", "", ""] and c2.weld > 0.39 and not h2.finished(), "three frames in three states, on the base and on a boat, come back"); await ticks(100); T.check((s.devices[w.uid] as Device).finished(), "one that was going together does so after loading")
	await pockets({"part_gearbox": 1, "part_board": 1, "welder": 1}); await stand(EYE, MID); await ticks(20); hold("primary"); await ticks(420); hold("primary", false); T.check(a2.finished(), "and the work goes on: %s" % [a2.fit])

func _creative() -> void:
	Game.creative = true; await pockets({"builder": 1, "part_motor_winch": 1}); await stand(EYE, FRAME_AT + Vector3(0, 0, 0.3)); await pick("fabricator"); await tap("primary"); await ticks(100)
	T.check(s.devices.size() == 1 and s.devices.values()[0].finished() and p.inventory.count("part_motor_winch") == 1, "creative builds whole with a click and takes nothing"); s.remove_device(s.devices.keys()[0]); await ticks(10)
	hold("primary"); await ticks(56); hold("primary", false); await ticks(30); look(MID); T.check(s.devices.size() == 1 and not s.devices.values()[0].finished(), "a hold stands up a frame"); await ticks(20); hold("primary"); await ticks(260); hold("primary", false)
	T.check(s.devices.values()[0].finished(), "whose parts come out of nowhere: %s" % [s.devices.values()[0].fit]); Game.creative = false
