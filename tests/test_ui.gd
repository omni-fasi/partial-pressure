extends Node
## The interface without a screen: every window opens on real machines, clicks do what they say, keys and pause follow the stack.
var T
const Items := preload("res://ui/widgets/items.gd")
const Show := preload("res://ui/widgets/show.gd")
const Explain := preload("res://ui/widgets/explain.gd")

# ---- a small base at 34 m with a bit of everything, shared with shot_ui.gd --------------------------------------------------
static func box(s: Structure, a: Vector3i, size: Vector3i, type := "hull") -> void:
	for x in size.x:
		for y in size.y:
			for z in size.z:
				var c := a + Vector3i(x, y, z)
				for d in Structure.DIRS:
					var q := c + d - a
					if (q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z) and not s.panels.has(Structure.face_key(c, d)): s.set_panel(Structure.face_key(c, d), type)
static func fill(s: Structure, c: Vector3i, name_: String, kpa := Defs.ATM, mix := [0.21, 0.79], temp := 292.0) -> Compartment:
	var r: Compartment = s.cell_comp.get(c); r.water = 0.0; r.temp = temp; r.name = name_; r.mix = GasMix.at_pressure(mix, kpa, r.volume, temp)
	return r
static func put(s: Structure, id: String, at: Vector3, yaw := 0.0) -> Device: return s.add_device(id, Transform3D(Basis(Vector3.UP, yaw), at))
static func port_of(d: Device, name_: String) -> int:
	for i in d.ports().size():
		if d.ports()[i].name == name_: return i
	return 0
static func wire(s: Structure, a: Device, pa: String, b: Device, pb: String, tier := 0) -> Line:
	var i := port_of(a, pa); var k := port_of(b, pb); var u := s.port_local(a, i); var v := s.port_local(b, k); var up := Vector3(0, 0.4, 0)
	return s.add_line(a.port_type(i), tier, {"dev": a.uid, "port": i}, {"dev": b.uid, "port": k}, PackedVector3Array([u, u + up, Vector3(v.x, u.y + 0.4, u.z), Vector3(v.x, u.y + 0.4, v.z), v]))

## Returns {base, devices by name}.
static func make_world() -> Dictionary:
	Sim.reset(Vector3(-5, -36, -3)); Sim.running = false; Sim.time = 700.0 * 0.29
	return {"base": Sim.base, "o": furnish(Sim.base)}
