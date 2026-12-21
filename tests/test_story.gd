extends Node
## The lander, the sites, the hazards and the story: what the player meets in the first half hour and at the end.
var T
const Starter := preload("res://main/starter_base.gd")
const SiteProps := preload("res://world/sites/props.gd")

class FakeWorld extends Node3D:
	var sys := {}

func run() -> void:
	_other_seeds()
	Game.seed_ = 1337; WorldGen.setup(1337); Game.difficulty = "standard"; Game.creative = false; Game.flags = {}
	_starter()
	var fw := FakeWorld.new(); add_child(fw); Game.world = fw
	await _sites(fw)
	_hazards(fw)
	await _story(fw)
	Game.world = null; fw.queue_free()
	await get_tree().process_frame
	await _in_game()

## Every world gets the same places on level ground, in depth order down the canyon.
func _other_seeds() -> void:
	for sd in [7, 90210]:
		WorldGen.setup(sd); var last := 0.0; var worst := ""
		for id: String in ["container", "supply_boat", "lark", "junction", "bell", "rig", "bones", "wren", "post", "kestrel"]:
			var site: Node3D = load("res://world/sites/%s.gd" % id).new(); site.setup(); site.locate()
			var rough: float = site.rough(site.pos.x, site.pos.z, site.pos.y, minf(7.0, site.radius * 0.55))
			if rough > 4.5: worst += " %s %.1f m" % [id, rough]
			if -site.pos.y < last - 25.0: T.check(false, "seed %d: %s at %.0f m is shallower than the one before" % [sd, id, -site.pos.y])
			last = -site.pos.y; site.free()
		T.check(worst == "", "seed %d: sites on level ground%s" % [sd, worst])

