extends "res://tests/test_e2e_first_room.gd"
## The first hour, the other answer: the same room as tests/test_e2e_first_room.gd (loaded from the same save), but instead of
## opening it to the lander it is pumped down to one atmosphere: an overboard vent teed into the active vent's pipe, the vent on
## Empty room, the diver back in the lander with the door shut. The story must read that as the one-atmosphere choice.

func run() -> void:
	if Game.read_save(SLOT).is_empty():
		T.check(false, "no save from tests/test_e2e_first_hour.gd: run it first"); return
	await boot(SLOT)
	if p == null: return
	healthy("loading part one")
	await _salvage()
	await _room()
	await _drain()
	await _pump_down()
	print("  end: %s; room %s" % [report(), _room_line()])
	await shut()

func _pump_down() -> void:
	var vent: Device = null
	for d: Device in s.devices.values(): if d.def_id == "room_vent" and d.room() == room: vent = d
	var buoy := dev("snorkel_buoy")
	T.check(vent != null and buoy != null, "the room's vent and the buoy are there")
	if vent == null or buoy == null: return
	# an overboard vent on the near cell's north wall, piped into the vent's port: what the vent pulls out of the room goes to sea
	var sv := await place("sea_vent", lw(Vector3(-1.25, 2.63, 1.6)), lw(Vector3(-1.25, 3.6, 0.0)))
	if sv == null: return
	await lay("gas", vent, 1, lw(Vector3(-1.25, 2.63, 1.6)), sv, 0, lw(Vector3(-1.25, 2.63, 1.6)))
	T.check(vent.net(1) == sv.net(0), "the overboard vent shares the vent's pipe")
	buoy.set_control("target", 100.0)                        # no more air from the surface
	vent.set_control("mode", "Empty room")
	# out through the door into the lander, and shut it behind
	var dk := Structure.face_key(LANDER[0], Vector3i(-1, 0, 0))
	await go_to(lw(Vector3(-1.0, 2.63, 2.1)))
	await use(_lid(dk))
	T.check((s.panels[dk] as Panel3).open, "the door opens from the room")
	await go_to(lw(CORRIDOR))
	await use(_lid(dk))
	T.check(not (s.panels[dk] as Panel3).open, "the door shuts from the lander side")
	# in two stages with a pause at 2 bar, the way a careful player takes it: the pause must not count as leaving it at sea pressure
	vent.set_control("floor", 200.0)
	var t := 0.0; var first_ok := -1.0
	while t < 900.0 and room.pressure() > 205.0:
		await story_time(5.0); t += 5.0
		if first_ok < 0.0 and st.facts.has("breathable"): first_ok = t
	await story_time(120.0); t += 120.0
	T.check(st.facts.get("choice", "") == "", "two minutes at 2 bar is not yet a choice (%s)" % st.facts.get("choice", ""))
	vent.set_control("floor", 101.0)
	while t < 1200.0 and room.pressure() > 105.0:
		await story_time(5.0); t += 5.0
	print("  pumped down in %.0f s (breathable from %.0f s): %s; vent %s" % [t, first_ok, _room_line(), vent.status])
	await story_time(5.0)
	T.check(room.pressure() < 110.0, "the room is down to one atmosphere (%.0f kPa)" % room.pressure())
	T.check(st.facts.get("choice", "") == "one", "pumping the room down is the one-atmosphere choice (%s)" % st.facts.get("choice", ""))
	await advanced("pressure", "bends")
	var worst := 1.0
	for k: Vector4i in s.panels: worst = minf(worst, (s.panels[k] as Panel3).hp)
	T.check(worst > 0.99, "every plate holds the sea off a one-atmosphere room (worst %.2f)" % worst)
	await sim(120.0)
	T.check(room.pressure() < 110.0 and room.water < 1.0 and not room.flooded(), "the room stays dry at one atmosphere (%.0f kPa, %.2f m3)" % [room.pressure(), room.water])
	healthy("pumped down", [room])
