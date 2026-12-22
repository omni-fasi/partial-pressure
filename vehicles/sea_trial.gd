extends RefCounted
## The sea trial: four things noticed while the player drives, in any order, each answered with one plain line that names the fault.
## Never takes the controls and never blocks. What is done is kept in helm.state.trial, the result in helm.state.sheet.
const STEPS := [["ahead", "Full ahead for 6 s"], ["turn", "Turn half a circle"], ["depth", "Go 10 m up or down, then let go"], ["stop", "Stop"]]
const FULL := 6.0
const SLOW := 1.5                               ## m/s
const PULL := 5.0                               ## degrees/s with the stick straight
const OFF_LINE := 0.5                           ## m of thrust beside the centre that the rudders hide, but that costs speed
const DRIFT := 0.3                              ## m/s
const SHORT := 1500.0                           ## m on a full charge: less will not reach the slope and come back
const TURN_SLOW := 25.0                         ## s for half a circle
const HOLD := 5.0

var _b: SubBody
var _t := 0.0                                   ## s of full ahead
var _yawed := 0.0
var _yaw_t := 0.0
var _watts := 0.0
var _fed := 0.0
var _n := 0
var _v := 0.0
var _turned := 0.0
var _turn_t := 0.0
var _head := INF
var _idle_t := 0.0
var _from := INF                                ## depth the dive started at
var _still := 0.0
var _held := INF
var _sink := 0.0
var over := 1000.0                              ## s since the last trial ended

func _init(b: SubBody) -> void: _b = b
func _data() -> Dictionary: return _b.helm.state.get("trial", {}) if _b.helm else {}
func running() -> bool: return bool(_data().get("on", false))
func begin() -> void:
	if _b.helm == null: return
	_b.helm.state.trial = {"on": true, "done": {}, "notes": []}
	_t = 0.0; _turned = 0.0; _turn_t = 0.0; _head = INF; _from = INF; _still = 0.0; _held = INF; _sink = 0.0
func cancel() -> void: if _b.helm: _b.helm.state.erase("trial")

## {running, step, lines: [{key, label, ok, text, done, share}]}. step = the first thing still to do.
func view() -> Dictionary:
	var d := _data(); var out := {"running": false, "step": 0, "lines": []}
	if d.is_empty(): return out
	var done: Dictionary = d.done; out.running = bool(d.on); out.step = STEPS.size()
	for i in STEPS.size():
		var k: String = STEPS[i][0]; var r: Dictionary = done.get(k, {})
		if r.is_empty() and i < int(out.step): out.step = i
		out.lines.append({"key": k, "label": STEPS[i][1], "ok": bool(r.get("ok", false)), "text": String(r.get("text", "")), "done": not r.is_empty(), "share": 1.0 if not r.is_empty() else _share(k)})
	return out
func _share(k: String) -> float:
	match k:
		"ahead": return clampf(_t / FULL, 0.0, 1.0)
		"turn": return clampf(absf(_turned) / PI, 0.0, 1.0)
		"depth": return clampf((absf(_b.depth() - _from) / 10.0) * 0.6, 0.0, 0.6) + 0.4 * clampf(_still / HOLD, 0.0, 1.0) if _from != INF else 0.0
	return 0.0
func _done(k: String) -> bool: return (_data().done as Dictionary).has(k)

# ------------------------------------------------------------------------------------------------- ten times a second
func step(dt: float) -> void:
	over += dt
	if not running() or not _b.has_power() or _b.clamped or _b.is_docked() or _b.pilot == null: return
	if not _done("ahead"): _ahead(dt)
	elif _b.speed > float(_b.helm.state.sheet.get("speed", 0.0)): _b.helm.state.sheet.speed = _b.speed         # she may still pick up after the six seconds
	if not _done("turn"): _turn(dt)
	if not _done("depth"): _depth(dt)
	if not _done("stop") and _done("ahead") and _b.stick.z > -0.1 and absf(_b.stick.x) < 0.1 and absf(_b.speed) < 0.4: _tick_off("stop", "", "Stops where you want it.")
	if (_data().done as Dictionary).size() == STEPS.size(): _finish()

