extends "res://sim/devices/_machine.gd"
## Hand valve between two pipes. `on` is the handle: open or shut.

const AREA := 0.004                       ## m2

func get_control(key: String) -> Variant: return on if key == "open" else settings.get(key)
func set_control(key: String, value: Variant) -> void:
	if key == "open": on = bool(value)
	else: settings[key] = value

func on_use(_player: Node, action: String) -> bool:
	if action != "interact": return open_window()
	if hp <= 0.0: return false
	on = not on; Sfx.play("valve", world_pos())
	return true
func use_text(action: String) -> String: return ("Shut" if on else "Open valve") if action == "interact" else "Details"

func tick(dt: float) -> void:
	if hp > 0.0 and not on: stopped("Shut"); return
	if stopped(fault()): return
	if not connected(0) or not connected(1): stopped("Pipe on one side only"); return
	if net(0) == net(1): stopped("Same pipe on both sides"); return
	flow = lerpf(flow, equalise(net(0), net(1), AREA, dt) / dt, 0.3)
	active = absf(flow) > 0.01
	status = "" if active else "Nothing flows. Both sides are even"

func readouts() -> Array:
	return [kpa_row("a", "Left pipe", net(0)), kpa_row("b", "Right pipe", net(1)), row("flow", "Flow, left to right", flow, "mol/s")]
func controls() -> Array: return [{"key": "open", "label": "Open", "type": "toggle"}]
