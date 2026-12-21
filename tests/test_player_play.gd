extends Node
## Plays the opening of the real game with nothing but input: keys through Input.action_press and key events, the view through
## mouse motion events. Helmet on, out through the moon pool, a swim of about forty metres, cut ore, back up the pool, helmet off,
## and the ore into the locker through the window, with a shift-click.
var T
var p: Player
var g: Node
var pool := Vector3.ZERO                       ## middle of the moon pool opening, world
var locker: Device
var ore: Node3D
var ore_id := ""
var _bar0 := 0.0                               ## bottle pressure when the helmet went on
var _log := []
var _t0 := 0
var shots := ""                                ## a folder: tests/shot_player_play.gd sets it and every stage leaves a picture there
const OreNode := preload("res://world/ore_node.gd")

func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func hold(a: String, on := true) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)
func release() -> void:
	for a: String in InputActions.LIST: Input.action_release(a)
## A real key stroke for the actions the player reads as events (hotbar, helmet, lamp) and the window keys.
func key(action: String) -> void:
	var code: int = InputActions.LIST[action][1]
	for down: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = code as Key; e.keycode = code as Key; e.pressed = down
		Input.parse_input_event(e); Input.flush_buffered_events(); await ticks(2)
## Turns the view by mouse motion, no more than `step` radians a tick, as a hand on a mouse would.
func turn(yaw: float, pitch: float, step := 0.07) -> void:
	var dy := clampf(wrapf(yaw - p.rotation.y, -PI, PI), -step, step); var dp := clampf(pitch - p._pitch, -step, step)
	if absf(dy) < 0.0005 and absf(dp) < 0.0005: return
	var e := InputEventMouseMotion.new(); e.relative = Vector2(-dy, -dp * (-1.0 if p.invert_y else 1.0)) / p.mouse_sensitivity; e.screen_relative = e.relative
	Input.parse_input_event(e); Input.flush_buffered_events()          # one motion per tick, seen before the next aim
## Yaw and pitch that look from the eye at a world point.
func aim_at(to: Vector3) -> Vector2:
	var d := to - p.eye_pos()
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
func look_at_point(to: Vector3, n := 40) -> void:
	for i in n:
		var a := aim_at(to); turn(a.x, a.y); await ticks(1)
		a = aim_at(to)
		if absf(wrapf(a.x - p.rotation.y, -PI, PI)) < 0.01 and absf(a.y - p._pitch) < 0.01: return
func flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
func snap(id: String) -> void:
	if shots != "": await T.shot(shots + id + ".png", 3)
## What the body last bumped into, for a failure message.
func blocker() -> String:
	var out := []
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i); var n: Node = c.get_collider()
		var path := ""
		while n and n != g: path = n.name + "/" + path; n = n.get_parent()
		out.append("%s n=%s at %s" % [path, c.get_normal().snapped(Vector3.ONE * 0.01), c.get_position().snapped(Vector3.ONE * 0.01)])
	return ", ".join(out) if not out.is_empty() else "nothing"
func note(what: String) -> void:
	var s := "%s: at %s mode %d wet %s depth %.1f helmet %s o2 %.2f hp %.0f" % [what, p.global_position, p.mode, p.medium.wet, -p.global_position.y, p.suit.helmet, p.physio.o2_sat, p.physio.health]
	if p.get_slide_collision_count() > 0: s += " touching " + blocker()
	_log.append(s); print("  ", s)

func run() -> void:
	Game.seed_ = 1337; Game.creative = false; Game.difficulty = "standard"; _t0 = Time.get_ticks_msec()
	g = load("res://main/game.tscn").instantiate(); add_child(g)
	Engine.physics_ticks_per_second = 240; Engine.time_scale = 4.0; Engine.max_physics_steps_per_frame = 32    # the same 1/60 s ticks as play, four times as many a second
	await ticks(120)
	p = Game.player
	T.check(p != null and Sim.base != null, "the game has a player and a lander")
	if p == null or Sim.base == null: await _end(); return
	pool = Sim.base.to_world(Vector3(1.25, Defs.CELL, 1.25))
	for d: Device in Sim.base.devices.values():
		if d.def_id == "locker": locker = d
	T.check(locker != null, "the lander has a locker")
	T.check(not (Game.ui and Game.ui.is_open()), "no window in the way at the start")
	note("spawn")
	for stage: Callable in [_helmet_on, _into_pool, _swim_out, _cut, _swim_back, _climb_out, _helmet_off, _stow, _through_hull]:
		var fails: int = T.fails
		await stage.call()
		if T.fails > fails: print("  stopped after a failed stage; trail:\n    ", "\n    ".join(_log)); break
	await _end()

