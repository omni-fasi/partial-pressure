extends Node
## Headless tests of the machines in sim/devices that people and controllers use, and of the chip language.
var T
var s: Structure
var bank: Device
var alarms := {}
var toasts: Array[String] = []

class Gear:
	extends RefCounted
	var helmet := true
class Body:
	extends Node3D
	var physio := Physiology.new()
	var inventory := Inventory.new(32)
	var suit := Gear.new()
	var dead := false
	func give(id: String, n := 1, meta := {}) -> int: return inventory.add(id, n, meta)

# ---- set-up helpers
func box(a: Vector3i, size: Vector3i) -> void:
	for x in size.x: for y in size.y: for z in size.z:
		var c := a + Vector3i(x, y, z)
		for d in Structure.DIRS:
			var q := c + d - a
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z:
				if not s.panels.has(Structure.face_key(c, d)): s.set_panel(Structure.face_key(c, d), "hull_syn")
func at(c: Vector3i) -> Compartment: return s.cell_comp.get(c)
func fill(c: Vector3i, kpa := Defs.ATM, temp := 293.0, mix := [0.21, 0.79]) -> Compartment:
	var r := at(c)
	r.water = 0.0; r.temp = temp; r.mix = GasMix.at_pressure(mix, kpa, r.volume, temp)
	return r
func reset(depth: float) -> void: Sim.reset(Vector3(0, -depth, 0)); s = Sim.base
func put(id: String, x: float, y: float, z: float) -> Device: return s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
func wire(a: Device, b: Device, type := "power", tier := 1, pa := -1, pb := -1) -> void:
	for i in a.ports().size():
		if pa < 0 and a.port_type(i) == type: pa = i
	for i in b.ports().size():
		if pb < 0 and b.port_type(i) == type: pb = i
	s.add_line(type, tier, {"dev": a.uid, "port": pa}, {"dev": b.uid, "port": pb}, PackedVector3Array([s.port_local(a, pa), s.port_local(b, pb)]))
## A charged battery bank and a cable to everything given.
func power(list: Array) -> void:
	bank = put("battery_bank", 0.6, 0, 0.6); bank.state.charge = 2.0e7
	for d in list: wire(bank, d)
func run_for(sec: float, dt := 0.1) -> void:
	for i in int(sec / dt): Sim.step(dt)
func until(cond: Callable, limit: float) -> float:
	var t := 0.0
	while t < limit and not cond.call(): Sim.step(); t += 0.1
	return t

func run() -> void:
	Events.alarm.connect(func(id: String, text: String, level: int) -> void: alarms[id] = [level, text])
	Events.toast.connect(func(t: String, _k: String) -> void: toasts.append(t))
	Sim.running = false
	pumps(); water(); heat(); crafting(); algae_and_miner(); sensors(); doors(); airlock_sea(); airlock_deep(); airlock_blood(); chip(); rules(); examples(); overview(); saving()
	await sleeping()
	Sim.reset()

func pumps() -> void:
	print(" pumps")
	var rates := []
	for depth: float in [24.0, 300.0]:
		reset(depth); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); fill(Vector3i.ZERO)
		var p := put("bilge_pump", 2, 0, 2); power([p]); run_for(1.0)
		T.check(p.status == "Floor is dry" and not p.active and p.demand(0) < 10.0, "dry pump rests: " + p.status)
		at(Vector3i.ZERO).water = 6.0; run_for(2.0)
		T.check(p.active and p.status == "", "pump runs on water: " + p.status); rates.append([p.rate(), p.demand(0)])
		var t := until(func() -> bool: return not p.active, 600.0)
		T.check(at(Vector3i.ZERO).water < 0.02, "room is dry after %.0f s at %d m" % [t, int(depth)])
	T.check(rates[1][0] < rates[0][0] * 0.4 and rates[1][1] > rates[0][1] * 2.0, "deeper is slower and hungrier")
	var r := fill(Vector3i.ZERO, Ocean.pressure(-300.0)); r.water = 1.0
	var pump: Device = s.devices.values()[0]; Sim.step()
	T.near(pump.rate(), 0.09, 0.012, "ambient room pumps at full speed at depth")
	r.water = 3.0; bank.on = false; run_for(1.0)
	T.check(not pump.active and pump.status == "No power", "pump without power says so")

func water() -> void:
	print(" water")
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); fill(Vector3i.ZERO)
	var ds := put("desalinator", 2, 0, 2); var tank := put("tank_water", 4, 0, 2); var tap := put("water_tap", 1, 1, 0.05); power([ds]); wire(ds, tank, "water", 0); wire(tank, tap, "water", 0)
	var you := Body.new(); you.physio.water = 30.0
	Sim.step(); T.check(tap.status == "No water in the pipe", "dry tap says so"); toasts.clear(); tap.on_use(you, "interact")
	T.check(you.physio.water == 30.0 and toasts.size() == 1, "dry tap gives nothing")
	run_for(60.0); T.near(tank.net(0).water, 0.0036, 0.0006, "desalinator makes water")
	var w := tank.net(0).water; tap.on_use(you, "interact")
	T.near(you.physio.water, 70.0, 0.1, "a drink"); T.near(tank.net(0).water, w - 0.0005, 1e-6, "drink leaves the pipe")
	tap.on_use(you, "alt_interact"); T.check(you.inventory.count("water_bottle") == 1, "fills a bottle")
	tank.net(0).water = tank.net(0).volume; run_for(0.5)
	T.check(not ds.active and ds.status == "Full tanks" and ds.demand(0) < 10.0, "desalinator stops when full: " + ds.status)
	you.free()

func heat() -> void:
	print(" heat")
	reset(150); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var r := fill(Vector3i.ZERO, Defs.ATM, 283.0)
	var h := put("heater", 2, 1.5, 0.05); power([h]); h.set_control("target", 20.0)
	run_for(2400.0, 0.25); T.near(Defs.k_to_c(r.temp), 20.0, 1.0, "heater holds the room"); T.check(h.demand(0) < 1200.0 and h.demand(0) > 50.0, "and draws only the loss: %d W" % int(h.demand(0)))
	h.on = false; r.temp = 300.0
	var c := put("chiller", 3, 1.5, 0.05); wire(bank, c); c.set_control("target", 18.0)
	run_for(1200.0, 0.25); T.near(Defs.k_to_c(r.temp), 18.0, 1.2, "heat pump cools")
	r.temp = 283.0; run_for(1200.0, 0.25); T.near(Defs.k_to_c(r.temp), 18.0, 1.2, "heat pump heats"); T.check(c.cop() >= 1.6, "with a gain of %.1f" % c.cop())
	r.water = r.volume; run_for(0.3); T.check(c.status == "Under water" and h.demand(0) == 0.0, "flooded heat pump stops: " + c.status)

