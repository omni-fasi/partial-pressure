extends "res://sim/devices/_machine.gd"
## Pilot's console. Sitting down hands the controls to SubBody; the switches here are also what logic chips set to fly the boat.
## Seat: the pilot sits on the +Z side and looks along -Z, and that way is the bow.
const SEAT := Vector3(0, 0.26, 0.86)

const Start := preload("res://vehicles/boat_start.gd")
const Trial := preload("res://vehicles/sea_trial.gd")
const NAME_MAX := 14
## Colour of the name band on the bow and of the thruster cowls. The first is what boats without the setting wear.
const PAINTS := {"Orange": Color(0.80, 0.24, 0.03), "Red": Color(0.55, 0.06, 0.04), "Yellow": Color(0.72, 0.46, 0.02), "Green": Color(0.05, 0.30, 0.17), "Blue": Color(0.04, 0.19, 0.46), "Black": Color(0.05, 0.055, 0.06)}

var pilot: Node
var held := 0.0                                ## s the start key has been held
var _let_go := false                           ## the key that started her must come up before it does anything else
var _sat := false                              ## still holding the key that sat the player down
var _flat := 0.0

func _setup() -> void:
	priority = 0
	settings = {"depth_hold": true, "depth": 0.0, "heading_hold": true, "heading": 0.0, "cruise": 0.0, "park": true, "level": true, "pool_guard": true, "silent": false, "paint": "orange"}
	state = {"started": true, "sheet": {}}      # sheet: {speed, turn_s, range_m, notes}, empty before a sea trial

func boat() -> SubBody: return SubBody.of(structure)
func _why() -> String:
	if structure.kind != "sub": return "Only works aboard a submarine"
	var why := fault()
	return why if why != "" else power_fault()

## Why she cannot be started now, "" when she can.
func why_dead() -> String: return _why()
func paint() -> Color: return PAINTS.get(String(settings.paint).capitalize(), PAINTS.Orange)

func tick(dt: float) -> void:
	var why := _why(); var b := boat(); active = why == "" and pilot != null and state.started
	_run_flat(b, dt)
	if why != "": status = why; return
	if b == null: status = ""
	elif b.starter.running(): status = "Starting"
	elif not state.started: status = "Not started yet"
	elif b.clamped: status = "Held in the drydock"
	elif b.is_docked(): status = "Docked"
	elif b.lead < 0.0: status = "Boat is too heavy"
	else: status = ""

## Batteries at nothing stop the boat. Once they are charged she wants one more start, a short one.
func _run_flat(b: SubBody, dt: float) -> void:
	_flat = _flat + dt if b and state.started and on and hp > 0.0 and powered < 0.02 and connected(0) and b.energy().charge < 0.002 else 0.0
	if _flat < 2.0: return
	_flat = 0.0; state.started = false; state.ran = true
	if pilot != null: Events.toast.emit("The batteries are flat. Charge them, then start her again.", "warn")

# ---- people
func use_text(action: String) -> String: return "Take the helm" if action == "interact" else "Settings"
func on_use(player: Node, action: String) -> bool:
	if action != "interact" or not player.has_method("begin_control"): return false
	var b := boat()
	if b == null: Events.toast.emit("The helm only works aboard a submarine.", "warn"); return true
	if pilot != null and is_instance_valid(pilot) and pilot != player: return true
	pilot = player; b.pilot = player; b.helm = self; held = 0.0; _let_go = false; _sat = true
	player.begin_control(self, structure.xform * xform * Transform3D(Basis.IDENTITY, SEAT))
	if _why() != "" and not (b.clamped and state.started): Events.toast.emit("%s. The helm is dead." % _why(), "warn")
	return true

