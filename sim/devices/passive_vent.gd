extends "res://sim/devices/_machine.gd"
## A grille on the end of a pipe. Gas finds its own level; the shutter is the only control.

const AREA := 0.004                       ## m2

func drowned(_r: Compartment) -> bool: return false
func get_control(key: String) -> Variant: return on if key == "open" else settings.get(key)
func set_control(key: String, value: Variant) -> void:
	if key == "open": on = bool(value)
	else: settings[key] = value

func tick(dt: float) -> void:
	if hp > 0.0 and not on: stopped("Shutter is closed"); return
	if stopped(fault()): return
	if not connected(0): stopped("No gas pipe"); return
	var r := room(); var pipe := net(0); var n := 0.0
	if r == null:
		n = overboard(pipe, AREA, dt)
		_bubble(n, dt)
	else: n = equalise(pipe, r, AREA, dt, super.drowned(r))      # under water it only blows out
	flow = lerpf(flow, n / dt, 0.3)
	active = absf(flow) > 0.01
	if active: status = ""
	elif r == null: status = "Waiting. The sea pushes harder than the pipe"
	elif super.drowned(r): status = "Under water"
	else: status = "Pipe and room are even"

var _bubble_t := 0.0
func _bubble(n: float, dt: float) -> void:
	_bubble_t -= dt
	if n > 0.0 and _bubble_t <= 0.0: _bubble_t = 0.5; Events.gas_vented.emit(world_pos(), n / dt)

func readouts() -> Array:
	return [kpa_row("pipe", "Pipe", net(0)), row("around", "Room" if room() else "Sea", room().pressure() if room() else outside_pressure(), "kPa", "pressure"),
		row("flow", "Flow into the room", flow, "mol/s")] + gas_rows(net(0).mix if net(0) else GasMix.new(), "", " in the pipe")
func controls() -> Array: return [{"key": "open", "label": "Shutter open", "type": "toggle"}]
