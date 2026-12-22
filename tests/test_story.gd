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
	T.check(s.devices.size() == 18, "13 machines and 5 keepsakes (%d)" % s.devices.size())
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
	var kit := Assembly.frame_cost("turbine_small")
	var spare := locker.inventory().count("copper_wire") - int(kit.get("copper_wire", 0))
	T.check(locker.inventory().has_all(kit) and spare >= 12, "the locker pays for a turbine frame and %d m of cable" % spare)
	T.check(locker.inventory().count("part_rotor") == 1 and locker.inventory().count("part_motor") == 1, "and holds its rotor and motor")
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
	var sites_script: Script = load("res://world/sites.gd")
	for n: String in sites_script.IDS: load("res://world/sites/%s.gd" % n)            # compiling them is not what is timed
	var t0 := Time.get_ticks_msec()
	var sites: Node = sites_script.new(); fw.sys["sites"] = sites; fw.add_child(sites)
	var placed := Time.get_ticks_msec() - t0
	T.check(placed < 900, "finding the eleven places is quick (%d ms)" % placed)
	var l: Array = sites.list()
	T.check(l.size() == 11, "eleven sites (%d)" % l.size())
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
	var town := (load("res://data/logs/city.gd").data() as Dictionary).size()
	T.check(notes == 18 + town, "every log is somewhere in the world (%d)" % notes)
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
	T.check(k2.structure != null and k2.structure.name == "Station KESTREL" and Sim.structures.size() == 4, "KESTREL adopted after loading, not duplicated (%d structures)" % Sim.structures.size())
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
	var sites: Node = fw.sys.sites; var before := {}
	for s: Structure in Sim.structures.values():
		if sites.owns(s): for k: Vector4i in s.panels: before["%d %s" % [s.uid, k]] = (s.panels[k] as Panel3).hp
	h.quake_now(1.0)
	var torn := 0; var low := 1.0
	for s: Structure in Sim.structures.values():
		for k: Vector4i in s.panels:
			var p: Panel3 = s.panels[k]
			if sites.owns(s):                                  # KESTREL, LARK, the town: wrecks are what they are, tremors leave them
				if not is_equal_approx(p.hp, before["%d %s" % [s.uid, k]]): T.check(false, "tremor leaves %s alone" % s.name)
			elif not p.def.get("always_open", false): low = minf(low, p.hp); torn += int(p.ruptured)
	T.check(torn == 0 and low >= 0.35, "a strong tremor cracks but does not tear sound plates (lowest %.2f)" % low)
	fw.sys.erase("hazards"); h.queue_free()

# ---- objectives -------------------------------------------------------------------------------------------------------------
## Stand-ins for systems other agents build: the caves, the window stack, the gear left in the sea.
class FakeCaves extends Node:
	var places := {}                                   ## id -> {id, name, kind, pos, radius, found, heard}
	var heard: Array = []                              ## every hear() call, in order
	var inside_at := Vector3.INF                       ## inside() is true within 20 m of this
	func list() -> Array:
		var out: Array = []
		for id: String in places: out.append((places[id] as Dictionary).duplicate())
		return out
	func hear(id: String) -> void:
		heard.append(id)
		if places.has(id) and not places[id].found: places[id].heard = true
	func discover(id: String) -> void:
		if places.has(id) and not places[id].found: places[id].found = true; Events.discovered.emit("cave:" + id)
	func inside(p: Vector3) -> bool: return inside_at != Vector3.INF and p.distance_to(inside_at) < 20.0

class FakePois extends Node:
	var items: Array = []
	var plans := {}                                    ## blueprint -> find id
	func list() -> Array: return items
	func holding(bp: String) -> String: return plans.get(bp, "")
	func hear(id: String) -> void:
		for e: Dictionary in items: if e.id == id: e.heard = true

class FakeWin extends RefCounted:
	var id := ""

