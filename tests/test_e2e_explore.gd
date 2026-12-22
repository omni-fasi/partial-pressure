extends "res://tests/test_e2e_kit.gd"
## The exploring half of the game, played the way chapters 2 to 4 send the player: lessons skipped, the Sink from the map, the diver at
## its rim, a reel into the dark, the stale dome, crystals, a save in the middle of the cave and on from it, home, a survey camp, a tape
## read at the research bench, then Haldane: its power house mended and its drawings taken.
## Long swims are real: keys held, gas breathed, colliders met, at four times the clock. What the first hour would have made (a second
## room, plate, wire, a reel, deep gas and a warm suit) is handed over, and says so.
const SLOT := "e2e_explore"
const WARP := 4
const G := 0.6                                    ## m between cells of the way finder in a cave
const ROOM: Array[Vector3i] = [Vector3i(-1, 1, 0), Vector3i(-2, 1, 0)]

var _toasts: Array[String] = []
var _radio: Array[String] = []

func run() -> void:
	Events.toast.connect(_on_toast); Events.radio.connect(_on_radio)
	Game.known = {}
	DirAccess.remove_absolute(Game.save_path(SLOT))
	await boot()
	if p == null: return
	_warp(true)
	await _begin(); lap("ready")
	await _the_sink(); lap("the Sink and the diver")
	await _reel_and_dome(); lap("the dome")
	await _calcite(); lap("calcite")
	await _save_in_the_cave(); lap("saved, loaded, still in the cave")
	await _home_from_the_sink(); lap("home")
	await _salvage(); lap("a better part")
	await _survey_camp(); lap("the survey camp")
	await _bench(); lap("a tape read")
	await _haldane(); lap("Haldane")
	await _load_again(); lap("loaded again")
	_warp(false)
	DirAccess.remove_absolute(Game.save_path(SLOT))
	Events.toast.disconnect(_on_toast); Events.radio.disconnect(_on_radio)
	await shut()
	Game.known = {}

func _on_toast(text: String, _kind: String = "") -> void: _toasts.append(text)
func _on_radio(_who: String, text: String) -> void: _radio.append(text)
## The same steps, more of them in a second.
func _warp(on: bool) -> void:
	Engine.time_scale = WARP if on else 1
	Engine.physics_ticks_per_second = 60 * (WARP if on else 1); Engine.max_physics_steps_per_frame = 32 if on else 8
func _suit() -> Suit: return p.get("suit")
func _gas() -> float: return _suit().gas_minutes(p.get("medium"))
func _alive(where: String) -> bool:
	var body: Physiology = p.get("physio")
	var ok: bool = not p.get("dead") and body.health > 60.0
	T.check(ok, "the diver is well after %s (health %.0f, %s)" % [where, body.health, p.get("death_cause")])
	print("    %s: health %.0f, core %.1f C, %.1f min of gas, bends %.2f, day time %.0f s" % [where, body.health, body.core_temp - 273.15 if body.core_temp > 200.0 else body.core_temp, _gas(), body.bends, Sim.time])
	return ok

# ------------------------------------------------------------------------------------------------- swimming
## Holds the forward key and steers for each point in turn. Climbs over what is in the way. False when it gets stuck.
func swim(way: PackedVector3Array, near := 1.5, each := 1500, sprint := false) -> bool:
	Input.action_press("move_forward")
	if sprint: Input.action_press("sprint")
	var ok := true
	for q in way:
		_bound = q
		var got := false; var last := p.global_position; var slow := 0; var over := 0; var side := 1.0
		for i in each:
			var aim: Vector3 = q if over <= 0 else p.eye_pos() + Vector3(0, 6, 0) + (q - p.eye_pos()).normalized() * side
			over -= 1
			look(aim); await get_tree().physics_frame
			if p.get("dead"): break
			if p.global_position.distance_to(q) < near or p.eye_pos().distance_to(q) < near: got = true; break
			if i % 30 == 29:
				slow = slow + 1 if p.global_position.distance_to(last) < 0.25 else 0
				last = p.global_position
				if slow >= 2: over = 45; slow = 0; side = -3.0 * side if absf(side) < 4.0 else 1.0
		if not got: print("    stuck at %s on the way to %s: %s" % [p.global_position, q, _state()]); ok = false; break
	Input.action_release("move_forward"); Input.action_release("sprint")
	return ok

func _state() -> String:
	var body: Physiology = p.get("physio")
	var touch := []
	for i in p.get_slide_collision_count(): var c: KinematicCollision3D = p.get_slide_collision(i); touch.append("%s %s" % [c.get_collider(), c.get_normal().snapped(Vector3.ONE * 0.01)])
	return "touching %s, mode %s, input %s, conscious %s, window %s, speed %.1f, void %.2f, gas %.1f min, %s" % [touch, p.get("mode"), p.get("_input_on"), body.conscious(), Game.ui.is_open(), p.velocity.length(), WorldGen.cave_void(p.global_position), _gas(), body.warnings().map(func(w: Dictionary) -> String: return "%s %d" % [w.id, w.level])]

