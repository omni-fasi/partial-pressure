extends "res://sim/devices/_machine.gd"
## Electric thruster on the outside of a submarine. SubBody writes `ask` (-1..1) every physics tick; this pays for it in watts.
## Pushes the boat away from the way it faces. Astern it is weaker.
const SCALE := 5.0                             ## boats here weigh what they weigh, so the rated thrust is multiplied to keep them lively
const ASTERN := 0.80
const STANDBY := 4.0

var ask := 0.0                                 ## what the helm wants now

func _setup() -> void: priority = 2; state = {"throttle": 0.0}      # lights and air come first

func demand(_port: int) -> float:
	if not on or hp <= 0.0 or fault() != "": return 0.0
	return STANDBY + float(def.get("watts", 1500.0)) * mod("watts") * pow(absf(ask), 1.5)

func health() -> float: return clampf(hp * 1.4, 0.0, 1.0)
## Newtons this could give now, always positive.
func rated(ahead := true) -> float: return float(def.get("thrust", 2600.0)) * mod("thrust") * SCALE * health() * (1.0 if ahead else ASTERN)
## Newtons along -Z of the device, for the throttle in effect.
func push() -> float: return state.throttle * rated(state.throttle >= 0.0)
## Ready to push when asked? Used by the launch check list.
func ready() -> bool: return on and hp > 0.0 and connected(0) and fault() == ""

func tick(_dt: float) -> void:
	var why := fault()
	if why == "" and structure.kind != "sub": why = "Only pushes a submarine"
	if why == "": why = power_fault()
	if why != "": state.throttle = 0.0; stopped(why); return
	state.throttle = ask * clampf(powered, 0.0, 1.0)
	active = absf(state.throttle) > 0.02
	status = "Low power" if active and powered < 0.9 else ("Astern" if active and ask < 0.0 else "")

func readouts() -> Array:
	return [row("output", "Throttle", state.throttle * 100.0, "%", "bar", {"min": -100.0, "max": 100.0}),
		row("push", "Thrust", push() / 1000.0, "kN"), row("draw", "Power drawn", demand(0) * powered, "W")]
