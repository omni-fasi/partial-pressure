extends "res://sim/devices/_machine.gd"
## Splits seawater into oxygen and twice as much hydrogen. An outlet without a pipe empties into the room.

const O2_PER_S := 0.1                     ## mol/s at full power: three people working
const J_PER_MOL_H2 := 4900.0              ## chemical energy that leaves with the hydrogen (compressed-time scale)
const P_O2 := 1
const P_H2 := 2

var o2_rate := 0.0                        ## mol/s made last step
var leaking := false                      ## hydrogen is going into the room

func _setup() -> void:
	settings = {"rate": 40.0, "limit": 5000.0}
	state = {"made": 0.0}

func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	return standby_watts() if idle else maxf(standby_watts(), def.watts * settings.rate * 0.01 * mod("watts"))

## Electrolysis is a little more efficient when it is not rushed.
static func gas_factor(x: float) -> float: return x * (1.35 - 0.35 * x)

func tick(dt: float) -> void:
	var rested := idle
	o2_rate = 0.0; leaking = false; idle = true
	if stopped(fault()): return
	var r := room()
	var o2 := net(P_O2); var h2 := net(P_H2)
	var o2_piped := connected(P_O2); var h2_piped := connected(P_H2)
	var why := ""
	var ph := h2.pressure() if h2_piped else 0.0; var po := o2.pressure() if o2_piped else 0.0
	if reached(maxf(ph, po), settings.limit): why = "Hydrogen pipe is full" if ph >= po else "Oxygen pipe is full"
	elif settings.rate < 1.0: why = "Set to zero"
	idle = why != ""
	if stopped(power_fault()): return
	if stopped(why): return
	if rested: status = ""; return                       # this step only paid for standby
	var share: float = settings.rate * 0.01 * powered * clampf(hp * 1.5, 0.0, 1.0)
	o2_rate = O2_PER_S * gas_factor(share) * mod("rate")
	var made := o2_rate * dt
	put(o2 if o2_piped else r, GasMix.make(made, 0.0, 0.0, 0.0, 0.0, r.temp))
	put(h2 if h2_piped else r, GasMix.make(0.0, 0.0, 0.0, 0.0, made * 2.0, r.temp))
	state.made += made
	flow = o2_rate * 3.0
	add_waste_heat(maxf(0.0, def.watts * mod("watts") * settings.rate * 0.01 * powered - o2_rate * 2.0 * J_PER_MOL_H2) * dt)
	active = true
	leaking = not h2_piped
	if leaking:
		var x := r.mix.fraction(Defs.Gas.H2)
		Hazards.watch(structure, r, x)
		status = "Hydrogen is going into the room" if x < Hazards.H2_CAUTION else "Hydrogen in the room is close to burning"
	else: status = "" if powered > 0.95 else "Low power"
	Hazards.spark(self, dt)

func readouts() -> Array:
	var r := room()
	var out := [
		row("o2_out", "Oxygen made", o2_rate * 60.0, "mol/min"),
		row("h2_out", "Hydrogen made", o2_rate * 120.0, "mol/min"),
		row("people", "Enough for", "%.1f people working" % (o2_rate * 60.0 / 2.0), "", "text"),
	]
	if connected(P_O2): out.append(kpa_row("o2_pressure", "Oxygen pipe", net(P_O2), {"max": settings.limit}))
	else: out.append(row("o2_side", "Oxygen outlet", "Open to the room", "", "text"))
	if connected(P_H2): out.append(kpa_row("h2_pressure", "Hydrogen pipe", net(P_H2), {"max": settings.limit}))
	else: out.append(row("h2_side", "Hydrogen outlet", "Open to the room", "", "text", {"warn": true}))
	if r and r.mix.fraction(Defs.Gas.H2) > 0.001:
		out.append(row("room_h2", "Hydrogen in the room", r.mix.fraction(Defs.Gas.H2) * 100.0, "%", "bar", {"min": 0.0, "max": 4.0, "warn": r.mix.fraction(Defs.Gas.H2) > Hazards.H2_CAUTION}))
	return out
func controls() -> Array:
	return [slider("rate", "Rate", 0.0, 100.0, 5.0, "%"), slider("limit", "Stop when a pipe reaches", 200.0, 20000.0, 100.0, "kPa")]
