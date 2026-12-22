extends "res://sim/devices/_machine.gd"
## Pilot's console. Sitting down hands the controls to SubBody; the switches here are also what logic chips set to fly the boat.
## Seat: the pilot sits on the +Z side and looks along -Z, and that way is the bow.
const SEAT := Vector3(0, 0.26, 0.86)

var pilot: Node

func _setup() -> void:
	priority = 0
	settings = {"depth_hold": true, "depth": 0.0, "heading_hold": true, "heading": 0.0, "cruise": 0.0, "park": true, "level": true, "pool_guard": true, "silent": false, "paint": "orange"}
	state = {"started": true, "sheet": {}}      # sheet: {speed, turn_s, range_m, notes}, empty before a sea trial

func boat() -> SubBody: return SubBody.of(structure)
func _why() -> String:
	if structure.kind != "sub": return "Only works aboard a submarine"
	var why := fault()
	return why if why != "" else power_fault()

func tick(_dt: float) -> void:
	var why := _why(); var b := boat(); active = why == "" and pilot != null
	if why != "": status = why; return
	if b == null: status = ""
	elif b.clamped: status = "Held in the drydock"
	elif b.is_docked(): status = "Docked"
	elif b.lead < 0.0: status = "Boat is too heavy"
	else: status = ""

# ---- people
func use_text(action: String) -> String: return "Take the helm" if action == "interact" else "Settings"
func on_use(player: Node, action: String) -> bool:
	if action != "interact" or not player.has_method("begin_control"): return false
	var b := boat()
	if b == null: Events.toast.emit("The helm only works aboard a submarine.", "warn"); return true
	if pilot != null and is_instance_valid(pilot) and pilot != player: return true
	pilot = player; b.pilot = player; b.helm = self
	player.begin_control(self, structure.xform * xform * Transform3D(Basis.IDENTITY, SEAT))
	if _why() != "": Events.toast.emit("%s. The helm is dead." % _why(), "warn")
	return true

## Player.begin_control feeds this every physics tick.
func control(input: Dictionary, _dt: float) -> void:
	var b := boat()
	if b == null: return
	b.steer(input)
	if Input.is_action_just_pressed("alt_interact") and Game.ui and Game.ui.has_method("open_device") and not (Game.ui.has_method("is_open") and Game.ui.is_open()): Game.ui.open_device(self)
func released(_player: Node) -> void:
	pilot = null; var b := boat()
	if b: b.let_go_of_helm()
func on_removed() -> void:
	if pilot and is_instance_valid(pilot) and pilot.has_method("end_control"): pilot.end_control()

# ---- switches
func set_control(key: String, value: Variant) -> void:
	var b := boat()
	match key:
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
func controls() -> Array:
	var b := boat()
	var out := [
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
	return [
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
		row("throttle", "Thrusters", b.throttle * 100.0, "%"), row("noise", "Noise", b.noise * 100.0, "%")]

## "bow window", "port door": the plate that goes first, in words.
func _where(b: SubBody) -> String:
	var p: Panel3 = structure.panels.get(b.weakest)
	if p == null: return "None"
	var c := Structure.face_cells(b.weakest); var out := Vector3(Structure.axis_vec(b.weakest.w)) * (1.0 if structure.cell_comp.has(c[0]) else -1.0)
	var f := xform.basis * Vector3.FORWARD; var side := "keel" if out.y < -0.5 else ("top" if out.y > 0.5 else ("bow" if out.dot(f) > 0.5 else ("stern" if out.dot(f) < -0.5 else ("starboard" if out.dot(f.cross(Vector3.UP)) > 0.0 else "port"))))
	return "%s, %s" % [String(p.def.name), side]
