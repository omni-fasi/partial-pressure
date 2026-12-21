extends "res://sim/devices/_machine.gd"
## Turns hydrogen and oxygen back into power and drinking water. Half of what the electrolyser ate comes back.

const J_PER_MOL_H2 := 3530.0              ## electricity per mole of hydrogen
const HEAT_PER_MOL_H2 := 1370.0           ## the rest of the fuel value
const WATER_PER_MOL := 1.8e-5             ## m3
const P_H2 := 1
const P_O2 := 2
const P_WATER := 3

var _out := 0.0
var _used := 0.0
var _resting := false                     ## batteries are full enough

func _setup() -> void:
	settings = {"limit": 100.0, "start_below": 100.0}
	state = {"made": 0.0}

func rated() -> float: return def.get("rated", 3000.0)
func supply(_port: int) -> float: return _out
func on_supply_used(_port: int, f: float) -> void: _used = _out * f

func tick(dt: float) -> void:
	# burn what the circuit took this step
	var burn := _used * dt / J_PER_MOL_H2
	if burn > 0.0:
		net(P_H2).mix.remove(Defs.Gas.H2, burn); net(P_O2).mix.remove(Defs.Gas.O2, burn * 0.5)
		_drain(burn * WATER_PER_MOL)
		add_waste_heat(burn * HEAT_PER_MOL_H2)
		state.made += _used * dt
	flow = burn / dt * 1.5
	active = _used > 1.0
	_out = 0.0
	if fault() != "": _used = 0.0; stopped(fault()); return
	if not connected(P_H2): _used = 0.0; stopped("No hydrogen pipe"); return
	if not connected(P_O2): _used = 0.0; stopped("No oxygen pipe"); return
	var fuel := minf(net(P_H2).mix.n[Defs.Gas.H2], net(P_O2).mix.n[Defs.Gas.O2] * 2.0)
	# never promise more than half of what is in the pipes, so an empty pipe fades out instead of flickering
	var can := minf(rated() * settings.limit * 0.01 * clampf(hp * 1.5, 0.0, 1.0), fuel * 0.5 * J_PER_MOL_H2 / dt)
	_used = 0.0
	if can < 5.0:
		stopped("No hydrogen" if net(P_H2).mix.n[Defs.Gas.H2] <= net(P_O2).mix.n[Defs.Gas.O2] * 2.0 else "No oxygen"); return
	var n := net(0)
	if not connected(0): stopped("No power cable"); return
	if n.stored_max > 0.0:
		var full := n.stored / n.stored_max * 100.0
		_resting = full > settings.start_below + 5.0 if not _resting else full > settings.start_below
	else: _resting = false
	if _resting: stopped("Waiting for the batteries to run low"); return
	_out = can
	status = "" if active else "Ready. Nothing needs it."
	Hazards.spark(self, dt, 0.1)

## Water goes to the pipe, or to the floor.
func _drain(m3: float) -> void:
	var w := net(P_WATER); var r := room()
	if connected(P_WATER) and w.water_space() > m3: w.water += m3
	elif r and not r.flooded(): r.add_water(m3, r.temp)

func readouts() -> Array:
	return [
		row("output", "Output", flow / 1.5 * J_PER_MOL_H2, "W", "bar", {"min": 0.0, "max": rated()}),
		row("h2_use", "Hydrogen used", flow / 1.5 * 60.0, "mol/min"),
		kpa_row("h2_pressure", "Hydrogen pipe", net(P_H2)),
		kpa_row("o2_pressure", "Oxygen pipe", net(P_O2)),
		row("reserve", "Fuel in the pipes", minf(net(P_H2).mix.n[Defs.Gas.H2], net(P_O2).mix.n[Defs.Gas.O2] * 2.0) * J_PER_MOL_H2 / 3.6e6 if net(P_H2) and net(P_O2) else 0.0, "kWh"),
		row("water_side", "Water outlet", "To the pipe" if connected(P_WATER) else "Onto the floor", "", "text"),
		row("made", "Made so far", state.made / 3.6e6, "kWh"),
	]
func controls() -> Array:
	return [slider("limit", "Output limit", 5.0, 100.0, 5.0, "%"), slider("start_below", "Run when batteries are below", 5.0, 100.0, 5.0, "%")]