class FakeUI extends Node:
	signal changed()
	var toasts: Array = []
	var _top: FakeWin
	func has_window(id: String) -> bool: return id == "journal"
	func top() -> FakeWin: return _top
	func is_open() -> bool: return _top != null
	func toast(text: String, _kind := "info") -> void: toasts.append(text)
	func show(id: String) -> void:
		_top = null
		if id != "": _top = FakeWin.new(); _top.id = id
		changed.emit()

class FakeLine extends RefCounted:
	var points := PackedVector3Array()
	var end := Vector3.ZERO

class FakeGear extends Node:
	var lines: Array = []

func _caves(fw: FakeWorld) -> FakeCaves:
	var c := FakeCaves.new(); c.name = "caves"
	var sink := Vector3(260.0, WorldGen.height(260.0, -180.0), -180.0); var tubes := Vector3(420.0, -250.0, 760.0)
	c.places = {"sink": {"id": "sink", "name": "The Sink", "kind": "karst", "pos": sink, "radius": 30.0, "found": false, "heard": false},
		"tubes": {"id": "tubes", "name": "The lava tubes", "kind": "lava", "pos": tubes, "radius": 40.0, "found": false, "heard": false}}
	fw.sys["caves"] = c; fw.add_child(c)
	return c

func _ids(st: Node) -> Dictionary:
	var out := {}
	for o: Dictionary in st._objectives: out[o.id] = o
	return out

