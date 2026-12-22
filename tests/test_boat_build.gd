extends "res://tests/test_e2e_kit.gd"
## A boat of one's own, from the objective's words to a heavy salvage part brought home with it: the marker, the hull dragged out in room
## mode, plates swapped for a window and a hatch, machines placed and cabled with the build tool, the pumps, the launch, the start, the
## trial, the trip. Only materials are given; everything else goes through the keys and windows a player has. Then a yard design.
const BERTH := Vector2(20, -16)
var k: Device                                     ## the marker
var h: Structure                                  ## the hull on it
var subs: Node
var said: Array[String] = []

func run() -> void:
	Events.toast.connect(func(t: String, _k: String) -> void: said.append(t))
	await boot(); subs = Game.sys("subs"); Sim.running = true
	for o: Dictionary in st._objectives:
		if o.id == "hull": break
		st.done[o.id] = true
	await frames(30); T.check(objective() == "hull", "the story asks for a boat: %s" % objective()); print("  hull: ", st.current.get("text"))
	_fill(); await _marker()
	if k == null: await shut(); return
	await _hull(); lap("hull"); await _machines(); lap("machines"); await _lines(); lap("lines"); await _dry(); lap("dry")
	await _launch(); lap("launched"); await _trial(); lap("trial"); await _salvage(); lap("salvage"); await _design(); lap("design")
	healthy("the boat"); await shut()

## Materials a second evening brings home. Parts too: two of each lie made in the pockets.
func _fill() -> void:
	for i in pockets().slots.size(): pockets().slots[i] = {}
	for e: Array in [["builder", 1], ["welder", 1], ["part_motor", 2], ["part_gearbox", 2], ["part_propeller", 2], ["steel_plate", 200], ["copper_wire", 200], ["mechanical_parts", 40], ["electronics", 20], ["glass", 20], ["acrylic", 12], ["battery_cell", 12], ["pipe", 60], ["polymer", 10]]: pockets().add(e[0], e[1])
	p.select_slot(0)
	p.suit.helmet = true; p.suit.gear.tank = Suit.filled("bottle_small", [0.21, 0.79, 0.0, 0.0, 0.0], 20000.0)

# ------------------------------------------------------------------------------------------------- boat space
func at(v: Vector3) -> Vector3: return h.to_world(v)
## Floats at a point of the hull, eyes on another. Aboard the view turns with the boat.
func stand(eye: Vector3, to: Vector3) -> void:
	p.teleport(at(eye) - Vector3(0, 1.0, 0)); await frames(4); see(to)
func see(to: Vector3) -> void:
	var d: Vector3 = (at(to) - p.eye_pos()).normalized()
	if p.aboard: d = p._frame().inverse() * d
	p.rotation.y = atan2(-d.x, -d.z); p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _marker() -> void:
	var w := Vector3(BERTH.x, 0, BERTH.y); w.y = WorldGen.height(w.x, w.z)
	k = await place("sub_keel", w + Vector3(0, 2.0, -4.5), w)
	if k == null: return
	await frames(20); h = k.call("hull"); print("  marker: ", k.status, " | ", k.call("board")); T.check(h != null, "a berth is marked out")

func _hull() -> void:
	# room mode: hold and drag out the floor, two cells long
	b.select("panel", "hull"); p.teleport(at(Vector3(1.25, 3.0, -3.5))); await frames(3); see(Vector3(1.25, 1.2, 1.2)); tick(); print("  plate hint: ", b.hint)
	tick({"alt": true}); tick(); print("  room hint: ", b.hint)
	see(Vector3(1.25, 0.6, 1.2)); tick({"primary": true, "just": true}); see(Vector3(1.25, 0.0, 3.6)); tick({"primary": true}); tick({"primary": true}); print("  dragged: ", b.hint.title, " ", b.hint.lines, " ", b.hint.cost)
	tick(); await frames(5); T.check(h.panels.size() == 10 and h.compartments.size() == 1, "two cells closed in one drag: %d plates, %d rooms" % [h.panels.size(), h.compartments.size()])
	await swap("window", Vector3(1.25, 1.25, -3.0), Vector3(1.25, 1.25, 0.0)); await swap("hatch", Vector3(1.25, -1.2, 2.4), Vector3(1.25, 0.0, 3.75))
	await frames(5); print("  board: ", k.call("board")); T.check(h.panels.values().any(func(q: Panel3) -> bool: return q.type == "window") and h.panels.values().any(func(q: Panel3) -> bool: return q.type == "hatch"), "a window and a hatch")
	T.check(await story_done("hull"), "the hull is ticked off"); print("  drive: ", st.current.get("text"))
