extends "res://tests/test_e2e_kit.gd"
## The first hour, part two: loads where tests/test_e2e_first_hour.gd stopped (turbine wired, ore smelted) and builds the player's
## first room the way the story asks: two cells off the pool end of the lander, the end window swapped for a pressure door, a hatch
## in the floor. Air from a surface buoy (its polymer salvaged from the supply boat's stores) blows the water out through the hatch,
## the door to the lander is opened, and the room is kept at sea pressure. Then oxygen and soda lime of the player's own, in it.
const SLOT := "e2e_hour_one"
const ROOM: Array[Vector3i] = [Vector3i(-1, 1, 0), Vector3i(-2, 1, 0)]

var room: Compartment

func run() -> void:
	if Game.read_save(SLOT).is_empty():
		T.check(false, "no save from tests/test_e2e_first_hour.gd: run it first"); return
	await boot(SLOT)
	if p == null: return
	T.check(objective() == "room", "after the turbine the story asks for a room (%s)" % objective())
	healthy("loading part one")
	await _salvage()
	await _room()
	await _drain()
	await _breathe()
	await _pressure()
	await _electrolyser()
	await _lime()
	print("  end of part two: %s; room %s" % [report(), _room_line()])
	await shut()

func _room_line() -> String:
	if room == null: return "none"
	return "%s %.0f kPa O2 %.1f N2 %.0f He %.0f CO2 %.2f H2 %.2f kPa, water %.2f m3, %.1f C" % [room.name, room.pressure(), room.partial(Defs.Gas.O2), room.partial(Defs.Gas.N2),
		room.partial(Defs.Gas.HE), room.partial(Defs.Gas.CO2), room.partial(Defs.Gas.H2), room.water, room.temp - 273.15]
func _room_now() -> Compartment: return s.cell_comp.get(ROOM[0])
func rw(c: Vector3i, local := Vector3.ZERO) -> Vector3: return cell_world(c, local)
## A point in the base's own frame (cells are 2.5 m; the lander's floor is at y 2.5, the new room's floor too).
func lw(local: Vector3) -> Vector3: return s.to_world(local)
const CORRIDOR := Vector3(2.8, 2.63, 1.0)         ## standing room in the lander's middle cell, next to the pool

