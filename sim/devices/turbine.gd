extends "res://sim/devices/_machine.gd"
## Tidal current turbine. Power follows the cube of the current, so slack water is really slack.

const RATED_SPEED := 0.85                 ## m/s where it reaches rated power; above that the blades feather
const CUT_IN := 0.2
const WAKE_RADIUS := 8.0

var speed := 0.0                          ## m/s at the rotor
var _out := 0.0
var _used := 0.0
var _site := 0.0                          ## exposure factor, 0 = not measured yet
var _wake := 1.0
var _look := 0.0

func _setup() -> void: state = {"spin": 0.0, "made": 0.0}   ## spin 0..1, for the model

func rated() -> float: return float(def.get("rated", 1600.0)) * mod("output")
func supply(_port: int) -> float: return _out
func on_supply_used(_port: int, f: float) -> void: _used = _out * f

## Ridges speed the water up, hollows shelter it.
func _measure_site() -> void:
	var p := world_pos(); var mean := 0.0
	for i in 8:
		var a := TAU * i / 8.0
		mean += WorldGen.height(p.x + cos(a) * 28.0, p.z + sin(a) * 28.0) / 8.0
	_site = clampf(1.0 + (WorldGen.height(p.x, p.z) - mean) * 0.02, 0.8, 1.25)

func tick(dt: float) -> void:
	state.made += _used * dt
	if _site <= 0.0: _measure_site()
	_look -= dt
	if _look <= 0.0:
		_look = 4.0; _wake = 1.0 / (1.0 + 0.12 * crowd(WAKE_RADIUS))
	var p := world_pos()
	speed = Ocean.current(p, Sim.time).length() * _site * _wake * (1.0 + 0.15 * storm_level())
	var why := fault()
	var want := 0.0
	if why == "" and speed >= CUT_IN: want = rated() * minf(1.0, pow(speed / RATED_SPEED, 3.0)) * clampf(hp * 1.5, 0.0, 1.0)
	_out = lerpf(_out, want, 1.0 - exp(-dt / 3.0))       # rotor inertia
	state.spin = lerpf(state.spin, clampf(speed / RATED_SPEED, 0.0, 1.2) if why == "" and speed >= CUT_IN else 0.0, 1.0 - exp(-dt / 3.0))
	if why != "": _out = 0.0; stopped(why); return
	active = _out > rated() * 0.01
	if not connected(0): status = "No power cable"
	elif speed < CUT_IN or _out < rated() * 0.05: status = "Slack water"
	elif _wake < 0.8: status = "In the wake of its neighbours"
	else: status = ""

func readouts() -> Array:
	return [
		row("current", "Current", speed, "m/s", "number", {"min": 0.0, "max": 1.5}),
		row("output", "Output", _out, "W", "bar", {"min": 0.0, "max": rated()}),
		row("used", "Taken by the circuit", _used, "W"),
		row("site", "Site", "Exposed ridge" if _site > 1.06 else ("Sheltered hollow" if _site < 0.94 else "Open ground"), "", "text"),
		row("made", "Made so far", state.made / 3.6e6, "kWh"),
	]
