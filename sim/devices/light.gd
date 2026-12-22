extends Device
## Every lamp: wall, ceiling, floodlight, hull lamp. Potted, so it also works under water.
## `level()` is the light it gives now, 0..1 of def.lumens.
func _setup() -> void: settings = {"brightness": 100.0}; priority = 0          # a few watts, and nobody finds the fuse in the dark
func demand(port: int) -> float: return super.demand(port) * float(settings.brightness) / 100.0
func level() -> float: return float(settings.brightness) / 100.0 * powered if active else 0.0

func tick(_dt: float) -> void:
	active = on and hp > 0.0 and powered > 0.05 and settings.brightness > 0.0
	status = "" if active else ("Switched off" if not on or settings.brightness <= 0.0 else ("Broken" if hp <= 0.0 else "No power"))
	if active and powered < 0.7: status = "Low power"

func use_text(action: String) -> String: return ("Switch off" if on else "Switch on") if action == "interact" else "Settings"
func on_use(_player: Node, action: String) -> bool:
	if action != "interact":                                   # the plain key acts at once, so the other one opens the window
		if Game.ui and Game.ui.has_method("open_device"): Game.ui.open_device(self)
		return true
	on = not on
	Sfx.play("relay", world_pos())
	return true

func readouts() -> Array: return [{"key": "light", "label": "Light", "value": level() * 100.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0}]
func controls() -> Array:
	return [{"key": "brightness", "label": "Brightness", "type": "slider", "min": 0.0, "max": 100.0, "step": 5.0, "unit": "%"}]