func swap(id: String, eye: Vector3, to: Vector3) -> void:
	b.select("panel", id); await stand(eye, to); tick(); await frames(2); see(to); tick(); var was := h.panels.size()
	print("  %s: %s %s %s" % [id, b.hint.get("title"), b.hint.get("reason"), b.hint.get("lines")])
	if b.hint.get("state") == 1: hold()
	else: click()
	await frames(3); T.check(h.panels.size() == was, "%s takes the place of a plate" % id); b.cancel()

## Puts a machine on the hull from `eye`, looking at `to`: a click, or a hold to have a big one whole.
func fit(id: String, eye: Vector3, to: Vector3, whole := false, turns := 0) -> Device:
	b.select("device", id); await stand(eye, to); await frames(2); see(to)
	for i in turns: tick({"rotate": true})
	tick(); var had := h.devices.keys(); var why: String = "%s | %s" % [b.hint.get("reason"), b.hint.get("lines")]
	if whole: hold()
	else: click()
	var d: Device = null
	for u: int in h.devices: if not had.has(u): d = h.devices[u]
	T.check(d != null and d.def_id == id, "%s goes on the boat (%s)" % [id, why]); b.cancel(); await frames(2)
	if d: print("  %s at %s facing %s" % [id, d.xform.origin, d.xform.basis.z])
	return d

func _press(target: Vector3, done: Callable, most: int) -> void:
	see(target); await frames(20); Input.action_press("primary")
	for i in most:
		see(target); await get_tree().physics_frame
		if done.call(): break
	Input.action_release("primary"); await frames(3)

var bat: Device
var tank: Device
var bal: Device
var bal2: Device
var helm: Device
var push: Array[Device] = []
func _machines() -> void:
	# the first thruster by hand, the other whole with one hold
	var one := await fit("thruster", Vector3(0.6, 1.4, 8.6), Vector3(0.6, 1.2, 5.0)); if one == null: return
	T.check(not one.finished(), "a click is a frame")
	await sim(1.0); print("  board: ", k.call("board").lines.map(func(e: Dictionary) -> String: return "%s: %s" % [e.label, e.text])); print("  drive count: ", st.current.get("progress"), "/", st.current.get("goal"))
	await stand(Vector3(0.6, 1.3, 7.8), one.xform.origin); await _press(one.xform * Assembly.middle(one.def), func() -> bool: return one.finished(), 900); T.check(one.finished(), "parts, then the weld: %s %s" % [one.fit, p.focus]); push.append(one)
	T.check(await story_done("drive"), "the drive is ticked off"); print("  start: ", st.current.get("text"))
	var two := await fit("thruster", Vector3(1.9, 1.4, 8.6), Vector3(1.9, 1.2, 5.0), true)
	if two: push.append(two)
	bal = await fit("ballast_tank", Vector3(6.4, 1.2, 2.5), Vector3(2.5, 0.8, 2.5), true); bal2 = await fit("ballast_tank", Vector3(-4.0, 1.2, 2.5), Vector3(0.0, 0.8, 2.5), true)
	await fit("sub_lamp", Vector3(0.4, 2.3, -3.0), Vector3(0.5, 2.3, 0.0))
	helm = await fit("helm", Vector3(1.25, 1.6, 2.6), Vector3(1.25, 0.05, 0.75), true)
	bat = await fit("battery_small", Vector3(1.6, 1.6, 2.8), Vector3(0.0, 0.5, 1.95)); tank = await fit("tank_gas", Vector3(1.3, 5.4, 6.0), Vector3(1.25, 2.6, 3.6)); await fit("locker", Vector3(1.6, 1.6, 2.8), Vector3(0.0, 0.5, 4.3)); await fit("light_ceiling", Vector3(1.2, 1.2, 3.4), Vector3(1.25, 2.5, 2.6))
	await frames(80); T.check(h.devices.values().all(func(d: Device) -> bool: return d.finished()), "all machines finished")
	T.check(helm == null or helm.xform.basis.z.dot(Vector3.BACK) > 0.9, "the helm looks at the bow window")

