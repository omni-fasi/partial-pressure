extends "res://world/creatures/fish.gd"
## A fish that lives in a flooded room: the groupers of Haldane. It keeps to the cells of its room, hangs still a lot, and comes to
## look at a lamp in its doorway. Frightened, it backs into a corner of the same room. If the room is pumped dry it goes.
## Without a room (`settle` never called) it is an ordinary fish.
var st: Structure
var room: Compartment
var _cells: Array[Vector3i] = []
var _keep := {}                                ## cell -> true, for quick tests

func settle(s: Structure, c: Compartment) -> void:
	st = s; room = c; _cells = c.cells.duplicate(); _keep.clear()
	for k in _cells: _keep[k] = true
	_home = global_position; clearance = 0.0

var _check_t := 0.0
func think(dt: float) -> void:
	_check_t -= dt
	if room and _check_t <= 0.0:
		_check_t = 2.0
		if not st.compartments.has(room):                                            # the rooms were rebuilt: find ours again
			var c: Compartment = st.cell_comp.get(_cell_of(global_position))
			if c: settle(st, c)
		if room.water < room.volume * 0.6: leaving = true                          # no water, no fish
	super.think(dt)

func _choose(calm: float) -> void:
	if room == null: super._choose(calm); return
	accel = 1.6; turn = 1.8; _rest = randf() < 0.5; _goal_t = randf_range(3.0, 9.0)
	if _rest: want_speed = calm * 0.06; return
	var goal := st.to_world(Structure.cell_center(_cells[randi() % _cells.size()]) + Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.4), randf_range(-0.7, 0.7)))
	var eye: Node3D = fauna.diver()
	if eye and eye.get("lamp_on") and dist < 9.0 and randf() < 0.55 and _keep.has(_cell_of(eye.global_position + Vector3.UP * 0.8)):
		goal = eye.global_position + Vector3.UP * 0.8 + (global_position - eye.global_position).normalized() * 1.8          # comes to look
	if not _keep.has(_cell_of(goal)): goal = st.to_world(Structure.cell_center(_cells[0]))
	want_dir = (goal - global_position).normalized(); want_speed = calm * randf_range(0.5, 0.9)

func _cell_of(p: Vector3) -> Vector3i: return Structure.cell_of(st.to_local(p))

## Turns and swims like any fish, but the walls of its room are the walls of its world.
func move(dt: float) -> void:
	if room == null: super.move(dt); return
	var d := want_dir if want_dir.length_squared() > 1e-4 else fwd
	d = d.normalized(); d.y = clampf(d.y, -0.5, 0.5); d = d.normalized()
	var ang := fwd.angle_to(d); var before := fwd
	if ang > 0.001: fwd = fwd.slerp(d if ang < 3.0 else (d + fwd.cross(Vector3.UP) * 0.3).normalized(), minf(1.0, turn * dt / ang)).normalized()
	var yaw := wrapf(atan2(-fwd.x, -fwd.z) - atan2(-before.x, -before.z), -PI, PI) / maxf(dt, 0.0001)
	bend = lerpf(bend, clampf(-yaw * 0.42, -0.75, 0.75), minf(1.0, dt * 5.0)); _roll = lerpf(_roll, clampf(yaw * 0.2, -0.4, 0.4), minf(1.0, dt * 3.0))
	speed = move_toward(speed, want_speed, accel * dt)
	var p := global_position + fwd * speed * dt; var ahead := p + fwd * 0.75
	if not _keep.has(_cell_of(ahead)) or not _inner(ahead):                      # a wall ahead: stop and turn back into the room
		speed *= 0.5; want_dir = (st.to_world(Structure.cell_center(_nearest_cell(global_position))) - global_position + Vector3(randf() - 0.5, 0, randf() - 0.5)).normalized(); _goal_t = minf(_goal_t, 1.0)
		if not _keep.has(_cell_of(p)): p = global_position
	global_transform = Transform3D(_facing(), p)

## Keeps the body a little off floor, roof and walls of its cell.
func _inner(p: Vector3) -> bool:
	var l := st.to_local(p); var c := Structure.cell_of(l); var q := l - Vector3(c) * Defs.CELL; var m := 0.35
	for a in 3:
		var o := Vector3i.ZERO; o[a] = 1
		if q[a] < m and not _keep.has(c - o): return false
		if q[a] > Defs.CELL - m and not _keep.has(c + o): return false
	return true

func _nearest_cell(p: Vector3) -> Vector3i:
	var l := st.to_local(p); var best := _cells[0]; var bd := INF
	for c in _cells:
		var d := l.distance_squared_to(Structure.cell_center(c))
		if d < bd: bd = d; best = c
	return best

func interact_info(_player: Node) -> Dictionary:
	if dead: return {}
	return {"title": info.name, "lines": ["Too big to grab. A spear would do it."], "actions": []}
func interact(_player: Node, _action: String) -> void: pass
