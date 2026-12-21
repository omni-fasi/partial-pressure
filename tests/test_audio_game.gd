extends Node
## Machine hum in the real game: the lander's running machines get a loop each, audible beside them, silent far away, dull through the hull.
## Levels are read from a capture effect on the Machines bus, after 3D attenuation and the bus low-pass: what a player hears.
var T
var _cap: AudioEffectCapture
var _bus := -1

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

## RMS in dBFS of the Machines bus over `secs`.
func _level(secs: float) -> float:
	var sum := 0.0; var n := 0; var t := 0.0
	_cap.clear_buffer()
	while t < secs:
		await get_tree().process_frame; t += get_process_delta_time()
		var b := _cap.get_buffer(_cap.get_frames_available())
		for v in b: sum += v.x * v.x + v.y * v.y; n += 2
	return 10.0 * log(maxf(sum / maxf(n, 1), 1e-12)) / log(10.0)

func _listen_at(pos: Vector3) -> float:
	var p: Node3D = Game.player
	p.teleport(pos); p.velocity = Vector3.ZERO
	await _frames(40)       # loops fade (0.2 s), muffle ramps (3/s) and the 0.35 s retarget tick
	p.teleport(pos); p.velocity = Vector3.ZERO
	await _frames(30)
	return await _level(0.6)

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate()
	add_child(g)
	await _frames(240)
	_bus = AudioServer.get_bus_index("Machines")
	_cap = AudioEffectCapture.new(); _cap.buffer_length = 0.5
	AudioServer.add_bus_effect(_bus, _cap)
	var p: Node3D = Game.player
	var scrub: Device; var batt: Device; var lamp: Device; var fab: Device
	for d: Device in Sim.base.devices.values():
		match d.def_id:
			"scrubber_lime": scrub = d
			"battery_small": batt = d
			"light_ceiling": lamp = d
			"fabricator": fab = d
	T.check(scrub != null and batt != null and lamp != null and fab != null, "lander has scrubber, battery, lamp, fabricator")
	if scrub == null or fab == null: return
	# the lander's own machines are all running except the fabricator, which waits for a job: make it work for the test
	fab.active = true
	Sfx._update_machines()
	for d: Device in [scrub, batt, lamp, fab]:
		var l: AudioStreamPlayer3D = Sfx._mach.get(d)
		T.check(l != null and is_instance_valid(l) and l.playing, "hum attached: " + d.def_id)
		if l != null:
			T.check(l.get_parent() == d.structure.body.device_node(d.uid), "hum sits on the device node: " + d.def_id)
			T.check(l.stream is AudioStreamOggVorbis and (l.stream as AudioStreamOggVorbis).loop, "hum loops: " + d.def_id)
	T.check(Sfx._loops.size() <= Sfx.MAX_LOOPS, "loop cap")

	var floor_y := batt.world_pos().y + 0.1                    # feet on the lander floor
	var at := Vector3(scrub.world_pos().x + 1.3, floor_y, 1.2)
	var near := await _listen_at(at)
	var room := await _listen_at(at + Vector3(4.0, 0.0, 0.0))
	T.check(Sim.sample(at + Vector3(0, 1.4, 0)).comp != null, "the test spot is inside the lander")
	# open sea just outside the hull, then well away
	var out := at + Vector3(0, 0.6, 0)
	for i in 60:
		out.z -= 0.25
		if Sim.sample(out).comp == null: break
	out.z -= 1.0
	var outside := await _listen_at(out + Vector3(0, -0.6, 0))
	var far := await _listen_at(at + Vector3(0.0, 0.0, -90.0))
	print("LEVELS near %.1f  room %.1f  outside %.1f  far %.1f dBFS" % [near, room, outside, far])
	T.check(near > -60.0, "hum audible beside the machine (%.1f dBFS)" % near)
	T.check(near > room + 1.0, "quieter across the room (%.1f vs %.1f)" % [near, room])
	T.check(outside < room - 8.0, "dull and quiet from outside the hull (%.1f vs %.1f)" % [outside, room])
	T.check(far < -90.0 and far < near - 40.0, "silent far away (%.1f)" % far)

	# a machine that stops, stops: its hum leaves with a fade, and a switched-off one never starts
	fab.active = false; scrub.on = false; scrub.active = false
	Sfx._update_machines(); await _frames(2)
	T.check(not Sfx._mach.has(fab) and not Sfx._mach.has(scrub), "stopped machines lose their hum")
	AudioServer.remove_bus_effect(_bus, AudioServer.get_bus_effect_count(_bus) - 1)
