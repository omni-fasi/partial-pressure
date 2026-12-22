extends Device
## Airlock controller. Hangs inside a small room with (at least) two doors or hatches and passes people between them:
## shuts everything, floods or drains, matches the pressure of the side you are going to, opens that door.
##
## "in" is the side with the lower pressure (the base), "out" the higher one: the sea, or a deeper, compressed room.
## Which door is which is worked out once and kept; the "swap" control flips it.
## Going to a wet side: a valve lets that side's water in until both push equally. The room's gas is squeezed, not lost.
## Going to a dry side: the pump throws the water overboard, gas is let in from that side, and any excess is pumped back
## to the side you came from. So one-atmosphere base to sea and ambient base to deeper pressure are the same machine.
## A diver inside whose blood is still loaded is brought up slowly: the lock never goes past what that body stands, and says how long.
## While resting only one door at a time can be open. The emergency release drops all locks and needs no power.
enum Phase { IDLE, CLOSING, FLOOD, DRAIN, RELEASED }
const MAX_CELLS := 4
const DOOR_TIME := 1.2                    ## s for the doors to swing
const WATER_VALVE := 0.07                 ## m2
const GAS_VALVE := 0.01                   ## m2
const PUMP_RATE := 0.45                   ## m3/s of water with no back pressure
const PUMP_WATTS := 1200.0
const GAS_SHARE := 0.12                   ## share of the room's gas the pump moves per second
const DRY := 0.02                         ## m3 of water that counts as dry
const TOL := 1.5                          ## kPa difference at which a door may open
const REST_IN := 12.0                     ## s an empty lock keeps its inner door open
const REST_OUT := 45.0                    ## s an empty lock stays open to the sea before it drains itself
const WARN_TIME := 6.0

var _doors: Array = []                    ## Vector4i keys of every door and hatch of this room
var _scan_t := 0.0
var _problem := ""                        ## why this room cannot be an airlock
var _load := 0.0                          ## W the pump wants
var _t := 0.0                             ## s in this phase
var _total := 0.0                         ## s in this cycle
var _from := 1.0                          ## what progress is measured against
var _progress := 0.0
var _empty_t := 0.0
var _warned := ""
var _warned_at := -100.0
var _stuck := 0.0
var _last_gap := 0.0
var _easing := false                       ## holding pressure for the diver inside
var _ease_left := 0.0                     ## s of it, -1 = longer than anyone waits
var _ease_t := 0.0
var _told := false

func _setup() -> void:
	priority = 0
	settings = {"interlock": true, "auto_rest": true}
	state = {"phase": Phase.IDLE, "side": "", "goal": "", "inner": null, "outer": null}

func cycling() -> bool: return state.phase != Phase.IDLE and state.phase != Phase.RELEASED
func demand(port: int) -> float: return super.demand(port) + (_load if on and hp > 0.0 and port == 0 else 0.0)

# ------------------------------------------------------------------------------------------------- the room and its doors
func _panel(key: Variant) -> Panel3: return structure.panels.get(key) if key is Vector4i else null

## The compartment behind a door as seen from our room; null is the sea.
func _behind(key: Vector4i) -> Compartment:
	var c := Structure.face_cells(key); var r := room()
	var a: Compartment = structure.cell_comp.get(c[0])
	return structure.cell_comp.get(c[1]) if a == r else a

func _scan() -> void:
	_scan_t = 1.0; _doors.clear(); _problem = ""
	var r := room()
	if r == null: _problem = "Needs a sealed room"; return
	if r.cells.size() > MAX_CELLS: _problem = "Room is too big, %d cells at most" % MAX_CELLS; return
	for c in r.cells:
		for d in Structure.DIRS:
			if structure.cell_comp.get(c + d) == r: continue
			var k := Structure.face_key(c, d); var p: Panel3 = structure.panels.get(k)
			if p == null: continue
			if p.def.get("operable", false) and not p.ruptured: _doors.append(k)
			elif p.def.get("always_open", false): _problem = "This room is always open on one side"
			elif p.ruptured: _problem = "A wall is gone"          # a mere leak only makes it slow
	if _doors.size() < 2:
		if _problem == "": _problem = "Needs two doors or hatches, one to each side"
		return
	if not (_doors.has(state.inner) and _doors.has(state.outer) and state.inner != state.outer): _assign()

func _assign() -> void:
	var lo := INF; var hi := -INF
	for k in _doors:
		var b := _behind(k)
		var p := b.pressure() if b else 1.0e6
		if p < lo: lo = p; state.inner = k
		if p > hi: hi = p; state.outer = k
	if state.inner == state.outer: state.inner = _doors[0]; state.outer = _doors[1]

