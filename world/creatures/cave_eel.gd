extends Creature
## Crevice eel. Lives in a crack in a cave wall and never leaves it; only the head shows. Its eyes have a mirror behind them, so a
## lamp finds them first: two green points in the rock. Closer than about six metres it comes half out and opens its mouth; inside
## two metres of the crack, it strikes, then pulls back in and sulks. Keep the lamp on the walls and give cracks with eyes room.
enum { HIDE, WATCH, STRIKE, BACK, SULK }
const REACH := 2.1                             ## from the mouth of the crack
const WARN := 6.0
const SEEN := 22.0                             ## the lamp picks the eyes out from this far
const N := 24
var state := HIDE
var den := Vector3.ZERO                        ## the mouth of the crack
var out := Vector3.FORWARD                     ## out of the rock, into the chamber
var shine := 0.0                               ## 0..1: how hard the eyes throw the lamp back
var _t := 0.0
var _ext := 0.12                               ## how far the head is out of the crack, m
var _close := 0.0                              ## seconds the diver has been within reach
var _sulk := 0.0
var _bit := false
var _said := false
var _head := Vector3.FORWARD
var _mat: ShaderMaterial
var _rel := PackedVector3Array()
var _seg := 0.09
var _click := 2.0
var _shape: CollisionShape3D
var _glints: Array[MeshInstance3D] = []          ## the eyeshine: two points of light in the rock

func ready_() -> void:
	_mat = model.mat.duplicate(); view.material_override = _mat; _seg = float(model.len) / (N - 1); _rel.resize(N)
	view.custom_aabb = AABB(Vector3.ONE * -2.4, Vector3.ONE * 4.8); turn = 2.0
	for i in 2: var h: MeshInstance3D = fauna.make_halo(Color(0.72, 1.0, 0.42), 0.2); h.set_instance_shader_parameter(&"power", 0.0); add_child(h); _glints.append(h)
	den = global_position; out = Vector3(fwd.x, 0, fwd.z).normalized() if Vector3(fwd.x, 0, fwd.z).length() > 0.1 else Vector3.FORWARD; _head = out; _place()
func _body() -> void:
	_shape = CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = 0.12; _shape.shape = s; add_child(_shape)

## Puts the eel in a crack: `at` is the mouth, `normal` points out of the rock.
func den_at(at: Vector3, normal: Vector3) -> void:
	den = at; var n := Vector3(normal.x, normal.y * 0.3, normal.z); out = n.normalized() if n.length() > 0.1 else Vector3.FORWARD; _head = out; _ext = 0.12; state = HIDE; _place()

func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.0); _t += dt; _click -= dt
	if dead:
		_ext = move_toward(_ext, -0.3, dt * 0.4); shine = move_toward(shine, 0.0, dt); jaw = move_toward(jaw, 0.3, dt); _dead_t += dt
		if _dead_t > 4.0: leaving = true
		_place(); pose(dt); return
	var d := prey(); var mouth := den + out * 0.35; var r := INF
	if d: r = (d.global_position + Vector3.UP * 0.8).distance_to(mouth)
	_eyes(d, dt)
	match state:
		HIDE:
			_aim(out, dt); jaw = move_toward(jaw, 0.04, dt * 0.5); _ext = move_toward(_ext, 0.14, dt * 0.6)
			if r < WARN: state = WATCH; _t = 0.0
		WATCH:
			var to := (d.global_position + Vector3.UP * 0.8 - (den + _head * _ext)) if d else out
			_aim(to.normalized().slerp(out, 0.45) if to.normalized().dot(out) > -0.2 else out, dt)
			_ext = move_toward(_ext, 0.65, dt * 0.8); jaw = move_toward(jaw, 0.30 + 0.12 * sin(_t * 2.2), dt * 1.2)      # half out, mouth open: the threat
			if _click <= 0.0: _click = randf_range(1.4, 2.6); Sfx.play("creature_click", global_position, -6.0, 1.7)
			if r < REACH: _close += dt
			else: _close = maxf(0.0, _close - dt)
			if _close > 0.45: _strike(d)
			elif r > WARN + 2.0: state = HIDE
		STRIKE:
			_ext = move_toward(_ext, 1.55, dt * 9.0); jaw = 0.85 if _t < 0.2 else move_toward(jaw, 0.1, dt * 4.0)
			if not _bit and _t > 0.14 and d and (global_position + _head * 0.1).distance_to(d.global_position + Vector3.UP * 0.8) < 1.0:
				_bit = true; bite(d, 16.0, "a crevice eel"); Sfx.play("creature_roar", global_position, -10.0, 2.2)
			if _t > 0.42: state = BACK; _t = 0.0
		BACK:
			_ext = move_toward(_ext, 0.02, dt * 2.6); jaw = move_toward(jaw, 0.03, dt * 2.0); _aim(out, dt)
			if _t > 1.0: state = SULK; _t = 0.0; _sulk = randf_range(18.0, 28.0) if _sulk <= 0.0 else _sulk
		SULK:
			_ext = move_toward(_ext, 0.05, dt * 0.3); jaw = 0.03
			if _t > _sulk: state = HIDE; _sulk = 0.0
	_place(); pose(dt)

