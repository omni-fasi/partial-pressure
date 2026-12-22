extends "res://tests/shot_assembly.gd"
## The game as the owner meets it, HUD on, along the real path: menu, waking up, the turbine, the first swim, the reef by day and by night,
## a wreck with its part, a dry room, the station board, the yard and the boat, Haldane, a cave, and what goes by. user://shots/morning/
## Usage: GD_TIMEOUT=170 SHOTS=menu,wake tools/gd shot tests/shot_morning.gd    menu wake turbine swim reef night wreck room board yard boat town cave whale bloom
const DIR := "user://shots/morning/"
const NOON := 0.17
const NIGHT := 0.67
const Enc := preload("res://world/encounters/encounters.gd")

class Well extends Physiology:                     ## the pictures stand in places a fresh diver has not earned yet
	func step(_dt: float, _breath: Dictionary, _medium: Medium, _exertion := 0.0, _insulation := 0.4) -> void: pass

func want(k: String) -> bool: var only := OS.get_environment("SHOTS").split(",", false); return only.is_empty() or k in only
func snap(id: String, n := 3) -> void: await T.shot(DIR + id + ".png", n)
func day(phase: float) -> void: Sim.time = (floorf(Sim.time / Defs.DAY_LENGTH) + fposmod(phase, 1.0)) * Defs.DAY_LENGTH
func ground(x: float, z: float, up := 0.0) -> Vector3: return Vector3(x, WorldGen.height(x, z) + up, z)

## Holds the diver's eye at a world point for `n` frames, looking at another, while the sea around it loads.
func eye(at: Vector3, to: Vector3, n := 150) -> void:
	_keep = []; p.teleport(at); p.global_position += at - p.eye_pos(); _keep = [p.global_position, b.to_local(to), b]; await frames(4)
	var f := Game.sys("fauna"); if f: f.eye = at; f._slow(); for i in 26: f._populate(true)
	await frames(n)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR); Settings.path = "user://test_morning.cfg"; Sets.folder = "user://designs_test/"
	Game.seed_ = int(OS.get_environment("SHOT_SEED")) if OS.get_environment("SHOT_SEED") != "" else 1337
	if want("menu"):
		var m: Node = load("res://main/main.tscn").instantiate(); add_child(m); await frames(160); await snap("01_menu"); m.queue_free(); await frames(4)
	if OS.get_environment("SHOTS") != "menu": await _game()
	Settings.path = "user://settings.cfg"; Settings.load(); Sets.folder = "user://designs/"; Game.creative = false; T.check(true, "pictures")

func _game() -> void:
	Game.creative = false; Game.flags = {}; Game.known = {}; Game.difficulty = "standard"
	g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(150)
	p = Game.player; b = Sim.base; bl = Game.sys("builder"); Game.env.set_quality("high")
	if want("wake"): await snap("02_wake"); await frames(260); await snap("02_wake_later")
	p.physio = Well.new()
	if want("board"): await _board()
	p.suit.helmet = true
	if want("turbine"): await goals("frame"); await _turbine()
	if want("swim"): await _swim()
	if want("room"): await goals("room"); await _dry()
	if want("reef") or want("night"): await goals("sink"); await pockets({"scanner": 1})
	if want("reef"): day(NOON); await _reef("07_reef_day")
	if want("night"): day(NIGHT); p.set_lamp(true); await _reef("08_reef_night"); p.set_lamp(false)
	if want("wreck"): await goals("salvage"); await _wreck()
	if want("yard") or want("boat"): await goals("hull"); await _yard()
	if want("town"): await goals("haldane"); await _town()
	if want("cave"): await goals("sink"); await _cave()
	if want("whale") or want("bloom"): await goals("sink")
	if want("whale"): await _whale()
	if want("bloom"): await _bloom()
	_keep = []; g.queue_free(); Game.player = null; Game.ui = null; await frames(4)

## The goals before `id` are behind us; "" for the end of the first day.
func goals(id: String) -> void:
	var st := Game.sys("story")
	for o: Dictionary in st._objectives:
		if o.id == id: break
		st.done[o.id] = true
	st._queue.clear(); st._advance(); await frames(30)

