extends Node3D
## Machines put together by hand, the core of it: costs, frames that are not there for the simulation, fitting, welding, swapping, saving,
## old saves, the view. How it feels in the hand is played in the part below that belongs to the build tool.
var T
var s: Structure
const NodeS := preload("res://build/device_node.gd")
const Starter := preload("res://main/starter_base.gd")
const Plans := preload("res://vehicles/templates.gd")
const Plan := preload("res://world/sites/city/plan.gd")
const TWELVE := ["turbine_small", "turbine_large", "electrolyzer", "smelter", "fabricator", "fabricator_mk2", "battery_bank", "reactor", "thruster", "thruster_large", "ballast_tank", "helm"]
const FREE := ["steel_plate", "copper_wire", "mechanical_parts"]
const OLD_KEYS := ["uid", "id", "xf", "on", "pr", "hp", "set", "st", "label", "inv"]
class FakeWorld extends Node3D: var sys := {}

func fresh() -> void: Sim.reset(Vector3(0, -40, 0)); s = Sim.base
func dev(id: String, at := Vector3.ZERO) -> Device: return s.add_device(id, Transform3D(Basis.IDENTITY, at))
func frame(id: String, at := Vector3.ZERO) -> Device: var d := dev(id, at); Assembly.begin(d); return d
func port(d: Device, type: String) -> int:
	for i in d.ports().size(): if d.port_type(i) == type: return i
	return -1
func wire(a: Device, b: Device, type := "power") -> Line:
	var i := port(a, type); var j := port(b, type)
	return s.add_line(type, 0, {"dev": a.uid, "port": i}, {"dev": b.uid, "port": j}, PackedVector3Array([s.port_local(a, i), s.port_local(b, j)]))
func run_for(sec: float) -> void: for i in int(sec * 10.0): Sim.step(0.1)

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Game.creative = false; Game.flags = {}; seed(11)
	_costs(); _parts(); _hands(); _absent(); _mods(); _whole(); _conserved(); _saves(); _old_saves(); _boat()
	await _town()
	await _view()
	Sim.reset(Vector3.ZERO); Game.flags = {}

# ------------------------------------------------------------------------------------------------- data
func _costs() -> void:
	T.check(Assembly.SPECS.size() == 12 and TWELVE.all(func(id: String) -> bool: return Assembly.is_assembly(id)), "the twelve")
	var plates_old := 0; var plates_new := 0
	for id: String in TWELVE:
		var old: Dictionary = Registry.device(id).cost; var parts := {}; var full := Assembly.full_cost(id)
		for t: String in Assembly.slots(id):
			var r: Dictionary = Registry.recipes[Assembly.standard(t)]["in"]
			for i: String in r: parts[i] = int(parts.get(i, 0)) + int(r[i])
		var want := {}
		for i: String in old: if int(old[i]) > int(parts.get(i, 0)): want[i] = int(old[i]) - int(parts.get(i, 0))
		want["steel_plate"] = maxi(1, int(want.get("steel_plate", 0)))
		T.check(Assembly.frame_cost(id) == want, "%s: the frame costs what is left, %s not %s" % [id, want, Assembly.frame_cost(id)])
		for i: String in full:
			if not i in FREE: T.check(old.has(i) and full[i] <= int(old[i]) * 1.5, "%s: %d %s against %d before" % [id, full[i], i, old.get(i, 0)])
		for i: String in old: T.check(int(full.get(i, 0)) >= int(old[i]), "%s is not cheaper in %s than it was" % [id, i])
		T.check(not Registry.device(id).has("volume"), "%s holds nothing in its frame" % id)
		plates_old += int(old.get("steel_plate", 0)); plates_new += int(full.steel_plate)
	print("  steel for one of each of the twelve: %d before, %d now" % [plates_old, plates_new])
	var t := Assembly.full_cost("turbine_small"); var was: Dictionary = Registry.device("turbine_small").cost
	var more := 0
	for i: String in t: more += int(t[i]) - int(was.get(i, 0))
	T.check(more <= 2, "the first turbine takes at most two things more than before: %s, was %s" % [t, was])
	T.check(Assembly.frame_cost("locker") == Registry.device("locker").cost and Assembly.slots("locker").is_empty(), "other machines have a plain cost")
	Assembly.frame_cost("helm").glass = 99; T.check(Assembly.frame_cost("helm").glass == 1, "a cost handed out is a copy")

