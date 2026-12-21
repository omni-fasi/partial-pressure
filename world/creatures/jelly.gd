extends Creature
## Jellies go where the water goes and pulse to stay at their depth. The deep kind stings and lights up when it does.
var _y := 0.0
var _flash := 0.0
var _tilt := Vector3.ZERO
var _rate := 1.0
var _halo: MeshInstance3D                      ## the deep kind lights the water round it
func ready_() -> void:
	_y = global_position.y; _rate = randf_range(1.5, 2.1); scale = Vector3.ONE; clearance = 2.2
	if creature_id == "crown_jelly": _halo = fauna.make_halo(Color(0.30, 0.62, 1.0), 1.2); _halo.position = Vector3(0, 0.12, 0); add_child(_halo)
func _body() -> void:
	shape = CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = info.r; shape.shape = s; add_child(shape)

func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.5); phase += dt * _rate; _flash = maxf(0.0, _flash - dt * 0.4)
	var p := global_position; var kick := maxf(0.0, sin(fposmod(phase, TAU) - 0.4)) * (0.0 if dead else 1.0); var lift := clampf((_y - p.y) * 0.4, -0.25, 0.3)
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.5; var g := WorldGen.height(p.x, p.z)
		if p.y < g + clearance: _y = maxf(_y, g + clearance + 1.0)
		_push = fauna.away_from_hulls(p, 1.6) * 0.5
		if creature_id == "crown_jelly" and not dead: _touch()
	speed = kick * 0.32; var v: Vector3 = fauna.flow * 0.55 + Vector3(0, -0.07 + kick * (0.16 + lift) + lift * 0.3, 0) + _push
	if dead: v = fauna.flow * 0.5 + Vector3.DOWN * 0.3
	_tilt = _tilt.lerp(Vector3(v.x, 0, v.z) * 0.30, minf(1.0, dt)); var up := (Vector3.UP + _tilt).normalized()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, float(get_instance_id() % 628) * 0.01), p + v * dt); pose(dt)
func pose(_dt: float) -> void:
	var drag: Vector3 = global_basis.inverse() * (-fauna.flow * 0.22)
	var lit := glow * (0.55 + 0.25 * sin(phase * 0.4) + _flash * 4.0)
	view.set_instance_shader_parameter(&"motion", Vector4(phase, 0.15 if dead else 1.0, drag.x, drag.z)); view.set_instance_shader_parameter(&"show", Vector4(fade, lit, 0, 0))
	if _halo: _halo.set_instance_shader_parameter(&"power", fade * lit * (0.0 if dead else 0.55))

func _touch() -> void:
	var d := prey()
	if d == null or _flash > 0.3: return
	var q := d.global_position + Vector3.UP * 0.8; var under := global_position - Vector3.UP * clampf(global_position.y - q.y, 0.0, 1.7)
	if under.distance_to(q) < 0.62: sting(d)
func sting(d: Node3D) -> void:
	_flash = 1.0; d.hurt(5.0 * fauna.harm(), "Jelly sting"); fauna.noise_at(global_position, 0.55, 8.0)      # the flash calls for something bigger
	if fauna.may_say("crown_jelly"): Events.toast.emit("Stung. It is flashing, and that can be seen from far off.", "warn")
func on_hurt(_d: float, _f: Node) -> void: _flash = 1.0; fauna.noise_at(global_position, 0.4, 6.0)
