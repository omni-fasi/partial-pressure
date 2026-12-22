extends Node3D
## The three exploration machines, headless: a real Player flying the ROV over a patch of the real seabed (launch, speed, battery, claw,
## scan, tether, winch, parting, recovery), the sonar mast against stub places, and the recompression chamber on a real body.
const Dock := preload("res://sim/devices/rov_dock.gd")
const Mast := preload("res://sim/devices/sonar_mast.gd")
const Chamber := preload("res://sim/devices/recompression_chamber.gd")
var T
var sys := {}
var p: Player
var s: Structure
var org := Vector3.INF
var toasts: Array[String] = []
var scanned: Array[String] = []

class Places extends Node:
	var places: Array = []
	func list() -> Array: return places
	func hear(id: String) -> void: for e: Dictionary in places: if e.id == id: e.heard = true
class Rock extends StaticBody3D:
	var bites := 0.0
	func mine(work: float) -> Dictionary:
		bites += work
		if bites < 0.5: return {}
		bites -= 0.5; return {"ore_iron": 1}
class Wreckage extends StaticBody3D:
	func scan_info() -> Dictionary: return {"id": "test_wreckage", "title": "Bent plate", "text": "Bent."}
class Chest extends StaticBody3D:
	var inv := Inventory.new(4)
	func interact_info(_p: Node) -> Dictionary: return {"title": "Case", "lines": [], "actions": []}
	func interact(_p: Node, _a: String) -> void: pass
class Sealed extends Chest:
	var bp := "bp_test"

# ---- helpers
func g(x: float, z: float) -> float: return WorldGen.height(x, z)
func flat_spot() -> Vector3:
	var best := INF; var at := Vector3.INF
	for i in 900:
		var x := -1200.0 + (i % 30) * 80.0; var z := -1200.0 + int(i / 30) * 80.0; var h0 := g(x, z)
		if h0 > -25.0 or h0 < -60.0: continue
		var worst := 0.0
		for k in 16:
			var r := 12.5 if k < 8 else 25.0; var a := TAU * k / 8.0
			worst = maxf(worst, absf(g(x + cos(a) * r, z + sin(a) * r) - h0))
		if worst < best: best = worst; at = Vector3(x, h0, z)
		if best < 0.6: break
	return at
func hold(a: String, on := true) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)
func release() -> void: for a: String in InputActions.LIST: Input.action_release(a)
func ticks(n: int) -> void: for i in n: await get_tree().physics_frame
func toasted(part: String) -> bool: return toasts.any(func(t: String) -> bool: return part in t)
func shape(b: PhysicsBody3D, at: Vector3, r := 0.25) -> void:
	b.collision_layer = Defs.L_RESOURCE; b.collision_mask = 0; var c := CollisionShape3D.new(); var q := SphereShape3D.new(); q.radius = r; c.shape = q; b.add_child(c); add_child(b); b.global_position = at
func box(a: Vector3i, size: Vector3i, floor_type := "hull_syn") -> Compartment:
	for x in size.x: for y in size.y: for z in size.z:
		var c := a + Vector3i(x, y, z)
		for d in Structure.DIRS:
			var q := c + d - a
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z: s.set_panel(Structure.face_key(c, d), floor_type if d == Vector3i.DOWN else "hull_syn")
	Sim.step(0.001); return s.cell_comp.get(a)
func fill(r: Compartment, kpa: float, mix: Array) -> void: r.water = 0.0; r.temp = 295.0; r.mix = GasMix.at_pressure(mix, kpa, r.volume, 295.0)
func put(id: String, x: float, y: float, z: float) -> Device: return s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
func wire(a: Device, b: Device, type := "power") -> void:
	var pa := -1; var pb := -1
	for i in a.ports().size(): if pa < 0 and a.port_type(i) == type: pa = i
	for i in b.ports().size(): if pb < 0 and b.port_type(i) == type: pb = i
	s.add_line(type, 1, {"dev": a.uid, "port": pa}, {"dev": b.uid, "port": pb}, PackedVector3Array([s.port_local(a, pa), s.port_local(b, pb)]))
func run_for(sec: float) -> void: for i in int(sec * 10.0): Sim.step(0.1)

