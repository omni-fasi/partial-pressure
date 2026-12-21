extends RefCounted
## Builds a big expanded base into a structure for performance and save tests: 10 x 6 x 2 cells cut into 2 x 2 rooms (about 330 plates,
## 30 rooms), windows on the outside, doors between rooms, one hatch per room pair, and ten machine rooms of four machines each
## (40 machines) wired to their own battery. Rooms are drained and filled with air at the pressure of the sea outside.
const V := preload("res://build/structure_view.gd")
const Router := preload("res://build/line_router.gd")
const LO := Vector3i(4, 1, -3)
const SIZE := Vector3i(10, 2, 6)
const EXTRA: Array[String] = ["locker", "fabricator", "smelter", "electrolyzer", "tank_gas", "wall_monitor", "room_vent", "bottle_filler", "gas_pump", "heater"]

static func room_of(c: Vector3i) -> Vector3i: return Vector3i((c.x - LO.x) / 2, c.y, (c.z - LO.z) / 2)
static func inside(c: Vector3i) -> bool:
	var q := c - LO
	return q.x >= 0 and q.y >= 0 and q.z >= 0 and q.x < SIZE.x and q.y < SIZE.y and q.z < SIZE.z

## Returns {plates, devices, lines} counts.
static func build(s: Structure) -> Dictionary:
	var done := {}
	for x in SIZE.x: for y in SIZE.y: for z in SIZE.z:
		var c := LO + Vector3i(x, y, z)
		for d in Structure.DIRS:
			var k := Structure.face_key(c, d)
			if done.has(k): continue
			var n := c + d
			var type := ""
			if not inside(n):
				type = "window" if d.y == 0 and (c.x + c.z) % 5 == 0 else "hull"
			elif room_of(n) != room_of(c):
				if d.y != 0: type = "hatch" if (c.x - LO.x) % 2 == 0 and (c.z - LO.z) % 2 == 0 else "hull"
				else: type = "door" if ((c.x + c.z) % 2 == 0) else "hull"
			if type == "": continue
			done[k] = true
			if s.panels.has(k): continue
			s.set_panel(k, type)
	s.rebuild_compartments()
	for room in s.compartments:
		if not inside(room.cells[0]): continue
		var kpa := Ocean.pressure(s.to_world(Vector3(0, room.y_min * Defs.CELL, 0)).y)
		room.water = 0.0; room.temp = 292.0
		room.mix = GasMix.at_pressure([0.21, 0.79, 0.0, 0.0, 0.0], kpa, room.gas_volume(), 292.0)
	var made := 0; var wired := 0
	for i in 10:
		var c0 := LO + Vector3i((i % 5) * 2, i / 5, 0); var c1 := c0 + Vector3i(1, 0, 0)
		var bat := _dev(s, "battery_small", Structure.face_key(c0, Vector3i.DOWN), 1, -0.6, 0.9)
		var lamp := _dev(s, "light_ceiling", Structure.face_key(c0, Vector3i.UP), -1, 0.0, 0.0)
		var scrub := _dev(s, "scrubber_lime", Structure.face_key(c0, Vector3i(0, 0, -1)), 1, 0.3, 0.0)
		var id := EXTRA[i]; var def := Registry.device(id); var other: Device
		if def.get("mount", "floor") == "wall": other = _dev(s, id, Structure.face_key(c1, Vector3i(0, 0, -1)), 1, 0.0, 0.0)
		else: other = _dev(s, id, Structure.face_key(c1, Vector3i.DOWN), 1, 0.0, 0.2)
		if bat: bat.state.charge = 3.0e6
		for d: Device in [bat, lamp, scrub, other]:
			if d: made += 1
		for d: Device in [lamp, scrub, other]:
			if bat == null or d == null: continue
			for p in d.ports().size():
				if d.port_type(p) == Defs.NET_POWER: _link(s, "power", bat, 0, d, p); wired += 1; break
	s.rebuild_nets()
	return {"plates": done.size(), "devices": made, "lines": wired}

static func _dev(s: Structure, id: String, key: Vector4i, side: int, u: float, v: float, turns := 0) -> Device:
	if Registry.device(id).is_empty(): return null
	return s.add_device(id, V.mount(key, side, u, v, turns))
static func _link(s: Structure, type: String, a: Device, ap: int, b: Device, bp: int) -> void:
	var pts := Router.new().route(s, s.port_local(a, ap), s.port_dir(a, ap), s.port_local(b, bp), s.port_dir(b, bp), 0.04)
	if pts.size() < 2: pts = PackedVector3Array([s.port_local(a, ap), s.port_local(b, bp)])
	s.add_line(type, 0, {"dev": a.uid, "port": ap}, {"dev": b.uid, "port": bp}, pts)
