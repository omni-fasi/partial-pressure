extends Node3D
## Pictures of every held tool, inside a lit room and out in the water. Usage: tools/gd shot tests/shot_player.gd
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/player/"
var p: Player

func room() -> void:
	var b := Sim.base
	if b.panels.is_empty():
		var cells: Array[Vector3i] = [Vector3i(0,0,0), Vector3i(1,0,0), Vector3i(0,0,1), Vector3i(1,0,1)]
		for c in cells:
			for d in Structure.DIRS:
				if cells.has(c + d): continue
				var k := Structure.face_key(c, d); b.set_panel(k, "moonpool" if c == Vector3i(1,0,1) and d == Vector3i(0,-1,0) else ("window" if d == Vector3i(0,0,-1) else "hull"))
		b.rebuild_compartments()
	for c in b.compartments:
		c.water = 0.0; c.temp = 294.0; c.mix = GasMix.air(Ocean.pressure(b.to_world(Vector3(0, c.y_min * Defs.CELL, 0)).y), c.volume, 294.0)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.82, 0.6); l.omni_range = 7.0; l.light_energy = 2.2; l.shadow_enabled = true; add_child(l); l.global_position = b.to_world(Vector3(2.5, 2.1, 2.2))

func shot(id: String) -> void: await T.shot(OUT + id + ".png", 6)
func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func hold(id: String) -> void:
	p.inventory.slots[0] = {"id": id, "count": 1} if id != "" else {}
	p.held_slot = 0; p.inventory.changed.emit(); await frames(34)

func run() -> void:
	Game.seed_ = 1337; Game.creative = true
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); await frames(20)
	p = Game.player; var b := Sim.base
	if b.panels.is_empty(): room()
	await frames(10)
	var home := b.to_local(p.global_position); var yaw := p.rotation.y
	var lander := ResourceLoader.exists("res://main/starter_base.gd")
	var deck := 2.5 if lander else 0.0                   ## the lander stands on legs: its floor is the second row of cells
	var only := OS.get_environment("SHOTS")
	var tools := ["builder", "cutter", "cutter_mk2", "welder", "scanner", "speargun", "flare", "scooter"]
	if only == "" or only.contains("in"):
		p.teleport(b.to_world(home)); p.rotation.y = yaw; p._pitch = -0.08
		for id: String in tools: await hold(id); await shot("in_" + id)
	if only == "" or only.contains("items"):
		p.teleport(b.to_world(home)); p.rotation.y = yaw; p._pitch = -0.08
		for id: String in ["ration", "medkit", "bottle_small", "ore_copper", "electronics", "water_bottle"]: await hold(id); await shot("item_" + id)
	if only == "" or only.contains("sea"):
		p.teleport(Vector3(14, -21.0, 12)); p.rotation.y = 0.6; p._pitch = -0.25
		await hold(""); Input.action_press("move_forward"); await frames(30); await shot("sea_hands"); Input.action_release("move_forward")
		await hold("cutter"); p.set_lamp(true); await frames(10); await shot("sea_cutter_lamp")
		await hold("scooter"); await shot("sea_scooter"); p.set_lamp(false)
		await hold("flare"); Input.action_press("primary"); await frames(3); Input.action_release("primary"); await frames(50); await shot("sea_flare")
	if only == "" or only.contains("use"):
		var node: Dictionary = g.sys.resources.nearest(p.global_position, 60.0) if g.sys.has("resources") else {}
		if not node.is_empty():
			var side: Vector3 = Vector3(1.0, 0.0, 1.0).normalized() * 1.7; p.teleport(node.pos + side + Vector3(0, 0.2, 0)); await frames(20)
			var d: Vector3 = (node.pos + Vector3(0, 0.25, 0)) - p.eye_pos(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
			await hold("cutter"); p.set_lamp(true); Input.action_press("primary"); await frames(24); await shot("use_cutter"); Input.action_release("primary")
			await hold("cutter_mk2"); Input.action_press("primary"); await frames(24); await shot("use_cutter_mk2"); Input.action_release("primary")
			await hold("scanner"); Input.action_press("primary"); await frames(80); Input.action_release("primary"); await shot("use_scanner"); p.set_lamp(false)
		var wall := Structure.face_key(Vector3i(1, 1, 0), Vector3i(0, 0, 1)) if lander else Vector4i(-1, 0, 0, 0)
		p.teleport(b.to_world(Vector3(3.75, deck + 0.1, 1.2) if lander else Vector3(1.3, 0.1, 1.4))); p.rotation.y = PI if lander else PI / 2; p._pitch = -0.1; b.damage_panel(wall, 0.0); b.panels[wall].hp = 0.3
		await hold("welder"); Input.action_press("primary"); await frames(24); await shot("use_welder"); Input.action_release("primary")
	if only == "" or only.contains("drops"):
		var o := Vector3(2.85, deck, 0.25) if lander else Vector3(0.0, 0.0, 1.0)
		p.teleport(b.to_world(o + Vector3(0.9, 0.1, 1.75))); p.rotation.y = 0.0; p._pitch = -0.95; await hold("")
		var i := 0
		for id: String in ["ore_iron", "ore_copper", "nodule", "sulfide_chunk", "quartz_sand", "steel_plate", "copper_wire", "pipe", "mechanical_parts", "electronics", "battery_cell", "soda_lime", "raw_fish", "ration", "medkit", "kelp_fiber", "salvage", "bottle_small", "rebreather", "fins"]:
			ItemDrop.spawn(id, 1, b.to_world(o + Vector3(0.1 + (i % 5) * 0.4, 0.3, (i / 5) * 0.3)), Vector3.ZERO, {"n": i}); i += 1
		ItemDrop.spawn_crate([{"id": "ration", "count": 2}], b.to_world(o + Vector3(1.5, 0.4, 1.35))); await frames(120); await shot("drops")
	if only == "" or only.contains("pool"):
		p.teleport(b.to_world(Vector3(1.25, 0.3, 1.25) if lander else Vector3(3.75, -2.2, 3.75))); p.rotation.y = 0.0; p._pitch = 0.9; await hold(""); await shot("pool_below"); print("  pool_below: target ", p.interactor.target, " focus ", p.focus.get("title", ""), " hit ", p.interactor.hit.get("collider"), " at ", b.to_local(p.eye_pos()))
		p._pitch = 0.1; Input.action_press("jump"); await frames(80); await shot("pool_rise"); await frames(70); await shot("pool_up"); Input.action_release("jump")
	g.queue_free(); Game.player = null