## Player.begin_control feeds this every physics tick.
func control(input: Dictionary, dt: float) -> void:
	var b := boat()
	if b == null: return
	if not state.started: _hold_to_start(b, input, dt)
	if _let_go:
		_let_go = input.get("primary", false)
		if _let_go: input = input.duplicate(); input.primary = false          # not the drill straight after the start
	b.steer(input)
	if Input.is_action_just_pressed("alt_interact") and Game.ui and Game.ui.has_method("open_device") and not (Game.ui.has_method("is_open") and Game.ui.is_open()): Game.ui.open_device(self)
## The use key that sat the player down may simply stay down; later it is the primary button, because the use key stands up.
func _hold_to_start(b: SubBody, input: Dictionary, dt: float) -> void:
	_sat = _sat and Input.is_action_pressed("interact")
	if b.starter.running(): held = 0.0; return
	if not (_sat or input.get("primary", false)): held = maxf(0.0, held - dt * 3.0); return
	if held == 0.0: Sfx.play("relay", world_pos(), -6.0, 0.7)
	held += dt
	if held < Start.HOLD: return
	held = 0.0; _sat = false; _let_go = true; _start(b)
func _start(b: SubBody) -> void:
	b.helm = self; var why := b.starter.begin()
	if why != "": Events.toast.emit("She does not start: %s." % why.to_lower().trim_suffix("."), "warn"); Sfx.play("ui_error", world_pos())
func released(_player: Node) -> void:
	held = 0.0; pilot = null; var b := boat()
	if b: b.let_go_of_helm()
func on_removed() -> void:
	if pilot and is_instance_valid(pilot) and pilot.has_method("end_control"): pilot.end_control()

# ---- switches
func set_control(key: String, value: Variant) -> void:
	var b := boat()
	match key:
		"start": if b and not state.started: _start(b)
		"trial": if b: _order_trial(b)
		"name": rename(String(value))
		"paint": settings.paint = String(pick(PAINTS.keys(), value, "Orange")).to_lower()
		"blow": if b: b.emergency_blow()
		"cast_off": if b: b.cast_off()
		"ping": if b: b.ping()
		"depth":
			settings.depth = clampf(float(value), 1.0, 1100.0)
			if b: b.hold_y = -float(settings.depth)
		"heading":
			settings.heading = fposmod(float(value), 360.0)
			if b: b.hold_heading = deg_to_rad(settings.heading)
		"depth_hold", "heading_hold":
			settings[key] = bool(value)
			if b and key == "depth_hold": b.hold_y = -b.depth()
			elif b: b.hold_heading = b.heading()
		_: super.set_control(key, value)
func get_control(key: String) -> Variant:
	match key:
		"name": return structure.name if structure else ""
		"paint": return String(settings.paint).capitalize()
	return super.get_control(key)
func rename(to: String) -> void:
	var s := to.strip_edges().replace("\n", " ").left(NAME_MAX).strip_edges()
	if s != "" and structure and structure.kind == "sub": structure.name = s
func _order_trial(b: SubBody) -> void:
	if b.trials.running(): b.trials.cancel(); Events.toast.emit("Sea trial stopped.", "info"); return
	if not state.started: Events.toast.emit("Start her first.", "warn"); return
	b.helm = self; b.trials.begin(); Events.toast.emit("Sea trial. Take her out and drive.", "info")
func controls() -> Array:
	var b := boat(); var top: Array = []
	if b and not state.started and not b.starter.running(): top.append({"key": "start", "label": "Start", "type": "action"})
	elif b and state.started: top.append({"key": "trial", "label": "Stop the sea trial" if b.trials.running() else "Run a sea trial", "type": "action"})
	var out := top + [
		{"key": "name", "label": "The boat's name", "type": "text", "max": NAME_MAX}, {"key": "paint", "label": "Paint", "type": "enum", "options": PAINTS.keys()},
		{"key": "depth_hold", "label": "Hold depth", "type": "toggle"}, slider("depth", "Depth to hold", 1.0, 1000.0, 1.0, "m"),
		{"key": "heading_hold", "label": "Hold heading", "type": "toggle"}, slider("heading", "Heading to hold", 0.0, 359.0, 1.0, "°"),
		slider("cruise", "Cruise", -100.0, 100.0, 5.0, "%"),
		{"key": "silent", "label": "Silent running", "type": "toggle"},
		{"key": "park", "label": "Hold position when nobody steers", "type": "toggle"},
		{"key": "level", "label": "Trim pumps", "type": "toggle"},
		{"key": "pool_guard", "label": "Blow air into the moon pool while diving", "type": "toggle"},
		{"key": "ping", "label": "Sonar ping", "type": "action"}, {"key": "blow", "label": "Emergency blow", "type": "action"}]
	if b and b.is_docked(): out.append({"key": "cast_off", "label": "Cast off", "type": "action"})
	return out