## Two rooms, a lock and a working set of machines in an empty structure.
static func furnish(s: Structure) -> Dictionary:
	box(s, Vector3i(0, 0, 0), Vector3i(4, 1, 2)); box(s, Vector3i(4, 0, 0), Vector3i(1, 1, 2)); s.set_panel(Structure.face_key(Vector3i(3, 0, 0), Vector3i(1, 0, 0)), "door")
	s.set_panel(Structure.face_key(Vector3i(1, 0, 1), Vector3i(0, 0, 1)), "window"); s.rebuild_compartments()
	fill(s, Vector3i(0, 0, 0), "Workshop", 104.0, [0.205, 0.782, 0.008]); fill(s, Vector3i(4, 0, 0), "Wet lock", 442.0, [0.10, 0.90]); (s.cell_comp[Vector3i(4, 0, 0)] as Compartment).add_water(3.0, 285.0)
	var o := {}
	o.bat = put(s, "battery_small", Vector3(0.7, 0, 0.4)); o.turbine = put(s, "turbine_small", Vector3(-4, 0, 3)); o.turbine2 = put(s, "turbine_small", Vector3(-4, 0, 14)); o.ely = put(s, "electrolyzer", Vector3(2.2, 0, 0.6)); o.o2 = put(s, "tank_gas", Vector3(4.2, 0, 0.7)); o.h2 = put(s, "tank_gas", Vector3(1.2, 0, 3.4))
	o.fab = put(s, "fabricator", Vector3(6.2, 0, 0.7)); o.smelter = put(s, "smelter", Vector3(8.4, 0, 0.8)); o.locker = put(s, "locker", Vector3(9.3, 0, 4.4), PI); o.scrub = put(s, "scrubber_lime", Vector3(5.0, 1.5, 4.9), PI)
	o.filler = put(s, "bottle_filler", Vector3(7.2, 0, 4.4), PI); o.mixtank = put(s, "tank_gas", Vector3(3.0, 0, 4.2)); o.mixer = put(s, "gas_mixer", Vector3(1.6, 1.5, 4.9), PI); o.vent = put(s, "room_vent", Vector3(3.6, 1.6, 0.05)); o.monitor = put(s, "wall_monitor", Vector3(0.1, 1.5, 2.0), PI * 0.5); o.reactor = put(s, "reactor", Vector3(-6, 0, -4)); o.pump = put(s, "bilge_pump", Vector3(11.4, 0, 1.2))
	for e: Array in [["turbine", "bat"], ["turbine2", "bat"], ["ely", "bat"], ["fab", "bat"], ["smelter", "fab"], ["scrub", "fab"], ["filler", "fab"], ["mixer", "bat"], ["vent", "bat"]]: wire(s, o[e[0]], "power", o[e[1]], "power", 1)
	wire(s, o.ely, "O2", o.o2, "gas"); wire(s, o.ely, "H2", o.h2, "gas"); wire(s, o.mixtank, "gas", o.filler, "gas", 1); wire(s, o.vent, "gas", o.o2, "gas")
	s.step(0.1)
	o.bat.state.charge = 2.4e6; o.o2.net(0).mix = GasMix.at_pressure([1.0], 3150.0, o.o2.net(0).volume); o.h2.net(0).mix = GasMix.at_pressure([0, 0, 0, 0, 1.0], 2100.0, o.h2.net(0).volume)
	o.mixtank.net(0).mix = GasMix.at_pressure([0.21, 0.44, 0.0, 0.35], 18000.0, o.mixtank.net(0).volume); o.scrub.inventory().add("soda_lime", 2); o.fab.label = "Fabricator one"
	for e: Array in [["steel_plate", 84], ["copper_wire", 46], ["quartz_sand", 33], ["polymer", 12], ["ore_iron", 61], ["glass", 9], ["soda_lime", 3], ["electronics", 7], ["ration", 4], ["kelp_fiber", 22]]: o.locker.inventory().add(e[0], e[1])
	return o
static func make_player(at: Vector3) -> Player:
	var p := Player.new(); p.inventory.slots[0] = {"id": "builder", "count": 1}
	for e: Array in [["cutter", 1], ["welder", 1], ["scanner", 1], ["flare", 6], ["water_bottle", 3], ["o2_ampoule", 2], ["medkit", 1], ["steel_plate", 38], ["copper_wire", 51], ["mechanical_parts", 9], ["electronics", 5], ["ore_iron", 27], ["ore_copper", 14], ["quartz_sand", 40], ["glass", 6], ["soda_lime", 2], ["cooked_fish", 2], ["fins", 1], ["pipe", 32], ["polymer", 3]]: p.inventory.add(e[0], e[1])
	p.inventory.slots[25] = Suit.filled("bottle_small", [0.32, 0.68], 5200.0); p.suit.gear.tank2 = Suit.filled("bottle_small", [0.18, 0.37, 0.0, 0.45], 14000.0); p.suit.gear.breather = {"id": "rebreather", "count": 1, "meta": {"lime": 61.0}}; p.suit.gear.breather = {}
	p.position = at
	return p

# ---- tests -------------------------------------------------------------------------------------------------------------------
var ui: Node
var p: Player
var o: Dictionary
var base: Structure
func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame
func press(action: String) -> void:
	var e: InputEvent = InputActions.event_for(InputActions.LIST[action][1]); e.pressed = true; get_viewport().push_input(e); await frames()
	var u: InputEvent = e.duplicate(); u.pressed = false; get_viewport().push_input(u); await frames()
func key(code: Key) -> void: var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = true; get_viewport().push_input(e); await frames()

