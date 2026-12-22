extends Node3D
## A school of small fish: one steered centre, the rest happens in art/shaders/fish_school.gdshader.
const Models := preload("res://world/creatures/animal_models.gd")
var fauna: Node
var creature_id := ""
var vel := Vector3.ZERO
var fade := 0.0
var leaving := false
var dist := 0.0
var skip := 0
var debt := 0.0
var escort: Node3D                             ## swims with this animal while it lives
var _off := Vector3.ZERO
var _old := Vector3.ZERO
var _extent := Vector3(3.5, 1.4, 3.0)
var _full := Vector3(3.5, 1.4, 3.0)
var _mat: ShaderMaterial
var _t := 0.0
var _dir := Vector3.FORWARD
var _hurry := 0.0
var _clock := randf() * 100.0
var _beat := 0.0
var _scare := Vector4.ZERO
var _body: AnimatableBody3D

func setup(fauna_: Node, id: String, pos: Vector3, count: int) -> void:
	fauna = fauna_; creature_id = id; name = "school_" + id; var d := Models.get_model(id)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = d.mesh; mm.instance_count = count
	for i in count: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	_full = Vector3(1.0, 0.42, 0.85) * (0.62 * pow(count, 0.42)) * (1.25 if id == "lampfish" else 1.0); _extent = _full
	_mat = d.mat.duplicate(); var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = _mat; m.custom_aabb = AABB(-_full - Vector3.ONE * 4.0, _full * 2.0 + Vector3.ONE * 8.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	_body = AnimatableBody3D.new(); _body.sync_to_physics = false; _body.collision_layer = 0; _body.collision_mask = 0     # the core of the school, for the scanner
	var c := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = minf(_full.y * 0.9, 1.2); c.shape = sh; _body.add_child(c); add_child(_body)
	fauna.add_child(self); global_position = pos
	_dir = Vector3(randf() - 0.5, 0, randf() - 0.5).normalized(); vel = _dir * 0.6; _old = vel; _send()

func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.2); _t -= dt; _hurry = maxf(0.0, _hurry - dt * 0.6)
	var p := global_position
	if _t <= 0.0:
		_t = randf_range(0.35, 0.6); _look(p)
	var pace := (0.55 + 2.6 * _hurry) * (0.8 if creature_id == "chromis" else 1.0)
	if is_instance_valid(escort) and not escort.leaving:
		var to: Vector3 = escort.global_position + escort.global_basis * _off - p; vel = vel.lerp(escort.fwd * escort.speed + to.limit_length(2.0), minf(1.0, dt))
	else: vel = vel.lerp(_dir * pace + fauna.flow * 0.35, minf(1.0, dt * (0.9 + 2.0 * _hurry)))
	_old = _old.lerp(vel, minf(1.0, dt * 0.8)); p += vel * dt; global_position = p
	_clock += dt * (1.0 + 1.6 * _hurry); _beat = fposmod(_beat + dt * (9.0 + 10.0 * _hurry + vel.length() * 3.0), TAU * 500.0); _scare.w = maxf(0.0, _scare.w - dt * 0.7); _send()

func _look(p: Vector3) -> void:
	if not leaving and fauna.in_room(p): leaving = true; fade = minf(fade, 0.3)      # a room has been built round it
	if randf() < 0.12: _dir = (_dir + Vector3(randf() - 0.5, (randf() - 0.5) * 0.25, randf() - 0.5) * 1.3).normalized()
	var a := p + _dir * (_full.x + 2.0); var g := maxf(WorldGen.height(p.x, p.z), WorldGen.height(a.x, a.z)) + _extent.y + 0.8
	if p.y < g:
		_dir.y = lerpf(_dir.y, 0.7, 0.5)
		if g - p.y > 3.0: _dir = (_dir + WorldGen.normal(a.x, a.z)).normalized()
	elif p.y > g + 7.0 or p.y > -2.5 - _extent.y: _dir.y = lerpf(_dir.y, -0.4, 0.4)
	else: _dir.y *= 0.7
	var h: Vector3 = fauna.away_from_hulls(a, _full.x * 0.7 + 1.0)
	if h != Vector3.ZERO: _dir = (_dir + h * 1.5).normalized()
	if dist > 26.0 and not is_instance_valid(escort): var back: Vector3 = fauna.eye - p; back.y = 0.0; _dir = (_dir + back.normalized() * 0.25).normalized()     # stay in the diver's part of the sea
	var f: Vector3 = fauna.fright(p, 1.5, _full.x)
	if f != Vector3.ZERO:
		var away := p - f; away.y *= 0.4; _dir = (away.normalized() * 1.5 + _dir).normalized(); _hurry = 1.0; _scare = Vector4(f.x - p.x, f.y - p.y, f.z - p.z, 1.0)
	_extent = _extent.lerp(_full * (0.62 if fauna.hunter_near(p, 26.0) else 1.0), 0.3)       # they ball up when something hunts
func _send() -> void:
	_mat.set_shader_parameter(&"drift", vel); _mat.set_shader_parameter(&"drift_old", _old); _mat.set_shader_parameter(&"scare", _scare); _mat.set_shader_parameter(&"clock", _clock)
	_mat.set_shader_parameter(&"beat", _beat); _mat.set_shader_parameter(&"fade", fade); _mat.set_shader_parameter(&"extent", _extent)
func set_solid(on: bool) -> void:
	if _body: _body.collision_layer = Defs.L_CREATURE if on and fade > 0.3 and fauna.scanning else 0      # only for the scanner: spears and builders pass through
func scan_info() -> Dictionary:
	var i: Dictionary = fauna.INFO[creature_id]; var lines: Array[String] = [i.note]
	return {"id": creature_id, "kind": "creature", "title": i.name, "name": i.name, "desc": i.note, "text": i.note, "lines": lines, "danger": false}
