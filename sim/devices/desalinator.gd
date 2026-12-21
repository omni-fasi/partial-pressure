extends "res://sim/devices/_machine.gd"
## Pushes seawater through a membrane into the water pipe. Deep water does part of the pushing, so it gets cheaper with depth.
const RATE := 0.00006                     ## m3/s at full power (3.6 L a minute)
const FREE_LIFT := 6000.0                 ## kPa of sea over room pressure that would run the membrane by itself
const HEAT := 0.3

var _full := false
var _flow := 0.0

func saving() -> float:
	var r := room()
	return clampf((outside_pressure() - r.pressure()) / FREE_LIFT, 0.0, 0.75) if r else 0.0
func watts_now() -> float: return float(def.watts) * (1.0 - saving())
func demand(_port: int) -> float: return 0.0 if fault() != "" else (standby_watts() if _full else watts_now())

func tick(dt: float) -> void:
	active = false; _flow = 0.0
	var n := net_named("water")
	_full = n == null or n.water_space() < n.volume * (0.03 if _full else 0.0005)
	status = fault()
	if status != "": return
	if _full: status = "Full tanks" if n and n.volume > 0.5 else "No water tank on the pipe"; return
	status = power_fault()
	if status != "": return
	var m3 := minf(RATE * powered * dt, n.water_space())
	n.water += m3; _flow = m3 / dt; active = true
	add_waste_heat(watts_now() * powered * HEAT * dt)
	if powered < 0.95: status = "Low power"

func readouts() -> Array:
	var n := net_named("water")
	return [
		{"key": "flow", "label": "Making", "value": _flow * 60000.0, "unit": "L/min"},
		{"key": "stored", "label": "Water in the pipe", "value": n.water * 1000.0 if n else 0.0, "unit": "L"},
		{"key": "fill", "label": "Tanks", "value": n.fill() * 100.0 if n else 0.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0},
		{"key": "saving", "label": "Pressure does", "value": saving() * 100.0, "unit": "% of the work"},
	]
