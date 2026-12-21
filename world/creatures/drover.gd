extends Creature
## The big harmless one. Crosses the slope on a long line, calling. Its voice arrives minutes before it does.
var _call := 3.0
var _line := Vector3.FORWARD
var _age := 0.0
var _height := 9.0
func ready_() -> void:
	turn = 0.10; accel = 0.4; clearance = 5.5; look = 26.0; pitch_max = 0.35; speed = 2.4; want_speed = 2.4; _height = randf_range(8.0, 15.0); phase = 0.0
## Aims it so that it passes `miss` metres beside a point.
func aim(at: Vector3, miss: float) -> void:
	var to := at - global_position; to.y = 0.0; var side := to.normalized().cross(Vector3.UP) * miss * (1.0 if randf() < 0.5 else -1.0); _line = (to + side).normalized(); fwd = _line; want_dir = _line
func _body() -> void:
	for i in 5:                                                                     # a chain of balls follows the shape better than one capsule
		var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = [1.0, 1.9, 2.1, 1.7, 0.9][i]; c.shape = s; c.position = Vector3(0, 0.1, [-11.4, -7.6, -3.0, 1.8, 6.5][i]); add_child(c)
func think(dt: float) -> void:
	_age += dt; _call -= dt
	if _call <= 0.0: _call = randf_range(13.0, 24.0); fauna.call_far("whale", global_position, 420.0)
	var p := global_position; var y := WorldGen.height(p.x + fwd.x * 20.0, p.z + fwd.z * 20.0) + _height; want_dir = _line + Vector3.UP * clampf((minf(y, -9.0) - p.y) * 0.03, -0.3, 0.3)
	jaw = 0.02 + 0.10 * smoothstep(0.6, 1.0, sin(_age * 0.11)); want_speed = 2.4
	if _age > 420.0 or (_age > 90.0 and dist > 230.0): leaving = true
func keep() -> Dictionary: return {"line": _line, "age": _age, "height": _height}
func restore(d: Dictionary) -> void:
	_line = d.get("line", fwd); _age = float(d.get("age", 0.0)); _height = float(d.get("height", _height)); fwd = _line; want_dir = _line
func beat() -> float: return 0.55 + speed * 0.12
func amplitude() -> float: return 0.75
func on_hurt(_d: float, _f: Node) -> void: _call = minf(_call, 1.5); want_speed = 4.0; _age += 60.0
