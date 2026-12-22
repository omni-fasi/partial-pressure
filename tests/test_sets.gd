extends Node3D
## Ready-made rooms and kept boats: every set in all four turnings on three seeds, wired, piped and working once dry; paid and handed back to
## the last wire; saved in the middle; placed by hand with the build tool; a boat kept as a design and built again.
var T
var s: Structure
var man: Node
var b: Node
var me: Stub
const Plans := preload("res://vehicles/templates.gd")
const Starter := preload("res://main/starter_base.gd")
const LineArt := preload("res://build/line_art.gd")
const SEEDS := [1337, 7, 90210]
const DIRS: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 0, -1), Vector3i(-1, 0, 0)]      ## way the door looks, by turning
class FakeWorld extends Node3D: var sys := {}
class Stub extends Node3D:
	var inventory := Inventory.new(60, "Pockets")
	func give(id: String, n: int) -> void: inventory.add(id, n)

func run() -> void:
	WorldGen.setup(1337); Sim.running = false; Game.creative = false; Game.flags = {}; Sets.folder = "user://designs_test/"
	for f in DirAccess.get_files_at(Sets.folder) if DirAccess.dir_exists_absolute(Sets.folder) else PackedStringArray(): DirAccess.remove_absolute(Sets.folder + f)
	_drawn()
	for sd: int in SEEDS: _seed(sd)
	WorldGen.setup(1337); Game.seed_ = 1337
	_lander(); _refusals(); _saved(); _boats(); _emptied()
	await _by_hand()
	Sets.folder = "user://designs/"; Sim.reset(Vector3.ZERO); Game.player = null; Game.world = null

# ------------------------------------------------------------------------------------------------- helpers
func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func ground_top(at: Vector3i, r: int) -> float:
	var top := -INF
	for x in range(-r, r + 1): for z in range(-r, r + 1): var w := s.to_world(Vector3(at.x + x, 0, at.z + z) * Defs.CELL); top = maxf(top, WorldGen.height(w.x, w.z))
	return s.to_local(Vector3(0, top, 0)).y
## A dry room of 3 x 3 cells in open water with a charged battery and a tank of oxygen in the middle: all four sides are free.
func home() -> Dictionary:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; var y := ceili(ground_top(Vector3i.ZERO, 5) / Defs.CELL)
	for x in range(-1, 2): for z in range(-1, 2): for d in Structure.DIRS:
		var q := Vector3i(x, y, z) + d
		if absi(q.x) > 1 or absi(q.z) > 1 or q.y != y: s.set_panel(face(Vector3i(x, y, z), d), "hull")
	var f := Vector3(0, y * Defs.CELL + 0.07, 0); var bat := s.add_device("battery_bank", Transform3D(Basis.IDENTITY, f + Vector3(0.7, 0, 1.6))); bat.state.charge = bat.battery_capacity() * 0.5
	var tank := s.add_device("tank_gas", Transform3D(Basis.IDENTITY, f + Vector3(2.0, 0, 1.6))); var tap := s.add_device("passive_vent", Transform3D(Basis.IDENTITY, f + Vector3(2.0, 2.0, 0.6))); tap.on = false
	s.add_line("gas", 0, {"dev": tank.uid, "port": 0}, {"dev": tap.uid, "port": 0}, PackedVector3Array([s.port_local(tank, 0), s.port_local(tap, 0)]))
	var heat := s.add_device("heater", Transform3D(Basis.IDENTITY, Vector3(-1.2, y * 2.5 + 1.0, -2.43))); heat.set_control("target", 320.0)
	s.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": heat.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(heat, 0)]))
	s.rebuild_compartments(); s.rebuild_nets(); dry(); tank.net(0).mix = GasMix.at_pressure([1.0, 0, 0, 0, 0], 900.0, tank.net(0).volume, 290.0)
	return {"y": y, "battery": bat, "tank": tank, "heater": heat}
func dry() -> void:
	for c in s.compartments:
		if not c.flooded(): continue
		var p := Ocean.pressure(s.to_world(Vector3(0, c.y_min * Defs.CELL, 0)).y); c.water = 0.0; c.temp = 292.0; c.mix = GasMix.at_pressure([15.0 / p, 1.0 - 15.0 / p], p, c.volume, 292.0)
