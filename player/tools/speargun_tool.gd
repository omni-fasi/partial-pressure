class_name ToolSpeargun
extends HeldTool
## One spear on a line. It comes back.

const SPEED := 26.0
const RANGE := 17.0
const DAMAGE := 34.0
var _spear: Node3D                            ## the loaded spear on the gun
var _bolt: Node3D                             ## the flying one
var _cord: MeshInstance3D
var _state := 0                               ## 0 loaded, 1 flying, 2 stuck, 3 reeling, 4 loading
var _vel := Vector3.ZERO
var _t := 0.0
var _far := 0.0
var _stuck_to: Node3D
var _stuck_at := Vector3.ZERO
var _kick := 0.0

static func shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(0.036, 0.112, 0.044), Vector3(0, -0.004, 0.004), m.call("rubber"), 0.010, Vector3(-9, 0, 0))
	k.box(Vector3(0.044, 0.048, 0.150), Vector3(0, 0.064, 0.010), m.call("paint_dark"), 0.010).box(Vector3(0.030, 0.030, 0.560), Vector3(0, 0.044, -0.310), m.call("tint:steel:8a8f96"), 0.005)
	k.box(Vector3(0.034, 0.070, 0.200), Vector3(0, 0.050, 0.170), m.call("paint_orange"), 0.012, Vector3(-6, 0, 0)).box(Vector3(0.036, 0.090, 0.020), Vector3(0, 0.040, 0.272), m.call("rubber"), 0.007, Vector3(-6, 0, 0))
	k.box(Vector3(0.060, 0.058, 0.040), Vector3(0, 0.052, -0.585), m.call("steel_dark"), 0.008)
	for x: float in [-0.018, 0.018]: k.tube(PackedVector3Array([Vector3(x, 0.066, -0.585), Vector3(x * 0.9, 0.076, -0.30), Vector3(x * 0.4, 0.072, -0.040)]), 0.0065, m.call(ToolShapes.HOSE), 8, 0.05)
	k.cyl(0.028, 0.030, Vector3(0, 0.012, -0.165), m.call("brass"), Vector3(0, 0, 90), 20, 0.003)
	k.tube(PackedVector3Array([Vector3(0, 0.040, -0.040), Vector3(0, 0.012, -0.056), Vector3(0, -0.004, -0.030), Vector3(0, 0.004, -0.012)]), 0.0045, m.call("steel_dark"), 8, 0.012)
static func spear(k: MeshKit, m: Callable, at: Vector3) -> void:
	k.cyl(0.0052, 0.66, at + Vector3(0, 0.010, 0.0), m.call("steel"), Vector3(90, 0, 0), 8, 0.001).cyl(0.010, 0.058, at + Vector3(0, 0.010, -0.355), m.call("steel_dark"), Vector3(-90, 0, 0), 8, 0.0, 0.0012)
	for x: float in [-1.0, 1.0]: k.box(Vector3(0.003, 0.004, 0.055), at + Vector3(0.012 * x, 0.010, -0.312), m.call("steel"), 0.0, Vector3(0, -14.0 * x, 0))

func build() -> void:
	two_handed = true; rest = Vector3(0.165, -0.190, -0.400); tilt = Vector3(1, 3, 0); muzzle = Vector3(0, 0.07, -0.70)
	var m := ToolShapes.view; var k := MeshKit.new(); shell(k, m); ToolShapes.fist(k, Transform3D.IDENTITY, 1.0, m, sleeve, true)
	ToolShapes.fist(k, Transform3D(Basis.from_euler(Vector3(PI / 2.0 - 0.25, 0.25, 0.4)), Vector3(-0.004, 0.022, -0.270)), -1.0, m, sleeve, false, 0.020, Vector3(0.40, 0.72, 0.60)); add_model(k)
	_spear = Node3D.new(); add_child(_spear); var s := MeshKit.new(); spear(s, m, Vector3(0, 0.062, -0.400)); add_model(s, _spear)
	_bolt = Node3D.new(); _bolt.top_level = true; _bolt.visible = false; add_child(_bolt); var b := MeshKit.new(); spear(b, ToolShapes.world, Vector3(0, -0.010, 0.330)); _bolt.add_child(b.node())
	_cord = ray_node(Color(0.85, 0.80, 0.68), 0.5, 0.0022); ((_cord.mesh as CylinderMesh).material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_MIX

func use(dt: float, _primary: bool, _secondary: bool, just: bool, _just2: bool) -> void:
	loud = maxf(0.0, loud - dt * 1.5); effort = 0.0
	match _state:
		0: if just: _fire()
		1: _fly(dt)
		2:
			if is_instance_valid(_stuck_to) and _stuck_to.is_inside_tree(): _bolt.global_position = _stuck_to.global_transform * _stuck_at
			_t += dt
			if _t > 0.55: _state = 3
		3:
			var to := muzzle_world(); _bolt.global_position = _bolt.global_position.move_toward(to, dt * 20.0)
			if _bolt.global_position.distance_to(to) < 0.4: _state = 4; _t = 0.0; _bolt.visible = false; _cord.visible = false; Sfx.play("valve", player.eye_pos())
		4:
			_t += dt
			if _t > 0.6: _state = 0

func _fire() -> void:
	_state = 1; _far = 0.0; _kick = 1.0; loud = 0.5; _bolt.visible = true; _spear.visible = false
	var from := player.eye_pos(); var dir := player.look_dir()
	_bolt.global_position = from + dir * 0.4 + (muzzle_world() - from) * 0.25; _vel = dir * SPEED * (1.0 if player.medium.wet else 1.5) + player.velocity
	_aim_bolt(); Sfx.play("spear", player.eye_pos())

func _aim_bolt() -> void:
	var d := _vel.normalized(); _bolt.global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)

func _fly(dt: float) -> void:
	_vel.y -= 1.2 * dt; _vel *= exp(-0.7 * dt); var a := _bolt.global_position; var b := a + _vel * dt; _far += _vel.length() * dt
	var q := PhysicsRayQueryParameters3D.create(a - _vel.normalized() * 0.3, b, Interactor.MASK, [player.get_rid()]); var h := player.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		_bolt.global_position = b; _aim_bolt()
		if _far > RANGE: _state = 3
		return
	_bolt.global_position = h.position; _state = 2; _t = 0.0; _stuck_to = h.collider as Node3D; _stuck_at = _stuck_to.global_transform.affine_inverse() * (h.position as Vector3) if _stuck_to else Vector3.ZERO
	var beast := owner_with(h.collider, "hit")
	if beast: beast.call("hit", DAMAGE, player)
	else: Sfx.play("step_metal", h.position)

func animate(dt: float) -> void:
	_kick = maxf(0.0, _kick - dt * 3.5); position.z += _kick * _kick * 0.05; rotation.x += _kick * _kick * 0.05
	_spear.visible = _state == 0 or _state == 4
	if _state == 4: _spear.position.z = lerpf(-0.12, 0.0, clampf(_t / 0.6, 0.0, 1.0))
	else: _spear.position.z = 0.0
	if _state >= 1 and _state <= 3: stretch(_cord, muzzle_world(), _bolt.global_position)

func stow() -> void:
	if _state != 0: _state = 4; _t = 0.0
	_bolt.visible = false; _cord.visible = false; loud = 0.0
func info() -> Dictionary: return {"title": "", "lines": [], "actions": [act("primary", "Fire")] if _state == 0 else [], "progress": clampf(_t / 0.6, 0.0, 1.0) if _state == 4 else 0.0}
