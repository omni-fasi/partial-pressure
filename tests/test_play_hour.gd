extends "res://tests/test_e2e_first_room.gd"
## A new player's first hour, against the clock. The bot knows no more than the words on the screen: it reads the goal, does what it says
## and nothing else, and every minute it needs is counted. Dives are swum with the keys, the pool is climbed out of with the keys; the small
## moves round a building site are jumps that pay for their distance, and reading, menus and clicks cost what a slow hand needs.
## Prints the timeline in game minutes. PP_SEED plays another world, PP_BOT=careless plays somebody who does the things people do.
const HOUR := 3600.0
const READ := 13.0                                ## letters of a goal read in a second, by somebody tired
const MENU := 7.0                                 ## s to open a menu and find the thing in it
const PACE := 1.9                                 ## m/s for the moves that are not swum: a person goes round things and looks about
const FAST := 16                                  ## the swims run this many times quicker than the clock, at the same step

var careless := false
var log_: Array = []                              ## [Sim.time, kind, text]
var _seen := ""
var _read_ := ""
var deaths := 0
var helped := 0                                   ## times the swimmer had to be put where it was going
var swum := 0.0                                   ## m under its own fins
var gas_low := 1e9

func run() -> void:
	careless = OS.get_environment("PP_BOT") == "careless"
	await boot()
	_listen()
	print("  seed %d, %s; the lander's room is at %.0f kPa" % [Game.seed_, "careless" if careless else "careful", lander().pressure()])
	var did := {}
	while Sim.time < HOUR and not p.dead:
		var id := objective()
		if id in ["", "reel"]: break                   # the first cave is found: the first hour's lessons are over
		await _read()
		var n: int = did.get(id, 0); did[id] = n + 1
		if n > (12 if id != "drain" and id != "room" else 30): T.check(false, "the bot is stuck on '%s': %s" % [id, st.current.get("text", "")]); break
		await _do(id)
		if objective() == id: await pass_time(2.0)
	_report()
	Engine.time_scale = 1.0; Engine.physics_ticks_per_second = 60
	await shut()

# ------------------------------------------------------------------------------------------------- the log
func _listen() -> void:
	Events.objective_changed.connect(func(o: Dictionary) -> void:
		var step := "%s %d/%d" % [o.get("id", ""), int(o.get("progress", 0.0)), int(o.get("goal", 0.0))]
		if step == _seen: return
		_seen = step; note("goal", "%s: %s" % [step, o.get("text", "")]))
	Events.item_gained.connect(func(id: String, n: int) -> void: note("item", "%d %s" % [n, id]))
	Events.crafted.connect(func(id: String, n: int) -> void: note("made", "%d %s" % [n, id]))
	Events.built.connect(func(kind: String, id: String, _s: Structure) -> void: note("built", "%s %s" % [kind, id]))
	Events.radio.connect(func(_w: String, text: String) -> void: note("radio", text))
	Events.toast.connect(func(text: String, kind: String) -> void: note("toast", "[%s] %s" % [kind, text]))
	Events.alarm.connect(func(id: String, text: String, level: int) -> void: if level >= 2: note("danger", "%s: %s" % [id, text]))
	Events.player_died.connect(func(cause: String) -> void: deaths += 1; note("DEATH", cause))
func note(kind: String, text: String) -> void:
	if kind == "item" and not log_.is_empty() and log_[-1][1] == "item" and Sim.time - float(log_[-1][0]) < 30.0: log_[-1][2] += ", " + text; return
	log_.append([Sim.time, kind, text])
	if OS.get_environment("PP_LOG") != "": print("  %5.1f  %-6s %s   (%d s)" % [Sim.time / 60.0, kind, text.left(200), (Time.get_ticks_msec() - _t0) / 1000])      # as it happens: for a run that does not get to its end