func built_in(job: Dictionary, n := 3) -> void:
	for i in 60: if Sets.step(job, n): return
	T.check(false, "%s never finishes" % job.id)
func of(job: Dictionary, name_: String) -> Device: return s.devices.get(job.made.get(name_, 0))
func run_for(sec: float) -> void: for i in int(sec * 10.0): Sim.step(0.1)
func merge(into: Dictionary, c: Dictionary) -> void: for i: String in c: into[i] = int(into.get(i, 0)) + int(c[i])
func same(a: Dictionary, c: Dictionary) -> bool:
	for i: String in a: if int(a[i]) != int(c.get(i, 0)): return false
	for i: String in c: if int(c[i]) != int(a.get(i, 0)): return false
	return true
## Everything taking the whole base apart would give.
func worth() -> Dictionary:
	var out := {}
	for p: Panel3 in s.panels.values(): merge(out, p.def.cost)
	for d: Device in s.devices.values():
		merge(out, Assembly.refund(d)); var v := d.inventory()
		if v: for e in v.slots: if not e.is_empty(): merge(out, {e.id: e.count})
		if d.def_id == "scrubber_lime" and d.state.loaded: merge(out, {"soda_lime": 1})
	for l: Line in s.lines.values(): merge(out, LineArt.cost(l.type, l.tier, l.length))
	for i: String in out.keys():                       # parts count as what they are made of
		if Assembly.part_type(i) == "": continue
		var n: int = out[i]; out.erase(i)
		for k in n: merge(out, Assembly.inputs(Assembly.part_type(i)))
	return out

# ------------------------------------------------------------------------------------------------- the drawings
func _drawn() -> void:
	T.check(Sets.NAMES.size() == 4, "four sets")
	for id: String in Sets.NAMES:
		var t0 := Time.get_ticks_usec(); var p := Sets.plan(id); print("  %s drawn in %.1f ms, %d parts, %s" % [id, (Time.get_ticks_usec() - t0) / 1000.0, p.parts.size(), Fmt.cost(p.cost)])
		T.check(Sets.title(id) != id and Sets.ABOUT.has(id), "%s has a name and a line" % id)
		var boxes := []; var room := AABB(p.lo, p.hi - p.lo).grow(-0.069); var sum := {}; var way := AABB(Vector3(0.63, 0.1, 1.9), Vector3(1.24, 2.0, 0.6))
		for e: Array in p.parts:
			merge(sum, Registry.panel(e[2]).cost if e[0] == "panel" else (Assembly.full_cost(e[2]) if e[0] == "device" else LineArt.cost(e[1], e[2], e[7])))
			if e[0] != "device": continue
			if (e[4] as Dictionary).has("load"): merge(sum, {"soda_lime": 1})
			T.check(Game.knows(e[2]), "%s: %s needs no blueprint" % [id, e[2]])
			var q := Sets.box_of(Registry.device(e[2]), e[3])
			T.check(room.encloses(q), "%s: %s stands inside: %s" % [id, e[1], q]); T.check(not q.intersects(way), "%s: %s leaves the door free" % [id, e[1]])
			for o: Array in boxes: T.check(not q.grow(-0.005).intersects(o[1]), "%s: %s and %s have room" % [id, e[1], o[0]])
			boxes.append([e[1], q])
		T.check(same(sum, Sets.cost(id)), "%s costs what stands in it" % id)
		for e: Array in p.parts:
			if e[0] != "line": continue
			for i in range(1, e[8].size()): for o: Array in boxes:
				if o[0] == e[3] or o[0] == e[5]: continue
				if (o[1] as AABB).grow(-0.03).intersects_segment(e[8][i - 1], e[8][i]): T.check(false, "%s: %s line %s-%s runs through %s" % [id, e[1], e[3], e[5], o[0]])
	for t in 4: T.check(Sets.turned(Vector3i(0, 0, 1), Vector3i.ZERO, t) == DIRS[t], "turning %d looks %s" % [t, DIRS[t]])