# ---- the lander -----------------------------------------------------------------------------------------------------------
func _starter() -> void:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base)
	var s := Sim.base; var room: Compartment = s.cell_comp.get(Starter.CELLS[0])
	T.check(room != null and room.cells.size() == 3, "lander is one room of three cells")
	var sea := Ocean.pressure(s.to_world(Vector3(0, Defs.CELL, 0)).y)
	T.near(room.pressure(), sea, 1.0, "lander pressure matches the sea at the pool")
	T.near(room.partial(Defs.Gas.O2), 35.0, 0.5, "starter oxygen")
	T.check(room.partial(Defs.Gas.N2) < 200.0 and room.partial(Defs.Gas.N2) > 150.0, "starter nitrogen below narcotic (%.0f kPa)" % room.partial(Defs.Gas.N2))
	T.check(room.partial(Defs.Gas.HE) > 60.0, "the rest is helium (%.0f kPa)" % room.partial(Defs.Gas.HE))
	T.check(s.devices.size() == 13, "13 machines (%d)" % s.devices.size())
	var unwired := []
	for d: Device in s.devices.values():
		for i in d.ports().size(): if (d.net(i) == null or d.net(i).lines.is_empty()) and not (d.def_id == "wall_monitor" and i == 1): unwired.append("%s:%d" % [d.def_id, i])
	T.check(unwired.is_empty(), "every port is connected %s" % str(unwired))
	var spawn := s.to_local(Starter.spawn_point() + Vector3.UP * 0.5)
	T.check(s.comp_at_local(spawn) == room, "spawn point is inside the lander")
	T.check(Starter.spawn_transform().origin.is_equal_approx(Starter.spawn_point()), "spawn transform matches")
	var bat: Device; var tank: Device
	for d: Device in s.devices.values():
		if d.def_id == "battery_small": bat = d
		if d.def_id == "tank_gas": tank = d
	var scrub: Device; var locker: Device; var vent: Device
	for d: Device in s.devices.values():
		if d.def_id == "scrubber_lime": scrub = d
		if d.def_id == "locker": locker = d
		if d.def_id == "room_vent": vent = d
	T.check(scrub.inventory().count("soda_lime") == Starter.LIME, "lime cartridges go in through the scrubber's own slots (%d)" % scrub.inventory().count("soda_lime"))
	T.check(vent.settings.mode == "Hold oxygen" and is_equal_approx(float(vent.settings.o2_target), Starter.PP_O2) and vent.label == "Oxygen feed", "the oxygen feed holds %.0f kPa" % Starter.PP_O2)
	var kit: Dictionary = Registry.device("turbine_small").get("cost", {})
	var have := {}
	for id: String in kit: have[id] = locker.inventory().count(id)
	var spare := locker.inventory().count("copper_wire") - int(kit.get("copper_wire", 0))
	T.check(locker.inventory().has_all(kit) and spare >= 12, "the locker pays for a turbine and %d m of cable %s" % [spare, str(have)])
	var j0: float = bat.state.charge; var o2_0 := tank.net(0).pressure(); var p0 := room.pressure()
	# a diver living in the room for 25 minutes, the real metabolism of light work: oxygen in, CO2 out
	var o2_rate := Physiology.REST_O2 * Physiology.met(0.2); var co2_rate := o2_rate * Physiology.RQ
	var t := 0.0; var drain := 0.0; var worst_co2 := 0.0; var low_o2 := 999.0
	while t < 1500.0:
		room.mix.remove(Defs.Gas.O2, o2_rate * Defs.SIM_DT); room.mix.add(Defs.Gas.CO2, co2_rate * Defs.SIM_DT)
		Sim.step(Defs.SIM_DT); t += Defs.SIM_DT
		worst_co2 = maxf(worst_co2, room.partial(Defs.Gas.CO2)); low_o2 = minf(low_o2, room.partial(Defs.Gas.O2))
		if absf(t - 60.0) < 0.05: drain = (j0 - float(bat.state.charge)) / 60.0
	print("  diver %.4f mol/s O2; worst CO2 %.2f kPa, lowest O2 %.1f kPa, lime left %.0f mol + %d spares" % [o2_rate, worst_co2, low_o2, float(scrub.call("left")) if scrub.has_method("left") else -1.0, scrub.inventory().count("soda_lime")])
	T.check(worst_co2 < 1.0 and low_o2 > 25.0, "25 minutes of breathing never turns the air (CO2 peak %.2f, O2 low %.1f)" % [worst_co2, low_o2])
	print("  lander idle draw %.0f W, battery lasts %.0f min idle; after 25 min: charge %.0f kJ, O2 %.1f kPa, CO2 %.2f kPa, water %.2f m3, room %.1f kPa, tank %.0f kPa" % [drain, j0 / maxf(drain, 1.0) / 60.0, bat.state.charge / 1000.0, room.partial(Defs.Gas.O2), room.partial(Defs.Gas.CO2), room.water, room.pressure(), tank.net(0).pressure()])
	T.check(j0 / maxf(drain, 1.0) / 60.0 > 25.0 and j0 / maxf(drain, 1.0) / 60.0 < 60.0, "battery is the clock: 25 to 60 minutes idle")
	T.check(float(bat.state.charge) > 0.0, "battery still has charge after 25 minutes")
	T.check(not room.flooded() and room.water < 0.5, "lander stays dry (%.2f m3)" % room.water)
	T.check(room.partial(Defs.Gas.O2) > 30.0 and room.partial(Defs.Gas.O2) < 42.0, "oxygen held (%.1f kPa)" % room.partial(Defs.Gas.O2))
	T.check(room.partial(Defs.Gas.CO2) < 0.5, "CO2 kept down (%.2f kPa)" % room.partial(Defs.Gas.CO2))
	T.near(room.pressure(), p0, 4.0, "room pressure steady")
	T.check(tank.net(0).pressure() > o2_0 * 0.5, "oxygen tank far from empty")
	for k: Vector4i in s.panels: if (s.panels[k] as Panel3).hp < 1.0: T.check(false, "lander panel damaged at %s" % k)
	# relaxed difficulty gives a longer first half hour
	Game.difficulty = "relaxed"; Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base)
	for d: Device in Sim.base.devices.values(): if d.def_id == "battery_small": T.check(float(d.state.charge) > j0 * 1.5, "relaxed: a bigger starting charge")
	Game.difficulty = "standard"

