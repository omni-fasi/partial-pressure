extends Node
## Caves (rim debug shots).
var T
class Stage extends Node3D:
	var sys := {}
func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func run() -> void:
	Game.seed_ = 1337
	Sim.reset()
	var stage := Stage.new(); add_child(stage); Game.world = stage
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 600.0; stage.add_child(cam); cam.current = true
	for id: String in ["terrain", "caves", "env"]:
		var n: Node = load({"terrain": "res://world/terrain.gd", "caves": "res://world/caves/caves.gd", "env": "res://world/sea_env.gd"}[id]).new()
		n.name = id; stage.sys[id] = n; stage.add_child(n)
	Game.env = stage.sys.env
	for n: Node in stage.sys.values(): if n.has_method("start"): n.start(true)
	var C: Vector3 = WorldGen.cave("sink").pos
	var e := Vector3(C.x + 9.5, WorldGen.height(C.x + 9.5, C.z), C.z)
	cam.global_position = e + Vector3(0, 7.0, 0.01); cam.look_at(e, Vector3.FORWARD)
	var caves: Node = stage.sys.caves
	for i in 40:
		await _frames(8)
		var s: Dictionary = caves.stats()
		if int(s.queued) == 0 and int(s.jobs) == 0: break
	await _frames(20)
	await T.shot("user://shots/caves/dbg_rim.png", 10)
	for c in caves._chunks.values(): if c.ground: c.ground.visible = false
	await T.shot("user://shots/caves/dbg_nopatch.png", 10)
	for c in caves._chunks.values(): if c.ground: c.ground.visible = true
	stage.sys.terrain.visible = false
	await T.shot("user://shots/caves/dbg_noterrain.png", 10)
	T.check(true, "shots")
	Game.world = null; Game.env = null
