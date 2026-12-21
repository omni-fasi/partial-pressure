extends Node
## A boat parked in a kelp forest in the real game: nothing may grow inside its cabin, and the forest stands round it.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/life/kelp_%s.png"
const Plans := preload("res://vehicles/templates.gd")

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
	await _frames(120)
	var f: Node = Game.sys("flora"); var p: Node3D = Game.player
	var best := Vector3.ZERO; var most := 0
	for x in range(-6, 7): for z in range(-6, 7):                               # the thickest kelp near the start
		var a: Dictionary = f._lay_out(Vector3i(0, x, z))
		if a.has("kelp") and int(a.kelp.n) > most:
			most = a.kelp.n; var sum := Vector3.ZERO
			for q: Vector3 in a.kelp.pos: sum += q
			best = sum / float(a.kelp.n)
	var at := Vector3(best.x, WorldGen.height(best.x, best.z) + 0.4, best.z)
	var s := Sim.add_structure("sub", "MINNOW", Transform3D(Basis(Vector3.UP, 0.5), at)); Plans.build(s, "MINNOW")
	await _frames(5)
	var b: Node = Game.sys("subs").body_of(s) if Game.sys("subs") else null
	if b: b.clamped = true
	var cells: Array = s.cell_comp.keys(); var mid := Vector3.ZERO
	for c: Vector3i in cells: mid += Structure.cell_center(c)
	mid /= maxf(cells.size(), 1.0)
	var inside := s.to_world(mid + Vector3(0, -0.4, 0))
	_view(p, at + Vector3(10, 4, 10), s.to_world(mid)); p.set_lamp(true)
	await _frames(150)
	_view(p, at + Vector3(10, 4, 10), s.to_world(mid)); await T.shot(OUT % "outside", 10)
	_view(p, inside, inside + s.xform.basis * Vector3(0.3, -0.35, -1.0)); await _frames(90)
	_view(p, inside, inside + s.xform.basis * Vector3(0.3, -0.35, -1.0)); await T.shot(OUT % "inside", 10)
	var shown := 0
	for patch in f._patches.values():
		for id: String in patch.kinds:
			var e: Dictionary = patch.kinds[id]
			for i: int in e.n:
				for k in 12:
					if s.cell_comp.has(Structure.cell_of(s.to_local((e.pos[i] as Vector3) + Vector3.UP * minf(e.h[i], 8.0) * k / 11.0))):
						if e.buf[i * 16 + 14] > 0.0: shown += 1
						break
	print("  kelp in this tile: %d, rooms %d, plants showing inside: %d" % [most, cells.size(), shown])
	T.check(shown == 0, "no plant shows inside the boat")
