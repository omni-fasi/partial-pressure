extends Node3D
## Drives a real Player through a small hand-made base with simulated key presses. No other system is needed.
var T
var p: Player
var walls: Node3D
var org := Vector3(0, -23, 0)                   ## where the base stands
var under := -2.6                              ## start of the climb below the moon pool

class Rock extends StaticBody3D:
	var left := 1.0
	func mine(work: float) -> Dictionary:
		left -= work
		if left > 0.0: return {}
		left = 1.0; return {"ore_iron": 2}
	func interact_info(_p: Node) -> Dictionary: return {"title": "Iron seam", "lines": [], "actions": [{"action": "interact", "text": "Touch"}]}
	func interact(_p: Node, _a: String) -> void: set_meta("touched", true)
class Beast extends StaticBody3D:
	var hp := 60.0
	func hit(d: float, _from: Node) -> void: hp -= d
	func scan_info() -> Dictionary: return {"id": "test_eel", "title": "Test eel", "lines": ["Long."]}
## Moves a submarine the way sub_manager does: in its own physics tick, after the player's.
class Mover extends Node:
	var s: Structure
	var v := 0.0
	var turn := 0.0
	var rock := 0.0
	var _yaw := 0.0
	var _i := 0
	func _physics_process(dt: float) -> void:
		_i += 1; _yaw += turn * dt; var b := Basis.from_euler(Vector3(0.12 * sin(_i * 0.03), _yaw, 0.08 * sin(_i * 0.05)) if rock > 0.0 else Vector3(0, _yaw, 0))
		s.xform = Transform3D(b, s.xform.origin + b * Vector3(0, 0, -v) * dt); s.body.global_transform = s.xform
class HelmStub extends RefCounted:
	var last := {}
	func control(input: Dictionary, _dt: float) -> void: last = input

func box(parent: Node3D, lo: Vector3, hi: Vector3, layer := Defs.L_STRUCTURE) -> void:
	var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0; var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = hi - lo; c.shape = s; b.add_child(c); b.position = (lo + hi) * 0.5; parent.add_child(b)
## Plate colliders, 0.12 m thick, with openings like the real panels have.
func solid(s: Structure, parent: Node3D) -> void:
	for k: Vector4i in s.panels:
		var pn: Panel3 = s.panels[k]; var c := Structure.face_center(k); var h := 1.25; var t := 0.06
		if pn.type == "frame": continue
		if k.w == 1:
			var r := 0.0
			if pn.type == "moonpool": r = 0.95
			elif pn.type == "ladder" or (pn.type == "hatch" and pn.open): r = 0.55
			if r == 0.0: box(parent, c - Vector3(h, t, h), c + Vector3(h, t, h)); continue
			box(parent, c + Vector3(-h, -t, -h), c + Vector3(-r, t, h)); box(parent, c + Vector3(r, -t, -h), c + Vector3(h, t, h))
			box(parent, c + Vector3(-r, -t, -h), c + Vector3(r, t, -r)); box(parent, c + Vector3(-r, -t, r), c + Vector3(r, t, h))
		else:
			var u := Vector3(0, 0, 1) if k.w == 0 else Vector3(1, 0, 0); var n := Vector3(Structure.axis_vec(k.w))
			if pn.type == "door" and pn.open:
				for sg: float in [-1.0, 1.0]:
					var a := c + u * 0.55 * sg - Vector3(0, h, 0) - n * t; var b := c + u * h * sg + Vector3(0, h, 0) + n * t; box(parent, a.min(b), a.max(b))
				box(parent, c - u * 0.55 + Vector3(0, 0.82, 0) - n * t, c + u * 0.55 + Vector3(0, h, 0) + n * t)
				box(parent, c - u * 0.55 + Vector3(0, -h, 0) - n * t, c + u * 0.55 + Vector3(0, -h + 0.18, 0) + n * t)        # a sill to step over
			else: box(parent, c - u * h - Vector3(0, h, 0) - n * t, c + u * h + Vector3(0, h, 0) + n * t)

func shell(s: Structure, cells: Array, special := {}) -> void:
	for c: Vector3i in cells:
		for d in Structure.DIRS:
			var k := Structure.face_key(c, d)
			if special.has(k): s.set_panel(k, special[k])
			elif not cells.has(c + d): s.set_panel(k, "hull")
	s.rebuild_compartments()
