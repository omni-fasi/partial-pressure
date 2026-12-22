extends Creature
## Black angler. Hangs in open water below the vents with its rod held over its mouth and the light at the end twitching. Too
## small to matter to a diver; it turns slowly away from anything bigger than its mouth. The light is the eeriest thing down here.
var _lamp: OmniLight3D
var _halo: MeshInstance3D
var _goal_t := 0.0
var _twitch := 0.0
var _seed := randf() * 50.0
var _shy := 0.0

func ready_() -> void:
	turn = 0.5; accel = 0.4; clearance = 2.0; look = 3.0; pitch_max = 0.3; speed = 0.05
	_halo = fauna.make_halo(Color(0.55, 1.0, 0.85), 0.55); _halo.position = model.lure; add_child(_halo)
	_lamp = OmniLight3D.new(); _lamp.light_color = Color(0.55, 1.0, 0.85); _lamp.omni_range = 1.8; _lamp.light_energy = 0.0; _lamp.shadow_enabled = false; _lamp.light_volumetric_fog_energy = 0.4; _lamp.position = model.lure + Vector3(0, 0, 0.03); add_child(_lamp)

func think(dt: float) -> void:
	_goal_t -= dt; _twitch = maxf(0.0, _twitch - dt * 2.5)
	if randf() < dt * 0.25: _twitch = 1.0                                             # the lure jerks, as if something small were on it
	var d: Node3D = fauna.diver(); var r := d.global_position.distance_to(global_position) if d else INF
	_shy = move_toward(_shy, 1.0 if r < 3.2 else 0.0, dt * 0.5)
	if _shy > 0.2 and d:
		var away := global_position - d.global_position; away.y *= 0.2; want_dir = away.normalized(); want_speed = 0.35
	elif _goal_t <= 0.0:
		_goal_t = randf_range(5.0, 12.0); want_speed = randf_range(0.0, 0.12); var g := global_position; var floor_y := WorldGen.height(g.x, g.z)
		want_dir = Vector3(randf() - 0.5, clampf((floor_y + randf_range(4.0, 12.0) - g.y) * 0.1, -0.3, 0.3), randf() - 0.5).normalized()
	jaw = 0.18 + 0.05 * sin(phase * 0.3)
	glow = clampf(0.55 + 0.25 * sin(Sim.time * 1.3 + _seed) * sin(Sim.time * 0.37 + _seed * 2.0) + 0.6 * _twitch, 0.0, 1.4)

func pose(dt: float) -> void:
	super.pose(dt); var on := not dead and fade > 0.05
	_halo.set_instance_shader_parameter(&"power", glow * fade * 0.7 if on else 0.0)
	_lamp.light_energy = glow * fade * 0.45 if on and dist < 22.0 else 0.0; _lamp.visible = _lamp.light_energy > 0.02

func beat() -> float: return 1.6 + speed * 6.0
func amplitude() -> float: return 0.006 + speed * 0.03
