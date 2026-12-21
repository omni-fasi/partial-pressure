extends Node
## Power and gas machines: small bases built in code, minutes of simulated time, books balanced at the end.
var T
var s: Structure
class FakeWorld extends Node3D: var sys := {}
class FakePlayer extends Node3D:
	var inventory := Inventory.new(8)
	var suit := Suit.new()
class FakeStorm extends Node:
	var level := 0.9
	func storm_level() -> float: return level

func room(a: Vector3i, size: Vector3i, pool := false) -> void:
	for x in size.x: for y in size.y: for z in size.z:
		var c := a + Vector3i(x, y, z)
		for d in Structure.DIRS:
			var q := c + d - a
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z:
				s.set_panel(Structure.face_key(c, d), "moonpool" if pool and d.y < 0 and x == 0 and z == 0 else "hull")
func fresh(depth: float) -> void: seed(7); Sim.reset(Vector3(0, -depth, 0)); s = Sim.base
func dry(c: Compartment, m: GasMix, t := 291.0) -> void: c.water = 0.0; c.mix = m; c.temp = t; c.mix.temp = t
func dev(id: String, x: float, y: float, z: float) -> Device: return s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
func join(a: Device, pa: String, b: Device, pb: String, tier := 0) -> Line:
	var i := port(a, pa); var j := port(b, pb)
	return s.add_line(a.port_type(i), tier, {"dev": a.uid, "port": i}, {"dev": b.uid, "port": j}, PackedVector3Array([s.port_local(a, i), s.port_local(b, j)]))
func port(d: Device, n: String) -> int:
	for i in d.ports().size():
		if d.ports()[i].name == n: return i
	T.check(false, "port %s on %s" % [n, d.def_id]); return 0
func run_for(sec: float, dt := 0.1, each := Callable()) -> void:
	var t := 0.0
	while t < sec - 1e-6:
		if each.is_valid(): each.call(dt)
		Sim.step(dt); t += dt
func gas(i: int) -> float:                                   ## moles of one gas in every pipe and room
	var n := 0.0
	for net in s.nets: if net.type == "gas": n += net.mix.n[i]
	for c in s.compartments: n += c.mix.n[i]
	return n
func breathe(c: Compartment, met: float, dt: float) -> void:  ## one person
	var o := 0.0112 * met * dt; c.mix.remove(0, o); c.mix.add(2, o * 0.85)

func run() -> void:
	for id in Registry.devices:
		var d: Dictionary = Registry.devices[id]
		if d.cat in ["power", "gas"]: T.check(ResourceLoader.exists(d.script), "script for " + id)
	electrolyser(); starter_base(); lime(); amine(); plumbing(); vents(); blowing(); hydrogen(); circuits(); fuel(); reactor(); outside(); bottles(); hands(); tanks(); saving(); surface_contract()

func electrolyser() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var b := dev("battery_small", 1, 0, 1); b.state.charge = 3.6e6
	var e := dev("electrolyzer", 3, 0, 1); var to := dev("tank_gas", 3, 0, 4); var th := dev("tank_gas", 1, 0, 4)
	join(b, "power", e, "power"); join(e, "O2", to, "gas"); join(e, "H2", th, "gas")
	e.set_control("rate", 100.0); var e0: float = b.state.charge; var o0 := gas(0); var tr := c.temp
	run_for(60)
	T.near(gas(0) - o0, 6.0, 0.05, "60 s at full power makes 6 mol O2 (three working people)"); T.near(gas(4), (gas(0) - o0) * 2.0, 0.001, "twice as much H2")
	T.near(e0 - b.state.charge, 1400.0 * 60.0, 1500.0, "battery paid for it"); T.check(e.status == "" and e.active, "running: " + e.status); T.check(c.temp - tr < 1.0, "waste heat is modest")
	e.set_control("limit", 200.0); th.net(0).mix.add(4, 200.0); run_for(5)
	T.check(not e.active and e.status == "Hydrogen pipe is full", "stops on pressure: " + e.status); T.check(b.battery_max_out(0.1) > 0.0 and s.nets.filter(func(n): return n.type == "power")[0].demand < 20.0, "blocked machine only draws standby")
	b.state.charge = 0.0; e.set_control("limit", 5000.0); run_for(1); T.check(e.status == "No power", "says no power: " + e.status)
	c.water = 40.0; run_for(0.3); T.check(e.status == "Under water", "knows it is wet: " + e.status)

