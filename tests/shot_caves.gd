extends Node
## The caves as the diver sees them: the Sink from the shelf, down its shaft, a gallery under the lamp, the dome's gas from
## below, the remains at the rim, a lava tube with its glow, the tubes' mouth, the Fissure's mouth and its crack.
## A lean stage (seabed, caves, the real sea and light, a camera with the diver's lamp) instead of the whole game, which does
## not fit the test runner's memory while every shader compiles. SHOT_ONLY=<part of a name> renders matching stops.
var T
const OUT := "user://shots/caves/%s.png"

class Stage extends Node3D:
	var sys := {}

var stage: Stage
var cam: Camera3D
var lamp: SpotLight3D

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _view(pos: Vector3, look: Vector3, lit: bool) -> void:
	cam.global_position = pos
	cam.look_at(look, Vector3.UP if absf((look - pos).normalized().y) < 0.98 else Vector3.FORWARD)
	lamp.visible = lit

## Waits for the rock round the eye to finish meshing (at most `limit` seconds).
func _settle(caves: Node, limit: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		await _frames(8)
		var s: Dictionary = caves.stats()
		if int(s.queued) == 0 and int(s.jobs) == 0: break

func _system(id: String, path: String) -> Node:
	if not ResourceLoader.exists(path): return null
	var n: Node = load(path).new(); n.name = id; stage.sys[id] = n; stage.add_child(n)
	return n

func run() -> void:
	Game.seed_ = 1337
	Sim.reset()
	stage = Stage.new(); stage.name = "Stage"; add_child(stage)
	Game.world = stage
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 900.0; cam.fov = 72.0; stage.add_child(cam); cam.current = true
	lamp = SpotLight3D.new(); lamp.position = Vector3(0.07, -0.1, -0.05); lamp.spot_range = 40.0; lamp.spot_angle = 33.0; lamp.spot_angle_attenuation = 0.75
	lamp.spot_attenuation = 0.85; lamp.light_energy = 5.0; lamp.light_color = Color(1.0, 0.95, 0.86); lamp.light_volumetric_fog_energy = 1.4
	lamp.shadow_enabled = true; lamp.shadow_bias = 0.06; cam.add_child(lamp)
	_system("terrain", "res://world/terrain.gd")
	var caves := _system("caves", "res://world/caves/caves.gd")
	var env := _system("env", "res://world/sea_env.gd")
	Game.env = env
	for n: Node in stage.sys.values(): if n.has_method("start"): n.start(true)
	Sim.running = true
	var sink := WorldGen.cave("sink"); var ss: Dictionary = sink.spots
	var tubes := WorldGen.cave("tubes"); var ts: Dictionary = tubes.spots
	var fis := WorldGen.cave("fissure"); var fs: Dictionary = fis.spots
	var C: Vector3 = sink.pos; var dm: Vector3 = ss.line_dir
	var side := dm.cross(Vector3.UP)
	var dome: Vector3 = ss.dome
	var pk: AirPocket = caves.pocket("sink:dome")
	var wl := pk.surface_y() if pk else dome.y + 6.0
	var route: PackedVector3Array = sink.route
	var tr: PackedVector3Array = tubes.route
	var M: Vector3 = fis.pos; var into: Vector3 = fs.into
	var fr: PackedVector3Array = fis.route
	var only: String = OS.get_environment("SHOT_ONLY")
	var stops := [
		["sink_shelf", C - dm * 26.0 - side * 6.0 + Vector3(0, 13.0, 0), C + dm * 3.0 + Vector3(0, -7.0, 0), false],
		["sink_shaft", C - dm * 2.0 + Vector3(0, 4.0, 0), C + dm * 2.0 + Vector3(0, -40.0, 0), true],
		["sink_gallery", route[6] + Vector3(0, 0.6, 0), route[8] + Vector3(0, -0.5, 0), true],
		["sink_dome", dome + side * 4.0 + Vector3(0, wl - dome.y - 3.0, 0), dome - side * 2.0 + Vector3(0, wl - dome.y, 0), true],
		["sink_rim", (ss.remains as Vector3) + dm * 3.0 - side * 3.0 + Vector3(0, 2.2, 0), (ss.remains as Vector3) + Vector3(0, 0.2, 0), true],
		["tubes_glow", tr[2].lerp(tr[3], 0.35) + Vector3(0, 0.4, 0), tr[3] + Vector3(0, -1.0, 0), true],
		["tubes_mouth", (ts.mouth as Vector3) - (ts.into as Vector3) * 18.0 + Vector3(0, 5.0, 0), (ts.mouth as Vector3) + (ts.into as Vector3) * 4.0 + Vector3(0, -2.0, 0), true],
		["fissure_mouth", M - into * 16.0 + Vector3(0, 4.0, 0), M + into * 4.0 + Vector3(0, -2.0, 0), true],
		["fissure_crack", fr[1] + Vector3(0, 1.0, 0), fr[2], true],
	]
	for s: Array in stops:
		if only != "" and not String(s[0]).contains(only): continue
		_view(s[1], s[2], s[3])
		await _frames(4)
		await _settle(caves, 30.0)
		await _frames(20)
		print("  %s at %s, inside %s, %s" % [s[0], s[1], caves.inside(s[1]), caves.stats()])
		await T.shot(OUT % s[0], 20)
	T.check(true, "shots taken")
	Game.world = null; Game.env = null
	stage.queue_free()
