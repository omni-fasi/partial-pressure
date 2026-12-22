extends Node
## A tour of the real game with every system running, at the diver's eye: spawn, lander, slope, vents, KESTREL, the Sink and its
## dome, a lava tube, the Fissure, Haldane dark and lit, three finds, a furnished room, the moon pool from both sides, the ROV.
## Pictures go to user://shots/tour/.  SHOT_ONLY=<parts of names, comma separated> renders matching stops, SHOT_HUD=1 keeps the
## HUD, SHOT_LIST=1 only prints the names, SHOT_SEED picks another world. Needs GD_TIMEOUT=170 and only a few stops per run.
var T
const OUT := "user://shots/tour/%s.png"
const V := preload("res://build/structure_view.gd")
const Router := preload("res://build/line_router.gd")
const NOON := 0.17
const NIGHT := 0.67
const ROOM := Vector3i(5, 1, 0)          ## first cell of the furnished room, three by two, east of the lander
var p: Player
var g: Node
var only: PackedStringArray

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _wants(id: String) -> bool:
	if only.is_empty(): return true
	for o in only: if id.contains(o): return true
	return false

## Puts the diver's eye at `eye`, looking at `look`.
func _view(eye: Vector3, look: Vector3) -> void:
	p.teleport(eye); p.velocity = Vector3.ZERO
	p.global_position += eye - p.eye_pos()
	var d := (look - p.eye_pos()).normalized()
	p.rotation.y = atan2(-d.x, -d.z); p.set("_pitch", asin(clampf(d.y, -1.0, 1.0)))

func _day(phase: float) -> void: Sim.time = (floorf(Sim.time / Defs.DAY_LENGTH) + phase) * Defs.DAY_LENGTH

func _snap(id: String) -> void:
	await T.shot(OUT % id, 4)
	print("  %s  depth %.0f m, eye %s, draws %d, GPU %.1f ms, VRAM %d MB, RAM %d MB" % [id, -p.eye_pos().y, p.eye_pos().snapped(Vector3.ONE * 0.1),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), _ram()])

static func _ram() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ); var kb := 0
	if f == null: return 0
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("RssAnon") or l.begins_with("VmSwap"): kb += l.to_int()
	return kb / 1024

func _stop(id: String, eye: Vector3, look: Vector3, o := {}) -> void:
	if not _wants(id): return
	_day(o.get("day", NOON)); p.suit.helmet = o.get("helmet", true)
	if p.lamp_on != bool(o.get("lamp", true)): p.set_lamp(o.get("lamp", true))
	_view(eye, look)
	var caves := Game.sys("caves")
	if o.get("cave", false) and caves and caves.has_method("warm"):
		caves.warm(eye, 20.0)
		for i in 120:
			await _frames(4); _view(eye, look); var s: Dictionary = caves.stats()
			if int(s.queued) == 0 and int(s.jobs) == 0: break
	for i in int(o.get("wait", 5)): await _frames(24); _view(eye, look)
	await _snap(id)

func run() -> void:
	Game.seed_ = int(OS.get_environment("SHOT_SEED")) if OS.get_environment("SHOT_SEED") != "" else 1337
	Game.creative = true                       # no needs: the tour stands in places no fresh diver could
	only = OS.get_environment("SHOT_ONLY").split(",", false)
	g = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(120)
	p = Game.player; RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Game.env.set_quality(OS.get_environment("SHOT_QUALITY") if OS.get_environment("SHOT_QUALITY") != "" else "high"); Game.env.set_reflections("hybrid" if OS.get_environment("SHOT_QUALITY") == "" else "screen")
	var ui := Game.sys("ui")
	if ui and "visible" in ui and OS.get_environment("SHOT_HUD") == "": ui.set("visible", false)
	if _wants("01_spawn"): await _snap("01_spawn")
	if OS.get_environment("SHOT_HUD") == "": p.inventory.slots[p.held_slot] = {}; p.inventory.changed.emit()     # empty hands: the view is the subject
	var o := Sim.base.to_world(Vector3(3.0, 3.0, 1.5))
	await _stop("02_lander", o + Vector3(8, 1.5, 11), o, {"lamp": false})
	await _stop("02_lander_night", o + Vector3(-6.5, 0.6, -8.0), o, {"day": NIGHT, "lamp": false})
	await _stop("03_slope", Vector3(30, WorldGen.height(30, 330) + 5.0, 330), Vector3(40, WorldGen.height(40, 380) + 2.0, 380))
	var v := WorldGen.vents()[0]
	await _stop("04_vents", v + Vector3(9, 4.0, 9), v + Vector3(0, 3, 0), {"wait": 26})
	await _pool()
	await _room()
	await _caves()
	await _finds()
	await _town()
	await _rov()
	T.check(true, "tour done")
	Game.creative = false