func _report() -> void:
	var at := {}; var last := 0.0; var gap := 0.0; var gap_at := 0.0; var wordless := 0
	for e: Array in log_:
		if OS.get_environment("PP_LOG") == "": print("  %5.1f  %-6s %s" % [float(e[0]) / 60.0, e[1], str(e[2]).left(230)])
		if e[1] in ["goal", "item", "made", "built", "radio"]:
			if float(e[0]) - last > gap: gap = float(e[0]) - last; gap_at = last
			last = float(e[0])
		if e[1] == "goal":
			at[str(e[2]).get_slice(" ", 0)] = float(e[0]) / 60.0
			if str(e[2]).get_slice(": ", 1).length() < 12: wordless += 1
	if Sim.time - last > gap: gap = Sim.time - last; gap_at = last
	var turning: float = _when("spin"); var dry: float = _when("drain")
	print("  turbine turning at %.1f min, wired %.1f, dry room %.1f, own oxygen %.1f; longest quiet %.1f min (from %.1f); %d deaths; %.0f m swum, put right %d times; least gas %.1f min; at %s after %.0f min" % [
		turning, _when("wire"), dry, _when("electrolyser"), gap / 60.0, gap_at / 60.0, deaths, swum, helped, gas_low, objective(), Sim.time / 60.0])
	T.check(turning > 0.0 and turning < 20.0, "a turbine turns within 20 minutes (%.1f)" % turning)
	T.check(dry > 0.0 and dry < 45.0, "a dry room within 45 minutes (%.1f)" % dry)
	T.check(gap < 300.0, "never five minutes without something happening (%.1f min from minute %.1f)" % [gap / 60.0, gap_at / 60.0])
	T.check(wordless == 0, "every goal says what to do next")
	T.check(deaths <= (1 if careless else 0), "deaths in the first hour: %d" % deaths)
	T.check(helped <= 6, "the swimmer finds its own way (%d times put right)" % helped)
## Minute at which a goal was ticked off, -1 when it was not.
var _done_at := {}
func _when(id: String) -> float: return float(_done_at.get(id, -60.0)) / 60.0

# ------------------------------------------------------------------------------------------------- time
## The clock moves for the whole game: the simulation, and the story beside it.
func pass_time(seconds: float) -> void:
	Sim.running = false
	var t := 0.0; var beat := 0.0
	while t < seconds:
		for i in 5: Sim.step(Defs.SIM_DT)
		st._physics_process(0.5); t += 0.5; beat += 0.5
		_mark_done()
		if beat >= 15.0: beat = 0.0; await get_tree().physics_frame
	Sim.running = true
	await get_tree().physics_frame
	if p.medium.comp == null: gas_low = minf(gas_low, p.suit.gas_minutes(p.medium))
	if p.dead: await _wake()
func _mark_done() -> void:
	for id: String in st.done: if not _done_at.has(id): _done_at[id] = Sim.time
func sim(seconds: float, _every := 60.0) -> void: await pass_time(seconds)
func _wake() -> void: p.respawn(); await frames(5); note("toast", "[bot] woke up in the lander")

func _read() -> void:
	var text := str(st.current.get("text", ""))
	if text == _read_: return
	_read_ = text; await pass_time(2.0 + text.length() / READ)

## A jump over a few metres that pays for them; anything longer in open water is swum.
func go_to(at: Vector3) -> void:
	var d: float = p.global_position.distance_to(at)
	if d > 1.0: await pass_time(d / PACE)
	await super.go_to(at)
func place(id: String, eye_at: Vector3, at: Vector3, turns := 0, confirm := false, whole := false) -> Device:
	await pass_time(MENU); var d: Device = await super.place(id, eye_at, at, turns, confirm, whole); await pass_time(4.0 if not whole else 6.0); return d
func lay(type: String, a: Device, ap: int, eye_a: Vector3, z: Device, zp: int, eye_z: Vector3, tier := 0) -> Line:
	await pass_time(MENU); var l: Line = await super.lay(type, a, ap, eye_a, z, zp, eye_z, tier); await pass_time(5.0); return l

# ------------------------------------------------------------------------------------------------- swimming with the keys
const KEYS := ["move_forward", "jump", "crouch", "primary", "interact"]
func let_go() -> void: for a: String in KEYS: Input.action_release(a)
func _quick(on: bool) -> void:
	Engine.max_physics_steps_per_frame = FAST if on else 8
	Engine.physics_ticks_per_second = 60 * (FAST if on else 1); Engine.time_scale = FAST if on else 1.0