func run() -> void:
	Events.toast.connect(func(t: String, _k: String) -> void: toasts.append(t)); Events.scanned.connect(func(id: String) -> void: scanned.append(id))
	Game.seed_ = 1337; WorldGen.setup(1337); Game.state = Game.State.MENU; Sim.running = false; Game.creative = false; Game.difficulty = "standard"
	Engine.physics_ticks_per_second = 240; Engine.time_scale = 4.0; Engine.max_physics_steps_per_frame = 40
	_plans(); Game.world = self; _mast()
	org = flat_spot()
	T.check(org != Vector3.INF, "found a flat stretch of seabed")
	if org == Vector3.INF: return
	Sim.reset(org); s = Sim.base
	p = Player.new(); add_child(p); Game.player = p; p.start(true); p.suit.helmet = true
	await _rov(); await _rov_lost(); await _cave(); await _pool()
	await _chamber()
	release(); Game.player = null; Game.world = null; p.queue_free(); await ticks(3); Sim.reset()
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0; Engine.max_physics_steps_per_frame = 8

# ---- ROV -------------------------------------------------------------------------------------------------------------
var dock: Dock
var bank: Device
func rov() -> Node3D: return dock.node
func _dock_at_sea() -> void:
	Sim.reset(org); s = Sim.base; toasts.clear()
	bank = put("battery_bank", 6, 0.3, 0); bank.state.charge = 2.0e7
	dock = put("rov_dock", 0, 0.4, 0); wire(bank, dock)

