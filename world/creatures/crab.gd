extends Creature
## Crabs walk sideways, stop to think, and put their claws up when someone leans in.
## In a cave (`home` = the chamber, given by cave_life.gd) the floor is found with a ray instead of the seabed map, and the crab
## turns back before it walks out of its chamber.
var home := {}
var _floor_y := NAN
var _side := 1.0
var _t := 0.0
var _alarm := 0.0
var _yaw := randf() * TAU
var _yaw_to := 0.0
var _size := 1.0
func ready_() -> void: _size = randf_range(0.8, 1.35) * float(info.get("size", 1.0)); _yaw_to = _yaw; view.scale = Vector3.ONE * _size
func _body() -> void:
	shape = CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(0.52, 0.16, 0.34); shape.shape = b; shape.position.y = 0.09; add_child(shape)
func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.0); _t -= dt
	if dead:
		_dead_t += dt
		if _dead_t > 2.0: leaving = true
	else:
		var d: Node3D = fauna.diver(); var near := d != null and d.global_position.distance_to(global_position) < 2.3
		_alarm = move_toward(_alarm, 1.0 if near else 0.0, dt * 3.0)
		if near:
			var to := d.global_position - global_position; _yaw_to = atan2(-to.x, -to.z); want_speed = 0.0
			if "velocity" in d and d.velocity.length() > 1.6: _run(to)
		elif _t <= 0.0:
			_t = randf_range(1.5, 6.0); want_speed = 0.0 if randf() < 0.45 else randf_range(0.12, 0.3); _side = 1.0 if randf() < 0.5 else -1.0; _yaw_to = _yaw + randf_range(-0.9, 0.9)
	_yaw = lerp_angle(_yaw, _yaw_to, minf(1.0, dt * 3.0)); speed = move_toward(speed, 0.0 if dead else want_speed, dt * 3.0)
	var p := global_position + Vector3(cos(_yaw), 0, -sin(_yaw)) * _side * speed * dt
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.25; var off: Vector3 = fauna.away_from_hulls(p + Vector3.UP * 0.3, 0.6)
		if off != Vector3.ZERO: _side = -_side; p += Vector3(off.x, 0, off.z) * 0.1; _t = 2.0
		if home.is_empty(): _push = WorldGen.normal(p.x, p.z)
		else: _cave_floor(p)
		if _push.y < 0.55: _side = -_side
	if home.is_empty(): p.y = WorldGen.height(p.x, p.z) - 0.005
	elif not is_nan(_floor_y): p.y = _floor_y - 0.005
	var n := _push if _push != Vector3.ZERO else Vector3.UP
	var b := Basis(Quaternion(Vector3.UP, global_basis.y.normalized().lerp(n, minf(1.0, dt * 6.0)).normalized())) * Basis(Vector3.UP, _yaw)
	global_transform = Transform3D(b.orthonormalized(), p); phase += dt * (speed * 26.0 / _size); pose(dt)
func pose(_dt: float) -> void:
	view.set_instance_shader_parameter(&"motion", Vector4(phase, clampf(speed * 0.35, 0.0, 0.075), _alarm, 0)); view.set_instance_shader_parameter(&"show", Vector4(fade, 1, 0, 0))
func _run(to: Vector3) -> void: want_speed = 1.1; _t = 1.6; _side = -1.0 if Vector3(cos(_yaw), 0, -sin(_yaw)).dot(to) > 0.0 else 1.0
func on_hurt(_d: float, from: Node) -> void: _run(from.global_position - global_position if from is Node3D else Vector3.RIGHT)

## The floor under a cave crab, and whether it is still in its chamber; walking off a ledge or out of the chamber turns it round.
func _cave_floor(p: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 1.6, Defs.L_TERRAIN)
	var h := get_world_3d().direct_space_state.intersect_ray(q); var c: Vector3 = home.pos
	if h.is_empty() or Vector2(p.x - c.x, p.z - c.z).length() > float(home.radius) * 0.85:
		_side = -_side; _t = 2.0; _push = Vector3.UP                                # nothing underfoot, or the edge of its world
		if is_nan(_floor_y): _floor_y = p.y
		return
	_floor_y = (h.position as Vector3).y; _push = h.normal
