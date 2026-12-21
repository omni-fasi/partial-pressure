extends "res://sim/devices/_machine.gd"
## Hand power. Hold use to turn it; the flywheel carries on for a moment after you let go.

const WATTS := 250.0
const REACH := 3.0

var _push := 0.0                          ## seconds of drive left from the last use
var _user: Node3D
var _action := ""
var _out := 0.0
var _used := 0.0

func _setup() -> void: state = {"spin": 0.0, "made": 0.0}

## Gears and grease: it turns under water too, which is when it is needed most.
func fault() -> String: return "Broken. Weld it." if hp <= 0.0 else ("" if on else "Switched off")

func on_use(player: Node, action: String) -> bool:
	if action != "interact": return open_window()
	if hp <= 0.0 or not on: return false
	_push = 1.2; _user = player as Node3D; _action = action
	return true
func use_text(action: String) -> String: return "Hold to crank" if action == "interact" else "Details"

func _still_held() -> bool:
	if not is_instance_valid(_user) or not _user.is_inside_tree(): return false
	if not InputMap.has_action(_action) or not Input.is_action_pressed(_action): return false
	if Game.ui and Game.ui.has_method("is_open") and Game.ui.is_open(): return false
	return _user.global_position.distance_to(world_pos()) < REACH

func supply(_port: int) -> float: return _out
func on_supply_used(_port: int, f: float) -> void: _used = _out * f

func tick(dt: float) -> void:
	state.made += _used * dt
	if fault() != "": _push = 0.0
	if _push > 0.0 and _still_held(): _push = maxf(_push, 0.3)
	var turning := _push > 0.0
	_push = maxf(0.0, _push - dt)
	if turning: state.spin = move_toward(state.spin, 1.0, dt * 1.6)
	else: state.spin = maxf(0.0, state.spin * exp(-dt / 1.5) - dt * 0.05)
	_out = WATTS * state.spin * clampf(hp * 1.5, 0.0, 1.0)
	if stopped(fault()): _out = 0.0; return
	active = state.spin > 0.05
	if not connected(0): status = "No power cable"
	elif not active: status = "Hold use to turn it"
	else: status = "" if _used > 1.0 or _out < 5.0 else "Nothing to charge"
	if active: Hazards.spark(self, dt)

func readouts() -> Array:
	return [
		row("speed", "Handle speed", state.spin * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("output", "Output", _out, "W"),
		row("used", "Taken by the circuit", _used, "W"),
		row("made", "Made so far", state.made / 3.6e6 * 1000.0, "Wh"),
	]
