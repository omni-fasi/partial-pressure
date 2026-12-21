extends Node
## Thread stress in the real game: the diver is thrown round the whole map for most of a minute, far jumps and fast
## sub-like runs mixed, while terrain, flora, ore and fauna stream on their workers. Rendered (tools/gd shot) it also
## exercises tiles, rocks, stones and smokers; headless (tools/gd test) only the data side. STRESS_SECONDS overrides 50.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/terrain/stress_%s.png"

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	for i in 60: await get_tree().process_frame
	var p: Node3D = Game.player; var terrain: Node = Game.sys("terrain"); var flora: Node = Game.sys("flora")
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	var spots: Array[Vector3] = [Vector3(0, -22, 0)]
	for v in WorldGen.vents(): spots.append(v + Vector3(6, 4, 6))
	for z in range(140, 1400, 120): var c := WorldGen.canyon(z); spots.append(Vector3(c.x, WorldGen.height(c.x, z) + 5.0, z))
	var secs := float(OS.get_environment("STRESS_SECONDS")) if OS.has_environment("STRESS_SECONDS") else 50.0
	var t0 := Time.get_ticks_msec(); var jumps := 0; var runs := 0; var frames := 0; var worst := 0; var slow := 0; var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		var to: Vector3
		if rng.randf() < 0.35: to = spots[rng.randi() % spots.size()]
		else:
			var x := rng.randf_range(-1150.0, 1150.0); var z := rng.randf_range(-480.0, 1880.0); to = Vector3(x, WorldGen.height(x, z) + rng.randf_range(1.5, 30.0), z)
		p.teleport(to); p.rotation.y = rng.randf() * TAU; jumps += 1
		var hold := rng.randi_range(2, 25)
		if rng.randf() < 0.3:                                                    # a fast run: 25 m a frame, too little for a catch-up
			runs += 1; var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
			for i in hold:
				var q := p.global_position + dir * 25.0; q.y = maxf(WorldGen.height(q.x, q.z) + 3.0, minf(q.y, -9.0)); p.teleport(q)
				await get_tree().process_frame; frames += 1
		else:
			for i in hold: await get_tree().process_frame; frames += 1
		var now := Time.get_ticks_usec(); worst = maxi(worst, now - last); slow += int(now - last > 1500000); last = now
	print("  %d jumps, %d fast runs, %d frames in %.0f s; slowest stop %.0f ms" % [jumps, runs, frames, (Time.get_ticks_msec() - t0) / 1000.0, worst / 1000.0])
	T.check(jumps > 40, "the diver was thrown round the map %d times" % jumps)
	# settle at a vent and make sure everything drains and the ground holds
	var v: Vector3 = WorldGen.vents()[0]; p.teleport(v + Vector3(12, 3, 12))
	for i in 240: await get_tree().physics_frame
	T.check(terrain._tasks.is_empty() and terrain._queue.is_empty(), "terrain work drains (%d tasks, %d queued)" % [terrain._tasks.size(), terrain._queue.size()])
	if flora: T.check(flora._jobs.is_empty(), "flora work drains (%d)" % flora._jobs.size())
	var h := WorldGen.height(p.global_position.x, p.global_position.z)
	T.check(p.global_position.y > h - 0.3, "the diver is still above the seabed (%.1f over it)" % (p.global_position.y - h))
	T.check(terrain.is_solid_at(p.global_position), "ground is solid where the diver stopped")
	if DisplayServer.get_name() != "headless":
		p.rotation.y = atan2(-(v.x - p.global_position.x), -(v.z - p.global_position.z)); p.set("_pitch", -0.15)
		await T.shot(OUT % "vent", 30)