func run() -> void:
	Game.creative = false; Game.flags = {}
	var w := make_world(); base = w.base; o = w.o
	var world := Node3D.new(); world.set_script(FakeWorld); add_child(world); Game.world = world
	p = make_player(o.fab.world_pos() + Vector3(0, 0, 1.6)); world.add_child(p); Game.player = p
	ui = load("res://ui/ui_root.gd").new(); world.add_child(ui); Game.ui = ui; world.sys["ui"] = ui; world.sys["player"] = p; Game.state = Game.State.PLAYING; ui.start(true)
	for i in 300: Sim.step(0.1)
	p.medium = Sim.sample(p.eye_pos()); await frames(3)
	await _texts(); await _stack(); await _items(); await _device(); await _crafter(); await _container(); await _bottle(); await _inventory(); await _build(); await _hud()
	ui.close_all(); await frames(); T.check(not get_tree().paused, "tree runs at the end")
	Game.player = null; Game.ui = null; Game.world = null; Game.state = Game.State.MENU; world.queue_free(); await frames(3); Sim.reset()

class FakeWorld extends Node3D:
	var sys := {}
class FakeBuilder extends Node:
	var active := false
	var hint := {}
	var got := []
	func select(kind: String, id: String, tier := 0) -> void: got = [kind, id, tier]; active = true; hint = {"title": id, "valid": true, "state": 0, "reason": "", "cost_items": {"steel_plate": 2}, "lines": ["LMB  Place"], "count": 1}
	func cancel() -> void: active = false; hint = {}

func _texts() -> void:
	T.check(Show.parts({"value": 442.0, "unit": "kPa", "kind": "pressure"}) == ["4.42", "bar"], "pressure in bar"); T.check(Show.parts({"value": 1530.0, "unit": "W"}) == ["1.53", "kW"], "watts become kW"); T.check(Show.parts({"value": INF, "unit": "W"})[0] == "-", "infinity is a dash")
	T.check(Show.level("o2", 9.0) == 2 and Show.level("o2", 21.0) == 0 and Show.level("o2", 70.0) == 1 and Show.level("o2", 170.0) == 2, "oxygen bands"); T.check(Show.level("co2", 0.1) == 0 and Show.level("co2", 3.0) == 1 and Show.level("co2", 7.0) == 2, "CO2 bands")
	T.near(Show.along("o2", 16.0), 0.24, 0.001, "gauge follows its marks"); T.check(Show.mix(GasMix.make(21, 79)) == "79% N2, 21% O2", "mix text")
	for d: Device in base.devices.values(): var w := Explain.why(d); T.check(w.text != "" and (w.level < 2 or w.detail != ""), "%s says why (%s)" % [d.def_id, w.text])
	T.check(Explain.why(o.pump).detail.contains("cable"), "missing cable is explained")

func _stack() -> void:
	T.check(not ui.is_open(), "starts closed"); await press("inventory"); T.check(ui.is_open() and ui.top().id == "inventory", "inventory key opens it"); await press("inventory"); T.check(not ui.is_open(), "and closes it")
	await press("build_menu"); T.check(ui.top() != null and ui.top().id == "build", "build key"); await press("inventory"); T.check(not ui.is_open() or ui.top().id == "inventory", "inventory key leaves the parts list"); ui.close_all()
	ui.open_device(o.bat); T.check(ui.top().id == "device", "device window"); ui.open("inventory"); T.check(ui.stack.size() == 2 and not ui.stack[0].get_parent().visible, "only the top window shows"); await press("pause"); T.check(ui.stack.size() == 1 and ui.stack[0].get_parent().visible, "Esc closes one"); await press("pause"); T.check(not ui.is_open(), "Esc closes the last")
	if ui.has_window("pause"):
		await press("pause"); T.check(ui.top() != null and ui.top().id == "pause" and get_tree().paused and Game.state == Game.State.PAUSED, "Esc pauses"); ui.close_all(); await frames(); T.check(not get_tree().paused and Game.state == Game.State.PLAYING, "and resumes")
	T.check(ui.open("no_such_window") == null, "unknown window is refused")
	var b := FakeBuilder.new(); b.active = true; add_child(b); Game.world.sys["builder"] = b; await press("pause"); T.check(not b.active and not ui.is_open(), "Esc puts the part away first")
	await press("overlay"); T.check(ui.overlay.mode == 1 and ui.overlay.visible, "overlay on"); await frames(4); T.check(ui.overlay.mode == 1, "stays"); await press("overlay"); await frames(3); await press("overlay"); await frames(3); await press("overlay"); T.check(ui.overlay.mode == 0, "overlay off after three")
	ui.open_device(o.ely); p.global_position += Vector3(30, 0, 0); await get_tree().create_timer(0.4).timeout; T.check(not ui.is_open(), "drifting away closes a machine"); p.global_position -= Vector3(30, 0, 0)

