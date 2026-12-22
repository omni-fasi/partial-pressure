class_name Creature
extends AnimatableBody3D
## Anything alive that can be aimed at. world/fauna.gd makes it, calls tick(dt) and removes it. Subclasses override think() and pose().
## Contract: hit(damage, from), creature_id, scan_info().
const Models := preload("res://world/creatures/animal_models.gd")

var fauna: Node
var creature_id := ""
var info := {}                                 ## entry of fauna.INFO
var threat := false                            ## may hurt the diver
var hp := 10.0
var dead := false
var fwd := Vector3.FORWARD
var speed := 0.0
var want_dir := Vector3.FORWARD                ## where it means to go
var want_speed := 0.5
var turn := 1.6                                ## rad/s
var accel := 2.0
var clearance := 0.6                           ## metres kept above the ground
var look := 4.0                                ## how far ahead it watches
var fade := 0.0
var leaving := false                           ## fades out, then goes
var dist := 0.0                                ## metres from the diver's eyes, kept by fauna
var skip := 0                                  ## frames until the next tick, kept by fauna
var debt := 0.0                                ## time not yet simulated
var glow := 1.0
var jaw := 0.0
var bend := 0.0
var phase := randf() * TAU
var model := {}
var view: MeshInstance3D
var shape: CollisionShape3D
var pitch_max := 0.75
var _roll := 0.0
var _push := Vector3.ZERO                      ## from the last look around
var _look_t := randf() * 0.3
var _ray_t := randf() * 0.5
var _solid := true
var _dead_t := 0.0

func setup(fauna_: Node, id: String, pos: Vector3) -> void:
	fauna = fauna_; creature_id = id; info = fauna.INFO[id]; hp = info.hp; threat = info.get("threat", false); name = id
	sync_to_physics = false; collision_layer = Defs.L_CREATURE; collision_mask = 0
	model = Models.get_model(id); view = MeshInstance3D.new(); view.mesh = model.mesh; view.material_override = model.mat; add_child(view)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if info.get("shadow", true) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; view.layers = Defs.R_LIFE
	var l: float = model.len; view.custom_aabb = AABB(Vector3.ONE * -l * 0.8, Vector3.ONE * l * 1.6)
	fauna.add_child(self); global_position = pos
	fwd = Vector3(randf() - 0.5, 0, randf() - 0.5).normalized(); if fwd.length_squared() < 0.5: fwd = Vector3.FORWARD
	want_dir = fwd
	_body(); ready_(); pose(0.0)
func ready_() -> void: pass
## Collider: one capsule along the body unless a subclass knows better.
func _body() -> void:
	shape = CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = info.get("r", 0.12); c.height = maxf(float(info.get("l", model.len)), c.radius * 2.0 + 0.01); shape.shape = c
	shape.rotation.x = PI * 0.5; add_child(shape)

# ------------------------------------------------------------------------------------------------- life
func tick(dt: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / (2.2 if not dead else 3.0))
	if dead: _drift_dead(dt); pose(dt); return
	think(dt); move(dt); pose(dt)
func think(_dt: float) -> void: pass

func set_solid(on: bool) -> void:
	if on == _solid: return
	_solid = on
	for c in get_children():
		if c is CollisionShape3D: c.set_deferred("disabled", not on)

## Turns towards want_dir, keeps off ground, surface, hulls and rocks, and swims.
func move(dt: float) -> void:
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.12 + dist * 0.004; _look_around()
		if not leaving and float(model.len) < 5.0 and (fauna.in_room(global_position) or (float(model.len) > 0.8 and fauna.in_room(global_position + fwd * float(model.len) * 0.4))):
			leaving = true; fade = minf(fade, 0.3)                             # a room has been built round it: it was never in there
	var d := want_dir + _push
	if d.length_squared() < 1e-4: d = fwd
	d = d.normalized(); d.y = clampf(d.y, -sin(pitch_max), sin(pitch_max)); d = d.normalized()
	var ang := fwd.angle_to(d); var step := turn * (1.0 + 1.5 * minf(_push.length(), 1.0)) * dt; var before := fwd
	if ang > 0.001:
		if ang > 3.0: d = (d + fwd.cross(Vector3.UP) * 0.3).normalized()                  # no half turns on the spot
		fwd = fwd.slerp(d, minf(1.0, step / ang)).normalized()
	var yaw := (atan2(-fwd.x, -fwd.z) - atan2(-before.x, -before.z)); yaw = wrapf(yaw, -PI, PI) / maxf(dt, 0.0001)
	bend = lerpf(bend, clampf(-yaw * 0.42, -0.75, 0.75), minf(1.0, dt * 5.0)); _roll = lerpf(_roll, clampf(yaw * 0.28, -0.6, 0.6), minf(1.0, dt * 3.0))
	speed = move_toward(speed, want_speed, accel * dt)
	var p: Vector3 = global_position + (fwd * speed + fauna.flow * 0.25) * dt
	var g := WorldGen.height(p.x, p.z) + clearance * 0.5
	if p.y < g: p.y = lerpf(p.y, g, minf(1.0, dt * 6.0))
	p.y = minf(p.y, -0.6 - float(info.get("r", 0.2)))
	global_transform = Transform3D(_facing(), p)
