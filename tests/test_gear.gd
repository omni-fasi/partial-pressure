extends Node3D
## The exploration gear, headless: a real Player in open water over a patch of the real seabed (a height map like the terrain's own
## collider), among a few hand-made rocks, with stub sites and pois.
## Reel (length, bends, follow, reel in, the end of the spool), light sticks (landing, expiry, the light budget), marker buoys (the list),
## pinger (rock, an opening, metal echoes, hear), detector (strength, dig), lift bag and heavy crate (gas, rise, tow, open, dump),
## scooter battery and charging, mk2 speed, and saving and loading all of it.
const Recorder := preload("res://main/recorder.gd")
var T
var sys := {}                                  ## Game.sys() reads this: the test node stands in for the game world
var p: Player
var org := Vector3.INF                         ## a flat stretch of seabed, found at the start

class SitesStub extends Node:
	var places: Array = []
	var heard: Array = []
	func list() -> Array: return places
	func hear(id: String) -> void: heard.append(id)
class PoisStub extends SitesStub:
	var caches: Array[Vector3] = []
	var dug := 0
	func buried_near(pos: Vector3, radius: float) -> Array[Vector3]:
		var out: Array[Vector3] = []
		for c in caches: if c.distance_to(pos) <= radius: out.append(c)
		return out
	func dig(pos: Vector3) -> Dictionary:
		for c in caches:
			if c.distance_to(pos) < 0.5: caches.erase(c); dug += 1; return {"data_tape": 1, "salvage": 3}
		return {}

func g(x: float, z: float) -> float: return WorldGen.height(x, z)
## Somewhere 20 to 60 m deep where the seabed stays within a metre for 25 m round.
func flat_spot() -> Vector3:
	var best := INF; var at := Vector3.INF
	for i in 900:
		var x := -1200.0 + (i % 30) * 80.0; var z := -1200.0 + int(i / 30) * 80.0; var h0 := g(x, z)
		if h0 > -20.0 or h0 < -60.0: continue
		var worst := 0.0
		for k in 16:
			var r := 12.5 if k < 8 else 25.0; var a := TAU * k / 8.0
			worst = maxf(worst, absf(g(x + cos(a) * r, z + sin(a) * r) - h0))
		if worst < best: best = worst; at = Vector3(x, h0, z)
		if best < 0.6: break
	return at
## The seabed round `org` as a height map, 1 m apart, the way the terrain's own collider is made.
func seabed() -> void:
	var n := 129; var data := PackedFloat32Array(); data.resize(n * n)
	for z in n: for x in n: data[z * n + x] = g(org.x + x - 64.0, org.z + z - 64.0)
	var h := HeightMapShape3D.new(); h.map_width = n; h.map_depth = n; h.map_data = data
	var body := StaticBody3D.new(); body.collision_layer = Defs.L_TERRAIN; body.collision_mask = 0; var c := CollisionShape3D.new(); c.shape = h; body.add_child(c)
	body.position = Vector3(org.x, 0, org.z); add_child(body)
## A point `y` metres above the seabed at org + (x, z).
func above(x: float, y: float, z: float) -> Vector3: return Vector3(org.x + x, g(org.x + x, org.z + z) + y, org.z + z)
## Moves the diver there in small steps, a few ticks each, the way swimming would.
func glide(to: Vector3, step := 0.15) -> void:
	var from := p.global_position; var n := maxi(1, ceili(from.distance_to(to) / step))
	for i in n: p.teleport(from.lerp(to, float(i + 1) / n)); p.velocity = Vector3.ZERO; await ticks(4)
func acts() -> Array:
	var out: Array = []
	for a: Dictionary in p.tool_info.get("actions", []): out.append(String(a.get("text", "")))
	return out

func box(lo: Vector3, hi: Vector3, layer := Defs.L_TERRAIN) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = hi - lo; c.shape = s; b.add_child(c); b.position = (lo + hi) * 0.5; add_child(b)
	return b
