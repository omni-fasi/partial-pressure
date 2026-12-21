extends Node
## Lander interior in the real game: spawn view and the opposite side of the room.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/art_%s.png"

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	await _frames(200)
	var p: Node3D = Game.player
	print("player ", p.global_position)
	for d in Sim.base.devices.values() if Sim.base.devices is Dictionary else Sim.base.devices:
		print("dev ", d.def_id, " ", Sim.base.xform * d.xform.origin, " ", d.status)
	await T.shot(OUT % "spawn", 20)
	var o := p.global_position
	var dirs := {"a": Vector3(1, 0, 0), "b": Vector3(-1, 0, 0), "c": Vector3(0, 0, 1), "d": Vector3(0, 0, -1)}
	for k in dirs:
		_view(p, o, o + dirs[k] * 4.0 + Vector3(0, 0.0, 0))
		await _frames(30)
		await T.shot(OUT % k, 20)