func _pool() -> void:
	var s := Sim.base; var c := s.to_world(Vector3(1.25, 2.5, 1.25))
	await _stop("05_pool_above", c + Vector3(1.9, 1.62, 0.5), c + Vector3(-0.1, -0.5, -0.1), {"lamp": false, "helmet": false})
	if _wants("05_pool_hands"):                # the builder over the water: hands must keep their colour in the reflection passes
		p.inventory.slots[p.held_slot] = {"id": "builder", "count": 1}; p.inventory.changed.emit()
		await _stop("05_pool_hands", c + Vector3(1.9, 1.62, 0.5), c + Vector3(-0.9, 0.0, -0.9), {"lamp": false, "helmet": false})
		p.inventory.slots[p.held_slot] = {}; p.inventory.changed.emit()
	await _stop("05_pool_below", c + Vector3(1.0, -1.5, 1.4), c + Vector3(-0.2, 0.2, -0.3), {"lamp": false})
	if _wants("05_pool_below"): print("  planar ", PlanarReflector.stats(), " ", Game.env.graphics())
	await _stop("05_pool_under", c + Vector3(0.3, -1.9, 0.45), c + Vector3(-0.1, 0.4, -0.1), {"lamp": false})
	if _wants("05_pool_under"): print("  planar ", PlanarReflector.stats())

func _dev(id: String, cell: Vector3i, dir: Vector3i, u := 0.0, w := 0.0, turns := 0) -> Device:
	if Registry.device(id).is_empty(): return null
	return Sim.base.add_device(id, V.mount(Structure.face_key(cell, dir), 1 if dir in [Vector3i.DOWN, Vector3i(0, 0, -1), Vector3i.LEFT] else -1, u, w, turns))

## A room somebody lives in: three by two cells, windows, table, books, radio, rug.
func _room() -> void:
	if not _wants("06_room"): return
	var s := Sim.base; var cells: Array[Vector3i] = []
	for x in 3: for z in 2: cells.append(ROOM + Vector3i(x, 0, z))
	for c in cells:
		for d in Structure.DIRS:
			if cells.has(c + d): continue
			var win := d == Vector3i(0, 0, -1) and c.x == ROOM.x + 1 or d == Vector3i.RIGHT and c.z == ROOM.z
			s.set_panel(Structure.face_key(c, d), "window" if win else "hull")
	s.rebuild_compartments()
	var r: Compartment = s.cell_comp[ROOM]; var kpa := Ocean.pressure(s.to_world(Vector3(0, 2.5, 0)).y)
	r.water = 0.0; r.temp = 294.0; r.mix = GasMix.at_pressure([35.0, 180.0, 0.0, maxf(kpa - 215.0, 0.0), 0.0], kpa, r.gas_volume(), 294.0)
	var N := Vector3i(0, 0, -1); var S := Vector3i(0, 0, 1); var D := Vector3i.DOWN
	var A := ROOM; var B := ROOM + Vector3i(1, 0, 0); var C := ROOM + Vector3i(2, 0, 0); var A2 := A + S; var B2 := B + S; var C2 := C + S
	var bat := _dev("battery_small", A2, D, -0.8, 0.75); if bat: bat.state.charge = 3.0e6
	var lamps: Array = [_dev("light_ceiling", B, Vector3i.UP, 0.0, 0.9), _dev("light_ceiling", C2, Vector3i.UP, 0.4, 0.0), _dev("decor_desk_lamp", C2, S, -0.55, 0.25)]
	_dev("decor_rug", B, D, 0.0, 1.15); _dev("decor_mess_table", B, D, 0.0, 0.05); _dev("decor_bench", B, D, 0.0, -0.75); _dev("decor_stool", B, D, -0.4, 0.85); _dev("decor_stool", B, D, 0.5, 0.95, 1)
	_dev("decor_shelf_unit", A, D, -0.4, -0.95); _dev("decor_potted_kelp", C, D, 0.85, -0.85); _dev("decor_fish_tank", C, D, -0.35, -0.95)
	_dev("decor_desk", C2, D, -0.2, 0.75, 2); _dev("decor_chair", C2, D, -0.2, 0.1, 0); _dev("decor_helmet_stand", A, D, 0.75, -0.9)
	_dev("bed", A2, D, -0.3, 0.2, 1)
	_dev("decor_trophy_shelf", A, N, 0.8, 0.35); _dev("decor_wall_clock", C, N, -0.35, 0.55); _dev("decor_radio", C2, S, 0.45, 0.1); _dev("decor_life_ring", B2, S, 0.0, 0.2); _dev("decor_tool_wall", A2, S, 0.3, 0.1)
	for l: Device in lamps:
		if l == null or bat == null: continue
		s.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": l.uid, "port": 0}, Router.new().route(s, s.port_local(bat, 0), s.port_dir(bat, 0), s.port_local(l, 0), s.port_dir(l, 0), 0.04))
	s.rebuild_nets()
	for l: Device in lamps: if l: l.set_control("on", true)
	Game.env.set_reflections("hybrid")
	var o := s.to_world(Vector3(ROOM) * Defs.CELL)
	await _stop("06_room", o + Vector3(0.75, 1.65, 3.9), o + Vector3(5.6, 0.9, 1.0), {"lamp": false, "helmet": false, "wait": 9})
	await _stop("06_room_back", o + Vector3(6.6, 1.65, 1.0), o + Vector3(1.0, 0.9, 3.4), {"lamp": false, "helmet": false, "wait": 9})
	await _stop("06_room_lamp", o + Vector3(3.8, 1.65, 3.6), o + Vector3(3.4, 1.2, 0.2), {"helmet": false})
	await _stop("06_room_outside", o + Vector3(9.8, 1.6, -5.5), o + Vector3(5.2, 1.2, 0.6), {"lamp": false, "day": NIGHT})
	var rt := Game.sys("rt")
	if rt: print("  rt ", rt.stats())