func crafting() -> void:
	print(" crafting")
	reset(24); box(Vector3i.ZERO, Vector3i(3, 1, 3)); Sim.step(); var r := fill(Vector3i.ZERO)
	var fab := put("fabricator", 2, 0, 2); var fab2 := put("fabricator_mk2", 5, 0, 2); var smelt := put("smelter", 2, 0, 5); var gal := put("galley", 5, 0, 5)
	T.check(fab.recipes().has("pipe") and not fab.recipes().has("battery_cell_li") and not fab.recipes().has("glass"), "recipes by station and tier")
	T.check(fab2.recipes().has("battery_cell_li") and gal.recipes() == ["cooked_fish", "kelp_stew"], "tier 1 and galley lists")
	power([fab, fab2, smelt, gal]); var bag := Inventory.new(10); bag.add("steel_plate", 5); bag.add("ore_iron", 20)
	T.check(not fab.start("pipe", bag, 6) and bag.count("steel_plate") == 5, "cannot overspend"); T.check(fab.start("pipe", bag, 2) and bag.count("steel_plate") == 3, "pays at once")
	run_for(3.4); T.check(fab.inventory().count("pipe") == 6 and fab.active, "first batch done, second running")
	fab.cancel(0, bag); T.check(bag.count("steel_plate") == 4 and fab.queue.is_empty(), "cancel refunds what is left")
	Sim.step(); T.check(fab.status == "Nothing queued", "idle says so")
	var co2 := r.mix.n[Defs.Gas.CO2]; var t0 := r.temp
	smelt.start("steel_plate", bag, 8); run_for(50.0)
	T.check(smelt.inventory().count("steel_plate") == 16, "smelter made steel"); T.check(r.mix.n[Defs.Gas.CO2] - co2 > 3.0, "smelter gives off CO2: %.1f mol" % (r.mix.n[Defs.Gas.CO2] - co2))
	T.check(r.temp > t0 + 0.05, "smelter heats the room: %+.2f K" % (r.temp - t0))
	# half the power, half the speed
	bag.add("steel_plate", 40); bag.add("copper_wire", 40); fab.start("mechanical_parts", bag, 1); Sim.step()
	var weak := put("battery_small", 6, 0, 6); weak.state.charge = 3.0e6; bank.on = false; weak.def = weak.def.duplicate(); weak.def.rate = 565.0; wire(weak, fab)
	Sim.step(); var p0: float = fab.progress; run_for(1.0); T.near(fab.progress - p0, 0.125, 0.02, "half power, half speed"); T.check(fab.status == "Low power", "low power says so")
	bank.on = true; run_for(5.0)
	# tray full
	for i in fab.inventory().slots.size(): fab.inventory().slots[i] = {"id": "salvage", "count": 30}
	fab.start("pipe", bag, 1); run_for(4.0); T.check(fab.status == "Tray is full" and fab.queue.size() == 1 and fab.demand(0) < 50.0, "full tray waits")
	fab.inventory().slots[0] = {}; run_for(0.5); T.check(fab.inventory().count("pipe") == 6 and fab.queue.is_empty(), "and delivers when emptied")
	bag.add("mechanical_parts", 2); fab.inventory().slots[1] = {}; T.check(fab.start("bottle_small", bag), "bottle starts"); run_for(9.0)
	var made := fab.inventory().slots.filter(func(x: Dictionary) -> bool: return x.get("id", "") == "bottle_small")
	T.check(made.size() == 1 and made[0].has("meta") and GasMix.from_data(made[0].meta.mix).total() == 0.0, "new bottle is empty but ready to fill")
	r.water = r.volume; run_for(0.3); T.check(fab.status == "Under water" and fab.demand(0) == 0.0, "flooded: " + fab.status)

func algae_and_miner() -> void:
	print(" algae and miner")
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var r := fill(Vector3i.ZERO); r.mix.add(Defs.Gas.CO2, 30.0)
	var al := put("algae_tank", 2, 0, 2); var tank := put("tank_water", 4, 0, 2); power([al]); run_for(0.5)
	T.check(al.status == "No water in the pipe", "algae wants water: " + al.status); wire(al, tank, "water", 0); Sim.step(); tank.net(0).water = 1.0
	var co2 := r.mix.n[Defs.Gas.CO2]; var o2 := r.mix.n[Defs.Gas.O2]
	run_for(1500.0, 0.25); var ate: float = co2 - r.mix.n[Defs.Gas.CO2]
	T.check(ate > 3.0 and ate < 8.0, "algae ate %.1f mol CO2 in 25 min" % ate); T.near(r.mix.n[Defs.Gas.O2] - o2, ate, 0.05, "one O2 for each CO2")
	T.check(al.inventory().count("algae_bar") >= 1, "bars grew: %d, culture %.2f" % [al.bars(), al.state.culture])
	var you := Body.new(); al.on_use(you, "alt_interact"); T.check(you.inventory.count("algae_bar") >= 1 and al.bars() == 0, "harvest by hand")
	bank.on = false; run_for(1.0); T.check(not al.active and al.status.begins_with("No light"), al.status)
	reset(-WorldGen.height(60, 60))
	var m := put("auto_miner", 60, 0, 60); var bat := put("battery_bank", 64, 0, 60); bat.state.charge = 2.8e7; wire(bat, m); run_for(95.0)
	var n := 0
	for id in WorldGen.ore_table(60, 60): n += m.inventory().count(id)
	T.check(n == 10, "miner brought up %d lumps: %s" % [n, m.readouts()[0].value]); m.on_use(you, "alt_interact"); T.check(m.inventory().is_empty(), "hopper emptied by hand")
	for i in m.inventory().slots.size(): m.inventory().slots[i] = {"id": "salvage", "count": 30}
	run_for(0.3); T.check(m.status == "Hopper is full" and m.demand(0) < 50.0, m.status)
	you.free()

