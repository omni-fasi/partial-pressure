extends Node3D
## The drifter, the night bloom and the whale (world/encounters): the same seed gives the same days, nothing lies in rock or a
## room, the crate can be caught once and pays, the whale is fauna's drover on its road, and it all survives a save.
var T
var sys := {}
const E := preload("res://world/encounters/encounters.gd")
const SEEDS := [1337, 7, 4242, 90210, 555001, 31, 88, 2026, 31415, 777777, 12, 640]

class Hand extends Node3D:
	var got := {}
	func give(id: String, n := 1, _meta := {}) -> int: got[id] = int(got.get(id, 0)) + n; return 0

func run() -> void:
	Game.world = self; Game.creative = false
	_schedule()
	await _run_day()
	Game.world = null

func _schedule() -> void:
	for seed_: int in SEEDS:
		WorldGen.setup(seed_)
		var days := 0; var whales: Array = []; var blooms := 0; var tapes := 0; var clear := true; var near := true; var same := true
		for day in range(1, 21):
			var d := E.drifter_plan(seed_, day)
			same = same and d == E.drifter_plan(seed_, day)
			if not d.is_empty():
				days += 1; tapes += int(d.tape)
				var close := INF
				var t: float = d.t0
				while t <= float(d.t1):
					var p := E.drifter_at(d, t)
					if clear and not (p.y > WorldGen.height(p.x, p.z) + 1.0 and p.y < -6.0): print("    drifter day ", day, " at ", p, " ground ", WorldGen.height(p.x, p.z))
					clear = clear and p.y > WorldGen.height(p.x, p.z) + 1.0 and p.y < -6.0
					close = minf(close, Vector2(p.x, p.z).length()); t += 4.0
				near = near and close < 150.0
			var b := E.bloom_plan(seed_, day)
			if not b.is_empty():
				blooms += 1
				var c: Vector3 = b.center
				near = near and Vector2(c.x, c.z).length() < 200.0 and float(b.length) >= 80.0 and float(b.length) <= 150.0
				if clear and c.y <= WorldGen.height(c.x, c.z) + 1.0: print("    bloom day ", day, " at ", c, " ground ", WorldGen.height(c.x, c.z))
				clear = clear and c.y > WorldGen.height(c.x, c.z) + 1.0
			if E.whale_day(seed_, day): whales.append(day)
		var road := E.whale_road(seed_)
		var deep := true
		var s := 0.0
		while s <= float(road.length):
			var p: Vector3 = road.from + road.dir * s
			deep = deep and WorldGen.height(p.x, p.z) < -(float(road.depth) + 8.0); s += 20.0
		var gaps := true
		for i in range(1, whales.size()): gaps = gaps and int(whales[i]) - int(whales[i - 1]) in [2, 3]
		print("  %7d: drifters %d of 20 days (%d with a tape), blooms %d, whale days %s, road z %.0f at %.0f m" % [seed_, days, tapes, blooms, whales.slice(0, 5), (road.from as Vector3).z, road.depth])
		T.check(same and days >= 18, "seed %d: a crate nearly every day, the same one each time (%d)" % [seed_, days])
		T.check(clear, "seed %d: nothing in the rock or out of the water" % seed_)
		T.check(near, "seed %d: all within reach of the lander" % seed_)
		T.check(blooms == 10, "seed %d: a bloom every second night (%d)" % [seed_, blooms])
		T.check(whales.size() >= 6 and int(whales[0]) <= 2 and gaps, "seed %d: the whale every second or third day" % seed_)
		T.check(deep and road.depth >= 40.0 and road.depth <= 80.0 and absf((road.from as Vector3).z) < 700.0, "seed %d: its road is deep water and not far off (z %.0f)" % [seed_, (road.from as Vector3).z])
	T.check(E.drifter_plan(1337, 3) != E.drifter_plan(7, 3), "another seed, another day")