## A line between two ports, clicked from beside each.
func run_line(type: String, a: Device, ap: int, z: Device, zp: int, tier := 0) -> void:
	if a == null or z == null: return
	b.select("line", type, tier)
	for e: Array in [[a, ap], [z, zp]]:
		var d: Device = e[0]; var w := h.port_local(d, e[1]); var o := h.port_dir(d, e[1]); var best := Vector3.INF
		for v: Vector3 in [Vector3(0, 0.5, 0) + o, o * 1.2, Vector3(0, 0.9, 0), Vector3(0.9, 0.4, 0), Vector3(-0.9, 0.4, 0), Vector3(0, 0.4, 0.9), Vector3(0, 0.4, -0.9), Vector3(0, -0.8, 0) + o, Vector3(0, -0.9, 0) + o * 0.3, Vector3(0, -0.8, 0.5) + o * 0.3]:
			var eye := w + v; var hit: Dictionary = b.ray(at(eye), at(w + o * 0.03) - at(eye), Defs.L_STRUCTURE | Defs.L_DEVICE, eye.distance_to(w + o * 0.03) - 0.02)
			if hit.is_empty() and (h.cell_comp.has(Structure.cell_of(eye)) == h.cell_comp.has(Structure.cell_of(w))): best = eye; break
		if best == Vector3.INF: T.check(false, "nowhere to see %s port %d from" % [d.def_id, e[1]]); return
		p.teleport(at(best) - Vector3(0, 0.6, 0)); await frames(3); p.global_position += at(best) - p.eye_pos(); see(w + o * 0.02); tick({}, 0.3)
		for i in 400: if b._tool._busy: tick()
		if d == z: print("    line %s-%s: %s %s" % [a.def_id, z.def_id, b.hint.get("reason"), b.hint.get("lines")])
		click()
	T.check(a.net(ap) != null and h.lines.values().any(func(l: Line) -> bool: return l.b.get("dev", 0) == z.uid and l.b.port == zp or l.a.get("dev", 0) == z.uid and l.a.port == zp), "%s from %s to %s: %s" % [type, a.def_id, z.def_id, b.hint.get("reason", "")]); b.cancel()

func _lines() -> void:
	if helm == null or bat == null: return
	await run_line("power", bat, 0, helm, 0)
	for t in push: await run_line("power", bat, 0, t, 0)
	for t: Device in [bal, bal2]: await run_line("power", bat, 0, t, 0); await run_line("gas", tank, 0, t, 1)
	for d: Device in h.devices.values(): if d.def_id in ["sub_lamp", "light_ceiling"]: await run_line("power", bat, 0, d, 0)
	await sim(1.0); print("  board: ", k.call("board").lines.map(func(e: Dictionary) -> String: return "%s: %s" % [e.label, e.text]), " ", k.status)

func _dry() -> void:
	print("  controls: ", k.controls().map(func(c: Dictionary) -> String: return c.label)); T.check(k.state.drain, "the pumps start by themselves"); var t := 0.0
	while k.state.drain and t < 400.0: await sim(5.0); t += 5.0
	var c: Compartment = h.compartments[0]; print("  dry after %.0f s: %s, water %.2f, %.0f kPa, O2 %.0f kPa" % [t, k.status, c.water, c.pressure(), c.partial(Defs.Gas.O2)]); T.check(c.water < 0.1, "the yard pumps her dry with nothing but the marker"); T.check(c.partial(Defs.Gas.O2) > 16.0, "and the air can be breathed")
	t = 0.0
	while k.status != "Ready to launch" and t < 300.0: await sim(5.0); t += 5.0
	print("  board after %.0f s: %s %s" % [t, k.status, k.call("board").lines.map(func(e: Dictionary) -> String: return "%s: %s" % [e.label, e.text])]); T.check(k.status == "Ready to launch", "every lamp green: " + k.status)

## Pushes the whole world on while the pilot holds the stick.
func drive(seconds: float, move: Callable) -> void:
	Sim.running = false; subs.set_physics_process(false)
	for i in int(seconds * 10.0):
		for j in 6:
			if p.controlling == helm: helm.call("control", {"move": move.call()}, 1.0 / 60.0)
			subs.call("advance", 1.0 / 60.0)
		Sim.step(0.1)
		if i % 20 == 0: await get_tree().physics_frame
	subs.set_physics_process(true); Sim.running = true

