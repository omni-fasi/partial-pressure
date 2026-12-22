extends "res://tests/shot_assembly.gd"
## Every state of the HUD a diver meets: swimming with nothing wrong, the look-at card on small machines, building by frame, by set, quick
## and free, a part in the hand, everything wrong at once, the yard with a kept design, the station board and a machine worked from it, the helm.
## Usage: GD_RES=1280x720 tools/gd shot tests/shot_ui_review.gd   SHOTS=swim,small,hitch,build,needs,yard,board,helm renders some. user://shots/ui_review/
const Yard := preload("res://vehicles/templates.gd")
var tag := ""
func snap(id: String, n := 4) -> void: await T.shot("user://shots/ui_review/%s_%s.png" % [tag, id], n)

func run() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots/ui_review/"); tag = str(DisplayServer.window_get_size().y); Settings.path = "user://test_ui_review.cfg"; Sets.folder = "user://designs_test/"
	Game.seed_ = 1337; Game.creative = false; Game.flags = {}; Game.difficulty = "standard"
	g = load("res://main/game.tscn").instantiate(); add_child(g); await frames(90)
	p = Game.player; b = Sim.base; bl = Game.sys("builder"); Sim.time = 0.17 * Defs.DAY_LENGTH; Game.env.set_quality("high")
	if want("small"): await _small()
	if want("board"): await _board()
	if want("hitch"): await _hitch()
	if want("swim"): await _swim()
	if want("build"): await _build()
	if want("needs"): await _needs()
	if want("yard") or want("helm"): await _yard()
	Game.creative = false; _keep = []; for f in DirAccess.get_files_at("user://designs_test/"): DirAccess.remove_absolute("user://designs_test/" + f)
	Sets.folder = "user://designs/"; Settings.path = "user://settings.cfg"; Settings.load(); T.check(true, "pictures"); g.queue_free(); Game.player = null; Game.ui = null; await frames(4)

func _small() -> void:
	var seen := {}
	for d: Device in b.devices.values():
		var size: Vector3 = d.def.size
		if seen.has(d.def_id) or size.x > 1.0 or size.y > 1.2 or seen.size() >= 6: continue
		seen[d.def_id] = true; var box := Sets.box_of(d.def, d.xform); var mid := box.get_center(); var room := Structure.cell_center(Vector3i((mid + d.xform.basis.z * 0.4) / Defs.CELL)); var dir := (room - mid) * Vector3(1, 0, 1)
		var at := mid + dir.normalized() * minf(1.4, dir.length() + 0.3); at.y = floorf(mid.y / Defs.CELL) * Defs.CELL + 0.07; await stand(at, mid); await frames(20); look(mid); await frames(10); await snap("small_" + d.def_id)

## The longest frame while each window opens for the second time.
func _hitch() -> void:
	for id: String in ["pause", "inventory", "build", "console", "journal", "handbook", "map"]:
		for k in 2:
			var worst := 0; var parts := []; var t := Time.get_ticks_usec(); Game.ui.open(id); var call_ := Time.get_ticks_usec() - t
			for i in 5: await get_tree().process_frame; var now := Time.get_ticks_usec(); worst = maxi(worst, now - t); parts.append(roundi((now - t) / 1000.0)); t = now
			print("  open %s #%d: call %.1f ms, frames %s" % [id, k + 1, call_ / 1000.0, parts]); Game.ui.close_all(); await frames(20)

func _board() -> void:
	var fan := b.add_device("scrubber_lime", Transform3D(Basis.IDENTITY, Vector3(0.6, 2.6, 0.6))); await frames(90)
	var w: UIWindow = Game.ui.open("console", {}); await frames(40); await snap("board_first")
	for i: String in ["power", "rooms", "tanks"]: w._show(i); await frames(30); await snap("board_" + i)
	w._show("first"); Game.ui.open_device(fan); await frames(30); await snap("board_remote"); Game.ui.close_all(); b.remove_device(fan.uid)
	for q: String in ["goals", "blueprints", "logs"]: Game.ui.open("journal", {"tab": q}); await frames(20); await snap("journal_" + q); Game.ui.close_all()
	Game.ui.open("pause"); await get_tree().create_timer(0.3).timeout; await snap("pause"); Game.ui.close_all(); await frames(5)