func hold(a: String, on := true) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)
func release() -> void:
	for a: String in InputActions.LIST: Input.action_release(a)
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func face(to: Vector3) -> void:
	var d := to - p.eye_pos(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
func take(id: String, n := 1, meta := {}) -> void:
	p.inventory.slots[0] = {"id": id, "count": n}
	if not meta.is_empty(): p.inventory.slots[0]["meta"] = meta.duplicate(true)
	p.held_slot = 1; p.select_slot(0); p.inventory.changed.emit(); await ticks(40)
func put(at: Vector3) -> void: p.teleport(at); p.velocity = Vector3.ZERO; await ticks(3)
func gw() -> GearWorld: return GearWorld.it

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Sim.reset(Vector3(0, -200, -400)); Game.creative = false; Game.difficulty = "standard"; Game.known = {}
	Engine.physics_ticks_per_second = 300; Engine.time_scale = 5.0; Engine.max_physics_steps_per_frame = 40
	Game.world = self
	org = flat_spot()
	T.check(org != Vector3.INF, "found a flat stretch of seabed at %s" % str(org))
	if org == Vector3.INF: return
	seabed()
	p = Player.new(); add_child(p); Game.player = p; p.start(true); p.suit.helmet = true
	await put(above(0, 2.0, 0))
	T.check(gw() != null and gw().get_parent() == self, "the hands make a GearWorld in the game world")
	T.check(p.swimming, "swims in open water")
	for stage: Callable in [_reel, _sticks, _buoys, _pinger, _detector, _crate, _scooter, _save]:
		release(); await stage.call()
	release(); Game.player = null; Game.world = null; p.queue_free(); await ticks(3)
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0; Engine.max_physics_steps_per_frame = 8

# ---- reel ------------------------------------------------------------------------------------------------------------
func _reel() -> void:
	var rock := box(org + Vector3(-1, -3, -6), org + Vector3(1, 4, -4))           # a boulder north of the diver
	await take("reel")
	T.check(p.hands.tool is ToolReel, "holds the reel")
	var reel := p.hands.tool as ToolReel
	await put(above(0, 1.6, -1.6)); face(org + Vector3(0, 1.6, -4)); await ticks(8)
	T.check(not reel.aim_tie().is_empty(), "aims at the rock within reach (%.2f m)" % p.interactor.distance)
	T.check("Tie off here" in acts(), "offers to tie off: %s" % str(acts()))
	hold("primary"); await ticks(2); release(); await ticks(2)
	var l := reel.line
	T.check(l != null and gw().lines.size() == 1 and l.laying, "primary on rock ties off and starts laying")
	if l == null: return
	T.near(l.points[0].z, org.z - 3.97, 0.1, "the tie-off sits on the rock face")
	T.check(int((p.held().get("meta", {}) as Dictionary).get("line", 0)) == l.uid, "the reel remembers its line")
	await glide(above(6, 2.0, 2)); await ticks(10)
	T.near(l.length(), l.points[0].distance_to(reel.muzzle_world()), 0.05, "length is the straight run to the reel")
	T.check(l.points.size() == 1, "no bends in open water")
	# round a corner: swim past the end of a wall and in behind it
	var wall := box(org + Vector3(-3, -3, 6), org + Vector3(4, 6, 7))
	await ticks(3); await glide(above(6, 2.0, 13)); await glide(above(1.5, 2.0, 13)); await ticks(10)
	T.check(l.points.size() >= 2 and l.ties[1] == 0, "the line bends round the rock (%d anchors)" % l.points.size())
	var clear := true
	for i in l.points.size():
		var b := l.points[i + 1] if i + 1 < l.points.size() else l.end
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(l.points[i], b, GuideLine.WRAP_MASK, [p.get_rid()])).is_empty(): clear = false
	T.check(clear, "and never runs through it")
	T.check(l.length() > l.points[0].distance_to(l.end) + 0.1, "a bent line is longer than the straight run")
	wall.queue_free(); await ticks(4); await put(above(0, 2.0, 14)); await ticks(40)
	T.check(l.points.size() == 1, "with the rock gone the bends come free again")
	# a hand tie-off stays
	await glide(above(3.5, 1.6, 12))
	var post := box(org + Vector3(1.5, -3, 9.5), org + Vector3(2.5, 5, 10.5))                  # beside the line, not across it
	await ticks(3); face(above(2.0, 1.6, 10.0)); await ticks(8)
	hold("primary"); await ticks(2); release(); await ticks(4)
	T.check(l.points.size() == 2 and l.ties[1] == 1, "primary on rock while laying adds a tie-off")
	post.queue_free(); await ticks(4); await put(above(0, 2.0, 16)); await ticks(40)
	T.check(l.points.size() == 2, "a hand tie-off does not come free")
	# the end of the spool
	await put(above(0, 2.0, 160)); await ticks(3)
	T.check(l.length() > GuideLine.MAX_LEN and p.velocity.z < 0.0, "past 150 m the line pulls the diver back")
	await put(above(0, 2.0, 16)); await ticks(3)
	# put it away: the line is clipped off where the reel was
	var end_before := reel.muzzle_world()
	await take("cutter")
	T.check(not l.laying and l.end.distance_to(end_before) < 0.5, "putting the reel away clips the line off")
	# follow mode from the side of the line
	await put(above(1.2, 1.6, 6)); face(org + Vector3(30, 1.6, 6)); await ticks(15)
	T.check(gw().near_line == l, "beside the line it is found")
	T.check("Follow the line home" in acts(), "the prompt offers to follow it home: %s" % str(acts()))
	var d0 := p.global_position.distance_to(l.points[0])
	hold("interact"); await ticks(150); release()
	var d1 := p.global_position.distance_to(l.points[0])
	T.check(d1 < d0 - 2.0, "holding the use key pulls the diver home along the line (%.1f -> %.1f m)" % [d0, d1])
	T.check(gw().near_line == l and gw().near_dist < GearWorld.FOLLOW_REACH, "and keeps them on it (%.2f m off)" % gw().near_dist)
	# take it up again and reel in
	p.inventory.slots[0] = {"id": "reel", "count": 1, "meta": {"line": l.uid}}; p.hands.refresh(); await ticks(40)
	reel = p.hands.tool as ToolReel
	await put(l.end + Vector3(0, -0.4, 1.0)); await ticks(3)
	T.check("Take up the line" in acts(), "at its end the reel offers to take the line up: %s" % str(acts()))
	hold("primary"); await ticks(2); release(); await ticks(2)
	T.check(reel.line == l and l.laying, "the reel takes up its own line at the end")
	var len0 := l.length()
	hold("secondary"); await ticks(600); release(); await ticks(3)
	T.check(gw().lines.is_empty() or l.length() < len0 - 6.0, "reeling in winds the line and pulls the diver back (%.1f of %.1f m left)" % [l.length() if is_instance_valid(l) else 0.0, len0])
	if not gw().lines.is_empty(): hold("secondary"); await ticks(1500); release(); await ticks(3)
	T.check(gw().lines.is_empty(), "all the way in: the line is gone")
	T.check(not (p.held().get("meta", {}) as Dictionary).has("line"), "and the reel is free for a new one")
	rock.queue_free(); await ticks(3)
	# round a pillar and back behind it: the line stays round the pillar even where the tie-off could see the reel straight
	var pillar := box(org + Vector3(-8.9, -3, -1), org + Vector3(-7.1, 6, 1)); await ticks(2)
	var m := gw().add_line(org + Vector3(-11.5, 2.5, 13)); var y := 2.5
	sweep(m, [org + Vector3(-5.8, y, 4), org + Vector3(-5.8, y, -4), org + Vector3(-9.5, y, -7), org + Vector3(-9.2, y, -14)])
	T.check(m.points.size() == 3, "taken round the pillar the line holds two bends: %d anchors" % m.points.size())
	T.check(clear_of(m, [pillar]), "and never runs through it")
	T.check(get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(m.points[0], m.end, GuideLine.WRAP_MASK)).is_empty(), "though the tie-off could see the reel straight")
	sweep(m, [org + Vector3(-9.5, y, -7), org + Vector3(-5.8, y, -4), org + Vector3(-5.8, y, 4)])
	T.check(m.points.size() == 1, "swimming back round, the bends come free: %d anchors" % m.points.size())
	sweep(m, [org + Vector3(-5.8, y, -4), org + Vector3(-9.5, y, -7)])
	var held := m.points.size()
	pillar.queue_free(); await ticks(3); sweep(m, [org + Vector3(-9.6, y, -7.2)])
	T.check(held >= 2 and m.points.size() == 1, "and a bend lets go when its rock is gone (%d then %d)" % [held, m.points.size()])
	gw().remove_line(m); await ticks(2)

