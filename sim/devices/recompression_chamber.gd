extends "res://sim/devices/_machine.gd"
## One-person recompression chamber. Lie down, the hatch shuts, gas from the pipe presses the bubbles back into solution, and the
## pressure comes off again in stops, as fast as this diver's own tissues allow. The body is Player.physio; the chamber only gives it a
## different room to breathe: its own small Compartment, handed over as the player's medium for as long as somebody is inside.
## Getting out is always possible: the first press warns when it is too early, a second one opens the hatch anyway.
const Hud := preload("res://sim/devices/_recompression_hud.gd")
const VOLUME := 1.7                       ## m3
const PRESS := 25.0                       ## kPa/s on the way down
const BLEED := 6.0                        ## kPa/s on the way up
const STOP := 30.0                        ## kPa between two stops
const DEEPEST := 750.0                    ## kPa the shell is built for
const O2_MOST := 135.0                    ## kPa of oxygen: below that the lungs complain but nobody convulses
const O2_LOW := 22.0
const EASY := 0.95                        ## share of what the tissues tolerate that counts as clear
const SQUEEZE := 0.78                     ## bubbles shrink fastest from here down
const NEXT_AT := 0.97                     ## share allowed at the next stop
const GONE := 0.02                        ## symptoms left when the pressure may come off
const SEAT := Vector3(0.0, -0.16, -0.14)
const SKIP := 1.0                         ## s of the whole base simulated per frame while dozing, at most
const SKIP_USEC := 6000

var patient: Node
var cabin: Compartment                    ## null while nobody is inside
var schedule: Array = []                  ## [[kPa, seconds], ...] still ahead, the present stop first
var left := 0.0                           ## s of the whole schedule
var dozing := false
var _hud: CanvasLayer
var _from := Vector3.ZERO
var _helmet := false
var _medium := Medium.new()
var _plan_in := 0.0
var _sure := 0.0                          ## s in which a second press opens the hatch early
var _hp := 100.0
var _short := false                       ## the pipe ran out

func _setup() -> void:
	settings = {}; state = {"phase": "idle", "goal": 0.0, "peak": 0.0, "inside": false, "cabin": []}
func standby_watts() -> float: return 15.0
func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	return float(def.get("watts", 300.0)) if state.phase == "press" else (140.0 if patient else standby_watts())

func kpa() -> float: return cabin.pressure() if cabin else (room().pressure() if room() else Defs.ATM)
func supply_net() -> Net: return net_named("supply")
func body() -> Physiology: return patient.get("physio") if patient and is_instance_valid(patient) else null

# ---- may it start
## Why nobody can be treated here, or "".
func unfit(who: Physiology) -> String:
	var why := fault()
	if why == "": why = power_fault()
	if why == "" and powered < 0.5: why = "Not enough power"
	if why == "" and room().pressure() > DEEPEST - 50.0: why = "Too deep here for this chamber"
	var n := supply_net()
	if why == "" and (n == null or n.lines.is_empty()): why = "No gas pipe. It takes air or oxygen"
	if why != "": return why
	var f := feed(n)
	if n.mix.total() < 1.0: return "No gas in the pipe"
	if f[0] < 0.16: return "Too little oxygen in the pipe gas"
	if n.mix.fraction(Defs.Gas.CO2) > 0.004: return "Too much CO2 in the pipe gas"
	if n.mix.fraction(Defs.Gas.H2) > 0.01: return "Hydrogen in the pipe gas"
	if who == null: return ""
	var p := room().pressure(); var goal := treatment(who, p, parts_of(room()), f)
	if n.mix.total() < amount(p, goal) * 1.05: return "Not enough gas in the pipe for %s" % Fmt.bar(goal)
	return ""
static func needs_it(who: Physiology, room_kpa: float) -> bool: return who.bends > GONE or who.supersaturation(room_kpa) > EASY
static func amount(from: float, to: float) -> float: return maxf(0.0, to - from) * VOLUME / (Defs.R * 294.0)      ## mol
## Shares of O2, N2 and helium (with hydrogen) in a pipe.
static func feed(n: Net) -> PackedFloat64Array: return PackedFloat64Array([n.mix.fraction(Defs.Gas.O2), n.mix.fraction(Defs.Gas.N2), n.mix.fraction(Defs.Gas.HE) + n.mix.fraction(Defs.Gas.H2)])
static func parts_of(r: Compartment) -> PackedFloat64Array: return PackedFloat64Array([r.partial(Defs.Gas.O2), r.partial(Defs.Gas.N2), r.partial(Defs.Gas.HE) + r.partial(Defs.Gas.H2)])