## A way over open ground from here to a point: a few metres off the bottom, checked every 12 m.
func _open_way(to: Vector3, lift := 5.0) -> PackedVector3Array:
	var a := p.global_position; var n := maxi(1, ceili(Vector2(to.x - a.x, to.z - a.z).length() / 12.0)); var out := PackedVector3Array()
	for i in range(1, n):
		var q := a.lerp(to, float(i) / n); var top := -INF
		for o: Vector2 in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]: top = maxf(top, WorldGen.height(q.x + o.x, q.z + o.y))
		out.append(Vector3(q.x, minf(top + lift, -2.0), q.z))
	out.append(to)
	return out

## Water a diver fits through, in the cave or just above its mouth. The dripstone and fallen blocks are not in the void
## field: near the diver, where the rock is solid, a ball feels for them, as a diver's eyes would.
var _ball: PhysicsShapeQueryParameters3D
var _tight := PackedVector3Array()                ## where he caught on something: the next way goes round it
var _bound := Vector3.ZERO                        ## the point he was swimming for last
func _clear(at: Vector3, room := 0.45) -> bool:
	for x in _tight: if x.distance_squared_to(at) < 0.6: return false
	if WorldGen.cave_void(at) < -room: return at.distance_to(p.global_position) > 24.0 or not _touches(at)
	var y := at.y - WorldGen.height(at.x, at.z); var rim: Vector3 = WorldGen.cave("sink").pos
	return y > 0.6 and y < 6.0 and Vector2(at.x - rim.x, at.z - rim.z).length() < 26.0
## A way through a cave, nearest cells first, then pulled straight. Empty when there is none.
## In and out goes by way of the shaft: greed alone would look for the dome through the seabed above it.
func _cave_way(from: Vector3, to: Vector3, close := 1.2) -> PackedVector3Array:
	var mid: Vector3 = WorldGen.cave("sink").pos + Vector3(0, -16.0, 0)
	var over := from.y > WorldGen.height(from.x, from.z); var out_there := to.y > WorldGen.height(to.x, to.z)
	if over == out_there: return _way(from, to, close)
	var a := _way(from, mid, 2.0)
	if a.is_empty(): return a
	var b_ := _way(a[-1], to, close)
	if b_.is_empty(): return b_
	a.append_array(b_)
	return a
func _way(from: Vector3, to: Vector3, close: float) -> PackedVector3Array:
	var o := from; var want := Vector3i(((to - o) / G).round()); var came := {}; var heap := {}; var best := 0
	for x in range(-2, 3): for y in range(-2, 3): for z in range(-2, 3):
		var c := Vector3i(x, y, z)
		if _clear(o + Vector3(c) * G) and _open(o, o + Vector3(c) * G): came[c] = c; var d := int(Vector3(c - want).length()); (heap.get_or_add(d, []) as Array).append(c)
	if heap.is_empty(): return PackedVector3Array()
	best = heap.keys().min(); var n := 0; var end: Variant = null
	while not heap.is_empty() and n < 120000:
		while not heap.has(best): best += 1
		var l: Array = heap[best]; var c: Vector3i = l.pop_back(); n += 1
		if l.is_empty(): heap.erase(best)
		if (o + Vector3(c) * G).distance_to(to) < close: end = c; break
		for e: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			var q := c + e
			if came.has(q): continue
			var at := o + Vector3(q) * G
			if not _clear(at): continue
			came[q] = c; var d := int(Vector3(q - want).length()); (heap.get_or_add(d, []) as Array).append(q); best = mini(best, d)
	if end == null: return PackedVector3Array()
	var pts := PackedVector3Array(); var k: Vector3i = end
	while came[k] != k: pts.append(o + Vector3(k) * G); k = came[k]
	pts.append(o + Vector3(k) * G); pts.reverse()
	var out := PackedVector3Array([pts[0]]); var i := 0
	while i < pts.size() - 1:                         # as far as the eye goes from each corner, with room for the body
		var j := mini(pts.size() - 1, i + 40)
		while j > i + 1 and not _sees(pts[i], pts[j]): j -= 1
		out.append(pts[j]); i = j
	return out
## No rock between two points near each other: a wedged diver backs out on the side he is on.
func _open(a: Vector3, b_: Vector3) -> bool:
	if a.distance_to(p.global_position) > 24.0 or a.is_equal_approx(b_): return true
	var space := p.get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b_, Defs.L_SOLID, [p.get_rid()])).is_empty(): return false
	var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.3; q.shape = sp; q.collision_mask = Defs.L_SOLID; q.exclude = [p.get_rid()]
	for up: float in [0.0, 0.35]:                     # knees and shoulders
		q.transform.origin = a + Vector3(0, up, 0); q.motion = b_ - a
		if space.cast_motion(q)[0] < 0.98: return false
	return true