## Moves the free end of a line along a path in short steps, wrapping it as the reel does.
func sweep(l: GuideLine, path: Array) -> void:
	var space := get_world_3d().direct_space_state; var ex: Array[RID] = []
	for to: Vector3 in path:
		var from := l.end; var n := maxi(1, ceili(from.distance_to(to) / 0.2))
		for i in n: l.set_end(from.lerp(to, float(i + 1) / n)); l.wrap(space, ex)
func clear_of(l: GuideLine, rocks: Array) -> bool:
	var space := get_world_3d().direct_space_state
	for i in l.points.size():
		var b := l.points[i + 1] if i + 1 < l.points.size() else l.end
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(l.points[i], b, GuideLine.WRAP_MASK))
		if not h.is_empty() and h.collider in rocks: return false
	return true

# ---- light sticks ----------------------------------------------------------------------------------------------------
func _sticks() -> void:
	await put(above(0, 2.0, 0)); await take("chem_light", 10)
	T.check(p.hands.tool is ToolChemLight, "holds the light sticks")
	face(above(0, 0, -6)); hold("primary"); await ticks(3); release(); await ticks(120)
	T.check(p.inventory.count("chem_light") == 9, "one is thrown")
	T.check(gw().sticks.size() == 1, "it is in the world")
	if gw().sticks.is_empty(): return
	var s := gw().sticks[0]
	var up := s.global_position.y - g(s.global_position.x, s.global_position.z)
	T.check(s.stuck and up < 0.2, "it lands on the bottom and sticks (%.2f m up)" % up)
	T.check(s.lit() and s.brightness() > 0.9, "and glows")
	var here := s.global_position; await ticks(60); T.check(s.global_position.distance_to(here) < 0.01, "it stays where it landed")
	(p.hands.tool as ToolChemLight).colour = 1
	for i in 5: ChemLight.throw(above(i * 3.0 + 3.0, 0.1, 0), Vector3.ZERO, i % 2)
	await ticks(5); gw().light_budget()
	T.check(gw().lamps_lit() == GearWorld.LIGHTS, "only %d sticks get a real light: %d lit" % [GearWorld.LIGHTS, gw().lamps_lit()])
	T.check(gw().sticks.size() == 6, "six sticks glow")
	var t0 := Sim.time
	Sim.time = t0 + ChemLight.LIFE - 30.0; T.check(s.lit() and s.brightness() < 0.6, "it fades in its last minute")
	Sim.time = t0 + ChemLight.LIFE + 1.0; T.check(not s.lit() and s.brightness() == 0.0, "after ten minutes it is spent")
	gw().light_budget(); T.check(gw().lamps_lit() == 0, "spent sticks cast no light")
	Sim.time = t0 + ChemLight.LIFE + ChemLight.LITTER + 5.0; await ticks(300)
	T.check(gw().sticks.is_empty(), "and a while later they are gone")
	Sim.time = t0

