extends "res://sim/devices/_machine.gd"
## Generator over a hydrothermal vent. Constant, as long as it really sits on one.

const REACH := 6.0

var _out := 0.0
var _used := 0.0
var _heat := -1.0                         ## 0..1 share of the vent caught, -1 = not measured yet
var _share := 1.0
var _look := 0.0

func _setup() -> void: state = {"made": 0.0}

func rated() -> float: return def.get("rated", 12000.0)
func supply(_port: int) -> float: return _out
func on_supply_used(_port: int, f: float) -> void: _used = _out * f

func _measure() -> void:
	var p := world_pos(); var v := WorldGen.nearest_vent(p, REACH)
	_heat = 0.0 if v == Vector3.INF else clampf(1.15 - Vector2(v.x - p.x, v.z - p.z).length() / REACH * 0.7, 0.45, 1.0)

func tick(dt: float) -> void:
	state.made += _used * dt
	if _heat < 0.0: _measure()
	_look -= dt
	if _look <= 0.0: _look = 4.0; _share = 1.0 / (1.0 + 0.6 * crowd(REACH))
	var why := fault()
	if why == "" and _heat <= 0.0: why = "No vent under it"
	var want := rated() * _heat * _share * clampf(hp * 1.5, 0.0, 1.0) * (0.97 + 0.03 * sin(Sim.time * 0.31 + uid)) if why == "" else 0.0
	_out = lerpf(_out, want, 1.0 - exp(-dt / 6.0))
	if why != "": _out = 0.0; stopped(why); return
	active = _out > 50.0
	if not connected(0): status = "No power cable"
	elif _share < 1.0: status = "Sharing the vent"
	else: status = ""

func readouts() -> Array:
	return [
		row("heat", "Vent heat caught", maxf(0.0, _heat) * _share * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("output", "Output", _out, "W"),
		row("used", "Taken by the circuit", _used, "W"),
		row("made", "Made so far", state.made / 3.6e6, "kWh"),
	]
