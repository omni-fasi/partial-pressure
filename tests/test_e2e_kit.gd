extends Node
## Shared body of the end-to-end playtests (tests/test_e2e_*.gd). Boots the real game scene and plays it through the APIs a player's
## keys reach: looking around, the builder's own aim and buttons, machines' on_use / set_control, crafter.start, the cutter on real ore.
## Time is pushed on with Sim.step; the story is only ever read, never told what happened.
## Run alone it only boots the game and checks that the lander is healthy.
var T
var g: Node
var p: Node3D                                     ## the Player
var st: Node                                      ## story
var b: Node                                       ## builder
var s: Structure                                  ## the base grid
var bad := 0                                      ## health failures so far, so one broken step does not print a thousand lines
const SEED := 1337                                 ## PP_SEED in the environment plays another world
const LANDER: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(2, 1, 0)]

func run() -> void:
	await boot()
	healthy("fresh game")
	await shut()

# ------------------------------------------------------------------------------------------------- the game
var _t0 := 0
## Prints how long the run has taken so far, so the steps that eat the time budget show up.
func lap(what: String) -> void: print("  [%5.1f s] %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, what])

func boot(load_slot := "") -> void:
	_t0 = Time.get_ticks_msec()
	Game.seed_ = int(OS.get_environment("PP_SEED")) if OS.get_environment("PP_SEED") != "" else SEED; Game.difficulty = "standard"; Game.creative = false; Game.flags = {}; Game.known = {}; Game.pending_load = {}
	if load_slot != "":
		var d := Game.read_save(load_slot)
		T.check(not d.is_empty(), "save %s reads back" % load_slot)
		if d.is_empty(): return
		Game.seed_ = d.seed; Game.difficulty = d.difficulty; Game.creative = d.creative; Game.flags = d.flags; Game.known = d.get("known", {}); Game.pending_load = d
	g = load("res://main/game.tscn").instantiate(); add_child(g)
	await frames(20)
	p = Game.player; st = Game.sys("story"); b = Game.sys("builder"); s = Sim.base
	T.check(p != null and st != null and b != null and s != null, "player, story, builder and base exist")

func shut() -> void:
	if b: b.cancel()
	if Game.ui and Game.ui.has_method("close_all"): Game.ui.close_all()
	if g: g.queue_free()
	g = null
	await get_tree().process_frame
	await get_tree().process_frame

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

## Runs the simulation on by `seconds` with the player where they are (breathing, using gas). Physics frames keep coming every so often
## so that streaming, the story and the player's own sensing keep up.
func sim(seconds: float, frame_every := 60.0) -> void:
	var was: bool = Sim.running; Sim.running = false
	var left := seconds; var since := 0.0
	while left > 0.0:
		Sim.step(Defs.SIM_DT); left -= Defs.SIM_DT; since += Defs.SIM_DT
		if since >= frame_every: since = 0.0; await get_tree().physics_frame
	Sim.running = was
	await frames(2)

## Waits (in real physics frames) until the story has ticked `id` off. False if it never does.
func story_done(id: String, max_frames := 90) -> bool:
	for i in max_frames:
		if st.done.has(id): return true
		await get_tree().physics_frame
	return st.done.has(id)

func objective() -> String: return str(st.current.get("id", ""))

## Asserts that `id` is ticked off and the objective moved on to `next`.
func advanced(id: String, next: String) -> void:
	var ok: bool = await story_done(id)
	T.check(ok, "story ticks off '%s' (still on '%s')" % [id, objective()])
	if next != "": await frames(2); T.check(objective() == next, "objective after '%s' is '%s' (it is '%s')" % [id, next, objective()])

func dev(id: String, structure: Structure = null) -> Device:
	var on := structure if structure else s
	for d: Device in on.devices.values(): if d.def_id == id: return d
	return null
func devs(id: String) -> Array:
	var out := []
	for d: Device in s.devices.values(): if d.def_id == id: out.append(d)
	return out
func lander() -> Compartment: return s.cell_comp.get(LANDER[0])
func cell_world(c: Vector3i, local := Vector3.ZERO) -> Vector3: return s.to_world(Structure.cell_center(c) + local)

# ------------------------------------------------------------------------------------------------- the player
## Stands (or floats) the diver at a world position.
func go_to(world_pos: Vector3) -> void:
	p.teleport(world_pos)
	await frames(3)
## Points the view at a world position.
func look(at: Vector3) -> void:
	var d: Vector3 = (at - p.eye_pos()).normalized()
	p.rotation.y = atan2(-d.x, -d.z); p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))