func _rov() -> void:
	_dock_at_sea(); run_for(0.5)
	p.teleport(org + Vector3(0.7, 1.0, 2.0)); await ticks(5)
	T.check(dock.is_running() and dock.fault() == "", "the dock runs on the open seabed (%s)" % dock.status)
	var c := dock.charge(); run_for(20.0); T.check(dock.charge() > c + 0.02, "the cradle charges the vehicle (%.2f to %.2f)" % [c, dock.charge()])
	dock.state.charge = 0.0; dock.on_use(p, "interact"); T.check(dock.pilot == null and toasted("charging"), "an empty vehicle stays in the cradle and says so")
	dock.state.charge = Dock.CAPACITY; bank.on = false; bank.state.charge = 0.0; run_for(0.5)
	dock.on_use(p, "interact"); T.check(dock.pilot == null, "no power, no flying"); bank.on = true; bank.state.charge = 2.0e7; run_for(0.5)
	dock.on_use(p, "interact"); await ticks(20)
	T.check(dock.pilot == p and p.controlling == dock and rov() != null and dock.is_out(), "using it puts the diver at the console and the vehicle in the water")
	if rov() == null: return
	var r := rov(); T.check(r.camera.current, "the picture is the vehicle's"); T.check(r._hud != null, "with its instruments")
	hold("jump"); await ticks(240); release()
	var from := r.global_position; T.check(from.y > org.y + 2.0, "it climbs")
	c = dock.charge(); hold("move_forward"); await ticks(720); var v: float = r.velocity.length(); release()
	T.near(v, 2.3, 0.25, "cruises at its speed"); T.check(r.global_position.distance_to(from) > 4.0 and p.global_position.distance_to(org) < 4.0, "the vehicle flies and the diver stays")
	T.check(dock.charge() < c, "flying uses the battery (%.4f)" % (c - dock.charge())); T.check(absf(r.tether_out() - r.tail().distance_to(r.tether.points[0])) < 1.5, "the tether pays out (%.1f m)" % r.tether_out())
	hold("crouch"); await ticks(900); release(); T.check(r.altitude() > 0.15, "the seabed stops it even without a collider (%.2f m)" % r.altitude())
	hold("jump"); await ticks(120); release(); await ticks(60)
	# claw and scanner
	var ahead := func(d: float) -> Vector3: return r.camera.global_position - r.camera.global_basis.z * d
	var it := ItemDrop.spawn("scrap" if not Registry.item("scrap").is_empty() else "salvage", 2, ahead.call(1.2)); var id: String = it.item; it.freeze = true; await ticks(30)
	T.check(not r.target.is_empty() and r.target.claw, "sees a loose item in reach: %s" % str(r.target.get("title", "")))
	hold("primary"); await ticks(260); release(); T.check(dock.basket.count(id) == 2, "the claw puts it in the basket (%d)" % dock.basket.count(id)); await ticks(10)
	var w := Wreckage.new(); shape(w, ahead.call(6.0), 0.5); await ticks(40); hold("secondary"); await ticks(400); release()
	T.check("test_wreckage" in scanned, "the camera scans at a distance"); w.queue_free(); await ticks(10)
	var chest := Chest.new(); chest.inv.add("electronics", 1); shape(chest, ahead.call(1.2)); await ticks(30); hold("primary"); await ticks(260); release(); T.check(dock.basket.count("electronics") == 1 and chest.inv.is_empty(), "it empties a case"); chest.queue_free(); await ticks(10)
	var sealed := Sealed.new(); sealed.inv.add("gold" if not Registry.item("gold").is_empty() else "electronics", 1); shape(sealed, ahead.call(1.2)); await ticks(30); hold("primary"); await ticks(260); release()
	T.check(not sealed.inv.is_empty() and "diver" in r.said, "drawings are left to a diver"); sealed.queue_free(); await ticks(10)
	var rock := Rock.new(); shape(rock, ahead.call(1.2)); await ticks(30); hold("primary"); await ticks(400); release(); T.check(dock.basket.count("ore_iron") >= 1, "the claw breaks bits off a node (%d)" % dock.basket.count("ore_iron")); rock.queue_free()
	for i in 12: dock.basket.add("medkit", 50)
	var full := ItemDrop.spawn("glass", 1, ahead.call(1.2)); full.freeze = true; await ticks(30); T.check(r.take(full) == 0, "a full basket takes nothing more"); full.queue_free()
	for i in dock.basket.slots.size(): if dock.basket.slots[i].get("id", "") == "medkit": dock.basket.slots[i] = {}
	print("      us: sonar beam %.0f, keep out %.0f, wrap %.0f, look %.0f" % [_time(r._ping_beam), _time(r._keep_out), _time(func() -> void: r.tether.wrap(get_world_3d().direct_space_state, r._rids)), _time(r._look)])
	# leaving the console
	hold("interact"); await ticks(3); release(); await ticks(10)
	T.check(dock.pilot == null and p.controlling == null and p.camera.current and is_instance_valid(rov()) and dock.is_out(), "leaving the console leaves the vehicle hanging out there")
	# save, load
	var data := dock.to_data(); var where := r.global_position; var twin: Dock = load("res://sim/devices/rov_dock.gd").new(); twin.def_id = "rov_dock"; twin.def = dock.def; twin.structure = s; twin.xform = dock.xform; twin.nets.resize(dock.nets.size()); twin._setup()
	var copy: Dictionary = bytes_to_var(var_to_bytes(data)); twin.from_data(copy); twin._ensure(); await ticks(3)
	T.check(twin.rov() != null and twin.rov().global_position.distance_to(where) < 0.6 and twin.basket.count(id) == 2, "a saved vehicle comes back where it was, basket and all")
	if twin.rov(): T.near(twin.rov().tether_out(), r.tether_out(), 1.0, "on the same length of tether"); twin.on_removed()
	await ticks(3)
	# bring it back
	p.inventory = Inventory.new(32, "Pockets"); dock.on_use(p, "interact"); await ticks(10); T.check(dock.pilot == p, "takes the controls again")
	dock.reel(true); var n := 0
	while dock.is_out() and n < 8000: await ticks(20); n += 20
	T.check(dock.state.rov == "docked" and rov_gone(), "the winch brings it home"); T.check(dock.pilot == null, "and the pilot gets up"); T.check(p.inventory.count(id) == 2 and p.inventory.count("electronics") == 1, "with the catch in his pockets")
	T.check(toasted("brought home"), "and a line that says so")
	# an unpiloted run on a low battery
	dock.state.charge = Dock.CAPACITY; dock.on_use(p, "interact"); await ticks(10); hold("jump"); await ticks(500); release(); dock.state.charge = Dock.CAPACITY * 0.0501; hold("move_forward"); await ticks(900); release()
	T.check(toasted("battery low"), "a low battery calls the winch"); n = 0
	while dock.is_out() and n < 6000: await ticks(20); n += 20
	T.check(dock.state.rov == "docked", "and it gets home by itself")
func _time(what: Callable) -> float:
	var t0 := Time.get_ticks_usec()
	for i in 20: what.call()
	return (Time.get_ticks_usec() - t0) / 20.0
func rov_gone() -> bool: return dock.node == null

