extends "res://tests/shot_game.gd"
func run() -> void:
	Game.seed_ = 1337; Game.creative = true
	g = load("res://main/game.tscn").instantiate(); add_child(g); await _frames(120)
	p = Game.player; p.suit.helmet = false
	for spot: Array in [["teleport into fabricator", Vector3(3.7, 1.65, 2.0)], ["free floor", Vector3(3.7, 1.65, 1.1)]]:
		var e: Vector3 = Sim.base.to_world(Vector3(0, 2.5, 0) + (spot[1] as Vector3))
		_view(e, e + Vector3(0, -0.3, -2)); print("-- ", spot[0])
		for i in 14:
			await _frames(6)
			var m: Medium = p.medium
			print("  eye %s lens %.2f was_wet %s medium wet %s comp %s" % [p.eye_pos().snapped(Vector3.ONE * 0.01), Game.env._lens, Game.env._was_wet, m.wet, m.comp.name if m.comp else "-"])
	Game.creative = false; T.check(true, "done")
