extends "res://sim/devices/_machine.gd"
## Seabed photovoltaics: daylight that made it down here, minus the red the water ate.

const PEAK := 900.0                       ## W just under the surface at noon

var _out := 0.0
var _used := 0.0

func _setup() -> void: state = {"made": 0.0}

## 0..1 share of peak output at this depth. Water eats the wavelengths a cell likes first, hence the square.
func depth_factor() -> float: return pow(Ocean.light(world_pos().y), 2.0)
func supply(_port: int) -> float: return _out
func on_supply_used(_port: int, f: float) -> void: _used = _out * f

func tick(dt: float) -> void:
	state.made += _used * dt
	var why := fault()
	_out = PEAK * depth_factor() * Game.sun() * (1.0 - 0.6 * storm_level()) * clampf(hp * 1.5, 0.0, 1.0) if why == "" else 0.0
	if stopped(why): return
	active = _out > 5.0
	if not connected(0): status = "No power cable"
	elif depth_factor() < 0.08: status = "Too deep for daylight"
	elif Game.sun() < 0.06: status = "Night"
	else: status = ""

func readouts() -> Array:
	return [
		row("light", "Light on the mat", depth_factor() * Game.sun() * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("output", "Output", _out, "W"),
		row("best", "Best at this depth", PEAK * depth_factor(), "W"),
		row("used", "Taken by the circuit", _used, "W"),
		row("made", "Made so far", state.made / 3.6e6, "kWh"),
	]