## The pressure to go to: the least that squeezes the bubbles well, no more than the oxygen in the gas allows.
static func treatment(who: Physiology, room_kpa: float, room_parts: PackedFloat64Array, gas: PackedFloat64Array) -> float:
	var most := minf(DEEPEST, room_kpa + maxf(0.0, O2_MOST - room_parts[0]) / maxf(gas[0], 0.01)); var p := room_kpa; var want := SQUEEZE if who.bends > GONE else NEXT_AT - 0.02
	while p < most and who.supersaturation(p) > want: p += 10.0
	return clampf(p, minf(room_kpa + STOP, most), most)

## What lies ahead, worked out on a copy of the tissues: [[kPa, seconds], ...] from the pressure now to that of the room.
## `parts` is the gas in the cabin at pressure `p`; on the way to `goal` it is topped up with `gas`, on the way up it thins evenly.
static func plan(tissues: Array, bends: float, p: float, goal: float, room_kpa: float, parts: PackedFloat64Array, gas: PackedFloat64Array) -> Array:
	const H := 3.0
	var n2 := PackedFloat64Array(); var he := PackedFloat64Array(); var held := 0.0
	for i in Physiology.TISSUES:
		n2.append(tissues[i].n2); he.append(tissues[i].he)
		held = maxf(held, (n2[i] + he[i]) / (Physiology.M_A[i] + p / Physiology.M_B[i]))
	var g := parts.duplicate(); var out := []; var at := p; var here := 0.0; var t := 0.0
	while t < 14400.0:
		if at < goal - 0.5:
			var up := minf(PRESS * H, goal - at); at += up
			for k in 3: g[k] += up * gas[k]
		elif at > goal + 0.5:
			var to := maxf(goal, at - BLEED * H)
			for k in 3: g[k] *= to / at
			at = to
		var wetf := maxf(0.0, at - Physiology.LUNG_VAPOUR) / at; var r := 0.0; var clear := held <= 1.0
		for i in Physiology.TISSUES:
			n2[i] = Physiology.exchange(n2[i], g[1] * wetf, Physiology.HALF_N2[i], H, clear); he[i] = Physiology.exchange(he[i], g[2] * wetf, Physiology.HALF_N2[i] / Physiology.HE_SPEED, H, clear)
			r = maxf(r, (n2[i] + he[i]) / (Physiology.M_A[i] + at / Physiology.M_B[i]))
		held = r
		if r <= 1.0: bends = maxf(0.0, bends - (0.0006 + 0.008 * clampf((0.98 - r) / 0.2, 0.0, 1.0)) * (1.0 + clampf(g[0] / 150.0, 0.0, 1.0)) * H)
		here += H; t += H
		if absf(at - goal) > 0.5 or bends > GONE: continue
		var next := maxf(room_kpa, at - STOP) if at > room_kpa + 0.5 else 0.0; r = 0.0
		for i in Physiology.TISSUES: r = maxf(r, (n2[i] + he[i]) / (Physiology.M_A[i] + maxf(next, room_kpa) / Physiology.M_B[i]))
		if r > NEXT_AT: continue
		out.append([goal, here]); here = 0.0
		if next == 0.0: return out
		goal = next
	out.append([goal, here])
	return out

# ---- running
func tick(dt: float) -> void:
	_sure = maxf(0.0, _sure - dt); _resume()
	if patient != null and (not is_instance_valid(patient) or patient.get("controlling") != self): _let_go()
	var why := unfit(null)
	active = patient != null and why == ""
	if patient == null: status = why; return
	_run(dt, why)