func _items() -> void:
	var a := Inventory.new(12); var b := Inventory.new(2); a.add("steel_plate", 70); a.add("ration", 3); a.slots[7] = {"id": "steel_plate", "count": 20}; a.slots[9] = Suit.filled("bottle_small", [0.21, 0.79])
	Items.sort(a); T.check(a.slots[0].id == "bottle_small" and a.count("steel_plate") == 90 and a.slots[2].id == "steel_plate" and a.slots[2].count == 50, "sort merges and orders")
	T.check(Items.split_to(a, 2, a, 8, 20) and a.slots[2].count == 30 and a.slots[8].count == 20, "split"); var n := Items.send_all(a, b); T.check(n > 0 and a.count("steel_plate") + b.count("steel_plate") == 90, "nothing is lost when the target is small")
	T.near(Items.meter({"id": "bottle_small", "count": 1, "meta": Suit.filled("bottle_small", [1.0], 11500.0).meta}), 0.5, 0.01, "bottle meter")

func _device() -> void:
	for d: Device in base.devices.values():
		p.global_position = d.world_pos() + Vector3(0, 0, 1.5); var win: UIWindow = ui.open_device(d); await get_tree().create_timer(0.25).timeout; T.check(win != null and is_instance_valid(win) and ui.top() == win, "%s opens" % d.def_id); ui.close_all(); await frames(1)
	p.global_position = o.turbine.world_pos() + Vector3(40, 0, 0); var far: UIWindow = ui.open("device", {"device": o.turbine, "remote": true}); await get_tree().create_timer(0.3).timeout; T.check(ui.top() == far, "remote view stays open"); ui.close_all()
	p.global_position = o.fab.world_pos() + Vector3(0, 0, 1.6)
	var w: UIWindow = ui.open("device", {"device": o.ely}); await get_tree().create_timer(0.3).timeout
	T.check(w._rows.size() >= 4 and w._ctl.size() == 2, "electrolyser rows and settings"); var r: Control = w._ctl[0]; r._slider.value = 75.0; T.near(o.ely.settings.rate, 75.0, 0.01, "slider sets the rate"); r._field.text = "33"; r._typed(); T.near(o.ely.settings.rate, 35.0, 0.01, "typing snaps to the step")
	r._field.text = "900"; r._typed(); T.near(o.ely.settings.rate, 100.0, 0.01, "typing is clamped"); w._switch.button_pressed = false; T.check(not o.ely.on, "switch"); w._switch.button_pressed = true; w._prio[0].pressed.emit(); T.check(o.ely.priority == 0, "priority")
	for i in 200: Sim.step(0.1)
	T.check(ui.history.series(o.ely, "o2_out").size() > 20, "history is recorded"); ui.close_all(); w = ui.open("device", {"device": o.vent}); await get_tree().create_timer(0.3).timeout; var before: int = w._ctl.size(); o.vent.set_control("mode", "Empty room"); await get_tree().create_timer(0.3).timeout; T.check(w._ctl.size() != before, "settings follow the mode"); o.vent.set_control("mode", "Off"); ui.close_all(); await frames()

