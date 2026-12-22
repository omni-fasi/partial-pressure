extends "res://sim/devices/_machine.gd"
## Ballast tank. Water runs in through the flood valves while its air escapes; compressed air from the pipe pushes the water out again.
## Every litre blown needs a litre of gas at the pressure of the sea outside, so depth is paid for in air.
## Without air its own pump does it, slowly and on the battery, so a boat that has blown all its air still comes home.
## With the valves shut the tank keeps what it holds, whatever the depth.
const FLOOD_RATE := 0.40                       ## m3/s, valve wide open
const BLOW_RATE := 0.45
const VALVE := 0.0022                          ## m2 of the blow valve
const HEAD := 30.0                             ## kPa the air must have over the sea
const IDLE_WATTS := 3.0
const PUMP_RATE := 0.10                        ## m3/s out by pump
const PUMP_SHARE := 60.0                       ## pumps here run on a sixtieth of the real work, like the yard's
const MODES := ["Helm", "Shut", "Flood", "Blow"]

var valve := 0.0                               ## -1 flood .. 1 blow, set by the helm
var emergency := 0.0                           ## s of hand-operated blowing left; needs no power

func _setup() -> void:
	settings = {"mode": MODES[0]}
	state = {"water": capacity() * 0.5, "air": 0.0, "fill": 0.5}

func capacity() -> float: return float(def.get("ballast", 2.5))
## Air pipe pressure is enough to blow at this depth.
func can_blow() -> bool:
	var n := net(1)
	return stage != 0 and n != null and connected(1) and n.pressure() > outside_pressure() + HEAD
func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	var o := _order()
	if o > 0.01 and state.water > 0.0 and emergency <= 0.0 and not can_blow(): return float(def.get("watts", 120.0)) + o * PUMP_RATE * outside_pressure() * 1000.0 / PUMP_SHARE
	return float(def.get("watts", 120.0)) if absf(o) > 0.01 else IDLE_WATTS
func set_control(key: String, value: Variant) -> void: settings[key] = pick(MODES, value, settings.mode) if key == "mode" else value

func _order() -> float:
	if emergency > 0.0: return 1.0
	match settings.mode:
		"Shut": return 0.0
		"Flood": return -1.0
		"Blow": return 1.0
	return valve if structure and structure.kind == "sub" else 0.0

func tick(dt: float) -> void:
	emergency = maxf(0.0, emergency - dt); active = false; flow = 0.0
	var cap := capacity(); var sea := outside_pressure(); var o := _order()
	state.water = clampf(state.water, 0.0, cap); state.fill = state.water / cap
	if hp <= 0.0:                                  # holed: the sea takes it
		state.water = minf(cap, state.water + 0.1 * dt); state.air = 0.0; status = "Holed. Weld it"; return
	if emergency <= 0.0:
		var why := fault()
		if why == "": why = power_fault()
		if why != "" : status = "Valves shut. " + why; return
	status = ""
	if o < -0.01 and state.water < cap: _flood(-o * FLOOD_RATE * mod("rate") * dt, cap, dt)
	elif o > 0.01 and state.water > 0.0: _blow(o, sea, dt)
	elif o > 0.01: status = "Blown dry"
	elif o < -0.01: status = "Full"
	state.fill = state.water / cap

func _flood(m3: float, cap: float, dt: float) -> void:
	var q := minf(m3, cap - state.water); var gone: float = state.air * q / maxf(cap - state.water, 1e-4)
	state.air -= gone; state.water += q; active = true; flow = -gone / dt; status = "Flooding"
	if gone > 0.05: Events.gas_vented.emit(world_pos(), gone / dt)

func _blow(o: float, sea: float, dt: float) -> void:
	if not can_blow():
		if powered < 0.05: status = "No air pipe" if not connected(1) else "Air is at %s, the sea at %s" % [Fmt.bar(net(1).pressure()), Fmt.bar(sea)]; return
		state.water = maxf(0.0, state.water - o * PUMP_RATE * mod("rate") * powered * dt); active = true; status = "Pumping, %s" % ("no air pipe" if not connected(1) else "out of air"); return
	var n := net(1); var p := n.pressure()
	var per := sea / (Defs.R * Ocean.temperature(world_pos().y))      # mol to push out one m3
	var most := minf(orifice(p, sea, VALVE, n.mix) * dt, (p - sea) / kpa_per_mol(n))
	var q := minf(minf(o * BLOW_RATE * mod("rate") * dt, most / per), state.water)
	n.mix.take(q * per); state.air += q * per; state.water -= q
	active = true; flow = q * per / dt; status = "Blowing"

func readouts() -> Array:
	var sea := outside_pressure(); var n := net(1); var p := n.pressure() if n else 0.0
	var per := sea / (Defs.R * Ocean.temperature(world_pos().y)) * capacity()
	return [row("fill", "Water in it", state.fill * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("air", "Air pipe", p, "kPa", "pressure", {"warn": p <= sea + HEAD}),
		row("sea", "Sea here", sea, "kPa", "pressure"),
		row("blows", "Full blows left", maxf(0.0, p - sea) * (n.volume if n else 0.0) / (Defs.R * n.mix.temp) / per if n and per > 0.0 else 0.0, ""),
		row("flow", "Air used", maxf(0.0, flow), "mol/s")]
func controls() -> Array: return [{"key": "mode", "label": "Valves", "type": "enum", "options": MODES}]
