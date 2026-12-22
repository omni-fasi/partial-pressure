extends RefCounted
## Watches the power of the base you live in (or the boat you are aboard) and says what a cut means before it is a problem.
## Each thing is said once and again only after it was put right. step() returns alarm rows for the HUD.
const EVERY := 2.0
var _in := 1.0
var _low := false
var _out := false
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
	if p.made > 1.0 and share > 0.02 or p.made >= p.used and p.used > 0.0: _out = false
	if p.stored_max > 0.0 and share < 0.2 and sinking and not _low: _low = true; Events.toast.emit(low_text(p), "warn")
	elif share > 0.3: _low = false
	if p.stored_max > 0.0 and share < 0.05 and sinking: _row = [{"id": "power_flat", "text": "Battery nearly flat", "level": 1, "eta": -float(p.eta)}]
	return _row
static func _about(mins: float) -> String:
	if mins >= 120.0: return "%d hours" % int(mins / 60.0)
	return "%d min" % (int(mins / 5.0) * 5 if mins >= 20.0 else maxi(int(mins), 1))
## "Battery low. The smelter goes first."
static func low_text(p: Dictionary) -> String:
	var first := ""
	for u: Dictionary in p.users: if u.w > 1.0 and not u.shed and int(u.priority) == 2: first = u.device.display_name()
	return "Battery low." + (" The %s goes first." % (first.left(1).to_lower() + first.substr(1)) if first != "" else "")
