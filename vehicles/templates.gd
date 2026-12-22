extends RefCounted
## Two proven boats the drydock can put together from ordinary plates and machines, one part at a time.
## A plan is a list of parts in hull space, bow towards -Z. Cables and pipes are not drawn here: wire() links the ports of one
## net by the shortest tree, the way a yard would, and LineRouter finds the way around the machines.
const H := 0.07                                ## machines sit this far off the plane of a plate
const Art := preload("res://build/line_art.gd")
const Router := preload("res://build/line_router.gd")
const NAMES: Array[String] = ["MINNOW", "HERRING"]
const ABOUT := {
	"MINNOW": "One seat, two cells, steel. A bubble of air with a window at the front and a door at the back. Good to about 75 m.",
	"HERRING": "Work boat, six cells, titanium. Drill on the bow, cargo rack, and a moon pool to swim out of. Good to about 110 m.",
}
static var _plans := {}

## A yard boat, or one of the player's own designs.
static func exists(id: String) -> bool: return NAMES.has(id) or Sets.kept().has(id)
static func _door() -> String: return "door_ti" if Registry.panels.has("door_ti") else "door"

## {cells, lo, hi, parts: [[kind, ...]], cost}
static func plan(id: String) -> Dictionary:
	if not _plans.has(id): _plans[id] = _finish_plan(_minnow() if id == "MINNOW" else _herring()) if NAMES.has(id) else Sets.kept_plan(id)
	return _plans[id]
## Own designs come from files that may have changed.
static func forget(id: String) -> void: if not NAMES.has(id): _plans.erase(id)
static func cost(id: String) -> Dictionary: return plan(id).cost

# ---- places
static func _wall(p: Vector3, n: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), p)
static func _floor(p: Vector3, turns := 0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turns * PI * 0.5), p)
## Facing straight up from the roof.
static func _roof(p: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), p)

static func _shell(p: Dictionary, plate: String, special: Dictionary) -> void:
	var cells: Array = p.cells; var later := []
	for d in [Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1), Vector3i(0, 1, 0)]:
		for c: Vector3i in cells:
			var k := Structure.face_key(c, d)
			if cells.has(c + d) and not special.has(k) or p.seen.has(k): continue
			p.seen[k] = true; var type: String = special.get(k, plate)
			(p.parts if type == plate else later).append(["panel", k, type])
	p.parts.append_array(later)

static func _dev(p: Dictionary, name_: String, id: String, xf: Transform3D, settings := {}) -> void:
	p.parts.append(["device", name_, id, xf, settings]); p.at[name_] = [id, xf]

## Shortest tree over the given ports. An end is "name" (first port of that type) or "name:port".
static func _wire(p: Dictionary, type: String, tier: int, ends: Array) -> void:
	var pts := []
	for e: String in ends:
		var n := e.get_slice(":", 0); var a: Array = p.at[n]; var ports: Array = Registry.device(a[0]).ports; var i := -1
		if e.contains(":"): i = int(e.get_slice(":", 1))
		else:
			for j in ports.size(): if i < 0 and ports[j].type == type: i = j
		pts.append([n, i, (a[1] as Transform3D) * (ports[i].pos as Vector3)])
	var done := [pts[0]]; pts.remove_at(0)
	while not pts.is_empty():
		var best := INF; var from: Array = []; var to := 0
		for a: Array in done: for j in pts.size():
			var d := _far(a[2], pts[j][2])
			if d < best: best = d; from = a; to = j
		var b: Array = pts[to]; p.parts.append(["line", type, tier, from[0], from[1], b[0], b[1], best]); done.append(b); pts.remove_at(to)
static func _far(a: Vector3, b: Vector3) -> float: var d := (a - b).abs(); return d.x + d.y + d.z

static func _finish_plan(p: Dictionary) -> Dictionary:
	var c := {}
	for e: Array in p.parts:
		var add: Dictionary = Registry.panel(e[2]).cost if e[0] == "panel" else (Assembly.full_cost(e[2]) if e[0] == "device" else Art.cost(e[1], e[2], e[7] * 1.15 + 0.3))
		for id: String in add: c[id] = int(c.get(id, 0)) + int(add[id])
	p.cost = c
	p.erase("seen"); p.erase("at")
	return p