func starter_base() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 2), true); Sim.step(); var c: Compartment = s.compartments[0]
	dry(c, GasMix.air(Ocean.pressure(-24.0), c.volume))
	var tb := dev("turbine_small", -6, 0, -6); var b := dev("battery_small", 4, 0, 1); b.state.charge = 1.2e6
	var e := dev("electrolyzer", 4, 0, 3); var l := dev("scrubber_lime", 4, 1.5, 4.5); var lamp := dev("light_ceiling", 2.5, 2.5, 2.5); var sv := dev("sea_vent", 2.5, 1, 0)
	l.inventory().add("soda_lime", 3)
	for x in [tb, e, l, lamp]: join(b, "power", x, "power")
	join(e, "H2", sv, "gas")
	var low := {"c": 1e9, "co2": 0.0, "o2": 1e9}; var phase := {"t": 0.0, "slack": 0.0, "made": 0.0}
	run_for(2400, 0.1, func(dt: float) -> void:
		phase.t += dt; breathe(c, 3.0 if fmod(phase.t, 600.0) < 300.0 else 1.0, dt); if tb.status == "Slack water": phase.slack += dt
		low.c = minf(low.c, b.state.charge); low.co2 = maxf(low.co2, c.partial(2)); low.o2 = minf(low.o2, c.partial(0)))
	print("  starter base, 40 min: battery min %.2f end %.2f kWh, CO2 max %.2f kPa, O2 min %.1f end %.1f kPa, slack %.0f s, turbine mean %.0f W, temp %.1f, level %.2f, H2 %.3f%%" % [low.c / 3.6e6, b.state.charge / 3.6e6, low.co2, low.o2, c.partial(0), phase.slack, tb.state.made / 2400.0, Defs.k_to_c(c.temp), c.level(), c.mix.fraction(4) * 100.0])
	T.check(phase.slack > 60.0, "there is a slack tide"); T.check(low.c > 0.15e6, "battery carries it"); T.check(b.state.charge > 1.2e6, "turbine gains on the load")
	T.check(low.co2 < 1.0, "one scrubber keeps one person below 1 kPa CO2"); T.check(low.o2 > 40.0 and c.partial(0) > 60.0, "oxygen holds"); T.check(c.mix.n[4] < 1e-6, "hydrogen went overboard")
	T.check(sv.on_outer_wall() and c.level() < 0.3, "pool stays put")

func lime() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var b := dev("battery_bank", 1, 0, 1); b.state.charge = 2.8e7; var l := dev("scrubber_lime", 3, 1.5, 3); join(b, "power", l, "power")
	run_for(1); T.check(l.status == "No cartridge", "says it is empty: " + l.status)
	l.inventory().add("soda_lime", 1); var t := {"t": 0.0, "done": 0.0, "in": 0.0}; var o2 := c.mix.n[0]
	run_for(7800, 0.25, func(dt: float) -> void:
		t.t += dt; var met := 2.4 if fmod(t.t, 900.0) < 300.0 else 1.0
		if l.status != "Cartridge spent": t.done = t.t
		c.mix.add(2, 0.0112 * met * 0.85 * dt); t["in"] += 0.0112 * met * 0.85 * dt; c.mix.n[0] = o2)
	print("  cartridge lasted %.0f min for one person with some work, CO2 now %.2f kPa" % [t.done / 60.0, c.partial(2)])
	T.check(t.done > 90.0 * 60.0 and t.done < 130.0 * 60.0, "a cartridge lasts one person 90+ minutes"); T.near(l.state.used + c.mix.n[2], t["in"] + 0.0004 * 2560.0, 0.6, "CO2 books balance"); T.check(l.status == "Cartridge spent", "says it is spent")
	l.inventory().add("soda_lime", 1); run_for(120); T.check(l.active and l.inventory().count("soda_lime") == 0, "takes the spare by itself")

func amine() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 2)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume)); c.mix.add(2, 40.0)
	var b := dev("battery_bank", 1, 0, 1); b.state.charge = 2.8e7; var a := dev("scrubber_amine", 3, 0, 1); var tk := dev("tank_gas", 3, 0, 4); join(b, "power", a, "power")
	run_for(1); T.check(a.status.begins_with("No pipe"), "wants an outlet"); join(a, "CO2", tk, "gas"); var n0 := gas(2)
	run_for(900); T.near(gas(2), n0, 0.001, "amine conserves CO2"); T.near(c.partial(2), 0.2, 0.03, "scrubs down to its target"); T.check(tk.net(0).mix.fraction(2) > 0.999, "outlet is pure CO2")

