extends "res://tests/test_e2e_kit.gd"
## The first hour, part one: a fresh standard game played from the air monitor to a turbine wired to the lander battery.
## Every step is done the way a player does it and must tick the story off; after every step the whole simulation must be sane.
## Leaves its game in the save slot SLOT for tests/test_e2e_first_room.gd and tests/test_e2e_one_atm.gd (run this one first).
const SLOT := "e2e_hour_one"
## What the whole first hour (this file and the next) costs in ore, worked out from data/devices and data/recipes:
## steel ~41, wire ~60, glass 3, electronics 3, mechanical parts 8; less what the lander's locker holds.
const ORE := {"ore_iron": 38, "ore_copper": 12, "quartz_sand": 4, "coral_lime": 2}

var _dive_s := 0.0                                ## seconds spent in the water
var _gas_low := 1e9                               ## lowest minutes of gas left seen on a dive

func run() -> void:
	DirAccess.remove_absolute(Game.save_path(SLOT))
	await boot()
	T.check(objective() == "gauge", "a new game starts on reading the air (%s)" % objective())
	healthy("waking up")
	lap("booted")
	await _gauge()
	await _feed()
	await _helmet()
	await _dive()
	lap("dived")
	await _ore()
	lap("cut the first ore")
	await _mine_the_rest()
	lap("mined")
	await _smelt()
	await _stow()
	await _turbine()
	lap("turbine")
	await _wire()
	lap("wired")
	await _smelt_the_rest()
	lap("smelted")
	print("  end of part one: %s; %.0f s in the water, gas never below %.1f min" % [report(), _dive_s, _gas_low])
	T.check(Game.save_game(SLOT), "the game saves for part two")
	await shut()

# ------------------------------------------------------------------------------------------------- lessons
func _gauge() -> void:
	var mon := dev("wall_monitor")
	await use(s.to_world(mon.xform * Vector3(0, 0, 0.08)))
	await advanced("gauge", "air")
	healthy("reading the air")

## The oxygen feed by the pool: open its window and read how it is set.
func _feed() -> void:
	var vent := dev("room_vent")
	T.check(vent.settings.mode == "Hold oxygen" and is_equal_approx(float(vent.settings.o2_target), 35.0), "the feed holds oxygen at 35 kPa (%s)" % [vent.settings])
	await go_to(s.to_world(Vector3(2.8, 2.63, 1.0)))
	var n := await use(s.to_world(vent.xform * Vector3(0, 0, 0.12)))
	T.check(n != null and "device" in n and n.device == vent, "the crosshair finds the oxygen feed from the living cell (%s)" % [n])
	await advanced("air", "helmet")

func _helmet() -> void:
	p.toggle_helmet()
	T.check((p.get("suit") as Suit).helmet, "helmet is on")
	await advanced("helmet", "dive")

## Down through the moon pool and out under the lander.
func _dive() -> void:
	await go_to(cell_world(LANDER[0], Vector3(0, -0.4, 0)))
	for i in 120:
		await get_tree().physics_frame
		if p.get("medium").wet: break
	T.check(p.get("medium").wet, "stepping over the pool drops the diver into the water")
	await go_to(cell_world(Vector3i(0, 0, 0), Vector3(0, -0.4, 0)))
	T.check(p.get("medium").wet and p.get("medium").comp == null, "through the pool and into the sea")
	await frames(260)
	_dive_s += 4.5
	await advanced("dive", "ore")
	healthy("the first dive")

## The cutter on the nearest copper outcrop, held down like a player holds the mouse button.
func _ore() -> void:
	var rf := Game.sys("resources")
	var near := {}
	for id: String in ORE: near[id] = rf.outcrops(Vector3(0, -24, 0), 70.0, id).size()
	print("  outcrops within 70 m of the lander: %s" % [near])
	for id: String in ORE: T.check(int(near[id]) >= 2, "at least two %s outcrops within 70 m of the lander (%d)" % [id, near[id]])
	var e: Dictionary = rf.nearest(p.global_position, 60.0, "ore_copper")
	T.check(not e.is_empty() and e.get("node") != null, "copper ore within 60 m of the lander")
	if e.is_empty() or e.node == null: return
	var at: Vector3 = e.pos; var from := at + (Vector3(p.global_position.x, at.y, p.global_position.z) - at).normalized() * 1.7 + Vector3(0, 0.4, 0)
	_dive_s += from.distance_to(p.global_position) / 2.5
	await go_to(from)
	for i in 8: if pockets().slots[i].get("id", "") == "cutter": p.select_slot(i)
	look(at + Vector3(0, 0.25, 0)); await frames(30)
	var had := pockets().count("ore_copper")
	Input.action_press("primary")
	for i in 600:
		look(at + Vector3(0, 0.25, 0))
		await get_tree().physics_frame
		if pockets().count("ore_copper") > had: break
	Input.action_release("primary")
	_dive_s += 5.0
	T.check(pockets().count("ore_copper") > had, "the cutter cuts copper ore out of the rock (%d)" % pockets().count("ore_copper"))
	await advanced("ore", "smelt")
	healthy("cutting ore")

