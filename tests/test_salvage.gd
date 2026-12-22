extends Node3D
## The six salvage parts (world/pois, world/finds/salvage_part.gd) in twelve worlds: all there, on the right finds, reachable by a
## diver (a clear line to each and room to float there), the pocket ones near home; then unbolting, the lift bag, the tow home,
## saving, and what the parts do to a machine.
var T
const Kit := preload("res://tests/balance_kit.gd")
const Part := preload("res://world/finds/salvage_part.gd")
const Layout := preload("res://world/pois/layout.gd")
const SEEDS := [1337, 7, 4242, 90210, 555001, 31, 88, 2026, 31415, 777777, 12, 640]
const POCKET := ["part_gearbox_trawler", "part_cells_lander", "part_pump_dive"]
const MODS := {"part_gearbox_trawler": {"watts": 0.8}, "part_cells_lander": {"capacity": 1.5}, "part_pump_dive": {"rate": 1.5},
	"part_propeller_brass": {"thrust": 1.2, "noise": 0.7}, "part_motor_winch": {"thrust": 1.35, "speed": 1.3, "watts": 1.1}, "part_rotor_aircraft": {"output": 1.3}}
var p: Player

func run() -> void:
	Game.creative = false; Game.difficulty = "standard"; Game.known = {}; Game.world = self
	for seed_: int in SEEDS: await _world(seed_)
	_mods()
	await _take_and_tow()
	Game.world = null

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _world(seed_: int) -> void:
	var w := Kit.world(seed_, self)
	var avoid: Array = []; var holes: Array = []
	for e: Dictionary in w.sites: avoid.append([e.pos, float(e.radius)])
	for c: Dictionary in w.caves: avoid.append([c.pos, float(c.radius)]); holes.append([c.pos, float(c.radius), c.id])
	var P: Node3D = load("res://world/pois/pois.gd").new(); P.streaming = false; add_child(P); P.setup(seed_, avoid, holes)
	Kit.drop(w)
	var by := {}
	for d: Dictionary in P.salvage_list(): by[d.item] = d
	T.check(by.size() == 6 and by.keys().all(func(k: String) -> bool: return Registry.items.has(k)), "seed %d: six parts (%d)" % [seed_, by.size()])
	for item: String in by:
		T.check(str(P.find(by[item].find_id).kind) == Layout.SALVAGE[item], "seed %d: %s on a %s" % [seed_, item, Layout.SALVAGE[item]])
	var worst := 0.0; var where := ""
	for e: Dictionary in P.finds:
		if float(e.r) >= 10.0 and e.kind != "cable_repeater":
			var up: float = Layout._spire(e.pos.x, e.pos.z, e.pos.y, e.r) / maxf(4.0, float(e.r) * 0.25)
			if up > worst: worst = up; where = e.id
	T.check(worst <= 1.0, "seed %d: no rock needle stands through a find (worst %.2f of what is allowed, %s)" % [seed_, worst, where])
	T.check(by.part_propeller_brass.find_id != by.part_gearbox_trawler.find_id, "seed %d: the two trawler parts are two trips" % seed_)
	T.check(by.part_motor_winch.find_id == P.holding("bp_lift_bag"), "seed %d: the winch motor lies with the lift bag drawings" % seed_)
	for item: String in ["part_gearbox_trawler", "part_cells_lander"]:
		if not by.has(item): continue
		var at: Vector3 = by[item].pos; var far := Vector2(at.x, at.z).length()
		var r := Kit.trip("issue", Kit.path(Vector3(0, Kit.HOME_Y, 0), at + Vector3(0, 1.0, 0)), 30.0)
		print("  %7d %-22s %3.0f m deep, %3.0f m out, swim %3.0f s, home with %4.1f min, narcosis %.2f, health %.0f" % [seed_, item, -at.y, far, r.out_s, r.left, r.narc, r.health])
		T.check(-at.y <= 60.0 and r.out_s < 240.0, "seed %d: %s above 60 m and within four minutes (%.0f m, %.0f s)" % [seed_, item, -at.y, r.out_s])
		T.check(not r.dead and r.health > 95.0 and r.left > 5.0, "seed %d: %s on the gear as issued, home with %.1f min" % [seed_, item, r.left])
	print("  %7d heavy and pump depths: %s" % [seed_, ", ".join(PackedStringArray(["part_pump_dive", "part_propeller_brass", "part_motor_winch", "part_rotor_aircraft"].map(func(i: String) -> String: return "%s %d m" % [i.get_slice("_", 1), roundi(-(by[i].pos as Vector3).y)] if by.has(i) else i + " MISSING")))])
	# the real finds, built, with their walls: can a body get a clear line to each part
	for item: String in by: P.build_now(by[item].find_id)
	await _ticks(3)
	for item: String in by:
		var n := _open_sides(P._parts[item])
		T.check(n >= 4, "seed %d: %s can be got at from %d sides of 36" % [seed_, item, n])
	P.queue_free(); await _ticks(2)

