extends "res://sim/devices/_machine.gd"
## Couples two circuits. Transformer: one way, up to a set limit. Breaker: both ways, trips when overloaded.
## Each step it works out the flow that would make both circuits behave like one, ignoring its own part in them, and moves
## towards it. Energy received waits in a small buffer until the next step, so nothing is created or lost.

const LOSS := 0.03                        ## transformer only
const BREAKER_MAX := 50000.0
const TRIP_TIME := 1.5

var _want := 0.0                          ## W, + means in to out
var _dem := [0.0, 0.0]                    ## what this asks of each circuit
var _sup := [0.0, 0.0]                    ## what this offers to each circuit
var _got := [0.0, 0.0]                    ## share of _dem received
var _sent := [0.0, 0.0]                   ## share of _sup taken
var _over := 0.0
var passed := 0.0                         ## W through it now, + means in to out

func _setup() -> void:
	settings = {"limit": 5000.0 if is_breaker() else 2000.0}
	state = {"buffer": 0.0, "tripped": false}

func is_breaker() -> bool: return def.get("is_breaker", false)
func demand(port: int) -> float: return _dem[port]
func supply(port: int) -> float: return _sup[port]
func set_powered(port: int, f: float) -> void: _got[port] = f if _dem[port] > 0.0 else 0.0
func on_supply_used(port: int, f: float) -> void: _sent[port] = f

func get_control(key: String) -> Variant: return on if key == "closed" else settings.get(key)
func set_control(key: String, value: Variant) -> void:
	if key == "closed": throw_switch(bool(value))
	else: settings[key] = value
func throw_switch(closed: bool) -> void:
	on = closed; state.tripped = false; _over = 0.0
	Sfx.play("relay", world_pos())
func on_use(_player: Node, action: String) -> bool:
	if action != ("interact" if is_breaker() else "alt_interact"): return open_window() if is_breaker() else false
	if hp <= 0.0: return false
	throw_switch(not on)
	return true
func use_text(action: String) -> String:
	if action == ("interact" if is_breaker() else "alt_interact"): return "Open the circuit" if on else "Close the circuit"
	return "Details"

func tick(dt: float) -> void:
	var keep := 1.0 if is_breaker() else 1.0 - LOSS
	var got: float = (_dem[0] * _got[0] + _dem[1] * _got[1]) * dt
	var sent: float = (_sup[0] * _sent[0] + _sup[1] * _sent[1]) * dt
	state.buffer += got * keep - sent
	add_waste_heat(got * (1.0 - keep))
	passed = lerpf(passed, (_sup[1] * _sent[1] - _sup[0] * _sent[0]), 0.4)
	powered = 1.0 if on else 0.0
	var a := net(0); var b := net(1)
	var gave := [_dem[0], _dem[1]]; var offered := [_sup[0], _sup[1]]
	_dem[0] = 0.0; _dem[1] = 0.0; _sup[0] = 0.0; _sup[1] = 0.0; _got[0] = 0.0; _got[1] = 0.0; _sent[0] = 0.0; _sent[1] = 0.0
	if on: state.tripped = false
	var why := fault()
	if why == "Switched off": why = "Tripped. Too much load" if state.tripped else "Open circuit"
	elif why == "":
		if not connected(0): why = "No cable on the input"
		elif not connected(1): why = "No cable on the output"
		elif a == b: why = "Same circuit on both sides"
	if why != "": _want = 0.0; stopped(why); passed = 0.0; return
	var most: float = BREAKER_MAX if is_breaker() else settings.limit
	var ideal := _balance(a, b, gave, offered, dt)
	ideal = clampf(ideal, -most if is_breaker() else 0.0, most)
	_want = ideal if absf(ideal - _want) < 0.5 else lerpf(_want, ideal, 0.5)
	if is_breaker():
		_over = _over + dt if absf(passed) > settings.limit else maxf(0.0, _over - dt)
		if _over > TRIP_TIME:
			on = false; state.tripped = true; _over = 0.0; _want = 0.0
			Sfx.play("relay", world_pos()); Events.toast.emit("%s tripped." % display_name(), "warn")
			stopped("Tripped. Too much load"); return
	var give := 0 if _want >= 0.0 else 1; var take := 1 - give; var w := absf(_want)
	# ask for the flow, less whatever is left over from last time; offer everything that has arrived
	_dem[give] = clampf(w - (state.buffer / dt - w) * 0.5, 0.0, most) / keep
	_sup[take] = clampf(state.buffer / dt, 0.0, most)
	active = absf(passed) > 1.0
	if not is_breaker() and w >= most * 0.995: status = "At its limit"
	elif active or w < 1.0: status = "" if active else "Nothing to carry"
	else: status = "Input side has no power" if a.supply + a.stored <= 1.0 else ""

## Flow from a to b that a single joined circuit would have, W.
func _balance(a: Net, b: Net, gave: Array, offered: Array, dt: float) -> float:
	var ga := maxf(0.0, a.supply - offered[0]); var gb := maxf(0.0, b.supply - offered[1])
	var da := maxf(0.0, a.demand - gave[0]); var db := maxf(0.0, b.demand - gave[1])
	var oa := 0.0; var ia := 0.0; var ob := 0.0; var ib := 0.0
	for p in a.ports:
		if p[0].is_battery(p[1]): oa += p[0].battery_max_out(dt); ia += p[0].battery_max_in(dt)
	for p in b.ports:
		if p[0].is_battery(p[1]): ob += p[0].battery_max_out(dt); ib += p[0].battery_max_in(dt)
	var g := ga + gb; var d := da + db
	if g >= d:                                # surplus: charge both sides alike
		var ch := minf(g - d, ia + ib)
		var used := (d + ch) / g if g > 0.0 else 0.0
		return db + (ch * ib / (ia + ib) if ia + ib > 0.0 else 0.0) - gb * used
	var bat := minf(d - g, oa + ob)
	return db * (g + bat) / d - gb - (bat * ob / (oa + ob) if oa + ob > 0.0 else 0.0)

func readouts() -> Array:
	var most: float = settings.limit
	return [row("flow", "Carrying", absf(passed), "W", "bar", {"min": 0.0, "max": most, "warn": absf(passed) > most * 0.95}),
		row("way", "Direction", "Input to output" if passed >= 0.0 else "Output to input", "", "text"),
		row("in_load", "Input side served", (net(0).satisfaction if net(0) else 0.0) * 100.0, "%"),
		row("out_load", "Output side served", (net(1).satisfaction if net(1) else 0.0) * 100.0, "%")]
func controls() -> Array:
	return [{"key": "closed", "label": "Circuit closed", "type": "toggle"},
		slider("limit", "Trips above" if is_breaker() else "Limit", 100.0, 50000.0 if is_breaker() else 20000.0, 100.0, "W")]