func _end() -> void:
	release(); Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0; Engine.max_physics_steps_per_frame = 8
	if Game.ui and Game.ui.has_method("close_all"): Game.ui.close_all()
	if g: g.queue_free()
	await get_tree().process_frame; Game.player = null; Game.state = Game.State.MENU

func _helmet_on() -> void:
	if p.suit.helmet: await key("helmet")                     # start from the bare head the lander gives you
	await key("helmet")
	T.check(p.suit.helmet, "H puts the helmet on")
	_bar0 = p.suit.bottle_kpa(p.suit.active_tank)
	await ticks(10); T.check(p.suit.breath(p.medium).source == "tank", "helmet on: breathing the bottle")
	await snap("1_helmet_on")

## Walk across the deck and step into the moon pool.
func _into_pool() -> void:
	var start := p.global_position
	for i in 600:
		var a := aim_at(pool + Vector3(0, 1.4, 0)); turn(a.x, -0.35)
		hold("move_forward", absf(wrapf(a.x - p.rotation.y, -PI, PI)) < 0.6)
		await ticks(1)
		if p.medium.wet or p.mode == Player.Mode.SWIM: break
	release(); await ticks(20); note("in the pool")
	await snap("2_in_pool")
	T.check(p.mode == Player.Mode.SWIM and p.global_position.y < pool.y + 0.3, "walks %.1f m and drops into the moon pool" % flat(p.global_position - start).length())

## Down the shaft, under the lander and out to an outcrop about forty metres off.
func _swim_out() -> void:
	ore = _pick_ore(); T.check(ore != null, "there is an outcrop about 40 m from the pool")
	if ore == null: return
	ore_id = ore.get("item")
	print("  ore: %s at %s, %.1f m from the pool" % [ore.get("item"), ore.global_position, flat(ore.global_position - pool).length()])
	for i in 240:                                              # head down through the opening first
		turn(p.rotation.y, -1.35); hold("move_forward"); await ticks(1)
		if p.global_position.y < pool.y - 2.6: break
	note("below the lander")
	await snap("3_below_lander")
	T.check(p.global_position.y < pool.y - 2.0, "swims down out of the pool")
	await _go(ore.global_position, 2.2, 1500)
	note("at the ore")
	await snap("4_at_ore")
	T.check(flat(p.global_position - ore.global_position).length() < 3.2, "reaches the outcrop (%.1f m off)" % flat(p.global_position - ore.global_position).length())

## Swims towards `to` at a diver's height over the seabed until within `stop` metres (horizontal). Sprints, steers by mouse.
func _go(to: Vector3, stop: float, budget: int) -> void:
	var best := INF; var stuck := 0
	for i in budget:
		var here := p.global_position; var d := flat(to - here); var dist := d.length()
		if dist < stop: break
		var ahead := here + Vector3(d.x, 0, d.y).normalized() * minf(dist, 4.0)
		var floor_y := maxf(WorldGen.height(ahead.x, ahead.z), WorldGen.height(here.x, here.z))
		var want_y := floor_y + 1.6
		if dist < 6.0: want_y = maxf(want_y, to.y + 1.0)
		if _under_lander(here) or _under_lander(ahead): want_y = minf(want_y, pool.y - 2.2)
		var a := aim_at(Vector3(ahead.x, want_y + 0.4, ahead.z)); turn(a.x, clampf(a.y, -1.2, 1.2), 0.09)
		var facing := absf(wrapf(a.x - p.rotation.y, -PI, PI)) < 0.7
		hold("move_forward", facing); hold("sprint", facing and dist > 8.0)
		await ticks(1)
		if dist < best - 0.05: best = dist; stuck = 0
		else: stuck += 1
		if stuck == 240: note("no progress towards %s" % to)
	release(); await ticks(30)