func sensors() -> void:
	print(" monitor and alarm")
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var r := fill(Vector3i.ZERO)
	var mon := put("wall_monitor", 1, 1.4, 0.05); var al := put("alarm", 2, 1.8, 0.05); power([mon, al]); run_for(1.0); alarms.clear()
	T.near(mon.logic_get("o2"), 21.3, 0.4, "monitor reads oxygen"); T.near(mon.logic_get("sea"), Ocean.pressure(-24.0), 1.0, "monitor knows the sea at floor level")
	T.check(al.level() == 0 and alarms.is_empty(), "quiet room, quiet alarm")
	r.mix.add(Defs.Gas.CO2, 40.0); run_for(0.5); var id := "alarm_%d_co2" % al.uid
	T.check(alarms.get(id, [0])[0] == 1, "CO2 caution: %s" % [alarms.get(id)]); r.mix.add(Defs.Gas.CO2, 80.0); run_for(0.5); T.check(alarms.get(id, [0])[0] == 2 and al.active, "CO2 danger")
	r.mix.n[Defs.Gas.CO2] = 0.0; run_for(5.0); T.check(alarms.get(id, [9])[0] == 0, "CO2 clears")
	r.mix.n[Defs.Gas.O2] *= 0.7; run_for(0.5); T.check(alarms.get("alarm_%d_o2" % al.uid, [0])[0] == 1, "low oxygen")
	r.water = 2.0; run_for(0.5); T.check(alarms.get("alarm_%d_water" % al.uid, [0])[0] == 1, "water on the floor"); r.water = 0.0
	fill(Vector3i.ZERO); run_for(60.0); alarms.clear(); r.mix.take_fraction(0.2); run_for(0.5); T.check(alarms.get("alarm_%d_pressure" % al.uid, [0])[0] == 1, "pressure change: %s" % [alarms])
	bank.on = false; run_for(0.5); T.check(is_nan(mon.logic_get("o2")) and mon.logic_get("Power") == 0.0, "dead sensor gives no number")
	T.check(al.level() == 0 and alarms["alarm_%d_pressure" % al.uid][0] == 0, "alarm without power is silent and cleared")

func doors() -> void:
	print(" door actuator")
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 1)); var k := Structure.face_key(Vector3i.ZERO, Vector3i(1, 0, 0)); s.set_panel(k, "door"); Sim.step()
	fill(Vector3i.ZERO); fill(Vector3i(1, 0, 0), 180.0)
	var act := put("door_actuator", 2, 2, 0.05); power([act]); run_for(0.5); T.check(act.status == "", "finds the door: " + act.status)
	act.set_control("open", true); run_for(0.5); T.check(not s.panels[k].open and act.status.begins_with("Interlock"), act.status)
	act.set_control("interlock", false); run_for(0.3); T.check(s.panels[k].open and act.logic_get("is_open") == 1.0, "opens when told to")
	act.logic_set("open", 0.0); run_for(0.3); T.check(not s.panels[k].open, "logic closes it"); s.set_open(k, true); run_for(0.5); T.check(s.panels[k].open, "a door moved by hand stays")
	var far := put("door_actuator", 2, 2, 0.05); s.remove_panel(k); wire(bank, far); run_for(1.5); T.check(far.status == "No door or hatch within 4 m", far.status)

## Room 0..1 is the base, cell 2 the lock, the sea is beyond its far wall.
func lock(depth: float, base_kpa: float) -> Array:
	reset(depth); box(Vector3i.ZERO, Vector3i(3, 1, 2)); var inner := Structure.face_key(Vector3i(1, 0, 0), Vector3i(1, 0, 0)); var outer := Structure.face_key(Vector3i(2, 0, 0), Vector3i(1, 0, 0))
	s.set_panel(inner, "door"); s.set_panel(outer, "door"); s.set_panel(Structure.face_key(Vector3i(2, 0, 0), Vector3i(0, 0, 1)), "hull_syn"); s.set_panel(Structure.face_key(Vector3i(1, 0, 1), Vector3i(1, 0, 0)), "hull_syn"); Sim.step()
	fill(Vector3i.ZERO, base_kpa); fill(Vector3i(2, 0, 0), base_kpa); fill(Vector3i(2, 0, 1), base_kpa)
	var a := put("airlock_panel", 6.2, 1.3, 0.05); power([a]); a.set_control("auto_rest", false); run_for(1.5)
	return [a, inner, outer]

