extends Node
## Starts the real game scene headless, lets it run, and reports errors from any system.
var T
func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	for i in 180: await get_tree().physics_frame
	print("  systems: ", g.sys.keys())
	T.check(Sim.time > 1.0, "simulation runs"); T.check(Game.state == Game.State.PLAYING, "state is PLAYING")
	if Game.player:
		T.check(Game.save_game("boottest"), "saves"); T.check(not Game.read_save("boottest").is_empty(), "save reads back")
		DirAccess.remove_absolute(Game.save_path("boottest"))
	g.queue_free()