## Fine positioning in the water with WASD, Space and Ctrl, the way a diver lines up under a hatch. Looks where it is told.
func _settle(to: Vector3, tol: float, look_to: Vector3, budget: int) -> void:
	for i in budget:
		var a := aim_at(look_to); turn(a.x, clampf(a.y, -1.45, 1.45))
		var ahead := p.global_position + p.velocity * 0.7                   # lead the drift: water does not stop you at once
		var l := (p.global_basis.orthonormalized().inverse() * (to - ahead))
		hold("move_forward", l.z < -0.15); hold("move_back", l.z > 0.15); hold("move_left", l.x < -0.15); hold("move_right", l.x > 0.15)
		hold("jump", l.y > 0.3); hold("crouch", l.y < -0.3)
		await ticks(1)
		if flat(to - p.global_position).length() < tol and absf(to.y - p.global_position.y) < 0.6 and p.velocity.length() < 0.4: break
	release()

func _under_lander(at: Vector3) -> bool:
	var l := Sim.base.to_local(at)
	return l.x > -1.0 and l.x < 3.0 * Defs.CELL + 1.0 and l.z > -1.0 and l.z < Defs.CELL + 1.0

## Iron or copper about forty metres out, nearest to that distance.
func _pick_ore() -> Node3D:
	var best: Node3D = null; var score := INF
	var rf := Game.sys("resources")
	if rf == null: return null
	for e: Dictionary in rf.outcrops(pool, 70.0):
		var n: Node3D = e.get("node")
		if n == null or not is_instance_valid(n) or OreNode.DEF.get(String(e.item), {"tool": true}).has("tool"): continue
		var s := absf(flat(n.global_position - pool).length() - 40.0)
		if s < score: score = s; best = n
	return best

## Slot 2 holds the cutter: aim at the rock and hold the trigger until a piece comes loose.
func _cut() -> void:
	if ore == null: return
	var id := ore_id; var had := p.inventory.count(id)
	var cutter := -1
	for i in Player.HOTBAR:
		if p.inventory.slots[i].get("id", "") == "cutter": cutter = i
	T.check(cutter >= 0, "the cutter is on the hotbar")
	await key("slot_%d" % (cutter + 1)); await ticks(30)
	T.check(p.held().get("id", "") == "cutter", "number key takes out the cutter")
	await look_at_point(ore.global_position + Vector3(0, 0.15, 0))
	var at := Interactor.usable(p.interactor.hit.get("collider")) if not p.interactor.hit.is_empty() else null
	T.check(p.interactor.distance < 3.4, "the rock is in the cutter's reach (%.1f m)" % p.interactor.distance)
	hold("primary")
	for i in 900:
		if i % 10 == 0 and is_instance_valid(ore): var a := aim_at(ore.global_position + Vector3(0, 0.15, 0)); turn(a.x, a.y)
		await ticks(1)
		if i == 40: await snap("5_cutting")
		if p.inventory.count(id) > had: break
	release(); await ticks(10)
	note("cut")
	T.check(p.inventory.count(id) > had, "the cutter cuts %s loose (aimed at %s)" % [Registry.item_name(id).to_lower(), str(at)])

## Back under the lander, up the shaft and out of the water.
func _swim_back() -> void:
	await _go(pool, 2.0, 1500)
	await _settle(pool - Vector3(0, 2.4, 0), 0.35, pool + Vector3(0, 3.0, 0), 600)
	note("under the pool")
	await look_at_point(pool, 30); await snap("6_under_pool")
	T.check(flat(p.global_position - pool).length() < 0.6, "lines up under the pool (%.2f m off)" % flat(p.global_position - pool).length())
	for i in 400:
		var a := aim_at(pool + Vector3(0, 2.0, 0))
		turn(a.x, clampf(a.y, -1.45, 1.45)); hold("move_forward"); hold("jump")
		await ticks(1)
		if not p.medium.wet and p.eye_pos().y > pool.y: break
	release(); await ticks(20)
	note("in the pool again")
	await snap("7_surfaced")
	T.check(not p.medium.wet and p.global_position.y < pool.y + 0.5, "surfaces inside the moon pool")
	var used := (_bar0 - p.suit.bottle_kpa(p.suit.active_tank)) / 100.0
	T.check(used > 1.0 and used < 40.0, "the dive breathes the bottle down by %.1f bar" % used)
	T.check(p.physio.health > 95.0 and p.physio.o2_sat > 0.9, "a short air dive at 20 m costs the body nothing (health %.0f, O2 sat %.2f)" % [p.physio.health, p.physio.o2_sat])