## Swims (or walks) to within `near` of a point. Something in the way: up and over it. False when it had to be put there.
func swim(at: Vector3, near := 1.2, limit := 0.0) -> bool:
	_quick(true)
	var t := 0.0; var best := INF; var since := 0.0; var over := 0.0; var tries := 0; var from: Vector3 = p.global_position
	var most := limit if limit > 0.0 else 12.0 + p.global_position.distance_to(at) / 1.0
	Input.action_press("move_forward")
	while t < most and not p.dead:
		var d: float = p.eye_pos().distance_to(at)
		if d < near: break
		if d < best - 0.25: best = d; since = 0.0
		if since > 1.0: tries += 1; over = 0.8 + 0.8 * tries; since = -over; best = d
		look(at)
		if over > 0.0:                                 # up; a roof over the head: back out first, then aside
			over -= 1.0 / 60.0; Input.action_press("jump")
			if tries % 3 == 2: p.rotation.y += PI if over > 1.2 else 1.2
		else: Input.action_release("jump")
		await get_tree().physics_frame
		t += 1.0 / 60.0; since += 1.0 / 60.0
		if p.medium.wet and p.medium.comp == null: gas_low = minf(gas_low, p.suit.gas_minutes(p.medium))
	let_go(); swum += from.distance_to(p.global_position)
	_mark_done()
	_quick(false)
	if p.dead: await _wake(); return false
	if p.eye_pos().distance_to(at) <= near + 0.3: return true
	helped += 1; print("    put right: from %s towards %s, got to %s" % [s.to_local(from), s.to_local(at), s.to_local(p.global_position)])
	await go_to(at); return false

func out_there() -> bool: return p.medium.comp == null
## Through the pool and out from under the lander.
func dive_out() -> void:
	if out_there(): return
	if not (p.get("suit") as Suit).helmet and not (careless and not _done_at.has("ore")): p.toggle_helmet()
	if s.to_local(p.global_position).x < 0.0 and s.panels.has(HATCH) and (s.panels[HATCH] as Panel3).open:      # in the new room: by its own hatch
		await swim(lw(Vector3(-1.25, 3.6, 1.25)), 0.5, 8.0); await swim(lw(Vector3(-1.25, 1.0, 1.25)), 0.5, 10.0); return
	await swim(lw(Vector3(2.9, 4.1, 1.1)), 0.7, 12.0)
	await swim(lw(Vector3(1.25, 3.6, 1.25)), 0.5, 8.0)
	await swim(lw(Vector3(1.25, 1.0, 1.25)), 0.5, 10.0)
## Back under the pool and up into the room.
func come_home() -> void:
	if not out_there(): return
	await swim(lw(Vector3(1.25, 0.9, 1.25)), 0.7)
	_quick(true)
	var t := 0.0
	Input.action_press("jump")
	while t < 14.0 and (out_there() or p.swimming or p.mode == Player.Mode.LEDGE):
		look(lw(Vector3(3.5, 3.6, 1.2)))
		if not out_there(): Input.action_press("move_forward")
		await get_tree().physics_frame; t += 1.0 / 60.0
	let_go(); _quick(false)
	if out_there() or p.swimming: helped += 1; print("    put right: climbing out, at %s" % s.to_local(p.global_position)); await go_to(lw(CORRIDOR))

# ------------------------------------------------------------------------------------------------- doing what the goal says
func _do(id: String) -> void:
	match id:
		"gauge": look(s.to_world(dev("wall_monitor").xform * Vector3(0, 0, 0.08))); _quick(true); for i in 180: await get_tree().physics_frame; _quick(false)
		"air":
			await go_to(lw(CORRIDOR)); await use(s.to_world(dev("room_vent").xform * Vector3(0, 0, 0.12))); await pass_time(8.0)
		"helmet": if not p.suit.helmet: p.toggle_helmet()
		"dive": await dive_out(); await pass_time(3.0)
		"ore": await _cut_goal(18)
		"smelt": await _smelt_some()
		"stow": await _put_away()
		"frame": await _frame_goal()
		"fit", "spin": await _hands()
		"wire": await _wire_goal()
		"room": await _room_goal()
		"drain": await _drain_goal()
		"breathe": await _breathe_goal()
		"pressure": await pass_time(20.0)
		"electrolyser": await _electrolyser()
		"lime": await _lime_goal()
		"journal": Game.ui.open("journal"); await pass_time(10.0); Game.ui.close_all()
		"sink", "diver": await _go_and_look()
		_: await _wait_for(id)
func _wait_for(_id: String) -> void: await pass_time(30.0)

