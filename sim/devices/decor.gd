extends Device
## One script for every furnishing. Most do nothing at all; `def.does` names the few small things: the clock reads the game time,
## the radio and the lamp switch, the bell rings, the dartboard takes a throw, the kettle boils. Sound and light live in the model.
const BOIL_S := 25.0
const THROWS := [[60, "Treble twenty. Sixty."], [50, "Bull. Fifty."], [57, "Treble nineteen. Fifty seven."], [25, "Outer bull. Twenty five."], [40, "Double top. Forty."],
	[20, "Twenty."], [18, "Eighteen."], [5, "Five. The dart had other plans."], [1, "One."], [26, "Twenty, five and one. Twenty six."], [0, "Wire. It bounced."]]

func _does() -> String: return def.get("does", "")

func _setup() -> void:
	if _does() in ["radio", "kettle"]: on = false
	if _does() == "bell": state = {"rung": 0}
	if _does() == "darts": state = {"last": -1, "best": 0, "throws": 0}
	if _does() == "kettle": state = {"heat": 0.0}

func tick(dt: float) -> void:
	status = ""
	match _does():
		"lamp":
			active = on and hp > 0.0 and powered > 0.05
			if not active: status = "Switched off" if not on else ("Broken" if hp <= 0.0 else "No power")
		"radio": active = on and hp > 0.0
		"kettle":
			active = on and hp > 0.0
			if not active: state.heat = 0.0; return
			state.heat += dt
			status = "Heating"
			if state.heat >= BOIL_S:
				on = false; active = false; state.heat = 0.0; status = ""
				Sfx.play("bubbles", world_pos(), -6.0)
				Events.toast.emit("The kettle has boiled. Tea, dry and hot.", "good")
		_: active = false

func use_text(action: String) -> String:
	if action != "interact": return ""
	match _does():
		"radio", "lamp": return "Switch off" if on else "Switch on"
		"kettle": return "" if on else "Put the kettle on"
		"bell": return "Ring"
		"darts": return "Throw a dart"
		"clock": return "Read the time"
	return ""

func on_use(_player: Node, action: String) -> bool:
	if action != "interact": return true                      # furniture has no window
	match _does():
		"radio", "lamp":
			on = not on
			Sfx.play("relay", world_pos())
		"kettle":
			if not on: on = true; state.heat = 0.0; Sfx.play("relay", world_pos())
		"bell": state.rung = int(state.rung) + 1
		"darts": throw_dart(randi() % THROWS.size())
		"clock": Events.toast.emit("Day %d, %s." % [Game.day(), clock_text()], "info")
	return true

func throw_dart(i: int) -> void:
	var t: Array = THROWS[i]
	state.last = t[0]; state.throws = int(state.throws) + 1
	var better: bool = t[0] > int(state.best)
	if better: state.best = t[0]
	Sfx.play("knock", world_pos(), -8.0, 1.6)
	Events.toast.emit(t[1] + (" Best on this board." if better and int(state.throws) > 1 else ""), "good" if better else "info")

static func clock_text() -> String:
	var h := Game.day_phase() * 24.0
	return "%02d:%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)]

func readouts() -> Array:
	match _does():
		"clock": return [{"key": "hour", "label": "Time", "value": Game.day_phase() * 24.0, "unit": "h"}]
		"darts": return [{"key": "best", "label": "Best throw", "value": int(state.best), "unit": ""}]
	return []
