extends Node
## The real game's lander from outside by day at 6, 15 and 30 m, plus its window sides. PNGs go to the scratch folder.
##   SHOT_ONLY=<part of a name> renders only the matching views.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/build/lander_%s.png"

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
	var only: String = OS.get_environment("SHOT_ONLY")
	var s: Structure = Sim.base
	var mid := s.to_world(Vector3(3.75, 3.75, 1.25))
	var stops := {
		"06_se": [mid + Vector3(3.0, 0.5, 5.2), mid + Vector3(0.5, -0.2, 0)],
		"15_se": [mid + Vector3(9, 2, 12), mid],
		"30_se": [mid + Vector3(17, 5, 24), mid],
		"10_nw": [mid + Vector3(-7.5, 1.0, -6.5), mid],
		"06_north": [mid + Vector3(2.0, 0.2, -6.0), mid + Vector3(2.0, 0, 0)],
		"08_top": [mid + Vector3(4.0, 5.0, 6.0), mid],
	}
	if p.get("suit"): p.suit.helmet = true
	if Game.ui: Game.ui.visible = OS.get_environment("SHOT_HUD") != ""
	var hands: Node = p.get("hands")
	if hands is Node3D: (hands as Node3D).visible = false
	for k: String in stops:
		if only != "" and not k.contains(only): continue
		_view(p, stops[k][0], stops[k][1])
		await _frames(90)
		_view(p, stops[k][0], stops[k][1])
		await T.shot(OUT % k, 20)
