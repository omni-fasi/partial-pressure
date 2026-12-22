extends Creature
## Den octopus. Lives on the floor of a room in Haldane, in a corner it has chosen. Watches whoever comes in, goes pale and flat
## when they come close, and jets off to the far side of the room if they reach for it. Harmless. The arms are drawn by
## art/shaders/fish_octopus.gdshader; this script only says where it sits and what mood it is in.
const WARY := 3.6
const BOLT := 1.5
var st: Structure
var room: Compartment
var _seat := Vector3.ZERO
var _yaw := randf() * TAU
var _mood := Vector4.ZERO                      ## pale, dark, flat, jet
var _curl := 0.0
var _jet := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _rest := 0.0
var _seed := randf()

func ready_() -> void: _seat = _floor(global_position); global_position = _seat; fwd = Vector3(sin(_yaw), 0, cos(_yaw))
func _body() -> void:
	shape = CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = 0.16; shape.shape = s; shape.position = Vector3(0, 0.09, 0.04); add_child(shape)

## Gives it a room: it sits on the floor of the cell it is in (or the room's first cell), in a corner.
func settle(s: Structure, c: Compartment) -> void:
	st = s; room = c; var cell := Structure.cell_of(s.to_local(global_position))
	if not c.cells.has(cell): cell = c.cells[0]
	_seat = _corner(cell); global_position = _seat

func _corner(cell: Vector3i) -> Vector3:
	var floor_cell := cell
	while room.cells.has(floor_cell - Vector3i(0, 1, 0)): floor_cell -= Vector3i(0, 1, 0)
	var local := Structure.cell_center(floor_cell) + Vector3(randf_range(-0.6, 0.6), -Defs.CELL * 0.5 + 0.12, randf_range(-0.6, 0.6))
	return st.to_world(local)

func _floor(p: Vector3) -> Vector3:
	if st: return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 3.0, Defs.L_TERRAIN | Defs.L_STRUCTURE)
	var h := get_world_3d().direct_space_state.intersect_ray(q) if is_inside_tree() else {}
	if not h.is_empty(): return (h.position as Vector3) + Vector3.UP * 0.02
	return Vector3(p.x, maxf(p.y - 3.0, WorldGen.height(p.x, p.z)) + 0.02, p.z)

func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.0); phase += dt
	if dead:
		_dead_t += dt; _mood = _mood.lerp(Vector4(1.0, 0.0, 1.0, 0.0), minf(1.0, dt)); if _dead_t > 3.0: leaving = true
		pose(dt); return
	if room and room.water < room.volume * 0.6: leaving = true
	var d := prey(); var r := INF; var quick := false
	if d:
		r = d.global_position.distance_to(_seat + Vector3.UP * 0.2); quick = "velocity" in d and (d.velocity as Vector3).length() > 1.6
	if _jet >= 0.0:
		_jet += dt; var k := clampf(_jet / 1.1, 0.0, 1.0); var e := 1.0 - pow(1.0 - k, 3.0)
		global_position = _from.lerp(_to, e) + Vector3.UP * sin(k * PI) * 0.35; _mood = _mood.lerp(Vector4(0.9, 0.0, 0.0, 1.0 - k * k), minf(1.0, dt * 8.0))
		if k >= 1.0: _jet = -1.0; _seat = _to; _rest = 4.0
	else:
		_rest = maxf(0.0, _rest - dt)
		var wary := smoothstep(WARY, BOLT + 0.4, r) if d else 0.0
		_mood = _mood.lerp(Vector4(wary * 0.85 + 0.1 * maxf(0.0, sin(phase * 0.21 + _seed * 9.0)), maxf(0.0, sin(phase * 0.13 + _seed * 5.0)) * 0.35 * (1.0 - wary), wary, 0.0), minf(1.0, dt * 2.0))
		_curl = move_toward(_curl, wary, dt * 1.5)
		if d and (r < BOLT or (quick and r < WARY)) and _rest <= 0.0: _bolt(d.global_position)
		if d and r < 7.0:                                                             # it watches you
			var to := d.global_position - global_position; var want := atan2(to.x, to.z) + PI
			_yaw = lerp_angle(_yaw, want, minf(1.0, dt * 0.8))
		global_position = _seat
	global_basis = Basis(Vector3.UP, _yaw); fwd = -global_basis.z; pose(dt)

## Off to the far side of its room (or a few metres away in the open), arms swept back.
func _bolt(from: Vector3) -> void:
	_from = global_position; var best := _from; var bd := -1.0
	if room:
		for i in 8:
			var c: Vector3i = room.cells[randi() % room.cells.size()]; var p := _corner(c); var d := p.distance_to(from)
			if d > bd: bd = d; best = p
	else:
		var away := (_from - from); away.y = 0.0; best = _floor(_from + away.normalized() * 3.5)
	_to = best; _jet = 0.0; _yaw = atan2(_to.x - _from.x, _to.z - _from.z)          # the body leads, arms trail (it faces -Z: head first is backwards)
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("silt", _from + Vector3.UP * 0.1, Vector3.UP, 0.6)
	Sfx.play("splash", _from, -18.0, 0.6)

func pose(_dt: float) -> void:
	view.set_instance_shader_parameter(&"mood", _mood)
	view.set_instance_shader_parameter(&"show", Vector4(fade, 1.0, _seed, _curl))

func on_hurt(_d: float, from: Node) -> void: _bolt(from.global_position if from is Node3D else global_position + fwd)
func move(_dt: float) -> void: pass

func interact_info(_player: Node) -> Dictionary:
	if dead: return {}
	return {"title": info.name, "lines": ["It will not be held."], "actions": [{"action": "interact", "text": "Reach for it"}]}
func interact(player: Node, action: String) -> void:
	if action == "interact" and not dead: _bolt(player.global_position)