var boat: SubBody
func _launch() -> void:
	said.clear(); boat = k.call("boat"); k.call("on_use", p, "alt_interact"); await frames(5); print("  said: ", said); T.check(not boat.clamped, "launched"); T.check(not helm.state.started, "asleep")
	print("  start: ", st.current.get("text"))
	# in through the hatch
	var key := Vector4i.MAX
	for q: Vector4i in h.panels: if h.panels[q].type == "hatch": key = q
	await sim(3.0); h.set_open(key, true); await sim(4.0); var c: Compartment = h.compartments[0]; T.check(c.water < 1.0, "the open hatch keeps the sea out: %.2f m3" % c.water)
	await stand(Vector3(1.25, 1.5, 2.2), Vector3(1.25, 1.0, 0.5)); h.set_open(key, false); await frames(10); T.check(p.aboard == h, "aboard")
	await use(at(helm.xform * Vector3(0, 0.9, 0.1))); T.check(p.controlling == helm, "at the helm: %s" % p.controlling)
	await frames(30); Input.action_press("primary"); await frames(110); Input.action_release("primary"); T.check(boat.starter.running() or helm.state.started, "held to start")
	for i in 400: if boat.starter.running(): await get_tree().physics_frame
	await frames(5); T.check(boat.has_power(), "she runs"); print("  said: ", said); T.check(await story_done("start"), "the start is ticked off"); print("  trial: ", st.current.get("text"))

func _trial() -> void:
	print("  ", boat.trial().lines.map(func(l: Dictionary) -> String: return l.label)); if p.controlling != helm or not boat.has_power(): return
	var o := func(v: Vector3) -> Callable: return func() -> Vector3: return v
	await drive(5.0, o.call(Vector3(0, 1, 0))); await drive(12.0, o.call(Vector3(0, 0, -1)))
	for i in 30: if not boat.trial().lines[1].done: await drive(1.0, o.call(Vector3(1, 0, 0)))
	await drive(2.0, o.call(Vector3.ZERO))
	for i in 3: if not boat.trial().lines[2].done: await drive(7.0, o.call(Vector3(0, 1 if boat.depth() > 14.0 else -1, 0))); await drive(12.0, o.call(Vector3.ZERO))
	for i in 40: if boat.trial().running: await drive(1.0, func() -> Vector3: return Vector3(0, 0, clampf(boat.speed, -1.0, 1.0)))
	print("  trial: ", boat.trial().lines.map(func(l: Dictionary) -> String: return "%s: %s" % [l.label, l.text]), " ", helm.state.sheet, " depth %.0f alt %.0f" % [boat.depth(), boat.altitude])
	T.check(not boat.trial().running and not (helm.state.sheet as Dictionary).is_empty(), "the trial comes to an end"); T.check((helm.state.sheet.get("notes", ["none"]) as Array).is_empty(), "nothing to fix on a sensible boat"); T.check(await story_done("trial"), "and the story notices")

## Steers for a point, a little above the ground on the way. True once within `near`.
func sail(to: Vector3, near: float, most := 400.0) -> bool:
	var t := 0.0; var go := func() -> Vector3:
		var d := to - h.xform * boat._com; var flat := Vector2(d.x, d.z); var off := angle_difference(boat.heading(), atan2(d.x, -d.z)); var far := flat.length()
		var up := 1.0 if boat.altitude < 5.0 and far > 25.0 else (clampf(d.y * 0.5, -1.0, 1.0) if far < 45.0 else (0.0 if boat.altitude < 14.0 else -0.6))
		return Vector3(clampf(off * 2.0, -1.0, 1.0), up, -clampf(far * 0.06, 0.0, 1.0) if absf(off) < 0.6 else 0.0)
	while t < most:
		if (h.xform * boat._com).distance_to(to) < near: return true
		await drive(2.0, go); t += 2.0
	return false

