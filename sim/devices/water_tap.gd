extends Device
## Drink straight from the pipe or fill a bottle to take along.
const SIP := 0.0005                       ## m3: half a litre a time
const FLOW := 0.7                         ## s the tap keeps running, for the view

var _run := 0.0

func _litres() -> float:
	var n := net_named("water")
	return n.water * 1000.0 if n else 0.0
func _take() -> bool:
	var n := net_named("water")
	if hp <= 0.0 or n == null or n.water < SIP: return false
	n.water -= SIP; _run = FLOW
	return true

func tick(dt: float) -> void:
	_run = maxf(0.0, _run - dt); active = _run > 0.0
	status = "No water in the pipe" if _litres() < SIP * 1000.0 else ""

func use_text(action: String) -> String: return "Drink" if action == "interact" else "Fill a bottle"

func on_use(player: Node, action: String) -> bool:
	var body := player.get("physio") as Physiology
	if action == "interact":
		if body and body.water >= 98.0: Events.toast.emit("Not thirsty.", "info"); return true
		if not _take(): Events.toast.emit("No water in the pipe.", "warn"); return true
		if body: body.eat({"water": Registry.item("water_bottle").get("water", 40.0)})
	else:
		if _litres() < SIP * 1000.0: Events.toast.emit("No water in the pipe.", "warn"); return true
		if player.has_method("give"): _take(); player.call("give", "water_bottle", 1)
	return true

func readouts() -> Array:
	var n := net_named("water")
	return [{"key": "stored", "label": "Water in the pipe", "value": _litres(), "unit": "L"},
		{"key": "fill", "label": "Tanks", "value": n.fill() * 100.0 if n else 0.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0}]