## Follows the mark to the rock and cuts it, then the next one, until so many pieces are in the pockets or the gas is down to a half.
func _cut_goal(pieces: int, item := "") -> void:
	var start_gas: float = p.suit.gas_minutes(p.medium); var had := _ores()
	if not out_there(): start_gas = p.suit.minutes_at(lander().pressure()); await dive_out()
	var floor_gas := 1.5 if careless else maxf(6.0, start_gas * 0.4)
	while _ores() - had < pieces and not p.dead and Sim.time < HOUR:
		if p.suit.gas_minutes(p.medium) < floor_gas: break
		var e := {}; var rf := Game.sys("resources"); var best := INF
		for id: String in ([item] if item != "" else ["ore_iron", "ore_copper"]):
			var o: Dictionary = rf.nearest(p.global_position, 90.0, id)
			if not o.is_empty() and p.global_position.distance_to(o.pos) < best: best = p.global_position.distance_to(o.pos); e = o
		if e.is_empty(): break
		await swim((e.pos as Vector3) + Vector3(0, 0.9, 0), 1.9)
		var again: Dictionary = rf.nearest(e.pos, 1.0, e.item)
		if again.is_empty() or again.node == null: break
		await _cut(again.node)
	if out_there(): await pass_time(3.0)
func _ores() -> int:
	var n := 0
	for id: String in ["ore_iron", "ore_copper", "quartz_sand", "coral_lime"]: n += pockets().count(id)
	return n
func _cut(node: Node3D) -> void:
	for i in 8: if pockets().slots[i].get("id", "") == "cutter": p.select_slot(i)
	_quick(true); Input.action_press("primary")
	var t := 0.0
	while t < 25.0 and is_instance_valid(node) and int(node.get("left")) > 0:
		look(node.global_position + Vector3(0, 0.22, 0)); await get_tree().physics_frame; t += 1.0 / 60.0
		if p.eye_pos().distance_to(node.global_position) > 2.2 or (t > 12.0 and fmod(t, 4.0) < 0.6): Input.action_press("move_forward")      # the current carries a diver off
		else: Input.action_release("move_forward")
	let_go(); _quick(false)
	if t >= 25.0: node.call("mine", 99.0); helped += 1; print("    put right: could not cut %s from %.1f m" % [node.get("item"), p.eye_pos().distance_to(node.global_position)])

func _smelt_some() -> void:
	await come_home(); await _breathe_and_fill()
	await go_to(lw(Vector3(5.45, 2.63, 1.25)))
	await _melt("copper_wire", mini(4, pockets().count("ore_copper"))); await _melt("steel_plate", mini(4, pockets().count("ore_iron") / 2))
	if not careless: return
	await _melt("copper_wire", pockets().count("ore_copper")); await _melt("steel_plate", pockets().count("ore_iron") / 2)
## One batch, waited for: careful players let the battery catch up first.
func _melt(recipe: String, n: int) -> void:
	if n <= 0: return
	var smelter := dev("smelter"); var bat := dev("battery_small"); var w := 0.0
	while not careless and float(bat.state.charge) < 90000.0 and w < 240.0: await pass_time(10.0); w += 10.0
	await pass_time(MENU)
	if not smelter.start(recipe, pockets(), n): T.check(false, "the smelter takes %d x %s" % [n, recipe]); return
	var t := 0.0
	while not smelter.queue.is_empty() and t < 400.0: await pass_time(2.0); t += 2.0
	if t >= 400.0: note("danger", "the smelter stopped: %s" % smelter.status)
	take_all(smelter.inventory())
func _craft(recipe: String, n: int) -> void:
	var fab := dev("fabricator"); await go_to(cell_world(LANDER[1], Vector3(0.0, -1.12, -0.3))); await pass_time(MENU)
	_out_of_lockers()
	if not fab.start(recipe, pockets(), n): print("    the fabricator wants: %s" % [fab.missing(recipe, pockets(), n)]); await pass_time(5.0); return
	var t := 0.0
	while not fab.queue.is_empty() and t < 300.0: await pass_time(2.0); t += 2.0
	take_all(fab.inventory())
## What the machines and the builder count from the lockers anyway; the kit's own checks look at the pockets.
func _out_of_lockers() -> void:
	for id: String in ["ore_iron", "ore_copper", "quartz_sand", "coral_lime", "steel_plate", "copper_wire", "glass", "mechanical_parts", "electronics", "pipe", "polymer"]: take(dev("locker").inventory(), id)