# ---- marker buoys ----------------------------------------------------------------------------------------------------
func _buoys() -> void:
	if Recorder.it == null: add_child(Recorder.new())        # the map's own marks
	await put(above(0, 1.5, 0)); await take("marker_buoy", 3)
	T.check(p.hands.tool is ToolBuoy, "holds the buoys")
	face(above(0, 0, -2.5)); await ticks(8)
	hold("primary"); await ticks(2); release(); await ticks(4)
	T.check(gw().buoys.size() == 1 and p.inventory.count("marker_buoy") == 2, "primary sets one down")
	var l := GearMarkers.list()
	T.check(l.size() == 1 and l[0].name == "Buoy 1" and (l[0].pos as Vector3).distance_to(above(0, MarkerBuoy.RISE + 0.35, -2.5)) < 1.0, "the list shows it with its number and where it is: %s" % str(l))
	face(org + Vector3(4, 30, -3)); await ticks(8)
	hold("primary"); await ticks(2); release(); await ticks(4)
	var b2 := gw().buoys[1].global_position if gw().buoys.size() == 2 else Vector3.INF
	T.check(b2 != Vector3.INF and absf(b2.y - g(b2.x, b2.z)) < 0.1 and Vector2(b2.x - p.global_position.x, b2.z - p.global_position.z).length() < 0.5, "with nothing in reach it goes straight down below the diver: %s, diver at %s, seabed %.2f" % [str(b2), str(p.global_position), g(b2.x, b2.z)])
	T.check(GearMarkers.list()[1].name == "Buoy 2", "the next one is Buoy 2")
	gw().buoys[0].rename("North cave")
	T.check(GearMarkers.list()[0].name == "North cave", "a buoy can be renamed")
	T.check(Recorder.it.markers.filter(func(m: Dictionary) -> bool: return m.has("buoy")).map(func(m: Dictionary) -> String: return m.name) == ["North cave", "Buoy 2"], "both are on the map under their names: %s" % str(Recorder.it.markers))
	T.check(get_tree().get_first_node_in_group("markers") == gw() and gw().list().size() == 2, "the markers node lists them too")
	gw().buoys[1].interact(p, "interact"); await ticks(3)
	T.check(GearMarkers.list().size() == 1 and p.inventory.count("marker_buoy") == 2, "taking one back returns it to the pockets")
	var info := gw().buoys[0].interact_info(p)
	T.check(info.title == "North cave" and info.actions.size() == 2, "a buoy says its name and offers take back and rename")