func _caves() -> void:
	var caves := Game.sys("caves")
	if caves == null: return
	var sink := WorldGen.cave("sink"); var ss: Dictionary = sink.spots; var c: Vector3 = sink.pos; var dm: Vector3 = ss.line_dir; var side := dm.cross(Vector3.UP)
	await _stop("10_sink_shelf", c - dm * 24.0 - side * 6.0 + Vector3(0, 9.0, 0), c + dm * 3.0 + Vector3(0, -6.0, 0), {"cave": true, "lamp": false})
	await _stop("10_sink_rim", (ss.remains as Vector3) + dm * 3.0 - side * 3.0 + Vector3(0, 1.7, 0), (ss.remains as Vector3) + Vector3(0, 0.2, 0), {"cave": true})
	await _stop("10_sink_remains", (ss.remains as Vector3) + dm * 1.6 - side * 1.2 + Vector3(0, 1.0, 0), (ss.remains as Vector3) + Vector3(0, 0.1, 0), {"cave": true})
	await _stop("10_sink_up", c + Vector3(0, -30.0, 0), c + Vector3(1.0, 6.0, 0), {"cave": true, "lamp": false})
	var route: PackedVector3Array = sink.route
	await _stop("11_sink_gallery", route[6] + Vector3(0, 0.6, 0), route[8] + Vector3(0, -0.5, 0), {"cave": true})
	var dome: Vector3 = ss.dome; var pk: AirPocket = caves.pocket("sink:dome"); var wl := pk.surface_y() if pk else dome.y + 6.0
	await _stop("12_dome_below", dome + side * 4.0 + Vector3(0, wl - dome.y - 3.0, 0), dome - side * 2.0 + Vector3(0, wl - dome.y, 0), {"cave": true})
	await _stop("12_dome_inside", dome + side * 3.0 + Vector3(0, wl - dome.y + 0.25, 0), dome - side * 3.0 + Vector3(0, wl - dome.y + 1.4, 0), {"cave": true})
	var tubes := WorldGen.cave("tubes"); var tr: PackedVector3Array = tubes.route
	await _stop("13_tube", tr[2].lerp(tr[3], 0.35) + Vector3(0, 0.4, 0), tr[3] + Vector3(0, -1.0, 0), {"cave": true})
	await _stop("13_tube_warm", tr[5], tr[6] + Vector3(0, -1.0, 0), {"cave": true})
	var fis := WorldGen.cave("fissure"); var m: Vector3 = fis.pos; var into: Vector3 = fis.spots.into
	await _stop("14_fissure_mouth", m - into * 10.0 + Vector3(0, 1.5, 0), m + into * 4.0 + Vector3(0, -2.0, 0), {"cave": true})
	await _stop("14_fissure_crack", (fis.route as PackedVector3Array)[1] + Vector3(0, 1.0, 0), (fis.route as PackedVector3Array)[2], {"cave": true})

func _finds() -> void:
	var pois := Game.sys("pois")
	if pois == null: return
	var frames: Dictionary = (load("res://tests/shot_pois.gd") as GDScript).get_script_constant_map().FRAMES
	for kind: String in ["schooner", "survey_camp", "dive_ship", "research_lander", "salvage_barge", "aircraft"]:
		if not _wants("20_" + kind): continue
		var best := {}
		for e: Dictionary in pois.list():
			if e.kind == kind and (best.is_empty() or e.pos.y > best.pos.y): best = e
		if best.is_empty(): continue
		var n: Node3D = pois.build_now(best.id); var f: Array = frames[kind]
		var off: Vector3 = f[0]
		if kind == "schooner": off = Vector3(-11, 5.5, 8)
		if kind == "salvage_barge": off = Vector3(-13, 9, 13)
		var eye := n.global_transform * off; eye.y = maxf(eye.y, WorldGen.height(eye.x, eye.z) + 1.6)
		await _stop("20_" + kind, eye, n.global_transform * (f[1] as Vector3))