func _touches(at: Vector3) -> bool:
	_ball.transform.origin = at + Vector3(0, 0.2, 0)
	return not p.get_world_3d().direct_space_state.intersect_shape(_ball, 1).is_empty()
func _sees(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 0.5)
	for i in range(1, n): if not _clear(a.lerp(b, float(i) / n), 0.4): return false
	return true

## Swims through the cave to a point, looking for the way again when it catches on something. False when it cannot get there.
func _through(to: Vector3, close := 1.2, near := 0.9) -> bool:
	_ball = PhysicsShapeQueryParameters3D.new(); _ball.collision_mask = Defs.L_SOLID; _ball.exclude = [p.get_rid()]
	_tight.clear()
	for i in 8:
		var way := PackedVector3Array()
		for r: float in [0.55, 0.4, 0.05]:                                             # wide water first
			var sp := SphereShape3D.new(); sp.radius = r; _ball.shape = sp
			way = _cave_way(p.global_position, to, close)
			if not way.is_empty(): break
		if way.is_empty(): print("    no way from %s to %s" % [p.global_position, to]); return false
		if await swim(way, near, 900): _tight.clear(); return true
		_tight.append(p.global_position + (_bound - p.global_position).limit_length(1.0))
	_tight.clear()
	return false

## Keeps the crosshair on a thing and holds the key until `done` says so, as the prompt asks.
func hold_on(n: Node3D, done: Callable, action := "interact", frames_ := 400) -> bool:
	Input.action_release(action)
	var aim := await _aim(n)
	if aim == Vector3.INF: return false
	Input.action_press(action)
	for i in frames_:
		if done.call(): break
		look(aim); await get_tree().physics_frame
	Input.action_release(action); await frames(2)
	if not done.call(): print("    the crosshair is on %s, wanted %s, %.1f m away; %s" % [p.interactor.target, n, p.eye_pos().distance_to(aim), _state()])
	return done.call()
## Puts the crosshair on a thing, past whatever stands in front. Returns the point aimed at, or INF.
func _aim(n: Node3D) -> Vector3:
	var mid := _middle(n)
	for d: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD, Vector3(0, 2, 0)]:
		look(mid + d * 0.15); await frames(8)
		if p.interactor.target == n: return mid + d * 0.15
	print("    the crosshair is on %s, wanted %s, %.1f m away; %s" % [p.interactor.target, n, p.eye_pos().distance_to(mid), _state()])
	return Vector3.INF
## The middle of a thing's collision shape: where a player points.
static func _middle(n: Node3D) -> Vector3:
	for c in n.get_children(): if c is CollisionShape3D and (c as CollisionShape3D).shape: return (c as CollisionShape3D).global_position
	return n.global_position
## Swims the last metres to a thing: a spot about 1.6 m off it that sees it.
func _beside(n: Node3D, r := 1.6, not_at := PackedVector3Array()) -> Vector3:
	var aim := _middle(n); var space := p.get_world_3d().direct_space_state; var best := Vector3.INF; var bd := INF
	var ball := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.36; ball.shape = sp; ball.collision_mask = Defs.L_SOLID
	for up: float in [0.5, 0.0, 0.9, -0.5]: for i in 16:
		var d := Vector3(cos(i * TAU / 16.0), up, sin(i * TAU / 16.0)).normalized(); var at := aim + d * r
		ball.transform.origin = at
		if not space.intersect_shape(ball, 1).is_empty(): continue
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, aim, Interactor.MASK, [p.get_rid()]))
		if not h.is_empty() and Interactor.usable(h.collider) != n: continue
		if WorldGen.cave_void(at) > -0.2 and at.y < WorldGen.height(at.x, at.z) + 0.35: continue
		var far := at.distance_to(p.global_position)
		for x in not_at: if x.distance_to(at) < 0.8: far += 100.0
		if far < bd: bd = far; best = at
	return best - Vector3(0, 0.3, 0) if best != Vector3.INF else best

func _prop(system: Node, key: String) -> Node3D: return system.find_child(key, true, false) as Node3D
func _place(id: String, system: String) -> Dictionary:
	for e: Dictionary in Game.sys(system).list(): if e.id == id: return e
	return {}
func _hold_item(id: String) -> bool:
	for i in 8: if pockets().slots[i].get("id", "") == id: p.select_slot(i); return true
	for i in pockets().slots.size():
		if pockets().slots[i].get("id", "") == id:
			var a: Dictionary = pockets().slots[7]; pockets().slots[7] = pockets().slots[i]; pockets().slots[i] = a; pockets().changed.emit(); p.select_slot(7); return true
	return false