# ---- the places ------------------------------------------------------------------------------------------------------------
func _sites(fw: FakeWorld) -> void:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); Starter.build(Sim.base)
	var t0 := Time.get_ticks_msec()
	var sites: Node = load("res://world/sites.gd").new(); fw.sys["sites"] = sites; fw.add_child(sites)
	var placed := Time.get_ticks_msec() - t0
	T.check(placed < 900, "finding the ten places is quick (%d ms)" % placed)
	var l: Array = sites.list()
	T.check(l.size() == 10, "ten sites (%d)" % l.size())
	var want := {"container": [18, 40], "supply_boat": [28, 60], "lark": [35, 70], "junction": [85, 140], "bell": [120, 210], "rig": [180, 330], "bones": [190, 330], "wren": [400, 650], "post": [560, 820], "kestrel": [800, 990]}
	for e: Dictionary in l:
		var d := -float(e.pos.y); var w: Array = want.get(e.id, [0, 2000])
		T.check(d >= w[0] and d <= w[1], "%s at %.0f m (want %d..%d)" % [e.id, d, w[0], w[1]])
		T.check(Vector2(e.pos.x, e.pos.z).length() > 40.0, "%s clear of the lander" % e.id)
		for o: Dictionary in l: if o.id < e.id and (o.pos as Vector3).distance_to(e.pos) < 30.0: T.check(false, "%s and %s overlap" % [o.id, e.id])
		var rough := 0.0
		var ring := minf(7.0, float(e.radius) * 0.55 - 3.3)
		for i in 12: var q: Vector3 = e.pos + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * ring; rough = maxf(rough, absf(WorldGen.height(q.x, q.z) - e.pos.y))
		T.check(rough < 4.5, "%s stands on fairly level ground (%.1f m within %.0f m)" % [e.id, rough, ring])
		print("  site %-12s %6.0f m  at (%.0f, %.0f), ground within %.0f m varies %.1f m" % [e.id, d, e.pos.x, e.pos.z, ring, rough])
	sites.start(true)
	var lark: Node = sites.site("lark"); var kes: Node = sites.site("kestrel"); var jun: Node = sites.site("junction")
	T.check(lark.structure != null and Sim.structures.has(lark.structure.uid) and sites.owns(lark.structure), "LARK is a real structure")
	T.check(kes.structure != null and kes.structure.name == "Station KESTREL", "KESTREL is a real structure")
	T.check(not sites.owns(Sim.base), "the player's base is not a site")
	T.check(lark.room() != null and lark.room().flooded(), "LARK starts flooded")
	var sea_k := Ocean.pressure(kes.structure.to_world(Vector3.ZERO).y)
	T.near(kes.hall().pressure(), sea_k, 30.0, "KESTREL hall at sea pressure")
	T.near(kes.radio().pressure(), Defs.ATM, 2.0, "radio room at one atmosphere")
	T.check(kes.pot() != null and kes.pot() != kes.hall(), "the pot is its own room")
	T.check((kes.structure.panels[kes.inner_door()] as Panel3).rating() >= 10500.0, "inner door rated for the whole sea")
	T.check(not kes.powered() and not kes.air_good(), "KESTREL dark, air bad")
	var notes := 0
	for s in sites.all: for c in s.get_children(): if c.has_method("interact_info") and "log_id" in c: notes += 1
	T.check(notes == 18, "every log is somewhere in the world (%d)" % notes)
	# two minutes of nothing: the deep station holds
	for i in 1200: Sim.step(Defs.SIM_DT)
	T.near(kes.radio().pressure(), Defs.ATM, 3.0, "radio room still at one atmosphere")
	var worst := 1.0
	for k: Vector4i in kes.structure.panels: worst = minf(worst, (kes.structure.panels[k] as Panel3).hp)
	T.check(worst >= 0.6, "no KESTREL panel leaks (worst %.2f)" % worst)
	T.check(not kes.hall().flooded() and kes.hall().water < 1.0, "KESTREL hall stays dry (%.2f m3 water, %.0f kPa, sea %.0f at the pool)" % [kes.hall().water, kes.hall().pressure(), sea_k])
	T.check(lark.room().flooded(), "LARK stays flooded while broken")
	# the shore cable brings the station back
	T.check(jun._open_lamp.on and not jun._live_lamp.on, "the junction lamp pulses red while the leg is isolated")
	jun.set_closed(true, true)
	T.check(not jun._open_lamp.on and jun._live_lamp.on, "and shows steady green once it is live")
	var b: Node = SiteProps.Beacon.new(); b.pattern = "double"
	T.near(b.level(0.0), 1.0, 0.01, "a strobe starts bright"); T.near(b.level(0.34), 1.0, 0.01, "and flashes twice"); T.near(b.level(1.5), 0.0, 0.01, "then goes dark")
	b.free()
	var t := 0.0
	while t < 1500.0 and not kes.air_good(): Sim.step(Defs.SIM_DT); t += Defs.SIM_DT
	print("  KESTREL: power %s after closing the junction; air good after %.0f s: O2 %.1f CO2 %.2f kPa; draw %.0f W" % [kes.powered(), t, kes.hall().partial(Defs.Gas.O2), kes.hall().partial(Defs.Gas.CO2), kes.draw()])
	T.check(kes.powered(), "shore power lights the hall")
	if not kes.air_good():
		for d: Device in kes.structure.devices.values(): print("    %s %s on=%s powered=%.2f status=%s" % [d.def_id, d.cell, d.on, d.powered, d.status])
	T.check(kes.air_good() and t < 1200.0, "scrubber and oxygen feed clean the hall within 20 minutes")
	T.check(kes.radio_ok(), "transmitter powered in a dry one-atmosphere room")
	kes.live(0.5)
	T.check(kes._slate[0].text.contains("KNOCK"), "slate asks for the knock")
	var outer: Panel3 = kes.structure.panels[Structure.face_key(Vector3i.ZERO, Vector3i.LEFT)]
	T.check(outer.locked and not outer.open and outer.get_meta("lock_reason", "") != "", "the outer door opens only to a docked boat")
	outer.locked = false; var collar: Device = kes.dev("dock_collar", [Vector3i.LEFT]); collar.state.mate = "1:1"; kes.live(0.5)
	T.check(not outer.locked, "a mated collar keeps the door in its own hands")
	collar.state.mate = ""; kes.live(0.5)
	var got := []
	kes.ended.connect(func(k: String) -> void: got.append(k))
	kes.call_shore()
	T.check(got == ["radio"], "the handset ends the story (%s)" % str(got))
	kes.knock(false)
	await get_tree().create_timer(2.6).timeout
	T.check(kes.opened and got.has("open"), "three knocks open the pot")
	T.check((kes.structure.panels[kes.pot_door()] as Panel3).open, "pot door stands open")
	# LARK: weld the window, open the blow valve, and the water leaves through the pool
	lark.structure.repair_panel(lark.broken_key(), 1.0)
	lark.valve.interact(null, "interact")
	T.check(lark.valve.is_on, "blow valve opens")
	t = 0.0
	while t < 900.0 and (lark.room().flooded() or lark.room().water > lark.room().volume * 0.1): Sim.step(Defs.SIM_DT); t += Defs.SIM_DT
	var r: Compartment = lark.room()
	print("  LARK drained in %.0f s: water %.1f of %.1f m3, O2 %.1f N2 %.0f kPa, bank %.0f mol" % [t, r.water, r.volume, r.partial(Defs.Gas.O2), r.partial(Defs.Gas.N2), lark.bank])
	T.check(not r.flooded() and r.water < r.volume * 0.1, "LARK blown dry")
	T.check(r.partial(Defs.Gas.O2) > 20.0 and r.partial(Defs.Gas.O2) < 50.0 and r.partial(Defs.Gas.N2) < 220.0, "LARK air is breathable and not narcotic")
	# logs and loot survive a save
	sites.read("wren_letter"); sites.read("post_tape")
	var crate: Node = sites.site("container").loot["box"]; crate.inv.remove("ration", 2)
	sites.discover("bell")
	var data := {"sim": Sim.to_data()}; Events.game_saving.emit(data)
	T.check(data.has("sites"), "sites save their state")
	fw.sys.erase("sites"); sites.queue_free(); await get_tree().process_frame
	Sim.from_data(data.sim)
	var again: Node = load("res://world/sites.gd").new(); fw.sys["sites"] = again; fw.add_child(again)
	again.start(false); Events.game_loading.emit(data)
	var k2: Node = again.site("kestrel")
	T.check(k2.structure != null and k2.structure.name == "Station KESTREL" and Sim.structures.size() == 3, "KESTREL adopted after loading, not duplicated (%d structures)" % Sim.structures.size())
	T.check((k2.structure.panels[k2.inner_door()] as Panel3).rating() >= 10500.0, "inner door rating restored after loading")
	T.check(k2.rang and k2.opened, "endings remembered")
	T.check(again.site("junction").closed, "junction stays closed")
	T.check(again.log_read("wren_letter") and again.logs_read().size() == 2, "read logs remembered")
	T.check(again.site("container").loot["box"].inv.count("ration") == 2, "a searched crate stays searched")
	T.check(again.site("bell").found and not again.site("rig").found, "found sites remembered")
	T.check(not again.site("lark").room().flooded(), "LARK stays dry after loading")

