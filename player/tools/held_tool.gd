class_name HeldTool
extends Node3D
## Base of everything the diver can hold. The node sits under the camera: -Z is forward, the origin is the grip.
## Physics side: use() every tick while held. Picture side: animate() every frame.

var player: Player
var item_id := ""
var rest := Vector3(0.20, -0.235, -0.40)      ## where the grip sits in front of the camera
var tilt := Vector3(0.0, 4.0, 0.0)            ## resting angle, degrees
var muzzle := Vector3(0, 0.04, -0.4)          ## tool-local point where the business end is
var working := 0.0                            ## 0..1, eased; drives glow, spin, shake
var effort := 0.0                             ## exertion this tool adds right now
var loud := 0.0                               ## noise this tool makes right now
var two_handed := false
var sleeve := ToolShapes.CLOTH

func build() -> void: pass                                                       ## make the meshes, once
func equip() -> void: pass
func stow() -> void: pass
## just: pressed this tick. All false while a window is open.
func use(_dt: float, _primary: bool, _secondary: bool, _just: bool, _just2: bool) -> void: pass
func animate(_dt: float) -> void: pass
func info() -> Dictionary: return {}                                             ## {title, lines, actions, progress} for the HUD

static func act(action: String, text: String) -> Dictionary: return Interactor._action(action, text)

func add_model(k: MeshKit, parent: Node3D = null) -> MeshInstance3D:
	var n := k.node(false); n.layers = Hands.LAYER; n.extra_cull_margin = 0.5
	(parent if parent else self).add_child(n)
	return n

## World position of the muzzle as it appears on screen (the view model has its own field of view).
func muzzle_world() -> Vector3:
	var cam := player.camera; var p := cam.global_transform.affine_inverse() * (global_transform * muzzle)
	var s := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(ToolShapes.VIEW_FOV) * 0.5)
	return cam.global_transform * Vector3(p.x * s, p.y * s, p.z)

## Nearest parent of `n` with this method.
static func owner_with(n: Variant, method: String) -> Node:
	var k := n as Node
	while k:
		if k.has_method(method): return k
		k = k.get_parent()
	return null

func eased(on: bool, dt: float, up := 9.0, down := 5.0) -> void: working = move_toward(working, 1.0 if on else 0.0, dt * (up if on else down))

# ---- shared effects ----------------------------------------------------------------------------------------------
## World-space sparks or chips that follow no one. Set `emitting` and `global_position`.
func particles(amount: int, life: float, mesh_: Mesh, speed: float, gravity: float, spread := 55.0) -> GPUParticles3D:
	var g := GPUParticles3D.new(); g.amount = amount; g.lifetime = life; g.local_coords = false; g.emitting = false; g.top_level = true
	var p := ParticleProcessMaterial.new(); p.direction = Vector3(0, 0, 1); p.spread = spread; p.initial_velocity_min = speed * 0.4; p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0); p.damping_min = 1.5; p.damping_max = 3.0; p.scale_min = 0.4; p.scale_max = 1.2; p.angle_min = -180.0; p.angle_max = 180.0
	p.angular_velocity_min = -300.0; p.angular_velocity_max = 300.0
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.7, 0.8)); c.add_point(Vector2(1, 0)); var ct := CurveTexture.new(); ct.curve = c; p.scale_curve = ct
	if mesh_.has_meta("streak"):                             # sparks fly along their path, they do not tumble
		p.particle_flag_align_y = true; p.angle_min = 0.0; p.angle_max = 0.0; p.angular_velocity_min = 0.0; p.angular_velocity_max = 0.0
	g.process_material = p; g.draw_pass_1 = mesh_; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	add_child(g)
	return g

## A hot streak, long along Y. Fades out within a metre of the eye so nothing flashes across the view.
static func spark_mesh(color: Color, energy: float, size := Vector3(0.004, 0.032, 0.004)) -> Mesh:
	var b := BoxMesh.new(); b.size = size; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy); b.material = m
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER; m.distance_fade_min_distance = 0.35; m.distance_fade_max_distance = 1.0
	b.set_meta("streak", true)
	return b

## A soft additive ray between two world points.
func ray_node(color: Color, energy: float, width: float) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = width; c.bottom_radius = width * 0.6; c.height = 1.0; c.radial_segments = 8; c.rings = 1; c.cap_top = false; c.cap_bottom = false
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 0.75); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_receive_shadows = true
	c.material = m
	var n := MeshInstance3D.new(); n.mesh = c; n.top_level = true; n.visible = false; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n
static func stretch(n: MeshInstance3D, a: Vector3, b: Vector3, width := 1.0) -> void:
	var d := b - a; var l := d.length()
	if l < 0.01: n.visible = false; return
	n.visible = true; n.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d / l)).scaled_local(Vector3(width, l, width)), (a + b) * 0.5)

func glint(color: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.light_color = color; l.omni_range = reach; l.light_energy = 0.0; l.visible = false; l.top_level = true; l.shadow_enabled = false
	add_child(l)
	return l