func dry(s: Structure) -> void:
	for c in s.compartments:
		c.water = 0.0; c.temp = 293.0; c.mix = GasMix.air(Ocean.pressure(s.to_world(Vector3(0, c.y_min * Defs.CELL, 0)).y), c.volume, 293.0)

func hold(a: String, on := true) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)
func release() -> void:
	for a: String in InputActions.LIST: Input.action_release(a)
func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame
func look(yaw_deg: float, pitch_deg: float) -> void: p.rotation.y = deg_to_rad(yaw_deg); p._pitch = deg_to_rad(pitch_deg)
func local() -> Vector3: return Sim.base.to_local(p.global_position)

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Sim.reset(org); Game.creative = false; Game.difficulty = "standard"
	Engine.physics_ticks_per_second = 300; Engine.time_scale = 5.0; Engine.max_physics_steps_per_frame = 40    # the same 1/60 s ticks, five times as many a second
	var b := Sim.base
	# 5 cells in a row along x, one more on top of cell 2, moon pool under cell 1, door between 2 and 3
	shell(b, [Vector3i(0,0,0), Vector3i(1,0,0), Vector3i(2,0,0), Vector3i(3,0,0), Vector3i(4,0,0), Vector3i(2,1,0)],
		{Vector4i(1,-1,0,1): "moonpool", Vector4i(2,0,0,1): "ladder", Vector4i(2,0,0,0): "door"})
	b.set_open(Vector4i(2,0,0,0), true); dry(b)
	walls = Node3D.new(); walls.position = org; add_child(walls); solid(b, walls)
	p = Player.new(); add_child(p); Game.player = p
	p.start(true)
	T.check(p.inventory.count("builder") == 1, "starts with a builder")
	await ticks(30)
	T.check(not p.medium.wet and p.is_on_floor(), "spawns standing in the dry room at %s" % local())
	for stage: Callable in [_swim, _pool, _walk, _ladder, _flood, _breathe, _tools, _submarine, _helm, _save, _die]:
		await stage.call()
	release(); Game.player = null; Game.state = Game.State.MENU; p.queue_free()
	walls.queue_free(); await ticks(3); await _real()
	Engine.physics_ticks_per_second = 60; Engine.time_scale = 1.0; Engine.max_physics_steps_per_frame = 8

## The same walk through the real game scene: real panel colliders, doors, terrain and sea.
func _real() -> void:
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); p = Game.player; await ticks(10)
	var b := Sim.base; org = b.xform.origin; under = -0.8
	for k: Vector4i in b.panels.keys(): b.panels.erase(k)
	shell(b, [Vector3i(0,0,0), Vector3i(1,0,0), Vector3i(2,0,0), Vector3i(3,0,0), Vector3i(4,0,0), Vector3i(2,1,0), Vector3i(4,1,0)],
		{Vector4i(1,-1,0,1): "moonpool", Vector4i(2,0,0,1): "ladder", Vector4i(2,0,0,0): "door", Vector4i(4,0,0,1): "hatch"})
	dry(b); await ticks(30)
	p.teleport(org + Vector3(6.2, 0.1, 1.25)); look(-90, 0); await ticks(30)
	T.check(p.is_on_floor() and not p.medium.wet, "real base: stands on the deck at %s" % local())
	var door: Panel3 = b.panels[Vector4i(2,0,0,0)]; var was := door.open
	T.check(not p.focus.is_empty(), "real base: the door offers something to do"); hold("interact"); await ticks(3); hold("interact", false); await ticks(90)
	T.check(door.open != was, "real base: the door answers the interact key")
	b.set_open(Vector4i(2,0,0,0), true); await ticks(60)
	await _walk(); await _ladder(); await _pool()
	p.teleport(org + Vector3(11.2, 0.1, 1.25)); await ticks(20); b.set_open(Vector4i(4,0,0,1), true); await ticks(60)
	look(0, 70); hold("jump")
	for i in 260:
		await ticks(1)
		if p.mode == Player.Mode.WALK and local().y > 2.4: break
	release(); await ticks(30); T.check(local().y > 2.4, "real base: goes up through an open hatch, at %s" % local())
	var at := Vector3(9, 0, 9); p.teleport(Vector3(at.x, WorldGen.height(at.x, at.z) + 1.5, at.z)); await ticks(20); look(0, -80); hold("move_forward"); await ticks(200); release()
	T.check(p.global_position.y > WorldGen.height(p.global_position.x, p.global_position.z) - 0.3, "real sea: the seabed stops a dive")
	release(); g.queue_free(); await ticks(2); Game.player = null; Game.state = Game.State.MENU