# ---- weather and ground -------------------------------------------------------------------------------------------------
func _hazards(fw: FakeWorld) -> void:
	var h: Node = load("res://world/hazards.gd").new(); fw.sys["hazards"] = h; fw.add_child(h); h.start(true)
	var first: Array = h.storms[0]
	T.check(first[0] > Defs.DAY_LENGTH and first[0] < 2.0 * Defs.DAY_LENGTH, "first storm on day two")
	T.check(h.storm_at(0.0) == 0.0 and h.storm_at(first[0] + 200.0) > 0.5, "storm builds")
	T.check(h.storm_at(first[0] + first[1] + 5.0) < 0.01, "and blows over")
	T.check(h.storms.size() > 30 and h.quakes.size() > 15, "a season of weather (%d storms, %d tremors)" % [h.storms.size(), h.quakes.size()])
	T.check(h.tide_text().length() > 10 and h.tide_table(3).begins_with("Slack water at"), "tide text: " + h.tide_text())
	Game.difficulty = "hard"; h.plan(); var hard: int = h.storms.size(); Game.difficulty = "relaxed"; h.plan(); var calm: int = h.storms.size(); Game.difficulty = "standard"; h.plan()
	T.check(hard > calm, "difficulty changes how often (%d vs %d)" % [hard, calm])
	T.check(h.storms[0][0] == first[0], "the same schedule every time")
	var hi := 0.0; var lo := 1.0
	for i in 3000: var v: float = h.storm_at(i * 61.0); hi = maxf(hi, v); lo = minf(lo, v)
	T.check(lo >= 0.0 and hi <= 1.0 and hi > 0.5, "storm level stays within 0..1 over fifty days (%.2f..%.2f)" % [lo, hi])
	var kes: Node = fw.sys.sites.site("kestrel"); var before := {}
	for k: Vector4i in kes.structure.panels: before[k] = (kes.structure.panels[k] as Panel3).hp
	h.quake_now(1.0)
	var torn := 0; var low := 1.0
	for s: Structure in Sim.structures.values():
		for k: Vector4i in s.panels:
			var p: Panel3 = s.panels[k]
			if s == kes.structure:
				if not is_equal_approx(p.hp, before[k]): T.check(false, "tremor leaves KESTREL alone")
			elif not p.def.get("always_open", false): low = minf(low, p.hp); torn += int(p.ruptured)
	T.check(torn == 0 and low >= 0.35, "a strong tremor cracks but does not tear sound plates (lowest %.2f)" % low)
	fw.sys.erase("hazards"); h.queue_free()