func _rov_lost() -> void:
	dock.state.charge = Dock.CAPACITY; p.end_control(); dock.on_use(p, "interact"); await ticks(20); var r := rov()
	if r == null: T.check(false, "flies a second time"); return
	r.global_position = r._home() + Vector3(0, 6.0, 149.2) if org.y < -12.0 else r.global_position; r._yaw = PI; r.rotation.y = PI; r._wrap_in = 1e9
	r.global_position.y = maxf(r.global_position.y, g(r.global_position.x, r.global_position.z) + 2.0); r.tether.set_end(r.tail()); await ticks(4)
	T.check(r.tether_out() > 146.0, "near the end of the tether (%.1f m)" % r.tether_out()); hold("move_forward"); await ticks(1000); release()
	T.check(is_instance_valid(r) and not r.adrift and r.tether_out() < Dock.TETHER + 0.6, "the tether holds against a gentle pull (%.2f m)" % r.tether_out())
	r._yaw = PI; dock.basket.add("glass", 1); hold("move_forward"); hold("sprint"); await ticks(100); T.check(r.strain > 0.0 and not r.adrift, "full thrust strains it first"); await ticks(1200); release()
	T.check(r.adrift and dock.state.rov == "adrift", "and then it parts"); T.check(dock.pilot == null and toasted("parted"), "the console says what to do")
	var twin := bytes_to_var(var_to_bytes(dock.to_data())) as Dictionary; T.check(twin.st.rov == "adrift", "adrift survives saving")
	var y := r.global_position.y; await ticks(1200); T.check(r.global_position.y <= y and r.altitude() > 0.1, "it settles on the seabed")
	T.check(r.interact_info(p).actions.size() == 1, "a diver can pick it up"); p.inventory = Inventory.new(32, "Pockets"); r.interact(p, "interact"); await ticks(3)
	T.check(p.inventory.count("rov") == 1 and p.inventory.count("glass") == 1 and dock.state.rov == "none", "the vehicle and its catch are in the pockets")
	run_for(0.2); dock.on_use(p, "interact"); T.check(dock.state.rov == "docked" and p.inventory.count("rov") == 0, "and it goes back in the cradle")

## Through the Sink, with no collider anywhere: the walls hold all the same.
func _cave() -> void:
	var c := WorldGen.cave("sink"); var spots: Dictionary = c.spots; var at := Vector3.INF
	for k: String in spots:
		if spots[k] is Vector3 and WorldGen.cave_void(spots[k]) < -1.5 and (at == Vector3.INF or (spots[k] as Vector3).y < at.y): at = spots[k]
	T.check(at != Vector3.INF, "a spot inside the Sink"); if at == Vector3.INF: return
	Sim.reset(at + Vector3(0, 1, 0)); s = Sim.base; dock = put("rov_dock", 0, 0, 0); dock.state.charge = Dock.CAPACITY; bank = put("battery_bank", 0, 0, 0); bank.state.charge = 2.0e7; wire(bank, dock); run_for(0.3)
	dock.on_use(p, "interact"); await ticks(5); var r := rov(); T.check(r != null, "flies in a cave"); if r == null: return
	var cost := 0.0
	r.global_position = at; var worst := -INF; var far := 0.0
	for k in 6:
		r._yaw = k * 1.05; r._pitch = 0.5 - k * 0.2; hold("move_forward")
		for i in 30: await ticks(20); worst = maxf(worst, r.Water.rock(r.global_position)); far = maxf(far, r.global_position.distance_to(at))
		release()
	T.check(worst < -0.05 and far > 3.0, "flies %.0f m about a cave and never into its walls (%.2f m)" % [far, worst])
	T.check(r.sonar.count(40.0) < r.BEAMS, "its sonar sees them"); print("      us in the cave: beam %.0f, keep out %.0f, wrap %.0f (%d anchors)" % [_time(r._ping_beam), _time(r._keep_out), _time(func() -> void: r.tether.wrap(get_world_3d().direct_space_state, r._rids)), r.tether.points.size()])
	print("      flew %.1f m from the start, tether %.1f m, clear at %.1f of %.1f" % [far, r.tether_out(), r.Water.ray(r.tether.last(), r.tail()), r.tether.last().distance_to(r.tail())])
	T.check(r.Water.ray(r.tether.last(), r.tail()) < 0.0, "the tether never runs through rock")
	for q: Vector3 in [Vector3(9, 2, 0), Vector3(14, 6, 9), Vector3(4, 9, 16), Vector3(-12, 8, 12)]:          # poked behind corners by hand: the line bends round them
		for i in 24:
			var next: Vector3 = r.global_position.lerp(at + q, 0.12); if r.Water.rock(next) < -0.3: r.global_position = next
			r.tether.set_end(r.tail()); var t0 := Time.get_ticks_usec(); r.tether.wrap(get_world_3d().direct_space_state, r._rids); cost = maxf(cost, Time.get_ticks_usec() - t0)
	print("      worst wrap %.1f ms, %d anchors" % [cost / 1000.0, r.tether.points.size()])
	p.end_control(); dock.on_removed(); await ticks(3)