func _crafter() -> void:
	var w: UIWindow = ui.open_device(o.fab); await get_tree().create_timer(0.3).timeout; T.check(w.id == "crafter" and w._entries.size() > 10, "recipes listed"); T.check(w.stock.stores.size() == 1, "finds the locker in the room")
	w._select("pipe"); var was: int = p.inventory.count("steel_plate"); w._craft(5); T.check(o.fab.queue.size() == 1 and o.fab.queue[0].n == 5 and p.inventory.count("steel_plate") == was - 5, "pays from the pockets")
	var there: int = o.locker.inventory().count("steel_plate"); w._craft(was); T.check(o.locker.inventory().count("steel_plate") == there - 5 and p.inventory.count("steel_plate") == 0, "then from the locker"); T.check(o.fab.queue[0].n == 5 + was, "same recipe joins the queue")
	w._queue.find_children("*", "Button", true, false)[0].pressed.emit(); T.check(o.fab.queue.is_empty() and p.inventory.count("steel_plate") == was + 5, "cancel returns material"); w._select("cutter_mk2"); T.check(w._make.is_empty(), "locked recipe has no button")
	w._search.text = "copper ore"; w._filter(); w._search.text = "nothing like this"; w._filter(); T.check(w._none.visible, "empty search says so"); w._search.text = ""; w._filter(); w._select("pipe"); w._craft(1)
	for i in 60: Sim.step(0.1)
	T.check(o.fab.inventory().count("pipe") > 0 or not o.fab.active, "it makes them"); var had: int = p.inventory.count("pipe"); var tray: int = o.fab.inventory().count("pipe"); w._take_all(); T.check(p.inventory.count("pipe") == had + tray, "take all"); ui.close_all(); await frames()

func _container() -> void:
	var w: UIWindow = ui.open_device(o.locker); await frames(3); var inv: Inventory = o.locker.inventory(); var total: int = inv.count("ore_iron") + p.inventory.count("ore_iron"); w._all(p.inventory, inv, true); T.check(p.inventory.count("ore_iron") == 0 and inv.count("ore_iron") == total, "store matching"); T.check(p.inventory.count("mechanical_parts") > 0, "leaves the rest")
	var s: Control = w._theirs.views[0]; var id: String = s.slot().id; var n: int = s.slot().count; var had: int = p.inventory.count(id); w._send(s); T.check(p.inventory.count(id) == had + n, "send a stack"); ui.close_all()
	w = ui.open("container", {"device": o.scrub}); await frames(2); T.check(w._accept == ["soda_lime"], "scrubber takes only cartridges"); for v: Control in w._mine.views: if v.slot().get("id", "") == "copper_wire": w._send(v); break
	T.check(o.scrub.inventory().count("copper_wire") == 0, "refuses wire"); ui.close_all(); await frames()

func _bottle() -> void:
	var w: UIWindow = ui.open_device(o.filler); await frames(3); T.check(w.id == "bottle" and w._cards.size() == 3, "three cylinders found"); w._connect(2); T.check(is_same(o.filler.bottle, p.inventory.slots[25]), "connected by reference")
	var f: GasMix = w.after(Items.bottle_mix(o.filler.bottle), o.filler.net_named("gas").mix, 20000.0); T.near(f.pressure(0.012), 20000.0, 200.0, "predicts a full bottle"); T.check(w._verdict.text.begins_with("Safe"), "gives a verdict: " + w._verdict.text)
	var deep: float = w._strip.span; w._strip._choose(deep); w._refresh(); T.check(w._verdict_more.text.contains("%d m" % int(deep)), "judges the depth asked for: " + w._verdict_more.text); w._connect(2); T.check(o.filler.bottle.is_empty(), "disconnects"); ui.close_all(); await frames()

func _inventory() -> void:
	var w: UIWindow = ui.open("inventory"); await frames(3); var inv: Inventory = p.inventory; var fins := -1
	for i in 32: if inv.slots[i].get("id", "") == "fins": fins = i
	var sv: Control = w._grid.views[fins - 8]; T.check(Items.drop(sv, w._worn.feet.slot, false) and p.suit.gear.feet.id == "fins" and inv.count("fins") == 0, "drag fins on"); w._take_off(w._worn.feet.slot); T.check(inv.count("fins") == 1 and p.suit.gear.feet.is_empty(), "take them off"); T.check(not Items.drop(w._hot.views[0], w._worn.tank.slot, false), "a tool is not a bottle")
	Items.drop(w._worn.tank.slot, w._worn.tank2.slot, false); T.check(p.suit.bottle_name("tank2") == "Air", "swap bottles"); Items.drop(w._worn.tank.slot, w._worn.tank2.slot, false)
	var wire_i := -1
	for i in range(8, 32): if wire_i < 0 and int(inv.slots[i].get("count", 0)) >= 2: wire_i = i
	var id: String = inv.slots[wire_i].id; var n := inv.count(id); w._pick(w._grid.views[wire_i - 8]); T.check(w._sel != null and w._sel.index == wire_i, "picked the wire"); w._split(); T.check(inv.count(id) == n and inv.slots.filter(func(x: Dictionary) -> bool: return x.get("id", "") == id).size() >= 2, "split keeps the count"); ui.close_all(); await frames()