func _story(fw: FakeWorld) -> void:
	Sim.time = 0.0; Game.known = {}; Game.creative = false
	var sites: Node = fw.sys.sites
	await _missing_systems(fw)
	_reachable()
	var ui := FakeUI.new(); add_child(ui); Game.ui = ui
	var caves := _caves(fw)
	var pois := FakePois.new(); fw.sys["pois"] = pois; fw.add_child(pois)
	for e: Array in [["survey_camp_0", "bp_detector", Vector3(150, -35, 0)], ["research_lander_0", "bp_pinger", Vector3(400, -80, 0)], ["salvage_barge_0", "bp_lift_bag", Vector3(0, -60, 300)], ["dive_ship_0", "bp_chamber", Vector3(0, -130, 500)]]:
		pois.items.append({"id": e[0], "name": "Find " + e[0], "kind": "", "pos": e[2], "radius": 9.0, "found": false, "heard": false}); pois.plans[e[1]] = e[0]
	var st: Node = load("res://main/story.gd").new(); fw.sys["story"] = st; fw.add_child(st)
	var seen := []
	Events.objective_changed.connect(func(o: Dictionary) -> void: seen.append(o.get("id", "")))
	st.start(true); st._advance()
	T.check(st.current.get("id") == "gauge", "first lesson: read the air (%s)" % st.current.get("id"))
	T.check(st.chapter == 1 and st.current.get("chapter") == 1 and st.current.get("chapter_title") == "Survive", "chapter 1, Survive (%s)" % st.current.get("chapter_title"))
	T.check(st.radio_up(), "the tender is on the radio at the start")
	st.facts["gauge"] = true; st._advance()
	T.check(st.current.id == "air" and str(st.current.text).contains("oxygen feed"), "then how the air is kept: " + str(st.current.text))
	T.check(str(st.current.text).contains("%d kPa" % roundi(st._lander_kpa() * 0.21)), "the lesson gives plain air's oxygen at this depth")
	var feed: Device
	for d: Device in Sim.base.devices.values(): if d.def_id == "room_vent": feed = d
	Events.device_used.emit(feed); st.facts["helmet"] = true; st._advance()
	T.check(st.current.id == "dive", "opening the feed and the helmet: then the dive (%s)" % st.current.id)
	st.facts["ore"] = true; st.facts["crafted_steel_plate"] = true; st.facts["dived"] = true; st._advance()
	T.check(st.current.id == "stow", "ore and smelting done early count at once (%s)" % st.current.id)
	Events.stowed.emit(3, 1); st._advance()
	T.check(st.current.id == "frame" and str(st.current.text).contains("frame"), "put away: then the turbine frame (%s)" % st.current.id)
	var turbine: Device = Sim.base.add_device("turbine_small", Transform3D(Basis.IDENTITY, Vector3(8, 0, 8))); Assembly.begin(turbine); st._advance()
	T.check(st.current.id == "fit" and st.current.progress == 0.0 and st.current.goal == 2.0, "a frame stands: then fit it (%s %.0f/%.0f)" % [st.current.id, st.current.progress, st.current.goal])
	T.check(str(st.current.text).contains("locker 04"), "it says where the parts are: " + str(st.current.text))
	Assembly.fit(turbine, "part_rotor"); st._advance()
	T.check(st.current.id == "fit" and st.current.progress == 1.0 and str(st.current.text).contains("motor"), "one in, one to go: " + str(st.current.text))
	Assembly.fit(turbine, "part_motor"); st._advance()
	T.check(st.current.id == "spin" and str(st.current.text).contains("welder"), "both in: then the weld (%s)" % st.current.id)
	Assembly.weld(turbine, 1.0); st._advance()
	T.check(st.current.id == "wire" and st.done.has("spin") and st._said.has("spin"), "welded: the blades turn, wire it (%s)" % st.current.id)
	_old_save(st)
	_boat_steps(st)
	# a room built against the lander is found by looking at the rooms
	for c in [Vector3i(0, 1, 1), Vector3i(1, 1, 1)]:
		for d in Structure.DIRS:
			var q: Vector3i = c + d
			if not (q in [Vector3i(0, 1, 1), Vector3i(1, 1, 1)]) and not Sim.base.panels.has(Structure.face_key(c, d)): Sim.base.set_panel(Structure.face_key(c, d), "hull")
	Sim.base.rebuild_compartments()
	T.check(st._own_rooms().size() == 1, "the new room is the player's own")
	T.check(st._lessons_left() > 10, "lessons left before skipping (%d)" % st._lessons_left())
	T.check(st._logs_read() == 2, "logs read at the sites count for the story")
	# the Sink is told on the radio in the first hour, once the diver has been in the water and there is a quiet moment
	Sim.time = 700.0; st.done["dive"] = true; st._radio()
	var told: Array = st._queue.filter(func(q: Array) -> bool: return q[0] == "sink")
	T.check(told.size() == 1 and str(told[0][1]).contains("blue hole") and str(told[0][1]).contains("never came up") and str(told[0][1]).contains("of the lander"), "Marigold tells of the Sink and where it is: %s" % (str(told[0][1]) if not told.is_empty() else "nothing"))
	Sim.time = 0.0
	# skipping the lessons goes straight to the first exploration
	st.skip_tutorial(false)
	T.check(not st.done.has("salvage"), "salvage is no lesson")
	T.check(st._lessons_left() == 0 and st.done.has("logs") and st.done.has("junction"), "skipping the lessons; the letter and the closed breaker count")
	T.check(st.done.has("journal") and st.done.has("reel"), "the journal and reel lessons are lessons too")
	T.check(st.chapter == 2 and st.chapter_title() == "Look around" and st.current.id == "sink", "chapter 2 opens on the Sink (%d %s)" % [st.chapter, st.current.get("id")])
	T.check(ui.toasts.has("Chapter 2: Look around."), "the new chapter is announced %s" % str(ui.toasts.slice(-3)))
	T.check(caves.heard.has("sink") and caves.places.sink.heard, "the Sink goes on the map as heard of %s" % str(caves.heard))
	T.check(st.current.get("pos") is Vector3 and (st.current.pos as Vector3).distance_to(caves.places.sink.pos) < 0.1, "with a marker on it")
	var txt: String = str(st.current.text)
	T.check(txt.contains("bearing") and txt.contains("of the lander") and txt.contains("%d\u00a0m down" % st._depth_of(caves.places.sink.pos)) and txt.contains("never came up"), "it says where and why: " + txt)
	T.check(st._queue.size() == 1 and st._queue[0][0] == "sink", "a skipped lesson's radio lines are dropped, the Sink is still told (%s)" % str(st._queue.map(func(q: Array) -> String: return q[0])))
	caves.discover("sink"); st._advance()
	T.check(st.done.has("sink") and st.current.id == "diver" and st.current.get("pos") is Vector3, "found: then the diver at the rim (%s)" % st.current.id)
	Game.learn("bp_scooter", "the Sink"); st._advance()
	T.check(st.done.has("diver") and st.current.id == "bench", "his drawings found: then the research bench (%s)" % st.current.id)
	T.check(st._said.has("blueprint"), "the first plan gets a radio line")
	var bench: Device = Sim.base.add_device("research_bench", Transform3D(Basis.IDENTITY, Vector3(3, 1, 1))); st._advance()
	T.check(st.current.id == "tape" and str(st.current.text).contains(InputActions.key_name("alt_interact")), "a bench built: then a tape (%s)" % st.current.id)
	T.check(pois.items[0].heard and pois.items[1].heard and not pois.items[2].heard, "the two near wrecks with drawings go on the map, the deeper two do not yet")
	T.check(ui.toasts.has("New on your map: 2 wrecks with drawings aboard."), "and a note says so")
	T.check(str(st.current.text).contains("Find survey_camp_0") and st.current.get("pos") == Vector3(150, -35, 0), "with no tape in hand it sends the diver to the nearest: " + str(st.current.text))
	bench.state.read = 1; st._latch(); st._advance()
	T.check(st.facts.has("tape") and st.chapter == 3 and st.current.id == "deep_room", "a tape read: chapter 3 opens on the deep room (%s)" % st.current.id)
	T.check(ui.toasts.has("Chapter 3: Deeper."), "chapter 3 is announced")
	T.check(pois.items[2].heard and pois.items[3].heard, "and marks the barge and the dive ship")
	Game.learn("bp_rebreather", "the Sink"); st._advance()
	T.check(st.current.id == "tubes" and caves.heard.has("tubes"), "the rebreather found: then the lava tubes, put on the map (%s %s)" % [st.current.id, str(caves.heard)])
	T.check(str(st.current.text).contains("helmet") and (st.current.pos as Vector3).distance_to(caves.places.tubes.pos) < 0.1, "the tubes' text warns of the gas and marks the place")
	Game.learn("bp_thermal", "the lava tubes"); st._advance()
	T.check(st.chapter == 4 and st.current.id == "haldane" and sites.is_heard("city"), "chapter 4: Haldane, heard of (%s)" % st.current.id)
	T.check(str(st.current.text).contains("%d\u00a0m down" % st._site_depth("city")) and st.current.get("pos") is Vector3, "the town's depth and a marker: " + str(st.current.text))
	sites.discover("city"); st._advance()
	var town: Node = sites.site("city")
	T.check(st.current.id == "power" and st.current.goal == 4.0 and st.current.progress == 0.0, "found: then its power, four steps (%s %.0f/%.0f)" % [st.current.id, st.current.progress, st.current.goal])
	T.check(str(st.current.text).contains("Next: fit a new bearing (4 mechanical parts)"), "it names the next part from the town itself: " + str(st.current.text))
	town.fixed = {"bearing": true, "exciter": true}; st._advance()
	T.check(st.current.progress == 2.0 and str(st.current.text).contains("rewind the stator (6 copper wire)"), "two parts fitted: %s" % str(st.current.text))
	town.fixed["windings"] = true; town.set_bore(true)
	for i in 100: Sim.step(Defs.SIM_DT)
	st._advance()
	T.check(town.generator_on() and st.done.has("power") and st.current.id == "plans" and st.current.goal == 3.0, "the turbine set runs: then the drawings (%s)" % st.current.id)
	for bp: String in ["bp_reactor", "bp_rov"]: Game.learn(bp, "Haldane")
	st._advance()
	T.check(st.current.id == "plans" and st.current.progress == 2.0, "two of three drawings (%.0f)" % st.current.progress)
	Game.learn("bp_composite", "Haldane"); st._advance()
	T.check(st._said.has("composite"), "the composite drawings tie the town to KESTREL")
	T.check(st.chapter == 5 and st.current.id == "reach" and st.current.get("pos") is Vector3, "chapter 5: straight on to KESTREL, with a marker (%s)" % st.current.id)
	T.check(str(st.current.text).contains("%d m down" % st._site_depth("kestrel")) and str(st.current.text).contains("composite"), "the text gives this world's depth and the way down: " + str(st.current.text))
	T.check(seen.size() >= 12, "objective changes are announced (%d)" % seen.size())
	# logs that name a place put it on the map
	sites._heard.clear(); caves.heard.clear(); st._placed.clear(); town.found = false
	sites.read("lark_board"); sites.read("rig_gas")
	T.check(sites.is_heard("city"), "LARK's board names Haldane")
	town.found = true
	T.check(caves.heard.has("tubes"), "the vent gas analysis names the lava tubes %s" % str(caves.heard))
	# the journal and the reel are read off the world
	ui.show("journal")
	T.check(st.facts.has("journal"), "opening the journal is noticed")
	ui.show("")
	var gear := FakeGear.new(); gear.name = "GearWorld"; fw.add_child(gear)
	caves.inside_at = caves.places.sink.pos
	var line := FakeLine.new(); line.points.append(caves.places.sink.pos + Vector3(4, 0, 0)); line.end = caves.places.sink.pos; gear.lines.append(line)
	T.check(not st._reel_in_cave(caves), "four metres of line is not a line into the cave")
	line.points[0] = caves.places.sink.pos + Vector3(30, 2, 0)
	T.check(st._reel_in_cave(caves), "a line run from outside into the cave counts")
	gear.queue_free()
	# saving keeps the chapter, the facts and the notes waiting for a quiet moment
	Sim.time = 2400.0
	T.check(not st.radio_up(), "contact lost on day two")
	st._moment("cave", "No daylight in there.")
	T.check(st._notes.size() == 1 and st._said.has("cave"), "with the radio gone a first-time line waits as a note")
	st._radio()
	T.check(st._notes.size() == 1, "and is not shown while nobody is there to be safe")
	var data := {}; Events.game_saving.emit(data)
	st.done.clear(); st.facts.clear(); st.tutorial_skipped = false; st._notes.clear(); st._chapter_told = 1; st.chapter = 1; Events.game_loading.emit(data)
	T.check(st.tutorial_skipped and st.done.has("logs") and st.done.has("tubes") and st.current.id == "reach", "story progress survives a save (%s)" % st.current.get("id"))
	T.check(st.chapter == 5 and st._chapter_told == 5 and st.facts.has("tape") and st._notes.size() == 1, "chapter, facts and notes survive a save")
	var before: int = ui.toasts.size(); st._advance()
	T.check(ui.toasts.size() == before, "a loaded chapter is not announced again")
	var old: Dictionary = (data.story as Dictionary).duplicate(); old.erase("chapter_told"); old.erase("notes")
	st._chapter_told = 1; st._load({"story": old})
	T.check(st._chapter_told == 5 and ui.toasts.size() == before, "an old save without chapters loads quietly into the right one")
	st.show_log("bones_camera")
	T.check(st._card != null and st._card.visible and st._card_text.text.contains("02:14"), "a log is shown on a card")
	# a later chapter's place reached first: the rest of the earlier chapters is left behind, not the lessons
	var known: Dictionary = Game.known.duplicate(true); Game.known = {}
	var st1: Node = load("res://main/story.gd").new(); fw.add_child(st1); fw.sys["story"] = st1
	Sim.time = 0.0; st1.start(true); st1._advance()
	T.check(st1.current.id == "gauge", "a fresh story starts on the lessons")
	for o: Dictionary in st1._objectives: if o.get("lesson", false): st1.done[o.id] = true
	st1._advance()
	T.check(st1.current.id == "plans" and st1.done.has("haldane") and st1.done.has("power") and st1.chapter == 4, "the town already found and running: the story follows the diver there (%s)" % st1.current.id)
	T.check(not st1.done.has("diver") and not st1.done.has("deep_room") and not st1.done.has("tubes"), "the diver, the deep room and the tubes are left behind, not ticked off")
	st1.done.erase("trimix"); st1._advance()
	T.check(st1.current.id == "trimix" and st1.chapter == 3, "lessons are never left behind (%s)" % st1.current.id)
	for id: String in ["trimix", "plans", "logs", "junction", "reach", "restore"]: st1.done[id] = true
	st1._on_ended("open"); st1._advance()
	T.check(st1.done.has("choose") and st1.current.id == "diver", "after the ending, what was passed by comes back as the goal (%s)" % st1.current.id)
	for o: Dictionary in st1._objectives: if o.id != "after": st1.done[o.id] = true
	st1._advance()
	T.check(st1.current.id == "after" and st1.current.goal > st1.current.progress, "then the drawings still out there (%.0f of %.0f)" % [st1.current.progress, st1.current.goal])
	Game.known = known
	st1.queue_free(); fw.sys["story"] = st
	sites.queue_free(); st.queue_free(); caves.queue_free(); pois.queue_free(); fw.sys.clear()
	Game.ui = null; ui.queue_free()
	await get_tree().process_frame

