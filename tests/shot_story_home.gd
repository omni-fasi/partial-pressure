extends "res://tests/shot_game.gd"
## The lived-in corners of the lander, close up. Same variables as shot_game.gd.
func run() -> void:
	Game.seed_ = int(OS.get_environment("SHOT_SEED")) if OS.get_environment("SHOT_SEED") != "" else 1337
	Game.creative = true; only = OS.get_environment("SHOT_ONLY").split(",", false)
	g = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(120)
	p = Game.player; RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Game.env.set_quality("high"); Game.env.set_reflections("hybrid")
	var ui := Game.sys("ui")
	if ui and "visible" in ui: ui.set("visible", false)
	p.inventory.slots[p.held_slot] = {}; p.inventory.changed.emit()
	var at := func(x: float, y: float, z: float) -> Vector3: return Sim.base.to_world(Vector3(x, 2.5 + y, z))
	var dry := {"lamp": false, "helmet": false}
	await _stop("home_1_jacket", at.call(3.2, 1.6, 0.5), at.call(1.9, 1.1, 2.4), dry)
	await _stop("home_2_flag", at.call(5.4, 1.65, 0.95), at.call(6.8, 1.55, 2.45), dry)
	await _stop("home_3_mugs_photo", at.call(3.6, 1.65, 2.0), at.call(3.6, 1.35, 0.1), dry)
	await _stop("home_4_books", at.call(3.0, 1.55, 0.55), at.call(4.0, 2.05, 2.4), dry)
	T.check(true, "home done"); Game.creative = false