func plumbing() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(3, 1, 3)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var b := dev("battery_bank", 1, 0, 1); b.state.charge = 2.8e7
	var t1 := dev("tank_gas", 1, 0, 3); var t2 := dev("tank_gas", 3, 0, 3); var t3 := dev("tank_gas", 5, 0, 3); var t4 := dev("tank_gas", 5, 0, 6)
	var p := dev("gas_pump", 1, 1, 5); join(b, "power", p, "power"); join(t1, "gas", p, "in"); join(p, "out", t2, "gas"); Sim.step()
	t1.net(0).mix = GasMix.at_pressure([0.21, 0.79], 1500.0, t1.net(0).volume); var n0 := gas(0) + gas(1); var peak := {"d": 0.0}
	run_for(2, 0.1, func(_dt): peak.d = maxf(peak.d, p.demand(0))); var easy := p.demand(0)
	peak.d = 0.0; run_for(120, 0.1, func(_dt): peak.d = maxf(peak.d, p.demand(0))); var hard: float = peak.d; run_for(400); print("  pump: inlet %.0f outlet %.0f kPa, draws %.0f W easy, %.0f W hard" % [t1.net(0).pressure(), t2.net(0).pressure(), easy, hard])
	T.check(t2.net(0).pressure() > 1400.0 and t1.net(0).pressure() < 30.0, "pump moves gas uphill"); T.check(hard > easy, "power follows the climb"); T.near(gas(0) + gas(1), n0, 0.001, "pump conserves moles")
	p.on = false; run_for(5); var hold: float = t2.net(0).pressure(); run_for(10); T.near(t2.net(0).pressure(), hold, 3.0, "a stopped pump does not leak back")
	# regulator then valve
	var rg := dev("gas_regulator", 3, 1, 5); join(t2, "gas", rg, "in"); join(rg, "out", t3, "gas"); rg.set_control("target", 250.0); run_for(120)
	T.near(t3.net(0).pressure(), 250.0, 1.0, "regulator holds its outlet"); t3.net(0).mix.merge(GasMix.make(0, 300.0)); var hi: float = t3.net(0).pressure(); run_for(20)
	T.near(t3.net(0).pressure(), hi, 3.0, "regulator never flows back: " + rg.status)
	var v := dev("gas_valve", 5, 1, 5); v.on = false; join(t3, "gas", v, "a"); join(v, "b", t4, "gas"); run_for(5); T.check(t4.net(0).pressure() < 1.0, "a shut valve is shut")
	v.on_use(null, "interact"); run_for(60); T.near(t3.net(0).pressure(), t4.net(0).pressure(), 0.5, "an open valve evens out"); T.near(gas(0) + gas(1), n0 + 300.0, 0.001, "still the same moles")
	# mixer and filter
	fresh(24); room(Vector3i.ZERO, Vector3i(3, 1, 3)); Sim.step(); c = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume)); b = dev("battery_bank", 1, 0, 1); b.state.charge = 2.8e7
	t1 = dev("tank_gas", 1, 0, 3); t2 = dev("tank_gas", 3, 0, 3); t3 = dev("tank_gas", 5, 0, 3); t4 = dev("tank_gas", 5, 0, 6); var t5 := dev("tank_gas", 1, 0, 6)
	var m := dev("gas_mixer", 3, 1, 5); join(b, "power", m, "power"); join(t1, "gas", m, "a"); join(t2, "gas", m, "b"); join(m, "out", t3, "gas"); m.set_control("ratio", 18.0); m.set_control("target", 600.0); Sim.step()
	t1.net(0).mix = GasMix.at_pressure([1.0], 500.0, 2.0); t2.net(0).mix = GasMix.at_pressure([0, 0.4, 0, 0.6], 900.0, 2.0); var all := [gas(0), gas(1), gas(3)]
	run_for(200); var o: GasMix = t3.net(0).mix; T.near(o.fraction(0), 0.18, 1e-6, "mix ratio is exact"); T.near(t3.net(0).pressure(), 600.0, 20.0, "mixer stops at its pressure")
	var f := dev("gas_filter", 3, 0, 6); join(b, "power", f, "power"); join(t3, "gas", f, "in"); join(f, "filtered", t4, "gas"); run_for(2); T.check(f.status == "No pipe on the rest outlet", "filter wants both outlets: " + f.status)
	m.on = false; join(f, "rest", t5, "gas"); f.set_control("gas", "he"); run_for(400)
	print("  filter: He side %s, rest side %s" % [t4.net(0).mix.n, t5.net(0).mix.n])
	T.check(t4.net(0).mix.fraction(3) > 0.9999 and t5.net(0).mix.n[3] < 1e-6 and t3.net(0).pressure() < 20.0, "filter separates helium")
	T.near(gas(0), all[0], 0.001, "O2 conserved"); T.near(gas(1), all[1], 0.001, "N2 conserved"); T.near(gas(3), all[2], 0.001, "He conserved")