func _pool() -> void:
	Sim.reset(org + Vector3(0, 2.0, 0)); s = Sim.base
	var r := box(Vector3i(0, 0, 0), Vector3i(2, 1, 1)); fill(r, Ocean.pressure(org.y + 2.0), [0.1, 0.9])
	dock = put("rov_dock", 1.5, 0.0, 1.2); dock.state.charge = Dock.CAPACITY; bank = put("battery_bank", 4.4, 0, 0.6); bank.state.charge = 2.0e7; wire(bank, dock); run_for(0.3)
	T.check(dock.status == "Needs open water or a moon pool", "a dry room without a pool will not do (%s)" % dock.status)
	s.set_panel(Structure.face_key(Vector3i(1, 0, 0), Vector3i.DOWN), "moonpool"); Sim.step(0.001); fill(s.cell_comp[Vector3i(0, 0, 0)], Ocean.pressure(org.y + 2.0), [0.1, 0.9]); run_for(0.1)
	T.check(dock._way_out().size() > 0 and (dock._way_out().points as Array).size() == 3, "with one the tether runs over its rim"); dock.launch(); await ticks(30)
	T.check(rov() != null and rov().global_position.y < org.y + 2.0 and rov()._wet, "and the vehicle starts below it"); T.check(rov() != null and rov().tether.points.size() >= 3, "on a tether through the pool")
	s.remove_device(dock.uid) if s.has_method("remove_device") else dock.on_removed(); await ticks(3); T.check(get_tree().get_nodes_in_group("lost_rov").is_empty() and get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("ROV")).is_empty(), "taking the dock away takes the vehicle too")

# ---- mast ------------------------------------------------------------------------------------------------------------
func _mast() -> void:
	Sim.reset(Vector3(0, -50, 0)); s = Sim.base; var sites := Places.new(); var pois := Places.new(); add_child(sites); add_child(pois); sys = {"sites": sites, "pois": pois}
	for i in 5: sites.places.append({"id": "s%d" % i, "name": "Site %d" % i, "kind": "wreck", "pos": Vector3(100 + i * 90, -60, 0), "radius": 10.0, "found": false, "heard": false})
	sites.places.append({"id": "far", "name": "Far", "kind": "wreck", "pos": Vector3(0, -60, 700), "radius": 10.0, "found": false, "heard": false})
	pois.places.append({"id": "p0", "name": "Cache", "kind": "cache", "pos": Vector3(0, -55, -50), "radius": 3.0, "found": false, "heard": false})
	var m: Mast = put("sonar_mast", 0, 0, 0); run_for(40.0); T.check(not pois.places[0].heard and m.status == "No power cable", "no power, no sweep (%s)" % m.status)
	var b := put("battery_bank", 6, 0, 0); b.state.charge = 2.0e7; wire(b, m); toasts.clear(); run_for(31.0)
	T.check(m.active and pois.places[0].heard and sites.places[0].heard and sites.places[1].heard, "the first sweep marks the three nearest"); T.check(not sites.places[2].heard, "and leaves the rest for the next")
	T.check(toasted("50 m north") and toasted("2 more"), "and says what and where: %s" % (toasts[0] if toasts.size() > 0 else "nothing"))
	T.near(m.demand(0), 400.0, 1.0, "draws its 400 W"); run_for(30.0); T.check(sites.places[4].heard and not sites.places[5].heard, "600 m is as far as it hears"); T.check(m.contacts().size() == 6 and m.contacts()[0].id == "p0", "contacts are nearest first")
	toasts.clear(); run_for(31.0); T.check(toasts.is_empty(), "nothing new, nothing said"); T.check(m.readouts().size() >= 4, "readouts")
	var d: Dictionary = bytes_to_var(var_to_bytes(m.to_data())); var t := float(m.state.t); m._setup(); m.from_data(d); T.near(float(m.state.t), t, 0.01, "keeps its place in the sweep")
	sys = {}; sites.queue_free(); pois.queue_free()