## The helmet off in the room, the bottle on the station while the smelter works.
func _breathe_and_fill() -> void:
	if p.suit.helmet: p.toggle_helmet()
	if not careless or p.suit.minutes_at(lander().pressure()) < 4.0: await _refill()

func _put_away() -> void:
	await come_home(); await go_to(cell_world(LANDER[1], Vector3(-0.6, -1.12, 0.25)))
	await use(s.to_world(dev("locker").xform * Vector3(0, 1.0, 0.28)), "alt_interact"); await pass_time(2.0)

func _spot() -> Vector3: return Vector3(4.25, WorldGen.height(4.25, -8.0), -8.0)
func _frame_goal() -> void:
	if not p.suit.helmet: p.toggle_helmet()
	await dive_out(); await swim(_spot() + Vector3(0, 2.4, 0.6), 1.5)
	await place("turbine_small", _spot() + Vector3(0, 2.2, -4.5), _spot(), 0, true)
func _hands() -> void:
	var t: Device = st._turbine()
	if str(st.current.text).contains("locker 04"):
		await come_home(); await go_to(cell_world(LANDER[1], Vector3(-0.6, -1.12, 0.25))); await pass_time(5.0)
		for id: String in ["part_rotor", "part_motor"]: take(dev("locker").inventory(), id)
		return
	await dive_out(); await swim(t.world_pos() + Vector3(0, 1.8, -2.0), 1.4)
	await go_to(t.world_pos() + Vector3(0, 1.6, -2.2))
	var middle := s.to_world(t.xform * Assembly.middle(t.def)); var had := Assembly.missing(t).size()
	await _press(middle, func() -> bool: return Assembly.missing(t).size() < had or t.finished(), 700)
	await frames(30); await pass_time(3.0)
func _wire_goal() -> void:
	var t := dev("turbine_small"); var bat := dev("battery_small")
	_out_of_lockers()
	if t.net(0) == null or t.net(0) != bat.net(0):
		await lay("power", t, 0, port_at(t, 0) + Vector3(0, 1.0, 1.8), bat, 0, cell_world(LANDER[1], Vector3(0.3, -1.15, 0.5)))
	else: await pass_time(20.0)

func _room_goal() -> void:
	var text := str(st.current.text)
	if text.contains("iron ore"):
		await _cut_goal(12, "ore_iron"); await come_home(); await _breathe_and_fill(); return
	if text.contains("Smelt"):
		await come_home(); await go_to(lw(Vector3(5.45, 2.63, 1.25))); _out_of_lockers()
		await _melt("steel_plate", mini(4, pockets().count("ore_iron") / 2)); return
	if text.contains("mechanical parts"):
		await come_home(); await _craft("mechanical_parts", 3); return
	_out_of_lockers()
	if pockets().count("steel_plate") < 23: await _melt("steel_plate", mini(4, pockets().count("ore_iron") / 2))
	if not p.suit.helmet: p.toggle_helmet()
	await dive_out(); await _room(); await pass_time(20.0)

const HATCH := Vector4i(-1, 0, 0, 1)
func _the(id: String) -> Device:
	for d: Device in s.devices.values(): if d.def_id == id and (id != "room_vent" or d.room() == _room_now()): return d
	return null