## Looks at something and uses it the way the use key does (through the interactor's target).
func use(at: Vector3, action := "interact") -> Node:
	look(at)
	await frames(3)
	var n: Node = p.interactor.target
	if n and n.has_method("interact"): n.call("interact", p, action)
	await frames(1)
	if Game.ui and Game.ui.has_method("close_all"): Game.ui.close_all()
	return n
func pockets() -> Inventory: return p.inventory
## Moves n items from a store (locker, tray) into the pockets, as dragging them across does.
func take(from: Inventory, id: String, n := -1) -> int:
	var want := from.count(id) if n < 0 else mini(n, from.count(id))
	if want <= 0: return 0
	var left: int = pockets().add(id, want)
	from.remove(id, want - left)
	return want - left
func take_all(from: Inventory) -> void:
	for i in from.slots.size(): from.move(i, pockets())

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

# ------------------------------------------------------------------------------------------------- the builder
## One builder tick with buttons.
func tick(input := {}, dt := 0.05) -> void: b.step(dt, input)
func click() -> void: tick({"primary": true, "just": true}); tick()
## Holds the button for a placement that asks for confirmation.
func hold() -> void:
	tick({"primary": true, "just": true})
	for i in 24: tick({"primary": true})
	tick()

## Places a machine from where the diver stands, looking at `at`. Returns the new device or null (and says why).
## A big machine goes down as a frame on a click; `whole` holds the button instead and has it built at once.
func place(id: String, eye_at: Vector3, at: Vector3, turns := 0, confirm := false, whole := false) -> Device:
	await go_to(eye_at)
	b.select("device", id)
	if not b.active: T.check(false, "builder takes %s" % id); return null
	look(at); await frames(2); look(at)
	for i in turns: tick({"rotate": true})
	tick()
	var before: Array = s.devices.keys()
	if whole and b.hint.get("can_whole", false): hold()
	elif b.hint.get("state", 2) == 1 and confirm: hold()
	elif b.hint.get("valid", false) and b.hint.get("state", 2) == 0: click()
	var made: Device = null
	for k in s.devices: if not before.has(k): made = s.devices[k]
	T.check(made != null and made.def_id == id, "%s placed (%s)" % [id, b.hint.get("reason", "")])
	if made == null and b._tool and b._tool.get("_model"):
		print("    ghost at %s, diver at %s (base frame)" % [s.to_local((b._tool._model as Node3D).global_position), s.to_local(p.global_position)])
	b.cancel()
	await frames(2)
	return made

## World position of a port, a little out from it, for aiming.
func port_at(d: Device, i: int) -> Vector3: return d.structure.to_world(d.structure.port_local(d, i) + d.structure.port_dir(d, i) * 0.02)

## Lays a line from port (a, ap) to port (z, zp): click the first port from `eye_a`, swim to `eye_z`, click the second.
func lay(type: String, a: Device, ap: int, eye_a: Vector3, z: Device, zp: int, eye_z: Vector3, tier := 0) -> Line:
	b.select("line", type, tier)
	if not b.active: T.check(false, "builder takes a %s line" % type); return null
	await go_to(eye_a); look(port_at(a, ap)); await frames(2); look(port_at(a, ap))
	tick({}, 0.3)
	var first: Dictionary = b._tool._target({"from": p.eye_pos(), "dir": p.look_dir()})
	T.check(first.get("end", {}) == {"dev": a.uid, "port": ap}, "%s line starts at %s port %d (%s, %s)" % [type, a.def_id, ap, first.get("end", {}), b.hint.get("reason", "")])
	click()
	await go_to(eye_z); look(port_at(z, zp)); await frames(2); look(port_at(z, zp))
	tick({}, 0.3)
	for i in 400:
		if not b._tool._busy: break
		tick()
	var before: Array = s.lines.keys()
	if b.hint.get("valid", false): click()
	var made: Line = null
	for k in s.lines: if not before.has(k): made = s.lines[k]
	T.check(made != null, "%s line from %s to %s laid (%s, %.1f m)" % [type, a.def_id, z.def_id, b.hint.get("reason", ""), b._tool._len() if b._tool else 0.0])
	b.cancel()
	await sim(0.2)                                # the circuits are rebuilt on the next simulation step
	return made