func _build() -> void:
	var b := FakeBuilder.new(); add_child(b); Game.world.sys["builder"] = b
	var w: UIWindow = ui.open("build_menu"); await frames(3); var all := {}
	for t: Array in w.TABS: if t[0] != "fav" and t[0] != "remove": w._go(t[0]); T.check(w._cards.size() > 0, "tab %s has parts" % t[0]); for c: Control in w._cards: all[c.part.key] = true
	T.check(all.size() == Registry.panels.size() + Registry.devices.size() + 6, "every part is on a tab: %d" % all.size()); w._search.text = "scrub"; w._fill(); T.check(w._cards[0].part.id.begins_with("scrubber"), "search"); w._star(w._cards[0].part); w._go("fav"); T.check(w._cards.size() == 1, "favourite kept")
	await key(KEY_1); await key(KEY_3); T.check(w._tab == "power", "number keys change tab"); w._choose(w._parts[0]); await frames(); T.check(b.got == ["panel", "hull", 0] and not ui.is_open(), "chooses and closes"); w = ui.open("build"); await frames(); w._go("remove"); await frames(); T.check(b.got[0] == "remove", "take apart"); b.cancel()

func _hud() -> void:
	var h: Control = ui.hud; await get_tree().create_timer(0.3).timeout; T.check(h.life.summary.size() > 0 and h.life._source.text.contains("room"), "breathing the room: " + h.life._source.text); T.check(h.around._name.text == "Workshop", "room name")
	Events.toast.emit("Same", "info"); Events.toast.emit("Same", "info"); Events.item_gained.emit("ore_iron", 2); Events.item_gained.emit("ore_iron", 3); T.check(h.toasts._live.size() == 2 and h.toasts._live[1]._n == 5, "toasts merge"); Events.alarm.emit("x", "Wet lock: water on the floor", 2); await get_tree().create_timer(0.3).timeout; T.check(h.warnings._rows[0].visible, "room alarm listed"); Events.alarm.emit("x", "", 0)
	Events.radio.emit("Kestrel", "This is a test."); await frames(3); T.check(h._say.visible, "subtitles"); Events.objective_changed.emit({"id": "a", "title": "Make power", "text": "Build a turbine.", "progress": 1, "goal": 3}); T.check(h._goal.visible and h._goal_num.text == "1/3", "objective"); T.check(h.warnings._rows[0].split({"text": "CO2 dangerous in 3:20", "eta": 200.0}) == ["CO2 dangerous", "3:20"], "time is split off")
	for e: Array in [[{"text": "Bottle empty in 1:58", "eta": 119.6}, ["Bottle empty", "1:58"]], [{"text": "Stay below 12 m. Clear in 3:20", "eta": -1.0}, ["Stay below 12 m. Clear", "3:20"]],
			[{"text": "Clear in 2:00 if you rest", "eta": 30.0}, ["Clear in 2:00 if you rest", ""]], [{"text": "Wet lock: flooding", "eta": 90.0}, ["Wet lock: flooding", "1:30"]], [{"text": "Nitrogen narcosis", "eta": -1.0}, ["Nitrogen narcosis", ""]]]:
		T.check(h.warnings._rows[0].split(e[0]) == e[1], "the time is shown once: %s -> %s" % [e[0].text, h.warnings._rows[0].split(e[0])])
	p.focus = {"title": "Locker", "lines": ["Slots used  10"], "actions": [{"action": "interact", "key": "F", "text": "Open", "hold": 0.0}], "hold": 0.0, "progress": 0.0}; await get_tree().create_timer(0.25).timeout; T.check(h.prompt.visible, "prompt"); p.focus = {}
	ui.open("inventory"); await get_tree().create_timer(0.25).timeout; T.check(h._strip.visible and not h.life.visible, "strip replaces the HUD under a window"); ui.close_all()
