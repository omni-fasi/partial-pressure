class_name FlareBurn
extends RigidBody3D
## A burning flare: red light for two minutes. In group "flares" so creatures can shy away from it.

const LIFE := 120.0
var left := LIFE
var _light: OmniLight3D
var _core: StandardMaterial3D
var _bubbles: GPUParticles3D
var _t := randf() * 10.0

func _ready() -> void:
	add_to_group("flares"); mass = 0.4; collision_layer = Defs.L_ITEM; collision_mask = Defs.L_TERRAIN | Defs.L_STRUCTURE; gravity_scale = 0.16; linear_damp = 1.3; angular_damp = 1.0
	angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)); continuous_cd = true
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = 0.02; s.height = 0.22; c.shape = s; add_child(c)
	var k := MeshKit.new(); ToolFlare.shell(k, ToolShapes.world)
	_core = Mats.glow(Color(1.0, 0.30, 0.18), 3.0).duplicate(); k.sphere(0.024, Vector3(0, 0.150, 0), _core, 10); add_child(k.node(false))
	_light = OmniLight3D.new(); _light.position.y = 0.22; _light.light_color = Color(1.0, 0.36, 0.22); _light.omni_range = 17.0; _light.omni_attenuation = 1.2; _light.light_volumetric_fog_energy = 1.0; add_child(_light)
	_bubbles = GPUParticles3D.new(); _bubbles.amount = 26; _bubbles.lifetime = 2.2; _bubbles.position.y = 0.16; _bubbles.local_coords = false
	var p := ParticleProcessMaterial.new(); p.direction = Vector3.UP; p.spread = 22.0; p.initial_velocity_min = 0.4; p.initial_velocity_max = 1.1; p.gravity = Vector3(0, 0.9, 0); p.scale_min = 0.4; p.scale_max = 1.5
	_bubbles.process_material = p; var b := SphereMesh.new(); b.radius = 0.011; b.height = 0.022; b.radial_segments = 8; b.rings = 4
	var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.75, 0.66, 0.45); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.1; b.material = m; _bubbles.draw_pass_1 = b; add_child(_bubbles)

func _process(dt: float) -> void:
	_t += dt; left -= dt
	if left <= -2.5: queue_free(); return
	var f := clampf(left / 8.0, 0.0, 1.0) * (0.85 + 0.15 * sin(_t * 23.0) * sin(_t * 9.7 + 2.0))
	_light.light_energy = 2.8 * f; _core.emission_energy_multiplier = 9.0 * f; _bubbles.emitting = left > 0.0
	_light.visible = left > 0.0