func airlock_sea() -> void:
	for depth: float in [24.0, 90.0]:
		print(" airlock, one atmosphere to the sea at %d m" % int(depth))
		var l := lock(depth, Defs.ATM); var a: Device = l[0]; var inner: Panel3 = s.panels[l[1]]; var outer: Panel3 = s.panels[l[2]]
		T.check(a.status == "" and a.state.inner == l[1] and a.state.outer == l[2], "knows inside from outside: " + a.status)
		var base := at(Vector3i.ZERO); var cell := at(Vector3i(2, 0, 0)); var moles := base.mix.total() + cell.mix.total()
		s.set_open(l[1], true); run_for(0.3); T.check(outer.locked and not inner.locked, "outer door is locked while the inner one is open")
		T.check(a.start("out") == "", "cycle starts"); run_for(0.3); T.check(not inner.open and inner.locked and outer.locked, "both shut and locked")
		var t := until(func() -> bool: return not a.cycling(), 120.0)
		T.check(outer.open and not inner.open and inner.locked and a.state.side == "out", "out in %.0f s" % t); print("   out in %.0f s, lock %.0f kPa" % [t, cell.pressure()]); T.near(cell.pressure_at(0.1), Ocean.pressure(-depth + 0.1), 6.0, "lock matches the sea")
		T.near(base.pressure(), Defs.ATM, 1.5, "base did not notice"); run_for(5.0); T.check(cell.water > cell.volume * 0.5, "lock is full of water")
		T.check(a.start("in") == "", "return starts"); t = until(func() -> bool: return not a.cycling(), 240.0)
		T.check(inner.open and not outer.open and outer.locked and cell.water < 0.03, "in in %.0f s, %d L left" % [t, int(cell.water * 1000)]); T.check(t < 90.0, "and it does not take forever"); print("   in in %.0f s, pump wants %d W at most" % [t, int(1200.0 * (1.0 + (Ocean.pressure(-depth) - 101.0) / 1500.0))])
		run_for(3.0); T.near(cell.pressure(), base.pressure(), 1.0, "lock and base agree"); T.check(base.pressure() > 85.0 and base.pressure() < 106.0, "base pressure after a round trip %.1f kPa" % base.pressure())
		T.check(base.water < 0.05, "base stayed dry"); print("   gas kept: %d%%" % int(100.0 * (base.mix.total() + cell.mix.total()) / moles))
	# power fails half way, the release gets you out
	var l := lock(24.0, Defs.ATM); var a: Device = l[0]; a.start("out"); run_for(4.0); bank.on = false; run_for(2.0)
	T.check(a.cycling() and a.status.begins_with("No power"), a.status); a.release(); run_for(0.2)
	T.check(not s.panels[l[1]].locked and not s.panels[l[2]].locked and s.set_open(l[1], true), "release frees the doors without power"); run_for(1.0); T.check(s.panels[l[1]].open, "and the interlock lets go")
	# a person: helmet warning, then the same key twice; the lock tidies up behind you
	l = lock(24.0, Defs.ATM); a = l[0]; var you := Body.new(); you.suit.helmet = false; toasts.clear()
	T.check(a.use_text("interact") == "Go out", "prompt"); a.on_use(you, "interact"); T.check(not a.cycling() and toasts.size() == 1, "warns about the helmet: %s" % [toasts])
	you.free(); a.start("out"); until(func() -> bool: return not a.cycling(), 60.0); a.set_control("auto_rest", true); run_for(47.0); T.check(a.cycling() and a.state.goal == "in", "empty lock drains itself")
	until(func() -> bool: return not a.cycling(), 90.0); run_for(15.0); T.check(not s.panels[l[1]].open and not s.panels[l[2]].locked, "then rests shut, and the outer door opens by hand")
	s.set_open(l[2], true); run_for(8.0); T.check(a.state.side == "out" and at(Vector3i.ZERO).water < 0.01, "hand entry floods only the lock"); T.check(a.start("in") == "", "and cycles in"); until(func() -> bool: return not a.cycling(), 90.0); T.check(s.panels[l[1]].open, "inside again")
	s.set_panel(l[2], "hull_syn"); run_for(1.5); T.check(a.status.begins_with("Needs two doors"), a.status)
	l = lock(24.0, Defs.ATM); a = l[0]; a.start("out"); until(func() -> bool: return not a.cycling(), 60.0); a.start("in"); run_for(6.0); var base := at(Vector3i.ZERO); base.water = base.volume; base.p_full = Ocean.pressure(-24.0)
	var t := until(func() -> bool: return not a.cycling(), 60.0); T.check(s.panels[l[1]].open and not s.panels[l[2]].open, "a base that floods meanwhile is matched as a wet side, %.0f s" % t)

func airlock_deep() -> void:
	print(" airlock, ambient base to deeper pressure")
	var l := lock(60.0, Ocean.pressure(-60.0) - 30.0); var a: Device = l[0]; a.start("out"); var t := until(func() -> bool: return not a.cycling(), 60.0)
	T.check(s.panels[l[2]].open and at(Vector3i.ZERO).water < 0.01, "ambient base to the sea in %.0f s" % t); a.start("in"); t = until(func() -> bool: return not a.cycling(), 90.0)
	T.check(s.panels[l[1]].open and at(Vector3i(2, 0, 0)).water < 0.03, "and back in %.0f s" % t); T.near(at(Vector3i.ZERO).pressure(), Ocean.pressure(-60.0) - 30.0, 25.0, "base keeps its pressure")
	# a dry room at one atmosphere next to a dry room at ambient pressure
	reset(40); box(Vector3i.ZERO, Vector3i(5, 1, 2)); var ks := []
	for x: int in [1, 2]: for z in 2:
		var k := Structure.face_key(Vector3i(x, 0, z), Vector3i(1, 0, 0)); s.set_panel(k, "door" if z == 0 else "hull_syn"); ks.append(k)
	s.set_panel(Structure.face_key(Vector3i(2, 0, 0), Vector3i(0, 0, 1)), "hull_syn"); Sim.step()
	var low := fill(Vector3i.ZERO, Defs.ATM); var deep := fill(Vector3i(3, 0, 0), 500.0, 293.0, [0.1, 0.4, 0, 0.5]); fill(Vector3i(2, 0, 0), Defs.ATM); fill(Vector3i(2, 0, 1), Defs.ATM)
	a = put("airlock_panel", 6.2, 1.3, 0.05); power([a]); a.set_control("auto_rest", false); run_for(1.5)
	T.check(a.state.inner == ks[0] and a.state.outer == ks[2], "the deeper room is outside")
	a.start("out"); t = until(func() -> bool: return not a.cycling(), 60.0); T.check(s.panels[ks[2]].open and at(Vector3i(2, 0, 0)).water < 0.01, "compressed to %.0f kPa in %.0f s" % [at(Vector3i(2, 0, 0)).pressure(), t]); print("   up in %.0f s" % t); T.near(low.pressure(), Defs.ATM, 1.5, "low side untouched")
	a.start("in"); t = until(func() -> bool: return not a.cycling(), 90.0); T.check(s.panels[ks[0]].open, "decompressed in %.0f s" % t); print("   down in %.0f s" % t)
	T.near(low.pressure(), Defs.ATM, 3.0, "the excess went back, not into the base"); T.near(deep.pressure(), 500.0, 8.0, "the deep room has its gas back")

## Somebody in the lock with loaded blood: eased up along the ceiling, told why, never trapped.
class Diver:
	extends Node3D
	var physio := Physiology.new()
	var suit := Suit.new()
	var dead := false
	func breathe(dt: float) -> void:
		var m := Sim.sample(global_position + Vector3.UP); physio.water = 90.0; physio.food = 90.0; physio.core_temp = Physiology.T_WELL
		physio.step(dt, suit.breath(m), m, 0.1, 0.9); suit.consume(dt, physio.breathing_lpm(), m)