func vents() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 1)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.at_pressure([0.1, 0.9], 60.0, c.volume))
	var b := dev("battery_bank", 1, 0, 1); b.state.charge = 2.8e7; var t := dev("tank_gas", 4, 0, 1); var v := dev("room_vent", 2, 1.2, 0); join(b, "power", v, "power"); join(v, "gas", t, "gas"); Sim.step()
	t.net(0).mix = GasMix.at_pressure([0.21, 0.79], 3000.0, t.net(0).volume); var n0 := gas(0) + gas(1)
	v.set_control("mode", "Fill room"); v.set_control("target", 101.0); run_for(120); T.near(c.pressure(), 101.0, 1.2, "fills to target"); var top := c.pressure(); run_for(60); T.check(c.pressure() <= top + 0.2, "and stops there: " + v.status)
	t.net(0).mix = t.net(0).mix.take(20.0); var pr := c.pressure(); n0 = gas(0) + gas(1); v.set_control("target", 90.0); run_for(30); T.near(c.pressure(), pr, 1.0, "fill mode never takes gas out of the room")
	v.set_control("mode", "Hold oxygen"); t.net(0).mix.add(0, 400.0); n0 = gas(0) + gas(1); v.set_control("o2_target", 24.0); run_for(60); T.near(c.partial(0), 24.0, 0.5, "holds an oxygen level")
	v.set_control("mode", "empty"); run_for(300); T.check(c.pressure() < 5.0, "empties the room: %.1f kPa" % c.pressure()); T.near(gas(0) + gas(1), n0, 0.001, "vent conserves moles")
	v.set_control("mode", 2); run_for(20); T.check(c.pressure() < 5.0 and v.status == "Ready. Mode is off", "off is off")
	var pv := dev("passive_vent", 4, 1.2, 0); join(pv, "gas", t, "gas"); run_for(120); T.near(c.pressure(), t.net(0).pressure(), 1.0, "passive vent evens out"); T.near(gas(0) + gas(1), n0, 0.001, "passive vent conserves moles")

func blowing() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 1), true); Sim.step(); var c: Compartment = s.compartments[0]
	var b := dev("battery_bank", 1, 0, 1); b.state.charge = 2.8e7; var t := dev("tank_gas_large", -6, 0, 0); var v := dev("room_vent", 3.5, 1.8, 0); join(b, "power", v, "power"); join(v, "gas", t, "gas"); Sim.step()
	t.net(0).mix = GasMix.air(5000.0, t.net(0).volume); v.set_control("target", 345.0)
	run_for(300); print("  blew a flooded moon pool room to level %.2f m at %.0f kPa in 5 min" % [c.level(), c.pressure()]); T.check(c.level() < 0.3, "compressed air empties a flooded pool room")

func hydrogen() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 1)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var b := dev("battery_small", 1, 0, 1); b.state.charge = 3.6e6; var e := dev("electrolyzer", 3, 0, 1); join(b, "power", e, "power"); e.set_control("rate", 100.0)
	var seen := {"boom": 0.0, "caution": 0.0, "t": 0.0, "level": 0}
	var on_boom := func(_p: Vector3, _e: float) -> void: if seen.boom == 0.0: seen.boom = seen.t
	var on_alarm := func(id: String, _t: String, l: int) -> void:
		if id.begins_with("h2"): seen.level = l; if l == 1 and seen.caution == 0.0: seen.caution = seen.t
	Events.explosion.connect(on_boom); Events.alarm.connect(on_alarm)
	var hot := c.temp
	while seen.t < 900.0 and seen.boom == 0.0: Sim.step(); seen.t += 0.1
	var hurt: int = s.panels.values().filter(func(p): return p.hp < 1.0).size(); var torn: int = s.panels.values().filter(func(p): return p.ruptured).size()
	print("  open H2 port: warning at %.0f s, explosion at %.0f s, %d panels hurt, %d torn, room %.0f C, electrolyser hp %.2f" % [seen.caution, seen.boom, hurt, torn, Defs.k_to_c(c.temp), e.hp])
	T.check(seen.boom > 0.0 and seen.boom - seen.caution > 60.0, "hydrogen explodes, with a fair warning first"); T.check(hurt > 3 and torn == 0 and c.temp > hot + 5.0, "a lean explosion hurts but does not end the base")
	Events.explosion.disconnect(on_boom); Events.alarm.disconnect(on_alarm)
	# a rich one
	for p in s.panels.values(): p.hp = 1.0
	dry(c, GasMix.air(Defs.ATM, c.volume)); c.mix.add(4, c.mix.total() * 0.3); preload("res://sim/devices/_hazards.gd").ignite(s, c, Vector3(1, 1, 1))
	T.check(s.panels.values().filter(func(p): return p.hp < 0.6).size() > 3, "a rich explosion opens the hull"); T.check(c.mix.n[4] >= 0.0 and c.mix.n[0] >= 0.0, "no negative gas")