## Steps whose system is missing skip themselves: no caves, no window stack, no research bench, no town.
func _missing_systems(fw: FakeWorld) -> void:
	var bench: Dictionary = Registry.devices.get("research_bench", {})
	Registry.devices.erase("research_bench")
	Game.ui = null; Game.flags = {"skip_tutorial": true}
	var st0: Node = load("res://main/story.gd").new(); fw.sys["story"] = st0; fw.add_child(st0)
	st0.start(true)
	var o := _ids(st0)
	for id: String in ["journal", "sink", "diver", "reel", "bench", "tape", "deep_room", "tubes"]:
		T.check(not (o[id].when as Callable).call(), "without its system, '%s' skips itself" % id)
	T.check(st0.chapter == 4 and st0.current.get("id") == "haldane", "with no caves and no bench the story goes from the lessons to Haldane (%s)" % st0.current.get("id"))
	T.check(fw.sys.sites.is_heard("city"), "and puts the town on the map")
	var sites: Node = fw.sys.sites; fw.sys.erase("sites")
	st0.done.clear(); st0.skip_tutorial(false)
	T.check(not (o.haldane.when as Callable).call() and not (o.power.when as Callable).call(), "without the town its steps skip themselves too")
	T.check(st0.current.get("id") == "logs", "and the trail to KESTREL is next (%s)" % st0.current.get("id"))
	fw.sys["sites"] = sites; sites._heard.clear()
	Registry.devices["research_bench"] = bench; Game.flags = {}
	fw.sys.erase("story"); st0.queue_free()
	await get_tree().process_frame