## The rest of the first hour's ore, outcrop by outcrop: each cut takes the time a power 1 cutter takes, the swim between them
## the time a diver takes, and the gas comes out of the bottle. Back to the lander to refill when it runs low.
func _mine_the_rest() -> void:
	var rf := Game.sys("resources")
	var home := cell_world(Vector3i(0, 0, 0), Vector3(0, -0.4, 0))
	var want := ORE.duplicate()
	for id: String in want: want[id] = int(want[id]) - pockets().count(id)
	var trips := 0; var outcrops := 0
	while trips < 6:
		var left := 0
		for id: String in want: left += maxi(0, int(want[id]))
		if left <= 0: break
		trips += 1
		while true:
			var suit: Suit = p.get("suit")
			var gas: float = suit.gas_minutes(p.get("medium"))
			_gas_low = minf(_gas_low, gas)
			if gas < 9.0: break                    # turn back with a third left
			var best := {}; var bd := INF
			for id: String in want:
				if int(want[id]) <= 0: continue
				for o: Dictionary in rf.outcrops(p.global_position, 90.0, id):
					var d: float = p.global_position.distance_to(o.pos) + home.distance_to(o.pos) * 0.3
					if o.node != null and Vector2(o.pos.x, o.pos.z).length() < 90.0 and d < bd: bd = d; best = o
			if best.is_empty(): break
			var at: Vector3 = best.pos
			var swim := p.global_position.distance_to(at) / 2.5
			_dive_s += swim; await sim(swim)
			await go_to(at + Vector3(1.6, 0.5, 0.0))
			var node: Node = best.node
			var hard: float = node.DEF[node.item].hard
			var pieces: int = mini(int(node.left), int(want[node.item]) + 2)
			var secs := hard * pieces / 0.95
			_dive_s += secs; await sim(secs)
			var got: Dictionary = node.mine(hard * pieces + 0.001)
			for id: String in got:
				p.give(id, int(got[id])); want[id] = int(want[id]) - int(got[id])
			outcrops += 1
			left = 0
			for id: String in want: left += maxi(0, int(want[id]))
			if left <= 0: break
		var back := p.global_position.distance_to(home) / 2.5
		_dive_s += back; await sim(back)
		await go_to(cell_world(LANDER[1], Vector3(0, -1.0, 0.0)))
		_gas_low = minf(_gas_low, (p.get("suit") as Suit).gas_minutes(p.get("medium")))
		await _refill()
		healthy("mining trip %d" % trips)
	var short := []
	for id: String in want: if int(want[id]) > 0: short.append("%d %s" % [want[id], id])
	print("  mined %d outcrops in %d trips: %s; %.0f s in the water, gas never below %.1f min" % [outcrops, trips, short, _dive_s, _gas_low])
	T.check(short.is_empty(), "enough ore near the lander for the first hour (short: %s)" % [short])
	T.check(_gas_low > 2.0, "no dive ran the bottle dry (lowest %.1f min)" % _gas_low)

