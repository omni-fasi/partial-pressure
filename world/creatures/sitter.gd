extends Creature
## Lies on the bottom behind its own light. Snaps at whatever comes within reach, then sulks in the dark for a while.
const REACH := 2.7
var _lamp: OmniLight3D
var _halo: MeshInstance3D
var _sulk := 0.0
var _snap := -1.0
var _seat := Vector3.ZERO
var _yaw := randf() * TAU
var _to := Vector3.ZERO
func ready_() -> void:
	_seat = global_position; _seat.y = WorldGen.height(_seat.x, _seat.z) + 0.34; global_position = _seat; fwd = Vector3(sin(_yaw), 0, cos(_yaw))
	_lamp = OmniLight3D.new(); _lamp.light_color = Color(0.45, 1.0, 0.72); _lamp.omni_range = 4.5; _lamp.shadow_enabled = false; _lamp.light_volumetric_fog_energy = 0.8; _lamp.position = model.lure; add_child(_lamp)
	_halo = fauna.make_halo(Color(0.45, 1.0, 0.72), 0.85); _halo.position = model.lure; add_child(_halo)
func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.0)
	if dead: _drift_dead(dt); glow = move_toward(glow, 0.0, dt); _shine(); pose(dt); return
	_sulk = maxf(0.0, _sulk - dt); glow = move_toward(glow, 0.0 if _sulk > 0.0 else 0.75 + 0.25 * sin(phase * 0.35), dt * 0.8); phase += dt * 2.2
	var p := _seat + Vector3(0, 0.03 * sin(phase * 0.5), 0); var d := prey()
	if _snap >= 0.0:
		_snap += dt; jaw = 0.75 if _snap < 0.16 else move_toward(jaw, 0.02, dt * 5.0); var k := sin(clampf(_snap / 0.55, 0.0, 1.0) * PI); p += _to * k
		if _snap > 0.16 and _snap - dt <= 0.16 and d and _mouth(d) < 1.6: bite(d, 10.0, "a lantern sitter"); Sfx.play("creature_roar", global_position, -14.0, 1.8)
		if _snap > 0.8: _snap = -1.0; _sulk = randf_range(18.0, 30.0)
	else:
		jaw = 0.10 + 0.04 * sin(phase * 0.4)
		if d and _sulk <= 0.0:
			var to := d.global_position + Vector3.UP * 0.8 - global_position; var r := to.length()
			if r < 9.0: fwd = fwd.slerp(Vector3(to.x, clampf(to.y, -0.3, 0.6) * 0.5, to.z).normalized(), minf(1.0, dt * 0.9)).normalized()
			if r < REACH and fwd.dot(to / r) > 0.55: _snap = 0.0; _to = to.normalized() * minf(r * 0.75, 1.5); fwd = to.normalized(); Sfx.play("creature_click", global_position, 0.0, 0.7)
	global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), p); _shine(); pose(dt)
func _mouth(d: Node3D) -> float: return (global_position + fwd * 0.4).distance_to(d.global_position + Vector3.UP * 0.8)
func _shine() -> void: _lamp.light_energy = 0.9 * glow * fade; _lamp.visible = _lamp.light_energy > 0.02; _halo.set_instance_shader_parameter(&"power", glow * fade * 0.8)
func amplitude() -> float: return 0.012
func beat() -> float: return 0.0
func on_hurt(_d: float, _f: Node) -> void: _sulk = 40.0; _seat += Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.4