func _strike(d: Node3D) -> void:
	state = STRIKE; _t = 0.0; _bit = false; _close = 0.0; _head = (d.global_position + Vector3.UP * 0.8 - den).normalized().slerp(out, 0.25).normalized()
	Sfx.play("creature_click", global_position, 2.0, 2.4)

## Eyeshine: the diver's lamp on the eyes, from in front, within reach of its beam.
func _eyes(d: Node3D, dt: float) -> void:
	var want := 0.0
	if d and d.get("lamp_on") and d.has_method("look_dir") and d.has_method("eye_pos"):
		var e: Vector3 = d.eye_pos(); var to := global_position - e; var l := to.length()
		if l < SEEN and l > 0.01:
			var lit := smoothstep(0.90, 0.975, (to / l).dot(d.look_dir())); var facing := smoothstep(-0.1, 0.5, (-to / l).dot(_head))
			want = lit * facing * clampf(1.4 - l / SEEN, 0.0, 1.0)
			if want > 0.4 and not _said and l > REACH * 1.5:
				_said = true
				if fauna.may_say("cave_eel"): Events.toast.emit("Two eyes in the rock, throwing the lamp back. Something lives in that crack.", "warn")
	shine = move_toward(shine, want, dt * 5.0)

func _aim(to: Vector3, dt: float) -> void: _head = _head.slerp(to.normalized(), minf(1.0, dt * 2.5)).normalized() if to.length() > 0.01 else _head

## The head sits `_ext` out of the crack along `_head`; the rest of the body runs back into the rock.
func _place() -> void:
	var nose := den + _head * _ext; global_position = nose; fwd = _head; _rel[0] = Vector3.ZERO; var p := Vector3.ZERO
	var side := out.cross(Vector3.UP).normalized() if absf(out.y) < 0.95 else Vector3.RIGHT
	for i in range(1, N):
		var d := _head.slerp(out, minf(1.0, i / 5.0)).normalized(); p -= d * _seg
		_rel[i] = p + side * sin(i * 0.55 + phase * 0.3) * 0.03 * minf(1.0, i / 6.0)
	_mat.set_shader_parameter(&"spine", _rel)
	if _shape: _shape.position = -_head * 0.12
	if not _glints.is_empty():
		var up := (Vector3.UP - _head * _head.dot(Vector3.UP)).normalized(); var right := _head.cross(up).normalized(); var e: Vector3 = model.get("eye", Vector3(0.024, 0.031, 0.05))
		_glints[0].position = -_head * e.z + up * e.y + right * e.x; _glints[1].position = -_head * e.z + up * e.y - right * e.x

func pose(dt: float) -> void:
	phase = fposmod(phase + dt * 1.2, TAU * 100.0)
	view.set_instance_shader_parameter(&"motion", Vector4(phase, 0.012, 0.0, jaw))
	view.set_instance_shader_parameter(&"show", Vector4(fade, 0.03 + shine, 0.0, 0.0))
	for g in _glints: g.set_instance_shader_parameter(&"power", shine * fade * 1.3); g.visible = shine * fade > 0.02

func on_hurt(_damage: float, _from: Node) -> void: state = BACK; _t = 0.0; _sulk = 60.0; Sfx.play("creature_roar", global_position, -8.0, 1.9)
func scan_info() -> Dictionary:
	var d := super.scan_info(); d.danger = true; return d
func _facing() -> Basis: return Basis.IDENTITY
func keep() -> Dictionary: return {}
