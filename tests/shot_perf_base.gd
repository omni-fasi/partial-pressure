extends Node
## Inside a big built base in the real game: what each machine model costs per frame, and what the lights and shadows cost the GPU.
## Prints PERF lines; a picture of the view goes to the scratch folder.
var T
const DIR := "/tmp/claude-1000/s/906258323848/scratchpad/perf/"
const Probe := preload("res://tests/perf_probe.gd")
const BigBase := preload("res://tests/perf_base.gd")
var sun_off := false

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _process(_dt: float) -> void:
	if sun_off and Game.env and Game.env.get("sun"): Game.env.sun.shadow_enabled = false

var _seen := {}
## Prints shadow casters within reach of a shadowed lamp that moved since the last call or have a material that animates with TIME.
func _movers() -> void:
	var lamps: Array[Light3D] = []
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		if (l is OmniLight3D or l is SpotLight3D) and (l as Light3D).shadow_enabled and (l as Light3D).is_visible_in_tree(): lamps.append(l)
	var out := {}
	for g: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		var near := false
		for l in lamps:
			if l.global_position.distance_to(gi.global_position) < (l as OmniLight3D).omni_range + 3.0 if l is OmniLight3D else false: near = true; break
		if not near: continue
		var why := ""
		var mmi := gi as MultiMeshInstance3D
		var look := [gi.global_transform, gi.visible, gi.get("mesh"), gi.material_override, gi.get_aabb(),
			hash(mmi.multimesh.buffer) if mmi and mmi.multimesh else 0, mmi.multimesh.visible_instance_count if mmi and mmi.multimesh else 0]
		if _seen.has(gi):
			var was: Array = _seen[gi]
			for i in look.size():
				if typeof(look[i]) != typeof(was[i]) or look[i] != was[i]: why += " changed%d" % i
		_seen[gi] = look
		var m: Material = gi.material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.code.contains("TIME"): why += " TIME"
		if why != "":
			var k := "%s (%s, layers %d)%s" % [gi.get_path().get_concatenated_names().right(90), gi.get_class(), gi.layers, why]
			out[k] = true
	print("PERF movers in lamp reach: %d: %s" % [out.size(), ", ".join(PackedStringArray(out.keys()).slice(0, 25))])