func _board() -> void:
	await stand(Vector3(2.4, 2.6, 1.3), Vector3(0.4, 3.6, 1.3)); Game.ui.open("console", {}); await frames(40); await snap("11_board"); Game.ui.close_all(); await frames(6)

func _turbine() -> void:
	day(NOON); await pockets({"builder": 1, "steel_plate": 12, "copper_wire": 30, "mechanical_parts": 6})
	var w := b.to_world(Vector3(4.0, 0, 13.0)); w.y = WorldGen.height(w.x, w.z); var at := b.to_local(w)
	await stand(at + Vector3(0.6, 0.6, 4.2), at + Vector3(0, 0.4, 0)); _keep = [p.global_position, at + Vector3(0, 0.4, 0), b]
	bl.select("device", "turbine_small"); await frames(60); await snap("03_place"); bl.cancel(); await frames(6)
	var d := b.add_device("turbine_small", Transform3D(Basis(Vector3.UP, 0.3), at)); Assembly.begin(d); await pockets({"part_rotor": 1, "part_motor": 1, "welder": 1}); var mid := at + Vector3(0, 1.7, 0)
	_keep = []; await stand(at + Vector3(0.7, 0.35, 2.0), mid); _keep = [p.global_position, mid, b]; await frames(50); await snap("04_fit"); await press("primary", 3); await frames(70); await snap("04_half")
	await press("primary", 3); await frames(60); Input.action_press("primary"); await frames(70); await snap("04_weld", 1); await frames(130); Input.action_release("primary"); await frames(140); await snap("05_turns"); _keep = []

func _swim() -> void:
	day(NOON); await pockets({"cutter": 1, "scanner": 1, "builder": 1, "welder": 1}); var o := b.to_world(Vector3(3, 3, 1.5))
	await eye(b.to_world(Vector3(1.25, 1.0, 1.25)), b.to_world(Vector3(-6, 0.2, -12.0)), 60); await snap("06_under_pool")
	await eye(o + Vector3(-9, 1.0, -9.0), o); await snap("06_lander")
	await goals("ore"); var st := Game.sys("story"); var n: Variant = st.current.get("pos")
	if n is Vector3:
		var ore: Vector3 = n; var away := ((o - ore) * Vector3(1, 0, 1)).normalized()
		for q: float in [14.0, 2.4]: var at := ore + away * q; at.y = maxf(ore.y + 0.3 * q, WorldGen.height(at.x, at.z) + 1.2); await eye(at, ore, 60); await snap("06_ore_%d" % q)

func _reef(id: String) -> void:
	var o := b.to_world(Vector3(3, 0, 1.5)); var best := Vector3.INF; var top := -1.0
	for i in 40:                                   # the richest patch of growth in a minute's swim
		var a := i * 2.4; var q := o + Vector3(cos(a), 0, sin(a)) * (25.0 + i); var v := WorldGen.height(q.x + 4.0, q.z) - WorldGen.height(q.x - 4.0, q.z); if absf(v) > top: top = absf(v); best = q
	var at := ground(best.x, best.z, 2.6); var to := (o - at) * Vector3(1, 0, 1); await eye(at, ground(at.x - to.normalized().x * 9.0, at.z - to.normalized().z * 9.0, 0.6), 200); await snap(id)

func _wreck() -> void:
	day(NOON); await pockets({"cutter": 1, "scanner": 1, "lift_bag": 1}); var pois := Game.sys("pois"); p.set_lamp(true)
	for item: String in ["part_gearbox_trawler", "part_propeller_brass"]:
		var at: Vector3 = pois.salvage_pos(item); var e: Dictionary = pois.find(pois.salvage[item]); var out: Vector3 = (at - (e.pos as Vector3)) * Vector3(1, 0, 1); out = out.normalized() if out.length() > 0.3 else Vector3.RIGHT
		await eye(at + out * 14.0 + Vector3(0, 5, 0), at, 130); await eye(_open(at, out, 13.0), at, 60); await snap("09_%s_far" % item); await eye(_open(at, out, 2.4), at, 60); await snap("09_%s_near" % item)
	p.set_lamp(false)