func _swim() -> void:
	p.teleport(Vector3(0, -12, 40)); await ticks(5)
	T.check(p.swimming and p.medium.wet, "swims in open water")
	look(0, 0); hold("move_forward"); await ticks(90)
	var v := p.velocity - p._water_v
	T.near(v.length(), Player.SWIM, 0.45, "swim speed"); T.check(v.z < -1.8, "swims where it looks")
	hold("sprint"); await ticks(90); T.check((p.velocity - p._water_v).length() > 3.2, "sprint kick is faster")
	release(); await ticks(20); var glide := (p.velocity - p._water_v).length(); T.check(glide > 0.8 and glide < 3.4, "glides on (%.2f)" % glide)
	await ticks(240); T.check((p.velocity - p._water_v).length() < 0.25, "drag stops it")
	var y := p.global_position.y; hold("jump"); await ticks(60); T.check(p.global_position.y > y + 1.2, "swims up"); release()
	p.teleport(Vector3(0, -2.5, 40)); hold("jump"); await ticks(150); release(); await ticks(120)
	T.near(p.eye_pos().y, Player.FLOAT_EYE, 0.10, "floats with the eyes out"); T.check(not p.medium.wet, "head is in the air")
	look(0, -70); hold("move_forward"); await ticks(120); release(); T.check(p.global_position.y < -2.0, "dives from the surface")

func _pool() -> void:
	for how in ["jump", "forward"]:
		p.teleport(org + Vector3(3.75, under, 1.25)); look(90, 20); await ticks(5)
		var worst := 0.0; var last := p.eye_pos().y
		hold("jump")
		for i in 200:
			await ticks(1)
			if how == "forward" and not p.medium.wet: hold("jump", false); hold("move_forward")
			worst = maxf(worst, absf(p.eye_pos().y - last)); last = p.eye_pos().y
			if p.mode == Player.Mode.WALK and p.is_on_floor() and local().y > -0.1: break
		release(); await ticks(30)
		T.check(p.mode == Player.Mode.WALK and p.is_on_floor() and not p.medium.wet, "climbs out of the moon pool (%s), at %s mode %d" % [how, local(), p.mode])
		T.near(local().y, 0.06, 0.05, "feet on the deck (%s)" % how); T.check(worst < 0.16, "the view does not jump climbing out (%.3f)" % worst)
	look(-90, 0); p.teleport(org + Vector3(1.6, 0.1, 1.25)); look(-90, 0); hold("move_forward"); await ticks(60); release(); await ticks(60)
	T.check(p.swimming or (under > -1.0 and local().y < -0.8), "steps into the moon pool and swims, or stands in it where it is shallow, at %s" % local())
	var idle := p.global_position; await ticks(120); T.check(p.global_position.distance_to(idle) < 0.8, "stays put in the pool")

func _walk() -> void:
	p.teleport(org + Vector3(6.2, 0.1, 1.25)); look(-90, 0); await ticks(20)
	T.near(p._eye, Player.EYE_STAND, 0.03, "stands tall")
	hold("move_forward"); await ticks(20); T.near(p.velocity.length(), Player.WALK, 0.25, "walking speed")
	await ticks(100); release(); T.check(local().x > 9.0, "walks through an open door and over its sill, x %.2f" % local().x)
	for off: float in [0.4, -0.4]:                              # not lined up with the door
		p.teleport(org + Vector3(6.2, 0.1, 1.25 + off)); look(-90, 0); hold("move_forward"); await ticks(130); release()
		T.check(local().x > 8.5, "slides into the door from the side, x %.2f" % local().x)
	p.teleport(org + Vector3(11.2, 0.1, 1.25)); await ticks(20); var y := p.global_position.y; var top := y
	hold("jump"); for i in 40: await ticks(1); top = maxf(top, p.global_position.y); hold("jump", false)
	T.check(top - y > 0.5 and top - y < 1.0, "jumps %.2f m" % (top - y))
	await ticks(30); hold("crouch"); await ticks(30); T.near(p._eye, Player.EYE_CROUCH, 0.05, "crouches"); release(); await ticks(30); T.near(p._eye, Player.EYE_STAND, 0.05, "stands up again")

