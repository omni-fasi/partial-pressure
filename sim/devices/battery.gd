extends "res://sim/devices/_machine.gd"
## Stores energy. The Net does the bookkeeping; state.charge is joules.

const CHARGE_EFFICIENCY := 0.95
const MODES := ["Automatic", "Charge only", "Discharge only"]

var _in := 0.0                            ## W into the cells, last step
var _out := 0.0                           ## W out, last step
var _joules := 0.0                        ## since the last tick, signed

func _setup() -> void:
	settings = {"mode": MODES[0], "reserve": 0.0}
	state = {"charge": 0.0}

func usable() -> bool: return on and hp > 0.0 and stage != 0
func fraction() -> float: return clampf(state.charge / battery_capacity(), 0.0, 1.0)
func is_battery(_port: int) -> bool: return stage != 0
func battery_capacity() -> float: return float(def.get("capacity", 3.6e6)) * clampf(hp * 1.5, 0.05, 1.0) * mod("capacity")
func battery_stored() -> float: return state.charge if usable() else 0.0
func battery_max_out(dt: float) -> float:
	if not usable() or settings.mode == MODES[1]: return 0.0
	return minf(def.get("rate", 3000.0), maxf(0.0, state.charge - battery_capacity() * settings.reserve * 0.01) / dt)
func battery_max_in(dt: float) -> float:
	if not usable() or settings.mode == MODES[2]: return 0.0
	return minf(def.get("rate", 3000.0), maxf(0.0, battery_capacity() - state.charge) / (CHARGE_EFFICIENCY * dt))
func battery_apply(joules: float) -> void:
	_joules += joules
	if joules > 0.0:
		state.charge += joules * CHARGE_EFFICIENCY
		add_waste_heat(joules * (1.0 - CHARGE_EFFICIENCY))
	else: state.charge = maxf(0.0, state.charge + joules)

func tick(dt: float) -> void:
	state.charge = minf(state.charge, battery_capacity())
	_in = maxf(0.0, _joules) / dt; _out = maxf(0.0, -_joules) / dt; _joules = 0.0
	if stopped(fault()): return
	active = _in + _out > 0.5
	if not connected(0): status = "No cable"
	elif battery_stored() < 1.0: status = "Empty"
	elif settings.reserve > 0.0 and state.charge <= battery_capacity() * settings.reserve * 0.01 + 1.0: status = "Holding its reserve"
	else: status = ""

func set_control(key: String, value: Variant) -> void:
	settings[key] = pick(MODES, value, settings.mode) if key == "mode" else value

func _time_left() -> String:
	var n := net(0)
	if n == null or absf(n.battery_flow) < 1.0: return "Steady"
	if n.battery_flow > 0.0: return "Empty in " + Fmt.time(n.stored / n.battery_flow)
	return "Full in " + Fmt.time((n.stored_max - n.stored) / (-n.battery_flow * CHARGE_EFFICIENCY))

func readouts() -> Array:
	var pct := fraction() * 100.0
	return [
		row("charge", "Charge", pct, "%", "bar", {"min": 0.0, "max": 100.0, "warn": pct < 15.0}),
		row("stored", "Stored", state.charge / 3.6e6, "kWh"),
		row("flow", "Flow", _in - _out, "W"),
		row("eta", "Circuit", _time_left(), "", "text"),
	]
func controls() -> Array:
	return [
		{"key": "mode", "label": "Mode", "type": "enum", "options": MODES},
		slider("reserve", "Hold in reserve", 0.0, 80.0, 5.0, "%"),
	]