# ---- chamber ---------------------------------------------------------------------------------------------------------
## The planner by itself.
func _plans() -> void:
	var tissues := [{"n2": 420.0, "he": 0.0}, {"n2": 330.0, "he": 0.0}, {"n2": 180.0, "he": 0.0}]
	var a := Chamber.plan(tissues, 0.3, 215.0, 400.0, 215.0, PackedFloat64Array([35.0, 180.0, 0.0]), PackedFloat64Array([0.21, 0.79, 0.0])); var kpa := INF; var falling := true; var sum := 0.0
	for e: Array in a: falling = falling and float(e[0]) < kpa; kpa = e[0]; sum += float(e[1])
	T.check(a.size() >= 3 and falling and absf(kpa - 215.0) < 0.5, "a plan is a staircase down to the room: %s" % str(a.map(func(e: Array) -> Array: return [int(e[0]), int(e[1])])))
	var b := Chamber.plan(tissues, 0.3, 215.0, 400.0, 215.0, PackedFloat64Array([35.0, 180.0, 0.0]), PackedFloat64Array([1.0, 0.0, 0.0])); var rich := 0.0
	for e: Array in b: rich += float(e[1])
	T.check(rich < sum, "oxygen makes it shorter (%d s against %d s)" % [int(rich), int(sum)])
	var t0 := Time.get_ticks_usec(); for i in 5: Chamber.plan(tissues, 0.3, 215.0, 400.0, 215.0, PackedFloat64Array([35.0, 180.0, 0.0]), PackedFloat64Array([0.21, 0.79, 0.0]))
	T.check(true, "plan: %.2f ms" % ((Time.get_ticks_usec() - t0) / 5000.0)); print("      %s, %d s" % [str(a), int(sum)])

