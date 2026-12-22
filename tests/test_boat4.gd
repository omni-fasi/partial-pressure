extends Node3D
## Round 4, the boat: parts change the drive, the yard's board, the first start, the sea trial naming real faults, name and paint, kept designs.
var T
const Manager := preload("res://vehicles/sub_manager.gd")
const Plans := preload("res://vehicles/templates.gd")
const Start := preload("res://vehicles/boat_start.gd")
var m: Node3D
var started: Array = []
var sheets: Array = []

func run_for(seconds: float, each := Callable()) -> void:
	for i in int(roundf(seconds * 10.0)):
		for j in 6:
			if each.is_valid(): each.call()
			m.advance(1.0 / 60.0)
		Sim.step(0.1)
func deep(depth: float) -> Vector3:
	for r in range(0, 1400, 20): for a in 16:
		var p := Vector2.from_angle(TAU * a / 16.0) * r
		if WorldGen.height(p.x, p.y) < -depth and WorldGen.height(p.x + 60, p.y) < -depth and WorldGen.height(p.x, p.y + 60) < -depth: return Vector3(p.x, 0, p.y)
	return Vector3.INF
func boat(at: Vector3, alter := Callable(), id := "MINNOW") -> SubBody:
	Sim.reset(Vector3(0, -24, 0)); m.start(true)
	var s := Sim.add_structure("sub", id, Transform3D(Basis.IDENTITY, at)); Plans.build(s, id)
	if alter.is_valid(): alter.call(s)
	s.rebuild_nets(); var b := SubBody.of(s); b.survey(); b.launch(); b.pilot = self; Sim.step(0.1); return b
func all(s: Structure, id: String) -> Array: return s.devices.values().filter(func(d: Device) -> bool: return d.def_id == id)
func go(b: SubBody, v: Vector3) -> Callable: return func() -> void: b.helm.call("control", {"move": v}, 1.0 / 60.0)

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Game.creative = false
	m = Manager.new(); m.set_physics_process(false); add_child(m); m.set_physics_process(false)
	Events.boat_started.connect(func(s: Structure, f: bool) -> void: started.append([s, f])); Events.trial_done.connect(func(_s: Structure, d: Dictionary) -> void: sheets.append(d))
	var o := deep(110.0); T.check(o != Vector3.INF, "deep water"); o.y = -50.0
	parts(o); first_start(o); trials(o); names(o); yard(); designs()
	Sim.reset(Vector3.ZERO); m.queue_free()

func parts(o: Vector3) -> void:
	var b := boat(o); var t: Device = all(b.structure, "thruster")[0]; var r: float = t.call("rated"); t.set("ask", 1.0); var w := t.demand(0)
	Assembly.swap(t, "part_propeller_brass"); T.near(t.call("rated") / r, 1.2, 0.001, "a brass propeller pushes a fifth harder"); T.check(SubBody.voice(t) < 0.9, "and sounds lower: %.2f" % SubBody.voice(t))
	Assembly.swap(t, "part_gearbox_trawler"); T.near((t.demand(0) - 4.0) / (w - 4.0), 0.8, 0.001, "the trawler gearbox saves power")
	Assembly.swap(t, "part_motor_winch"); T.near(t.call("rated") / r, 1.62, 0.001, "the winch motor pushes harder still"); t.set("ask", 0.0)
	var v0 := top_speed(boat(o)); var fast := boat(o, func(s: Structure) -> void:
		for d: Device in all(s, "thruster"): Assembly.swap(d, "part_propeller_brass"); Assembly.swap(d, "part_motor_winch"))
	var v1 := top_speed(fast); T.check(v1 > v0 * 1.1 and v1 < v0 * 1.5, "the best parts make her faster, not absurd: %.2f to %.2f" % [v0, v1])
	var tank: Device = all(fast.structure, "ballast_tank")[0]; tank.state.water = 0.0; tank.settings.mode = "Flood"; run_for(1.0); var std: float = tank.state.water
	Assembly.swap(tank, "part_pump_dive"); tank.state.water = 0.0; run_for(1.0); T.near(tank.state.water / std, 1.5, 0.05, "the dive ship's pump floods faster")
func top_speed(b: SubBody) -> float: run_for(12.0, go(b, Vector3(0, 0, -1))); return b.speed