func _run(dt: float, why: String) -> void:
	var r := room(); var who := body(); var outside := r.pressure() if r else outside_pressure()
	var live := on and hp > 0.0 and powered >= 0.3; _short = false
	cabin.temp = 295.0; cabin.mix.temp = 295.0
	if live: cabin.mix.remove(Defs.Gas.CO2, maxf(0.0, cabin.mix.n[Defs.Gas.CO2] - 0.05) * minf(1.0, 0.2 * dt))
	var p := cabin.pressure(); var n := supply_net(); var goal := maxf(outside, float(state.goal))
	match state.phase:
		"press":
			if not live: pass
			elif p >= goal - 0.5: state.phase = "hold"; Sfx.play("valve", world_pos())
			elif n == null or n.mix.total() < 0.5: _short = true; state.goal = p; state.phase = "hold"
			else: put(cabin, n.mix.take(minf(minf(PRESS * dt, goal - p) / kpa_per_mol(cabin), n.mix.total())))
		"rise":
			who.set("_trend_age", 0.0)                     # the oxygen falls because the pressure does: no cue for the blackout warning
			if p <= goal + 0.5: state.phase = "hold" if goal > outside + 0.5 else "check"; Sfx.play("valve", world_pos(), -4.0)
			elif live: cabin.mix.take(minf(BLEED * dt, p - goal) / kpa_per_mol(cabin))
		"hold":
			if goal <= outside + 0.5: state.phase = "check"
			elif live and who.bends <= GONE and who.supersaturation(maxf(outside, goal - STOP)) <= NEXT_AT: state.goal = maxf(outside, goal - STOP); state.phase = "rise"
		"check":
			if who.bends <= GONE and who.supersaturation(outside) <= NEXT_AT:
				state.phase = "done"; dozing = false; who.asleep = false
				Sfx.play("ui_good"); Events.toast.emit("You are clear. The hatch is open.", "good")
			elif who.bends > GONE and live and why == "": state.goal = treatment(who, outside, parts_of(cabin), feed(n)); state.phase = "press"
	if live and state.phase != "done" and cabin.partial(Defs.Gas.O2) < O2_LOW:      # freshen: a little out, a little in
		if n and n.mix.total() > 1.0: cabin.mix.take(1.2 * dt); put(cabin, n.mix.take(1.2 * dt))
		else: _short = true
	status = "No power. The pressure is held" if not live else ("The pipe is out of gas" if _short else {"press": "Pressing", "hold": "Holding at %s" % Fmt.bar(goal), "rise": "Coming up", "check": "Holding", "done": "Clear"}.get(state.phase, ""))
	_plan_in -= dt
	if _plan_in <= 0.0: _plan_in = 3.0; _replan(outside)
	left = maxf(0.0, left - dt) if live else left
	if not schedule.is_empty(): schedule[0][1] = maxf(0.0, float(schedule[0][1]) - dt) if live else schedule[0][1]

func _replan(outside: float) -> void:
	left = 0.0; schedule = []
	if state.phase == "done": return
	var n := supply_net(); var who := body()
	schedule = plan(who.tissues, who.bends, cabin.pressure(), maxf(outside, float(state.goal)), outside, parts_of(cabin), feed(n) if n else PackedFloat64Array([0.21, 0.79, 0.0]))
	for s: Array in schedule: left += float(s[1])

# ---- the diver
func use_text(action: String) -> String:
	if action != "interact": return "Gauges"
	return "" if patient else "Lie down and shut the hatch"
func on_use(player: Node, action: String) -> bool:
	if action != "interact": return open_window()
	if patient != null or not player.has_method("begin_control"): return patient != null
	var who: Physiology = player.get("physio"); var why := unfit(who)
	if why != "": Events.toast.emit(why + ".", "warn"); return true
	if not needs_it(who, room().pressure()): Events.toast.emit("Your blood is clear. Nothing to treat.", "info"); return true
	var r := room(); var p := r.pressure()
	cabin = Compartment.new(); cabin.name = "Chamber"; cabin.volume = VOLUME; cabin.temp = 295.0
	cabin.mix = GasMix.at_pressure([r.mix.fraction(0), r.mix.fraction(1), r.mix.fraction(2), r.mix.fraction(3), r.mix.fraction(4)], p, VOLUME, 295.0)      # it stands open, so it holds the air of the room
	state.goal = treatment(who, p, parts_of(r), feed(supply_net())); state.peak = state.goal; state.phase = "press"
	_get_in(player); _replan(p)
	Events.toast.emit("Hatch shut. Going to %s, about %s in all." % [Fmt.bar(state.goal), _minutes(left)], "info")
	return true
static func _minutes(s: float) -> String: return "%d minutes" % maxi(1, roundi(s / 60.0)) if s >= 90.0 else "a minute"

func _get_in(player: Node) -> void:
	patient = player; dozing = false; _sure = 0.0; _plan_in = 0.0
	_from = player.position if player is Node3D else Vector3.ZERO
	var suit: Variant = player.get("suit"); _helmet = suit != null and "helmet" in suit and bool(suit.helmet)
	if _helmet: suit.helmet = false                         # breathe the chamber, not the bottle
	_sit(player); Sfx.play("hatch", world_pos())
	if player is Player and _hud == null: _hud = Hud.new(); _hud.chamber = self; player.add_child(_hud)
func _sit(player: Node) -> void:
	player.begin_control(self, structure.xform * xform * Transform3D(Basis(Vector3.UP, PI), SEAT)); _lend_air()

