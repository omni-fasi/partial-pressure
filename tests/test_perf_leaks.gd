extends Node
## Objects that outlive what they belong to. Plays two short sessions of the real game scene (a built base, a boat, machines and lines
## taken away again) and checks that every structure, machine, line and net is freed, and that the object count does not grow per session.
var T
const BigBase := preload("res://tests/perf_base.gd")
const Plans := preload("res://vehicles/templates.gd")

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

static func _counts() -> Dictionary:
	return {"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)}

## One session: returns weak references to the simulation objects it made, by kind.
func _session(n: int) -> Dictionary:
	Game.seed_ = 1337 + n; Game.pending_load = {}
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(40)
	BigBase.build(Sim.base)
	var at := Sim.base.to_world(Structure.cell_center(BigBase.LO + Vector3i(4, 1, 9)))
	var sub := Sim.add_structure("sub", "MINNOW", Transform3D(Basis.IDENTITY, at)); Plans.build(sub, "MINNOW")
	await _frames(40)
	var weak := {"structure": [], "device": [], "line": [], "net": [], "room": [], "removed": []}
	# take things away while playing: they must go within seconds, not when the game ends
	var gone := 0
	for d: Device in Sim.base.devices.values():
		if d.def_id == "light_ceiling" and gone < 3: weak.removed.append(weakref(d)); Sim.base.remove_device(d.uid); gone += 1
	for l: Line in Sim.base.lines.values().slice(0, 3): weak.removed.append(weakref(l)); Sim.base.remove_line(l.uid)
	var second := Sim.add_structure("sub", "HERRING", Transform3D(Basis.IDENTITY, at + Vector3(12, 0, 0))); Plans.build(second, "HERRING")
	await _frames(20)
	weak.removed.append(weakref(second))
	for d: Device in second.devices.values(): weak.removed.append(weakref(d))
	Sim.remove_structure(second); second = null
	for i in 12:                                    # lists that are refilled now and then (machine history, sound) let go within seconds
		await _frames(30)
		if weak.removed.all(func(w: WeakRef) -> bool: return w.get_ref() == null): break
	for s: Structure in Sim.structures.values():
		weak.structure.append(weakref(s))
		for d: Device in s.devices.values(): weak.device.append(weakref(d))
		for l: Line in s.lines.values(): weak.line.append(weakref(l))
		for nt: Net in s.nets: weak.net.append(weakref(nt))
		for c: Compartment in s.compartments: weak.room.append(weakref(c))
	var alive := 0; var who := {}
	for w: WeakRef in weak.removed:
		var o: Object = w.get_ref()
		if o == null: continue
		alive += 1; var k: String = (o.def_id if o is Device else o.get_class() if not o.get_script() else (o.get_script() as Script).resource_path.get_file())
		who[k] = who.get(k, 0) + 1
	if alive > 0: print("  still alive: ", who)
	T.check(alive == 0, "session %d: machines, lines and a boat taken away during play are freed (%d of %d still alive)" % [n, alive, weak.removed.size()])
	g.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	return weak

func run() -> void:
	var start := _counts()
	var w1: Dictionary = await _session(1)
	Sim.reset(); await _frames(45)                  # what the next game does first; sound lets go of running machines within 0.5 s
	for kind: String in ["structure", "device", "line", "net", "room"]:
		var alive := 0
		for w: WeakRef in w1[kind]: if w.get_ref() != null: alive += 1
		T.check(alive == 0, "after the game ends and the next one starts, no %s of it is left (%d of %d alive)" % [kind, alive, w1[kind].size()])
	w1.clear(); var mid := _counts()                # the weak references are objects themselves, some 370 a session: not the game's
	var w2: Dictionary = await _session(2); w2.clear()
	Sim.reset(); await _frames(45)
	var end := _counts()
	print("  objects: start %s, after one session %s, after two %s" % [start, mid, end])
	var grow: float = end.objects - mid.objects
	T.check(grow < 100, "a second session leaves no more objects behind than the first (%d more)" % grow)
	T.check(end.orphans <= start.orphans + 4, "no nodes are left outside the tree (%d orphans, %d at the start)" % [end.orphans, start.orphans])
	if end.orphans > start.orphans: Node.print_orphan_nodes()