# ------------------------------------------------------------------------------------------------- the start
func _begin() -> void:
	st.skip_tutorial()
	await frames(40)
	T.check(objective() == "sink", "with the lessons skipped the first goal is the Sink (%s)" % objective())
	T.check(int(st.current.get("chapter", 0)) == 2 and st.current.get("pos") is Vector3, "chapter 2, with a place on the compass")
	var e := _place("sink", "caves")
	T.check(e.get("heard", false) and e.get("name", "") == "The Sink", "the Sink is on the map by name")
	T.check(str(st.current.text).contains("bearing"), "the goal says where: %s" % st.current.text)
	var on_map: Array = preload("res://data/items/progress.gd").places()
	T.check(on_map.any(func(x: Dictionary) -> bool: return x.id == "sink"), "the map window lists it")
	T.check(not Game.knows("scooter") and not Game.knows("rebreather"), "the scooter's plans are not known yet")
	# the first hour's work, handed over: a reel, and the metal for the bench and a room
	for x: Array in [["reel", 1], ["steel_plate", 30], ["copper_wire", 24], ["electronics", 6], ["glass", 4], ["mechanical_parts", 6]]: p.give(x[0], x[1])
	p.toggle_helmet()
	T.check(_suit().helmet, "helmet on")
	print("  the Sink: %s, %.0f m away, %.1f min of air" % [e.pos, p.global_position.distance_to(e.pos), _gas()])

# ------------------------------------------------------------------------------------------------- the Sink
func _the_sink() -> void:
	var rim: Vector3 = WorldGen.cave("sink").pos
	await go_to(cell_world(Vector3i(0, 0, 0), Vector3(0, -0.8, 0)))              # down through the pool
	T.check(p.get("medium").wet, "in the water")
	var caves := Game.sys("caves")
	var rem := _prop(caves, "remains")
	T.check(rem != null, "the diver's remains are at the rim")
	if rem == null: return
	var t := Sim.time
	T.check(await swim(_open_way(rem.global_position + Vector3(0, 3.0, 0)), 3.0, 1500, true), "swims to the Sink")
	print("  a %.0f s swim" % (Sim.time - t))
	T.check(_place("sink", "caves").found, "arriving finds it")
	await _reach(rem)
	T.check(await hold_on(rem, func() -> bool: return Game.known.has("bp_scooter")), "searching the remains gives the scooter's plans")
	T.check(Game.knows("scooter"), "the scooter can be made")
	await frames(60)
	T.check(st.done.has("sink") and st.done.has("diver"), "both goals ticked off (now %s)" % objective())
	T.check(_toasts.any(func(x: String) -> bool: return x.contains("Sink")), "the find is announced")
	T.check(p.global_position.distance_to(rim) < 40.0, "still at the rim")
	_alive("the swim out")

## Swims up to a thing. Falls back to being put there, which counts as a failure.
func _reach(n: Node3D, cave := false) -> void:
	var at := _beside(n)
	T.check(at != Vector3.INF, "there is room to float beside %s" % n.name)
	if at == Vector3.INF: return
	if cave: await _through(at, 0.8)
	var way := PackedVector3Array() if cave else _wall_way(p.global_position, at)
	way.append(at)
	var ok := await swim(way, 0.6, 400)
	if not ok and p.eye_pos().distance_to(_middle(n)) < 2.6: ok = true
	T.check(ok, "swims up to %s" % n.name)
	if not ok: await go_to(at)
	p.velocity = Vector3.ZERO
	if cave: return
	var been := PackedVector3Array([at])
	for i in 3:                                       # something in front of it: look from another side
		look(_middle(n)); await frames(8)
		if p.interactor.target == n: return
		at = _beside(n, 1.6, been); been.append(at + Vector3(0, 0.3, 0))
		way = _wall_way(p.global_position, at); way.append(at)
		await swim(way, 0.4, 400); p.velocity = Vector3.ZERO