func _open(to: Vector3, out: Vector3, dist: float) -> Vector3:
	var space := p.get_world_3d().direct_space_state
	for el: float in [0.25, 0.5, 0.8]:
		for i in 14:
			var d := out.rotated(Vector3.UP, ((i + 1) / 2) * 0.42 * (1.0 if i % 2 else -1.0)); var e := to + (d * cos(el) + Vector3.UP * sin(el)) * dist
			if e.y < WorldGen.height(e.x, e.z) + 0.8: continue
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(e, to, Defs.L_TERRAIN | Defs.L_STRUCTURE | Defs.L_DEVICE))
			if h.is_empty() or (h.position as Vector3).distance_to(to) < 0.9: return e
	return to + Vector3(0.1, dist, 0.1)

func _dry() -> void:
	day(NOON); var o := b.to_world(Vector3(0, 2.5, 0)); await pockets({"builder": 1, "steel_plate": 60, "copper_wire": 60, "mechanical_parts": 20, "electronics": 10, "glass": 10})
	await eye(o + Vector3(-5.5, 1.9, 6.0), o + Vector3(-0.1, 1.2, 1.3), 30); bl.select("set", "set_room"); await frames(50); await snap("10_room_ghost")
	var t: RefCounted = bl._tool; if t._opts.is_empty(): print("  no place for the room: ", bl.hint); bl.cancel(); return
	var at: Vector3i = t._opts[t._turn].at; var job := Sets.begin(b, "set_room", at, t._turn); bl.cancel(); Sets.step(job, 200); b.rebuild_compartments(); b.rebuild_nets(); await frames(60); await snap("10_room_outside")
	var c: Compartment = b.cell_comp[at]; c.water = 0.0; c.temp = 293.0; c.mix = GasMix.at_pressure([35.0, 180.0, 0.0, maxf(Ocean.pressure(o.y) - 215.0, 0.0), 0.0], Ocean.pressure(o.y), c.volume, 293.0)
	var bat := dev_("battery_small"); var lamp: Device = b.devices[job.made.lamp]; b.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": lamp.uid, "port": 0}, PackedVector3Array([b.port_local(bat, 0), b.port_local(lamp, 0)])); b.rebuild_nets()
	var xf := Sets.frame(at, job.get("turns", t._turn)); _keep = []; p.suit.helmet = false; await stand(xf * Vector3(1.35, 0.1, 2.0), xf * Vector3(1.2, 1.1, -2.0)); await frames(90); await snap("10_room_dry"); p.suit.helmet = true

func dev_(id: String) -> Device:
	for d: Device in b.devices.values(): if d.def_id == id: return d
	return null

func _yard() -> void:
	day(NOON); Game.creative = true; var at := ground(20, -16); var k := b.add_device("sub_keel", Transform3D(Basis(Vector3.UP, 0.5), b.to_local(at))); await frames(10); k.set_control("design", "MINNOW"); k.set_control("build", true)
	var w: Transform3D = b.xform * k.xform; await pockets({}); _keep = []; p.teleport(w * Vector3(2.0, 1, 4.5)); await frames(5); var n := 0
	while k.busy(): await get_tree().physics_frame; n += 1; if n == 160 and want("yard"): await eye(w * Vector3(5.5, 2.4, 7.0), w * Vector3(0.5, 1.2, 0), 20); await snap("12_yard_building"); _keep = []
	Game.creative = false; var boat: SubBody = k.boat(); boat.helm.set_control("name", "Otter")
	if want("yard"): await eye(w * Vector3(-5.5, 2.0, -6.0), w * Vector3(0.5, 1.2, 0), 60); await snap("12_yard_done"); await eye(w * Vector3(0.6, 1.7, 5.2), w * Vector3(0.0, 0.9, 2.2), 30); await snap("12_yard_board")
	if not want("boat"): return
	_keep = []; var s := boat.structure; k.set_control("launch", true); s.xform.origin.y += 4.0; boat.global_place(); boat._read_pose(); await frames(30)
	p.suit.helmet = false; p.teleport(s.to_world(Vector3(1.25, 0.2, 2.0))); await frames(20); boat.helm.on_use(p, "interact"); await frames(20); await snap("13_helm_dark"); Input.action_press("primary"); await frames(120); Input.action_release("primary"); await frames(60); await snap("13_start")
	while boat.starter.running(): await get_tree().physics_frame
	await press("move_forward", 300); await snap("14_drive", 1); p.end_control(); await frames(4)