func _ladder() -> void:
	p.teleport(org + Vector3(5.6, 0.1, 1.25)); look(-90, 45); await ticks(10); hold("move_forward"); var climbed := false
	for i in 260:
		await ticks(1); climbed = climbed or p.mode == Player.Mode.CLIMB
		if p.mode == Player.Mode.WALK and local().y > 2.4: break
	release(); await ticks(30); T.check(climbed and local().y > 2.5 and p.is_on_floor(), "climbs the ladder to the upper deck, at %s" % local())
	hold("crouch")
	look(0, 0); var c := Structure.face_center(Vector4i(2, 0, 0, 1)); p._place(org + c + Vector3(0.7, 0.1, 0.0)); p._regrab = 0.0
	for i in 200:
		await ticks(1)
		if local().y < 0.12 and p.mode == Player.Mode.WALK: break
	release(); await ticks(20); T.check(local().y < 0.2 and p.is_on_floor(), "climbs down again, at %s mode %d" % [local(), p.mode])
	p.teleport(org + c + Vector3(0, 0.6, 0)); await ticks(50); T.check(p.mode == Player.Mode.CLIMB, "catches the ladder instead of falling through")

func _flood() -> void:
	p.teleport(org + Vector3(11.2, 0.1, 1.25)); await ticks(30); var r := p.medium.comp
	var worst := 0.0; var last := p.eye_pos().y; var vol := r.volume
	for i in 400:                                               # 0 to full to 0, as fast as a bad breach
		r.water = vol * (float(i) / 200.0 if i < 200 else maxf(0.0, 2.0 - i / 200.0))
		await ticks(1); worst = maxf(worst, absf(p.eye_pos().y - last)); last = p.eye_pos().y
		if i == 199: T.check(p.swimming and p.medium.wet, "a flooded room is water")
	r.water = 0.0; await ticks(60)
	T.check(not p.swimming and p.is_on_floor(), "stands on the floor when it has drained"); T.near(p._eye, Player.EYE_STAND, 0.05, "tall again")
	T.check(worst < 0.14, "no jump of the view while flooding (%.3f)" % worst)

func _breathe() -> void:
	var r := p.medium.comp; p.suit.helmet = false; await ticks(2)
	var o := r.mix.n[Defs.Gas.O2]; var c := r.mix.n[Defs.Gas.CO2]; var heat := r.temp
	for i in 600: Sim.stepped.emit(0.1)
	T.check(r.mix.n[Defs.Gas.O2] < o - 0.3, "uses oxygen from the room: %.2f mol/min" % (o - r.mix.n[Defs.Gas.O2]))
	T.near((r.mix.n[Defs.Gas.CO2] - c) / (o - r.mix.n[Defs.Gas.O2]), 0.85, 0.03, "gives CO2 back"); T.check(r.temp > heat, "warms the room")
	p.suit.helmet = true; o = r.mix.n[Defs.Gas.O2]; var kpa := p.suit.bottle_kpa("tank"); Sim.stepped.emit(0.1); Sim.stepped.emit(0.1); T.check(p.suit.bottle_kpa("tank") < kpa, "breathes the bottle with the helmet on")

