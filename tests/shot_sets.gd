extends "res://tests/shot_game.gd"
## Ready-made rooms in the real game: the ghost against the lander and on the sand, one going up, each of them from outside and inside.
## Same variables as shot_game.gd; pictures in user://shots/sets/.
const DIR := "user://shots/sets/%s.png"
var b: Node
func _snap(id: String) -> void: await T.shot(DIR % id, 4)

func run() -> void:
	Game.seed_ = int(OS.get_environment("SHOT_SEED")) if OS.get_environment("SHOT_SEED") != "" else 1337
	Game.creative = true; only = OS.get_environment("SHOT_ONLY").split(",", false)
	g = load("res://main/game.tscn").instantiate(); add_child(g); await _frames(120)
	p = Game.player; b = Game.sys("builder"); Game.env.set_quality("high"); Game.env.set_reflections("screen")
	var ui := Game.sys("ui"); if ui and OS.get_environment("SHOT_HUD") == "": ui.set("visible", false)
	await _ghosts(); await _rooms()
	T.check(true, "sets done"); Game.creative = false

func _hover(id: String, set_: String, eye: Vector3, look: Vector3, turns := 0, always := false) -> void:
	if not always and not _wants(id): return
	_day(NOON); p.suit.helmet = true; p.set_lamp(false); _view(eye, look); b.select("set", set_); await _frames(30); _view(eye, look); await _frames(20)
	for i in turns: b._tool._next(b._tool._spot(Sim.base, b._aim()))
	await _frames(40); print("  %s %s" % [id, b.hint]); await _snap(id)
func _ghosts() -> void:
	var o := Sim.base.to_world(Vector3(0, 2.5, 0)); var gy := func(v: Vector3) -> Vector3: return Vector3(v.x, WorldGen.height(v.x, v.z), v.z)
	await _hover("1_ghost_dock", "set_air", o + Vector3(-5.5, 1.9, 6.0), o + Vector3(-0.1, 1.2, 1.3))
	await _hover("1_ghost_sand", "set_workshop", gy.call(o + Vector3(-7, 0, 15)) + Vector3(0, 3.4, 0), gy.call(o + Vector3(-9, 0, 9.5)))
	await _hover("1_ghost_turned", "set_workshop", gy.call(o + Vector3(-7, 0, 15)) + Vector3(0, 3.4, 0), gy.call(o + Vector3(-9, 0, 9.5)), 1)
	await _hover("1_ghost_inside", "set_power", o + Vector3(2.3, 1.65, 1.3), o + Vector3(0, 1.2, 1.25))
	if not (_wants("2_building") or _wants("2_docked")): b.cancel(); return
	await _hover("1_ghost_dock", "set_air", o + Vector3(-5.5, 1.9, 6.0), o + Vector3(-0.1, 1.2, 1.3), 0, true); var t: RefCounted = b._tool
	var at: Vector3i = t._opts[t._turn].at; var job := Sets.begin(Sim.base, "set_air", at, t._turn); b.cancel(); _view(o + Vector3(-7.5, 3.4, 6.0), o + Vector3(-2.5, 1.0, 1.2)); b.add_job(job)
	for i in 8:
		while not b.jobs.is_empty() and job.i < 3 + i * 4: await get_tree().process_frame
		if i in [1, 3, 4, 6]: await T.shot(DIR % ("2_building_%d" % i), 0)
	while not b.jobs.is_empty(): await get_tree().process_frame
	await _frames(100); _view(o + Vector3(-7.5, 3.4, 6.0), o + Vector3(-2.5, 1.0, 1.2)); await _frames(20); await _snap("2_docked")
	for q in Sim.base.compartments: if q.flooded(): q.water = 0.0; q.mix = GasMix.air(Ocean.pressure(o.y), q.volume)
	Sim.base.set_open(Structure.face_key(Vector3i(-1, 1, 0), Vector3i.RIGHT), true); await _stop("2_through", o + Vector3(2.2, 1.65, 1.3), o + Vector3(-2, 1.1, 1.2), {"lamp": false, "helmet": false})

func _rooms() -> void:
	var s := Sim.base; var x := -7
	for id: String in Sets.NAMES:
		x -= 3
		if not _wants("3_" + id): continue
		var at := Vector3i(x, 0, 3); var top := -100.0
		for i in 3: for j in 5: var w := s.to_world(Vector3(x + i * 0.5, 0, 2 + j * 0.5) * Defs.CELL); top = maxf(top, WorldGen.height(w.x, w.z) - w.y)
		at.y = ceili((top + 0.12) / Defs.CELL); var why := Sets.fits(s, id, at, 0); T.check(why == "", "%s: %s" % [id, why])
		var job := Sets.begin(s, id, at, 0); Sets.step(job, 100); s.rebuild_compartments(); s.rebuild_nets()
		var c: Compartment = s.cell_comp[at]; c.water = 0.0; c.temp = 293.0; c.mix = GasMix.air(Ocean.pressure(s.to_world(Vector3(at) * 2.5).y), c.volume)
		var xf := Sets.frame(at, 0); var bat := s.add_device("battery_bank", xf * Transform3D(Basis.IDENTITY, Vector3(-3, 0, -1))); bat.state.charge = 2.0e7
		var lamp: Device = s.devices[job.made.lamp]; s.add_line("power", 1, {"dev": bat.uid, "port": 0}, {"dev": lamp.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(bat, 0) + Vector3(0, 3, 0), s.port_local(lamp, 0)])); s.rebuild_nets()
		if job.made.has("locker"): (s.devices[job.made.locker] as Device).inventory().add("steel_plate", 5)
		if job.made.has("rack"): for q in ["part_motor", "part_propeller", "part_gearbox"]: (s.devices[job.made.rack] as Device).inventory().add(q, 1)
		var w := func(v: Vector3) -> Vector3: return s.to_world(xf * v)
		var two: bool = id != "set_power"; var dry := {"lamp": false, "helmet": false, "wait": 6}
		await _stop("3_%s_in" % id, w.call(Vector3(1.35, 1.68, 2.15)), w.call(Vector3(1.2, 0.95, -2.0 if two else 0.2)), dry)
		await _stop("3_%s_back" % id, w.call(Vector3(1.3, 1.68, -0.95 if two else 0.75)), w.call(Vector3(1.25, 1.1, 2.5)), dry)
		await _stop("3_%s_left" % id, w.call(Vector3(1.75, 1.68, 1.9 if two else 1.9)), w.call(Vector3(0.0, 1.0, -0.4 if two else 0.7)), dry)
		await _stop("3_%s_right" % id, w.call(Vector3(0.6, 1.68, 1.9)), w.call(Vector3(2.5, 1.2, -0.3 if two else 1.0)), dry)
		await _stop("3_%s_out" % id, w.call(Vector3(-3.5 if id == "set_room" else 6.0, 3.0, 7.5)), w.call(Vector3(1.2, 1.0, 0.3)), {"lamp": false})