func _parts() -> void:
	var std := 0; var special := 0
	for id: String in Registry.items:
		var it: Dictionary = Registry.items[id]
		if it.cat != "part": T.check(Assembly.part_type(id) == "", "%s is no part" % id); continue
		var plain: bool = id == Assembly.standard(it.part); var z := PartArt.size(id); var far := z[z.max_axis_index()]
		T.check(it.has_all(["part", "mods", "heavy", "stack"]) and it.stack == (4 if plain else 1), "%s has its keys" % id)
		T.check(far <= (0.9001 if it.heavy else 0.5001) and far > 0.3, "%s fits its box: %s" % [id, z])
		T.check(PartArt.mesh(id) == PartArt.mesh(id) and PartArt.mesh(id).get_aabb().get_center().length() < 0.1, "%s is one centred mesh" % id)
		if plain:
			std += 1; T.check(it.mods.is_empty() and Registry.recipes.has(id) and Registry.recipes[id].time >= 4.0 and Registry.recipes[id].time <= 10.0, "%s can be made" % id)
			T.check(Registry.blueprint_of(id) == "" and Game.knows(id), "%s needs no plan" % id)
		else: special += 1; T.check(not it.mods.is_empty() and not Registry.recipes.has(id), "%s is found, not made" % id)
	T.check(std == 8 and special == 6, "eight standard parts and six from wrecks (%d, %d)" % [std, special])
	T.check(Assembly.part_type("no_such_thing") == "", "an unknown item is no part")

