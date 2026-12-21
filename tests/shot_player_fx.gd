extends Node
## The world effects of held tools in the real game: scooter wash in open water, welder arc on the lander hull from outside and inside.
## Usage: tools/gd shot tests/shot_player_fx.gd   (SHOTS=scooter|weld to pick one)
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/player/fx_%s.png"
var p: Player

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func face(to: Vector3) -> void:
	var d := to - p.eye_pos(); p.rotation.y = atan2(-d.x, -d.z); p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
func take(id: String) -> void:
	p.inventory.slots[0] = {"id": id, "count": 1}; p.held_slot = 0; p.inventory.changed.emit(); await frames(40)

func run() -> void:
	Game.seed_ = 1337
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); await frames(120)
	p = Game.player; var only := OS.get_environment("SHOTS")
	var b := Sim.base
	if only == "" or only.contains("scooter"):
		var at := b.to_world(Vector3(-6.0, 0.0, 14.0)); at.y = WorldGen.height(at.x, at.z) + 2.2
		p.teleport(at); p.rotation.y = 0.4; p._pitch = -0.12; p.suit.helmet = true; await take("scooter"); p.set_lamp(false)
		Input.action_press("move_forward"); await frames(90); await T.shot(OUT % "scooter_run", 2)
		p._pitch = -0.75; await frames(20); await T.shot(OUT % "scooter_down", 2)
		p._pitch = -0.12; await frames(30)
		var cam := Camera3D.new(); add_child(cam); cam.fov = 60.0                # someone watching from the side
		cam.global_position = p.global_position + p.global_basis * Vector3(2.4, 0.9, 1.6); cam.look_at(p.global_position + p.global_basis * Vector3(0, 0.3, 0.8)); cam.make_current()
		await frames(2); cam.global_position = p.global_position + p.global_basis * Vector3(2.4, 0.9, 1.6); cam.look_at(p.global_position + p.global_basis * Vector3(0, 0.3, 0.8))
		await T.shot(OUT % "scooter_side", 1); p.camera.make_current(); cam.queue_free()
		Input.action_release("move_forward"); await frames(10)
	if only == "" or only.contains("weld"):
		var k := Structure.face_key(Vector3i(1, 1, 0), Vector3i(0, 0, 1))            # living cell, south wall
		b.panels[k].hp = 0.35; b.damage_panel(k, 0.0)
		var wall := b.to_world(Structure.face_center(k))
		p.teleport(wall + Vector3(0.4, -0.6, 1.6)); p.suit.helmet = true; await frames(10); face(wall + Vector3(0.2, -0.3, 0)); await take("welder")
		Input.action_press("primary"); await frames(30); await T.shot(OUT % "weld_outside", 2); Input.action_release("primary"); await frames(10)
		b.panels[k].hp = 0.35; b.damage_panel(k, 0.0)
		p.teleport(b.to_world(Vector3(3.75, Defs.CELL + 0.1, 1.0))); await frames(10); face(wall + Vector3(-0.3, 0.2, 0)); await take("welder")
		Input.action_press("primary"); await frames(30); await T.shot(OUT % "weld_inside", 2); await frames(150); await T.shot(OUT % "weld_inside_long", 2); Input.action_release("primary")
	g.queue_free(); Game.player = null