func _facing() -> Basis: return Basis.looking_at(fwd, Vector3.UP.rotated(fwd, _roll)) if absf(fwd.y) < 0.98 else global_basis

func _look_around() -> void:
	var p := global_position; var a := p + fwd * look * (0.5 + 0.5 * minf(1.0, speed)); _push = _push * 0.35
	var g0 := WorldGen.height(p.x, p.z); var g1 := WorldGen.height(a.x, a.z); var low := minf(p.y - g0, a.y - g1) - clearance
	if low < 0.0:
		_push.y += minf(1.6, -low / maxf(clearance, 0.3))
		if g1 > p.y - clearance * 0.3: var n := WorldGen.normal(a.x, a.z); _push += Vector3(n.x, 0, n.z).normalized() * 1.4       # a wall, not a floor
	if a.y > -1.5 - clearance: _push.y -= 1.0
	_push += fauna.away_from_hulls(a, look * 0.5 + float(info.get("r", 0.2)))
	_ray_t -= 0.15
	if _ray_t <= 0.0 and dist < 45.0:                                               # rocks and wrecks
		_ray_t = 0.35; var q := PhysicsRayQueryParameters3D.create(p, a + fwd * 0.5, Defs.L_TERRAIN | Defs.L_STRUCTURE); var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty(): _push += (h.normal as Vector3) * 1.6 + Vector3.UP * 0.3

# ------------------------------------------------------------------------------------------------- looks
func beat() -> float: return float(info.get("beat", 3.0)) * (0.45 + speed / maxf(float(model.len), 0.3))
func amplitude() -> float: return float(model.len) * clampf(0.022 + speed / maxf(float(model.len), 0.3) * 0.030, 0.0, 0.085)
func pose(dt: float) -> void:
	phase = fposmod(phase + beat() * dt, TAU * 100.0)
	view.set_instance_shader_parameter(&"motion", Vector4(phase, amplitude(), bend, jaw))
	view.set_instance_shader_parameter(&"show", Vector4(fade, glow, info.get("wing", 0.0), 0.0))

# ------------------------------------------------------------------------------------------------- harm
func hit(damage: float, from: Node) -> void:
	if dead: return
	hp -= damage; fauna.bleed(global_position)
	if hp <= 0.0: die(from)
	else: on_hurt(damage, from)
func on_hurt(_damage: float, _from: Node) -> void: pass
func die(from: Node) -> void:
	dead = true; collision_layer = 0; glow = 0.0; set_solid(false); var n: int = info.get("food", 0); fauna.on_death(self)
	if n <= 0: return
	if from == Game.player and from.has_method("give") and global_position.distance_to(from.global_position) < 2.4: from.give("raw_fish", n); leaving = true
	else: fauna.drop_fish(global_position, n)
## Rolls over and sinks out of sight.
func _drift_dead(dt: float) -> void:
	_dead_t += dt; _roll = move_toward(_roll, PI, dt * 1.6); speed = move_toward(speed, 0.0, dt); jaw = move_toward(jaw, 0.25, dt)
	bend = move_toward(bend, 0.3, dt * 0.4)
	if _dead_t > 2.0: leaving = true
	global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP.rotated(fwd, _roll)), global_position + (fauna.flow * 0.4 + fwd * speed + Vector3.DOWN * 0.12) * dt)

## What it must remember across a save; fauna keeps its place, heading and health.
func keep() -> Dictionary: return {}
## Back from a save: calm again, whatever it was doing when the game was saved.
func restore(_d: Dictionary) -> void: pass

func scan_info() -> Dictionary:
	var lines: Array[String] = [info.note]
	return {"id": creature_id, "kind": "creature", "title": info.name, "name": info.name, "desc": info.note, "text": info.note, "lines": lines, "danger": threat}

# ------------------------------------------------------------------------------------------------- senses shared by the hunters
## The diver when he is out in the water and can be reached, else null.
func prey() -> Node3D: return fauna.diver() if not Game.creative else null
## Is the diver's lamp shining into its face?
func dazzled(p: Node3D, reach := 18.0) -> bool:
	if p == null or not p.get("lamp_on") or not p.has_method("look_dir"): return false
	var to: Vector3 = global_position + fwd * float(model.len) * 0.4 - p.eye_pos(); var d := to.length()
	return d < reach and to.normalized().dot(p.look_dir()) > 0.972 and fwd.dot(-to.normalized()) > -0.15
func bite(p: Node3D, damage: float, cause: String) -> void:
	p.hurt(damage * fauna.harm(), cause); fauna.bleed(p.global_position + Vector3.UP * 0.8)
	if "velocity" in p: p.velocity += fwd * 3.5
