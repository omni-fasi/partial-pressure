extends "res://sim/devices/_machine.gd"
## Thermostat heater. Eases off over the last degree, so the draw follows what the room really loses.
const BAND := 1.0                         ## K over which it goes from full to nothing

var _share := 0.0                         ## 0..1 of full power it asks for

func _setup() -> void: settings = {"target": 20.0}

func demand(_port: int) -> float: return 0.0 if fault() != "" else maxf(standby_watts(), float(def.watts) * _share)

func tick(dt: float) -> void:
	active = false; status = fault()
	if status != "": _share = 0.0; return
	var r := room()
	status = power_fault()
	if _share > 0.0 and status == "":
		r.add_heat(float(def.watts) * _share * powered * dt); active = true
		Hazards.spark(self, dt, 0.1)
	var had := _share
	_share = clampf((Defs.c_to_k(settings.target) - r.temp) / BAND, 0.0, 1.0)
	if _share < 0.02: _share = 0.0
	if status != "": return
	if _share == 0.0: status = "Warm enough"
	elif had >= 1.0 and powered < 0.95: status = "Low power"

func readouts() -> Array:
	var r := room()
	return [{"key": "temp", "label": "Room", "value": Defs.k_to_c(r.temp) if r else 0.0, "unit": "°C"},
		{"key": "output", "label": "Heating", "value": float(def.watts) * _share * powered if active else 0.0, "unit": "W"}]
func controls() -> Array:
	return [{"key": "target", "label": "Room temperature", "type": "slider", "min": 5.0, "max": 35.0, "step": 0.5, "unit": "°C"}]