# ------------------------------------------------------------------------------------------------- fitting
func _hands() -> void:
	fresh(); var seen: Array = []
	var a := func(d: Device, i: int, p: String) -> void: seen.append(["in", d.def_id, i, p])
	var b := func(d: Device, i: int, p: String) -> void: seen.append(["out", d.def_id, i, p])
	var c := func(d: Device) -> void: seen.append(["done", d.def_id])
	Events.part_fitted.connect(a); Events.part_taken.connect(b); Events.assembly_finished.connect(c)
	var d := dev("thruster")
	T.check(d.finished() and d.fit == Array(["part_motor", "part_gearbox", "part_propeller"], TYPE_STRING, "", null) and Assembly.needs_text(d) == "" and Assembly.missing(d).is_empty(), "add_device makes a finished machine")
	T.check(Assembly.take(d) == "" and Assembly.fit(d, "part_motor") == -1 and d.fit.size() == 3, "a finished machine cannot be plucked")
	Assembly.begin(d)
	T.check(not d.finished() and Assembly.missing(d) == Array(["motor", "gearbox", "propeller"], TYPE_STRING, "", null) and d.status == "Needs motor, gearbox, propeller.", d.status)
	T.check(Assembly.fit(d, "steel_plate") == -1 and Assembly.fit(d, "part_pump") == -1 and not Assembly.weld(d, 1.0), "wrong things and early welding do nothing")
	T.check(Assembly.fit(d, "part_propeller_brass") == 2 and Assembly.fit(d, "part_propeller") == -1 and Assembly.fit(d, "part_motor") == 0, "any order, one per socket")
	T.check(d.status == "Needs gearbox.", d.status)
	T.check(Assembly.take(d) == "part_motor" and Assembly.take(d) == "part_propeller_brass" and Assembly.take(d) == "", "the last one in comes out first")
	Assembly.fit(d, "part_motor"); Assembly.fit(d, "part_gearbox"); Assembly.fit(d, "part_propeller")
	T.check(Assembly.take(d, 1) == "part_gearbox" and Assembly.take(d, 1) == "" and Assembly.take(d, 9) == "", "or the one pointed at")
	Assembly.fit(d, "part_gearbox"); T.check(d.status == "Weld the casing shut.", d.status)
	T.check(not Assembly.weld(d, 0.5) and is_equal_approx(d.weld, 0.5), "half a seam"); Assembly.take(d, 0); T.check(d.weld == 0.0, "opening it again undoes the seam"); Assembly.fit(d, "part_motor")
	var held := 0
	while not Assembly.weld(d, 0.1 / Assembly.WELD_TIME) and held < 100: held += 1
	T.check(d.finished() and held == 24, "two and a half seconds of welding (%d steps)" % held)
	T.check(d.status == "" and int(Game.flags.hand_built) == 1 and seen.back() == ["done", "thruster"], "counted as built by hand")
	var n := seen.size()
	T.check(Assembly.weld(d, 1.0) and seen.size() == n and int(Game.flags.hand_built) == 1, "finished only once")
	T.check(Assembly.swap(d, "part_gearbox_trawler") == "part_gearbox" and seen.slice(-2) == [["out", "thruster", 1, "part_gearbox"], ["in", "thruster", 1, "part_gearbox_trawler"]], "a swap")
	T.check(Assembly.swap(d, "part_gearbox_trawler") == "" and Assembly.swap(d, "part_board") == "" and Assembly.swap(d, "glass") == "", "nothing to swap")
	var bank := dev("battery_bank")
	T.check(Assembly.swap(bank, "part_cells_lander") == "part_cells" and Assembly.swap(bank, "part_cells_lander") == "part_cells" and Assembly.swap(bank, "part_cells_lander") == "", "both packs, then no more")
	T.check(Assembly.swap(bank, "part_cells") == "part_cells_lander", "and back")
	Assembly.begin(bank); T.check(Assembly.needs_text(bank) == "Needs 2 cell packs, switchboard.", Assembly.needs_text(bank))
	var l := dev("locker"); Assembly.begin(l); T.check(l.finished() and l.fit.is_empty() and Assembly.refund(l) == l.def.cost, "a locker is never a frame")
	Events.part_fitted.disconnect(a); Events.part_taken.disconnect(b); Events.assembly_finished.disconnect(c)
	for id: String in TWELVE:
		var def := Registry.device(id); var z: Vector3 = def.size; var mid := Assembly.middle(def); var last := Vector3.INF
		for i in Assembly.slots(id).size():
			var at := Assembly.slot_xform(def, i).origin; var off := (at - mid).abs()
			T.check(off.x < z.x * 0.5 and off.y < z.y * 0.5 and off.z < z.z * 0.5 and at != last, "%s: socket %d lies inside" % [id, i]); last = at

# ------------------------------------------------------------------------------------------------- not there
func _absent() -> void:
	fresh()
	var bat := dev("battery_small"); bat.state.charge = 1.0e6; bat.settings.mode = "Automatic"
	for id: String in TWELVE:
		var d := frame(id, Vector3(4, 0, 0)); if port(d, "power") < 0: s.remove_device(d.uid); continue
		if d.state.has("charge"): d.state.charge = 1.0e6
		wire(d, bat); s.rebuild_nets(); var n := d.net(port(d, "power"))
		T.check(n != null and n == bat.net(0), "%s: a cable can be run to its frame" % id)
		var j0: float = bat.state.charge; var x: Variant = d.state.duplicate(true); run_for(3.0)
		T.check(is_equal_approx(bat.state.charge, j0) and n.demand == 0.0 and n.supply == 0.0 and is_equal_approx(n.stored_max, bat.battery_capacity()), "%s: the frame draws, gives and stores nothing" % id)
		T.check(d.powered == 0.0 and not d.active and not d.is_battery(0) and d.state == x and d.status == Assembly.needs_text(d), "%s: its frame stands still" % id)
		T.check(preload("res://ui/widgets/show.gd").devices().has(d) == false, "%s: no numbers from a frame" % id)
		s.remove_device(d.uid)
	var con := dev("status_console") if Registry.devices.has("status_console") else null
	if con and con.has_method("faults"): frame("smelter"); T.check(con.call("faults").is_empty(), "a frame is no fault")
	# it comes alive when the casing is shut
	fresh(); bat = dev("battery_small"); bat.state.charge = 1.0e6; var bank := frame("battery_bank", Vector3(4, 0, 0)); wire(bank, bat); run_for(1.0)
	for p in ["part_cells", "part_board", "part_cells"]: Assembly.fit(bank, p)
	run_for(0.5); T.check(not bank.is_battery(0), "still not a battery with everything in it"); Assembly.weld(bank, 1.0); run_for(2.0)
	T.check(bank.is_battery(0) and bank.net(0).stored_max > bat.battery_capacity() * 1.5, "welded shut it is one")
	# gas ports keep what is in the pipe
	var tank := dev("tank_gas_small", Vector3(0, 0, 4)) if Registry.devices.has("tank_gas_small") else null; var bal := frame("ballast_tank", Vector3(0, 0, 8))
	if tank and port(bal, "gas") >= 0:
		wire(tank, bal, "gas"); s.rebuild_nets(); var g := tank.net(port(tank, "gas")); g.mix = GasMix.at_pressure([0.21, 0.79], 900.0, g.volume, 291.0); var n0 := g.mix.total(); run_for(20.0)
		T.near(tank.net(port(tank, "gas")).mix.total(), n0, n0 * 1e-6, "nothing leaks out through the pipe of a frame")

