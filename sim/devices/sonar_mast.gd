extends "res://sim/devices/_machine.gd"
## Sonar mast. One sweep every half minute; each sweep picks the nearest few places within 600 m that nobody knows of yet and puts them on
## the map as heard. A few at a time, so an evening beside it keeps turning something up. contacts() keeps everything it can hear.
const RANGE := 600.0
const PERIOD := 30.0
const PER_SWEEP := 3
const SYSTEMS := ["caves", "sites", "pois", "encounters"]

var _contacts: Array = []
var _new: Array[String] = []

func _setup() -> void: state = {"t": PERIOD, "marked": 0, "last": ""}

func range_m() -> float: return RANGE if active else 0.0
## [{kind, name, pos, distance, bearing (degrees, 0 = north), depth, known}], nearest first.
func contacts() -> Array: return _contacts
## 0..1 through the present sweep.
func swept() -> float: return clampf(1.0 - float(state.t) / PERIOD, 0.0, 1.0)

func tick(dt: float) -> void:
	status = fault()
	if status == "": status = power_fault()
	if status == "" and powered < 0.6: status = "Not enough power for a sweep"
	active = status == ""
	if not active: return
	state.t = float(state.t) - dt
	if state.t > 0.0: return
	state.t = PERIOD; sweep()

## One look round. Returns the ids put on the map by it.
func sweep() -> Array[String]:
	_contacts.clear(); _new.clear(); var me := world_pos(); var fresh: Array = []
	for sys_name: String in SYSTEMS:
		var sys := Game.sys(sys_name)
		if sys == null or not sys.has_method("list"): continue
		for e: Dictionary in sys.call("list"):
			var at: Vector3 = e.pos; var d := me.distance_to(at)
			if d > RANGE: continue
			var known: bool = e.get("found", false) or e.get("heard", false)
			_contacts.append({"id": e.id, "sys": sys_name, "kind": str(e.get("kind", "site")), "name": str(e.get("name", "Echo")), "pos": at, "distance": d, "bearing": fposmod(rad_to_deg(atan2(at.x - me.x, -(at.z - me.z))), 360.0), "depth": -at.y, "known": known})
	_contacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	for c: Dictionary in _contacts:
		if fresh.size() >= PER_SWEEP: break
		if not c.known and Game.sys(c.sys).has_method("hear"): fresh.append(c)
	if Sim.running: Sfx.play("sonar_ping", structure.to_world(xform * Vector3(0, 6.4, 0)))
	for c: Dictionary in fresh:
		Game.sys(c.sys).call("hear", c.id); c.known = true; _new.append(str(c.id)); state.marked = int(state.marked) + 1
		for e: Dictionary in Game.sys(c.sys).call("list"): if e.id == c.id: c.name = str(e.get("name", c.name)); break
	if not fresh.is_empty():
		var c: Dictionary = fresh[0]; state.last = "%s, %d m %s" % [c.name, int(c.distance), compass(c.bearing)]
		Events.toast.emit("Sonar mast: %s, %d m %s%s" % [str(c.name).left(1).to_lower() + str(c.name).substr(1) if str(c.name).ends_with("echo") else c.name, int(c.distance), compass(c.bearing), ", and %d more. On the map." % (fresh.size() - 1) if fresh.size() > 1 else ". On the map."], "good")
	return _new
static func compass(deg: float) -> String: return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][posmod(roundi(deg / 45.0), 8)]

func use_text(action: String) -> String: return "Console" if action == "interact" else "Sonar map"
func on_use(_player: Node, action: String) -> bool:
	if action != "alt_interact" or Game.ui == null or not Game.ui.has_method("open"): return false
	Game.ui.open("map", {"device": self}); return true

func readouts() -> Array:
	var left := 0
	for c in _contacts: left += int(not c.known)
	return [row("last", "Last new echo", state.last if state.last != "" else "None yet", "", "text"),
		row("next", "Next sweep", float(state.t) if active else 0.0, "s", "number", {"min": 0.0, "max": PERIOD}),
		row("contacts", "Places in range", _contacts.size(), ""),
		row("marked", "Put on the map", int(state.marked), ""),
		row("faint", "Still too faint", left, "")]
