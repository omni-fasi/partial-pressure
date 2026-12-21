extends "res://sim/devices/_machine.gd"
## Regenerative scrubber: absorbs CO2 from the room and boils it off into a pipe. Never spent, but hungry.

const AIR_FLOW := 0.6                     ## m3/s
const MOST := 0.12                        ## mol/s the boiler can handle
const FAN_WATTS := 150.0
const P_CO2 := 1

var rate := 0.0
var _load := 1.0                          ## boiler share of full power wanted

func _setup() -> void:
	priority = 0
	settings = {"target": 0.2, "limit": 5000.0}
	state = {"made": 0.0}

func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	return standby_watts() if idle else FAN_WATTS + (def.watts - FAN_WATTS) * _load

func tick(dt: float) -> void:
	var rested := idle
	rate = 0.0; idle = true
	if stopped(fault()): return
	var out := net(P_CO2); var r := room(); var why := ""
	if not connected(P_CO2): why = "No pipe on the CO2 outlet"
	elif reached(out.pressure(), settings.limit): why = "CO2 pipe is full"
	var co2 := r.partial(Defs.Gas.CO2)
	if why == "" and co2 <= settings.target * (1.1 if rested else 1.0): why = "Holding. Air is clean enough"
	idle = why != ""
	if stopped(power_fault()) or stopped(why): return
	var there := r.mix.n[Defs.Gas.CO2]
	var over := there * clampf(1.0 - settings.target * 0.95 / maxf(co2, 0.001), 0.0, 1.0)
	var catchable := minf(MOST, there * minf(AIR_FLOW * 0.95 / r.gas_volume(), 1.0)) * clampf(hp * 1.5, 0.0, 1.0)
	_load = clampf(catchable / MOST, 0.05, 1.0)
	if rested: status = ""; return
	var got := minf(over, catchable * powered * dt)
	r.mix.remove(Defs.Gas.CO2, got)
	put(out, GasMix.make(0.0, 0.0, got, 0.0, 0.0, r.temp))
	rate = got / dt; flow = rate; state.made += got
	add_waste_heat((FAN_WATTS + (def.watts - FAN_WATTS) * _load * 0.7) * powered * dt)
	active = true
	status = "" if powered > 0.95 else "Low power"
	Hazards.spark(self, dt, 0.15)

func readouts() -> Array:
	var r := room(); var co2 := r.partial(Defs.Gas.CO2) if r else 0.0
	return [
		row("co2", "CO2 in the room", co2, "kPa", "number", {"min": 0.0, "max": 4.0, "warn": co2 > 1.0}),
		row("rate", "Taking out", rate * 60.0, "mol/min"),
		kpa_row("co2_pressure", "CO2 pipe", net(P_CO2), {"max": settings.limit}),
		row("made", "Captured so far", state.made, "mol"),
	]
func controls() -> Array:
	return [slider("target", "Scrub down to", 0.05, 1.0, 0.05, "kPa"), slider("limit", "Stop when the pipe reaches", 200.0, 20000.0, 100.0, "kPa")]