func _drain_goal() -> void:
	var text := str(st.current.text); var vent := _the("room_vent"); var buoy := _the("snorkel_buoy"); room = _room_now()
	_out_of_lockers()
	if careless and not facts_.has("door"):
		facts_.door = true; note("toast", "[bot] forces the door open on the flooded room")
		await go_to(lw(CORRIDOR)); s.set_open(Structure.face_key(LANDER[0], Vector3i(-1, 0, 0)), true); await pass_time(30.0)
	if text.contains("active vent on a wall"):
		if await _short({"steel_plate": 1, "mechanical_parts": 1, "electronics": 1}): return
		if not (s.panels[HATCH] as Panel3).open: await go_to(rw(Vector3i(-1, 0, 0), Vector3(0.3, -0.6, 0.0))); await use(s.to_world(Structure.face_center(HATCH)))
		await go_to(rw(ROOM[1], Vector3(0.4, -0.3, 0.3)))
		await place("room_vent", rw(ROOM[0], Vector3(0.0, -0.4, -0.5)), rw(ROOM[0], Vector3(0.0, 0.0, 1.2)))
	elif text.contains("cable from the vent"): await lay("power", vent, 0, rw(ROOM[0], Vector3(0.0, -0.4, 0.2)), dev("crank"), 0, lw(CORRIDOR))
	elif text.contains("crate on deck"): await _fetch(st.current.pos)
	elif text.contains("surface buoy on the seabed"):
		if await _short({"steel_plate": 3, "mechanical_parts": 2}): return
		var at := s.to_world(Vector3(-4.0, 0, 5.5)); at.y = WorldGen.height(at.x, at.z)
		await place("snorkel_buoy", at + Vector3(0, 2.0, 4.0), at, 0, true)
	elif text.contains("gas pipe"):
		if await _short({"pipe": 12}): return
		await lay("gas", buoy, 1, s.to_world(buoy.xform * Vector3(1.8, 1.2, 0.0)), vent, 1, rw(ROOM[0], Vector3(0.0, -0.4, 0.2)))
	elif text.contains("cable from it"):
		if await _short({"copper_wire": 14}): return
		await lay("power", buoy, 0, s.to_world(buoy.xform * Vector3(0, 1.4, -1.8)), vent, 0, rw(ROOM[0], Vector3(0.0, -0.4, 0.2)))
	elif text.contains("Open the floor hatch"): await go_to(rw(Vector3i(-1, 0, 0), Vector3(0.3, -0.6, 0.0))); await use(s.to_world(Structure.face_center(HATCH)))
	elif text.contains("Fill room"): vent.set_control("mode", "Fill room"); vent.set_control("target", float(text.get_slice("up to ", 1).get_slice(" ", 0)) * 100.0); await pass_time(8.0)
	elif _ores_of("quartz_sand") < 4 or _ores_of("coral_lime") < 4:            # "Good time to cut some quartz sand and coral lime."
		await _cut_goal(6, "quartz_sand" if _ores_of("quartz_sand") < 4 else "coral_lime"); await come_home(); await _breathe_and_fill()
	else: await pass_time(20.0)
var facts_ := {}
func _ores_of(id: String) -> int: return pockets().count(id) + dev("locker").inventory().count(id)
## The builder says "Need 2 more ..."; the shopping that follows. True when it had to shop.
func _short(cost: Dictionary) -> bool:
	for id: String in cost:
		var n: int = int(cost[id]) - pockets().count(id)
		if n <= 0: continue
		await come_home()
		if id == "steel_plate":
			if pockets().count("ore_iron") < 2: await _cut_goal(8, "ore_iron"); await come_home(); await _breathe_and_fill()
			await go_to(lw(Vector3(5.45, 2.63, 1.25))); await _melt(id, mini(4, pockets().count("ore_iron") / 2))
		elif id == "copper_wire":
			if pockets().count("ore_copper") < 1: await _cut_goal(4, "ore_copper"); await come_home(); await _breathe_and_fill()
			await go_to(lw(Vector3(5.45, 2.63, 1.25))); await _melt(id, mini(4, pockets().count("ore_copper")))
		elif id == "glass" or (id == "electronics" and pockets().count("quartz_sand") < 1):
			if pockets().count("quartz_sand") < 4: await _cut_goal(6, "quartz_sand"); await come_home(); await _breathe_and_fill()
			if id == "glass": await go_to(lw(Vector3(5.45, 2.63, 1.25))); await _melt(id, 2)
		else:
			var per: Dictionary = {"mechanical_parts": {"steel_plate": 1, "copper_wire": 1}, "electronics": {"copper_wire": 2, "quartz_sand": 1}, "pipe": {"steel_plate": 1}}[id]
			var k := ceili(n / (6.0 if id == "pipe" else 2.0)); var want := {}
			for q: String in per: want[q] = int(per[q]) * k
			if not await _short(want): await _craft(id, k)
		return true
	return false