func _door(side: String) -> Vector4i: return state.outer if side == "out" else state.inner
func _is_wet(key: Vector4i) -> bool:
	var b := _behind(key)
	if b == null or b.flooded(): return true
	var y := Structure.face_center(key).y
	if key.w == 1: y += 0.35 if y > local_pos().y else -0.35       # a hatch: water standing on it, or right below it
	else: y -= 0.6
	return b.is_wet_at(y)

func _occupied() -> bool:
	var p := Game.player
	return p != null and is_instance_valid(p) and p.is_inside_tree() and structure.comp_at_local(structure.to_local(p.global_position + Vector3.UP * 0.5)) == room()

func _lock(key: Vector4i, yes: bool) -> void:
	var p := _panel(key)
	if p and p.locked != yes: p.locked = yes; structure.panel_changed.emit(key)
func _move(key: Vector4i, open: bool) -> void:
	var p := _panel(key)
	if p == null or p.open == open: return
	_lock(key, false); structure.set_open(key, open)
	Sfx.play("door", structure.to_world(Structure.face_center(key)))

# ------------------------------------------------------------------------------------------------- cycle
## Starts a cycle towards "in" or "out". Returns "" or why not.
func start(goal: String) -> String:
	_scan()
	if _problem != "": return _problem
	if not on: return "Switched off"
	if powered < 0.3: return "No power"
	if state.side == goal and _panel(_door(goal)).open: return "Already open"
	state.goal = goal; state.phase = Phase.CLOSING; _easing = false; _ease_t = 0.0; _told = false; _t = 0.0; _total = 0.0; _progress = 0.0; _stuck = 0.0
	for k in _doors: _move(k, false); _lock(k, true)
	Sfx.play("valve", world_pos())
	return ""

## Stops everything and frees the doors. Works without power; keeps the doors as they are.
func release() -> void:
	state.phase = Phase.RELEASED; state.goal = ""; _load = 0.0
	if _doors.is_empty(): _scan()
	for k in _doors: _lock(k, false)
	Sfx.play("relay", world_pos())

func _finish() -> void:
	var k := _door(state.goal)
	_load = 0.0; _progress = 1.0
	_move(k, true)
	state.side = state.goal; state.goal = ""; state.phase = Phase.IDLE; _empty_t = 0.0
	Sfx.play("ui_good", world_pos())

func tick(dt: float) -> void:
	_scan_t -= dt; _t += dt; _load = 0.0
	if _scan_t <= 0.0 or (state.inner != null and _panel(state.inner) == null): _scan()
	active = cycling() and is_running()
	if _problem != "":
		status = _problem
		if cycling(): release()
		return
	if state.phase == Phase.RELEASED: status = "Released. Doors are free"; return
	if not is_running(): status = "Switched off" if not on else ("No power. The release works by hand" if cycling() else "No power"); return
	status = ""
	if state.phase == Phase.IDLE: _rest(dt); return
	_total += dt
	var r := room(); var key := _door(state.goal); var target := _behind(key)
	if state.phase != Phase.CLOSING:                         # the other side may flood or fall dry while we work
		var need := Phase.FLOOD if _is_wet(key) else Phase.DRAIN
		if need != state.phase: state.phase = need; _from = maxf(0.001, _gap(r, target)); _last_gap = _from
	match state.phase:
		Phase.CLOSING:
			if _t >= DOOR_TIME:
				state.phase = Phase.FLOOD if _is_wet(key) else Phase.DRAIN
				_t = 0.0; _from = maxf(0.001, _gap(r, target)); _last_gap = _from
		Phase.FLOOD:
			structure._flow(r, target, _valve_point(r, 0.05), WATER_VALVE, dt)
			_measure(r, target, dt)
			if _gap(r, target) < TOL: _finish()
		Phase.DRAIN:
			_drain(r, target, dt)
			_measure(r, target, dt)
			if _easing: _stuck = 0.0
			if _stuck <= 8.0 and _least(target) > 0.0:
				status = _ease_text(target, dt)
				if not _told: _told = true; Events.toast.emit(status + ".", "warn")
			if r.water < DRY and absf(r.pressure() - target.pressure()) < TOL: r.water = 0.0; _finish()