func _salvage() -> void:
	if p.controlling != helm: return
	var pois := Game.sys("pois"); var best := {}
	for d: Dictionary in pois.salvage_list(): if d.heavy and (best.is_empty() or -d.pos.y < -best.pos.y): best = d
	print("  going for %s, %.0f m off, %.0f m down, she is good for %.0f m more" % [best.item, best.pos.distance_to(h.xform.origin), -best.pos.y, boat.margin]); var t0 := Sim.time; var e0: float = boat.energy().charge
	var there: bool = await sail(best.pos + Vector3(0, 3.5, 0), 6.5); print("  there: %s after %.0f s, battery %d%%, air %.0f, %.1f m from it" % [there, Sim.time - t0, int(boat.energy().charge * 100), boat.air().blows, (h.xform * boat._com).distance_to(best.pos)]); T.check(there, "the boat gets to the wreck")
	await drive(4.0, func() -> Vector3: return Vector3.ZERO); pois.build_now(best.find_id); await frames(5)
	p.end_control(); p.teleport(best.pos + Vector3(0, 1.0, 1.6)); await frames(5); var part: Node3D = pois._parts[best.item]; print("  ", part.interact_info(p)); said.clear(); part.interact(p, "interact"); print("  said: ", said); await frames(5)
	var c: Node = get_tree().get_nodes_in_group("liftable").filter(func(n: Node) -> bool: return n.get("part") == best.item)[0]; print("  hanging: ", c.interact_info(p))
	c.interact(p, "interact"); await frames(5); T.check(pockets().count(best.item) == 1, "with the boat's locker beside it the heavy part comes aboard without a lift bag: %s" % [said])
	await stand(Vector3(1.25, 1.5, 2.2), Vector3(1.25, 1.0, 0.5)); await frames(10); await frames(40); see(helm.xform * Vector3(0, 0.9, 0.1)); await frames(6); var seen: Node = p.interactor.target
	if seen: seen.call("interact", p, "interact")
	await frames(3); T.check(p.controlling == helm, "back at the helm: %s, aboard %s, %s, %s" % [seen, p.aboard, p.mode, h.to_local(p.global_position)])
	if p.controlling != helm: return
	var home := k.world_pos() + Vector3(0, 6, 0); T.check(await sail(home, 9.0), "and home again, %.0f m left" % (h.xform * boat._com).distance_to(home)); print("  home after %.0f s, battery %d%% of %d%%" % [Sim.time - t0, int(boat.energy().charge * 100), int(e0 * 100)])
	await drive(6.0, func() -> Vector3: return Vector3(0, 0, clampf(boat.speed, -1.0, 1.0))); p.end_control(); said.clear(); k.set_control("haul", true); await drive(7.0, func() -> Vector3: return Vector3.ZERO); T.check(boat.clamped, "hauled in: %s" % [said])

func _design() -> void:
	helm.set_control("name", "Bot Otter"); said.clear(); k.set_control("keep", true); T.check(Sets.kept().has("Bot Otter"), "kept: %s" % [said])
	if not Sets.kept().has("Bot Otter"): return
	var n := [h.panels.size(), h.devices.size(), h.lines.size()]
	# far away and dead: the yard tows her in; with power left she has to sail
	k.set_control("launch", true); if boat.clamped: k.set_control("launch", true)
	T.check(not boat.clamped, "launched again: %s" % [said]); h.xform.origin += Vector3(60, 12, 30); boat.global_place(); await frames(3)
	said.clear(); k.set_control("haul", true); T.check(not boat.clamped, "a boat that can sail is not towed: %s" % [said])
	for d: Device in h.devices.values(): if d.def_id == "battery_small": d.state.charge = 0.0
	p.end_control(); p.teleport(k.world_pos() + Vector3(3, 1, 6)); await sim(1.0); said.clear()
	k.set_control("haul", true); await frames(5); T.check(boat.clamped and h.xform.origin.distance_to(k.world_pos()) < 12.0, "a dead boat is towed in from 70 m: %s" % [said])
	await shut(); await boot(); Game.seed_ = SEED; subs = Game.sys("subs"); _fill(); await _marker(); if k == null: return
	# a new game: the same boat again, paid from finished parts and plates
	k.set_control("design", "Bot Otter"); var bill: Dictionary = k.readouts().filter(func(r: Dictionary) -> bool: return r.key == "cost")[0]; print("  bill: ", bill.value); T.check(not bill.get("warn", false), "the pockets hold it"); var motors := pockets().count("part_motor"); said.clear(); k.set_control("build", true); T.check(k.call("busy"), "the yard starts: %s" % [said]); T.check(pockets().count("part_motor") < motors, "finished motors are used"); h = k.call("hull"); var t := 0.0
	while k.call("busy") and t < 60.0: await sim(2.0); t += 2.0
	await sim(2.0); T.check([h.panels.size(), h.devices.size(), h.lines.size()] == n, "the same boat in a new game: %s %s" % [[h.panels.size(), h.devices.size(), h.lines.size()], n]); T.check(k.status == "Ready to launch", "ready: " + k.status)
	Sets.forget("Bot Otter"); T.check(not Sets.kept().has("Bot Otter"), "forgotten again")