# ------------------------------------------------------------------------------------------------- the boats
static func _minnow() -> Dictionary:
	var a := Vector3i(0, 0, 0); var b := Vector3i(0, 0, 1); var p := {"cells": [a, b], "parts": [], "seen": {}, "at": {}, "lo": Vector3(-1.1, -0.35, -0.5), "hi": Vector3(3.6, 3.7, 5.7), "rooms": {a: "Cabin"}}
	_shell(p, "hull", {Structure.face_key(a, Vector3i(0, 0, -1)): "window", Structure.face_key(a, Vector3i(1, 0, 0)): "window", Structure.face_key(a, Vector3i(-1, 0, 0)): "window",
		Structure.face_key(b, Vector3i(0, 0, 1)): "door", Structure.face_key(b, Vector3i(0, -1, 0)): "hatch"})
	for s: float in [-1.0, 1.0]:                       # a pod low on each side: tank and thruster bolted flange to flange
		var x := 1.25 + s * 1.84; var n := "port" if s < 0.0 else "starboard"
		_dev(p, "tank_" + n, "ballast_tank", _wall(Vector3(x, 0.45, 3.58), Vector3.FORWARD))
		_dev(p, "drive_" + n, "thruster", _wall(Vector3(x, 0.45, 3.62), Vector3.BACK))
	_dev(p, "lift", "thruster", _roof(Vector3(1.25, 2.5 + H, 1.35)))
	_dev(p, "air", "tank_gas", Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(1.25, 2.5 + H, 4.6)))
	_dev(p, "collar", "dock_collar", _wall(Vector3(1.25, 1.25, 5.0 + H), Vector3.BACK))
	for x: float in [0.42, 2.08]: _dev(p, "lamp_%d" % int(x * 10), "sub_lamp", _wall(Vector3(x, 2.5 - 0.27, -H), Vector3.FORWARD))
	_dev(p, "helm", "helm", _floor(Vector3(1.25, H, 0.68)))
	_dev(p, "battery_a", "battery_small", _floor(Vector3(0.46, H, 2.98), 1), {"charge": 0.7})
	_dev(p, "battery_b", "battery_small", _floor(Vector3(0.46, H, 3.86), 1), {"charge": 0.7})
	_dev(p, "locker", "locker", _floor(Vector3(2.5 - H - 0.26, H, 3.02), 3))
	_dev(p, "scrubber", "scrubber_lime", _wall(Vector3(H, 1.6, 3.0), Vector3.RIGHT), {"load": 1})
	_dev(p, "vent", "room_vent", _wall(Vector3(H, 1.75, 3.95), Vector3.RIGHT), {"mode": "Hold oxygen", "o2_target": 21.0})
	_dev(p, "monitor", "wall_monitor", _wall(Vector3(2.5 - H, 1.6, 3.85), Vector3.LEFT))
	_dev(p, "crank", "crank", _wall(Vector3(2.5 - H, 0.95, 4.2), Vector3.LEFT))
	_dev(p, "light", "light_ceiling", Transform3D(Basis.IDENTITY, Vector3(1.25, 2.5 - H, 3.2)), {"brightness": 70.0})
	_wire(p, "power", 1, ["battery_a", "battery_b", "helm", "scrubber", "vent", "monitor", "crank", "light", "lift", "tank_port", "tank_starboard", "drive_port", "drive_starboard", "lamp_4", "lamp_20", "collar"])
	_wire(p, "gas", 0, ["air", "vent", "tank_port", "tank_starboard"])
	return p

