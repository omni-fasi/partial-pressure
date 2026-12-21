extends "res://sim/devices/_machine.gd"
## Heat pump against the sea. Moves several watts of heat for each watt it draws; the wider the gap to the sea, the fewer.
const MODES := ["auto", "heat", "cool"]
const BAND := 1.0
const DEAD := 0.75                        ## K either side of the target where auto does nothing

var _share := 0.0                         ## -1 full cooling .. +1 full heating
var _moved := 0.0                         ## W into (+) or out of (-) the room

func _setup() -> void: settings = {"target": 20.0, "mode": "auto"}

func demand(_port: int) -> float: return 0.0 if fault() != "" else maxf(standby_watts(), float(def.watts) * absf(_share))

## Heat delivered per watt drawn when heating; cooling gets one less, because the motor heat stays outside.
func cop() -> float:
	var r := room()
	if r == null: return 0.0
	var gap := absf(r.temp - Ocean.temperature(world_pos().y))
	return clampf(0.3 * r.temp / maxf(gap, 1.0), 1.6, 4.0)

func tick(dt: float) -> void:
	active = false; _moved = 0.0; status = fault()
	if status != "": _share = 0.0; return
	var r := room()
	status = power_fault()
	if _share != 0.0 and status == "":
		var w := float(def.watts) * _share * powered
		_moved = w * (cop() if w > 0.0 else cop() - 1.0)
		r.add_heat(_moved * dt); active = true
	var had := _share
	var gap: float = Defs.c_to_k(settings.target) - r.temp
	if settings.mode == "auto" and absf(gap) < (0.05 if had != 0.0 else DEAD): gap = 0.0
	_share = clampf(gap / BAND, 0.0 if settings.mode == "heat" else -1.0, 0.0 if settings.mode == "cool" else 1.0)
	if absf(_share) < 0.02: _share = 0.0
	if status != "": return
	if _share == 0.0: status = "At temperature"
	elif absf(had) >= 1.0 and powered < 0.95: status = "Low power"

func readouts() -> Array:
	var r := room()
	return [{"key": "temp", "label": "Room", "value": Defs.k_to_c(r.temp) if r else 0.0, "unit": "°C"},
		{"key": "moved", "label": "Heat into the room", "value": _moved, "unit": "W"},
		{"key": "cop", "label": "Heat moved per watt", "value": cop(), "unit": ""},
		{"key": "sea", "label": "Sea", "value": Defs.k_to_c(Ocean.temperature(world_pos().y)), "unit": "°C"}]
func controls() -> Array:
	return [{"key": "target", "label": "Room temperature", "type": "slider", "min": 5.0, "max": 35.0, "step": 0.5, "unit": "°C"},
		{"key": "mode", "label": "Mode", "type": "enum", "options": MODES}]