## Fills the worn cylinder at the lander's bottle station.
func _refill() -> void:
	var filler := dev("bottle_filler")
	var suit: Suit = p.get("suit")
	var slot: Dictionary = suit.gear.get(suit.active_tank, {})
	if slot.is_empty(): return
	var before := suit.minutes_at(Ocean.pressure(s.to_world(Vector3(0, 0, 0)).y))
	await go_to(cell_world(LANDER[2], Vector3(-0.7, -1.0, 0.0)))
	filler.on_use(p, "alt_interact")
	T.check(not filler.bottle.is_empty(), "the bottle station takes the cylinder")
	var t := 0.0
	while t < 600.0 and suit.minutes_at(Ocean.pressure(s.to_world(Vector3(0, 0, 0)).y)) < 24.0:
		await sim(10.0); t += 10.0
	if not filler.bottle.is_empty(): filler.on_use(p, "alt_interact")
	var after := suit.minutes_at(Ocean.pressure(s.to_world(Vector3(0, 0, 0)).y))
	print("    refill: %.1f -> %.1f min of gas at the lander's depth in %.0f s (%s)" % [before, after, t, filler.status])
	T.check(after > 20.0, "the bottle station refills the cylinder (%.1f min)" % after)

# ------------------------------------------------------------------------------------------------- making things
func _smelt() -> void:
	var smelter := dev("smelter")
	T.check(smelter.recipes().has("copper_wire"), "the smelter makes copper wire")
	await go_to(cell_world(LANDER[2], Vector3(-0.8, -1.12, 0.0)))
	var bat := dev("battery_small"); var j0: float = bat.state.charge
	T.check(smelter.start("copper_wire", pockets(), 2), "smelter takes two copper ore")
	await sim(12.0)
	T.check(smelter.queue.is_empty() and smelter.inventory().count("copper_wire") >= 8, "eight wire in the tray (%d, %s)" % [smelter.inventory().count("copper_wire"), smelter.status])
	take_all(smelter.inventory())
	print("  smelting 2 ore took %.0f kJ out of the battery" % ((j0 - float(bat.state.charge)) / 1000.0))
	await advanced("smelt", "stow")
	healthy("the first smelt")

## One key on the locker empties the pockets outside the hotbar; then what the next steps want comes out again.
func _stow() -> void:
	var locker := dev("locker")
	var before: Array = []
	for i in Stores.FIRST_SLOT: before.append(pockets().slots[i].duplicate())
	await go_to(cell_world(LANDER[1], Vector3(-0.6, -1.12, 0.25)))
	var n := await use(s.to_world(locker.xform * Vector3(0, 1.0, 0.28)), "alt_interact")
	T.check(n != null and "device" in n and n.device == locker, "the crosshair finds locker 04 (%s)" % [n])
	for i in Stores.FIRST_SLOT: T.check(pockets().slots[i] == before[i], "the hotbar is left alone (slot %d)" % i)
	await advanced("stow", "frame")
	for id: String in ["ore_iron", "ore_copper", "quartz_sand", "coral_lime", "copper_wire", "soda_lime"]: take(locker.inventory(), id)
	healthy("putting things away")

## The first machine built by hand, all of it with the keys: the frame, the rotor and motor from locker 04, one weld.
func _turbine() -> void:
	var locker := dev("locker")
	for id: String in ["steel_plate", "copper_wire", "mechanical_parts", "pipe", "electronics", "glass", "part_rotor", "part_motor"]: take(locker.inventory(), id)
	var cost := Assembly.frame_cost("turbine_small")
	T.check(pockets().has_all(cost), "pockets hold a turbine frame's worth: %s" % [cost])
	# north of the lander on the flat, its back (the cable port) towards the lander
	var spot := Vector3(4.25, WorldGen.height(4.25, -8.0), -8.0)
	var t: Device = await place("turbine_small", spot + Vector3(0, 2.2, -4.5), spot, 0, true)
	if t == null: return
	T.check(not t.finished(), "a click puts down a frame, not a turbine")
	await advanced("frame", "fit")
	await go_to(t.world_pos() + Vector3(0, 1.6, -2.2))
	var middle := s.to_world(t.xform * Assembly.middle(t.def))
	for i in 2:
		var had := Assembly.missing(t).size()
		print("    fit text: %s (in hand: %s)" % [st.current.get("text", ""), p.held().get("id", "")])
		await _press(middle, func() -> bool: return Assembly.missing(t).size() < had, 240)
		T.check(Assembly.missing(t).size() < had, "a part goes in with a click (%s in hand, %s missing)" % [p.held().get("id", ""), Assembly.missing(t)])
		await frames(40)
	await advanced("fit", "spin")
	print("    weld text: %s (in hand: %s)" % [st.current.get("text", ""), p.held().get("id", "")])
	await _press(middle, func() -> bool: return t.finished(), 600)
	T.check(t.finished(), "the welder closes the casing (%.0f%%, %s in hand)" % [t.weld * 100.0, p.held().get("id", "")])
	await advanced("spin", "wire")
	await sim(20.0)
	print("  turbine: %s, %.2f m/s, %.0f W (%s)" % [t.status, t.speed, t.supply(0), (t.readouts()[3] as Dictionary).value])
	healthy("building the turbine")

