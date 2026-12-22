extends "res://sim/devices/_machine.gd"
## Float, hose and compressor: real air from the surface. Useless in a storm and past the length of its hose.

const MOST := 18.0                        ## mol/s: a first room of two cells at 25 m is dry in about five minutes
const GAIN := 3.0                         ## the surface does part of the work: the float rides the swell
const P_AIR := 1

func _setup() -> void: settings = {"target": 1000.0}

func depth() -> float: return Ocean.depth(world_pos().y)

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if stopped(fault()): return
	var pipe := net(P_AIR); var why := ""; var storm := storm_level()
	if depth() > float(def.get("max_depth", 45.0)): why = "Hose does not reach the surface"
	elif storm > 0.5: why = "Storm. The float is under"
	elif not connected(P_AIR): why = "No pipe on the air outlet"
	elif reached(pipe.pressure(), settings.target): why = "Holding pipe pressure"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	var watts: float = def.watts * powered * clampf(hp * 1.5, 0.0, 1.0)
	var calm := 1.0 - storm                            # waves slap the intake
	var n := minf(minf(MOST * calm, watts * GAIN / work(Defs.ATM, pipe.pressure(), 288.0)) * dt, (settings.target - pipe.pressure()) / kpa_per_mol(pipe))
	if n > 0.0: put(pipe, GasMix.make(n * 0.2099, n * 0.7897, n * 0.0004, 0.0, 0.0, Ocean.temperature(world_pos().y)))
	flow = maxf(0.0, n) / dt
	active = flow > 0.001
	if storm > 0.15: status = "Rough surface"
	else: status = "" if powered > 0.95 else "Low power"

func readouts() -> Array:
	return [kpa_row("pipe", "Air pipe", net(P_AIR)), row("flow", "Air coming down", flow, "mol/s"),
		row("depth", "Hose length used", depth(), "m", "bar", {"min": 0.0, "max": def.get("max_depth", 45.0)}),
		row("surface", "Surface", "Storm" if storm_level() > 0.5 else ("Rough" if storm_level() > 0.15 else "Calm"), "", "text")]
func controls() -> Array: return [slider("target", "Pipe pressure", 100.0, 5000.0, 50.0, "kPa")]