func _town() -> void:
	var sites := Game.sys("sites")
	if sites == null or not sites.has_method("list"): return
	for e: Dictionary in sites.list():
		if String(e.id).contains("kestrel"): await _stop("40_kestrel", e.pos + Vector3(14, 6, 14), e.pos + Vector3(0, 4, 0))
	var city: Node = sites.site("city") if sites.has_method("site") else null
	if city == null or not _wants("30_town"): return
	var s: Structure = city.structure
	var mid := Vector3.ZERO; var n := 0
	for k: Vector3i in s.cell_comp: mid += Vector3(k); n += 1
	mid = s.to_world(mid / maxf(n, 1.0) * Defs.CELL + Vector3.ONE * 1.25)
	var home := Sim.base.xform.origin; var dir := Vector3(home.x - mid.x, 0, home.z - mid.z).normalized(); var sd := dir.cross(Vector3.UP)
	var at := func(a: float, b: float, up: float) -> Vector3:
		var q := mid + dir * a + sd * b; q.y = maxf(mid.y + up, WorldGen.height(q.x, q.z) + 1.7); return q
	await _stop("30_town_dark", at.call(48.0, 14.0, 8.0), mid, {"day": NIGHT, "wait": 8})
	await _stop("30_town_near", at.call(20.0, 6.0, 1.5), at.call(-6.0, -4.0, 1.0), {"wait": 8})
	if not (_wants("30_town_lit") or _wants("30_town_among")): return
	if city.has_method("set_bore"): city.set_bore(true)
	if "fixed" in city: for st: String in ["bearing", "exciter", "windings"]: city.fixed[st] = true
	if city.has_method("street_cable") and city.street_cable(): s.break_line(city.street_cable().uid, false)
	var plan: Dictionary = (load("res://world/sites/city/plan.gd") as GDScript).get_script_constant_map()
	for bid: String in plan.get("ORDER", []): if city.breaker(bid): city.breaker(bid).throw_switch(true)
	Sim.running = false
	for i in 400: Sim.step(Defs.SIM_DT)
	Sim.running = true
	print("  lit %d" % city.lit_count())
	await _stop("30_town_lit", at.call(48.0, 14.0, 8.0), mid, {"day": NIGHT, "wait": 12})
	await _stop("30_town_among", at.call(20.0, 6.0, 1.5), at.call(-6.0, -4.0, 1.0), {"day": NIGHT, "wait": 8})

## Out on its tether, seen through its own camera and from beside it.
func _rov() -> void:
	if not _wants("50_rov"): return
	_day(NIGHT); var s := Sim.base; var at := s.to_world(Vector3(1.5, 0, 13.0)); at.y = WorldGen.height(at.x, at.z) + 0.05
	var d := s.add_device("rov_dock", Transform3D(Basis.IDENTITY, s.to_local(at))); if d == null: return
	var bat := s.add_device("battery_small", Transform3D(Basis.IDENTITY, s.to_local(at + Vector3(1.8, 0, 0))))
	bat.state.charge = 3.0e6; s.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": d.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(d, 0)])); s.rebuild_nets()
	d.state.charge = 360000.0; _view(at + Vector3(0.6, 1.5, 2.6), at + Vector3(0, 1, 0)); await _frames(90)
	d.on_use(p, "interact"); await _frames(60)
	var v: Node3D = d.node
	if v == null: print("  dock: ", d._why_not_launch(), " ", d.status, " ", d.state); d.launch(); await _frames(30); v = d.node
	if v == null: T.check(false, "the vehicle is out"); return
	Input.action_press("jump"); await _frames(40); Input.action_release("jump")
	Input.action_press("move_forward"); await _frames(300); Input.action_release("move_forward")
	v.steer({"look": Vector2(0.5, 0.12)}, 0.0); await _frames(60)
	var ui := Game.sys("ui"); if ui and "visible" in ui: ui.set("visible", true)
	Events.radio.emit("Marigold", "Nice and easy. Mind the line behind you.")
	await _frames(20); await _snap("50_rov_view")      # with a line on the radio: it must clear the instruments
	var cam := Camera3D.new(); add_child(cam); cam.fov = 55.0; cam.cull_mask &= ~Hands.LAYER
	cam.global_position = v.global_position + v.global_basis * Vector3(1.3, 0.55, -1.7); cam.look_at(v.global_position); cam.make_current(); if v.get("_hud"): v._hud.visible = false
	await _frames(30); await _snap("50_rov_outside"); cam.queue_free()