func _view(p: Node, pos: Vector3, look: Vector3) -> void:
	p.teleport(pos)
	var d := (look - pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func run() -> void:
	process_priority = 500
	DirAccess.make_dir_recursive_absolute(DIR)
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	var probe: Node = Probe.new(); add_child(probe)
	await _frames(60)
	BigBase.build(Sim.base)
	var s := Sim.base; var p: Node3D = Game.player
	var room := BigBase.LO + Vector3i(2, 0, 0)                  # a machine room on the ground floor
	var at := s.to_world(Structure.cell_center(room) + Vector3(0.6, -1.2, 1.6))
	var look := s.to_world(Structure.cell_center(room + Vector3i(2, 0, 0)))
	_view(p, at, look); p.set_lamp(false)
	await _frames(120); _view(p, at, look)
	probe.adopt(); await _frames(10)
	await probe.measure("machine room")
	await T.shot(DIR + "base_room.png", 2)
	# an autosave with its picture, as the game makes one every five minutes
	var auto: Node = load("res://main/autosave.gd").new(); auto.name = "PerfAutosave"; Game.add_child(auto)
	for i in 3:                                     # the picture is taken a moment before the save, in a frame of its own
		var t1 := Time.get_ticks_usec(); auto.snapshot(); var pic := (Time.get_ticks_usec() - t1) / 1000.0
		await _frames(2)
		var t0 := Time.get_ticks_usec(); auto.save("perf_auto", ""); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		print("PERF autosave %.1f ms, its picture %.1f ms" % [ms, pic])
		T.check(ms < 50.0 and pic < 50.0, "an autosave of a big base and its picture each stall the game under 50 ms (%.1f, %.1f)" % [ms, pic])
		await _frames(5)
	DirAccess.remove_absolute(Game.save_path("perf_auto")); auto.queue_free()
	# per model: who is expensive to refresh
	var view: Node = s.body
	var by := {}; var n := 0
	for i in 60:
		await get_tree().process_frame
		for dn in view._near:
			var t0 := Time.get_ticks_usec(); dn.visual.refresh(0.016); var k: String = dn.device.def_id
			by[k] = by.get(k, 0.0) + Time.get_ticks_usec() - t0
		n += 1
	var keys := by.keys(); keys.sort_custom(func(a, b): return by[a] > by[b])
	var out := PackedStringArray()
	for k in keys: out.append("%s %.3f" % [k, by[k] / n / 1000.0])
	print("PERF %d models near, refresh ms/frame: %s" % [view._near.size(), ", ".join(out)])
	for st in ["flush", "_all_wear", "_find_near"]:
		var t0 := Time.get_ticks_usec(); view.call(st); print("PERF view.%s %.2f ms" % [st, (Time.get_ticks_usec() - t0) / 1000.0])
	# what keeps the lamp shadows from being cached: things that move inside a lamp's range
	probe.release()
	_movers()
	await _frames(10)
	_movers()
	if OS.get_environment("PERF_DIRTY") == "3":
		g.process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(30); await probe.measure("whole game scene frozen")
		_movers(); await _frames(5); _movers()
		Sim.running = false
		await _frames(30); await probe.measure("and the simulation stopped")
		var omnis: Array[Node] = get_tree().root.find_children("*", "OmniLight3D", true, false)
		for l: OmniLight3D in omnis: l.light_cull_mask = 0xFFFFF
		await _frames(30); await probe.measure("lamps light every layer")
		for l: OmniLight3D in omnis: l.shadow_caster_mask = Defs.NOT_LIFE
		await _frames(30); await probe.measure("lamps light every layer, life casts no shadow")
		for l: OmniLight3D in omnis: l.light_cull_mask = Defs.NOT_LIFE; l.shadow_caster_mask = 0xFFFFFFFF
		await _frames(30); await probe.measure("back to lamps lighting no life")
		return
	if OS.get_environment("PERF_DIRTY") == "2":
		for k in ["fauna", "flora"]:
			if Game.sys(k): Game.sys(k).visible = false
		await _frames(30); await probe.measure("creatures and plants hidden")
		for k in ["fauna", "flora"]:
			if Game.sys(k): Game.sys(k).visible = true
		for k in ["fx", "subs", "sites"]:
			if Game.sys(k): Game.sys(k).visible = false
		await _frames(30); await probe.measure("effects, boats and sites hidden")
		for k in ["fx", "subs", "sites"]:
			if Game.sys(k): Game.sys(k).visible = true
		p.visible = false
		await _frames(30); await probe.measure("diver hidden")
		p.visible = true
		return
	if OS.get_environment("PERF_DIRTY") != "":
		for v in get_tree().root.find_children("*", "StructureView", true, false): v.set_process(false); v.set_physics_process(false)
		await _frames(30); await probe.measure("machine models and doors frozen")
		var fa := Game.sys("fauna"); var fl := Game.sys("flora")
		if fa: fa.set_physics_process(false); fa.process_mode = Node.PROCESS_MODE_DISABLED
		if fl: fl.process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(30); await probe.measure("and creatures and plants frozen")
		p.process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(30); await probe.measure("and the diver frozen")
		Game.env.process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(30); await probe.measure("and the sea frozen")
		return
	# shadows: the sun, the lamps, the kind of lamp shadow
	sun_off = true; await _frames(20)
	await probe.measure("no sun shadow")
	sun_off = false
	var lamps: Array[Node] = get_tree().root.find_children("*", "OmniLight3D", true, false)
	for l: OmniLight3D in lamps: l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	await _frames(20)
	await probe.measure("paraboloid lamps")
	for l: OmniLight3D in lamps: l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	var sizes := {}
	for l: OmniLight3D in lamps: sizes[l] = l.light_size; l.light_size = 0.0
	await _frames(20)
	await probe.measure("lamps with hard-edged (PCF) shadows")
	for l: OmniLight3D in lamps: l.light_size = sizes[l]
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	await _frames(20)
	await probe.measure("soft lamp shadows, very low filter")
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var shadowed: Array[Light3D] = []
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		if l is OmniLight3D or l is SpotLight3D:
			if (l as Light3D).shadow_enabled: shadowed.append(l); (l as Light3D).shadow_enabled = false
	await _frames(20)
	await probe.measure("no lamp shadows (%d were on)" % shadowed.size())
	sun_off = true; await _frames(20)
	await probe.measure("no shadows at all")
	sun_off = false
	for l in shadowed: l.shadow_enabled = true