# ------------------------------------------------------------------------------------------------- every set, every turning
func _seed(sd: int) -> void:
	WorldGen.setup(sd); Game.seed_ = sd; var worst := 0
	for id: String in Sets.NAMES: for t in 4:
		var what := "%s, seed %d, turning %d" % [id, sd, t]; var h := home(); var was := worth()
		var at := Vector3i(0, h.y, 0) - DIRS[t] * 2; var t0 := Time.get_ticks_usec(); var v := Sets.survey(s, id, at, t); worst = maxi(worst, Time.get_ticks_usec() - t0)
		T.check(v.why == "" and v.touch and v.door == "base", "%s stands against the base: %s" % [what, v.why])
		t0 = Time.get_ticks_usec(); var bill := Sets.bill(s, id, at, t); var ms := (Time.get_ticks_usec() - t0) / 1000.0; T.check(ms < 60.0, "%s: bill in %.1f ms" % [what, ms])
		T.check(bill.hooks.size() == Sets.HOOKS[id].size(), "%s joins the base by %d lines" % [what, bill.hooks.size()])
		var job := Sets.begin(s, id, at, t); T.check(not job.is_empty(), "%s begins" % what)
		var back := {}; for k: Vector4i in bill.swap: merge(back, s.panels[k].def.cost)
		built_in(job); s.rebuild_compartments(); s.rebuild_nets()
		merge(was, bill.cost); var now := worth(); merge(now, back); T.check(same(was, now), "%s: nothing lost or won: %s / %s" % [what, was, now])
		_works(id, job, h, what)
		# alone on the open seabed
		Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; at = _spot_for(id, t)
		T.check(at.y < 1000 and Sets.survey(s, id, at, t).door == "sea" and Sets.bill(s, id, at, t).hooks.is_empty() and same(Sets.bill(s, id, at, t).cost, Sets.cost(id)), "%s stands alone at the listed price" % what)
		job = Sets.begin(s, id, at, t); built_in(job, 1); s.rebuild_compartments(); s.rebuild_nets()
		T.check(s.compartments.size() == 1 and s.compartments[0].cells.size() == Sets.plan(id).cells.size() and s.compartments[0].water == 0.0 and absf(s.compartments[0].pressure() - Ocean.pressure(s.to_world(Vector3(at) * Defs.CELL).y)) < 2.0 and absf(s.compartments[0].partial(Defs.Gas.O2) - 35.0) < 1.0, "%s: one closed dry room, good air at the pressure outside" % what)
		T.check(same(worth(), Sets.cost(id)), "%s alone comes apart for its price" % what); _nets(id, job, what)
	print("  seed %d: worst survey %d us" % [sd, worst])
func _spot_for(id: String, t: int) -> Vector3i:
	for r in range(0, 14): for d in DIRS:
		var c := d * r; c.y = ceili((ground_top(c, 1) + 0.12) / Defs.CELL)
		if Sets.fits(s, id, c, t) == "": return c
	return Vector3i(0, 1 << 20, 0)

## All power on one circuit (two around the breaker), oxygen on one pipe, hydrogen on another; every end lies on its port.
func _nets(id: String, job: Dictionary, what: String) -> void:
	var power := {}; var loose := 0
	for d: Device in s.devices.values(): for i in d.ports().size():
		if job.made.values().has(d.uid) and d.port_type(i) in ["power", "gas"]:
			if d.net(i).lines.is_empty(): loose += 1
			elif d.port_type(i) == "power": power[d.net(i)] = true
	T.check(loose == (1 if id in ["set_power", "set_room"] and job.hooks.is_empty() else 0), "%s: %d open ends" % [what, loose])
	T.check(power.size() == (2 if id == "set_power" and not job.hooks.is_empty() else 1), "%s: %d circuits" % [what, power.size()])
	if id == "set_air": T.check(of(job, "electrolyser").net(1) == of(job, "tank").net(0) and of(job, "vent").net(1) == of(job, "tank").net(0) and of(job, "electrolyser").net(2) == of(job, "overboard").net(0) and of(job, "electrolyser").net(1) != of(job, "electrolyser").net(2), "%s: oxygen to tank and vent, hydrogen overboard" % what)
	var off := 0.0
	for l: Line in s.lines.values(): for e: Array in [[l.a, l.points[0]], [l.b, l.points[-1]]]: off = maxf(off, s.port_local(s.devices[e[0].dev], e[0].port).distance_to(e[1]))
	T.check(off < 0.02, "%s: lines end on their ports, off by %.3f" % [what, off])
	for d: Device in s.devices.values(): if job.made.values().has(d.uid): T.check(d.finished() and (d.room() != null), "%s: %s is a finished machine in the room" % [what, d.def_id])