func _ahead(dt: float) -> void:
	var s := _b.stick; var full := -s.z > 0.9 or float(_b.setting("cruise", 0.0)) > 95.0
	if not full or absf(s.x) > 0.1 or _b.grounded:
		_t = 0.0; _yawed = 0.0; _yaw_t = 0.0; _watts = 0.0; _fed = 0.0; _n = 0; _v = 0.0; return
	_t += dt; var faster := _b.speed - _v; _v = maxf(_v, _b.speed)
	if _t > 1.5: _yawed += _b.yaw_rate * dt; _yaw_t += dt
	if _t > 3.0: _n += 1; _watts += _b.energy().flow; _fed += _feed()
	if _t < FULL or (_v < SLOW and faster > 0.004 and _t < FULL * 2.0): return      # a heavy boat that still gathers way gets its chance
	var rate := rad_to_deg(_yawed) / maxf(_yaw_t, 0.1); var fed := _fed / maxi(_n, 1); var watts := _watts / maxi(_n, 1); var off := offset()
	var most := 0.0
	for n in _b.structure.nets: if n.type == Defs.NET_POWER: most += n.stored_max
	var sheet: Dictionary = _b.helm.state.sheet if _b.helm.state.sheet is Dictionary else {}
	sheet.speed = _v; sheet.range_m = clampf(_v * most / watts, 0.0, 99000.0) if watts > 20.0 else 0.0; _b.helm.state.sheet = sheet
	var bad: Array[String] = []; var dead := _dead_thruster(); var side := off if absf(off) > OFF_LINE else rate
	if absf(rate) > PULL or absf(off) > OFF_LINE:
		bad.append("Pulls to %s. %s" % ["port" if side > 0.0 else "starboard", dead if dead != "" else "Thrust sits off the centre line. %s" % _balance(side)])
	elif dead != "": bad.append(dead)
	if fed < 0.75: bad.append("Short of power. The batteries %s." % ("are nearly flat. Charge them" if _b.energy().charge < 0.08 else "cannot feed the drive. Fit a battery bank"))
	if _v < SLOW: bad.append(_heavy() if _b.lead < 0.0 or _b.flood_kg > 500.0 else "Slow. More thrust or less hull.")
	if _v >= SLOW and fed >= 0.75 and watts > 20.0 and float(sheet.range_m) < SHORT: bad.append("Short legs. Fit a battery bank.")
	_tick_off("ahead", bad, "%.1f m/s, and she runs straight." % _v)
	_t = FULL

## Average share of the power the thrusters asked for that they got.
func _feed() -> float:
	var f := 0.0; var n := 0
	for e in _b._engines: if absf(e.dev.ask) > 0.3 and e.dev.ready(): f += e.dev.powered; n += 1
	return f / n if n > 0 else 1.0
## m between the line all thrusters push along together and the middle of the weight, + to starboard. That side wins and turns the bow away.
func offset() -> float:
	var f := 0.0; var m := 0.0; var right := _b._fwd.cross(Vector3.UP)
	for e in _b._engines:
		var along := e.push.dot(_b._fwd)
		if not e.dev.ready() or absf(e.push.y) > 0.5: continue
		var p := e.dev.rated(along >= 0.0) * absf(along); f += p; m += p * (e.at - _b._com).dot(right)
	return m / f if f > 1.0 else 0.0
func _balance(side: float) -> String:
	var here := "starboard" if side > 0.0 else "port"; var there := "port" if side > 0.0 else "starboard"; var right := _b._fwd.cross(Vector3.UP); var other := false
	for e in _b._engines: if absf(e.push.y) < 0.5 and signf((e.at - _b._com).dot(right)) != signf(side): other = true
	return "The %s side pushes harder. Even it out." % here if other else "Fit a thruster to %s too." % there
## The first thruster that will not run, and why.
func _dead_thruster() -> String:
	var right := _b._fwd.cross(Vector3.UP)
	for d: Device in _b.structure.devices.values():
		if not d.def_id.begins_with("thruster") or bool(d.call("ready")): continue
		var x := (SubBody._mid(d) - _b._com).dot(right); var why := Assembly.needs_text(d) if not d.finished() else (String(d.call("fault")) if String(d.call("fault")) != "" else "No power cable")
		return "The %sthruster does not run: %s." % ["" if absf(x) < 0.5 else ("starboard " if x > 0.0 else "port "), why.to_lower().trim_suffix(".")]
	return ""

