extends RefCounted
## Watches the power of the base you live in (or the boat you are aboard) and says what a cut means before it is a problem.
## Each thing is said once and again only after it was put right. step() returns alarm rows for the HUD.
const EVERY := 2.0
const SOON := 1500.0                       ## s: a low battery that lasts longer is not worth a word (a new lander starts on 12%, good for half an hour)
var _in := 1.0
var _low := false                      ## said, and not put right since. The HUD sets it on a new game: that battery starts low, and the story says so
var _out := false
var _tight := -INF                          ## Sim.time the cable was last mentioned: once a day is enough
var _spared := false
var _slow := -INF
var _slow_for := 0
var _row: Array = []

func step(dt: float, aboard: Structure) -> Array:
	_in -= dt
	if _in > 0.0: return _row
	_in = EVERY; _row = []
	var s: Structure = aboard if aboard else Sim.base
	if s == null or s.devices.is_empty(): return _row
	var p := Forecast.power(s)
	if p.users.is_empty(): return _row
	var share: float = float(p.stored) / float(p.stored_max) if p.stored_max > 0.0 else 0.0; var sinking: bool = p.eta < 0.0 and p.eta > -INF
	if Forecast.dark(s):
		if not _out:
			_out = true; var mins := Forecast.air(s) / 60.0
			Events.toast.emit("Power is out." + (" Air is good for about %s." % _about(mins) if mins > 0.5 else ""), "warn")
		return _row
	if p.tight > 0.0 and absf(Sim.time - _tight) > Defs.DAY_LENGTH: _tight = Sim.time; Events.toast.emit("The cable carries %s and no more. The workshop waits. Run heavy cable, or run fewer machines at once." % Fmt.watts(p.tight), "warn")
	var waits := ""
	for u: Dictionary in p.users: if u.shed and u.w > 50.0 and int(u.priority) == 2 and u.device.powered < 0.8: waits = u.device.display_name()
	_slow_for = _slow_for + 1 if waits != "" and p.tight <= 0.0 and share > Net.KEEP + 0.01 else 0
	if _slow_for == 3 and absf(Sim.time - _slow) > Defs.DAY_LENGTH: _slow = Sim.time; Events.toast.emit("More power is asked for than there is at once. The %s runs slowly." % Fmt.low(waits), "warn")
	if p.made > 1.0 and share > 0.02 or p.made >= p.used and p.used > 0.0: _out = false
	if p.stored_max > 0.0 and share < 0.2 and sinking and p.eta > -SOON and not _low: _low = true; Events.toast.emit(low_text(p), "warn")
	elif share > 0.3: _low = false; _spared = false
	if share > 0.0 and share < Net.KEEP + 0.005 and not _spared and p.users.any(func(u: Dictionary) -> bool: return u.shed and int(u.priority) == 2 and u.w > 50.0):
		_spared = true; Events.toast.emit("The workshop waits for power. What is left in the battery is for the air and the lamps.", "warn")
	if p.stored_max > 0.0 and share < 0.05 and sinking: _row = [{"id": "power_flat", "text": "Battery nearly flat", "level": 1, "eta": -float(p.eta)}]
	return _row
static func _about(mins: float) -> String:
	if mins >= 120.0: return "%d hours" % int(mins / 60.0)
	return "%d min" % (int(mins / 5.0) * 5 if mins >= 20.0 else maxi(int(mins), 1))
## "Battery low. The smelter goes first."
static func low_text(p: Dictionary) -> String:
	var first := ""
	for u: Dictionary in p.users: if u.w > 1.0 and not u.shed and int(u.priority) == 2: first = u.device.display_name()
	return "Battery low." + (" The %s goes first." % Fmt.low(first) if first != "" else "")