func _works(id: String, job: Dictionary, h: Dictionary, what: String) -> void:
	_nets(id, job, what); dry(); var bat: Device = h.battery; var tank: Device = h.tank
	match id:
		"set_workshop": of(job, "locker").inventory().add("ore_iron", 20); var sm := of(job, "smelter"); for i in 6: sm.inventory(); sm.start(sm.recipes()[0], _full(sm.recipes()[0]), 1)
		"set_power": T.check(of(job, "battery_a").state.charge == 0.0, "%s: batteries come empty" % what); of(job, "battery_a").state.charge = 1.0e6; bat.state.charge = 0.0
	if of(job, "vent"): var r := of(job, "vent").room(); r.mix.n[Defs.Gas.O2] *= 15.0 / r.partial(Defs.Gas.O2)      # somebody has been breathing in it
	run_for(20.0)
	for n in ["lamp", "vent", "scrubber", "monitor", "electrolyser", "smelter", "fabricator"]:
		var d := of(job, n)
		if d: T.check(d.powered > 0.9 and not d.status.contains("ower") and d.status != "Under water", "%s: %s has power (%.2f, %s)" % [what, n, d.powered, d.status])
	T.check(of(job, "lamp") == null or of(job, "lamp").active, "%s: the lamp burns" % what)
	match id:
		"set_room": T.check(of(job, "vent").net(1) == tank.net(0), "%s: the vent breathes from the base's oxygen" % what); T.near(of(job, "vent").room().partial(Defs.Gas.O2), 21.0, 1.5, "%s: oxygen held" % what)
		"set_power": T.check(h.heater.powered > 0.9 and of(job, "battery_a").state.charge < 0.99e6 and of(job, "breaker").on, "%s: with the base's battery flat its heater runs on the power room (%.2f, %s)" % [what, h.heater.powered, of(job, "breaker").status])
		"set_air":
			T.check(of(job, "electrolyser").active and of(job, "electrolyser").state.made > 0.2, "%s: makes oxygen" % what); T.check(of(job, "electrolyser").room().mix.fraction(Defs.Gas.H2) < 0.0001, "%s: no hydrogen in the room" % what)
			T.check(of(job, "scrubber").active and of(job, "tank").net(0) == tank.net(0), "%s: scrubs, and fills the base's tank" % what); T.near(of(job, "vent").room().partial(Defs.Gas.O2), 21.0, 1.5, "%s: oxygen held" % what)
		"set_workshop": T.check(of(job, "smelter").active, "%s: the smelter runs: %s" % [what, of(job, "smelter").status])
	T.check(not s.lines.values().any(func(l: Line) -> bool: return l.broken), "%s: nothing burnt or burst" % what); T.check(s.panels.values().all(func(p: Panel3) -> bool: return p.hp > 0.99), "%s: the hull holds" % what)
func _full(recipe: String) -> Inventory:
	var v := Inventory.new(20, "Hands"); var need: Dictionary = Registry.recipes[recipe]["in"]
	for i: String in need: v.add(i, need[i])
	return v

# ------------------------------------------------------------------------------------------------- the real first base, and what is refused
func _lander() -> void:
	for sd: int in SEEDS:
		WorldGen.setup(sd); Game.seed_ = sd
		for id: String in Sets.NAMES:
			Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; Starter.build(s); s.rebuild_nets(); var n := 0; var doors := 0
			for d: Vector3i in DIRS: for c in Starter.CELLS: for t in 4: for q: Vector3i in Sets.plan(id).cells:
				if s.cell_comp.has(c + d): continue
				var v := Sets.survey(s, id, c + d - Sets.turned(q, Vector3i.ZERO, t), t)
				if v.why == "": n += 1; doors += int(v.door == "base")
			T.check(n >= 6, "seed %d: %s finds %d places on the lander" % [sd, id, n]); T.check(doors >= 1, "seed %d: %s opens into the lander in %d of them" % [sd, id, doors])
			var at := Vector3i(-1, 1, 0); var before := Ocean.pressure(s.to_world(Vector3(0, 2.5, 0)).y)
			if Sets.fits(s, id, at, 1) != "": continue
			var job := Sets.begin(s, id, at, 1); built_in(job); run_for(3.0)
			T.check(s.compartments.size() == 2 and not s.cell_comp[Vector3i(0, 1, 0)].flooded() and absf(s.cell_comp[Vector3i(0, 1, 0)].pressure() - before) < 25.0, "seed %d: %s goes on and the lander stays dry" % [sd, id])
	WorldGen.setup(1337); Game.seed_ = 1337