func _diver(loaded_kpa: float, minutes: float, home_kpa: float) -> Diver:
	var d := Diver.new(); d.suit.helmet = true; d.suit.gear.tank = Suit.filled("bottle_twin", [0.21, 0.35, 0.0, 0.44], 30000.0); add_child(d); d.global_position = s.to_world(Vector3(6.2, 0.6, 1.3))
	d.physio.saturate(home_kpa, 0.4, 0.35); d.physio._fresh = false; var m := Medium.new(); m.wet = true; m.pressure = loaded_kpa; m.temp = 305.0
	for i in int(minutes * 120.0): d.physio.step(0.5, {"source": "tank", "o2": 70.0, "n2": (loaded_kpa - 70.0) * 0.35, "he": (loaded_kpa - 70.0) * 0.65, "co2": 0.0, "h2": 0.0, "pressure": loaded_kpa}, m, 0.1, 0.9); d.physio.lung = 0.0
	Game.player = d; return d
var _worst := 0.0                         ## highest supersaturation of the last rides
func _ride(a: Device, d: Diver, limit: float, until_status := "-") -> float:
	var t := 0.0
	while a.cycling() and t < limit and not a.status.begins_with(until_status): Sim.step(0.1); d.breathe(0.1); t += 0.1; _worst = maxf(_worst, d.physio.supersaturation())
	return t
func _wet_lock(depth: float, base_kpa: float) -> Array:
	var l := lock(depth, base_kpa); s.set_panel(l[1], "door_ti"); s.set_panel(l[2], "door_ti"); run_for(1.5); (l[0] as Device).start("out"); until(func() -> bool: return not l[0].cycling(), 120.0); return l
func airlock_blood() -> void:
	print(" airlock, loaded blood"); var was: Variant = Game.player; var kpa := 344.0; var depth := 90.0; var deep := Ocean.pressure(-depth)
	# nobody inside, a clear diver, a loaded one
	var l := _wet_lock(depth, kpa); var a: Device = l[0]; a.start("in"); var plain := until(func() -> bool: return not a.cycling(), 120.0)
	l = _wet_lock(depth, kpa); a = l[0]; var d := _diver(kpa, 0.0, kpa); toasts.clear(); a.on_use(d, "interact"); var t := _ride(a, d, 120.0)
	T.near(t, plain, 0.25, "a clear diver cycles as fast as an empty lock (%.1f s)" % plain); T.check(toasts.is_empty(), "and is told nothing"); d.free(); Game.player = null
	l = _wet_lock(depth, kpa); a = l[0]; d = _diver(deep, 7.0, kpa); T.check(d.physio.ceiling_kpa() > kpa + 100.0, "seven minutes at %d m load the blood (%.0f kPa)" % [int(depth), d.physio.ceiling_kpa()])
	toasts.clear(); var hint: String = a._risk(d, "in"); T.check(hint.begins_with("Your blood is loaded. The lock brings you in slowly, "), "the window says so first: " + hint); a.on_use(d, "interact"); T.check(a.cycling(), "one press is enough"); _worst = 0.0
	_ride(a, d, 8.0); var told := float(a.get("_ease_left")); T.check(a.status.begins_with("Easing the pressure for your blood, 0:") and a.status.ends_with("Stay on your bottle"), "says why, how long and what to breathe: " + a.status); T.check(toasts.size() == 1, "and once in a message: %s" % [toasts])
	t = _ride(a, d, 300.0); T.check(s.panels[l[1]].open and t > 5.0 and t < 120.0 and _worst <= 1.0 and d.physio.bends < 0.001, "in after %.0f s, ratio never over %.2f" % [t, _worst]); T.near(t, told, 8.0, "as long as it said (%.0f s)" % told); d.free()
	# how long after four minutes at the vents, by the cabin's pressure
	var waits := []
	for cabin: float in [Defs.ATM, 344.0, 500.0]:
		l = _wet_lock(230.0, cabin); a = l[0]; d = _diver(Ocean.pressure(-230.0), 4.0, cabin); d.suit.gear.tank2 = Suit.filled("bottle_small", [1.0], 20000.0); d.suit.gear.breather = {"id": "rebreather", "count": 1}
		a.on_use(d, "interact"); _worst = 0.0; waits.append(_ride(a, d, 600.0)); T.check(s.panels[l[1]].open and _worst <= 1.0 and d.physio.bends < 0.001, "from 230 m into %d kPa: %.0f s, ratio %.2f" % [int(cabin), waits.back(), _worst]); print("   230 m into %d kPa: %.0f s" % [int(cabin), waits.back()]); d.free()
	T.check(waits[2] < waits[1] and waits[1] < waits[0] and waits[1] < 150.0, "a higher cabin pressure is a shorter wait: %s" % [waits])
	# save and load half way
	l = _wet_lock(depth, kpa); a = l[0]; d = _diver(deep, 7.0, kpa); a.on_use(d, "interact"); _ride(a, d, 10.0); var held := at(Vector3i(2, 0, 0)).pressure()
	Sim.from_data(bytes_to_var(var_to_bytes(Sim.to_data()))); s = Sim.base; a = s.devices[a.uid]; bank = s.devices[bank.uid]; Sim.step(0.1); d.breathe(0.1); T.near(at(Vector3i(2, 0, 0)).pressure(), held, 25.0, "a loaded save keeps the pressure")
	_ride(a, d, 300.0); T.check(s.panels[l[1]].open and d.physio.bends < 0.001, "and finishes, unhurt"); d.free()
	# power fails: held, said, and both ways out work by hand
	for way: int in [2, 1]:
		l = _wet_lock(depth, kpa); a = l[0]; d = _diver(deep, 7.0, kpa); a.on_use(d, "interact"); _ride(a, d, 10.0); bank.on = false; run_for(1.0); held = at(Vector3i(2, 0, 0)).pressure(); run_for(5.0)
		T.check(a.status.begins_with("No power") and absf(at(Vector3i(2, 0, 0)).pressure() - held) < 5.0, "without power the pressure is held: " + a.status)
		a.on_use(d, "interact"); T.check(not a.cycling() and s.set_open(l[way], true), "one press releases, and the %s door opens by hand" % ("outer" if way == 2 else "inner")); run_for(20.0)
		if way == 2: T.near(at(Vector3i(2, 0, 0)).pressure_at(0.1), Ocean.pressure(-depth + 0.1), 15.0, "back to the pressure of the sea")
		d.free()
	# the bottle runs dry: told to leave, and can; a base without gas in the lock still gets a diver in
	l = _wet_lock(180.0, kpa); a = l[0]; d = _diver(Ocean.pressure(-180.0), 4.0, kpa); d.suit.gear.tank = Suit.filled("bottle_small", [0.21, 0.79], 100.0); d.suit.gear.tank2 = {}; a.on_use(d, "interact"); _ride(a, d, 20.0, "Nothing"); _ride(a, d, 1.0)
	T.check(a.status == "Nothing to breathe. Use the emergency release", a.status); a.on_use(d, "interact"); T.check(not a.cycling() and s.set_open(l[1], true), "the release opens the way in"); d.free()
	l = _wet_lock(depth, kpa); a = l[0]; d = _diver(deep, 7.0, kpa); at(Vector3i(2, 0, 0)).mix.take_fraction(1.0); run_for(3.0); a.on_use(d, "interact"); _worst = 0.0; t = _ride(a, d, 300.0); T.check(s.panels[l[1]].open and _worst <= 1.03 and d.physio.bends < 0.01, "a lock that lost its gas still eases (%.0f s, %.2f)" % [t, _worst]); d.free()
	# a torn lock says so instead of counting for ever
	l = _wet_lock(depth, kpa); a = l[0]; d = _diver(deep, 7.0, kpa); a.on_use(d, "interact"); _ride(a, d, 5.0); s.damage_panel(Structure.face_key(Vector3i(2, 0, 0), Vector3i(0, 0, -1)), 2.0); _ride(a, d, 40.0)
	T.check(not a.cycling() and not s.panels[l[2]].locked and not s.panels[l[1]].locked, "a torn lock lets go of its doors: " + a.status); d.free()
	# a small leak
	l = _wet_lock(depth, kpa); a = l[0]; d = _diver(deep, 7.0, kpa); a.on_use(d, "interact"); s.damage_panel(Structure.face_key(Vector3i(2, 0, 0), Vector3i(0, 0, -1)), 0.55); t = _ride(a, d, 200.0); T.check(not a.cycling() or a.status.begins_with("Not getting"), "a leaking one finishes or says it cannot: %.0f s %s" % [t, a.status]); a.release(); T.check(s.set_open(l[2], true), "and lets go"); d.free()
	Game.player = was