func power_net(d: Device) -> Net: return d.net(port(d, "power"))
func circuits() -> void:
	for id in ["transformer", "breaker"]:
		fresh(24); room(Vector3i.ZERO, Vector3i(3, 1, 3)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
		var b := dev("battery_bank", 1, 0, 1); b.state.charge = 2.0e7; var h := dev("electrolyzer", 3, 0, 1); var h2 := dev("gas_filter", 5, 0, 1); var sv := dev("sea_vent", 3, 1, 0); h.set_control("rate", 100.0); join(h, "H2", sv, "gas")
		var tr := dev(id, 3, 1, 3); join(b, "power", tr, "in"); join(tr, "out", h, "power")
		var e0: float = b.state.charge; var sats := []
		run_for(10); run_for(60, 0.1, func(_dt): sats.append(h.powered))
		T.check(sats.min() > 0.99, "%s feeds its load steadily (min %.2f)" % [id, sats.min()]); T.near(e0 - b.state.charge, 1400.0 * 70.0 * (1.03 if id == "transformer" else 1.0), 4000.0, id + " energy in = energy out + loss")
		if id == "transformer":
			tr.set_control("limit", 700.0); run_for(10); var lo := []; run_for(20, 0.1, func(_dt): lo.append(h.powered))
			T.near(lo.min(), 0.5, 0.02, "limit holds"); T.near(lo.max(), 0.5, 0.02, "and does not swing"); T.check(tr.status == "At its limit", tr.status)
			# a second transformer in parallel shares the load without hunting
			var tr2 := dev(id, 5, 1, 3); join(b, "power", tr2, "in"); join(tr2, "out", h, "power"); tr.set_control("limit", 2000.0); run_for(20); var pw := []; run_for(20, 0.1, func(_dt): pw.append(h.powered)); T.check(pw.min() > 0.98, "two in parallel are stable (%.2f)" % pw.min())
			# battery behind it: must not pump energy in circles
			var b2 := dev("battery_small", 5, 0, 3); join(b2, "power", h, "power"); b2.state.charge = 1.0e6; h.on = false; run_for(5); var sum: float = b.state.charge + b2.state.charge; run_for(60)
			T.near(b.state.charge + b2.state.charge, sum, 3000.0, "no energy from nowhere")
		else:
			tr.set_control("limit", 1000.0); run_for(5); T.check(not tr.on and tr.status.begins_with("Tripped"), "breaker trips: " + tr.status); T.check(h.powered < 0.05, "and the load is dead")
			tr.set_control("limit", 5000.0); tr.on_use(null, "interact"); run_for(5); T.check(h.powered > 0.99, "and closes again")
			# power can come back the other way
			var b2 := dev("battery_small", 5, 0, 3); b2.state.charge = 3.0e6; join(b2, "power", h, "power"); b.state.charge = 0.0; h.on = false; join(b, "power", h2, "power"); run_for(20); T.check(h2.powered > 0.99 and tr.passed < 0.0, "works backwards too")

func fuel() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(3, 1, 3)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var fc := dev("fuel_cell", 1, 0, 1); var th := dev("tank_gas", 3, 0, 1); var to := dev("tank_gas", 5, 0, 1); var e := dev("electrolyzer", 1, 0, 5); var tw := dev("tank_water", 5, 0, 5); var sv := dev("sea_vent", 3, 1, 0)
	join(fc, "H2", th, "gas"); join(fc, "O2", to, "gas"); join(fc, "power", e, "power"); join(fc, "water", tw, "water"); join(e, "H2", sv, "gas"); Sim.step()
	run_for(1); T.check(fc.status == "No hydrogen", "wants fuel: " + fc.status)
	th.net(0).mix.add(4, 60.0, 288.0); to.net(0).mix.add(0, 60.0, 288.0); e.set_control("rate", 100.0); run_for(220)
	T.near(fc.state.made, 60.0 * 3530.0, 2500.0, "60 mol of hydrogen makes 212 kJ"); T.near(tw.net(0).water, 60.0 * 1.8e-5, 5e-5, "and a litre of water"); T.near(to.net(0).mix.n[0], 30.0, 0.5, "burns half as much oxygen"); T.check(3530.0 < 1400.0 / (0.2 * 1.35), "round trip always loses")
	T.check(fc.status == "No hydrogen", "runs dry: " + fc.status)

func reactor() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(3, 1, 3)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var x := dev("reactor", 1.5, 0, 1.5); var w := dev("tank_water", 5, 0, 1); var b := dev("battery_bank", 5, 0, 5); var sm := dev("smelter", 3, 0, 5)
	join(x, "coolant", w, "water"); join(x, "power", b, "power", 1); join(b, "power", sm, "power", 1); Sim.step(); w.net(0).water = 1.4
	run_for(1); T.check(x.status == "No fuel", x.status); x.inventory().add("fuel_pellet", 2); x.set_control("throttle", 100.0)
	run_for(420); print("  reactor after 7 min: %.0f C, level %.2f, out %.0f W, battery %.2f kWh, coolant %.0f L, room %.0f C, %s" % [Defs.k_to_c(x.state.temp), x.state.level, x._out, b.state.charge / 3.6e6, w.net(0).water * 1000.0, Defs.k_to_c(c.temp), x.status])
	T.check(b.state.charge > 1.0e6 and x.state.temp < 620.0, "heats up and makes power"); T.check(w.net(0).water < 1.4, "boils off coolant")
	b.state.charge = 0.0; run_for(120); T.check(x._out > 11000.0 and x.state.temp < 560.0, "stable at high load: %.0f W, %.0f K" % [x._out, x.state.temp])
	b.state.charge = 2.88e7; run_for(300); T.check(x.state.level < 0.15 and x.state.temp < 560.0, "follows the load down (%.2f)" % x.state.level)
	x.set_control("follow", false); w.net(0).water = 0.0; run_for(20); var t := 0.0
	while t < 900.0 and not x.state.scram: Sim.step(); t += 0.1
	print("  loss of coolant at full rods: scram after %.0f s, hp %.2f" % [t + 20.0, x.hp]); T.check(x.state.scram and t > 60.0, "interlock scrams, after time to react"); T.check(x.hp > 0.8, "scram costs little")
	run_for(60); T.check(x.state.level == 0.0 and x._out < 1.0 or x.state.temp > 400.0, "rods stop it"); w.net(0).water = 1.4; run_for(180); x.set_control("scram", false); T.check(not x.state.scram, "resets when cool (%.0f K)" % x.state.temp)
	x.set_control("auto_scram", false); w.net(0).water = 0.0; t = 0.0
	while t < 1800.0 and x.hp > 0.0: Sim.step(); t += 0.1
	print("  no interlock, no coolant: ruined after %.0f s, room %.0f C, torn panels %d" % [t, Defs.k_to_c(c.temp), s.panels.values().filter(func(p): return p.ruptured).size()])
	T.check(x.hp <= 0.0 and t > 180.0, "neglect ruins the core"); T.check(x.inventory().count("fuel_pellet") >= 1, "spare fuel survives")
	w.net(0).water = 1.4; t = 0.0
	while t < 600.0 and x.state.temp > 560.0: Sim.step(); t += 0.1
	print("  ruined core cooled in %.0f s" % t); x.hp = 1.0; x.set_control("auto_scram", true); x.set_control("throttle", 50.0); b.state.charge = 0.0; run_for(420); T.check(x._out > 3000.0, "welded and refuelled, it runs again: " + x.status)

func outside() -> void:
	fresh(30); var tb := dev("turbine_small", 0, 0, 0); var tl := dev("turbine_large", 40, 0, 0); var so := dev("solar_mat", 10, 0, 0); var b := dev("battery_bank", 5, 0, 5)
	for x in [tb, tl, so]: join(b, "power", x, "power", 1)
	var peak := {"t": 0.0, "s": 0.0}
	run_for(1440, 0.25, func(_dt): peak.t = maxf(peak.t, tb.supply(0)); peak.s = maxf(peak.s, so.supply(0)))
	print("  one day at 30 m: turbine %.0f W mean %.0f peak, large %.0f W mean, mat %.0f W mean %.0f peak" % [tb.state.made / 1440.0, peak.t, tl.state.made / 1440.0, so.state.made / 1440.0, peak.s])
	T.check(peak.t <= 1600.0 and peak.t > 1300.0, "turbine respects its rating"); T.check(tb.state.made / 1440.0 > 700.0, "a small turbine carries a starter base"); T.check(peak.s > 200.0, "the mat works at 30 m")
	T.near(b.state.charge, (tb.state.made + tl.state.made + so.state.made) * 0.95, 5000.0, "every joule accounted for")
	T.check(tb.supply(0) >= 0.0, "ok"); var cr := dev("crank", 3, 1, 5); join(b, "power", cr, "power"); b.state.charge = 0.0; for x in [tb, tl, so]: x.on = false
	run_for(10, 0.1, func(_dt): cr.on_use(self, "interact")); T.near(b.state.charge, 2250.0, 250.0, "ten seconds of cranking"); run_for(15); T.check(cr.supply(0) < 5.0, "and it winds down")
	# snorkel
	var sn := dev("snorkel_buoy", 0, 0, 10); var tk := dev("tank_gas", 3, 0, 10); join(b, "power", sn, "power"); join(sn, "air", tk, "gas"); b.state.charge = 2.0e7; run_for(300); T.near(tk.net(0).pressure(), 1000.0, 35.0, "snorkel fills to its target"); T.near(tk.net(0).mix.fraction(0), 0.21, 0.001, "with air")
	var fw := FakeWorld.new(); var fs := FakeStorm.new(); fw.sys["hazards"] = fs; Game.world = fw; tk.net(0).mix.clear(); run_for(5); T.check(sn.status.begins_with("Storm") and tk.net(0).pressure() < 1.0, "storm stops the snorkel: " + sn.status)
	fs.level = 0.3; run_for(5); T.check(sn.active and sn.status == "Rough surface", "a swell only slows it"); Game.world = null; fs.free(); fw.free()
	fresh(60); sn = dev("snorkel_buoy", 0, 0, 10); tk = dev("tank_gas", 3, 0, 10); join(sn, "air", tk, "gas"); run_for(1); T.check(sn.status == "Hose does not reach the surface", "too deep: " + sn.status)
	# vents
	var v: Vector3 = WorldGen.vents()[0]; Sim.reset(v); s = Sim.base; b = dev("battery_bank", 8, 0, 0); b.state.charge = 1.0e7; tk = dev("tank_gas_large", 8, 0, 6); var tv := dev("thermo_vent", 1, 0, 0); var vc := dev("vent_collector", -1, 0, 0); var off := dev("thermo_vent", 20, 0, 0)
	join(b, "power", tv, "power", 1); join(b, "power", vc, "power", 1); join(vc, "gas", tk, "gas"); run_for(120)
	print("  vent at %.0f m: generator %.0f W, pipe %.0f kPa, He %.1f%%" % [-v.y, tv.supply(0), tk.net(0).pressure(), tk.net(0).mix.fraction(3) * 100.0])
	T.check(tv.supply(0) > 11000.0, "vent power"); T.check(off.status == "No vent under it" and off.supply(0) == 0.0, "and only on a vent"); T.near(tk.net(0).mix.fraction(3), 0.25, 0.001, "collector finds helium"); T.check(tk.net(0).mix.total() > 1000.0, "at a useful rate")

func bottles() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 1)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var b := dev("battery_small", 1, 0, 1); b.state.charge = 3.6e6; var t := dev("tank_gas", 4, 0, 1); var f := dev("bottle_filler", 2.5, 0, 1); join(b, "power", f, "power"); join(f, "gas", t, "gas"); Sim.step(); t.net(0).mix = GasMix.air(3000.0, 2.0)
	var inv := Inventory.new(4); inv.add("bottle_small", 1); inv.add("steel_plate", 3); var slot: Dictionary = inv.slots[0]
	T.check(not f.attach(inv.slots[1]), "refuses a steel plate"); T.check(f.attach(slot), "takes a cylinder"); f.target_kpa = 20000.0; var n0 := gas(0) + gas(1); var sec := 0.0
	while sec < 200.0 and f.status != "Full. Disconnect the cylinder": Sim.step(); sec += 0.1
	var m := GasMix.from_data(inv.slots[0].meta.mix); print("  12 L filled in %.0f s: %.0f kPa, good for %s" % [sec, m.pressure(0.012), f.limits_text(m)])
	T.near(m.pressure(0.012), 20000.0, 300.0, "filled in place"); T.check(sec < 90.0, "in reasonable time"); T.near(gas(0) + gas(1) + m.n[0] + m.n[1], n0, 0.01, "bottle conserves moles"); T.near(f.limits(m).max_m, 56.0, 2.0, "air is good to about 56 m")
	f.set_control("mode", "Empty into the room"); run_for(120); T.check(GasMix.from_data(slot.meta.mix).pressure(0.012) < 200.0, "can be emptied"); f.detach(); run_for(0.2); T.check(f.status == "Ready. No cylinder connected", f.status)