func first_start(o: Vector3) -> void:
	var b := boat(o); T.check(b.has_power(), "a boat from an old save just runs")
	Start.put_to_sleep(b); var h := b.helm; var lamps := all(b.structure, "light_ceiling") + all(b.structure, "sub_lamp")
	T.check(not b.has_power() and lamps.all(func(d: Device) -> bool: return not d.on), "a new boat is dark"); run_for(1.0); T.check(h.status == "Not started yet", "and says so: " + h.status)
	run_for(3.0, go(b, Vector3(0, 0, -1))); T.check(absf(b.speed) < 0.3 and all(b.structure, "thruster").all(func(d: Device) -> bool: return d.state.throttle == 0.0), "the stick does nothing yet")
	T.check(h.controls().any(func(c: Dictionary) -> bool: return c.key == "start"), "the window offers the start")
	var press := func() -> void: h.call("control", {"move": Vector3.ZERO, "primary": true}, 1.0 / 60.0)
	run_for(0.8, press); run_for(1.5, go(b, Vector3.ZERO)); T.check(not b.starter.running(), "a short press is not enough")
	run_for(1.7, press); T.check(b.starter.running(), "a hold starts her"); var coughs := 0; var seen := {}
	for i in 45:
		run_for(0.1, press)
		for d: Device in all(b.structure, "thruster"): if d.state.throttle > 0.1: seen[d.uid] = true
	coughs = seen.size(); T.check(coughs == 3, "every thruster coughs: %d" % coughs); T.check(b.has_power() and not b.starter.running(), "then she runs"); T.check(lamps.all(func(d: Device) -> bool: return d.on), "with the lights on")
	T.check(started.size() == 1 and started[0][1] == true, "said once, as the first"); T.check(b.trial().running, "and the sea trial watches"); T.check(not b.drilling, "the start key does not run on into the drill")
	# saved in the middle of its life, and flat
	var d := Sim.to_data(); var sd := {}; m._save(sd); Sim.from_data(bytes_to_var(var_to_bytes(d))); m._load(sd); b = m.list()[0]; T.check(b.helm.state.started and b.trial().running, "started and on trial after loading"); h = b.helm; b.pilot = self
	for q: Device in all(b.structure, "battery_small"): q.state.charge = 0.0
	run_for(4.0); T.check(not h.state.started, "a flat battery stops her"); h.set_control("start", true); T.check(not b.starter.running(), "and she cannot start on it")
	for q: Device in all(b.structure, "battery_small"): q.state.charge = 2.0e6
	run_for(0.3); h.set_control("start", true); run_for(1.3); T.check(b.has_power() and started.size() == 2 and not started[1][1], "charged, a short start will do")

func drive_trial(b: SubBody) -> Dictionary:
	sheets.clear(); b.helm.set_control("trial", true); var steps := {}
	var note := func() -> void: for l: Dictionary in b.trial().lines: if l.done: steps[l.key] = l.text
	run_for(13.0, go(b, Vector3(0, 0, -1))); note.call(); run_for(3.0, go(b, Vector3.ZERO)); run_for(4.0, go(b, Vector3(0, 0, 1)))
	for i in 42:
		if (b.trial().lines[1] as Dictionary).done: break
		run_for(1.0, go(b, Vector3(1, 0, 0)))
	run_for(2.0, go(b, Vector3.ZERO)); var d0 := b.depth()
	for i in 30:
		if absf(b.depth() - d0) > 11.0 or (b.trial().lines[2] as Dictionary).done: break
		run_for(1.0, go(b, Vector3(0, -1, 0)))
	run_for(16.0, go(b, Vector3.ZERO))
	for i in 60:
		if not sheets.is_empty(): break
		run_for(0.5, go(b, Vector3(0, 0, clampf(b.speed, -1.0, 1.0))))
	note.call(); print("    trial: ", steps, " ", sheets)
	return sheets[0] if not sheets.is_empty() else {}

func trials(o: Vector3) -> void:
	for id: String in Plans.NAMES:
		var s := drive_trial(boat(o, Callable(), id)); T.check(not s.is_empty() and s.notes.is_empty(), "%s: nothing to fix %s" % [id, s])
		if not s.is_empty(): T.check(s.speed > 2.0 and s.turn_s > 3.0 and s.turn_s < 20.0 and s.range_m > 1500.0, "%s sheet: %s" % [id, s])
	# both thrusters on the port side: she must be told so
	var b := boat(o, func(s: Structure) -> void: for d: Device in all(s, "thruster"): if d.xform.origin.x > 2.0: s.remove_device(d.uid))
	has(drive_trial(b), ["Pulls to starboard", "starboard too"], "one thruster to port")
	b = boat(o, func(s: Structure) -> void: for d: Device in all(s, "thruster"): if d.xform.origin.x < 0.0: for l: Line in s.lines.values(): if l.a.dev == d.uid or l.b.dev == d.uid: s.remove_line(l.uid))
	has(drive_trial(b), ["Pulls to port", "port thruster", "cable"], "a cable forgotten")
	# too heavy: twenty tonnes in the cabin floor
	b = boat(o, func(s: Structure) -> void: for i in 6: s.add_device("reactor", Transform3D(Basis.IDENTITY, Vector3(1.25, 0.1, 3.0))))
	has(drive_trial(b), ["Heavy", "t more than she floats"], "too heavy")
	b = boat(o, func(s: Structure) -> void:
		for d: Device in all(s, "battery_small"): s.remove_device(d.uid)
		var bat := s.add_device("battery_small", Transform3D(Basis.IDENTITY, Vector3(0.5, 0.1, 3.4))); bat.state.charge = 3.4e6
		for d: Device in s.devices.values(): for i in d.ports().size(): if d != bat and d.port_type(i) == "power": s.add_line("power", 1, {"dev": bat.uid, "port": 0}, {"dev": d.uid, "port": i}, PackedVector3Array([s.port_local(bat, 0), s.port_local(d, i)]))
		for x: float in [-0.4, 2.9]: var t := s.add_device("thruster_large", Transform3D(Basis.IDENTITY, Vector3(x, 1.4, 5.2))); s.add_line("power", 1, {"dev": bat.uid, "port": 0}, {"dev": t.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(t, 0)])))
	has(drive_trial(b), ["Fit a battery bank"], "a big drive on one small battery")
	b.helm.set_control("trial", true); b.helm.set_control("trial", true); T.check(not b.trial().running and b.trial().lines.is_empty(), "a trial can be called off")
	T.check(b.helm.readouts().any(func(r: Dictionary) -> bool: return r.key == "trial_range"), "the sheet stays on the helm")