func _swim() -> void:
	p.suit.helmet = true; var at := Vector3(6, 3.0, 14); await stand(at, at + Vector3(-4, -0.6, -12)); _keep = [p.global_position, at + Vector3(-4, -0.4, -12), b]
	p.select_slot(1); await frames(1300); await snap("swim_clean"); Events.objective_changed.emit(Game.sys("story").current); await frames(30); await snap("swim_goal"); _keep = []

func _build() -> void:
	p.suit.helmet = true; await pockets({"builder": 1, "steel_plate": 40, "copper_wire": 40, "mechanical_parts": 9, "electronics": 4, "glass": 4}); var w := b.to_world(Vector3(4.0, 0, 13.0)); w.y = WorldGen.height(w.x, w.z); var at := b.to_local(w)
	await stand(at + Vector3(0.6, 0.6, 4.2), at + Vector3(0, 0.4, 0)); _keep = [p.global_position, at + Vector3(0, 0.4, 0), b]
	bl.select("device", "turbine_small"); await frames(50); await snap("build_frame")
	Settings.put("game/quick_build", true); await frames(30); await snap("build_quick"); Settings.put("game/quick_build", false)
	bl.select("set", "set_workshop"); await frames(60); await snap("build_set")
	Game.creative = true; bl.select("device", "turbine_small"); await frames(40); await snap("build_creative"); Game.creative = false; bl.cancel(); await frames(10)
	var d := b.add_device("turbine_small", Transform3D(Basis.IDENTITY, at)); Assembly.begin(d); await pockets({"part_rotor": 1, "part_motor": 1, "welder": 1}); _keep[1] = at + Vector3(0, 1.2, 0); await frames(40); await snap("held_part"); _keep = []; b.remove_device(d.uid)

func _needs() -> void:
	await stand(Vector3(2.4, 2.6, 1.3), Vector3(0.4, 3.6, 1.3)); p.suit.helmet = false; var f: Physiology = p.physio
	for k: Array in [["hunger", 8.0], ["food", 8.0], ["thirst", 8.0], ["drink", 8.0], ["water", 8.0], ["rest", 8.0], ["fatigue", 92.0], ["core", 34.2], ["health", 35.0]]: if k[0] in f: f.set(k[0], k[1])
	var room: Compartment = b.cell_comp.get(Vector3i(1, 1, 0)); room.mix.add(Defs.Gas.CO2, 2.6 * room.gas_volume() / (Defs.R * room.temp)); for d: Device in b.devices.values(): if d.def_id == "scrubber_lime": d.on = false
	await frames(500); await snap("needs"); Game.ui.open("inventory"); await frames(20); await snap("needs_pockets"); Game.ui.close_all()

func _yard() -> void:
	Game.creative = true; var at := Vector3(20, 0, -16); at.y = WorldGen.height(at.x, at.z); var k := b.add_device("sub_keel", Transform3D(Basis(Vector3.UP, 0.5), b.to_local(at))); await frames(10); k.set_control("design", "MINNOW"); k.set_control("build", true)
	var w: Transform3D = b.xform * k.xform; p.suit.helmet = true; p.teleport(w * Vector3(2.0, 1, 4.5)); await frames(5); while k.busy(): await get_tree().physics_frame
	var boat: SubBody = k.boat(); boat.helm.set_control("name", "Otter"); await frames(20); k.set_control("keep", true); await frames(20); var s := boat.structure
	k.set_control("launch", true); s.xform.origin.y += 4.0; boat.global_place(); boat._read_pose(); await frames(30); Game.creative = false
	if want("yard"): k.set_control("design", "Otter"); Game.ui.open_device(k); await frames(30); await snap("yard_kept"); Game.ui.close_all()
	if want("helm"):
		p.teleport(s.to_world(Vector3(1.25, 0.2, 2.0))); await frames(20); boat.helm.on_use(p, "interact"); await frames(20); await snap("helm_dark"); await press("primary", 120); while boat.starter.running(): await get_tree().physics_frame
		await press("move_forward", 200); await snap("helm_run"); p.end_control()