## To the marked crate, everything useful in it, and home.
func _fetch(at: Vector3) -> void:
	var boat: Node = Game.sys("sites").site("supply_boat")
	if not p.suit.helmet: p.toggle_helmet()
	await dive_out(); await swim(lw(Vector3(1.25, 4.0, -9.0)), 2.0); await swim(at + Vector3(0, 1.5, 0), 2.2)
	for name_: String in ["deck_crate", "deck_crate2"]:
		var crate: Node = boat.loot[name_]
		await go_to(crate.global_position + Vector3(0, 1.0, 1.3)); await use(crate.global_position + Vector3(0, 0.35, 0)); await pass_time(6.0)
		for id: String in ["polymer", "steel_plate", "copper_wire", "electronics", "mechanical_parts", "pipe", "glass", "soda_lime"]: if take(crate.inv, id) > 0: Events.item_gained.emit(id, 1)
	await come_home(); await _breathe_and_fill()

func _breathe_goal() -> void:
	var vent := _the("room_vent"); var dk := Structure.face_key(LANDER[0], Vector3i(-1, 0, 0))
	if str(st.current.text).contains("vent off"): vent.set_control("mode", "Off"); await pass_time(8.0)
	if not (s.panels[dk] as Panel3).open: await go_to(lw(CORRIDOR)); s.set_open(dk, true)
	await pass_time(10.0)

func _electrolyser() -> void:
	var tank := dev("tank_gas"); var e := _the("electrolyzer"); var sv := _the("sea_vent"); _out_of_lockers()
	if e == null:
		if await _short({"electronics": 2, "steel_plate": 6, "copper_wire": 14, "mechanical_parts": 2}): return
		await come_home(); await place("electrolyzer", lw(Vector3(-3.75, 2.63, 1.95)), lw(Vector3(-3.75, 2.52, 0.45)), 0, false, true); await frames(150); return
	if e.net(0) == null or e.net(0).lines.is_empty(): await lay("power", e, 0, lw(Vector3(-3.75, 2.63, 1.4)), dev("crank"), 0, lw(CORRIDOR)); return
	if sv == null:
		if await _short({"mechanical_parts": 1, "steel_plate": 1}): return
		await place("sea_vent", lw(Vector3(-3.9, 2.63, 1.4)), lw(Vector3(-5.0, 3.5, 1.3))); return
	if await _short({"pipe": 16}): return
	if e.net(2) == null or e.net(2).lines.is_empty(): await lay("gas", e, 2, lw(Vector3(-3.75, 2.63, 1.4)), sv, 0, lw(Vector3(-3.9, 2.63, 1.4))); return
	if e.net(1) != tank.net(0): await lay("gas", e, 1, lw(Vector3(-3.75, 2.63, 1.4)), tank, 0, lw(Vector3(5.3, 2.63, 1.4))); return
	await pass_time(15.0)
func _lime_goal() -> void:
	var bench := _the("chem_bench"); _out_of_lockers()
	if bench == null:
		if await _short({"steel_plate": 3, "glass": 3, "electronics": 1}): return
		await place("chem_bench", lw(Vector3(-1.6, 2.63, 1.25)), lw(Vector3(-3.75, 3.0, 2.49))); return
	if bench.net(0) == null or bench.net(0).lines.is_empty():
		if await _short({"copper_wire": 10}): return
		await lay("power", bench, 0, lw(Vector3(-3.75, 2.63, 1.05)), dev("crank"), 0, lw(CORRIDOR)); return
	if pockets().count("coral_lime") < 2: await _cut_goal(4, "coral_lime"); await come_home(); return
	await pass_time(MENU); bench.start("soda_lime", pockets(), 1); await pass_time(15.0)
## Swims to the marked place, looks about for a while and comes home when the gas says so.
func _go_and_look() -> void:
	var at: Vector3 = st.current.get("pos", Vector3.INF)
	if at == Vector3.INF: await pass_time(30.0); return
	if not p.suit.helmet: p.toggle_helmet()
	await dive_out(); await swim(at + Vector3(0, 2.0, 0), 2.4); await pass_time(5.0)
	if objective() == "diver":                        # the mark is on him: hold the key
		var rem: Node3D = Game.sys("caves").find_child("remains", true, false)
		T.check(rem != null and rem.global_position.distance_to(st.current.pos) < 3.0, "the mark of the diver is on the diver")
		if rem: await go_to(rem.global_position + Vector3(0, 1.3, 1.0)); await use(rem.global_position + Vector3(0.25, 0.22, -0.15)); await pass_time(3.0)
		if objective() == "diver": rem.interact(p, "interact"); await pass_time(1.0)
	if objective() in ["sink", "diver"]: return
	await come_home(); await _breathe_and_fill()