func _turn(dt: float) -> void:
	var h := _b.heading()
	if absf(_b.stick.x) > 0.5:
		_idle_t = 0.0; _turn_t += dt
		if _head != INF: _turned += angle_difference(_head, h)
		_head = h
	else:
		_idle_t += dt
		if _idle_t > 2.0: _turned = 0.0; _turn_t = 0.0; _head = INF
		return
	if absf(_turned) < PI and _turn_t < 40.0: return
	var time := _turn_t * PI / maxf(absf(_turned), 0.05); (_b.helm.state.sheet as Dictionary)["turn_s"] = time
	_tick_off("turn", "Slow to turn. Set the thrusters further apart." if time > TURN_SLOW else "", "Half a circle in %d s." % roundi(time))

func _depth(dt: float) -> void:
	var y := _b.depth(); var up := _b.stick.y; var v := _b.climb
	# a boat that goes its own way whatever the pilot does needs no 10 m
	var wrong := (v < -DRIFT or _b.grounded) and up >= 0.0 and _b._diving <= 0.0 or (up > 0.5 and v < 0.05) or v > DRIFT and up <= 0.0 and _b._diving <= 0.0 and y > 6.0
	_sink = _sink + dt if wrong else maxf(0.0, _sink - dt * 2.0)
	if _sink > 6.0: _tick_off("depth", _light() if v > DRIFT else _heavy(), ""); return
	if absf(up) > 0.3:
		if _from == INF: _from = y
		_still = 0.0; _held = INF; return
	if _from == INF or absf(y - _from) < 9.0: return
	_still += dt
	if _held == INF and (_still < HOLD * 0.8 or _b._diving > 0.0): return       # let the swing die out: a boat on ballast alone takes longer
	if _held == INF: _held = y; _still = HOLD * 0.8; return
	if _still < HOLD * 1.8: return
	var drift := (_held - y) / HOLD
	if drift > 0.0 and y < 7.0: drift = 0.0               # the swell up here is not her fault
	_tick_off("depth", "" if absf(drift) < DRIFT else (_light() if drift > 0.0 else _heavy()), "Holds her depth.")
func _heavy() -> String:
	if _b.flood_kg > 500.0: return "Heavy. %.1f t of water aboard. Pump it out." % (_b.flood_kg / 1000.0)
	if _b._tanks.is_empty(): return "Heavy. No ballast tank to lift her."
	if not _b._tanks.any(func(t: Device) -> bool: return bool(t.call("can_blow"))): return "Heavy. The ballast tanks have no air to blow with."
	if _b.lead < 0.0: return "Heavy. She weighs %.1f t more than she floats. Add a sealed room or a ballast tank." % (-_b.lead / 1000.0)
	return "Heavy. Fit another ballast tank."
func _light() -> String: return "Light. Check the ballast tanks: they should take in water."

# ------------------------------------------------------------------------------------------------- the verdict
func _tick_off(k: String, bad: Variant, good: String) -> void:
	var list: Array = bad if bad is Array else ([bad] if bad != "" else []); var d := _data()
	d.done[k] = {"ok": list.is_empty(), "text": good if list.is_empty() else String(list[0])}; (d.notes as Array).append_array(list)
	Sfx.play("ui_good" if list.is_empty() else "ui_error", _b.helm.world_pos())
	Events.toast.emit(d.done[k].text, "good" if list.is_empty() else "warn")
func _finish() -> void:
	var h := _b.helm; var d := _data(); d.on = false; over = 0.0
	var notes: Array[String] = []; for n: String in d.notes: if not notes.has(n): notes.append(n)
	var sheet := {"speed": float(h.state.sheet.get("speed", 0.0)), "turn_s": float(h.state.sheet.get("turn_s", 0.0)), "range_m": float(h.state.sheet.get("range_m", 0.0)), "notes": notes}
	h.state.sheet = sheet
	Sfx.play("trial_ok" if notes.is_empty() else "trial_bad", h.world_pos())
	Events.toast.emit("Sea trial done. " + (verdict(sheet) if notes.size() < 2 else "%d things to fix. They are on the helm." % notes.size()), "good" if notes.is_empty() else "warn")
	Events.trial_done.emit(_b.structure, sheet)
static func verdict(sheet: Dictionary) -> String:
	if sheet.is_empty() or not sheet.has("notes"): return ""
	return "Nothing to fix." if (sheet.notes as Array).is_empty() else " ".join(PackedStringArray(sheet.notes))