## A save from before the assemblies: "turbine" and "sub" count as all the steps they became.
func _old_save(st: Node) -> void:
	var was := {}; st._save(was)
	var old := (was.story as Dictionary).duplicate(true); old.erase("v")
	old.done = {"gauge": true, "turbine": true, "sub": true, "tape": true}
	st._load({"story": old})
	for id: String in ["stow", "frame", "fit", "spin", "hull", "drive", "start", "trial", "salvage"]: T.check(st.done.has(id), "old save: %s counts as done" % id)
	st._load(was)
	T.check(not st.done.has("hull"), "a new save keeps its own list")

## Hull, drive, first start and trial, read off a boat put together in the simulation.
func _boat_steps(st: Node) -> void:
	var o := _ids(st)
	T.check(not (o.hull.check as Callable).call(), "no boat yet")
	var boat := Sim.add_structure("sub", "Test boat", Transform3D(Basis.IDENTITY, Vector3(40, -20, 40)))
	for d in Structure.DIRS: boat.set_panel(Structure.face_key(Vector3i.ZERO, d), "hull")
	T.check((o.hull.check as Callable).call(), "a hull in the yard")
	var drive: Device = boat.add_device("thruster", Transform3D(Basis.IDENTITY, Vector3(1.25, 1.25, 2.6))); Assembly.begin(drive)
	Assembly.fit(drive, "part_motor")
	T.check(not (o.drive.check as Callable).call() and (o.drive.count as Callable).call() == [1, 3], "a thruster frame is not a drive yet")
	Assembly.finish(drive)
	T.check((o.drive.check as Callable).call(), "a finished thruster is")
	T.check(str((o.start.text as Callable).call()).contains("helm"), "no helm: it says so")
	boat.add_device("helm", Transform3D(Basis.IDENTITY, Vector3(1.25, 0, 1.25)))
	T.check(not (o.start.check as Callable).call(), "not started")
	Events.boat_started.emit(boat, true); Events.trial_done.emit(boat, {})
	T.check((o.start.check as Callable).call() and (o.trial.check as Callable).call(), "started and tried")
	Sim.remove_structure(boat)
	st.facts.erase("started"); st.facts.erase("trial")