func chip() -> void:
	print(" chip language")
	var vm := LogicVM.new(); var bad := {"foo r1": "Line 1: unknown instruction", "\n\nadd r1 2": "Line 3: 'add' takes 3", "move r16 1": "Line 1: 'r16' is not a register", "jump nowhere": "'nowhere' is not a label",
		"alias x r1\nalias x r2": "Line 2: 'x' is already used", "move r0 \"abc": "Line 1: a quote", "define 9a 3": "not a usable name", "\n".repeat(128) + "yield": "Line 129", "alias add r1": "reserved word", "read 5 mon o2": "'5' is not a register"}
	for src: String in bad: T.check(vm.compile(src).contains(bad[src]), "error for %s: %s" % [src.strip_edges().left(20), vm.compile(src)])
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); fill(Vector3i.ZERO); var c := put("logic_chip", 1, 1.4, 0.05); power([c])
	c.state.source = "define N 10\nalias sum r5\nmove r0 0\nmove sum 0\nloop: add r0 r0 1\nadd sum sum r0\njlt r0 N loop\ncall twice\nwrite self out sum\nhalt\ntwice:\nmul sum sum 2\nret"
	T.check(c.compile() == "", "compiles: " + c.vm.error); run_for(0.5); T.near(c.state.out, 110.0, 0.0, "loops, calls, constants"); T.check(c.vm.halted and c.status == "Program finished", c.status)
	c.state.source = "a: add r0 r0 1\njump a"; c.compile(); var us := Time.get_ticks_usec(); run_for(1.0); us = Time.get_ticks_usec() - us
	T.check(c.vm.executed == LogicVM.BUDGET and c.vm.reg(0) > 500.0, "an endless loop is cut off each step: %d steps, %d us a step in all" % [int(c.vm.reg(0)), us / 10])
	c.state.source = "add r0 r0 1\nsleep 1\n"; c.compile(); run_for(5.05); T.near(c.vm.reg(0), 5.0, 1.0, "sleep")
	c.state.source = "div r1 1 0\nisnan r2 r1\nmove r3 7\njgt r1 0 no\nmove r3 8\nno: write self out r1\nselect r4 r2 3 4\nclamp r6 50 0 20\nmod r7 -1 5\nhalt"; c.compile(); c.state.out = 5.0; run_for(0.2)
	T.check(c.vm.reg(2) == 1.0 and c.vm.reg(3) == 8.0 and c.state.out == 5.0 and c.vm.reg(4) == 3.0 and c.vm.reg(6) == 20.0 and c.vm.reg(7) == 4.0, "nan never jumps and is never written")
	c.state.source = "yield\nread r0 pump water"; c.compile(); run_for(0.5); T.check(c.status == "Line 2: no device 'pump' in reach" and not c.active, c.status)
	var p := put("bilge_pump", 3, 0, 3); p.label = "Pump"; wire(bank, p); at(Vector3i.ZERO).water = 0.01; run_for(4.0); T.check(c.vm.fault == "" and c.status == "", "starts again once the machine is there: " + c.status)
	c.state.source = "write pump on 0\nwrite pump nonsense 1"; c.compile(); run_for(0.3); T.check(not p.on and c.status.contains("has no 'nonsense'"), c.status)
	# reach: a second circuit is out of reach until a data cable joins it
	var other := put("battery_small", 4, 0, 4); var lamp := put("light_wall", 4, 2, 0.05); wire(other, lamp); var mon := put("wall_monitor", 4, 1, 0.05); wire(other, mon); run_for(0.2)
	T.check(not c.data_devices().has(lamp), "other circuit is out of reach"); wire(c, mon, "data", 0); run_for(0.2); T.check(c.data_devices().has(mon) and c.data_devices().has(lamp), "a data cable bridges it")
	T.check(c.device_name(lamp) == "wall_lamp" and c.find_device("Pump") == p, "names"); var lamp2 := put("light_wall", 4.5, 2, 0.05); wire(lamp, lamp2); run_for(0.2); T.check(c.device_name(lamp2) == "wall_lamp_2", "second lamp gets a number")
	var got := []
	for h in LogicVM.HELP: if not vm.compile("name:\nalias mon x\nalias vent y\n" + (h[0] as String) + "\nret").begins_with("Line 4: unknown"): got.append(h)
	T.check(got.size() == LogicVM.HELP.size(), "help only shows real instructions")