func _run_day() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	var fauna: Node3D = load("res://world/fauna.gd").new(); sys["fauna"] = fauna; add_child(fauna)
	var sites: Node3D = load("res://world/sites.gd").new(); sys["sites"] = sites; add_child(sites)
	var enc: Node3D = E.new(); sys["encounters"] = enc; add_child(enc); enc.set_process(false)
	var cam := Camera3D.new(); add_child(cam); cam.make_current()
	# the crate
	var d := E.drifter_plan(1337, 1)
	Sim.time = float(d.t0) - 5.0; enc.tick(); T.check(enc.drifter == null, "nothing before its hour")
	Sim.time = float(d.t0) + 100.0; enc.tick(); await get_tree().process_frame
	T.check(enc.drifter != null and enc.list().size() >= 1, "the crate is about")
	if enc.drifter == null: return
	var info: Dictionary = enc.drifter.interact_info(null)
	T.check(info.actions[0].text == "Open it" and enc.drifter.has_method("scan_info"), "it can be opened and scanned")
	var at: Vector3 = enc.drifter.global_position
	Sim.time += 60.0; enc._move_drifter()
	T.check(enc.drifter.global_position.distance_to(at) > 8.0, "the tide carries it (%.0f m in a minute)" % enc.drifter.global_position.distance_to(at))
	var hand := Hand.new(); add_child(hand)
	enc.drifter.interact(hand, "interact")
	T.check(not hand.got.is_empty() and enc.drifter == null and hand.got.has("data_tape") == bool(d.tape), "catching it pays: %s" % str(hand.got))
	enc.tick(); T.check(enc.drifter == null, "once a day")
	var save := {}; enc._save(save)
	enc.caught.clear(); enc._load(bytes_to_var(var_to_bytes(save))); enc.tick()
	T.check(enc.caught.has(1) and enc.drifter == null, "and a load does not bring it back")
	# the bloom
	var bd := 1
	while E.bloom_plan(1337, bd).is_empty(): bd += 1
	var b := E.bloom_plan(1337, bd)
	Sim.time = float(b.t0) + 200.0; enc.tick(); await get_tree().process_frame
	T.check(enc.bloom != null and enc.bloom.mm.visible_instance_count > 800 and enc.bloom.mm.instance_count < 2000, "the bloom is out at night (%d specks)" % (enc.bloom.mm.visible_instance_count if enc.bloom else 0))
	T.check(Game.sun() < 0.15, "and it is dark then")
	var heard: Array = []
	var on_disc := func(id: String) -> void: heard.append(id)
	Events.discovered.connect(on_disc)
	Events.scanned.emit("bloom"); Events.scanned.emit("bloom")
	T.check(heard.count("log:enc_bloom") == 1, "scanning it writes one journal entry")
	Sim.time = float(b.t1) + 1.0; enc.tick(); await get_tree().process_frame
	T.check(enc.bloom == null, "gone by morning")
	# the whale
	var wd := 1
	while not E.whale_day(1337, wd): wd += 1
	var p := E.whale_pass(1337, wd); var road := E.whale_road(1337)
	cam.global_position = (road.from as Vector3) + (road.dir as Vector3) * 200.0 + Vector3(0, 10, -30)
	fauna.eye = cam.global_position
	Sim.time = float(p.t0) + 40.0; enc.tick()
	T.check(enc.whale != null and enc.whale.creature_id == "drover" and fauna.count_of("drover") == 1, "the whale is the drover, on its road")
	if enc.whale:
		var w: Node3D = enc.whale; var from := w.global_position
		for i in 300:
			Sim.time += 0.1; w.tick(0.1)
			if i % 5 == 0: enc.tick()
		T.check(w.global_position.distance_to(from) > 40.0 and absf(w.global_position.y - (road.from as Vector3).y) < 12.0 and not w.leaving, "swimming it at its depth (%.0f m down, %.0f m on)" % [-w.global_position.y, w.global_position.distance_to(from)])
		Events.scanned.emit("drover")
		T.check(heard.count("log:enc_whale") == 1, "scanning it writes its entry")
		# a base has been built across its road since: over it, not through it
		var s := Sim.add_structure("base", "Across", Transform3D(Basis.IDENTITY, w.global_position + (road.dir as Vector3) * 90.0 - Vector3(3, 3, 3)))
		var size := Vector3i(3, 3, 3)
		for x in size.x: for y in size.y: for z in size.z: for side: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var n := Vector3i(x, y, z) + side
			if n.x < 0 or n.y < 0 or n.z < 0 or n.x >= size.x or n.y >= size.y or n.z >= size.z: s.set_panel(Structure.face_key(Vector3i(x, y, z), side), "hull_syn")
		s.rebuild_compartments(); fauna._slow(); var ball: Vector4 = fauna.hull_ball(s); var gap := 1e9
		for i in 700:
			Sim.time += 0.1; w.tick(0.1)
			if i % 5 == 0: enc.tick()
			if Vector2(w.global_position.x - ball.x, w.global_position.z - ball.z).length() < ball.w + 6.0: gap = minf(gap, w.global_position.y - ball.y - ball.w)
		T.check(not s.cell_comp.is_empty() and gap < 1e8 and gap > 2.0, "it goes over a base on its road (%.1f m clear)" % gap)
		Sim.remove_structure(s); fauna._slow()
		Sim.time = float(p.t1) + 1.0; enc.tick()
		T.check(enc.whale == null and w.leaving, "and it goes on its way")
	Events.discovered.disconnect(on_disc)
	T.check(float(fauna._next.drover) > Sim.time + 100.0, "no second whale wanders in")