func _drain(r: Compartment, target: Compartment, dt: float) -> void:
	var lift := maxf(0.0, outside_pressure() - r.pressure()); var least := _least(target); _easing = false
	if r.water >= DRY * 0.5:
		var out := PUMP_RATE / (1.0 + lift / 3000.0) * powered * dt
		if least > 0.0:                                      # the gas in here thins as the water goes: no faster than the blood allows
			var space := maxf(r.gas_volume(), r.volume * 0.02); var gas_kpa := r.mix.pressure(space)
			if gas_kpa < least and space < r.volume * 0.3: r.add_gas(target.mix.take(minf(target.mix.total() * 0.02, (least - gas_kpa) * space / (Defs.R * r.temp) + 0.05)))      # hardly any gas left in here: the pump brings some
			var room_for := maxf(0.0, r.water - (r.volume - r.mix.total() * Defs.R * r.temp / least))
			if room_for < out: out = room_for; _easing = true
		_load = PUMP_WATTS * (1.0 + lift / 1500.0) * (0.3 if _easing else 1.0)
		r.remove_water(out)
	var off := r.pressure() - target.pressure()
	if off < -0.5: structure._flow(r, target, _valve_point(r, r.layers.size() * Defs.CELL - 0.15), GAS_VALVE, dt)
	elif off > 0.5 and r.water < DRY:
		_load = PUMP_WATTS
		var moles := minf(off * r.gas_volume() / (Defs.R * r.temp), r.mix.total() * GAS_SHARE * powered * dt + 0.05)
		if least > 0.0:
			var spare := maxf(0.0, r.pressure() - least) * r.gas_volume() / (Defs.R * r.temp)
			if spare < moles: moles = spare; _easing = true
		var gas := r.mix.take(moles)
		var back := _behind(_door("in" if state.goal == "out" else "out"))
		if back and not back.flooded(): back.add_gas(gas)
		else: r.vent_out += moles / dt; Events.gas_vented.emit(world_pos(), moles / dt)

## The person inside, or null.
func _diver() -> Physiology:
	var b: Variant = Game.player.get("physio") if _occupied() else null
	return b if b is Physiology and not (b as Physiology).dead else null
## kPa this room must keep for the blood of whoever is inside; 0 when they may go straight to `target`.
func _least(target: Compartment) -> float:
	var b := _diver()
	if b == null or b.ceiling_kpa() * Physiology.EASE <= target.pressure(): return 0.0
	return minf(b.ceiling_kpa() * Physiology.EASE + Defs.VAPOUR, maxf(outside_pressure(), target.pressure()))
func _ease_text(target: Compartment, dt: float) -> String:
	var b := _diver(); _ease_t -= dt; _ease_left = maxf(0.0, _ease_left - dt) if _ease_left >= 0.0 else -1.0
	if b == null: return ""
	if _ease_t <= 0.0: _ease_t = 2.0; _ease_left = b.ease_time(target.pressure())
	if not b.is_breathing(): return "Nothing to breathe. Use the emergency release"
	var r := room(); var o2 := r.partial(Defs.Gas.O2); var fit := r.water < DRY and o2 > 16.0 and o2 < 160.0 and r.partial(Defs.Gas.CO2) < 2.0
	return "Easing the pressure for your blood, %s%s" % [Fmt.time(_ease_left) if _ease_left >= 0.0 else "over an hour", "" if fit else ". Stay on your bottle"]

func _valve_point(r: Compartment, up: float) -> Vector3: return Vector3(local_pos().x, r.y_min * Defs.CELL + up, local_pos().z)

## How far we still are from being able to open: kPa for flooding, m3 of water plus pressure for draining.
func _gap(r: Compartment, target: Compartment) -> float:
	if state.phase == Phase.DRAIN: return r.water * 20.0 + absf(r.pressure() - target.pressure()) * 0.2
	var at := _valve_point(r, 0.05)
	return absf(r.pressure_at(at.y) - (target.pressure_at(at.y) if target else structure.sea_pressure_local(at)))
func _measure(r: Compartment, target: Compartment, dt: float) -> void:
	var g := _gap(r, target)
	_progress = maxf(_progress, clampf(1.0 - g / _from, 0.0, 0.99))
	_stuck = _stuck + dt if g > _last_gap - 0.002 * _from * dt else maxf(0.0, _stuck - dt * 2.0)
	_last_gap = g
	if _stuck > 8.0: status = "Not getting anywhere. Look for a leak"
	elif powered < 0.95: status = "Low power"

## Between cycles: one door at a time, and tidy up when nobody is inside.
func _rest(dt: float) -> void:
	var open_doors := 0
	for k in _doors: open_doors += int(_panel(k).open)
	if settings.interlock:
		if open_doors > 1:                                  # forced by hand: the sea side gives way
			_move(state.outer, false); open_doors -= 1
		for k in _doors: _lock(k, open_doors > 0 and not _panel(k).open)
	else:
		for k in _doors: _lock(k, false)
	if _panel(state.outer).open: state.side = "out"
	elif _panel(state.inner).open: state.side = "in"
	elif state.side == "": state.side = "out" if room().water > room().volume * 0.3 else "in"
	_empty_t = 0.0 if open_doors == 0 or not settings.auto_rest or _occupied() else _empty_t + dt
	if state.side == "in" and _empty_t > REST_IN: _move(state.inner, false); _empty_t = 0.0
	elif state.side == "out" and _empty_t > REST_OUT: _empty_t = 0.0; start("in")