func rules() -> void:
	print(" rules")
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var r := fill(Vector3i.ZERO); var c := put("logic_chip", 1, 1.4, 0.05); var mon := put("wall_monitor", 2, 1.4, 0.05); var lamp := put("light_wall", 3, 2, 0.05); power([c, mon, lamp])
	c.state.rules = [{"on": true, "when": [{"dev": mon.uid, "key": "co2", "op": ">", "value": 1.0, "band": 0.4}, {"dev": mon.uid, "key": "o2", "op": ">", "value": 10.0}], "then": [{"dev": lamp.uid, "key": "brightness", "value": 40.0}], "else": [{"dev": lamp.uid, "key": "brightness", "value": 90.0}]}]
	run_for(0.5); T.check(lamp.settings.brightness == 90.0, "else branch"); var set_co2 := func(kpa: float) -> void: r.mix.n[Defs.Gas.CO2] = kpa * r.volume / (Defs.R * r.temp)
	set_co2.call(1.1); run_for(0.3); T.check(lamp.settings.brightness == 40.0, "rule fires"); set_co2.call(0.8); run_for(0.3); T.check(lamp.settings.brightness == 40.0, "hysteresis holds")
	set_co2.call(0.5); run_for(0.3); T.check(lamp.settings.brightness == 90.0, "and lets go"); lamp.settings.brightness = 10.0; run_for(1.5); T.check(lamp.settings.brightness == 90.0, "rule holds its output")
	T.check(c.rule_text(c.state.rules[0]) == "If Air monitor.co2 > 1 and Air monitor.o2 > 10 then Wall lamp.brightness = 40 else Wall lamp.brightness = 90", c.rule_text(c.state.rules[0]))
	s.remove_device(lamp.uid); run_for(1.5); T.check(c.status == "A machine in a rule is out of reach", c.status)

func example(id: String) -> String:
	for e in LogicVM.EXAMPLES: if e.id == id: return e.source
	return ""
func program(id: String, more: Array) -> Device:
	var c := put("logic_chip", 1, 1.4, 0.05); power([c] + more); c.state.source = example(id)
	T.check(c.compile() == "", "%s compiles: %s" % [id, c.vm.error])
	return c

func examples() -> void:
	print(" example programs")
	T.check(LogicVM.EXAMPLES.size() == 5, "five examples")
	# oxygen
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var r := fill(Vector3i.ZERO, 95.0, 293.0, [0.17, 0.83]); var mon := put("wall_monitor", 2, 1.4, 0.05); var vent := put("room_vent", 3, 1.4, 0.05); var tank := put("tank_gas", 4, 0, 4)
	var c := program("keep_oxygen", [mon, vent]); wire(tank, vent, "gas", 1); Sim.step(); tank.net(0).mix = GasMix.at_pressure([1.0], 4000.0, tank.net(0).volume); run_for(120.0)
	T.check(r.partial(0) > 20.4 and r.partial(0) < 23.0 and c.status == "", "oxygen held at %.1f kPa, %s" % [r.partial(0), c.status]); r.mix.remove(0, 60.0); run_for(120.0); T.check(r.partial(0) > 20.4 and r.partial(0) < 23.0, "and topped up again: %.1f" % r.partial(0))
	# CO2
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); r = fill(Vector3i.ZERO); mon = put("wall_monitor", 2, 1.4, 0.05); var scrub := put("scrubber_lime", 3, 1.4, 0.05); var al := put("alarm", 4, 2, 0.05); c = program("scrub_co2", [mon, scrub, al]); run_for(3.0)
	T.check(not scrub.on, "scrubber rests in fresh air: " + c.status); r.mix.add(Defs.Gas.CO2, 80.0); run_for(1.5); T.check(scrub.on and al.level() > 0, "runs when stale and calls the alarm"); r.mix.n[2] = 0.4 * r.volume / (Defs.R * r.temp); run_for(1.5); T.check(scrub.on, "keeps on in between"); r.mix.n[2] = 0.0; run_for(1.5); T.check(not scrub.on, "off when clean")
	# load shedding
	reset(24); box(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); fill(Vector3i.ZERO); var lamp := put("light_wall", 2, 2, 0.05); var bat := put("battery_small", 4, 0, 4); c = program("shed_load", [lamp, bat]); bank.on = false; bat.state.charge = 3.6e6 * 0.8; run_for(3.0)
	T.check(lamp.on, "lamp on with a good battery: " + c.status); bat.state.charge = 3.6e6 * 0.2; run_for(3.0); T.check(not lamp.on, "shed at 20%"); bat.state.charge = 3.6e6 * 0.4; run_for(3.0); T.check(not lamp.on, "still off at 40%"); bat.state.charge = 3.6e6 * 0.9; run_for(3.0); T.check(lamp.on, "back at 90%")
	# moon pool
	reset(40); box(Vector3i.ZERO, Vector3i(2, 1, 2)); s.set_panel(Structure.face_key(Vector3i(1, 0, 1), Vector3i(0, -1, 0)), "moonpool"); Sim.step(); var sea := Ocean.pressure(-40.0); r = fill(Vector3i.ZERO, sea - 12.0)
	mon = put("wall_monitor", 2, 1.4, 0.05); vent = put("room_vent", 3, 1.4, 0.05); tank = put("tank_gas", 1, 0, 4); c = program("moon_pool", [mon, vent]); wire(tank, vent, "gas", 1); Sim.step(); tank.net(0).mix = GasMix.air(5000.0, tank.net(0).volume); run_for(90.0)
	T.check(r.water_depth() < 0.07 and c.status == "", "pool held, %.0f cm of water, %s" % [r.water_depth() * 100.0, c.status]); var used := tank.net(0).mix.total(); run_for(60.0); T.check(used - tank.net(0).mix.total() < 25.0, "without bubbling the tank away: %.1f mol a minute" % (used - tank.net(0).mix.total()))
	s.xform.origin.y -= 1.5; run_for(60.0); T.check(r.water_depth() < 0.07, "follows a 1.5 m tide: %.0f cm" % (r.water_depth() * 100.0))
	# airlock safety
	var l := lock(24.0, Defs.ATM); s.remove_device(l[0].uid); var ai := put("door_actuator", 5.2, 1.8, 0.05); var ao := put("door_actuator", 7.3, 1.8, 0.05); ai.label = "Inner door"; ao.label = "Outer door"; mon = put("wall_monitor", 6.2, 1.4, 0.05); s.remove_device(bank.uid); c = program("airlock_safety", [ai, ao, mon]); for k in [l[1], l[2]]: s.panels[k].locked = false
	run_for(1.0); T.check(ai.panel() == s.panels[l[1]] and ao.panel() == s.panels[l[2]], "each actuator has its door"); s.set_open(l[1], true); run_for(1.0); T.check(s.panels[l[1]].open, "one open door is fine: " + c.status)
	s.set_open(l[2], true); run_for(1.0); T.check(not s.panels[l[2]].open, "the second is shut at once"); run_for(4.0); T.check(not s.panels[l[1]].open, "and the inner one against the water"); T.check(at(Vector3i.ZERO).water < 6.0, "base took %.1f m3" % at(Vector3i.ZERO).water)