static func _herring() -> Dictionary:
	var cells := []
	for z in 3: for x in 2: cells.append(Vector3i(x, 0, z))
	var wet := Vector3i(1, 0, 2); var aft := Vector3i(0, 0, 2); var mid := Vector3i(1, 0, 1); var glass := {}
	var p := {"cells": cells, "parts": [], "seen": {}, "at": {}, "lo": Vector3(-1.2, -0.5, -2.0), "hi": Vector3(6.2, 3.7, 9.6), "rooms": {Vector3i.ZERO: "Cabin", wet: "Wet room"}}
	for x in 2:
		glass[Structure.face_key(Vector3i(x, 0, 0), Vector3i(0, 0, -1))] = "window_ti"
		glass[Structure.face_key(Vector3i(x, 0, 0), Vector3i(1 if x == 1 else -1, 0, 0))] = "window_ti"
	glass[Structure.face_key(aft, Vector3i(-1, 0, 0))] = _door(); glass[Structure.face_key(wet, Vector3i(0, -1, 0))] = "moonpool"
	glass[Structure.face_key(mid, Vector3i(0, 0, 1))] = _door(); glass[Structure.face_key(aft, Vector3i(1, 0, 0))] = "hull_ti"
	_shell(p, "hull_ti", glass)
	for s: float in [-1.0, 1.0]:
		var x := 2.5 + s * 3.09; var n := "port" if s < 0.0 else "starboard"
		_dev(p, "tank_a_" + n, "ballast_tank", _wall(Vector3(x, 0.45, 2.78), Vector3.FORWARD)); _dev(p, "tank_b_" + n, "ballast_tank", _wall(Vector3(x, 0.45, 2.82), Vector3.BACK))
		_dev(p, "drive_" + n, "thruster", _wall(Vector3(2.5 + s * 1.85, 1.25, 7.5 + H), Vector3.BACK))
		_dev(p, "air_" + n, "tank_gas", Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(2.5 + s * 0.8, 2.5 + H, 4.9)))
		_dev(p, "lamp_" + n, "sub_lamp", _wall(Vector3(2.5 + s * 2.1, 2.23, -H), Vector3.FORWARD))
	_dev(p, "drive", "thruster_large", _wall(Vector3(2.5, 1.25, 7.5 + H), Vector3.BACK))
	_dev(p, "lift_bow", "thruster", _roof(Vector3(2.5, 2.5 + H, 1.2))); _dev(p, "lift_stern", "thruster", _roof(Vector3(2.5, 2.5 + H, 6.3)))
	_dev(p, "drill", "drill_arm", _wall(Vector3(2.5, 0.42, -H), Vector3.FORWARD))
	_dev(p, "lamp_drill", "sub_lamp", _wall(Vector3(2.5, 2.23, -H), Vector3.FORWARD))
	_dev(p, "collar", "dock_collar", _wall(Vector3(-H, 1.25, 6.25), Vector3.LEFT))
	_dev(p, "helm", "helm", _floor(Vector3(1.25, H, 0.68))); _dev(p, "sonar", "sonar_station", _floor(Vector3(3.75, H, 0.62)))
	_dev(p, "battery_a", "battery_bank", _floor(Vector3(H + 0.5, H, 3.75), 1), {"charge": 0.7})
	_dev(p, "battery_b", "battery_bank", _floor(Vector3(2.5 - H - 0.5, H, 6.18), 3), {"charge": 0.7})
	_dev(p, "rack", "locker_large", _floor(Vector3(5.0 - H - 0.41, H, 3.66), 3))
	_dev(p, "bilge", "bilge_pump", _floor(Vector3(0.52, H, 5.0)))
	_dev(p, "scrubber", "scrubber_lime", _wall(Vector3(0.6, 1.55, 7.5 - H), Vector3.FORWARD), {"load": 1})
	_dev(p, "vent", "room_vent", _wall(Vector3(1.4, 1.75, 7.5 - H), Vector3.FORWARD), {"mode": "Hold oxygen", "o2_target": 21.0})
	_dev(p, "crank", "crank", _wall(Vector3(1.4, 0.95, 7.5 - H), Vector3.FORWARD))
	_dev(p, "monitor", "wall_monitor", _wall(Vector3(2.88, 1.6, 5.0 - H), Vector3.FORWARD)); _dev(p, "monitor_wet", "wall_monitor", _wall(Vector3(2.5 + H, 1.6, 6.25), Vector3.RIGHT))
	_dev(p, "light_bow", "light_ceiling", Transform3D(Basis.IDENTITY, Vector3(2.5, 2.5 - H, 1.9)), {"brightness": 60.0}); _dev(p, "light_mid", "light_ceiling", Transform3D(Basis.IDENTITY, Vector3(2.5, 2.5 - H, 4.2)), {"brightness": 80.0})
	_dev(p, "light_aft", "light_ceiling", Transform3D(Basis.IDENTITY, Vector3(1.25, 2.5 - H, 6.25)), {"brightness": 60.0}); _dev(p, "light_wet", "light_ceiling", Transform3D(Basis.IDENTITY, Vector3(3.75, 2.5 - H, 6.25)), {"brightness": 80.0})
	_wire(p, "power", 1, ["battery_a", "battery_b", "helm", "sonar", "scrubber", "vent", "bilge", "crank", "monitor", "monitor_wet", "light_bow", "light_mid", "light_aft", "light_wet", "collar", "drive", "drive_port", "drive_starboard", "lift_bow", "lift_stern", "drill",
		"lamp_port", "lamp_starboard", "lamp_drill", "tank_a_port", "tank_b_port", "tank_a_starboard", "tank_b_starboard"])
	_wire(p, "gas", 0, ["air_port", "air_starboard", "vent", "tank_a_port", "tank_b_port", "tank_a_starboard", "tank_b_starboard"])
	return p