func _refusals() -> void:
	var h := home(); var at := Vector3i(0, h.y, 2)
	T.check(Sets.fits(s, "nothing", at, 0) != "" and Sets.begin(s, "nothing", at, 0).is_empty() and Sets.step({}, 5), "unknown sets and empty jobs do no harm")
	T.check(Sets.fits(s, "set_room", Vector3i(0, h.y, 1), 0).contains("base is in the way"), "not inside the base")
	T.check(Sets.fits(s, "set_room", at + Vector3i(0, -3, 0), 0).contains("seabed"), "not in the ground"); T.check(Sets.fits(s, "set_room", Vector3i(0, 60, 0), 0).contains("surface"), "not out of the sea")
	T.check(Sets.fits(s, "set_room", at, 2) == "", "door to the base")
	var lock := s.add_device("locker", Transform3D(Basis.IDENTITY, Vector3(1.25, h.y * 2.5 + 0.07, 4.6))); T.check(Sets.fits(s, "set_room", at, 2).contains("locker is where the door"), "a locker in the doorway: %s" % Sets.fits(s, "set_room", at, 2)); s.remove_device(lock.uid)
	s.set_panel(face(Vector3i(0, h.y, 1), Vector3i(0, 0, 1)), "door"); T.check(Sets.survey(s, "set_room", at, 2).keep.size() == 1 and Sets.survey(s, "set_room", at, 2).swap.is_empty(), "a door that is there serves as it is")
	T.check(Sets.fits(s, "set_workshop", at + Vector3i(0, 0, 1), 0).contains("Would block the door"), "a smelter does not go in front of the base's door: %s" % Sets.fits(s, "set_workshop", at + Vector3i(0, 0, 1), 0))
	var r := s.panels[face(Vector3i(0, h.y, 1), Vector3i(0, 0, 1))] as Panel3; r.ruptured = true; T.check(Sets.fits(s, "set_room", at, 2).contains("torn"), "not on a torn plate"); r.ruptured = false
	s.set_panel(face(Vector3i(0, h.y, 0), Vector3i.DOWN), "moonpool"); T.check(Sets.fits(s, "set_power", Vector3i(0, h.y - 1, 0), 0) != "", "the moon pool stays free")
	var boat := Sim.add_structure("sub", "X", Transform3D(Basis.IDENTITY, Vector3(0, -30, 0))); T.check(Sets.fits(boat, "set_room", at, 0).contains("not on a boat"), "not on a boat"); Sim.remove_structure(boat)

# ------------------------------------------------------------------------------------------------- saved in the middle
func _saved() -> void:
	for cut: int in [1, 7, 15, 24]:
		var h := home(); var at := Vector3i(0, h.y, -2); var job := Sets.begin(s, "set_air", at, 0); var bill := Sets.bill(s, "set_air", at, 0)
		var want := worth(); merge(want, bill.cost); var glass := {}; for k: Vector4i in bill.swap: merge(glass, s.panels[k].def.cost)
		Sets.step(job, cut); T.check(job.i < Sets.plan("set_air").parts.size() + 2, "cut at %d of %d" % [cut, job.i])
		var data: Dictionary = bytes_to_var(var_to_bytes({"sim": Sim.to_data(), "jobs": [job]})); Sim.from_data(data.sim); s = Sim.base
		var j2: Dictionary = data.jobs[0]; built_in(j2); s.rebuild_compartments(); s.rebuild_nets(); var got := worth(); merge(got, glass)
		T.check(same(want, got), "saved after %d parts: all of it is there" % cut); _nets("set_air", j2, "saved after %d parts" % cut); dry(); run_for(5.0); T.check(of(j2, "electrolyser").powered > 0.9, "and it works")