# ------------------------------------------------------------------------------------------------- health
static func _finite(x: float) -> bool: return not (is_nan(x) or is_inf(x))
static func _mix_ok(m: GasMix) -> bool:
	for i in Defs.GAS_COUNT:
		if not _finite(m.n[i]) or m.n[i] < -1e-6: return false
	return _finite(m.temp)

## Nothing NaN or negative anywhere, the lander livable, the battery not empty. `rooms` are extra compartments that must be breathable too.
func healthy(where: String, rooms: Array = []) -> void:
	var probs: Array[String] = []
	for q: Structure in Sim.structures.values():
		for c: Compartment in q.compartments:
			if not _mix_ok(c.mix) or not _finite(c.water) or c.water < -1e-6 or c.water > c.volume + 1e-3 or not _finite(c.temp) or not _finite(c.pressure()) or not _finite(c.p_full):
				probs.append("%s/%s: bad numbers (water %s, temp %s, p %s)" % [q.name, c.name, c.water, c.temp, c.pressure()])
		for n: Net in q.nets:
			if not _mix_ok(n.mix) or not _finite(n.volume) or not _finite(n.water) or not _finite(n.supply) or not _finite(n.demand) or not _finite(n.stored) or not _finite(n.satisfaction):
				probs.append("%s: %s net has bad numbers" % [q.name, n.type])
			elif n.type == Defs.NET_GAS and n.lines.size() > 0 and n.pressure() > n.capacity(): probs.append("%s: gas net over its rating %.0f kPa" % [q.name, n.pressure()])
		for d: Device in q.devices.values():
			if not _finite(d.powered) or not _finite(d.hp): probs.append("%s: %s has bad numbers" % [q.name, d.def_id])
	var l := lander()
	if l == null: probs.append("the lander is no longer a room")
	else:
		var o2 := l.partial(Defs.Gas.O2); var co2 := l.partial(Defs.Gas.CO2)
		if l.flooded() or l.water > 1.0: probs.append("lander has %.2f m3 of water" % l.water)
		if o2 < 16.0 or o2 > 60.0: probs.append("lander oxygen %.1f kPa" % o2)
		if co2 > 1.0: probs.append("lander CO2 %.2f kPa" % co2)
		if l.temp < 280.0 or l.temp > 312.0: probs.append("lander at %.1f C" % (l.temp - 273.15))
	for c: Compartment in rooms:
		if c.flooded() or c.partial(Defs.Gas.O2) < 16.0 or c.partial(Defs.Gas.O2) > 60.0 or c.partial(Defs.Gas.CO2) > 1.0: probs.append("%s not breathable: O2 %.1f CO2 %.2f kPa water %.1f m3" % [c.name, c.partial(Defs.Gas.O2), c.partial(Defs.Gas.CO2), c.water])
	var bat := dev("battery_small")
	if bat == null or float(bat.state.charge) < 1000.0: probs.append("lander battery is empty")
	var body: Physiology = p.get("physio")
	if p.get("dead") or body.health < 50.0: probs.append("diver hurt: health %.0f (%s)" % [body.health, p.get("death_cause")])
	for f: String in ["core_temp", "o2_sat", "co2_load", "narcosis", "cns", "bends", "health"]:
		if not _finite(float(body.get(f))): probs.append("physiology %s is %s" % [f, body.get(f)])
	if not probs.is_empty() and bad < 12: bad += 1; print("    state at '%s': %s" % [where, report()])
	T.check(probs.is_empty(), "healthy after %s: %s" % [where, "; ".join(probs)])

## One line on how things stand, for the log.
func report() -> String:
	var l := lander(); var bat := dev("battery_small"); var pn: Net = bat.net(0) if bat else null
	return "t %.0f s, lander O2 %.1f CO2 %.2f kPa %.0f kPa %.1f C, battery %.0f kJ, power in %.0f W wanted %.0f W, diver health %.0f" % [Sim.time,
		l.partial(Defs.Gas.O2) if l else -1.0, l.partial(Defs.Gas.CO2) if l else -1.0, l.pressure() if l else -1.0, (l.temp - 273.15) if l else -1.0,
		float(bat.state.charge) / 1000.0 if bat else -1.0, pn.supply if pn else 0.0, pn.demand if pn else 0.0, (p.get("physio") as Physiology).health]