# ---- pinger ----------------------------------------------------------------------------------------------------------
func _pinger() -> void:
	var sites := SitesStub.new(); var pois := PoisStub.new(); add_child(sites); add_child(pois); sys["sites"] = sites; sys["pois"] = pois
	var c := above(0, 2.0, 0)
	sites.places = [{"id": "w1", "name": "Large metal echo", "pos": c + Vector3(30, -1, 10), "found": false, "heard": false}]
	pois.places = [{"id": "p1", "name": "Lifeboat", "kind": "lifeboat", "pos": c + Vector3(-20, 0, 0), "found": true, "heard": true},
		{"id": "p2", "name": "Far trawler", "kind": "trawler", "pos": c + Vector3(200, 0, 0), "found": false, "heard": false}]
	# a square room of rock 15 m round the diver with a 3 m gap in the north wall
	var walls: Array[StaticBody3D] = [box(c + Vector3(-15, -8, -16), c + Vector3(-1.5, 10, -15)), box(c + Vector3(1.5, -8, -16), c + Vector3(15, 10, -15)),
		box(c + Vector3(-15, -8, 15), c + Vector3(15, 10, 16)), box(c + Vector3(-16, -8, -15), c + Vector3(-15, 10, 15)), box(c + Vector3(15, -8, -15), c + Vector3(16, 10, 15))]
	await put(c - Vector3(0, 0.4, 0)); await take("pinger")
	var pg := p.hands.tool as ToolPinger
	T.check(pg != null, "holds the pinger")
	hold("primary"); await ticks(2); release()
	T.check(not pg.done and pg.sweep_bearing() >= 0.0, "a ping starts a sweep")
	T.check(not pg.ping(), "the transducer needs a moment before the next ping")
	var first := pg.rock.size(); await ticks(3)
	T.check(pg.rock.size() > first and pg.rock.size() < ToolPinger.AZ * ToolPinger.ELEV.size(), "rays go out over several ticks, not all at once")
	await ticks(320)
	T.check(pg.done, "the sweep finishes")
	T.check(pg.rock.size() > 200, "rock comes back: %d returns" % pg.rock.size())
	var on_walls := 0
	for q in pg.rock: if absf(absf(q.x - c.x) - 15.0) < 0.2 or absf(absf(q.z - c.z) - 15.0) < 0.2 or q.y < g(q.x, q.z) + 0.15: on_walls += 1
	T.check(on_walls == pg.rock.size(), "every return is on the rock: %d of %d" % [on_walls, pg.rock.size()])
	var kinds := {}
	for e: Dictionary in pg.echoes: kinds[e.label] = e
	T.check(kinds.has("Large metal echo"), "an unknown wreck is a large metal echo: %s" % str(kinds.keys()))
	T.check(kinds.has("Lifeboat"), "a found one is named")
	T.check(not kinds.has("Far trawler") and not kinds.has("Metal echo"), "nothing past 80 m")
	T.check(sites.heard == ["w1"] and pois.heard.is_empty(), "the unknown echo is marked as heard on the map: %s %s" % [sites.heard, pois.heard])
	var gaps := pg.echoes.filter(func(e: Dictionary) -> bool: return e.kind == "opening")
	T.check(gaps.size() == 1, "one opening in the rock: %d" % gaps.size())
	if gaps.size() == 1:
		var g: Vector3 = gaps[0].pos
		T.check(g.z < c.z - 12.0 and absf(g.x - c.x) < 3.0, "the opening is the gap in the north wall: %s" % str(g - c))
	T.check(pg._layer.visible and pg._scope.alpha > 0.5, "the scope is up on the HUD")
	await ticks(int(ToolPinger.SHOW * 60.0) + 30)
	T.check(not pg._layer.visible, "the picture fades after a while")
	for w in walls: w.queue_free()
	sites.queue_free(); sys.erase("sites")

