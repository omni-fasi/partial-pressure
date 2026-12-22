class_name ToolAim
extends RefCounted
## What a repair or survey tool is pointing at. Works from the building grid itself, so a hole where a panel used to be
## can still be aimed at and welded shut.

## {} or {kind: "device"|"line"|"panel", structure, device | line | key + panel, point: world, distance}
static func find(player: Player, reach: float) -> Dictionary:
	var from := player.eye_pos(); var dir := player.look_dir(); var h := player.interactor.hit; var solid := player.interactor.distance
	if solid <= reach:
		var d := device_of(h.collider)
		if d and d.structure: return {"kind": "device", "structure": d.structure, "device": d, "point": h.position, "distance": solid}
	var best := {}
	for s: Structure in Sim.structures.values():
		var a := s.to_local(from); var b := s.to_local(from + dir * reach)
		var l := _broken_line(s, a, (b - a).normalized(), reach)
		if not l.is_empty() and (best.is_empty() or l.distance < best.distance): best = l; continue
		var p := _panel(s, a, b, reach)
		if not p.is_empty() and p.distance < solid + 0.45 and (best.is_empty() or p.distance < best.distance): best = p
	return best

## The big machine the hands can work on: the one under the crosshair, else a frame close beside it that nothing hides. Null if none.
const NEAR := 0.32
static var _ball: SphereShape3D
static func machine(player: Player, reach: float) -> Device:
	var h := player.interactor.hit; var solid := player.interactor.distance
	if solid <= reach and not h.is_empty():
		var d := device_of(h.collider)
		if d: return d if _there(d) else null
	var from := player.eye_pos(); var dir := player.look_dir(); var go := minf(reach, solid - NEAR) - NEAR
	if go <= 0.0: return null
	if _ball == null: _ball = SphereShape3D.new(); _ball.radius = NEAR
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = Defs.L_DEVICE; q.transform = Transform3D(Basis.IDENTITY, from + dir * NEAR); q.motion = dir * go
	var space := player.get_world_3d().direct_space_state; var f := space.cast_motion(q)
	if f[1] >= 1.0: return null
	q.transform.origin += dir * (go * f[1] + 0.02); q.motion = Vector3.ZERO
	for r in space.intersect_shape(q, 4):
		var d := device_of(r.collider)
		if d and not d.finished() and _there(d): return d
	return null
## The tide moves a diver: work once begun goes on while the view stays roughly on the machine.
static func still_at(player: Player, d: Device, reach: float) -> bool:
	if d == null or not _there(d): return false
	var xf := (d.structure.xform * d.xform).affine_inverse(); var s: Vector3 = d.def.get("size", Vector3.ONE); var from := player.eye_pos()
	return AABB(Assembly.middle(d.def) - s * 0.5, s).grow(0.45).intersects_segment(xf * from, xf * (from + player.look_dir() * reach)) != null
static func _there(d: Device) -> bool: return Assembly.is_assembly(d.def_id) and d.structure != null and d.structure.devices.has(d.uid)

static func device_of(n: Variant) -> Device:
	var k := n as Node
	while k:
		if "device" in k and k.get("device") is Device: return k.get("device")
		k = k.get_parent()
	return null

static func _broken_line(s: Structure, a: Vector3, dir: Vector3, reach: float) -> Dictionary:
	for l: Line in s.lines.values():
		if not l.broken: continue
		for i in range(1, l.points.size()):
			var c := Geometry3D.get_closest_points_between_segments(a, a + dir * reach, l.points[i - 1], l.points[i])
			if c[0].distance_to(c[1]) < 0.28: return {"kind": "line", "structure": s, "line": l, "point": s.to_world(c[1]), "distance": a.distance_to(c[1])}
	return {}

## First panel the segment crosses; open frames and gratings are looked through unless damaged.
static func _panel(s: Structure, a: Vector3, b: Vector3, reach: float) -> Dictionary:
	if s.panels.is_empty(): return {}
	var hits: Array = []
	for ax in 3:
		var lo := minf(a[ax], b[ax]) / Defs.CELL; var hi := maxf(a[ax], b[ax]) / Defs.CELL
		for i in range(ceili(lo), floori(hi) + 1):
			var t := (i * Defs.CELL - a[ax]) / (b[ax] - a[ax]) if absf(b[ax] - a[ax]) > 1e-6 else 2.0
			if t < 0.0 or t > 1.0: continue
			var p := a.lerp(b, t); var c := Structure.cell_of(p); c[ax] = i - 1
			var k := Vector4i(c.x, c.y, c.z, ax)
			if s.panels.has(k): hits.append([t, k, p])
	hits.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for e: Array in hits:
		var p: Panel3 = s.panels[e[1]]
		if p.hp >= 1.0 and not p.seals(): continue
		return {"kind": "panel", "structure": s, "key": e[1], "panel": p, "point": s.to_world(e[2]), "distance": float(e[0]) * reach}
	return {}
