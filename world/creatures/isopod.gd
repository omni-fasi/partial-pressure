extends Creature
## Giant isopod. Walks the trench floor on fourteen legs looking for whatever died. Raw fish left on the bottom brings them in from
## twenty metres; they crowd round it and pick at it. Someone close makes it stop and raise its feelers. Not food, not a danger.
const SMELL := 22.0
var _yaw := randf() * TAU
var _yaw_to := 0.0
var _t := 0.0
var _alarm := 0.0
var _bait := Vector3.INF
var _smell_t := randf() * 3.0
var _feed := 0.0
var _up := Vector3.UP
var _size := 1.0

func ready_() -> void:
	_size = randf_range(0.85, 1.2); view.scale = Vector3.ONE * _size; _yaw_to = _yaw; global_position = _ground(global_position)
func _body() -> void:
	shape = CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(0.30, 0.12, 0.42); shape.shape = b; shape.position.y = 0.06; add_child(shape)

func _ground(p: Vector3) -> Vector3: return Vector3(p.x, WorldGen.height(p.x, p.z) - 0.005, p.z)

func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.0); _t -= dt; _smell_t -= dt; _feed = maxf(0.0, _feed - dt)
	if dead:
		_dead_t += dt
		if _dead_t > 2.0: leaving = true
		pose(dt); return
	var d: Node3D = fauna.diver(); var near := d != null and d.global_position.distance_to(global_position) < 1.6
	_alarm = move_toward(_alarm, 1.0 if near else 0.0, dt * 2.0)
	if _smell_t <= 0.0: _smell_t = 3.0; _bait = _smell()
	var p := global_position
	if near: want_speed = 0.0
	elif _bait != Vector3.INF:
		var to := _bait - p; to.y = 0.0
		if to.length() < 0.45: want_speed = 0.0; _feed = 1.0                       # picking at it
		else: _yaw_to = atan2(-to.x, -to.z); want_speed = 0.22
	elif _t <= 0.0:
		_t = randf_range(2.0, 7.0); want_speed = 0.0 if randf() < 0.35 else randf_range(0.08, 0.18); _yaw_to = _yaw + randf_range(-1.1, 1.1)
	_yaw = lerp_angle(_yaw, _yaw_to, minf(1.0, dt * 1.2)); speed = move_toward(speed, want_speed, dt * 0.6)
	var ahead := Vector3(-sin(_yaw), 0, -cos(_yaw)); p += ahead * speed * dt
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.3; _up = WorldGen.normal(p.x, p.z)
		var off: Vector3 = fauna.away_from_hulls(p + Vector3.UP * 0.3, 0.8)
		if off != Vector3.ZERO or _up.y < 0.6: _yaw_to = _yaw + PI * 0.7; _t = 3.0
	p = _ground(p)
	var b := Basis(Quaternion(Vector3.UP, global_basis.y.normalized().lerp(_up, minf(1.0, dt * 4.0)).normalized())) * Basis(Vector3.UP, _yaw)
	global_transform = Transform3D(b.orthonormalized(), p); fwd = ahead; phase += dt * (speed * 32.0 / _size + _feed * 2.0); pose(dt)

## Nearest raw fish lying on the bottom within smelling distance, else INF.
func _smell() -> Vector3:
	var best := Vector3.INF; var bd := SMELL * SMELL; var p := global_position
	for n in get_tree().get_nodes_in_group("item_drop"):
		if not n is Node3D or n.get("item") != "raw_fish": continue
		var q: Vector3 = (n as Node3D).global_position; var dd := q.distance_squared_to(p)
		if dd < bd and absf(q.y - p.y) < 4.0: bd = dd; best = q
	return best

func pose(_dt: float) -> void:
	view.set_instance_shader_parameter(&"motion", Vector4(phase, clampf(speed * 0.28, 0.0, 0.05) + _feed * 0.01, _alarm, 0)); view.set_instance_shader_parameter(&"show", Vector4(fade, 1, 0, 0))
func on_hurt(_d: float, _from: Node) -> void: _alarm = 1.0; want_speed = 0.0; _t = 4.0
func move(_dt: float) -> void: pass