## Lets the story's own half-second clock run alongside the simulation (some lessons wait for a state to last).
func story_time(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		Sim.running = false
		for i in 5: Sim.step(Defs.SIM_DT)
		st._physics_process(0.5); t += 0.5
		if int(t * 2.0) % 40 == 0: await get_tree().physics_frame
	Sim.running = true
	await frames(2)

## The middle of a door's leaf or a hatch's lid, wherever it has swung to: where a player looks to work it.
func _lid(k: Vector4i) -> Vector3:
	var q: Array = [g]
	while not q.is_empty():
		var n: Node = q.pop_back()
		if "leaf_body" in n and "key" in n and n.key == k and n.structure == s:
			var m: MeshInstance3D = (n.get("_leaves") as Array)[0]
			return m.global_transform * m.get_aabb().get_center()
		q.append_array(n.get_children())
	return s.to_world(Structure.face_center(k))

# ------------------------------------------------------------------------------------------------- salvage
## A surface buoy needs polymer; the supply boat's stores have three. Swim there, search the crate, swim back.
func _salvage() -> void:
	var sites := Game.sys("sites")
	var boat: Node = sites.site("supply_boat") if sites else null
	T.check(boat != null, "the supply boat is in the world")
	if boat == null: return
	var crate: Node = boat.loot.get("deck_crate")
	var home := rw(Vector3i(0, 0, 0), Vector3(0, -0.4, 0))
	var there: Vector3 = crate.global_position + Vector3(0, 1.2, 0)
	var swim := home.distance_to(there) / 2.5
	print("  supply boat at %.0f m depth, %.0f m from the lander: %.0f s each way" % [-boat.pos.y, Vector2(boat.pos.x, boat.pos.z).length(), swim])
	var suit: Suit = p.get("suit")
	await go_to(home); await sim(swim * 0.5)
	await go_to(there.lerp(home, 0.5)); await sim(swim * 0.5)
	await go_to(there + Vector3(0, 0, 1.2))
	await frames(20)
	var gas_there: float = suit.gas_minutes(p.get("medium"))
	await use(crate.global_position + Vector3(0, 0.35, 0))
	for id: String in ["polymer", "steel_plate", "copper_wire", "electronics", "mechanical_parts", "pipe", "glass", "soda_lime"]: take(crate.inv, id)
	T.check(pockets().count("polymer") >= 3, "three polymer from the supply boat's stores (%d)" % pockets().count("polymer"))
	await sim(swim)
	await go_to(rw(LANDER[1], Vector3(0, -1.12, 0)))
	print("  salvage dive: %.1f min of gas at the wreck, %.1f min left at home" % [gas_there, suit.gas_minutes(p.get("medium"))])
	T.check(suit.gas_minutes(p.get("medium")) > 4.0, "the trip to the supply boat leaves gas in the bottle")
	healthy("the salvage dive")

# ------------------------------------------------------------------------------------------------- the room
func _room() -> void:
	var steel0 := pockets().count("steel_plate")
	# in the water west of the lander's pool end, looking at its end window: whole-room mode, dragged out over two cells
	await go_to(lw(Vector3(-5.6, 2.2, 1.0)))
	b.select("panel", "hull")
	tick({"alt": true})
	var win := lw(Vector3(-0.05, 3.75, 1.25))
	look(win); await frames(2); look(win)
	tick()
	T.check(b.hint.get("valid", false) and b.hint.get("count", 0) == 5, "room mode offers one cell against the window: %s" % [b.hint])
	tick({"primary": true, "just": true})
	look(lw(Vector3(-3.75, 2.5, 1.25)))
	tick({"primary": true})
	T.check(b.hint.get("count", 0) == 9 and b.hint.get("valid", false), "dragged out to two cells: nine plates (%s)" % [b.hint])
	tick()
	b.cancel()
	await sim(0.5)
	room = _room_now()
	T.check(room != null and room.cells.size() == 2 and s.cell_comp.get(ROOM[1]) == room, "the two cells are one sealed room")
	T.check(room != null and room.flooded(), "a new room starts full of sea water")
	T.check(steel0 - pockets().count("steel_plate") == 18, "nine plates cost 18 steel (%d)" % (steel0 - pockets().count("steel_plate")))
	# the end window becomes a pressure door, from inside the lander's pool cell
	await go_to(lw(CORRIDOR))
	b.select("panel", "door")
	var inner := lw(Vector3(0.05, 3.75, 1.25))
	look(inner); await frames(2); look(inner)
	tick()
	T.check(b.hint.get("valid", false), "the window can be swapped for a door: %s" % [b.hint])
	click(); b.cancel(); await sim(0.5)
	var dk := Structure.face_key(LANDER[0], Vector3i(-1, 0, 0))
	T.check(s.panels.has(dk) and (s.panels[dk] as Panel3).type == "door", "a pressure door joins the room to the lander")
	# a hatch in the floor of the near cell, from below
	await go_to(rw(Vector3i(-1, 0, 0), Vector3(0.3, -0.6, 0.0)))
	b.select("panel", "hatch")
	var hk := Vector4i(-1, 0, 0, 1)
	look(s.to_world(Structure.face_center(hk))); await frames(2); look(s.to_world(Structure.face_center(hk)))
	tick()
	T.check(b.hint.get("valid", false), "a floor plate can be swapped for a hatch: %s" % [b.hint])
	click(); b.cancel(); await sim(0.5)
	T.check(s.panels.has(hk) and (s.panels[hk] as Panel3).type == "hatch", "the room has a hatch in its floor")
	room = _room_now()
	await advanced("room", "drain")
	healthy("building the room")

## Open the hatch from below, swim in, hang a vent, run power and a pipe from a surface buoy, and blow the water out.
func _drain() -> void:
	var hk := Vector4i(-1, 0, 0, 1)
	var n := await use(s.to_world(Structure.face_center(hk)))
	T.check((s.panels[hk] as Panel3).open, "the hatch opens from below (%s)" % [n])
	await frames(70)
	await go_to(rw(ROOM[1], Vector3(0.4, -0.3, 0.3)))
	T.check(p.get("medium").comp == room and p.get("medium").wet, "the diver is inside the flooded room")
	# active vent on the near cell's south wall
	var vent := await place("room_vent", rw(ROOM[0], Vector3(0.0, -0.4, -0.5)), rw(ROOM[0], Vector3(0.0, 0.0, 1.2)))
	if vent == null: return
	T.check(vent.room() == room, "the vent is in the new room")
	# power from the lander's circuit: the crank's port is just through the wall
	var crank := dev("crank")
	await lay("power", vent, 0, rw(ROOM[0], Vector3(0.0, -0.4, 0.2)), crank, 0, lw(CORRIDOR))
	T.check(vent.net(0) == dev("battery_small").net(0), "the vent is on the lander's circuit")
	# the buoy on the seabed west of the room, wired and piped
	var at := s.to_world(Vector3(-4.0, 0, 5.5)); at.y = WorldGen.height(at.x, at.z)
	var buoy := await place("snorkel_buoy", at + Vector3(0, 2.0, 4.0), at, 0, true)
	if buoy == null: return
	await lay("power", buoy, 0, s.to_world(buoy.xform * Vector3(0, 1.4, -1.8)), vent, 0, rw(ROOM[0], Vector3(0.0, -0.4, 0.2)))
	await lay("gas", buoy, 1, s.to_world(buoy.xform * Vector3(1.8, 1.2, 0.0)), vent, 1, rw(ROOM[0], Vector3(0.0, -0.4, 0.2)))
	T.check(buoy.net(1) == vent.net(1), "buoy air pipe reaches the vent")
	healthy("piping the buoy")
	# fill the room at sea pressure: the gas pushes the water out of the open hatch
	var sea := Ocean.pressure(s.to_world(Vector3(0, 2.5, 0)).y)
	vent.set_control("mode", "Fill room"); vent.set_control("target", ceilf(sea) + 4.0)
	var t := 0.0; var low := INF
	while t < 1500.0 and (room.flooded() or room.water > room.volume * 0.03):
		await sim(10.0); t += 10.0; low = minf(low, float(dev("battery_small").state.charge))
	print("  drained in %.0f s: %s; buoy %s, vent %s; battery never below %.0f kJ" % [t, _room_line(), buoy.status, vent.status, low / 1000.0])
	T.check(room.water < room.volume * 0.05, "the buoy's air drives the water out through the hatch in under 25 minutes (%.0f s)" % t)
	await advanced("drain", "breathe")
	# shut the hatch from inside and stop the vent: the room now sits at sea pressure on its own
	await go_to(lw(Vector3(-0.4, 2.63, 2.1)))
	var n2 := await use(_lid(hk))
	T.check(not (s.panels[hk] as Panel3).open, "hatch closed from inside (the crosshair is on %s)" % [n2])
	vent.set_control("mode", "Off")
	await sim(30.0)
	healthy("draining the room")

## Air at this depth is too rich in oxygen (21% of 3 bar). Opening the door to the lander mixes it with the lander's helium mix.
func _breathe() -> void:
	print("  room on air alone: %s" % _room_line())
	var dk := Structure.face_key(LANDER[0], Vector3i(-1, 0, 0))
	await go_to(lw(Vector3(-1.0, 2.63, 2.1)))
	await use(s.to_world(Structure.face_center(dk)) + Vector3(0, -0.3, 0))
	T.check((s.panels[dk] as Panel3).open, "the door to the lander opens")
	await sim(120.0)
	print("  two minutes after opening the door: %s; lander %s" % [_room_line(), report()])
	await advanced("breathe", "pressure")
	healthy("opening the door", [room])

## Left at sea pressure for a while, the room counts as the ambient choice.
func _pressure() -> void:
	await story_time(90.0)
	T.check(st.facts.get("choice", "") == "ambient", "the room left at sea pressure is the ambient choice (%s)" % st.facts.get("choice", ""))
	await advanced("pressure", "electrolyser")
	healthy("choosing ambient", [room])

# ------------------------------------------------------------------------------------------------- oxygen and lime
func _electrolyser() -> void:
	# against the far cell's north wall, facing into the room
	var e := await place("electrolyzer", lw(Vector3(-3.75, 2.63, 1.95)), lw(Vector3(-3.75, 2.52, 0.45)), 0, false, true)
	if e == null: return
	await frames(150)                                # its parts go in one after another
	T.check(e.finished(), "holding the button builds the electrolyser whole")
	T.check(e.room() == room, "the electrolyser stands in the new room")
	await lay("power", e, 0, lw(Vector3(-3.75, 2.63, 1.4)), dev("crank"), 0, lw(CORRIDOR))
	# hydrogen: an overboard vent on the room's west wall, open sea behind it
	var sv := await place("sea_vent", lw(Vector3(-3.9, 2.63, 1.4)), lw(Vector3(-5.0, 3.5, 1.3)))
	if sv: await lay("gas", e, 2, lw(Vector3(-3.75, 2.63, 1.4)), sv, 0, lw(Vector3(-3.9, 2.63, 1.4)))
	# oxygen: into the lander's tank
	var tank := dev("tank_gas")
	await lay("gas", e, 1, lw(Vector3(-3.75, 2.63, 1.4)), tank, 0, lw(Vector3(5.3, 2.63, 1.4)))
	T.check(e.net(1) == tank.net(0), "the oxygen outlet feeds the lander's tank")
	T.check(sv != null and e.net(2) == sv.net(0), "the hydrogen outlet goes to the overboard vent")
	var o0 := tank.net(0).mix.n[Defs.Gas.O2]
	await story_time(30.0)
	await sim(300.0)
	print("  electrolyser: %s, %.2f mol/min O2; tank %.0f -> %.0f mol O2; hydrogen vent %s; %s" % [e.status, e.o2_rate * 60.0, o0, tank.net(0).mix.n[Defs.Gas.O2], sv.status if sv else "-", report()])
	T.check(e.active and not e.leaking, "electrolyser runs with both outlets piped (%s)" % e.status)
	T.check(tank.net(0).mix.n[Defs.Gas.O2] > o0, "the lander's oxygen tank fills")
	T.check(room.partial(Defs.Gas.H2) < 0.5, "no hydrogen in the room (%.2f kPa)" % room.partial(Defs.Gas.H2))
	await advanced("electrolyser", "lime")
	healthy("making oxygen", [room])

func _lime() -> void:
	# along the far cell's south wall, across from the electrolyser; placed from the near cell, as the aisle is narrow
	var bench := await place("chem_bench", lw(Vector3(-1.6, 2.63, 1.25)), lw(Vector3(-3.75, 3.0, 2.49)))
	if bench == null: return
	await lay("power", bench, 0, lw(Vector3(-3.75, 2.63, 1.05)), dev("crank"), 0, lw(CORRIDOR))
	T.check(bench.start("soda_lime", pockets(), 1), "the bench takes two coral lime")
	await sim(15.0)
	take_all(bench.inventory())
	T.check(pockets().count("soda_lime") >= 1, "a soda lime cartridge of the player's own")
	await advanced("lime", "")
	await sim(600.0)
	print("  ten minutes on: %s; room %s" % [report(), _room_line()])
	healthy("ten minutes after the first hour", [room])
