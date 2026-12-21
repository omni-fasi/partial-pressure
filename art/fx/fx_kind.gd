extends GPUParticles3D
## One pooled particle system. A fixed ring of particles lives on the GPU and callers spawn into it with `spawn`, so a burst
## costs a handful of calls and no allocation. A per-frame budget stops a runaway caller from flooding it.
## Look: art/shaders/fx_particle.gdshader. Per particle: tint in COLOR.rgb, size factor in COLOR.a.

const SHADER := preload("res://art/shaders/fx_particle.gdshader")
const FLAGS := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR
static var _quad: QuadMesh

var kind_id := ""
var budget := 140                          ## spawns per frame at most
var spawned := 0                           ## since the start, for tests
var _spent := 0
var _mat: ShaderMaterial

## cfg: amount, life, grav (Vector3), damp (Vector2), turb (Vector3: strength, scale, influence), order (bool: sort by depth), shader (Dictionary of uniforms)
func setup(id: String, cfg: Dictionary) -> void:
	kind_id = id; name = id
	amount = int(cfg.amount); lifetime = float(cfg.life); local_coords = false; emitting = false
	explosiveness = 0.0; fixed_fps = 0; interpolate = true; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH if cfg.get("order", true) else GPUParticles3D.DRAW_ORDER_INDEX
	visibility_aabb = AABB(Vector3(-1400, -500, -700), Vector3(2800, 560, 2800))
	var m := ParticleProcessMaterial.new()
	m.gravity = cfg.get("grav", Vector3.ZERO)
	var dmp: Vector2 = cfg.get("damp", Vector2.ZERO); m.damping_min = dmp.x; m.damping_max = dmp.y
	m.particle_flag_align_y = int(cfg.shader.get("style", 0)) >= 2
	var tb: Vector3 = cfg.get("turb", Vector3.ZERO)
	if tb.x > 0.0:
		m.turbulence_enabled = true; m.turbulence_noise_strength = tb.x; m.turbulence_noise_scale = tb.y
		m.turbulence_influence_min = tb.z * 0.5; m.turbulence_influence_max = tb.z
	process_material = m
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	for k: String in cfg.shader: _mat.set_shader_parameter(k, cfg.shader[k])
	if _quad == null: _quad = QuadMesh.new(); _quad.size = Vector2.ONE
	draw_pass_1 = _quad; material_override = _mat

func set_param(k: String, v: Variant) -> void: _mat.set_shader_parameter(k, v)
func new_frame() -> void: _spent = 0
func room() -> bool: return _spent < budget

## One particle. `size` multiplies the kind's base size.
func spawn(pos: Vector3, vel: Vector3, tint: Color, size := 1.0) -> void:
	if _spent >= budget: return
	_spent += 1; spawned += 1
	emit_particle(Transform3D(Basis.IDENTITY, pos), vel, Color(tint.r, tint.g, tint.b, size), Color(0, 0, 0, 0), FLAGS)