## From how many points about it, 2.2 m off, a diver floating there sees the part with nothing in between.
func _open_sides(part: Node3D) -> int:
	var space := get_world_3d().direct_space_state; var to := part.global_position; var good := 0
	var ball := SphereShape3D.new(); ball.radius = 0.35
	for el: float in [0.15, 0.6, 1.1]:
		for i in 12:
			var a := TAU * i / 12.0; var eye := to + Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el)) * 2.2
			var sunk := false
			for j in 6:
				var q := eye.lerp(to, j / 7.0)
				if q.y < WorldGen.height(q.x, q.z) + 0.15: sunk = true; break
			if sunk or eye.y < WorldGen.height(eye.x, eye.z) + 0.4: continue
			var s := PhysicsShapeQueryParameters3D.new(); s.shape = ball; s.transform = Transform3D(Basis.IDENTITY, eye); s.collision_mask = Defs.L_TERRAIN | Defs.L_DEVICE
			if not space.intersect_shape(s, 1).is_empty(): continue
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, Interactor.MASK))
			if not h.is_empty() and h.collider == part: good += 1
	return good

func _mods() -> void:
	for item: String in MODS:
		var got: Dictionary = Registry.item(item).get("mods", {})
		T.check(got == MODS[item], "%s: mods %s" % [item, got])
	var s := Sim.base if Sim.base else null
	Sim.reset(Vector3(0, -30, 0)); s = Sim.base
	var th: Device = s.add_device("thruster", Transform3D.IDENTITY)
	th.set_fit(["part_motor_winch", "part_gearbox_trawler", "part_propeller_brass"])
	T.near(th.mod("thrust"), 1.35 * 1.2, 0.001, "winch motor and brass propeller multiply a thruster's push")
	T.near(th.mod("watts"), 1.1 * 0.8, 0.001, "and its draw")
	var bank: Device = s.add_device("battery_bank", Transform3D(Basis.IDENTITY, Vector3(5, 0, 0)))
	bank.set_fit(["part_cells_lander", "part_cells", "part_board"]); T.near(bank.mod("capacity"), 1.5, 0.001, "the lander's cells hold half as much again")
	var tb: Device = s.add_device("turbine_small", Transform3D(Basis.IDENTITY, Vector3(9, 0, 0)))
	tb.set_fit(["part_rotor_aircraft", "part_motor"]); T.near(tb.mod("output"), 1.3, 0.001, "the aircraft propeller turns a turbine harder")

