extends Device
## Bunk. Using it skips time until morning, or four hours in daytime, while the whole base and the sleeper's body keep running.
## Sleep is cut into short stretches: bad air, water, a danger alarm or losing health wakes you. Saves the game afterwards.
const HOUR := Defs.DAY_LENGTH / 24.0
const MORNING := 0.27                          ## day phase: half an hour after sunrise
const DUSK := 0.70
const NAP := 4.0 * HOUR
const STRETCH := 10.0                          ## s simulated between two looks at the room
const FADE := 0.6

var sleeping := false
var _alarm := ""

func tick(_dt: float) -> void: active = sleeping; status = unsafe()

## Why nobody should close their eyes here, or "". `limit` 1 is for lying down, 2 for waking someone who already sleeps.
func unsafe(limit := 1) -> String:
	var r := room()
	if r == null: return "Needs a sealed, dry room"
	if r.flooded() or r.is_wet_at(local_pos().y + 0.35): return "The bunk is under water"
	if limit == 1 and r.is_wet_at(local_pos().y + 0.05): return "Water on the floor"
	var o2 := r.partial(Defs.Gas.O2); var co2 := r.partial(Defs.Gas.CO2)
	if r.pressure() < 40.0 or o2 < (16.0 if limit == 1 else 14.0): return "Not enough oxygen to sleep"
	if o2 > 140.0: return "Too much oxygen to sleep"
	if co2 >= (1.0 if limit == 1 else 2.0): return "Too much CO2 to sleep"
	if r.mix.fraction(Defs.Gas.H2) > 0.03: return "Hydrogen in the room"
	if r.temp < (278.0 if limit == 1 else 274.0): return "Too cold to sleep"
	if r.temp > 313.0: return "Too hot to sleep"
	return ""

## Seconds a sleep started now would last.
static func duration() -> float:
	var p := Game.day_phase()
	if p < DUSK and p >= 0.25: return minf(NAP, (1.0 + MORNING - p) * Defs.DAY_LENGTH)
	return fposmod(MORNING - p, 1.0) * Defs.DAY_LENGTH

func use_text(action: String) -> String:
	if action != "interact": return "Details"
	return "Rest four hours" if Game.day_phase() >= 0.25 and Game.day_phase() < DUSK else "Sleep until morning"

func on_use(player: Node, action: String) -> bool:
	if action != "interact":                                   # the plain key acts at once, so the other one opens the window
		if Game.ui and Game.ui.has_method("open_device"): Game.ui.open_device(self)
		return true
	if sleeping: return true
	var why := unsafe()
	if why != "": Events.toast.emit(why + ".", "warn"); return true
	sleep(player)
	return true

## Awaitable. Returns the seconds slept.
func sleep(player: Node) -> float:
	sleeping = true; _alarm = ""
	var total := duration(); var done := 0.0; var why := ""
	var body: Physiology = player.get("physio") if player else null
	var hp := body.health if body else 100.0
	var on_alarm := func(_id: String, text: String, level: int) -> void:
		if level >= 2 and _alarm == "": _alarm = text
	Events.alarm.connect(on_alarm)
	if player: player.set_physics_process(false)
	if body: body.asleep = true
	var veil := _veil()
	await _fade(veil, 1.0)
	while done < total and why == "":
		var step := minf(STRETCH, total - done)
		await Game.skip_time(step)
		done += step
		if structure == null: why = "gone"; break               # the session ended meanwhile
		(veil.get_child(0).get_child(0) as Label).text = _clock()
		why = unsafe(2)
		if why == "" and _alarm != "": why = _alarm
		if player and not is_instance_valid(player): why = "gone"; break
		if player and player.get("dead") == true: why = "dead"
		elif why == "" and body and body.health < hp - 10.0: why = "You are hurt"
	Events.alarm.disconnect(on_alarm)
	sleeping = false
	if is_instance_valid(player):
		if body: body.asleep = false
		player.set_physics_process(true)
	if why == "gone":
		if is_instance_valid(veil): veil.queue_free()
		return done
	if why == "":
		var saved := Game.save_game("auto")
		Events.toast.emit("Slept %d hours.%s" % [roundi(done / HOUR), " Game saved." if saved else ""], "good")
	elif why != "dead": Events.toast.emit("Something woke you: %s." % (why.left(1).to_lower() + why.substr(1) if not why.begins_with("CO2") else why), "bad")
	await _fade(veil, 0.0)
	veil.queue_free()
	return done

static func _clock() -> String:
	var h := Game.day_phase() * 24.0
	return "Day %d   %02d:%02d" % [Game.day(), int(h), int(fposmod(h, 1.0) * 60.0)]

## Black over everything, with the clock running through the night.
func _veil() -> CanvasLayer:
	var layer := CanvasLayer.new(); layer.layer = 60; layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new(); black.color = Color(0.004, 0.008, 0.012); black.modulate.a = 0.0; black.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(black)
	var l := UITheme.label(_clock(), "head", 28); l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; black.add_child(l)
	(Game.world if Game.world and is_instance_valid(Game.world) else Game).add_child(layer)      # dies with the scene
	return layer
func _fade(veil: CanvasLayer, to: float) -> void:
	var t := veil.create_tween()
	t.tween_property(veil.get_child(0), "modulate:a", to, FADE)
	await t.finished

func readouts() -> Array:
	var why := unsafe()
	return [{"key": "air", "label": "Safe to sleep", "value": "Yes" if why == "" else why, "unit": "", "kind": "text", "warn": why != ""},
		{"key": "hours", "label": "Sleep would last", "value": duration() / HOUR, "unit": "h"}]