# ------------------------------------------------------------------------------------------------- mods
func _mods() -> void:
	fresh(); var d := dev("thruster_large"); T.check(d.mod("thrust") == 1.0 and d.mod("watts") == 1.0 and dev("locker").mod("thrust") == 1.0, "standard parts change nothing")
	Assembly.swap(d, "part_motor_winch"); T.near(d.mod("thrust"), 1.35, 1e-6, "a swap counts at once")
	Assembly.swap(d, "part_propeller_brass"); T.near(d.mod("thrust"), 1.62, 1e-6, "factors multiply"); Assembly.swap(d, "part_gearbox_trawler"); T.near(d.mod("watts"), 0.88, 1e-6, "for each key by itself")
	Assembly.swap(d, "part_motor_winch"); Assembly.swap(d, "part_motor"); T.near(d.mod("speed"), 1.3, 1e-6, "one of two motors")
	Assembly.begin(d); T.check(d.mod("thrust") == 1.0, "an empty frame has none"); Assembly.fit(d, "part_motor_winch"); T.near(d.mod("thrust"), 1.35, 1e-6, "fitting counts")
	Assembly.take(d); T.check(d.mod("thrust") == 1.0, "so does taking out")
	var data := dev("turbine_small"); Assembly.swap(data, "part_rotor_aircraft"); var e := dev("turbine_small"); e.mod("output"); e.from_data(data.to_data()); T.near(e.mod("output"), 1.3, 1e-6, "and loading")
	var t0 := Time.get_ticks_usec(); for i in 20000: d.mod("thrust")
	print("  mod(): %.2f us" % ((Time.get_ticks_usec() - t0) / 20000.0))

# ------------------------------------------------------------------------------------------------- built whole
func _whole() -> void:
	fresh(); var pockets := Inventory.new(32); var a := Inventory.new(24); var b := Inventory.new(24)
	var bill := Assembly.whole_bill("thruster", pockets, []); T.check(bill.parts.is_empty() and bill.cost == Assembly.full_cost("thruster"), "with nothing there it is all raw material")
	pockets.add("part_motor", 1); a.add("part_motor_winch", 1); b.add("part_propeller", 2)
	bill = Assembly.whole_bill("thruster", pockets, [a, b]); T.check(bill.parts == Array(["part_motor", "part_propeller"], TYPE_STRING, "", null), "plain parts, wherever they lie; the one from the wreck stays: %s" % [bill.parts])
	var want := Assembly.frame_cost("thruster"); for i: String in Assembly.inputs("gearbox"): want[i] = int(want.get(i, 0)) + int(Assembly.inputs("gearbox")[i])
	T.check(bill.cost == want, "raw material for the part that is missing: %s" % [bill.cost])
	bill = Assembly.whole_bill("thruster_large", pockets, [a, b]); T.check(bill.parts.count("part_motor") == 1 and not bill.parts.has("part_motor_winch"), "the second motor is paid as raw material")
	T.check(Assembly.whole_bill("thruster", null, []).cost == Assembly.full_cost("thruster") and Assembly.whole_bill("locker", pockets, [a]).cost == Registry.device("locker").cost, "no pockets, or no assembly")
	var n := int(Game.flags.get("hand_built", 0)); var d := frame("thruster"); for p: String in ["part_motor_winch", "part_propeller"]: Assembly.fit(d, p)
	Assembly.finish(d, false); T.check(d.finished() and d.fit[1] == "part_gearbox" and int(Game.flags.get("hand_built", 0)) == n, "the paid part is in it, and it is not counted as built by hand")