# ------------------------------------------------------------------------------------------------- putting it together
## Adds part `i` of the plan. `made` maps the names of machines to their uids and is kept by the caller.
static func add_part(s: Structure, id: String, i: int, made: Dictionary) -> void:
	var e: Array = plan(id).parts[i]
	match e[0]:
		"panel": s.set_panel(e[1], e[2])
		"device":
			var d := s.add_device(e[2], e[3]); made[e[1]] = d.uid
			for k: String in e[4]:
				var v: Variant = e[4][k]
				if k == "charge": d.state.charge = d.battery_capacity() * float(v)
				elif k == "load": d.inventory().add("soda_lime", 1)
				else: d.set_control(k, v)
		"line": _run(s, e, made)

static func _run(s: Structure, e: Array, made: Dictionary) -> void:
	var a: Device = s.devices.get(made.get(e[3], 0)); var b: Device = s.devices.get(made.get(e[5], 0))
	if a == null or b == null: return                       # somebody took it off while the yard was at work
	var pa := s.port_local(a, e[4]); var pb := s.port_local(b, e[6])
	var pts: PackedVector3Array = Router.new().route(s, pa, s.port_dir(a, e[4]), pb, s.port_dir(b, e[6]), Art.radius(e[1], e[2]))
	if pts.size() < 2: pts = PackedVector3Array([pa, pb])
	s.add_line(e[1], e[2], {"dev": a.uid, "port": e[4]}, {"dev": b.uid, "port": e[6]}, pts)

## Pumps the rooms dry and fills them with breathable gas at the pressure of the sea outside; charges the air tanks.
static func fit_out(s: Structure, id: String) -> void:
	s.rebuild_compartments(); s.rebuild_nets()
	for c in s.compartments:
		var sea := Ocean.pressure((s.xform * Vector3(0, c.y_min * Defs.CELL, 0)).y); var o2 := clampf(30.0 / sea, 0.05, 0.3)
		c.water = 0.0; c.temp = 292.0; c.mix = GasMix.at_pressure([o2, 1.0 - o2], sea, c.volume, 292.0)
		for at: Vector3i in plan(id).get("rooms", {}): if c.cells.has(at): c.name = plan(id).rooms[at]
	for n in s.nets:
		if n.type == Defs.NET_GAS and n.volume > 1.0: n.mix = GasMix.air(5200.0, n.volume, 285.0)
	s.compartments_changed.emit()

## Everything at once, for tests and creative use.
static func build(s: Structure, id: String) -> Dictionary:
	var made := {}
	for i in plan(id).parts.size(): add_part(s, id, i, made)
	fit_out(s, id)
	return made
