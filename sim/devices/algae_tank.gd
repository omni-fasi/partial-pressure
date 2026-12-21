extends "res://sim/devices/_machine.gd"
## A lit glass tank of algae. Takes CO2 out of the room, gives back oxygen, and thickens into bars you can eat.
## Everything scales with the culture: it starts thin, grows while it has light, water and CO2, and dies back without.
const MAX_RATE := 0.005                   ## mol CO2 per second for a dense culture under full light: about half a resting person
const HALF_CO2 := 0.12                    ## kPa at which it works at half speed
const GROW := 260.0                       ## s to go from thin to dense in good conditions
const DIE := 900.0                        ## s to lose it all in the dark
const BAR_MOL := 4.0                      ## mol of CO2 that become one bar
const TRAY := 8                           ## bars it holds before it gets too thick to work well
const CHOKED := 0.4
const WATER_USE := 0.000004               ## m3/s
const START := 0.15
const HEAT := 0.8

var _bars: Inventory
var _rate := 0.0                          ## mol/s last step

func _setup() -> void:
	state = {"culture": START, "growth": 0.0}
	_bars = Inventory.new(1, "Harvest")
func inventory() -> Inventory: return _bars
func bars() -> int: return _bars.count("algae_bar")

func demand(port: int) -> float: return super.demand(port) if port == 0 and fault() == "" else 0.0

func tick(dt: float) -> void:
	active = false; _rate = 0.0; status = fault()
	var r := room(); var water := net_named("water"); var good := 0.0
	if status == "" and powered < 0.1: status = "No light. " + power_fault()
	if status == "" and (water == null or water.water < 0.0005): status = "No water in the pipe"
	if status == "" and (r.temp < 279.0 or r.temp > 313.0): status = "Too cold for algae" if r.temp < 290.0 else "Too hot for algae"
	if status == "":
		var co2 := r.partial(Defs.Gas.CO2)
		var warmth := clampf((r.temp - 279.0) / 12.0, 0.15, 1.0) * clampf((313.0 - r.temp) / 6.0, 0.0, 1.0)
		good = powered * warmth
		var thick := bars() >= TRAY
		_rate = r.mix.remove(Defs.Gas.CO2, MAX_RATE * state.culture * good * co2 / (co2 + HALF_CO2) * (CHOKED if thick else 1.0) * dt) / dt
		r.mix.add(Defs.Gas.O2, _rate * dt, r.temp)
		water.water = maxf(0.0, water.water - WATER_USE * good * dt)
		r.add_heat(float(def.watts) * powered * HEAT * dt)
		active = true
		if thick: status = "Too thick. Harvest it"
		elif co2 < 0.03: status = "Starved of CO2"
		else:
			state.growth += _rate * dt / BAR_MOL
			while state.growth >= 1.0 and _bars.add("algae_bar", 1) == 0: state.growth -= 1.0
	state.culture = clampf(state.culture + (good * dt / GROW if good > 0.0 else -dt / DIE), 0.05, 1.0)

func use_text(action: String) -> String: return "Open" if action == "interact" else ("Harvest" if bars() > 0 else "")
func on_use(player: Node, action: String) -> bool:
	if action != "alt_interact" or not player.has_method("give"): return false
	var n := bars()
	if n == 0: Events.toast.emit("Nothing to harvest yet.", "info"); return true
	_bars.remove("algae_bar", n); player.call("give", "algae_bar", n)
	state.culture = maxf(START, state.culture - 0.04 * n)       # cutting it back costs a little speed
	return true

func readouts() -> Array:
	return [
		{"key": "culture", "label": "Culture", "value": state.culture * 100.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0},
		{"key": "o2_rate", "label": "Oxygen made", "value": _rate * 60.0, "unit": "mol/min"},
		{"key": "bars", "label": "Bars ready", "value": bars(), "unit": ""},
		{"key": "next_bar", "label": "Next bar", "value": fposmod(state.growth, 1.0) * 100.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0},
	]