# ------------------------------------------------------------------------------------------------- nothing lost, nothing doubled
var _purse := Inventory.new(400)
## Everything there is, counted in raw frames and items.
func _total(devs: Array[Device]) -> Dictionary:
	var t := {}
	for x in _purse.slots: if not x.is_empty(): t[x.id] = int(t.get(x.id, 0)) + int(x.count)
	for d in devs:
		var r := Assembly.refund(d)
		for i: String in r: t[i] = int(t.get(i, 0)) + int(r[i])
	return t
func _conserved() -> void:
	fresh(); var all: Array = Registry.items.keys().filter(func(i: String) -> bool: return Assembly.part_type(i) != "")
	_purse = Inventory.new(400); for i: String in all: _purse.add(i, 6)
	for id: String in TWELVE: for i: String in Assembly.frame_cost(id): _purse.add(i, int(Assembly.frame_cost(id)[i]) * 3)
	var devs: Array[Device] = []; var start := _total(devs); var bad := ""; var did := {}
	for step in 4000:
		var what: String = ["begin", "fit", "fit", "fit", "fit", "take", "weld", "weld", "swap", "swap", "refund", "load"].pick_random()
		var d: Device = devs.pick_random() if not devs.is_empty() else null; var p: String = all.pick_random()
		if what == "begin":
			var id: String = TWELVE.pick_random()
			if devs.size() < 8 and _purse.pay(Assembly.frame_cost(id)): devs.append(frame(id)); did[what] = int(did.get(what, 0)) + 1
		elif d == null: continue
		else:
			var ok := true
			match what:
				"fit":
					if d.stage == Assembly.FRAME and not Assembly.missing(d).is_empty() and randf() < 0.6: p = Assembly.standard(Assembly.missing(d).pick_random())
					ok = _purse.count(p) > 0 and Assembly.fit(d, p) >= 0
					if ok: _purse.remove(p, 1)
				"take": var got := Assembly.take(d, randi_range(-1, 4)); ok = got != ""; if ok: _purse.add(got, 1)
				"weld": ok = Assembly.weld(d, randf_range(0.1, 1.0))
				"swap":
					var done := devs.filter(func(x: Device) -> bool: return x.finished()); if done.is_empty(): continue
					d = done.pick_random(); var fits := all.filter(func(i: String) -> bool: return Assembly.swap_slot(d, i) >= 0); if not fits.is_empty() and randf() < 0.8: p = fits.pick_random()
					var old := Assembly.swap(d, p) if _purse.count(p) > 0 else ""; ok = old != ""
					if ok: _purse.remove(p, 1); _purse.add(old, 1)
				"refund" when randf() < 0.5: ok = false
				"refund":
					var r := Assembly.refund(d); for i: String in r: _purse.add(i, int(r[i]))
					devs.erase(d); s.remove_device(d.uid)
				"load":
					var data := bytes_to_var(var_to_bytes(d.to_data())) as Dictionary; s.remove_device(d.uid); devs.erase(d)
					var e := s.add_device(d.def_id, d.xform); e.from_data(data); devs.append(e); ok = e.stage == d.stage and e.fit == d.fit
			if ok: did[what] = int(did.get(what, 0)) + 1
		if bad == "" and _total(devs) != start: bad = "step %d, %s %s" % [step, what, d.def_id if d else ""]
	T.check(bad == "", "4000 random actions keep every item (%s)" % bad)
	T.check(did.size() == 7 and did.values().min() > 30, "and all of them happened: %s" % did)

