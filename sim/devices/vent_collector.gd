extends "res://sim/devices/_machine.gd"
## Funnel over a hydrothermal vent. The gas arrives at sea pressure, so shallow pipes fill themselves.

const REACH := 6.0
const MOST := 10.0                        ## mol/s from one whole vent
const MIX: Array[float] = [0.0, 0.14, 0.45, 0.25, 0.16]     ## O2 N2 CO2 He H2
const P_GAS := 1

var _catch := -1.0
var _share := 1.0
var _look := 0.0

func _setup() -> void:
	settings = {"limit": PIPE_SAFE}
	state = {"made": 0.0}

func _measure() -> void:
	var p := world_pos(); var v := WorldGen.nearest_vent(p, REACH)
	_catch = 0.0 if v == Vector3.INF else clampf(1.15 - Vector2(v.x - p.x, v.z - p.z).length() / REACH * 0.7, 0.45, 1.0)

func tick(dt: float) -> void:
	var rested := idle
	idle = true
	if _catch < 0.0: _measure()
	_look -= dt
	if _look <= 0.0: _look = 4.0; _share = 1.0 / (1.0 + crowd(REACH))
	if stopped(fault()): return
	var pipe := net(P_GAS); var why := ""
	if _catch <= 0.0: why = "No vent under it"
	elif not connected(P_GAS): why = "No gas pipe"
	elif reached(pipe.pressure(), settings.limit): why = "Pipe is full"
	idle = why != ""
	if stopped(why) or stopped(power_fault()): return
	if rested: status = ""; return
	var watts: float = def.watts * powered * clampf(hp * 1.5, 0.0, 1.0)
	var temp := minf(Ocean.temperature(world_pos().y) + 25.0, 330.0)
	var n := minf(minf(MOST * _catch * _share, watts / work(outside_pressure(), pipe.pressure(), temp)) * dt, (settings.limit - pipe.pressure()) / kpa_per_mol(pipe))
	if n > 0.0: put(pipe, GasMix.make(n * MIX[0], n * MIX[1], n * MIX[2], n * MIX[3], n * MIX[4], temp)); state.made += n
	flow = maxf(0.0, n) / dt
	active = flow > 0.001
	if _share < 1.0: status = "Sharing the vent"
	else: status = "" if powered > 0.95 else "Low power"

func readouts() -> Array:
	return [kpa_row("pipe", "Gas pipe", net(P_GAS)), row("flow", "Gas caught", flow, "mol/s"),
		row("helium", "Helium", flow * MIX[Defs.Gas.HE] * 60.0, "mol/min"),
		row("catch", "Vent covered", maxf(0.0, _catch) * _share * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("made", "Caught so far", state.made, "mol")] + gas_rows(net(P_GAS).mix if net(P_GAS) else GasMix.new(), "", " in the pipe")
func controls() -> Array: return [slider("limit", "Stop when the pipe reaches", 200.0, 20000.0, 100.0, "kPa")]
