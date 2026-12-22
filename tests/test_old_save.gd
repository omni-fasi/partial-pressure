extends Node
## A save the game of round 3 (commit b705d61) wrote: the lander, five big machines, a labelled locker, both yard boats. tests/data/round3.sum is
## what stood in it. Everything is still there, every machine is finished, the boats run, the lockers and pockets hold what they held.
var T
func run() -> void:
	var knew: Dictionary = Game.known.duplicate(true)
	var base := "res://tests/data/"
	var d := Game._read_file(base + "round3.ppsave"); T.check(not d.is_empty(), "reads"); if d.is_empty(): return
	var sum: Dictionary = FileAccess.open(base + "round3.sum", FileAccess.READ).get_var()
	Game.seed_ = d.seed; Game.difficulty = d.difficulty; Game.creative = d.creative; Game.flags = d.flags; Game.known = d.get("known", {}); Game.pending_load = d
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); for i in 180: await get_tree().physics_frame
	var n := 0; var twelve := {}
	for e: Array in sum.devs:
		var s: Structure = Sim.structures.get(e[0]); var x: Device = s.devices.get(e[1]) if s else null
		T.check(x != null and x.def_id == e[2] and x.label == e[3], "still there: %s" % [e]); if x == null: continue
		T.check(x.finished() and x.fit == Assembly.standard_fit(x.def_id), "%s finished %s" % [x.def_id, x.fit]); n += 1; if Assembly.is_assembly(x.def_id): twelve[x.def_id] = true
		if x.def_id == "helm": T.check(x.state.started and x.settings.paint == "orange", "boat started")
		if sum.inv.has("%d %d" % [e[0], e[1]]): T.check(x.inventory().to_data() == sum.inv["%d %d" % [e[0], e[1]]], "locker %s" % e[3])
		if x.def_id == "locker" and e[3] == "Metal": T.check(Stores.label_of(x) == "Metal", "its old name is a label")
	print("  devices ", n, " assemblies ", twelve.keys(), " panels ", Sim.base.panels.size(), "/", sum.panels, " lines ", Sim.base.lines.size(), "/", sum.lines)
	T.check(Sim.base.panels.size() == sum.panels and Sim.base.lines.size() == sum.lines, "plates and lines"); T.check(Game.player.inventory.to_data() == sum.pockets, "pockets: %s / %s" % [Game.player.inventory.to_data(), sum.pockets])
	var fab: Array = Sim.base.devices.values().filter(func(x: Device) -> bool: return x.def_id == "fabricator"); T.check(fab.size() == 1 and (fab[0] as Device).powered > 0.5, "the fabricator has power")
	T.check(twelve.size() == 11, "eleven of the twelve were in it: %d" % twelve.size()); g.queue_free(); await get_tree().process_frame; Game.known = knew; Game.flags = {}