# ---- detector --------------------------------------------------------------------------------------------------------
func _detector() -> void:
	var pois: PoisStub = sys["pois"]
	var spot := above(15, 0, -15)
	var cache := spot + Vector3(0, -0.3, 0); pois.caches = [cache]
	await take("detector")
	var det := p.hands.tool as ToolDetector
	await put(spot + Vector3(0, 1.5, 9.0)); face(spot + Vector3(0, 1.5, 0)); await ticks(80)
	var far := det.strength
	await put(spot + Vector3(0, 1.5, 1.5)); face(spot + Vector3(0, 1.5, -5)); await ticks(80)
	var near := det.strength
	T.check(far > 0.0 and near > far + 0.4, "the needle climbs as the coil closes in (%.2f -> %.2f)" % [far, near])
	T.check(bool(det.can_dig().ok), "right on top of it, close to the sand: it can be dug")
	await put(spot + Vector3(0, 6.0, 1.0)); await ticks(60)
	T.check(not bool(det.can_dig().ok) and String(det.can_dig().why) != "", "too high above the sand: says why")
	await put(spot + Vector3(0, 1.5, 1.0)); await ticks(60)
	var tapes := p.inventory.count("data_tape")
	hold("primary"); await ticks(int(ToolDetector.DIG_TIME * 60.0) + 40); release(); await ticks(5)
	T.check(pois.dug == 1 and p.inventory.count("data_tape") == tapes + 1 and p.inventory.count("salvage") >= 3, "holding the trigger digs the cache out")
	await ticks(80)
	T.check(det.strength == 0.0, "then the detector goes quiet")
	pois.queue_free(); sys.erase("pois")

