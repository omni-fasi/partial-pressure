extends "res://sim/devices/_machine.gd"
## Fan and valve between a pipe and the room. Fills to a pressure, holds an oxygen level, or empties the room into the pipe.

const MODES := ["Fill room", "Empty room", "Off", "Hold oxygen"]
const SWEPT := 0.6                        ## m3/s
const MOST := 40.0                        ## mol/s
const FAN_GAIN := 2.5                     ## a big slow fan wastes less than a compressor

func _setup() -> void:
	var r := room(); var p := Defs.ATM
	if r and not r.flooded() and r.pressure() > 60.0: p = r.pressure()
	elif r and r.flooded(): p = outside_pressure() + 14.0          # hung in a new room to blow it dry: what the sea pushes with at its floor, and a little
	priority = 0
	settings = {"mode": MODES[0], "target": floorf(p), "o2_target": 21.0, "floor": 0.0, "limit": PIPE_SAFE}

func set_control(key: String, value: Variant) -> void:
	settings[key] = pick(MODES, value, settings.mode) if key == "mode" else value

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if stopped(fault()): return
	var r := room(); var pipe := net(1); var why := ""; var filling: bool = settings.mode != MODES[1]
	var goal: float = settings.target                  # room pressure to stop at
	if settings.mode == MODES[2]: why = "Ready. Mode is off"
	elif not connected(1): why = "No gas pipe"
	elif settings.mode == MODES[1]:
		if reached(pipe.pressure(), settings.limit): why = "Pipe is full"
		elif r.pressure() <= settings.floor + 0.2 or r.mix.total() < 0.5: why = "At its set pressure"
	else:
		if settings.mode == MODES[3]:
			var x := pipe.mix.fraction(Defs.Gas.O2); var pp := r.partial(Defs.Gas.O2)
			goal = r.pressure() + maxf(0.0, settings.o2_target - pp) / maxf(x, 0.05)
			if reached(pp, settings.o2_target, 0.4): why = "Holding the oxygen level"
			elif pipe.mix.total() > 0.01 and x < 0.05: why = "No oxygen in the pipe"
		elif reached(r.pressure(), goal, minf(goal * 0.01, 1.0)): why = "Holding pressure"
		if why == "" and pipe.pressure() < 0.5: why = "Pipe is empty"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	var watts: float = def.watts * FAN_GAIN * powered * clampf(hp * 1.5, 0.0, 1.0)
	var n := 0.0
	if filling: n = pump(pipe, r, watts, SWEPT, MOST, dt, goal)
	else: n = pump(r, pipe, watts, SWEPT, MOST, dt, settings.limit, settings.floor)
	flow = n / dt
	active = flow > 0.001
	add_waste_heat(def.watts * powered * dt)
	if filling and r.vent_out > 0.2: status = "Gas is escaping into the sea"
	else: status = "" if active else "Nothing moves"
	Hazards.spark(self, dt, 0.15)

## A vent low on the wall can still blow into a flooded room; it cannot breathe water in.
func drowned(r: Compartment) -> bool: return settings.mode == MODES[1] and super.drowned(r)

## Logic can set every value whatever the mode; the window only shows the ones that matter now.
func logic_set(key: String, value: float) -> void:
	if key != "mode" and settings.has(key): settings[key] = maxf(0.0, value)
	else: super.logic_set(key, value)
func logic_keys() -> Array:
	var k := super.logic_keys()
	for s in ["target", "o2_target", "floor", "limit"]: if not k.has(s): k.append(s)
	return k

func readouts() -> Array:
	var r := room()
	return [
		kpa_row("room", "Room", r), kpa_row("pipe", "Pipe", net(1)),
		row("o2", "Oxygen in the room", r.partial(Defs.Gas.O2) if r else 0.0, "kPa"),
		row("flow", "Flow", flow, "mol/s"),
	]
func controls() -> Array:
	var out: Array = [{"key": "mode", "label": "Mode", "type": "enum", "options": MODES}]
	match settings.mode:
		"Hold oxygen": out.append(slider("o2_target", "Oxygen level", 10.0, 60.0, 0.5, "kPa"))
		"Empty room": out.append(slider("floor", "Empty down to", 0.0, 10000.0, 1.0, "kPa")); out.append(slider("limit", "Stop when the pipe reaches", 200.0, 20000.0, 100.0, "kPa"))
		_: out.append(slider("target", "Fill up to", 0.0, 10000.0, 1.0, "kPa"))
	return out