# ---- objectives -------------------------------------------------------------------------------------------------------------
func _story(fw: FakeWorld) -> void:
	Sim.time = 0.0
	var st: Node = load("res://main/story.gd").new(); fw.sys["story"] = st; fw.add_child(st)
	var seen := []
	Events.objective_changed.connect(func(o: Dictionary) -> void: seen.append(o.get("id", "")))
	st.start(true); st._advance()
	T.check(st.current.get("id") == "gauge", "first lesson: read the air (%s)" % st.current.get("id"))
	T.check(st.radio_up(), "the tender is on the radio at the start")
	st.facts["gauge"] = true; st._advance()
	T.check(st.current.id == "air" and str(st.current.text).contains("oxygen feed"), "then how the air is kept: " + str(st.current.text))
	T.check(str(st.current.text).contains("%d kPa" % roundi(st._lander_kpa() * 0.21)), "the lesson gives plain air's oxygen at this depth")
	var feed: Device
	for d: Device in Sim.base.devices.values(): if d.def_id == "room_vent": feed = d
	Events.device_used.emit(feed); st.facts["helmet"] = true; st._advance()
	T.check(st.current.id == "dive", "opening the feed and the helmet: then the dive (%s)" % st.current.id)
	st.facts["ore"] = true; st.facts["crafted_steel_plate"] = true; st.facts["dived"] = true; st._advance()
	T.check(st.current.id == "turbine", "ore and smelting done early count at once (%s)" % st.current.id)
	Sim.base.add_device("turbine_small", Transform3D(Basis.IDENTITY, Vector3(8, 0, 8))); st._advance()
	T.check(st.current.id == "wire", "a real turbine is noticed (%s)" % st.current.id)
	# a room built against the lander is found by looking at the rooms
	for c in [Vector3i(0, 1, 1), Vector3i(1, 1, 1)]:
		for d in Structure.DIRS:
			var q: Vector3i = c + d
			if not (q in [Vector3i(0, 1, 1), Vector3i(1, 1, 1)]) and not Sim.base.panels.has(Structure.face_key(c, d)): Sim.base.set_panel(Structure.face_key(c, d), "hull")
	Sim.base.rebuild_compartments()
	T.check(st._own_rooms().size() == 1, "the new room is the player's own")
	T.check(st._lessons_left() > 10, "lessons left before skipping (%d)" % st._lessons_left())
	var sites: Node = fw.sys.sites
	T.check(st._logs_read() == 2, "logs read at the sites count for the story")
	st.skip_tutorial(false)
	T.check(st._lessons_left() == 0 and st.done.has("logs") and st.done.has("junction"), "skipping the lessons; the letter and the closed breaker count")
	T.check(st.current.id == "reach" and st.current.get("pos") is Vector3, "straight on to KESTREL, with a marker (%s)" % st.current.id)
	T.check(str(st.current.text).contains("%d m down" % st._site_depth("kestrel")), "the text gives this world's depth: " + str(st.current.text))
	T.check(seen.size() >= 4, "objective changes are announced (%d)" % seen.size())
	var data := {}; Events.game_saving.emit(data)
	st.done.clear(); st.tutorial_skipped = false; Events.game_loading.emit(data)
	T.check(st.tutorial_skipped and st.done.has("logs") and st.current.id == "reach", "story progress survives a save")
	Sim.time = 2400.0
	T.check(not st.radio_up(), "contact lost on day two")
	st.show_log("bones_camera")
	T.check(st._card != null and st._card.visible and st._card_text.text.contains("02:14"), "a log is shown on a card")
	sites.queue_free(); st.queue_free(); fw.sys.clear()