## Direct use by a player: cartridge, fuel, cylinder, crank.
func hands() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 1)); Sim.step(); var c: Compartment = s.compartments[0]; dry(c, GasMix.air(Defs.ATM, c.volume))
	var pl := FakePlayer.new(); add_child(pl); pl.global_position = s.to_world(Vector3(2, 1, 1)); pl.inventory.add("soda_lime", 2); pl.inventory.add("fuel_pellet", 2)
	var b := dev("battery_small", 1, 0, 1); var l := dev("scrubber_lime", 2, 1.4, 0); var x := dev("reactor", 3, 0, 1); var f := dev("bottle_filler", 2, 0, 1); var cr := dev("crank", 1, 1.4, 0); var t := dev("tank_gas", 4, 0, 1)
	join(b, "power", cr, "power"); join(f, "gas", t, "gas")
	T.check(l.on_use(pl, "alt_interact") and l.state.loaded and pl.inventory.count("soda_lime") == 1, "cartridge goes in by hand")
	T.check(x.on_use(pl, "alt_interact") and x.inventory().count("fuel_pellet") == 2 and pl.inventory.count("fuel_pellet") == 0, "fuel goes in by hand"); x.set_control("throttle", 0.0)
	T.check(f.on_use(pl, "alt_interact") and is_same(f.bottle, pl.suit.gear.tank), "station picks the worn cylinder"); f.on_use(pl, "alt_interact"); T.check(f.bottle.is_empty(), "and lets go")
	T.check(cr.on_use(pl, "interact"), "crank is a direct use"); Input.action_press("interact"); run_for(8); var held: float = b.state.charge; Input.action_release("interact"); run_for(12)
	T.near(held, 1800.0, 200.0, "one press, held for 8 s, keeps cranking"); T.check(b.state.charge < held + 500.0 and cr.supply(0) < 5.0, "letting go stops it")
	pl.queue_free()

