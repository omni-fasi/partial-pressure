extends Creature
## Single fish and rays. They wander near the ground, hold still, look at lamps, and bolt from anything quick or loud.
## Move slowly and they can be taken by hand.
var _goal_t := 0.0
var _fear := 0.0
var _home := Vector3.ZERO
var _rest := false
var _ray := false

func ready_() -> void:
	_ray = creature_id == "ray"; _home = global_position; turn = 2.6 if not _ray else 0.7; accel = 5.0 if not _ray else 1.2; clearance = info.get("low", 0.5); look = 2.6 if not _ray else 6.0; speed = 0.3

func think(dt: float) -> void:
	_goal_t -= dt; _fear = maxf(0.0, _fear - dt)
	var calm: float = info.speed[0]; var quick: float = info.speed[1]
	if _fear > 0.0: want_speed = quick * minf(1.0, 0.45 + _fear * 0.5)
	else:
		var s: Vector3 = fauna.fright(global_position, info.get("shy", 1.0))
		if s != Vector3.ZERO: startle(s)
		elif _goal_t <= 0.0: _choose(calm)
	jaw = 0.03 + 0.03 * sin(phase * 0.35)

func startle(from: Vector3) -> void:
	_fear = randf_range(1.4, 2.6); _rest = false; _goal_t = _fear; var away := global_position - from; away.y *= 0.35
	want_dir = (away.normalized() + Vector3(randf() - 0.5, randf() * 0.3, randf() - 0.5) * 0.9).normalized(); accel = 14.0 if not _ray else 3.0; turn = 7.0 if not _ray else 1.1

func _choose(calm: float) -> void:
	accel = 2.0 if not _ray else 0.8; turn = 2.2 if not _ray else 0.6
	_rest = not _ray and randf() < 0.35; _goal_t = randf_range(2.0, 6.0) if not _ray else randf_range(6.0, 14.0)
	if _rest: want_speed = calm * 0.12; return
	var p := global_position; var home := _home - p; home.y = 0.0; var t := randf() * TAU
	var goal := p + Vector3(cos(t), 0, sin(t)) * (5.0 if not _ray else 20.0) + home * (0.35 if home.length() > 14.0 else 0.0)
	var eye: Node3D = fauna.diver()
	if eye and eye.get("lamp_on") and info.get("nosy", false) and dist < 12.0 and randf() < 0.6: goal = eye.global_position + (p - eye.global_position).normalized() * 1.9 + Vector3.UP
	else: goal.y = WorldGen.height(goal.x, goal.z) + randf_range(info.get("low", 0.5), info.get("high", 3.0))
	want_dir = (goal - p).normalized(); want_speed = calm * randf_range(0.7, 1.3)
	if _ray: _home = _home.lerp(p, 0.3)

func on_hurt(_damage: float, from: Node) -> void: startle(from.global_position if from is Node3D else global_position + fwd)

func interact_info(_player: Node) -> Dictionary:
	if dead or _ray: return {}
	return {"title": info.name, "lines": ["Bolting"] if _fear > 0.0 else ["Edible. It bolts if you rush it."], "actions": [{"action": "interact", "text": "Grab"}]}
func interact(player: Node, action: String) -> void:
	if action != "interact" or dead: return
	if _fear > 0.0 or randf() < 0.12: startle(player.global_position); Events.toast.emit("It slipped away.", "info"); return
	dead = true; collision_layer = 0; leaving = true; fade = minf(fade, 0.2); fauna.on_death(self); player.give("raw_fish", info.get("food", 1)); Sfx.play("pickup", global_position)
