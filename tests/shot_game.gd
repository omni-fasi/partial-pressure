extends Node
## A tour of the real game: spawn view, lander from outside, slope, vents, trench. PNGs go to the scratch folder.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/game_%s.png"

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
	if only == "" or only == "spawn":
		await T.shot(OUT % "1_spawn", 30)
	var lander := Vector3(Sim.base.xform.origin.x + 3.0, Sim.base.xform.origin.y + 2.0, Sim.base.xform.origin.z + 3.0)
	var stops := {
		"2_lander": [lander + Vector3(9, 2, 12), lander],
		"3_slope": [Vector3(30, WorldGen.height(30, 330) + 6.0, 330), Vector3(40, WorldGen.height(40, 380) + 2.0, 380)],
	}
	var v: Vector3 = WorldGen.vents()[0]
	stops["4_vents"] = [v + Vector3(14, 7, 14), v + Vector3(0, 3, 0)]
	if Game.sys("sites"):
		for s in Game.sys("sites").list():
			if String(s.id).to_lower().contains("kestrel"):
				stops["5_kestrel"] = [s.pos + Vector3(22, 10, 22), s.pos + Vector3(0, 4, 0)]
	for k in stops:
		if only != "" and not k.contains(only): continue
		_view(p, stops[k][0], stops[k][1])
		if k != "2_lander": p.set_lamp(true)
		if p.get("suit"): p.suit.helmet = true
		await _frames(150)
		_view(p, stops[k][0], stops[k][1])
		await T.shot(OUT % k, 20)
	print("fps ", Engine.get_frames_per_second(), " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " vram MB ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