func tanks() -> void:
	fresh(24); var t := dev("tank_gas", 0, 0, 0); var u := dev("tank_gas", 3, 0, 0); join(t, "gas", u, "gas", 1); Sim.step(); t.net(0).mix = GasMix.air(23000.0, t.net(0).volume); run_for(60)
	T.check(t.hp <= 0.0 or u.hp <= 0.0, "an overfilled tank bursts"); run_for(300); T.near(t.net(0).pressure(), Ocean.pressure(-24.0), 15.0, "and leaks down to the sea")
	T.check(t.port_volume(0) == 2.0 and t.net(0).volume > 4.0, "volumes join")

func saving() -> void:
	fresh(24); room(Vector3i.ZERO, Vector3i(2, 1, 1)); Sim.step(); dry(s.compartments[0], GasMix.air(Defs.ATM, 31.0)); var ids := []
	for id in Registry.devices:
		if Registry.devices[id].cat in ["power", "gas"]: ids.append(dev(id, 1, 1, 1).uid)
	s.devices[ids[0]].state.charge = 12345.0; for u in ids: if s.devices[u].def_id == "scrubber_lime": s.devices[u].inventory().add("soda_lime", 2); s.devices[u].state.used = 5.0
	run_for(1); var d := Sim.to_data(); Sim.from_data(bytes_to_var(var_to_bytes(d))); s = Sim.base; T.near(s.devices[ids[0]].state.charge, 12345.0, 1.0, "battery saved")
	for u in ids: if s.devices[u].def_id == "scrubber_lime": T.check(s.devices[u].inventory().count("soda_lime") + int(s.devices[u].state.loaded) == 2, "cartridges saved")
	run_for(2); T.check(s.devices.size() == ids.size(), "all machines came back")

