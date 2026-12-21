extends Node
## Worker-thread hygiene of the seabed: builds every rock shape and many ground tiles on all cores at once, again and again.
var T

func run() -> void:
	WorldGen.setup(1337)
	var Terrain: GDScript = load("res://world/terrain.gd")
	Terrain._make_shapes()
	var kinds := WorldGen.Form.size() + 1
	var t0 := Time.get_ticks_msec()
	for i in kinds * 3: Terrain._form_arrays(i / 3, i % 3, Terrain._form_tools(i / 3, i % 3))
	print("  rock shapes one by one: %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec(); var rounds := 0
	while Time.get_ticks_msec() - t0 < 12000:
		var tools: Array = []
		for i in kinds * 3: tools.append(Terrain._form_tools(i / 3, i % 3))
		var raw := []; raw.resize(kinds * 3)
		var id := WorkerThreadPool.add_group_task(func(i: int) -> void: raw[i] = Terrain._form_arrays(i / 3, i % 3, tools[i]), raw.size())
		var tiles := []; tiles.resize(24)
		var id2 := WorkerThreadPool.add_group_task(func(i: int) -> void: tiles[i] = Terrain._tile_arrays(Vector3i(i % 4, rounds * 3 + i, i)), tiles.size())
		WorkerThreadPool.wait_for_group_task_completion(id); WorkerThreadPool.wait_for_group_task_completion(id2)
		rounds += 1
		if raw.any(func(a: Variant) -> bool: return not (a is Array) or (a as Array).size() != Mesh.ARRAY_MAX): T.check(false, "a shape came back empty"); return
	print("  %d rounds of every shape and 24 tiles on all cores" % rounds)
	T.check(rounds > 3, "threaded shape building survives %d rounds" % rounds)