# ------------------------------------------------------------------------------------------------- your own boats
func _shape(q: Structure) -> Array:
	var devs := q.devices.values().map(func(d: Device) -> String: return "%s %s %s %s" % [d.def_id, d.xform.origin.snappedf(0.01), d.xform.basis.z.round(), d.fit]); devs.sort()
	var lines := q.lines.values().map(func(l: Line) -> String: return "%s %d %.2f %s %s %s" % [l.type, l.tier, l.length, l.points[0].snappedf(0.01), l.points[-1].snappedf(0.01), l.a.has("line") or l.b.has("line")]); lines.sort()
	var plates := q.panels.keys().map(func(k: Vector4i) -> String: return "%s %s" % [k, q.panels[k].type]); plates.sort()
	return [plates, devs, lines]
func _boats() -> void:
	Sim.reset(Vector3(0, -40, 0)); s = Sim.base; T.check(Sets.kept().is_empty(), "nothing kept yet"); T.check(not Sets.keep("Empty", Sets.capture(s)), "an empty hull is no design")
	for id: String in Plans.NAMES:
		var one := Sim.add_structure("sub", id, Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, -30, 0))); Plans.build(one, id); var helm: Device
		for d: Device in one.devices.values():
			if d.def_id == "locker" or d.def_id == "locker_large": d.inventory().add("steel_plate", 9)
			if d.def_id == "light_ceiling": d.on = false; d.label = "Chart lamp"
			if d.def_id == "thruster": Assembly.swap(d, "part_propeller_brass")
			if d.def_id == "helm": helm = d
		var host: Line = one.lines.values()[0]; var mid := (host.points[0] + host.points[1]) * 0.5                         # a tee, the way a player branches a cable
		var extra := one.add_device("sub_lamp", Transform3D(Basis.IDENTITY, Vector3(1.25, 0.3, -0.07))); one.add_line("power", 0, {"line": host.uid}, {"dev": extra.uid, "port": 0}, PackedVector3Array([mid, one.port_local(extra, 0)]))
		one.set_open(one.panels.keys()[0], false); var plan := Sets.capture(one); T.check(Sets.keep(" My " + id, plan), "%s is kept" % id)
		Sets._kept_of = ""; T.check(Sets.kept().has("My " + id), "and still there after a restart"); var p := Sets.kept_plan("My " + id)
		T.check(p.parts.size() == plan.parts.size() and same(p.cost, plan.cost) and p.lo.is_equal_approx(plan.lo), "%s reads back the same" % id)
		var two := Sim.add_structure("sub", "again", Transform3D(Basis.IDENTITY, Vector3(40, -30, 0))); var made := {}
		for i in p.parts.size(): Sets.add_part(two, p, i, made)
		Sets.fit_out(two, p); var x := _shape(one); var y := _shape(two)
		y[1] = y[1].map(func(e: String) -> String: return e.replace("part_propeller\"", "X")); x[1] = x[1].map(func(e: String) -> String: return e.replace("part_propeller_brass\"", "X").replace("part_propeller\"", "X"))
		T.check(x[0] == y[0], "%s again: the same plates" % id); T.check(x[1] == y[1], "%s again: the same machines" % id); T.check(x[2] == y[2], "%s again: the same lines" % id)
		var big := func(q: Structure) -> int: q.rebuild_nets(); return q.nets.filter(func(n: Net) -> bool: return n.lines.size() > 0).size()
		T.check(big.call(one) == big.call(two), "%s again: the same circuits" % id); T.check(two.compartments.size() == one.compartments.size() and not two.compartments[0].flooded(), "%s again: the same rooms, dry" % id)
		for d: Device in two.devices.values():
			if d.def_id.begins_with("locker"): T.check(d.inventory().is_empty(), "lockers come empty")
			if d.def_id == "light_ceiling" and d.label == "Chart lamp": T.check(not d.on, "switches and labels as they were")
			for q in d.fit: T.check(q == Assembly.standard(Assembly.part_type(q)), "standard parts only: %s" % q)
		var full := {}; for q: Panel3 in two.panels.values(): merge(full, q.def.cost)
		for d: Device in two.devices.values(): merge(full, Assembly.full_cost(d.def_id)); if d.def_id == "scrubber_lime": merge(full, {"soda_lime": 1})
		for l: Line in two.lines.values(): merge(full, LineArt.cost(l.type, l.tier, l.length))
		T.check(same(full, p.cost), "%s: the bill is the boat" % id); T.check(helm != null, "helm aboard")
	var small := Sets.kept_plan("My MINNOW")
	for i in 20: Sets.keep("Boat %d" % i, small)
	T.check(Sets.kept().size() == Sets.MOST_KEPT, "at most %d are kept: %d" % [Sets.MOST_KEPT, Sets.kept().size()]); T.check(Sets.keep_fault("One more", small).contains("Forget one"), "and says so"); T.check(Sets.keep("Boat 3", small), "one of the same name is replaced")
	Sets.forget("Boat 3"); T.check(not Sets.kept().has("Boat 3") and Sets.kept_plan("Boat 3").parts.is_empty() and Sets.keep("One more", small), "forgetting makes room"); T.check(not Sets.keep("  ", small), "no name, no design")
	var f := FileAccess.open(Sets.folder + "broken.json", FileAccess.WRITE); f.store_string("{\"name\": \"x\", \"plan\": 3"); f.close(); Sets._kept_of = ""; T.check(not Sets.kept().has("x"), "a broken file is passed over")
	for n in Sets.kept(): Sets.forget(n)
	DirAccess.remove_absolute(Sets.folder + "broken.json"); T.check(Sets.kept().is_empty(), "all forgotten")