func _reel_and_dome() -> void:
	var caves := Game.sys("caves"); var q: AirPocket = caves.pocket("sink:dome")
	T.check(_hold_item("reel"), "the reel is in hand"); await frames(50)
	var ground := p.global_position + Vector3(0.4, 0, 0); ground.y = WorldGen.height(ground.x, ground.z)
	if p.global_position.y > ground.y + 1.4: await swim(PackedVector3Array([ground + Vector3(0, 1.0, 0)]), 0.6, 200)
	look(ground); await frames(6)
	Input.action_press("primary"); await frames(3); Input.action_release("primary"); await frames(3)
	T.check(GearWorld.it != null and GearWorld.it.lines.size() == 1, "the reel ties off at the rim (%s)" % [_toasts.slice(-2)])
	_toasts.clear()
	var under := Vector3(q.centre.x, q.surface_y() - 1.2, q.centre.z)
	T.check(await _through(under), "swims from the rim to the dome")
	T.check(caves.inside(p.eye_pos()), "in the dark")
	await frames(60)
	T.check(st.done.has("reel"), "a line run into the cave is ticked off")
	if GearWorld.it and GearWorld.it.lines.size() > 0: print("  %.0f m of line out, %.0f m down" % [GearWorld.it.lines[0].length(), -p.global_position.y])
	# up into the gas, helmet on
	Input.action_press("jump")
	for i in 400:
		await get_tree().physics_frame
		var m: Medium = p.get("medium")
		if m.in_pocket() and not m.wet: break
	Input.action_release("jump"); await frames(60)
	var m: Medium = p.get("medium")
	T.check(m.in_pocket() and not m.wet and m.comp == q, "the head is in the dome's gas")
	T.check(_suit().helmet, "with the helmet still on")
	T.check(_toasts.any(func(x: String) -> bool: return x.contains("Stale air") and x.contains("helmet")), "the suit warns about the air first (%s)" % [_toasts])
	var hud: Node = Game.ui.get("hud")
	hud.around.refresh(p, 0.1)
	var shown := _texts(hud.around); var cell: Array = hud.around._cells[4]._s; shown.append("%s %s" % [cell[0], cell[1]])
	T.check(shown.has("Great dome") and shown.has("Trapped gas") and cell[0] == "CO2" and absf(float(cell[1]) - q.partial(Defs.Gas.CO2)) < 1.5 and int(cell[3]) == 2, "the HUD reads the pocket: %s (CO2 %.1f kPa)" % [shown, q.partial(Defs.Gas.CO2)])
	# and it means it: a few breaths tell
	p.toggle_helmet(); await sim(25.0, 1.0)
	var body: Physiology = p.get("physio")
	T.check(body.co2_load > 0.0 and body.warnings().any(func(w: Dictionary) -> bool: return str(w.id).contains("co2")), "breathing it brings on the CO2 warning (%s)" % [body.warnings().map(func(w: Dictionary) -> String: return w.id)])
	p.toggle_helmet(); await sim(20.0, 1.0)
	T.check(_suit().helmet and not p.get("dead"), "helmet back on in time")
	_alive("the dome")

static func _texts(n: Node) -> Array[String]:
	var out: Array[String] = []
	if n is Label and (n as Label).text != "": out.append((n as Label).text)
	for c in n.get_children(true): out.append_array(_texts(c))
	return out

func _calcite() -> void:
	var caves := Game.sys("caves"); var best: Node3D = null
	for n in caves.get_node("props").get_children():
		if n.get("item") == "calcite_spar" and (best == null or n.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)): best = n
	T.check(best != null, "calcite grows in the Sink")
	if best == null: return
	print("  nearest crystals %.0f m from the dome" % best.global_position.distance_to(p.global_position))
	var q := p.global_position - Vector3(0, 1.5, 0)
	await swim(PackedVector3Array([q]), 0.8, 200)
	T.check(await _through(best.global_position, 2.2), "there is a way to them")
	await _reach(best, true)
	var had := pockets().count("calcite_spar")
	for i in 2: await hold_on(best, func() -> bool: return pockets().count("calcite_spar") >= had + 1 + i, "interact", 400)
	T.check(pockets().count("calcite_spar") >= had + 2, "two pieces of calcite spar pried loose (%d)" % (pockets().count("calcite_spar") - had))

func _save_in_the_cave() -> void:
	await frames(20)
	var at := p.global_position; var gas := _suit().bottle_kpa("tank"); var spar := pockets().count("calcite_spar"); var line: float = GearWorld.it.lines[0].length() if GearWorld.it.lines.size() > 0 else 0.0
	T.check(Game.save_game(SLOT), "saves in the cave")
	await shut()
	Game.known = {}
	await boot(SLOT)
	if p == null: return
	await frames(60)
	T.check(p.global_position.distance_to(at) < 2.5, "loads where the diver was, in the cave (%s, was %s)" % [p.global_position, at])
	T.check(Game.sys("caves").inside(p.eye_pos()), "still inside")
	T.check(Game.known.has("bp_scooter") and pockets().count("calcite_spar") == spar, "plans and crystals kept")
	T.near(_suit().bottle_kpa("tank"), gas, 400.0, "gas kept")
	T.check(GearWorld.it.lines.size() == 1 and absf(GearWorld.it.lines[0].length() - line) < 1.0, "the guide line is still there")
	T.check(st.done.has("diver") and st.done.has("reel") and st.chapter == 2 and objective() == "salvage", "the story goes on to a better part (%s)" % objective())
	T.check(_suit().helmet, "helmet still on")

