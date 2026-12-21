extends "res://sim/devices/_machine.gd"
## Sonar station. Pings every few seconds and keeps a list of what it heard: animals, wrecks, boats, vents.
## The map window reads contacts() and range_m(); passive mode only listens: silent, frugal, and deaf beyond half the range.
const MODES := ["active", "passive"]
const PERIOD := 6.0                            ## s between sweeps

var _t := 0.0
var _contacts: Array = []

func _setup() -> void: settings = {"range": 500.0, "mode": "active"}

func range_m() -> float: return float(settings.range) * (0.5 if settings.mode == "passive" else 1.0) if active else 0.0
## [{kind: creature|site|sub|vent, name, pos: Vector3, distance, bearing (degrees, 0 = north), depth}], nearest first.
func contacts() -> Array: return _contacts

func demand(port: int) -> float: return super.demand(port) * (0.4 if settings.mode == "passive" else 1.0)

func tick(dt: float) -> void:
	status = fault() if fault() != "" else power_fault(); active = status == ""
	if not active: _contacts.clear(); _t = 0.0; return
	_t -= dt
	if _t > 0.0: return
	_t = PERIOD
	_sweep()
	if settings.mode == "active" and Sim.running: Sfx.play("sonar_ping", world_pos())

func _sweep() -> void:
	_contacts.clear()
	var me := world_pos(); var far := range_m()
	var fauna := Game.sys("fauna")
	if fauna and fauna.has_method("nearby"):
		for c in fauna.call("nearby", me, far):
			if c is Node3D and is_instance_valid(c): _add("creature", String(c.get("creature_id")).replace("_", " ").capitalize(), (c as Node3D).global_position)
	var sites := Game.sys("sites")
	if sites and sites.has_method("list"):
		for s: Dictionary in sites.call("list"):
			if me.distance_to(s.pos) <= far: _add("site", s.name if s.get("found", false) else "Large metal echo", s.pos)
	for s: Structure in Sim.structures.values():
		if s != structure and s.kind == "sub" and me.distance_to(s.xform.origin) <= far: _add("sub", s.name, s.xform.origin)
	for v in WorldGen.vents():
		if me.distance_to(v) <= far * 0.6: _add("vent", "Hot water plume", v)
	_contacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)

func _add(kind: String, name_: String, at: Vector3) -> void:
	var d := at - world_pos()
	_contacts.append({"kind": kind, "name": name_, "pos": at, "distance": d.length(), "bearing": fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0), "depth": -at.y})

func readouts() -> Array:
	var near: Dictionary = _contacts[0] if _contacts.size() > 0 else {}
	var moving := 0
	for c in _contacts: moving += int(c.kind == "creature")
	return [
		{"key": "nearest", "label": "Nearest", "value": "%s, %d m, bearing %03d" % [near.name, int(near.distance), int(near.bearing)] if near else "Nothing", "unit": "", "kind": "text"},
		{"key": "distance", "label": "Distance", "value": near.get("distance", 0.0), "unit": "m"},
		{"key": "contacts", "label": "Contacts", "value": _contacts.size(), "unit": ""},
		{"key": "moving", "label": "Moving", "value": moving, "unit": ""},
		{"key": "seabed", "label": "Seabed below", "value": -WorldGen.height(world_pos().x, world_pos().z), "unit": "m"},
	]
func controls() -> Array:
	return [{"key": "range", "label": "Range", "type": "slider", "min": 100.0, "max": 1000.0, "step": 50.0, "unit": "m"},
		{"key": "mode", "label": "Mode", "type": "enum", "options": MODES}]