func _tools() -> void:
	p.teleport(org + Vector3(11.2, 0.1, 1.25)); look(90, 0); await ticks(20)
	var rock := Rock.new(); rock.collision_layer = Defs.L_RESOURCE; var cs := CollisionShape3D.new(); cs.shape = SphereShape3D.new(); rock.add_child(cs); add_child(rock); rock.global_position = p.eye_pos() + p.look_dir() * 1.9
	await ticks(10); T.check(p.focus.get("title", "") == "Iron seam", "prompt shows what the crosshair is on")
	hold("interact"); await ticks(3); release(); T.check(rock.has_meta("touched"), "use key reaches it")
	p.select_slot(1); await ticks(40); T.check(p.held().get("id", "") == "cutter" and p.hands.tool is ToolCutter, "holds the cutter")
	hold("primary"); await ticks(75); release(); T.check(p.inventory.count("ore_iron") >= 2, "cuts ore"); T.check(p.noise > 0.3, "cutting is loud")
	rock.queue_free()
	var key := Vector4i(4, 0, 0, 0); Sim.base.panels[key].hp = 0.4; p.select_slot(2); look(-90, 0); await ticks(40); hold("primary"); await ticks(330); release()
	T.near(Sim.base.panels[key].hp, 1.0, 0.01, "welds a leaking panel")
	Sim.base.panels[key].hp = 0.0; Sim.base.panels[key].ruptured = true; hold("primary"); await ticks(220); release(); T.check(not Sim.base.panels[key].ruptured, "welds a torn panel shut"); Sim.base.panels[key].hp = 1.0
	var eel := Beast.new(); eel.collision_layer = Defs.L_CREATURE; var cs2 := CollisionShape3D.new(); cs2.shape = SphereShape3D.new(); eel.add_child(cs2); add_child(eel); look(90, 0); eel.global_position = p.eye_pos() + p.look_dir() * 1.6
	var seen: Array = []; Events.scanned.connect(func(id: String) -> void: seen.append(id)); p.select_slot(3); await ticks(40); hold("primary"); await ticks(90); release(); T.check(seen.has("test_eel"), "scanner identifies a creature")
	p.inventory.add("speargun"); var at := -1
	for i in p.inventory.slots.size(): if p.inventory.slots[i].get("id", "") == "speargun": at = i
	p.inventory.move(at, p.inventory, 0); p.select_slot(0); await ticks(40); hold("primary"); await ticks(3); release(); await ticks(30); T.check(eel.hp < 60.0, "speargun hits"); eel.queue_free()
	p.physio.food = 30.0; var rations := p.inventory.count("ration"); for i in p.inventory.slots.size(): if p.inventory.slots[i].get("id", "") == "ration": at = i
	p.inventory.move(at, p.inventory, 5); p.select_slot(5); await ticks(40); hold("primary"); await ticks(80); release()
	T.check(p.physio.food > 60.0 and p.inventory.count("ration") == rations - 1, "eats from the hotbar, one at a time")
	hold("secondary"); await ticks(3); release(); await ticks(50); var drops := get_tree().get_nodes_in_group("item_drop"); T.check(drops.size() == 1, "drops one")
	if drops.size() == 1: T.check(drops[0].global_position.y > org.y - 0.1, "it lies on the deck"); drops[0].interact(p, "interact"); T.check(p.inventory.count("ration") == rations - 1, "picks it up")
	p.inventory.slots[6] = Suit.filled("bottle_small", [0.32, 0.68]); T.check(p.use_slot(6) and p.suit.gear.tank2.get("id", "") == "bottle_small", "fits a second bottle")
	for i in p.inventory.slots.size(): if p.inventory.slots[i].is_empty(): p.inventory.slots[i] = {"id": "steel_plate", "count": 50}
	T.check(p.give("nodule", 5) == 5, "overflow drops"); await ticks(5)
	for i in p.inventory.slots.size(): if p.inventory.slots[i].get("id", "") == "steel_plate": p.inventory.slots[i] = {}
	for n in get_tree().get_nodes_in_group("item_drop"): n.queue_free()
	for id: String in Registry.items: ItemModel.mesh(id)
	T.check(true, "every item has a model")

func _submarine() -> void:
	var s := Sim.add_structure("sub", "Test sub", Transform3D(Basis.IDENTITY, Vector3(30, -15, 0)))
	shell(s, [Vector3i(0,0,0), Vector3i(1,0,0), Vector3i(0,0,1), Vector3i(1,0,1)], {Vector4i(0,-1,0,1): "moonpool"}); dry(s)
	var body := Node3D.new(); add_child(body); body.global_transform = s.xform; s.body = body; solid(s, body); await ticks(3)
	p.teleport(s.to_world(Vector3(3.6, 0.1, 3.6))); await ticks(20); T.check(p.aboard == s and p.get_parent() == body, "goes aboard"); T.check(p.is_on_floor(), "stands in the submarine")
	var start := p.position; var worst := 0.0; var yaw0 := p.rotation.y; var m := Mover.new(); m.s = s; m.turn = 0.6; m.rock = 1.0; add_child(m)
	for i in 240: m.v = minf(m.v + 0.1, 9.0); await ticks(1); worst = maxf(worst, p.position.distance_to(start))      # hard acceleration, a turn, pitch and roll
	T.check(worst < 0.03, "does not slide while the submarine moves (%.3f m)" % worst); T.near(p.rotation.y, yaw0, 0.001, "turns with it"); T.check(p.aboard == s and p.is_on_floor(), "still aboard and standing")
	look(90, 0); start = p.position; hold("move_forward"); await ticks(36); release()
	T.check(p.position.x < start.x - 0.9, "walks in the moving submarine"); T.near(p.position.z, start.z, 0.08, "in a straight line"); m.queue_free()
	p.position = Vector3(1.25, -0.4, 1.25); look(0, -80); hold("crouch"); hold("move_forward"); await ticks(100); release(); await ticks(10)
	T.check(p.aboard == null and p.get_parent() == self and p.swimming, "drops out through the moon pool, at %s" % s.to_local(p.global_position))
	p.teleport(s.to_world(Vector3(3.6, 0.1, 3.6))); await ticks(10); Sim.remove_structure(s); body.queue_free(); await ticks(5)
	T.check(is_instance_valid(p) and p.get_parent() == self and p.aboard == null, "survives the submarine being scrapped")