func overview() -> void:
	print(" console, lamp, locker, sonar")
	reset(24); box(Vector3i.ZERO, Vector3i(3, 1, 2)); Sim.step(); fill(Vector3i.ZERO); var con := put("console", 2, 0, 2); var tank := put("tank_gas", 4, 0, 4); var tank2 := put("tank_gas", 5, 0, 4); var lamp := put("light_ceiling", 3, 2.5, 2); var son := put("sonar_station", 6, 0, 2); var box_ := put("locker", 6, 0, 4)
	power([con, lamp, son]); wire(tank, tank2, "gas"); Sim.step(); tank.net(0).mix = GasMix.at_pressure([0.3, 0.7], 900.0, tank.net(0).volume); run_for(1.0)
	T.check(con.rooms().size() == 1 and con.circuits().size() == 1 and con.pipes().size() == 1 and con.tanks().size() == 2, "console sees everything")
	for row in con.readouts(): print("   %s: %s %s" % [row.label, row.value if row.value is String else String.num(row.value, 2), row.unit])
	T.check(con.faults().is_empty(), "no faults: %s" % [con.faults().map(func(f: Dictionary) -> String: return f.name + ": " + f.text)]); T.near(con.logic_get("battery"), 69.0, 2.0, "battery share for programs")
	T.near(lamp.level(), 1.0, 0.01, "lamp is lit"); lamp.on_use(null, "interact"); run_for(0.2); T.check(not lamp.active and lamp.demand(0) == 0.0, "switch works"); lamp.on = true; lamp.set_control("brightness", 50.0); T.near(lamp.demand(0), 22.5, 0.01, "dimmed lamp draws less")
	box_.inventory().add("steel_plate", 70); T.check(box_.used() == 2 and box_.inventory().slots.size() == 24, "locker holds things"); T.check(son.active and son.range_m() == 500.0, "sonar sweeps: %s" % son.readouts()[0].value)

func saving() -> void:
	print(" save and load")
	reset(24); box(Vector3i.ZERO, Vector3i(3, 1, 2)); Sim.step(); fill(Vector3i.ZERO); var fab := put("fabricator", 2, 0, 2); var c := put("logic_chip", 1, 1.4, 0.05); var lk := put("locker", 6, 0, 4); power([fab, c])
	var bag := Inventory.new(5); bag.add("steel_plate", 9); fab.start("pipe", bag, 3); c.state.source = "add r0 r0 1\nsleep 1"; c.compile(); lk.inventory().add("glass", 7); run_for(4.0)
	var reg: float = c.vm.reg(0); Sim.from_data(bytes_to_var(var_to_bytes(Sim.to_data()))); s = Sim.base; var f2: Device = s.devices[fab.uid]; var c2: Device = s.devices[c.uid]
	T.check(f2.queue.size() == 1 and f2.progress > 0.0 and f2.inventory().count("pipe") == 6, "fabricator keeps its queue and tray"); T.check(s.devices[lk.uid].inventory().count("glass") == 7, "locker keeps its contents")
	T.near(c2.vm.reg(0), reg, 0.0, "chip keeps its registers"); run_for(6.0); T.check(c2.vm.reg(0) > reg + 3.0 and f2.inventory().count("pipe") == 18, "and both go on")
	var l := lock(24.0, Defs.ATM); (l[0] as Device).start("out"); run_for(5.0); Sim.from_data(bytes_to_var(var_to_bytes(Sim.to_data()))); s = Sim.base; var a: Device = s.devices[l[0].uid]
	until(func() -> bool: return not a.cycling(), 60.0); T.check(s.panels[l[2]].open and a.state.side == "out", "a saved airlock finishes its cycle")

func sleeping() -> void:
	print(" bunk")
	reset(24); box(Vector3i.ZERO, Vector3i(3, 1, 2)); Sim.step(); var r := fill(Vector3i.ZERO); var bed := put("bed", 2, 0, 2)
	T.check(bed.unsafe() == "", "good air: " + bed.unsafe()); var you := Body.new(); add_child(you); r.mix.add(Defs.Gas.CO2, 100.0); toasts.clear(); bed.on_use(you, "interact")
	T.check(not bed.sleeping and toasts.size() == 1, "refuses bad air: %s" % [toasts]); fill(Vector3i.ZERO)
	Sim.time = 0.45 * Defs.DAY_LENGTH; T.near(Game.day_phase(), 0.78, 0.01, "evening"); toasts.clear(); var slept: float = await bed.sleep(you)
	T.near(Game.day_phase(), 0.27, 0.02, "wakes in the morning"); T.near(slept, 0.49 * Defs.DAY_LENGTH, 15.0, "after a night"); T.check(toasts.size() == 1 and toasts[0].begins_with("Slept 12 hours"), "%s" % [toasts]); T.check(you.is_physics_processing() and not you.physio.asleep and not bed.sleeping, "player is up again")
	slept = await bed.sleep(you); T.near(slept, 240.0, 1.0, "a nap is four hours"); toasts.clear()
	var leak := func(dt: float) -> void: r.mix.add(Defs.Gas.CO2, dt * 1.0)
	Sim.stepped.connect(leak); slept = await bed.sleep(you); Sim.stepped.disconnect(leak); T.check(slept < 100.0 and toasts[0].begins_with("Something woke you"), "bad air wakes you after %d s: %s" % [int(slept), toasts]); you.queue_free()