## Player.begin_control feeds this every physics tick, right after the player looked up what surrounds him.
func control(input: Dictionary, dt: float) -> void:
	if patient == null or cabin == null: return
	_lend_air(); var who := body()
	var want: bool = input.get("primary", false) and state.phase != "done" and Sim.running
	if want and not dozing: _hp = who.health
	dozing = want and not _worried(who); who.asleep = dozing
	if not dozing: return
	var t0 := Time.get_ticks_usec(); var t := dt                # one tick of ordinary time passes by itself
	while t < SKIP and dozing and patient != null and Time.get_ticks_usec() - t0 < SKIP_USEC:
		Sim.step(0.25); t += 0.25
		if patient == null or state.phase == "done" or _worried(who): dozing = false
## Dozing stops when something is wrong that the chamber is not already dealing with.
func _worried(who: Physiology) -> bool:
	if who.dead or who.health < _hp - 6.0 or powered < 0.3 or _short: return true
	for w: Dictionary in who.warnings(): if int(w.level) >= 2 and w.id != "bends": return true
	return false
func _lend_air() -> void:
	if cabin == null or patient == null: return
	_medium.wet = false; _medium.comp = cabin; _medium.structure = structure; _medium.temp = cabin.temp; _medium.pressure = cabin.pressure(); _medium.pos = world_pos(); _medium.surface_y = world_pos().y - 5.0
	patient.set("medium", _medium)

## Called when the diver gets up (or dies, or is moved). Too early: warn once and stay shut; the next press opens it.
func released(player: Node) -> void:
	if patient == null: return
	var who := body(); var own_wish: bool = player.has_method("just_pressed") and player.just_pressed("interact")
	if state.phase != "done" and own_wish and _sure <= 0.0 and not who.dead and room() and (who.bends > GONE or who.supersaturation(room().pressure()) > 1.0):
		_sure = 4.0; _sit(player); Sfx.play("alarm_caution", world_pos())
		Events.toast.emit("%s Press again to get out anyway." % ("Too early: bubbles will form." if who.supersaturation(room().pressure()) > 1.0 else "Too early: you are not well yet."), "warn"); return
	var early: bool = state.phase != "done"
	_let_go()
	if player is Node3D and not who.dead: player.position = _from
	Sfx.play("hatch", world_pos())
	if early and not who.dead: Events.toast.emit("Treatment cut short.", "warn")
func _let_go() -> void:
	if patient and is_instance_valid(patient):
		var who := body()
		if who: who.asleep = false
		var suit: Variant = patient.get("suit")
		if _helmet and suit != null: suit.helmet = true
		if patient.is_inside_tree() and patient is Player: patient.medium = Sim.sample(patient.eye_pos())
	if _hud and is_instance_valid(_hud): _hud.queue_free()
	_hud = null; patient = null; cabin = null; dozing = false; schedule = []; left = 0.0; state.phase = "idle"; state.goal = 0.0; state.inside = false; state.cabin = []
func on_removed() -> void:
	if patient and is_instance_valid(patient) and patient.has_method("end_control"): patient.end_control()
	if patient: _let_go()

# ---- window
func readouts() -> Array:
	var n := supply_net(); var stops := schedule.size()
	return [row("pressure", "Pressure", kpa(), "kPa", "gauge", {"min": 0.0, "max": DEEPEST}),
		row("left", "Time left", Fmt.time(left) if patient else "", "", "text"),
		row("next", "Schedule", "%d stops, now %s" % [stops, Fmt.bar(schedule[0][0])] if stops > 0 else ("Clear" if state.phase == "done" else "Nobody inside"), "", "text"),
		row("supply", "Supply pipe", n.pressure() if n else 0.0, "kPa", "gauge", {"min": 0.0, "max": 1000.0}),
		row("oxygen", "Oxygen in the pipe", n.mix.fraction(Defs.Gas.O2) * 100.0 if n and n.mix.total() > 1.0 else 0.0, "%")]

# ---- saving: whoever saves inside wakes up inside, under the same pressure
func to_data() -> Dictionary:
	state.inside = patient != null; state.cabin = cabin.mix.to_data() if cabin else []
	return super.to_data()
func _resume() -> void:
	if patient != null or not bool(state.get("inside", false)): return
	var p := Game.player
	if p == null or not is_instance_valid(p) or not (p is Player) or not p.is_physics_processing(): return
	state.inside = false; var saved: Array = state.get("cabin", [])
	if saved.size() < 6 or p.mode == Player.Mode.HELM or p.global_position.distance_to(structure.xform * (xform * SEAT)) > 1.2: state.phase = "idle"; return
	cabin = Compartment.new(); cabin.name = "Chamber"; cabin.volume = VOLUME; cabin.mix = GasMix.from_data(saved)
	_get_in(p); _from = (p.get_parent() as Node3D).to_local(structure.xform * (xform * Vector3(0.0, 0.02, 1.15)))