## Every machine must describe itself completely: the device window and logic controller are built from this.
func surface_contract() -> void:
	for u in s.devices:
		var d: Device = s.devices[u]; var keys := {}
		T.check(d.active or d.status != "", d.def_id + " gives a reason when it is not working")
		for r in d.readouts():
			T.check(r.has_all(["key", "label", "value"]) and not keys.has(r.key), "%s readout %s" % [d.def_id, r.get("key", "?")]); keys[r.key] = 1
			if r.value is float: T.check(is_finite(r.value), "%s.%s is finite" % [d.def_id, r.key])
		for ctl in d.controls():
			T.check(ctl.has_all(["key", "label", "type"]), "%s control" % d.def_id)
			if ctl.type != "action": T.check(d.get_control(ctl.key) != null, "%s.%s has a value" % [d.def_id, ctl.key]); d.logic_set(ctl.key, 1.0)
		for k in d.logic_keys(): d.logic_get(k)
		T.check(d.readouts().size() > 0, d.def_id + " has readouts")
	run_for(3)
	var us := Time.get_ticks_usec()
	for i in 200: for d: Device in s.devices.values(): d.tick(0.1)
	us = Time.get_ticks_usec() - us; print("  %.1f us per machine tick" % (us / 200.0 / s.devices.size())); T.check(us / 200.0 / s.devices.size() < 40.0, "machines are cheap")
	Sim.reset()