# ---- lift bag and heavy crate ----------------------------------------------------------------------------------------
func _crate() -> void:
	var at := above(8, 0, 8)
	var crate := HeavyCrate.place(self, at, {"data_tape": 2, "salvage": 4, "blueprint": "bp_test_crate"}, "test_crate_1", "Test crate")
	T.check(crate.is_in_group("liftable") and crate.has_method("lift"), "a heavy crate is liftable")
	T.near(crate.global_position.y, at.y + HeavyCrate.SIZE.y * 0.5, 0.01, "it sits on the bottom")
	await take("lift_bag", 2)
	await put(at + Vector3(0, 1.4, 2.6)); face(crate.global_position); await ticks(6)
	var bag := p.hands.tool as ToolLiftBag
	T.check(bag.target == crate, "the lift bag aims at the crate")
	var c := bag.cost(); var need := crate.gas_needed()
	T.check(not c.is_empty() and float(c.bar) > 1.0 and float(c.bar) < 30.0, "it says what the fill costs: %.1f bar" % float(c.get("bar", 0.0)))
	var s := p.suit; var a: Array = s.gear.tank.meta.mix; var mol0: float = a[0] + a[1] + a[2] + a[3] + a[4]
	hold("primary"); await ticks(int(ToolLiftBag.FILL * 60.0) + 20); release(); await ticks(3)
	a = s.gear.tank.meta.mix; var mol1: float = a[0] + a[1] + a[2] + a[3] + a[4]
	T.check(crate.state == HeavyCrate.LIFTED, "holding the trigger fills the bag")
	T.near(mol0 - mol1, need, need * 0.02, "the gas comes out of the active bottle")
	T.check(p.inventory.count("lift_bag") == 1, "the bag goes onto the crate")
	var y0 := crate.global_position.y
	await ticks(600)
	T.check(crate.global_position.y > y0 + 1.0, "the crate rises off the bottom (%.2f m)" % (crate.global_position.y - y0))
	T.near(crate.global_position.y, g(crate.global_position.x, crate.global_position.z) + HeavyCrate.SIZE.y * 0.5 + HeavyCrate.HOVER, 0.35, "and trims itself near hover height")
	T.check(not crate.open_crate(p), "away from a base it stays shut")
	# tow it
	crate.tow(p); await put(crate.global_position + Vector3(0, 0.3, -2.5)); face(crate.global_position + Vector3(0, 0.3, -30)); p._pitch = 0.0
	hold("move_forward"); await ticks(900)
	var speed := Vector2(p.velocity.x - p._water_v.x, p.velocity.z - p._water_v.z).length()
	release()
	T.check(crate.towed_by == p, "the crate is on the line")
	T.check(speed < Player.SWIM - 0.5 and speed > 0.9, "towing slows the diver: %.2f m/s" % speed)
	T.check(Vector2(crate.global_position.x - p.global_position.x, crate.global_position.z - p.global_position.z).length() < HeavyCrate.LINE * 1.8, "and follows behind")
	T.check(crate.moved(), "a towed crate knows it has moved")
	# home: a moon pool of the base close by
	var home := crate.global_position; Sim.base.xform = Transform3D(Basis.IDENTITY, home + Vector3(-1.25, 2.0, -1.25))
	Sim.base.set_panel(Vector4i(0, 0, 0, 1), "moonpool"); await ticks(2)
	var info := crate.interact_info(p)
	T.check(info.actions[0].text == "Open it here", "by a moon pool it offers to open: %s" % str(info.actions))
	var tapes := p.inventory.count("data_tape"); var salvage := p.inventory.count("salvage")
	var learned: Array = []; var on_learn := func(bp: String, _f: String) -> void: learned.append(bp)
	Events.learned.connect(on_learn)
	crate.interact(p, "interact")
	Events.learned.disconnect(on_learn)
	T.check(crate.state == HeavyCrate.OPEN, "it opens")
	T.check(p.inventory.count("data_tape") == tapes + 2 and p.inventory.count("salvage") == salvage + 4, "the loot comes out")
	T.check(p.inventory.count("lift_bag") == 2, "and the bag comes back")
	T.check(learned == ["bp_test_crate"] and Game.known.has("bp_test_crate"), "a blueprint inside is learned")
	Game.known.erase("bp_test_crate")
	var d := {}; Events.game_saving.emit(d)
	T.check(int(((d.gear as Dictionary).crates as Dictionary).test_crate_1.state) == HeavyCrate.OPEN, "the save knows the crate was opened")
	crate.queue_free(); await ticks(2)
	var again := HeavyCrate.place(self, at, {"data_tape": 2}, "test_crate_1")
	T.check(again.state == HeavyCrate.OPEN and again.global_position.distance_to(home) < 1.0, "placed again, it is still open and where it was left")
	again.queue_free(); Sim.base.remove_panel(Vector4i(0, 0, 0, 1))
	# towed off and saved: it is back in the sea after loading, without its old place, and never twice
	var c3 := HeavyCrate.place(self, above(-8, 0, -8), {"salvage": 3}, "test_crate_3", "Third crate")
	T.check(c3.lift(p) and c3.get_parent() == gw(), "a raised crate no longer hangs on the place that made it")
	await ticks(240); var c3_at := c3.global_position
	d = {}; Events.game_saving.emit(d); d = bytes_to_var(var_to_bytes(d)); c3.queue_free(); await ticks(2)
	Events.game_loading.emit(d); await ticks(2)
	var back := HeavyCrate.live("test_crate_3")
	T.check(back != null and back.state == HeavyCrate.LIFTED and back.global_position.distance_to(c3_at) < 1.0 and back.title == "Third crate" and int(back.loot.salvage) == 3, "a crate on a bag comes back with the save, where it hung")
	T.check(HeavyCrate.place(self, above(-8, 0, -8), {"salvage": 3}, "test_crate_3") == back, "its old place does not make a second one")
	if back: back.dump_bag(p); back.crate_id = ""; back.queue_free()
	gw().crates.erase("test_crate_3"); await ticks(2)
	# dumping the bag
	var c2 := HeavyCrate.place(self, above(-8, 0, 8), {"salvage": 1}, "test_crate_2")
	await put(c2.global_position + Vector3(0, 1.2, 2.6)); face(c2.global_position); await ticks(6)
	T.check(c2.lift(p), "lift() works straight from the pockets")
	await ticks(400); var up := c2.global_position.y
	c2.dump_bag(p); await ticks(700)
	T.check(c2.state == HeavyCrate.REST and c2.global_position.y < up - 1.0, "dumping the bag lets it settle")
	T.check(p.inventory.count("lift_bag") == 2, "and gives the bag back")
	s.gear.tank = Suit.filled("bottle_small", [0.21, 0.79], 700.0)
	T.check(not c2.lift(p) and c2.state == HeavyCrate.REST, "a nearly empty bottle cannot fill it")
	s.gear.tank = Suit.filled("bottle_small", [0.21, 0.79])
	c2.queue_free(); Sim.base.xform = Transform3D(Basis.IDENTITY, Vector3(0, -200, -400))