func _climb_out() -> void:
	var to := Sim.base.to_world(Vector3(3.75, Defs.CELL, 1.25))            # the living cell, east of the pool
	for i in 300:
		var a := aim_at(to + Vector3(0, 1.0, 0)); turn(a.x, 0.0)
		hold("move_forward", absf(wrapf(a.x - p.rotation.y, -PI, PI)) < 0.4)
		await ticks(1)
		if p.mode == Player.Mode.WALK and p.is_on_floor() and p.global_position.y > pool.y - 0.1 and not p.medium.wet: break
	release(); await ticks(30)
	note("out of the water")
	await snap("8_out")
	T.check(p.mode == Player.Mode.WALK and p.global_position.y > pool.y - 0.1 and p.is_on_floor(), "climbs out onto the deck")

func _helmet_off() -> void:
	await key("helmet")
	T.check(not p.suit.helmet, "H takes the helmet off")
	await ticks(30)
	var b := p.suit.breath(p.medium)
	T.check(b.source == "room" and b.o2 > 16.0, "breathing the lander's air (%.0f kPa O2)" % b.o2)

## Walk to the locker, open it with the use key, shift-click the ore across, close it with the same key.
func _stow() -> void:
	if locker == null or ore_id == "": return
	var id := ore_id
	var spot := locker.world_pos()
	for i in 500:
		var a := aim_at(spot + Vector3(0, 1.0, 0)); turn(a.x, a.y)
		hold("move_forward", flat(spot - p.global_position).length() > 1.3 and absf(wrapf(a.x - p.rotation.y, -PI, PI)) < 0.5)
		await ticks(1)
		if flat(spot - p.global_position).length() <= 1.3: break
	release(); await look_at_point(spot + Vector3(0, 1.0, 0)); await ticks(10)
	note("at the locker")
	await snap("9_locker")
	T.check(p.focus.get("node") is Node and (p.focus.node as Node).get("device") == locker, "looking at the locker (%s)" % p.focus.get("title", "nothing"))
	await key("interact"); await ticks(10)
	var w: Node = Game.ui.top() if Game.ui and Game.ui.has_method("top") else null
	T.check(w != null and w.get("store") == locker.inventory(), "the use key opens the locker")
	if w == null or w.get("store") != locker.inventory(): return
	var grid: Control = w.get("_mine"); var view: Control = null
	for v: Control in grid.views:
		if v.slot().get("id", "") == id: view = v; break
	T.check(view != null, "the ore shows in the pockets pane")
	if view == null: return
	var before := locker.inventory().count(id); var carried := p.inventory.count(id)
	await snap("10_window")
	var at: Vector2 = view.get_viewport().get_final_transform() * (view.get_global_transform_with_canvas() * (view.size * 0.5))
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.shift_pressed = true; e.position = at; e.global_position = at
		Input.parse_input_event(e); Input.flush_buffered_events(); await ticks(2)
	T.check(locker.inventory().count(id) == before + carried and p.inventory.count(id) == 0, "shift-click puts the ore in the locker (%d there, %d carried)" % [locker.inventory().count(id), p.inventory.count(id)])
	await key("interact"); await ticks(5)
	T.check(not Game.ui.is_open(), "the use key closes the locker again")
	note("done (%d ms)" % (Time.get_ticks_msec() - _t0))

## Not play, a regression found while playing: outside, facing the wall the fabricator stands against, nothing inside answers.
func _through_hull() -> void:
	var k := Structure.face_key(Vector3i(1, 1, 0), Vector3i(0, 0, 1))
	var wall := Sim.base.to_world(Structure.face_center(k))
	p.teleport(wall + Vector3(0.4, -0.6, 1.6)); p.suit.helmet = true; await ticks(5)
	await look_at_point(wall + Vector3(0.2, -0.3, 0)); await ticks(5)
	T.check(p.focus.is_empty(), "a machine inside does not answer through the hull (%s)" % p.focus.get("title", "nothing"))