# ------------------------------------------------------------------------------------------------- saving
func _saves() -> void:
	fresh(); var d := frame("reactor"); Assembly.fit(d, "part_pump_dive"); Assembly.fit(d, "part_board")
	var u := frame("helm", Vector3(6, 0, 0)); Assembly.fit(u, "part_board"); Assembly.fit(u, "part_gauges"); Assembly.weld(u, 0.4)
	var f := dev("fabricator", Vector3(9, 0, 0)); Assembly.swap(f, "part_motor_winch"); f.set_keep(0, "steel_plate", 5); f.set_keep(1, "glass", 99); f.set_keep(0, "", 0)
	T.check(f.settings.keep == [{"id": "glass", "n": 20}], "keep in stock: %s" % [f.settings.keep])
	var was := {}; for x: Device in [d, u, f]: was[x.uid] = [x.stage, x.fit.duplicate(), x.weld, x.status, x.settings.duplicate(true)]
	Sim.from_data(bytes_to_var(var_to_bytes(Sim.to_data()))); s = Sim.base
	for uid: int in was: var x: Device = s.devices[uid]; T.check([x.stage, x.fit, x.weld, x.status, x.settings] == was[uid], "%s comes back as it was" % x.def_id)
	T.check(Assembly.take(s.devices[d.uid]) == "part_board", "after loading the last full socket is the last one in"); run_for(0.5)
	T.check(Assembly.weld(s.devices[u.uid], 0.7), "and the seam goes on where it stopped")
	T.check(not dev("locker").to_data().has("asm"), "a plain machine saves nothing new")

## Takes data back to the format of round 3.
func _old(v: Dictionary) -> Dictionary:
	var out := bytes_to_var(var_to_bytes(v)) as Dictionary
	for e: Dictionary in out.structures:
		for d: Dictionary in e.devices:
			d.erase("asm"); d.set.erase("keep"); d.set.erase("paint"); if d.id == "helm": d.st.erase("started"); d.st.erase("sheet")
			T.check(d.keys() == OLD_KEYS, "the keys of an old save: %s" % [d.keys()])
	return out
func _all_done(what: String, twelve := 0) -> void:
	var n := 0; var bad := ""
	for q: Structure in Sim.structures.values():
		for d: Device in q.devices.values():
			if not Assembly.is_assembly(d.def_id): continue
			n += 1; if not d.finished() or d.fit != Assembly.standard_fit(d.def_id): bad += " " + d.def_id
	T.check(bad == "" and n >= twelve, "%s: %d machines, all finished with standard parts%s" % [what, n, bad])
func _old_saves() -> void:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base); _all_done("the lander", 2)
	for i in Plans.NAMES.size(): Plans.build(Sim.add_structure("sub", Plans.NAMES[i], Transform3D(Basis.IDENTITY, Vector3(60 + i * 40, -30, 0))), Plans.NAMES[i])
	_all_done("the yard's boats", 8); var data := _old(Sim.to_data()); Sim.from_data(data); _all_done("an old save", 10); run_for(3.0)
	var works := 0; var helms := 0
	for q: Structure in Sim.structures.values():
		for d: Device in q.devices.values():
			works += int(d.def_id == "fabricator" and d.powered > 0.9)
			if d.def_id == "helm": helms += 1; T.check(d.state.started == true and d.state.sheet.is_empty() and d.settings.paint == "orange", "an old boat has been sailing for years")
	T.check(works == 1 and helms == Plans.NAMES.size(), "and the old fabricator runs")
	# a device written by hand, the way round 3 wrote it, on top of anything
	fresh(); var d := dev("turbine_small"); d.from_data({"uid": d.uid, "id": "turbine_small", "xf": Transform3D.IDENTITY, "on": true, "pr": 2, "hp": 0.8, "set": {}, "st": {}, "label": "Old one", "inv": []})
	T.check(d.finished() and d.fit.size() == 2 and d.label == "Old one", "a turbine without the new key is a turbine")

