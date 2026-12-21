extends Device
## Air monitor: reads the room it hangs in. In the open sea it reads the sea. Programs get NAN from it while it has no power,
## so a dead sensor never looks like good air.
var _level := 0                                ## 0 fine, 1 caution, 2 danger
var _cause := ""

## The one place that says what air is safe. Returns [level, text]; used by the alarm, the bunk and the console too.
static func judge(r: Compartment, floor_water := 0.05) -> Array:
	if r.flooded(): return [2, "Flooded"]
	var out := [0, "Breathable"]
	var p := r.pressure(); var o2 := r.partial(Defs.Gas.O2); var co2 := r.partial(Defs.Gas.CO2); var h2 := r.mix.fraction(Defs.Gas.H2)
	if p < 40.0: return [2, "Almost no pressure"]
	if o2 < 12.0: return [2, "Oxygen %.1f kPa" % o2]
	if co2 >= 4.0: return [2, "CO2 %.1f kPa" % co2]
	if o2 > 140.0: return [2, "Oxygen %d kPa, toxic" % int(o2)]
	if h2 > 0.04 and o2 > 5.0: return [2, "Hydrogen %d%%, explosive" % int(h2 * 100.0)]
	if r.partial(Defs.Gas.N2) > 470.0: return [2, "Nitrogen %d kPa, narcotic" % int(r.partial(Defs.Gas.N2))]
	if co2 >= 1.0: out = [1, "CO2 %.1f kPa" % co2]
	elif o2 < 16.0: out = [1, "Oxygen %.1f kPa" % o2]
	elif o2 > 50.0: out = [1, "Oxygen %d kPa, high" % int(o2)]
	elif r.partial(Defs.Gas.N2) > 320.0: out = [1, "Nitrogen %d kPa, narcotic" % int(r.partial(Defs.Gas.N2))]
	elif r.water_depth() > floor_water: out = [1, "Water on the floor"]
	elif r.temp < 278.0: out = [1, "Cold, %s" % Fmt.temp(r.temp)]
	elif r.temp > 311.0: out = [1, "Hot, %s" % Fmt.temp(r.temp)]
	return out

func _setup() -> void: priority = 0
func tick(_dt: float) -> void:
	active = is_running()
	status = "" if active else ("Switched off" if not on else "No power")
	var r := room()
	if not active: _level = 0; _cause = ""
	elif r == null: _level = 0; _cause = "Open sea"
	else:
		var j := judge(r); _level = j[0]; _cause = j[1]

## Sea pressure at this room's floor: what the room must hold for a moon pool to stay put.
func hold_pressure() -> float:
	var r := room()
	var y := r.y_min * Defs.CELL if r else local_pos().y
	return structure.sea_pressure_local(Vector3(local_pos().x, y, local_pos().z))

func logic_get(key: String) -> float:
	return NAN if not active and key != "On" and key != "Power" and key != "Active" else super.logic_get(key)

func readouts() -> Array:
	var r := room(); var dry := r != null and not r.flooded()
	var p := r.pressure() if r else outside_pressure()
	var o2 := r.partial(Defs.Gas.O2) if dry else 0.0
	var co2 := r.partial(Defs.Gas.CO2) if dry else 0.0
	return [
		{"key": "verdict", "label": r.name if r else "Outside", "value": _cause if active else "No reading", "unit": "", "kind": "text", "warn": _level > 0},
		{"key": "pressure", "label": "Pressure", "value": p, "unit": "kPa", "kind": "pressure"},
		{"key": "o2", "label": "Oxygen", "value": o2, "unit": "kPa", "kind": "gas", "warn": dry and (o2 < 16.0 or o2 > 50.0)},
		{"key": "co2", "label": "Carbon dioxide", "value": co2, "unit": "kPa", "kind": "gas", "warn": co2 >= 1.0},
		{"key": "n2", "label": "Nitrogen", "value": r.partial(Defs.Gas.N2) if dry else 0.0, "unit": "kPa", "kind": "gas", "warn": dry and r.partial(Defs.Gas.N2) > 320.0},
		{"key": "he", "label": "Helium", "value": r.partial(Defs.Gas.HE) if dry else 0.0, "unit": "kPa", "kind": "gas"},
		{"key": "h2", "label": "Hydrogen", "value": r.partial(Defs.Gas.H2) if dry else 0.0, "unit": "kPa", "kind": "gas", "warn": dry and r.mix.fraction(Defs.Gas.H2) > 0.03},
		{"key": "temp", "label": "Temperature", "value": Defs.k_to_c(r.temp if r else Ocean.temperature(world_pos().y)), "unit": "°C"},
		{"key": "water", "label": "Water on the floor", "value": r.water_depth() * 100.0 if r else 0.0, "unit": "cm", "warn": r != null and r.water_depth() > 0.05},
		{"key": "sea", "label": "Sea at floor level", "value": hold_pressure(), "unit": "kPa", "kind": "pressure"},
		{"key": "danger", "label": "Alarm level", "value": _level, "unit": "", "hidden": true},
	]