func has(s: Dictionary, words: Array, what: String) -> void:
	var t := " ".join(PackedStringArray(s.get("notes", [])))
	for w: String in words: T.check(t.contains(w), "%s: '%s' in '%s'" % [what, w, t])

func names(o: Vector3) -> void:
	var b := boat(o); var h := b.helm; h.set_control("name", "  Bright Water Lily of the North "); T.check(b.structure.name == "Bright Water L" and h.get_control("name") == b.structure.name, "a name, cut to fit: " + b.structure.name)
	h.set_control("name", "   "); T.check(b.structure.name == "Bright Water L", "an empty one is ignored"); T.check(h.get_control("paint") == "Orange", "orange to begin with"); h.set_control("paint", "Blue"); T.check(h.settings.paint == "blue" and h.call("paint") != Color.WHITE, "then blue")
	var st: Node3D = preload("res://vehicles/name_stencil.gd").new(); add_child(st); st.call("sync", b); T.check(st.get_child_count() == 4, "a board on each side: %d" % st.get_child_count()); st.free()

func yard() -> void:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); m.start(true); var p := Vector3(30, 0, 22); p.y = WorldGen.height(p.x, p.z); var s := Sim.base; var k := s.add_device("sub_keel", Transform3D(Basis.IDENTITY, s.to_local(p))); run_for(0.5)
	T.check((k.call("board").lines as Array).is_empty(), "an empty berth has nothing on the board"); k.set_control("design", "MINNOW")
	var bill := Plans.cost("MINNOW"); T.check(int(bill.steel_plate) > 0 and bill.has("copper_wire"), "a bill: %s" % bill); var l := s.add_device("locker_large", Transform3D(Basis.IDENTITY, Vector3(1, 0.1, 1))); var l2 := s.add_device("locker_large", Transform3D(Basis.IDENTITY, Vector3(3, 0.1, 1)))
	for id: String in bill: var left := l.inventory().add(id, bill[id]); T.check(l2.inventory().add(id, left) == 0, "room for the bill")
	k.set_control("build", true); T.check(k.call("busy") and l.inventory().count("steel_plate") + l2.inventory().count("steel_plate") == 0, "the yard takes it from the lockers"); var t := 0.0
	while k.call("busy") and t < 40.0: run_for(1.0); t += 1.0
	run_for(1.0); var board: Dictionary = k.call("board"); T.check(board.lines.size() == 6 and board.now == "Ready to launch", "six lines: %s" % board)
	k.set_control("launch", true); var b: SubBody = m.list()[0]; T.check(not b.clamped and not b.helm.state.started, "she leaves the yard dark"); b.helm.set_control("start", true); run_for(4.4); T.check(b.has_power(), "starts")
	k.set_control("haul", true); run_for(7.0); T.check(b.clamped, "comes back"); k.set_control("launch", true); T.check(b.has_power(), "and needs no second first start")

func designs() -> void:
	var k: Device = all(Sim.base, "sub_keel")[0]; k.set_control("haul", true); run_for(7.0); var b: SubBody = m.list()[0]; b.helm.set_control("name", "Test Otter")
	k.set_control("keep", true)
	if (Sets.capture(b.structure).parts as Array).is_empty(): T.check(not Sets.kept().has("Test Otter"), "nothing kept until the set builder is there"); print("    kept designs: Sets not there yet"); return
	T.check(Sets.kept().has("Test Otter"), "kept"); k.set_control("launch", true); b.structure.xform.origin += Vector3(60, 8, 0); b.global_place(); run_for(1.0)
	Game.creative = true; k.set_control("design", "Test Otter"); k.set_control("build", true); T.check(k.call("busy"), "the yard builds my design: " + k.status); var t := 0.0
	while k.call("busy") and t < 40.0: run_for(1.0); t += 1.0
	run_for(1.0); Game.creative = false; var c: Structure = k.call("hull"); var a := b.structure
	if c: T.check(c.panels.size() == a.panels.size() and c.devices.size() == a.devices.size() and c.lines.size() == a.lines.size(), "the same boat: %d/%d plates, %d/%d machines, %d/%d lines" % [c.panels.size(), a.panels.size(), c.devices.size(), a.devices.size(), c.lines.size(), a.lines.size()])
	T.check(k.status == "Ready to launch", "ready: " + k.status); k.set_control("forget", true)
	if Sets.kept().has("Test Otter"): Sets.forget("Test Otter")
	T.check(not Sets.kept().has("Test Otter"), "and forgotten")