## Everything the HUD, the device window and logic chips read. Keys: depth speed margin ballast come first, they fit the prompt.
func readouts() -> Array:
	var b := boat()
	if b == null: return [row("depth", "Depth", maxf(0.0, -world_pos().y), "m")]
	var t := b.trim_angles(); var a := b.air(); var e := b.energy(); var sunk := b.margin < 0.0
	return ([
		row("depth", "Depth", b.depth(), "m"), row("speed", "Speed", b.speed, "m/s"),
		row("margin", "Hull margin", clampf(b.margin, -999.0, 9999.0), "m", "number", {"warn": b.margin < 14.0}),
		row("ballast", "Ballast", b.ballast_fill() * 100.0, "%", "bar", {"min": 0.0, "max": 100.0}),
		row("climb", "Climb", b.climb, "m/s"), row("course", "Heading", rad_to_deg(b.heading()), "°"),
		row("altitude", "Above the seabed", clampf(b.altitude, -10.0, 9999.0), "m", "number", {"warn": b.altitude < 3.0}),
		row("pitch", "Nose up", t.x, "°"), row("roll", "List to starboard", t.y, "°"),
		row("weak", "Weakest plate", _where(b) if b.margin < INF else "None", "", "text", {"warn": sunk}),
		row("air", "Blowing air", a.kpa, "kPa", "pressure", {"warn": a.blows < 1.0}), row("blows", "Full blows left", a.blows, "", "number", {"warn": a.blows < 1.0}),
		row("balance", "Net lift", b.balance / 1000.0, "kN"), row("flood", "Water aboard", b.flood_kg / 1000.0, "t", "number", {"warn": b.flood_kg > 500.0}),
		row("charge", "Batteries", e.charge * 100.0, "%", "bar", {"min": 0.0, "max": 100.0, "warn": e.charge < 0.15}),
		row("throttle", "Thrusters", b.throttle * 100.0, "%"), row("noise", "Noise", b.noise * 100.0, "%")]) + _sheet_rows()

## The trial sheet stays on the helm.
func _sheet_rows() -> Array:
	var s: Dictionary = state.sheet
	if s.is_empty() or not s.has("notes"): return []
	return [row("trial", "Sea trial", Trial.verdict(s), "", "text", {"warn": not (s.notes as Array).is_empty()}), row("trial_speed", "Top speed", float(s.speed), "m/s"),
		row("trial_turn", "Half a circle", float(s.turn_s), "s"), row("trial_range", "On one charge", float(s.range_m), "m")]

## "bow window", "port door": the plate that goes first, in words.
func _where(b: SubBody) -> String:
	var p: Panel3 = structure.panels.get(b.weakest)
	if p == null: return "None"
	var c := Structure.face_cells(b.weakest); var out := Vector3(Structure.axis_vec(b.weakest.w)) * (1.0 if structure.cell_comp.has(c[0]) else -1.0)
	var f := xform.basis * Vector3.FORWARD; var side := "keel" if out.y < -0.5 else ("top" if out.y > 0.5 else ("bow" if out.dot(f) > 0.5 else ("stern" if out.dot(f) < -0.5 else ("starboard" if out.dot(f.cross(Vector3.UP)) > 0.0 else "port"))))
	return "%s, %s" % [String(p.def.name), side]
