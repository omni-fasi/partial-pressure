extends Creature
## Long bodies: the head swims, the rest follows the path it took. The node only translates; the shader bends the mesh along `pts`.
const N := 24
var pts := PackedVector3Array()                ## world, nose first
var _seg := 0.35
var _rel := PackedVector3Array()
var _mat: ShaderMaterial
var _balls: Array[CollisionShape3D] = []
var _ball_at: Array[int] = []
var _ball_t := 0.0

func ready_() -> void:
	_seg = float(model.len) / (N - 1); _mat = model.mat.duplicate(); view.material_override = _mat; view.custom_aabb = AABB(Vector3.ONE * -float(model.len) * 1.05, Vector3.ONE * float(model.len) * 2.1)
	pts.resize(N); _rel.resize(N); lay(global_position, fwd)
func lay(nose: Vector3, dir: Vector3) -> void:
	global_position = nose; fwd = dir; want_dir = dir
	for i in N: pts[i] = nose - dir * _seg * i
	_follow(); _set_balls()
## Balls along the body: [[spine index, radius], ...]
func _body() -> void:
	for b: Array in info.balls:
		var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = b[1]; c.shape = s; add_child(c); _balls.append(c); _ball_at.append(b[0])
func _facing() -> Basis: return Basis.IDENTITY
func move(dt: float) -> void: super.move(dt); _follow(); _ball_t -= dt; if _ball_t <= 0.0: _ball_t = 0.08; _set_balls()
func _drift_dead(dt: float) -> void:
	_dead_t += dt; speed = move_toward(speed, 0.0, dt * 2.0); jaw = move_toward(jaw, 0.4, dt); global_position += (fwd * speed + Vector3.DOWN * 0.35) * dt; _follow()
	if _dead_t > 5.0: leaving = true
func _follow() -> void:
	var a := global_position; pts[0] = a; var b := a - fwd * _seg; pts[1] = b; _rel[0] = Vector3.ZERO; _rel[1] = b - a; var prev := a
	for i in range(2, N):
		var d := (pts[i] - b).normalized().lerp((b - prev) / _seg, 0.10).normalized(); prev = b; b += d * _seg; pts[i] = b; _rel[i] = b - a
	_mat.set_shader_parameter(&"spine", _rel)
func _set_balls() -> void:
	for i in _balls.size(): _balls[i].position = _rel[_ball_at[i]]
## Any part of the body within r of p?
func touches(p: Vector3, r: float) -> bool:
	for i in range(0, N, 2):
		if pts[i].distance_squared_to(p) < r * r: return true
	return false