func _home_from_the_sink() -> void:
	var rim: Vector3 = WorldGen.cave("sink").pos
	T.check(await _through(rim + Vector3(0, 2.0, 0)), "swims back out of the Sink")
	T.check(p.global_position.y > WorldGen.height(p.global_position.x, p.global_position.z) - 3.0, "out in open water")
	await _to_the_lander()

func _to_the_lander() -> void:
	await swim(PackedVector3Array([p.global_position + Vector3(0.3, 5.0, 0)]), 1.5, 200)
	T.check(await swim(_open_way(cell_world(Vector3i(0, 0, 0), Vector3(0, -0.9, 0))), 1.6, 1500, true), "swims home")
	T.check(_gas() > 1.0, "with gas left (%.1f min)" % _gas())
	await go_to(cell_world(LANDER[1], Vector3(0, -1.12, 0)))
	_alive("the trip")
	healthy("the trip")
	_fresh_bottle([0.21, 0.79, 0.0, 0.0, 0.0])
## What the bottle station does in a few minutes (test_e2e_first_hour does it for real).
func _fresh_bottle(mix: Array, id := "bottle_small") -> void:
	var slot := Suit.filled(id, mix); _suit().gear.tank = slot; _suit().active_tank = "tank"; _suit().changed.emit()

# ------------------------------------------------------------------------------------------------- a better part
## The nearest pocket part: held off its bolts by hand. The swim itself is test_salvage's business.
func _salvage() -> void:
	var pois := Game.sys("pois")
	var part: Dictionary = pois.nearest_salvage(cell_world(LANDER[0]), true)
	T.check(objective() == "salvage" and st.current.get("pos") is Vector3, "the goal marks a part (%s)" % objective())
	await go_to((part.pos as Vector3) + Vector3(0, 2.0, 0))
	await frames(150)
	var found: Node = pois.node(part.find_id)
	var node: Node3D = found.get_node_or_null("Salvage_" + str(part.item)) if found else null
	T.check(node != null, "the %s is on its wreck" % part.item)
	if node == null: return
	var at := _beside(node)
	await go_to(at if at != Vector3.INF else node.global_position + Vector3(0, 1.4, 0.8))
	p.velocity = Vector3.ZERO
	T.check(await hold_on(node, func() -> bool: return pockets().count(part.item) > 0, "interact", 900), "holding the use key unbolts it")
	await go_to(cell_world(LANDER[1], Vector3(0, -1.12, 0)))
	await advanced("salvage", "bench")

# ------------------------------------------------------------------------------------------------- a find with drawings
func _survey_camp() -> void:
	var pois := Game.sys("pois"); var id: String = pois.holding("bp_detector")
	var e := _place(id, "pois")
	T.check(id != "" and e.get("heard", false), "the bench step puts the survey camp on the map (%s)" % [e.get("name", "")])
	T.check(e.get("name", "") != "Unknown echo", "by name")
	await go_to(cell_world(Vector3i(0, 0, 0), Vector3(0, -0.8, 0)))
	var from := p.global_position
	print("  %s: %.0f m away, %.0f m down" % [e.name, from.distance_to(e.pos), -e.pos.y])
	T.check(await swim(_open_way((e.pos as Vector3) + Vector3(0, 6.0, 0)), 3.0, 1500, true), "swims to it")
	await frames(120)
	var node: Node3D = pois.node(id)
	T.check(node != null and _place(id, "pois").found, "it is there and it is found")
	if node == null: return
	var plans: Node3D = null; var tapes := 0
	for n in node.find_children("*", "StaticBody3D", true, false): if n.get("poi") == node: plans = n
	T.check(plans != null, "its drawings lie out")
	if plans:
		await _reach(plans)
		T.check(await hold_on(plans, func() -> bool: return Game.known.has("bp_detector")), "taking them teaches the metal detector")
		T.check(Game.knows("detector"), "which can now be made")
	for key: String in node.loots:
		var l: Node3D = node.loots[key]
		await _reach(l)
		T.check(await _aim(l) != Vector3.INF, "the crosshair finds %s" % l.name)
		tapes += take(l.inv, "data_tape")
	T.check(tapes >= 1, "a data tape in its cases (%d)" % tapes)
	await _to_the_lander()