# ------------------------------------------------------------------------------------------------- with the build tool
func ticks(n := 2) -> void:
	await get_tree().process_frame
	if s.body: s.body.flush()
	for i in n: await get_tree().physics_frame
func aim(from: Vector3, to: Vector3) -> void: b.aim_override = [s.to_world(from), s.xform.basis * (to - from)]
func go(n := 1, input := {}) -> void: for i in n: b.step(0.05, input.duplicate())
## A room that was flooded later: a bilge pump and its own vent make it dry, and it can be breathed in.
func _emptied() -> void:
	var h := home(); var job := Sets.begin(s, "set_room", Vector3i(0, h.y, -2), 0); built_in(job); s.rebuild_compartments(); var room: Compartment = s.cell_comp[Vector3i(0, h.y, -2)]; T.check(not room.flooded(), "it comes dry"); room.water = room.volume; room.mix = GasMix.new(); T.check(room.flooded(), "under water again")
	var pump := s.add_device("bilge_pump", Transform3D(Basis.IDENTITY, Vector3(1.5, h.y * 2.5 + 0.07, -4.3))); s.add_line("power", 0, {"dev": pump.uid, "port": 0}, {"dev": h.battery.uid, "port": 0}, PackedVector3Array([s.port_local(pump, 0), s.port_local(h.battery, 0)])); s.rebuild_nets()
	var t := 0; var lied := false
	var floor_y: float = h.y * 2.5 + 0.08
	while room.level() > floor_y and t < 900: run_for(10.0); t += 10; h.battery.state.charge = h.battery.battery_capacity() * 0.5; lied = lied or pump.status.begins_with("Water comes in")
	run_for(60.0); T.check(room.level() <= floor_y, "no water above the floor after %d s: %.2f m3" % [t, room.water]); T.check(not lied, "the pump does not blame a leak that is not there"); print("  set_room dry in ", t, " s, ", room.pressure(), " kPa, O2 ", room.partial(Defs.Gas.O2))
	T.check(room.partial(Defs.Gas.O2) > 16.0 and room.partial(Defs.Gas.O2) < 60.0, "and can be breathed in: %.1f kPa" % room.partial(Defs.Gas.O2))

