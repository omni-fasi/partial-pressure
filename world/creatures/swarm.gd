extends Node3D
## A swarm that keeps to one place: blind shrimp hanging in a cave, a loose group of pale cavefish. One MultiMesh, and the shader
## (art/shaders/fish_swarm.gdshader) moves every animal; this node only drifts the centre round the chamber it lives in.
## They have no eyes: a lamp means nothing to them. A stir in the water does: a diver kicking past, a fast fish, a boat.
## `home` is the chamber ({pos, radius, floor_y, roof_y}); without one the swarm keeps near where it was put.
const Models := preload("res://world/creatures/animal_models.gd")
var fauna: Node
var creature_id := ""
var info := {}
var vel := Vector3.ZERO
var speed := 0.0
var fade := 0.0
var leaving := false
var dead := false
var dist := 0.0
var skip := 0
var debt := 0.0
var home := {}
var anchor := Vector3.ZERO                     ## where the swarm likes to hang
var caves: Object                              ## the caves system, for inside(); may be null
var _mat: ShaderMaterial
var _extent := Vector3(1.4, 0.6, 1.4)
var _goal := Vector3.ZERO
var _goal_t := 0.0
var _look_t := 0.0
var _clock := randf() * 100.0
var _beat := 0.0
var _scare := Vector4.ZERO
var _stir := 0.0
var _body: AnimatableBody3D

func setup(fauna_: Node, id: String, pos: Vector3, count: int) -> void:
	fauna = fauna_; creature_id = id; info = fauna.INFO[id]; name = "swarm_" + id; var d := Models.get_model(id)
	_extent = info.get("extent", Vector3(1.4, 0.6, 1.4))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = d.mesh; mm.instance_count = count
	for i in count: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	_mat = d.mat.duplicate(); _mat.set_shader_parameter(&"extent", _extent)
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = _mat; m.custom_aabb = AABB(-_extent * 1.6 - Vector3.ONE * 3.0, _extent * 3.2 + Vector3.ONE * 6.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.layers = Defs.R_LIFE; add_child(m)
	_body = AnimatableBody3D.new(); _body.sync_to_physics = false; _body.collision_layer = 0; _body.collision_mask = 0     # something for the scanner to hit
	var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = minf(_extent.x, _extent.z) * 0.55; c.shape = s; _body.add_child(c); add_child(_body)
	fauna.add_child(self); global_position = pos; anchor = pos; _goal = pos; _send()

## Gives the swarm its chamber. The anchor is kept inside it, clear of floor and roof.
func settle(chamber: Dictionary, caves_: Object) -> void:
	home = chamber; caves = caves_; anchor = _inside(global_position); _goal = anchor

func _inside(p: Vector3) -> Vector3:
	if home.is_empty(): return p
	var lo: float = float(home.floor_y) + _extent.y + 0.4; var hi: float = float(home.roof_y) - _extent.y - 0.5
	p.y = clampf(p.y, lo, maxf(hi, lo)); var c: Vector3 = home.pos; var flat := Vector2(p.x - c.x, p.z - c.z); var r: float = float(home.radius) * 0.6
	if flat.length() > r: flat = flat.normalized() * r; p.x = c.x + flat.x; p.z = c.z + flat.y
	return p

func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / 2.2); _goal_t -= dt; _look_t -= dt; _stir = maxf(0.0, _stir - dt * 0.8)
	var p := global_position
	if _look_t <= 0.0: _look_t = randf_range(0.25, 0.4); _look(p)
	if _goal_t <= 0.0: _goal_t = randf_range(6.0, 14.0); _wander()
	var calm: float = float(info.get("drift", 0.12))
	vel = vel.lerp((_goal - p).limit_length(calm) + fauna.flow * 0.05, minf(1.0, dt * 0.6)); speed = vel.length()
	global_position = p + vel * dt
	_clock += dt * (1.0 + 2.5 * _stir); _beat = fposmod(_beat + dt * (7.0 + 14.0 * _stir), TAU * 500.0); _scare.w = maxf(0.0, _scare.w - dt * 0.9); _send()

## A new place to hang, near the anchor. In a cave it must still be inside.
func _wander() -> void:
	var r := Vector3(randf() - 0.5, (randf() - 0.5) * 0.4, randf() - 0.5) * (float(home.get("radius", 4.0)) * 0.5)
	var g := _inside(anchor + r)
	if caves and caves.has_method("inside") and not caves.inside(g): g = anchor
	_goal = g

## Anything stirring the water close by: the diver kicking, a fast animal, a boat.
func _look(p: Vector3) -> void:
	var reach := _extent.x + 2.6; var d: Node3D = fauna.diver()
	if d:
		var v: float = (d.velocity as Vector3).length() if "velocity" in d else 0.0; var at := d.global_position + Vector3.UP * 0.8
		if v > 0.55 and at.distance_to(p) < reach: _startle(at, clampf((v - 0.4) / 1.6, 0.3, 1.0))
	var f: Vector3 = fauna.fright(p, 1.2, _extent.x)
	if f != Vector3.ZERO: _startle(f, 1.0)

func _startle(at: Vector3, k: float) -> void:
	var local := at - global_position
	if _scare.w < k: _scare = Vector4(local.x, local.y, local.z, k)
	_stir = maxf(_stir, k)
	var away := global_position - at; away.y *= 0.3
	if away.length() > 0.01: vel += away.normalized() * 0.4 * k

func _send() -> void:
	_mat.set_shader_parameter(&"scare", _scare); _mat.set_shader_parameter(&"clock", _clock); _mat.set_shader_parameter(&"beat", _beat); _mat.set_shader_parameter(&"fade", fade)

func set_solid(on: bool) -> void:
	if _body: _body.collision_layer = Defs.L_CREATURE if on and fade > 0.3 and fauna.scanning else 0      # only for the scanner: spears and builders pass through

## Spears go through a swarm; nothing to take.
func hit(_damage: float, _from: Node) -> void: _startle(global_position + Vector3.UP, 1.0)

func scan_info() -> Dictionary:
	var lines: Array[String] = [info.note]
	return {"id": creature_id, "kind": "creature", "title": info.name, "name": info.name, "desc": info.note, "text": info.note, "lines": lines, "danger": false}
