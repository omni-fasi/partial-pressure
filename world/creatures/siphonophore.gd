extends "res://world/creatures/long.gd"
## Chain siphonophore: twelve metres of colony drifting at the depth of the wall and the trench. The bells at the front pull it along
## at a crawl; the rest follows the same path, with a lit line hanging from every link. Harmless to a suited diver. It never comes
## shallower than about three hundred metres.
const TOP := -300.0
var _goal_t := 0.0

func ready_() -> void:
	super.ready_(); turn = 0.12; accel = 0.25; clearance = 6.0; look = 9.0; pitch_max = 0.25; want_speed = 0.2; speed = 0.2

func think(dt: float) -> void:
	_goal_t -= dt
	var p := global_position; var floor_y := WorldGen.height(p.x, p.z)
	if _goal_t <= 0.0:
		_goal_t = randf_range(14.0, 30.0); var a := atan2(fwd.x, fwd.z) + randf_range(-0.9, 0.9)
		want_dir = Vector3(sin(a), 0.0, cos(a)); want_speed = randf_range(0.14, 0.26)
	var lo := floor_y + 7.0; var hi := minf(floor_y + 40.0, TOP)
	want_dir.y = clampf((clampf(p.y, lo, maxf(hi, lo)) - p.y) * 0.08, -0.25, 0.25)
	if p.y > TOP + 10.0: want_dir.y = -0.3

func beat() -> float: return 0.5
func amplitude() -> float: return 0.06