# ------------------------------------------------------------------------------------------------- the bench
func _bench() -> void:
	T.check(objective() == "bench", "the goal is a research bench (%s)" % objective())
	_second_room()
	await sim(1.0); await frames(30)
	var bench := await place("research_bench", s.to_world(Vector3(-3.0, 2.63, 1.9)), s.to_world(Vector3(-3.6, 2.52, 0.5)))
	if bench == null: return
	await lay("power", bench, 0, s.to_world(Vector3(-2.3, 2.63, 1.9)), dev("crank"), 0, s.to_world(Vector3(2.8, 2.63, 1.0)))
	T.check(bench.net(0) == dev("battery_small").net(0), "on the lander's circuit")
	await advanced("bench", "tape")
	dev("battery_small").state.charge = dev("battery_small").battery_capacity()              # a turbine's work
	var known := Game.known.size()
	T.check(bench.on_use(p, "alt_interact") and bench.inventory().count("data_tape") >= 1, "the tape goes into the rack")
	var t := 0.0
	while t < 400.0 and int(bench.state.read) == 0: await sim(5.0); t += 5.0
	print("  read in %.0f s: %s (%s)" % [t, bench.state.last, bench.status])
	T.check(int(bench.state.read) == 1 and t < 300.0, "the bench reads it in a few minutes")
	T.check(Game.known.size() == known + 1, "and it holds a plan (%s)" % [Game.known.keys()])
	await frames(40)
	T.check(st.done.has("tape"), "the last step of chapter 2 is done")
	T.check(int(st.current.get("chapter", 0)) == 3, "chapter 3 begins (%s)" % objective())
	healthy("reading a tape", [s.cell_comp.get(ROOM[0])])

## The room every player has by now (tests/test_e2e_first_room.gd builds it by hand), dry and breathable.
func _second_room() -> void:
	for c in ROOM: for d in Structure.DIRS: if not ROOM.has(c + d) and not LANDER.has(c + d): s.set_panel(Structure.face_key(c, d), "hull")
	s.set_panel(Structure.face_key(LANDER[0], Vector3i(-1, 0, 0)), "door"); s.rebuild_compartments()
	var r: Compartment = s.cell_comp.get(ROOM[0]); var l := lander()
	T.check(r != null and r != l and r.cells.size() == 2, "a second room")
	r.water = 0.0; r.temp = l.temp; r.mix = GasMix.at_pressure([l.mix.fraction(0), l.mix.fraction(1), 0.0, l.mix.fraction(3), 0.0], l.pressure(), r.gas_volume(), l.temp)

# ------------------------------------------------------------------------------------------------- Haldane
func _haldane() -> void:
	var town: Node = Game.sys("sites").site("city")
	T.check(town != null and town.structure != null, "Haldane is in the world")
	if town == null: return
	Game.sys("sites").hear("city")                              # a log or the sonar mast; story does it when chapter 4 starts
	T.check(_place("city", "sites").heard, "heard of, on the map")
	# chapter 3's gear, handed over: a big set of deep heliox, a warm suit, and the parts the turbine set wants
	_fresh_bottle([0.045, 0.09, 0.0, 0.865, 0.0], "bottle_twin")
	_suit().gear.tank2 = Suit.filled("bottle_twin", [0.045, 0.09, 0.0, 0.865, 0.0]); _suit().gear.body = {"id": "suit_thermal", "count": 1, "meta": {}}; _suit().changed.emit()
	for x: Array in [["mechanical_parts", 4], ["electronics", 2], ["copper_wire", 6]]: p.give(x[0], x[1])
	if not _suit().helmet: p.toggle_helmet()
	# from the water over the town, as a diver let off a boat
	var hub: Vector3 = town.turbine.global_position; var valve: Node3D = town.bore_valve
	var start := valve.global_position + Vector3(0, 14, 0)
	await go_to(start); await frames(90)
	var body: Physiology = p.get("physio")
	T.check(_place("city", "sites").found, "arriving finds the town")
	await frames(60)
	T.check(st.chapter == 4 and objective() == "power", "the story follows the diver to Haldane (chapter %d, %s)" % [st.chapter, objective()])
	T.check(town.lit_count() == 0 and not town.generator_on(), "the town is dark")
	print("  goal: %s" % st.current.text)
	await _town_reach(valve)
	T.check(await hold_on(valve, func() -> bool: return town.bore_open), "the south well valve opens")
	await _town_reach(town.turbine)
	for i in 3:
		var step: String = town.next_stage()
		T.check(await hold_on(town.turbine, func() -> bool: return town.next_stage() != step, "interact", 700), "turbine set: %s mended" % step)
	T.check(town.repaired(), "the turbine set is whole (%.1f min of gas)" % _gas())
	_radio.clear()
	for i in 90: await sim(1.0, 0.5); if town.lit_count() > 0: break
	T.check(town.generator_on() and town.lit_count() >= 1, "the power house lights come on (%d lit)" % town.lit_count())
	await frames(150)
	T.check(st.done.has("power") and objective() == "plans", "power for Haldane is ticked off (%s)" % objective())
	var chest: Node3D = town.plans.get("bp_reactor")
	T.check(chest != null, "the reactor's plan chest is in the power house")
	if chest:
		await _town_reach(chest)
		T.check(await hold_on(chest, func() -> bool: return Game.known.has("bp_reactor")), "its drawings teach the seabed reactor")
		T.check(Game.knows("reactor") and Game.knows("fuel_pellet"), "reactor and pellets can be made")
	await frames(40)
	T.check(int(st.current.get("progress", 0)) == 1, "one of the town's three plans (%s)" % [st.current.get("progress")])
	T.check(not p.get("dead"), "the diver is alive in Haldane (health %.0f, %.1f min of gas, %s)" % [body.health, _gas(), p.get("death_cause")])
	print("  at the turbine set, %.0f m down; hall middle %s" % [-p.global_position.y, hub])

