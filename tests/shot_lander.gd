extends "res://tests/shot_game.gd"
## Every part of the starter lander, from inside, as a new game shows it. Same variables as shot_game.gd.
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
	await _stop("lander_1_length_from_pool", at.call(0.45, 1.65, 2.05), at.call(7.0, 1.0, 0.9), dry)
	await _stop("lander_2_length_from_workshop", at.call(6.0, 1.65, 1.9), at.call(0.3, 1.0, 1.0), dry)
	await _stop("lander_3_living", at.call(2.35, 1.65, 1.55), at.call(4.0, 1.0, 0.1), dry)
	await _stop("lander_4_fabricator", at.call(3.75, 1.65, 0.6), at.call(3.75, 0.9, 2.5), dry)
	await _stop("lander_5_workshop", at.call(4.9, 1.65, 1.2), at.call(7.4, 0.8, 1.25), dry)
	await _stop("lander_6_pool", at.call(2.7, 1.65, 1.3), at.call(0.6, 0.1, 1.25), dry)
	T.check(true, "lander done"); Game.creative = false