## Looks at `at` and holds the primary button until `done`, as a player does.
func _press(at: Vector3, done: Callable, max_frames: int) -> void:
	look(at); await frames(20)
	Input.action_press("primary")
	for i in max_frames:
		look(at)
		await get_tree().physics_frame
		if done.call(): break
	Input.action_release("primary")
	await frames(3)

func _wire() -> void:
	var t := dev("turbine_small"); var bat := dev("battery_small")
	if t == null: T.check(false, "no turbine to wire"); return
	var tp := port_at(t, 0); var bp := port_at(bat, 0)
	var l := await lay("power", t, 0, tp + Vector3(0, 1.0, 1.8), bat, 0, cell_world(LANDER[1], Vector3(0.3, -1.15, 0.5)))
	if l == null: return
	await sim(1.0)
	T.check(t.net(0) != null and t.net(0) == bat.net(0), "turbine and battery share a circuit")
	var j0: float = bat.state.charge
	var made := 0.0
	for i in 70: await sim(10.0); made += t.supply(0) * 10.0
	print("  wired: cable %.1f m; in 700 s (a tide) the turbine made %.0f kJ, the battery went %.0f -> %.0f kJ" % [l.length, made / 1000.0, j0 / 1000.0, float(bat.state.charge) / 1000.0])
	T.check(made / 700.0 > 400.0, "a turbine on the flat makes more than 400 W over a tide (%.0f W)" % (made / 700.0))
	T.check(float(bat.state.charge) > j0, "the battery charges")
	await advanced("wire", "")
	healthy("wiring the turbine")

## The rest of the ore into plate, wire and glass in batches that the battery can carry, with the turbine charging in between.
func _smelt_the_rest() -> void:
	var smelter := dev("smelter"); var fab := dev("fabricator"); var bat := dev("battery_small")
	await go_to(cell_world(LANDER[2], Vector3(-0.8, -1.12, 0.0)))
	var plan := [["steel_plate", pockets().count("ore_iron") / 2], ["copper_wire", pockets().count("ore_copper")], ["glass", 1]]
	var low := INF
	for job: Array in plan:
		var left: int = job[1]
		while left > 0:
			if float(bat.state.charge) < 150000.0:
				var w := 0.0
				while float(bat.state.charge) < 300000.0 and w < 900.0: await sim(20.0); w += 20.0
			var n := mini(left, 4)
			T.check(smelter.start(job[0], pockets(), n), "smelter takes %d x %s" % [n, job[0]])
			var t := 0.0
			while not smelter.queue.is_empty() and t < 120.0: await sim(2.0); t += 2.0; low = minf(low, float(bat.state.charge))
			take_all(smelter.inventory()); left -= n
	print("  smelted everything; battery never below %.0f kJ; pockets: steel %d, wire %d, glass %d" % [low / 1000.0, pockets().count("steel_plate"), pockets().count("copper_wire"), pockets().count("glass")])
	T.check(low > 20000.0, "smelting in batches never empties the battery (%.0f kJ)" % (low / 1000.0))
	# parts at the fabricator: mechanical parts, pipe, electronics
	await go_to(cell_world(LANDER[1], Vector3(0.0, -1.12, -0.3)))
	for job: Array in [["mechanical_parts", 4], ["pipe", 3], ["electronics", 1]]:
		T.check(fab.start(job[0], pockets(), job[1]), "fabricator takes %d x %s (%s)" % [job[1], job[0], fab.missing(job[0], pockets(), job[1])])
	var t2 := 0.0
	while not fab.queue.is_empty() and t2 < 300.0: await sim(4.0); t2 += 4.0
	take_all(fab.inventory())
	print("  after the fabricator: %s" % _stock())
	healthy("smelting the rest")

func _stock() -> String:
	var out := []
	for id: String in ["steel_plate", "copper_wire", "mechanical_parts", "electronics", "pipe", "glass", "coral_lime", "quartz_sand", "soda_lime"]: out.append("%s %d" % [id, pockets().count(id)])
	return ", ".join(out)
