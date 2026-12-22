extends "res://sim/devices/_machine.gd"
## Throws floor water overboard against the sea. The harder the sea pushes back, the slower it runs and the more it draws.
## What counts is the difference between the sea and the room: in a room at ambient pressure it always runs at full speed.
const RATE_LIFT := 600.0                  ## kPa of back pressure that halves the flow
const WATT_LIFT := 800.0                  ## kPa of back pressure that doubles the draw
const START := 0.03                       ## m3 above the pump's foot before it starts
const HEAT := 0.15                        ## share of the power that ends up in the room

var _reach := 0.0                         ## m3 it can get at now
var _want := false
var _flow := 0.0                          ## m3/s last step
var _trend := 0.0                         ## smoothed change of the room's water, m3/s
var _last := -1.0
var _busy := 0.0                          ## s it has been pumping without a break

func _setup() -> void: priority = 0
func lift() -> float:
	var r := room()
	return maxf(0.0, outside_pressure() - r.pressure()) if r else 0.0
func rate() -> float: return float(def.get("rate_m3s", 0.09)) / (1.0 + lift() / RATE_LIFT)
func watts_now() -> float: return float(def.watts) * (1.0 + lift() / WATT_LIFT)

func demand(_port: int) -> float: return 0.0 if fault() != "" else (watts_now() if _want else standby_watts())
func drowned(_r: Compartment) -> bool: return false        ## it is made for this

func tick(dt: float) -> void:
	active = false; _flow = 0.0
	var r := room()
	status = fault()
	if r == null: _want = false; return
	var foot := local_pos().y
	_reach = r.water if r.flooded() else clampf((r.level() - foot) * r.surface_area(), 0.0, r.water)
	_want = _reach > (0.001 if _want else START)
	_trend = lerpf(_trend, (r.water - _last) / dt if _last >= 0.0 else 0.0, clampf(dt * 0.3, 0.0, 1.0)); _last = r.water      # from step to step, so that its own work counts too
	if status == "": status = power_fault()
	if status == "" and not _want: status = "Floor is dry" if r.water < START else "Water is below the pump"
	if status == "":
		_flow = r.remove_water(minf(rate() * powered * dt, _reach)) / dt
		active = _flow > 0.0
		add_waste_heat(watts_now() * powered * HEAT * dt)
		_busy += dt
		if _busy > 8.0 and _trend > -rate() * powered * 0.05: status = "Water comes in as fast as it goes out"
		elif powered < 0.95: status = "Low power"
	if not active: _busy = 0.0

func readouts() -> Array:
	var r := room()
	return [
		{"key": "water", "label": "Water in the room", "value": (r.water if r else 0.0) * 1000.0, "unit": "L", "warn": r != null and r.water > START},
		{"key": "flow", "label": "Pumping", "value": _flow * 1000.0, "unit": "L/s"},
		{"key": "head", "label": "Back pressure", "value": lift(), "unit": "kPa", "kind": "pressure"},
		{"key": "time_left", "label": "Dry in", "value": r.water / _flow if r and _flow > 0.0 else 0.0, "unit": "s"},
	]