# ---- the real game ------------------------------------------------------------------------------------------------------------
func _in_game() -> void:
	Game.seed_ = 1337; Game.creative = false; Game.flags = {}; Game.difficulty = "standard"
	var said := []
	var hear := func(who: String, text: String) -> void: said.append(who + ": " + text)
	Events.radio.connect(hear)
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	for i in 90: await get_tree().physics_frame
	var st: Node = Game.sys("story"); var p: Node3D = Game.player
	T.check(st != null and p != null, "story and player exist in the game")
	if st == null or p == null: g.queue_free(); return
	var m: Medium = p.get("medium")
	T.check(m.comp != null and m.comp == Sim.base.cell_comp.get(Starter.CELLS[1]), "the player wakes inside the lander")
	T.check(m.comp != null and not m.wet, "on a dry floor")
	T.check(st.current.get("id") == "gauge", "first objective is the air monitor (%s)" % st.current.get("id"))
	T.check(st._checklist != null and is_instance_valid(st._checklist), "the lander checklist hangs by the pool")
	Sim.time += 6.0
	for i in 40: await get_tree().physics_frame
	T.check(said.size() >= 1 and said[0].begins_with("Marigold"), "the tender says hello %s" % str(said))
	var mon: Device
	for d: Device in Sim.base.devices.values(): if d.def_id == "wall_monitor": mon = d
	Events.device_used.emit(mon)
	(p.get("suit") as Suit).helmet = true
	for i in 70: await get_tree().physics_frame
	T.check(st.done.has("gauge") and st.done.has("helmet") and st.current.get("id") == "air", "monitor and helmet ticked off, the feed is next (%s)" % st.current.get("id"))
	for d: Device in Sim.base.devices.values(): if d.def_id == "room_vent": Events.device_used.emit(d)
	for i in 40: await get_tree().physics_frame
	T.check(st.current.get("id") == "dive", "the feed looked at (%s)" % st.current.get("id"))
	# a fair road to the first turbine: ore of both kinds a short swim from the pool
	var res := Game.sys("resources"); var pool := Sim.base.to_world(Structure.cell_center(Starter.CELLS[0]))
	if res and res.has_method("nearest"):
		for id: String in ["ore_iron", "ore_copper"]:
			var got: Variant = res.nearest(pool, 70.0, id)
			var at: Vector3 = got.get("pos", Vector3.INF) if got is Dictionary else (got.global_position if got is Node3D else Vector3.INF)
			T.check(at != Vector3.INF and at.distance_to(pool) < 70.0, "%s within a short swim of the lander (%.0f m)" % [id, at.distance_to(pool) if at != Vector3.INF else -1.0])
	# the sites can be seen in the dark: every wreck and station has a lamp
	var sites: Node = Game.sys("sites")
	for id: String in ["kestrel", "lark", "supply_boat", "wren", "bell", "rig", "junction", "post"]:
		var n := 0
		for c in sites.site(id).get_children(): if c is SiteProps.Beacon: n += 1
		T.check(n >= 1, "%s has a beacon (%d)" % [id, n])
	var data := {}; Events.game_saving.emit(data)
	T.check(data.has("story") and data.has("sites") and data.has("hazards"), "story, sites and hazards are saved")
	# the weather reaches the water: a storm and a tremor are handed to the environment
	var hz: Node = Game.sys("hazards"); var env: Node = Game.env
	if hz and env and "_storm_to" in env:
		Sim.time = float(hz.storms[0][0]) + 200.0
		for i in 5: await get_tree().physics_frame
		T.check(float(env._storm_to) > 0.5 and absf(float(env._storm_to) - hz.storm_level()) < 0.02, "the storm is handed to the sea (%.2f)" % float(env._storm_to))
		hz.quake_now(0.3)
		T.check(float(env._murk_to) > 0.3, "a tremor stirs up the water (%.2f)" % float(env._murk_to))
	Events.radio.disconnect(hear)
	g.queue_free()
	await get_tree().process_frame