func _helm() -> void:
	p.teleport(org + Vector3(11.2, 0.1, 1.25)); await ticks(20); var h := HelmStub.new()
	p.begin_control(h, Transform3D(Basis(Vector3.UP, PI / 2), org + Vector3(10.6, 0.06, 1.25))); await ticks(10); hold("move_forward"); hold("jump"); p.look_by(Vector2(0.1, 0)); await ticks(1)
	T.check(h.last.get("move", Vector3.ZERO).z < -0.5 and h.last.move.y > 0.5, "helm gets the controls"); T.check(p.position.distance_to(org + Vector3(10.6, 0.06, 1.25)) < 0.01, "sits still"); release(); await ticks(5)
	T.check(p.focus.is_empty(), "no look-at prompt at the helm"); hold("interact"); await ticks(3); release(); await ticks(30); T.check(p.controlling == null and p.is_on_floor(), "leaves the helm (mode %d, at %s, %s)" % [p.mode, local(), str(p.controlling)])

func _save() -> void:
	p.inventory.add("ore_copper", 7); p.select_slot(3); look(33, -12); p.physio.water = 44.0; var at := p.global_position
	ItemDrop.spawn("nodule", 3, org + Vector3(8.75, 0.5, 1.25)); await ticks(3)
	var d := {}; Events.game_saving.emit(d); var bytes := var_to_bytes(d); d = bytes_to_var(bytes)
	p.inventory.slots.fill({}); p.teleport(Vector3(0, -10, 50)); for n in get_tree().get_nodes_in_group("item_drop"): n.queue_free()
	await ticks(3); Events.game_loading.emit(d); await ticks(20)
	T.check(p.inventory.count("ore_copper") == 7 and p.held_slot == 3, "inventory comes back"); T.check(p.global_position.distance_to(at) < 0.2, "position comes back"); T.near(rad_to_deg(p.rotation.y), 33.0, 0.5, "view comes back")
	T.near(p.physio.water, 44.0, 1.0, "body comes back"); T.check(get_tree().get_nodes_in_group("item_drop").size() == 1, "loose items come back")

func _die() -> void:
	Game.difficulty = "hard"; var causes: Array = []; Events.player_died.connect(func(c: String) -> void: causes.append(c))
	p.teleport(Vector3(0, -15, 30)); await ticks(5); p.hurt(500.0, "a test"); T.check(p.dead and causes.size() == 1 and causes[0] != "", "dies once with a cause: %s" % str(causes)); p.hurt(5.0, "again"); T.check(causes.size() == 1, "only once")
	T.check(p.inventory.count("ore_copper") == 0 and p.inventory.count("builder") == 1, "hard: gear stays behind, the builder does not"); await ticks(10)
	p.respawn_in = 0.05; await ticks(10); T.check(not p.dead and p.physio.health > 90.0 and not p.medium.wet, "wakes up in the dry base: dead %s health %.0f wet %s at %s mode %d" % [p.dead, p.physio.health, p.medium.wet, local(), p.mode])
	var crates := get_tree().get_nodes_in_group("crates"); T.check(crates.size() == 1, "the crate is out there")
	if crates.size() == 1: crates[0].interact(p, "interact"); T.check(p.inventory.count("ore_copper") == 7, "gear recovered")
	Game.difficulty = "standard"
