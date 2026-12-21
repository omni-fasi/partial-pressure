extends "res://sim/devices/_machine.gd"
## Relief valve through the hull. Gas goes out when it can beat the sea; the sea never comes in.

const AREA := 0.005

var _bubble := 0.0

func _setup() -> void: settings = {"above": 0.0}
func drowned(_r: Compartment) -> bool: return false
func get_control(key: String) -> Variant: return on if key == "open" else settings.get(key)
func set_control(key: String, value: Variant) -> void:
	if key == "open": on = bool(value)
	else: settings[key] = value

## The cell behind the wall must be the sea.
func on_outer_wall() -> bool: return structure.comp_at_local(xform * Vector3(0, 0, -0.4)) == null

func tick(dt: float) -> void:
	if hp > 0.0 and not on: stopped("Shut"); return
	if stopped(fault()): return
	if not on_outer_wall(): stopped("No sea behind this wall"); return
	if not connected(0): stopped("No gas pipe"); return
	var n := overboard(net(0), AREA, dt, settings.above)
	flow = n / dt
	active = flow > 0.01
	if active: status = ""
	elif net(0).pressure() < 1.0: status = "Nothing in the pipe"
	elif net(0).pressure() <= outside_pressure() + 0.1: status = "Waiting. The sea pushes harder than the pipe"
	else: status = "Waiting for pressure"
	_bubble -= dt
	if active and _bubble <= 0.0: _bubble = 0.5; Events.gas_vented.emit(structure.xform * (xform * Vector3(0, 0, -0.5)), flow)

func readouts() -> Array:
	return [kpa_row("pipe", "Pipe", net(0)), row("sea", "Sea outside", outside_pressure(), "kPa", "pressure"), row("flow", "Flow overboard", flow, "mol/s")] + gas_rows(net(0).mix if net(0) else GasMix.new(), "", " in the pipe")
func controls() -> Array:
	return [{"key": "open", "label": "Open", "type": "toggle"}, slider("above", "Only above", 0.0, 20000.0, 50.0, "kPa")]