func _by_hand() -> void:
	var world := FakeWorld.new(); add_child(world); Game.world = world
	var h := home(); man = load("res://build/structure_manager.gd").new(); world.add_child(man); man.start(true)
	me = Stub.new(); me.position = s.to_world(Vector3(1, h.y * 2.5 + 1, 1)); world.add_child(me); Game.player = me
	b = load("res://build/builder.gd").new(); world.add_child(b); world.sys["builder"] = b; b.set_physics_process(false); b.set_process(false); await ticks()
	b.aim_override = [Vector3(0, 300, 0), Vector3.UP]; b.select("set", "set_power"); b.set_physics_process(false); go()
	T.check(b.active and b.hint.title == "Power room" and not b.hint.valid, "the tool takes a set: %s" % b.hint)
	var y: float = h.y * 2.5; aim(Vector3(1.25, y + 1.5, 10.0), Vector3(1.25, y + 1.2, 5.0)); go(8)
	for i in 400:                                            # the price is worked out in slices of real time: a busy machine needs more steps
		if not b._tool._bill.is_empty(): break
		go()
	go()
	T.check(not b.hint.valid and b.hint.reason.begins_with("Need "), "names what is missing in one line: %s" % b.hint.reason)
	T.check(b.hint.lines[0] == "Door opens into the base." and b.hint.lines[1].contains("cable"), "says what the spot means: %s" % [b.hint.lines]); T.check(b._tool._turn == 2, "the door turned to the base by itself")
	var cost: Dictionary = Sets.bill(s, "set_power", Vector3i(0, h.y, 2), 2).cost; var locker := s.add_device("locker", Transform3D(Basis.IDENTITY, Vector3(-1.5, y + 0.07, -1.5))); await ticks()
	for i: String in cost: var half := int(cost[i]) / 2; me.inventory.add(i, half); locker.inventory().add(i, int(cost[i]) - half)
	go(6); T.check(b.hint.valid and b.hint.reason == "", "paid from pockets and stores: %s" % b.hint.reason)
	go(1, {"rotate": true}); go(6); T.check(b._tool._turn != 2 and b.hint.lines[0].contains("sea"), "one key turns it"); go(1, {"rotate": true}); go(1, {"rotate": true}); go(1, {"rotate": true}); go(6); T.check(b._tool._turn == 2, "four turns and it is back")
	go(1, {"primary": true, "just": true}); go(6, {"primary": true}); T.check(b.jobs.is_empty() and b.hint.hold > 0.2, "a click is not enough"); go(12, {"primary": true}); T.check(b.jobs.size() == 1, "holding places it")
	for i: String in cost: T.check(Stores.count(me.inventory, Stores.of(s), i) == int(Registry.panel("hull").cost.get(i, 0)), "%s is paid to the last" % i)      # the plate that made way for the door came back
	var door := face(Vector3i(0, h.y, 1), Vector3i(0, 0, 1)); T.check(b.jobs[0].swap.has(door) and b.panel_value(s, door).is_empty(), "the plate that gives way is not paid back a second time")
	go(8); T.check(b.hint.reason.contains("going up here") or b.hint.reason.contains("in the way") or not b.hint.valid, "the spot is taken while it builds: %s" % b.hint.reason)
	b.cancel(); var n0 := s.panels.size(); var seconds := 0.0
	while not b.jobs.is_empty() and seconds < 10.0: b._work(0.05); seconds += 0.05
	T.check((s.panels[door] as Panel3).type == "door" and same(b.panel_value(s, door), Registry.panel("door").cost), "the door in its place is worth a door")
	T.check(s.panels.size() == n0 + 5 and seconds > 1.0 and seconds < 4.0, "it builds itself in %.1f s, %d plates" % [seconds, s.panels.size() - n0]); await ticks()
	Game.creative = true; b.select("set", "set_workshop"); b.set_physics_process(false); me.position = s.to_world(Vector3(-20, y, 0)); aim(Vector3(-9.0, y + 1.5, 1.2), Vector3(-2.5, y + 1.2, 1.2)); go(8)
	T.check(b.hint.valid and b.hint.cost == "", "free in creative: %s" % b.hint.reason); me.position = s.to_world(Vector3(-4, y + 0.6, 1)); go(2); T.check(b.hint.reason == "You are in the way.", "not on top of the diver: %s" % b.hint.reason)
	Game.creative = false; b.cancel(); T.check(b.get_child_count() == 0 or not b._tool, "the ghost is gone"); Game.player = null; world.queue_free(); Game.world = null
	for i in 2: await get_tree().process_frame