# ------------------------------------------------------------------------------------------------- people
func _other() -> String: return "in" if state.side == "out" or (state.side == "" and room() and room().water > 1.0) else "out"

func use_text(action: String) -> String:
	if action != "interact": return "Settings"
	if cycling(): return "Emergency release"
	return "Go in" if _other() == "in" else "Go out"

func on_use(player: Node, action: String) -> bool:
	if action != "interact":                                   # the plain key acts at once, so the other one opens the window
		if Game.ui and Game.ui.has_method("open_device"): Game.ui.open_device(self)
		return true
	if cycling():
		if _total > 1.5 or not is_running(): release(); Events.toast.emit("Airlock released. Doors open by hand.", "warn")
		return true
	var goal := _other()
	var risk := _danger(player, goal)
	if risk != "" and not (_warned == risk and Sim.time - _warned_at < WARN_TIME):
		_warned = risk; _warned_at = Sim.time
		Events.toast.emit(risk + " Use again to go anyway.", "warn")
		return true
	_warned = ""
	var why := start(goal)
	if why != "": Events.toast.emit(why + ".", "warn")
	return true

## What the window says before a cycle: a danger, or how long the blood of whoever is inside will take; "" when nothing holds them.
func _risk(player: Node, goal: String) -> String:
	var why := _danger(player, goal); var b := _diver()
	if why != "" or b == null or _problem != "": return why
	var there := _behind(_door(goal))
	if there == null or _is_wet(_door(goal)) or _least(there) <= 0.0: return ""
	var t := b.ease_time(there.pressure())
	return "Your blood is loaded. The lock brings you in slowly, %s." % (Fmt.time(t) if t >= 0.0 else "over an hour")
## What would hurt this person on the other side, or "".
func _danger(player: Node, goal: String) -> String:
	_scan()
	if _problem != "" or player == null: return ""
	var key := _door(goal); var b := _behind(key)
	var suit: Variant = player.get("suit")
	if suit is Object and suit.get("helmet") == false and _is_wet(key): return "Your helmet is off."
	var body: Variant = player.get("physio")
	if body is Object and body.has_method("ceiling_kpa") and (_is_wet(key) or not _occupied()):      # on the way to a dry side the lock itself goes slowly
		var p := b.pressure() if b else structure.sea_pressure_local(Structure.face_center(key))
		if float(body.call("ceiling_kpa")) > p + 3.0: return "Too fast for the gas in your blood. You would get the bends."
	return ""

func readouts() -> Array:
	var r := room(); var known: bool = _problem == "" and state.inner != null and _panel(state.inner) != null and _panel(state.outer) != null
	var names := {Phase.IDLE: "Ready", Phase.CLOSING: "Shutting doors", Phase.FLOOD: "Flooding", Phase.DRAIN: "Draining", Phase.RELEASED: "Released"}
	if state.phase == Phase.DRAIN and r and r.water < DRY: names[Phase.DRAIN] = "Matching pressure"
	var there: Compartment = _behind(_door(state.goal if state.goal != "" else _other())) if known else null
	return [
		{"key": "step", "label": "Airlock", "value": names[state.phase], "unit": "", "kind": "text"},
		{"key": "progress", "label": "Cycle", "value": _progress * 100.0 if cycling() else 0.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0, "hidden": not cycling()},
		{"key": "phase", "label": "Step number", "value": int(state.phase), "unit": "", "hidden": true},
		{"key": "side", "label": "0 in, 1 out", "value": 1 if state.side == "out" else 0, "unit": "", "hidden": true},
		{"key": "pressure", "label": "In here", "value": r.pressure() if r else outside_pressure(), "unit": "kPa", "kind": "pressure"},
		{"key": "beyond", "label": "Other side", "value": there.pressure() if there else outside_pressure(), "unit": "kPa", "kind": "pressure"},
		{"key": "water", "label": "Water", "value": r.water * 1000.0 if r else 0.0, "unit": "L"},
	]
func controls() -> Array:
	return [
		{"key": "go_in", "label": "Go in", "type": "action"}, {"key": "go_out", "label": "Go out", "type": "action"},
		{"key": "release", "label": "Emergency release", "type": "action"},
		{"key": "interlock", "label": "One door at a time", "type": "toggle"},
		{"key": "auto_rest", "label": "Shut and drain itself when empty", "type": "toggle"},
		{"key": "swap", "label": "Swap inside and outside", "type": "action"},
	]
func set_control(key: String, value: Variant) -> void:
	match key:
		"go_in", "go_out":
			if cycling(): return
			var why := start(key.trim_prefix("go_"))
			if why != "": status = why
		"release": release()
		"swap":
			if cycling(): return
			var k: Variant = state.inner
			state.inner = state.outer; state.outer = k; state.side = ""
		_: super.set_control(key, value)

func on_removed() -> void:
	for k in _doors: _lock(k, false)