func _boat() -> void:
	Sim.reset(Vector3(0, -24, 0)); var m: Node3D = load("res://vehicles/sub_manager.gd").new(); m.set_physics_process(false); add_child(m); m.set_physics_process(false); m.start(true)
	var q := Sim.add_structure("sub", "MINNOW", Transform3D(Basis.IDENTITY, Vector3(0, -30, 0))); Plans.build(q, "MINNOW")
	var b := SubBody.of(q); b.clamped = true; b.survey(); var line := func(k: String) -> Dictionary: return b.launch_check().filter(func(e: Dictionary) -> bool: return e.key == k)[0]
	run_for(0.3); T.check(line.call("thrust").ok and line.call("helm").ok, "the yard's boat is complete"); var kg := b._fixed_kg
	for d: Device in q.devices.values(): if d.def_id.begins_with("thruster"): Assembly.begin(d); T.check(not d.call("ready"), "a thruster frame is not ready"); Assembly.fit(d, "part_motor"); Assembly.fit(d, "part_gearbox")
	var e: Dictionary = line.call("thrust"); T.check(not e.ok and String(e.text).ends_with("needs propeller"), "launch list: %s" % e.text); T.near(b._fixed_kg, kg, 1.0, "the frame still weighs")
	for d: Device in q.devices.values(): if d.def_id in ["helm", "ballast_tank"]: Assembly.begin(d)
	T.check(not line.call("helm").ok and not line.call("ballast").ok and b._helms.is_empty(), "neither helm nor tank: %s, %s" % [line.call("helm").text, line.call("ballast").text])
	T.check(b.trial() == {"running": false, "step": 0, "lines": []}, "no sea trial yet")
	m.queue_free()

func _town() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); var fw := FakeWorld.new(); add_child(fw); Game.world = fw
	var a: Node3D = load("res://world/sites/city.gd").new(); a.setup(); a.locate(); a.plan = Plan.legacy(1337, Vector2.RIGHT, a.ground_floor); a.land = null; a.make_structure(); _all_done("Haldane", 1)
	a.structure = null; a.free(); Game.world = null; fw.queue_free(); await get_tree().process_frame

# ------------------------------------------------------------------------------------------------- what is seen
func _view() -> void:
	fresh()
	for id: String in TWELVE:
		var d := dev(id); var n: Node3D = NodeS.new(); add_child(n); n.setup(d); T.check(n.visual != null and n.frame == null, "%s: a machine looks like one" % id)
		Assembly.begin(d); T.check(n.visual == null and n.frame is AssemblyView, "%s: a frame looks like a frame" % id)
		var m := n.find_children("*", "MeshInstance3D", true, false).size(); T.check(m <= 8 and n.find_children("*", "Light3D", true, false).is_empty(), "%s: %d meshes and no light" % [id, m])
		T.check(n.find_children("*", "CollisionShape3D", true, false).size() == 1, "%s: one box to aim at" % id)
		var info: Dictionary = n.interact_info(null); T.check(info.lines[0] == Assembly.needs_text(d) and info.lines.size() == 2 and info.actions.is_empty(), "%s says %s" % [id, info.lines]); n.interact(self, "interact")
		var v: AssemblyView = n.frame; var t: String = Assembly.slots(id)[0]; v.highlight(0, 0); v.highlight(7, 0)
		T.check(v.sockets[0].material_override != null, "an empty socket glows"); Assembly.fit(d, Assembly.standard(t)); T.check(v.sockets[0].material_override == null and v.sockets[0].mesh == PartArt.mesh(Assembly.standard(t)), "a full one shows the part")
		for p: String in Assembly.missing(d): Assembly.fit(d, Assembly.standard(p))
		T.check(v._seam.visible, "the seam shows when all is in"); n.refresh(0.1); n.show_model(true); Assembly.weld(d, 1.0)
		T.check(n.visual != null and n.frame == null and n.find_children("*", "CollisionShape3D", true, false).size() >= 1, "%s: closed" % id)
		await get_tree().process_frame; n.queue_free()
	await get_tree().process_frame