func _town() -> void:
	p.set_lamp(false); day(NOON); var city: Node = Game.sys("sites").site("city"); var s: Structure = city.structure; var mid := Vector3.ZERO; var n := 0
	for k: Vector3i in s.cell_comp: mid += Vector3(k); n += 1
	mid = s.to_world(mid / maxf(n, 1.0) * Defs.CELL + Vector3.ONE * 1.25); var d := (b.xform.origin - mid) * Vector3(1, 0, 1); d = d.normalized(); var sd := d.cross(Vector3.UP); await pockets({"cutter": 1})
	var q := mid + d * 44.0 + sd * 14.0; q.y = maxf(mid.y + 8.0, WorldGen.height(q.x, q.z) + 1.7); p.set_lamp(true); await eye(q, mid, 260); await snap("15_haldane")
	q = mid + d * 20.0 + sd * 6.0; q.y = maxf(mid.y + 1.5, WorldGen.height(q.x, q.z) + 1.7); await eye(q, mid - d * 6.0 - sd * 4.0, 200); await snap("15_haldane_near")

func _cave() -> void:
	day(NOON); p.set_lamp(true); var caves := Game.sys("caves"); var sink := WorldGen.cave("sink"); var c: Vector3 = sink.pos; var dm: Vector3 = sink.spots.line_dir; var side := dm.cross(Vector3.UP); var route: PackedVector3Array = sink.route; await pockets({"reel": 1})
	for v: Array in [["16_sink", c - dm * 24.0 - side * 6.0 + Vector3(0, 9, 0), c + dm * 3.0 + Vector3(0, -6, 0)], ["16_gallery", route[6] + Vector3(0, 0.6, 0), route[8] + Vector3(0, -0.5, 0)]]:
		await eye(v[1], v[2], 30); caves.warm(v[1], 20.0)
		for i in 120: await frames(4); var st: Dictionary = caves.stats(); if int(st.queued) == 0 and int(st.jobs) == 0: break
		await frames(40); await snap(v[0])

func _whale() -> void:
	p.set_lamp(false); var e := Game.sys("encounters"); var n := 1; var q := {}
	while true:
		q = Enc.whale_pass(Game.seed_, n)
		if not q.is_empty() and fposmod(float(q.t0) + 90.0, Defs.DAY_LENGTH) > 80.0 and fposmod(float(q.t0) + 90.0, Defs.DAY_LENGTH) < 420.0: break
		n += 1
	var road := Enc.whale_road(Game.seed_); var here: Vector3 = road.from + road.dir * Enc.WHALE_SPEED * 90.0; var at := here + Vector3(6, -6, -18); at.y = maxf(at.y, WorldGen.height(at.x, at.z) + 1.5); await eye(at, here, 60); Sim.time = float(q.t0) + 90.0; e.tick(); await frames(240)
	if e.whale == null: print("  no whale"); return
	var w: Node3D = e.whale; at = w.global_position + Vector3(7, -5, -17); at.y = maxf(at.y, WorldGen.height(at.x, at.z) + 1.5); await eye(at, w.global_position, 20); await snap("17_whale", 1)

func _bloom() -> void:
	p.set_lamp(false); var e := Game.sys("encounters"); var n := 1
	while Enc.bloom_plan(Game.seed_, n).is_empty(): n += 1
	var q := Enc.bloom_plan(Game.seed_, n); Sim.time = float(q.t0) + 200.0; var c: Vector3 = q.center; var along := Vector3(cos(float(q.yaw)), 0, sin(float(q.yaw))); var across := along.cross(Vector3.UP)
	await eye(c - along * float(q.length) * 0.25 + across * 10.0 + Vector3(0, 3.5, 0), c, 60); e.tick(); await frames(60)
	if e.bloom == null: print("  no bloom"); return
	for i in 110: var u := i / 110.0; e.bloom.stir("diver", c + along * (u - 0.8) * float(q.length) * 0.22 + across * sin(u * 9.0) * 1.6); await frames(1)
	await snap("18_bloom", 1)