func _bent(kpa: float) -> void: p.physio.reset(); p.physio._fresh = false; p.physio.saturate(kpa, 0.79); p.physio.tissues[2] = {"n2": kpa * 0.45, "he": 0.0}; p.physio.bends = 0.3
func _chamber() -> void:
	var deep := 30.0; Sim.reset(Vector3(org.x, -deep, org.z)); s = Sim.base; var amb := 215.0
	var r := box(Vector3i(0, 0, 0), Vector3i(2, 1, 1)); fill(r, amb, [35.0, 180.0])
	var c: Chamber = put("recompression_chamber", 1.6, 0, 1.0); var out := s.to_world(Vector3(1.6, 0.05, 2.4))
	p.teleport(out); p.suit.helmet = true; await ticks(5); _bent(600.0); toasts.clear()
	c.on_use(p, "interact"); T.check(c.patient == null and toasted("No power cable"), "no power, no treatment (%s)" % str(toasts))
	bank = put("battery_bank", 5.0, 0, 0.6); bank.state.charge = 2.0e7; wire(bank, c); run_for(0.3); toasts.clear()
	c.on_use(p, "interact"); T.check(c.patient == null and toasted("No gas pipe"), "no pipe, no treatment (%s)" % str(toasts))
	var tank := put("tank_gas_large", 3.6, 0, 0.8); wire(tank, c, "gas"); run_for(0.2); var n := c.supply_net(); toasts.clear()
	n.mix = GasMix.at_pressure([0.05, 0.95], 900.0, n.volume, 295.0); c.on_use(p, "interact"); T.check(c.patient == null and toasted("Too little oxygen"), "nor on gas nobody can breathe")
	n.mix = GasMix.at_pressure([0.21, 0.79], 3000.0, n.volume, 295.0); var mol := n.mix.total()
	p.physio.saturate(215.0, 0.79); p.physio.bends = 0.0; toasts.clear(); c.on_use(p, "interact"); T.check(c.patient == null and toasted("Nothing to treat"), "a well diver is sent away")
	_bent(600.0); toasts.clear(); c.on_use(p, "interact"); await ticks(3)
	T.check(c.patient == p and p.controlling == c, "a bent diver lies down (%s)" % str(toasts)); T.check(p.medium.comp == c.cabin and not p.suit.helmet, "and breathes the chamber")
	T.near(c.kpa(), amb, 3.0, "which starts at room pressure"); var plan0 := c.left; var goal := float(c.state.goal); T.check(c.schedule.size() >= 2 and plan0 > 30.0, "a schedule of %d stops, %d s, to %d kPa" % [c.schedule.size(), int(plan0), int(goal)])
	# press, then watch every stop
	var top := 0.0; var t := 0.0; var worst := 0.0; var saw_r := 0.0; var room0 := r.pressure()
	while c.state.phase == "press" and t < 60.0: Sim.step(0.1); c._lend_air(); t += 0.1
	T.near(c.kpa(), goal, 2.0, "pressed in %.0f s" % t); T.check(n.mix.total() < mol - 5.0, "with gas from the pipe (%.0f mol)" % (mol - n.mix.total())); T.check(p.physio.supersaturation() < 0.9, "the bubbles shrink")
	run_for(10.0); var d: Dictionary = bytes_to_var(var_to_bytes(c.to_data())); T.check(d.st.inside == true and (d.st.cabin as Array).size() == 6, "saving inside keeps the pressure")
	# getting up too early
	hold("interact"); await ticks(3); release(); await ticks(3); T.check(c.patient == p and toasted("Too early"), "the first press only warns")
	bank.state.charge = 0.0; bank.on = false; run_for(5.0); var held := c.kpa(); run_for(10.0); T.near(c.kpa(), held, 3.0, "without power the pressure is held (%s)" % c.status); T.check("No power" in c.status, "and it says so"); bank.on = true; bank.state.charge = 2.0e7
	# the way up, dozing
	run_for(3.2); var ahead := c.left; hold("primary"); var guard := 0; var was := Sim.time; Sim.running = true
	while c.patient != null and c.state.phase != "done" and guard < 14000: await ticks(4); guard += 4; top = maxf(top, c.kpa()); if c.state.phase == "rise": saw_r = maxf(saw_r, p.physio.supersaturation()); worst = maxf(worst, p.physio.cns)
	Sim.running = false; release(); var took := Sim.time - was
	T.check(c.state.phase == "done", "comes out clear (%s, %d s, plan said %d s)" % [c.state.phase, int(took), int(plan0)]); T.check(absf(took - plan0) < plan0 * 0.3 + 40.0, "about when the plan said"); T.check(absf(took - ahead) < ahead * 0.12 + 10.0, "the forecast is the treatment: %d s against %d s" % [int(ahead), int(took)])
	T.check(p.physio.bends < 0.02 and p.physio.health > 60.0 and not p.physio.dead, "no bends, health %d" % int(p.physio.health)); T.check(saw_r < 1.0, "never past what the tissues take (%.2f)" % saw_r); T.check(worst < 0.3, "nor near a convulsion (%.2f)" % worst)
	T.near(c.kpa(), r.pressure(), 2.0, "the hatch opens at room pressure"); T.near(r.pressure(), room0, 25.0, "the room is as it was")
	hold("interact"); await ticks(3); release(); await ticks(5); T.check(c.patient == null and p.controlling == null and p.global_position.distance_to(out) < 0.6 and p.suit.helmet, "gets up where he lay down, helmet back on"); T.check(p.physio.supersaturation(r.pressure()) <= 1.0, "and stays well")
	# forcing the hatch, and coming back to a saved treatment
	_bent(600.0); c.on_use(p, "interact"); run_for(6.0); await ticks(5); hold("interact"); await ticks(3); release(); await ticks(100); hold("interact"); await ticks(3); release(); await ticks(3); T.check(c.patient == null, "a second press opens the hatch anyway")
	_bent(600.0); c.on_use(p, "interact"); run_for(8.0); d = bytes_to_var(var_to_bytes(c.to_data())); var k := c.kpa(); c._let_go(); p.controlling = null; p.mode = Player.Mode.WALK; c.from_data(d); run_for(0.1); T.check(c.patient == p and absf(c.kpa() - k) < 8.0, "a saved treatment goes on after loading (%d kPa, was %d)" % [int(c.kpa()), int(k)])
	p.physio.dead = true; p.end_control(); T.check(c.patient == null and c.cabin == null, "the dead are let out"); p.physio.reset()