## The end stays reachable with the new locks: a titanium boat and heliox need no plans; composite needs Haldane's.
func _reachable() -> void:
	var was := Game.known; Game.known = {}
	var free: Array = []
	for id: String in ["sub_keel", "helm", "thruster", "ballast_tank", "dock_collar", "battery_small", "hull_ti", "door_ti", "hatch_ti", "window_ti", "bottle_filler", "gas_mixer", "titanium_plate", "heater", "scrubber_lime"]:
		if not Game.knows(id): free.append(id)
	T.check(free.is_empty(), "a titanium boat and heliox need no blueprints (locked: %s)" % str(free))
	T.check(not Game.knows("hull_syn") and not Game.knows("composite"), "composite is locked")
	Game.learn("bp_composite", "test")
	T.check(Game.knows("hull_syn") and Game.knows("composite"), "and Haldane's drawings unlock it")
	Game.known = was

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
	# with the real caves: the lessons skipped, chapter 2 opens on the Sink and puts it on the map
	var caves := Game.sys("caves")
	if caves and caves.has_method("list"):
		st.skip_tutorial(false)
		var sink := {}
		for c: Dictionary in caves.list(): if c.id == "sink": sink = c
		T.check(not sink.is_empty() and st.chapter == 2 and st.current.get("id") == "sink", "the real caves: chapter 2 opens on the Sink (%s)" % st.current.get("id"))
		T.check(bool(sink.get("heard", false)) or bool(sink.get("found", false)), "and the Sink is on the map")
		T.check(st.current.get("pos") is Vector3 and (st.current.pos as Vector3).distance_to(sink.get("pos", Vector3.INF)) < 1.0, "with a marker on its rim")
		var pois := Game.sys("pois")
		if pois and pois.has_method("holding"):
			for bp: String in st.NEAR_PLANS + st.DEEPER_PLANS: T.check(pois.holding(bp) != "", "a real wreck holds %s" % bp)
			for id: String in ["sink", "diver"]: st.done[id] = true
			st._advance()
			T.check(st.current.get("id") == "salvage" and st.current.get("pos") is Vector3 and str(st.current.text).contains("m down"), "the salvage step marks a real part: %s" % str(st.current.get("text")))
			var part: Dictionary = st._nearest_part()
			T.check(not part.is_empty() and -part.pos.y < 60.0 and pool.distance_to(part.pos) < 600.0, "the nearest pocket part is within a shelf swim (%s)" % str(part))
			p.get("inventory").add(str(part.item), 1); st._advance()
			T.check(st.done.has("salvage"), "carried home it counts")
			st.done["bench"] = true; st._advance()
			T.check(st.current.get("id") == "tape" and st.current.get("pos") is Vector3 and str(st.current.text).contains("bearing"), "the tape step points at a real wreck: %s" % str(st.current.get("text")))
	Events.radio.disconnect(hear)
	g.queue_free()
	await get_tree().process_frame