func _take_and_tow() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	var P: Node3D = load("res://world/pois/pois.gd").new(); P.streaming = false; add_child(P); P.setup(1337, [])
	var taken: Array = []
	var on_taken := func(item: String, _f: String) -> void: taken.append(item)
	Events.salvage_taken.connect(on_taken)
	p = Player.new(); add_child(p); Game.player = p; p.start(true); p.suit.helmet = true
	p.suit.gear.tank = Suit.filled("bottle_small", [0.21, 0.79, 0.0, 0.0, 0.0], 20000.0); p.suit.active_tank = "tank"
	# a pocket part: hold to unbolt, into the pockets, once
	var id: String = P.salvage.part_gearbox_trawler
	P.build_now(id); var node: Node3D = P._parts.part_gearbox_trawler
	p.teleport(node.global_position + Vector3(0, 1.8, 0)); await _ticks(3)
	var info: Dictionary = node.interact_info(p)
	T.check(info.actions[0].text == "Unbolt" and float(info.actions[0].hold) == 4.0 and str(info.lines[0]).contains("thruster"), "it offers to unbolt and says what it fits: %s" % str(info.lines))
	T.check(str(node.scan_info().title) == "Trawler gearbox" and P.state(id).found, "the scanner names it")
	node.interact(p, "interact")
	T.check(p.inventory.count("part_gearbox_trawler") == 1 and taken == ["part_gearbox_trawler"], "unbolted into the pockets")
	T.check(node.gone and node.collision_layer == 0 and not P.unbolt("part_gearbox_trawler"), "only once, and the hatch stays empty")
	T.check(P.nearest_salvage(Vector3.ZERO).item != "part_gearbox_trawler", "the next nearest is another part")
	# the radio notices the first part
	var said: Array = []
	var on_toast := func(t: String, _k: String) -> void: said.append(t)
	Events.toast.connect(on_toast)
	P.build_now(P.salvage.part_cells_lander); var cells: Node3D = P._parts.part_cells_lander
	P._notice_parts(cells.global_position + Vector3(8, 0, 0)); P._notice_parts(cells.global_position)
	Events.toast.disconnect(on_toast)
	T.check(said.size() == 1 and str(said[0]).contains("cell pack") and str(said[0]).contains("Unbolt it"), "one line at the first sighting: %s" % str(said))
	# a heavy one: off its bolts it hangs, and stays where it was
	var tid: String = P.salvage.part_propeller_brass
	P.build_now(tid); var prop: Node3D = P._parts.part_propeller_brass; var mount := prop.global_position
	p.teleport(mount + Vector3(-2.0, 1.0, 0)); await _ticks(3)
	prop.interact(p, "interact")
	var cid := "salvage:part_propeller_brass:" + tid
	var c: HeavyCrate = HeavyCrate.live(cid)
	T.check(c != null and c.part == "part_propeller_brass" and c.hanging and p.inventory.count("part_propeller_brass") == 0, "too heavy for the pockets: it hangs")
	if c == null: return
	await _ticks(120)
	T.check(c.global_position.distance_to(mount) < 0.3, "and does not fall (%.2f m)" % c.global_position.distance_to(mount))
	var ci: Dictionary = c.interact_info(p)
	T.check("A lift bag would raise it." in ci.lines and c.scan_info().id == "part:part_propeller_brass", "it says what it needs")
	# saved hanging, loaded hanging
	var data := {}; Events.game_saving.emit(data); data = bytes_to_var(var_to_bytes(data))
	c.queue_free(); P.setup(1337, []); Events.game_loading.emit(data); await _ticks(2)
	P.build_now(tid); await _ticks(2)
	c = HeavyCrate.live(cid)
	T.check(c != null and c.hanging and c.global_position.distance_to(mount) < 0.3, "loaded, it hangs where it was")
	T.check(str(P.salvage_state.get("part_gearbox_trawler", "")) == "taken", "and the taken one stays taken")
	P.build_now(P.salvage.part_gearbox_trawler)
	T.check((P._parts.part_gearbox_trawler as Node).get("gone") == true, "its hatch is still empty")
	# the bag, the tow, home
	p.inventory.add("lift_bag", 1)
	T.check(c.lift(p) and not c.hanging and c.moved(), "a lift bag takes it")
	await _ticks(240)
	T.check(c.state == HeavyCrate.LIFTED and c.global_position.distance_to(mount) < 12.0, "it floats by the wreck")
	c.tow(p)
	p.teleport(c.global_position + Vector3(0, 0.3, -6.0))
	var from := c.global_position
	await _ticks(180)
	T.check(c.global_position.distance_to(from) > 1.0, "and follows the diver (%.1f m)" % c.global_position.distance_to(from))
	# home: a base out here, with a locker near where it floats (a base over 400 m off is not asked)
	print("  the crate floats %.0f m from the base" % Sim.base.xform.origin.distance_to(c.global_position))
	Sim.base.xform.origin = c.global_position + Vector3(40, 0, 40)
	Sim.base.add_device("locker", Transform3D(Basis.IDENTITY, Sim.base.xform.affine_inverse() * (c.global_position + Vector3(2.0, 0, 0))))
	await _ticks(90)
	T.check(p.inventory.count("part_propeller_brass") == 1 and HeavyCrate.live(cid) == null, "by a locker it becomes the part, in the pockets")
	T.check(p.inventory.count("lift_bag") == 1, "and the bag comes back")
	T.check("part_propeller_brass" in taken and str(P.salvage_state.part_propeller_brass) == "taken", "the world knows it is taken")
	data = {}; Events.game_saving.emit(data); Events.game_loading.emit(bytes_to_var(var_to_bytes(data))); await _ticks(2)
	P.build_now(tid)
	T.check(HeavyCrate.live(cid) == null and (P._parts.part_propeller_brass as Node).get("gone") == true, "it does not come back")
	# a save from before the parts and the shallow finds: nothing moves, the parts are there
	var old := {}; P._save(old); (old.pois as Dictionary).erase("salvage")
	(old.pois as Dictionary).plan = ((old.pois as Dictionary).plan as Array).filter(func(e: Dictionary) -> bool: return not e.get("extra", false))
	var was: Dictionary = {}
	for e: Dictionary in (old.pois as Dictionary).plan: was[e.id] = e.pos
	P.setup(1337, []); P._load(old)
	T.check(P.finds.size() == was.size() + Layout.SHALLOW.size() + Layout.DEEP.size() and P.finds.all(func(e: Dictionary) -> bool: return not was.has(e.id) or e.pos == was[e.id]), "an old save gets the later finds, nothing else moves")
	T.check(P.salvage.size() == 6 and P.salvage_state.is_empty(), "and all six parts")
	Events.salvage_taken.disconnect(on_taken)
	Game.player = null; p.queue_free(); P.queue_free(); await _ticks(2)