# ---- scooter ---------------------------------------------------------------------------------------------------------
func _scooter() -> void:
	await put(above(0, 8.0, 0)); await take("scooter", 1, {"charge": 2000.0})
	var sc := p.hands.tool as SeaScooter
	T.check(sc != null and not sc.mk2, "holds the scooter")
	face(p.eye_pos() + Vector3(0, 0, -40)); p._pitch = 0.0
	hold("primary"); await ticks(60)
	T.check(sc.running and sc.lamp.visible, "it runs, lamp lit")
	var left := SeaScooter.charge_of(p.held())
	T.check(left < 2000.0 - 1100.0 * 0.15 and left > 0.0, "the battery runs down: %.0f J" % left)
	await ticks(300)
	T.check(SeaScooter.charge_of(p.held()) == 0.0 and not sc.running, "flat: it stops")
	release(); await ticks(30)
	hold("secondary"); await ticks(2); release(); await ticks(2)
	T.check(not SeaScooter.lamp_wanted(p.held()), "the option key switches the lamp")
	# charging from the base batteries
	var bat := Sim.base.add_device("battery_small", Transform3D(Basis.IDENTITY, Vector3(1.25, 0.0, 1.25)))
	bat.state.charge = 1.0e6
	var med := Medium.new(); med.structure = Sim.base; p.medium = med
	p.hands.charge_scooters(10.0)
	T.near(SeaScooter.charge_of(p.inventory.slots[0]), Hands.CHARGE_W * 10.0, 1.0, "inside, it charges from the base batteries at 1.5 kW")
	T.check(float(bat.state.charge) < 1.0e6 - 14000.0, "and the batteries pay for it")
	Sim.base.remove_device(bat.uid)
	# mk1 against mk2 on a full charge
	await take("scooter")
	face(p.eye_pos() + Vector3(0, 0, -40)); p._pitch = 0.0; hold("primary"); await ticks(500)
	var v1 := (p.velocity - p._water_v).length(); release(); await ticks(100)
	await put(above(0, 8.0, 0)); await take("scooter_mk2")
	T.check((p.hands.tool as SeaScooter).mk2, "the mk2 is a scooter too")
	face(p.eye_pos() + Vector3(0, 0, -40)); p._pitch = 0.0; hold("primary"); await ticks(500)
	var v2 := (p.velocity - p._water_v).length(); release(); await ticks(30)
	T.check(v1 > Player.SWIM * 1.8 and v2 > v1 + 0.8, "the mk2 is faster: %.2f against %.2f m/s" % [v2, v1])
	T.check(SeaScooter.CAPACITY.scooter_mk2 / SeaScooter.DRAW.scooter_mk2 > 1.6 * SeaScooter.CAPACITY.scooter / SeaScooter.DRAW.scooter, "and runs longer")

# ---- saving ----------------------------------------------------------------------------------------------------------
func _save() -> void:
	await put(above(0, 2.0, 0))
	var l := gw().add_line(above(0, 0.5, -3)); l.add_point(above(2, 0.5, 4), true); l.add_point(above(2, 1.0, 9), false); l.set_end(above(0, 1.5, 12))
	var uid := l.uid; var length := l.length()
	ChemLight.throw(above(1, 0.1, 1), Vector3.ZERO, 1); await ticks(30)
	var names := GearMarkers.list().map(func(e: Dictionary) -> String: return e.name)
	var stick_left := gw().sticks[0].left()
	var d := {}; Events.game_saving.emit(d); d = bytes_to_var(var_to_bytes(d))
	gw().clear(); await ticks(3)
	T.check(gw().lines.is_empty() and GearMarkers.list().is_empty(), "cleared")
	Events.game_loading.emit(d); await ticks(5)
	T.check(gw().lines.size() == 1, "the line comes back")
	if gw().lines.size() == 1:
		var m := gw().lines[0]
		T.check(m.uid == uid and m.points.size() == 3 and m.ties[1] == 1 and m.ties[2] == 0, "with its anchors")
		T.near(m.length(), length, 0.01, "and its length")
	T.check(GearMarkers.list().map(func(e: Dictionary) -> String: return e.name) == names, "the buoys come back with their names: %s" % str(names))
	T.check(gw().sticks.size() == 1 and gw().sticks[0].tint == 1 and absf(gw().sticks[0].left() - stick_left) < 1.0, "the light stick comes back with its time left")
	T.check(gw().take_uid() > uid, "ids keep counting up")
	T.check(Registry.items.has("reel") and Registry.recipes.has("scooter_mk2"), "the gear is in the data")
	for id: String in ["reel", "chem_light", "marker_buoy", "pinger", "detector", "lift_bag", "scooter_mk2"]:
		T.check(Registry.recipes.has(id) and ItemModel.mesh(id).get_surface_count() > 1, "%s has a recipe and a model" % id)