## A way through real walls, found with a ball the size of a diver, and swum. The town must let a diver in to each thing that matters.
func _town_reach(n: Node3D) -> void:
	var at := _beside(n)
	T.check(at != Vector3.INF, "there is room to float beside %s" % n.name)
	if at == Vector3.INF: return
	var way := _wall_way(p.global_position, at)
	T.check(way.size() > 0, "a diver can get to %s" % n.name)
	var ok := way.size() > 0 and await swim(way, 0.6, 500)
	if not ok:
		ok = p.eye_pos().distance_to(_middle(n)) < 2.6
		T.check(ok, "swims up to %s" % n.name)
		if not ok: await go_to(at)
	p.velocity = Vector3.ZERO; await frames(10)

const W := 0.5
func _wall_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var space := p.get_world_3d().direct_space_state; var o := from + Vector3(0, 0.33, 0); var goal := to + Vector3(0, 0.33, 0)
	var ball := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.36; ball.shape = sp; ball.collision_mask = Defs.L_SOLID; ball.exclude = [p.get_rid()]
	var free := func(at: Vector3) -> bool: ball.transform.origin = at; return at.y > WorldGen.height(at.x, at.z) + 0.4 and space.intersect_shape(ball, 1).is_empty()
	var want := Vector3i(((goal - o) / W).round()); var came := {Vector3i.ZERO: Vector3i.ZERO}; var heap := {}; var cost := {Vector3i.ZERO: 0}
	var best := int(Vector3(want).length() * 1.6); heap[best] = [Vector3i.ZERO]; var n := 0; var end: Variant = null; var near := INF; var near_at := Vector3.ZERO
	while not heap.is_empty() and n < 60000:
		while not heap.has(best): best += 1
		var l: Array = heap[best]; var c: Vector3i = l.pop_back(); n += 1
		if l.is_empty(): heap.erase(best)
		var here := o + Vector3(c) * W
		if here.distance_to(goal) < near: near = here.distance_to(goal); near_at = here
		if here.distance_to(goal) < 0.6: end = c; break
		for e: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]:
			var q := c + e
			if came.has(q) or not free.call(o + Vector3(q) * W): continue
			came[q] = c; cost[q] = int(cost[c]) + 1
			var d := int(cost[q] + Vector3(q - want).length() * 1.6); (heap.get_or_add(d, []) as Array).append(q); best = mini(best, d)
	if end == null: print("    no way from %s to %s: %d cells, %.1f m short at %s" % [from, to, n, near, near_at]); return PackedVector3Array()
	var pts := PackedVector3Array(); var k: Vector3i = end
	while came[k] != k: pts.append(o + Vector3(k) * W); k = came[k]
	pts.reverse()
	var out := PackedVector3Array(); var i := -1; var a := o
	while i < pts.size() - 1:
		var j := mini(pts.size() - 1, i + 24)
		while j > i + 1:
			var ok := true; var steps := ceili(a.distance_to(pts[j]) / 0.25)
			for s_ in range(1, steps): if not free.call(a.lerp(pts[j], float(s_) / steps)): ok = false; break
			if ok: break
			j -= 1
		a = pts[j]; i = j; out.append(a - Vector3(0, 0.33, 0))
	out.append(to)
	return out

func _load_again() -> void:
	T.check(Game.save_game(SLOT), "saves in Haldane")
	var plans := Game.known.keys()
	await shut()
	Game.known = {}
	await boot(SLOT)
	if p == null: return
	await sim(20.0, 0.5); await frames(60)
	var town: Node = Game.sys("sites").site("city")
	T.check(Game.known.size() == plans.size() and Game.known.has("bp_reactor"), "every plan is still known (%s)" % [Game.known.keys()])
	T.check(town.repaired() and town.bore_open and town.lit_count() >= 1, "Haldane comes back lit (%d)" % town.lit_count())
	T.check(st.chapter == 4 and objective() == "plans", "and the story is where it was (%s)" % objective())
	T.check(_place(Game.sys("pois").holding("bp_detector"), "pois").found and _place("sink", "caves").found, "found places stay found")
	T.check(dev("research_bench") != null and int(dev("research_bench").state.read) == 1, "the bench remembers its tape")
