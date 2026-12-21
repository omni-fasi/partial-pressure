extends Node3D
## Pictures of art/fx.gd in the real game scene: breath, vents, leak jets in and out, rupture, blast, sparks, silt. Usage: tools/gd shot tests/shot_fx.gd
## SHOTS="spray,blast" renders only some of them.
var T
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/fx/"
var p: Player
var fx: Node
var b: Structure
var light: OmniLight3D
const WALL := Vector4i(0, 0, 0, 0)

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func shot(id: String) -> void: await T.shot(OUT + id + ".png", 1)

func build_room(kpa: float) -> void:
	var o := Vector3(40, WorldGen.height(40, 0) + 1.0, 0)
	Sim.reset(o); b = Sim.base
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1)]
	for c in cells:
		for d in Structure.DIRS:
			if not cells.has(c + d): b.set_panel(Structure.face_key(c, d), "window" if d == Vector3i(0, 0, 1) and c.x == 1 else "hull")
	b.rebuild_compartments()
	for c in b.compartments: c.water = 0.0; c.temp = 294.0; c.mix = GasMix.at_pressure([0.19, 0.78, 0.0, 0.03, 0.0], kpa, c.volume, 294.0)
	if light: light.queue_free()
	light = OmniLight3D.new(); light.light_color = Color(1.0, 0.84, 0.64); light.omni_range = 9.0; light.light_energy = 2.4; light.shadow_enabled = true; add_child(light)
	light.global_position = b.to_world(Vector3(2.5, 2.1, 2.5))

func stand(local: Vector3, yaw: float, pitch: float) -> void:
	p.teleport(b.to_world(local)); p.rotation.y = yaw; p._pitch = pitch

func wall_key() -> Vector4i: return Structure.face_key(Vector3i(0, 0, 0), Vector3i(-1, 0, 0))
func wall_pos() -> Vector3: return b.to_world(Structure.face_center(wall_key()))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	Game.seed_ = 1337; Game.creative = true
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g); await frames(20)
	p = Game.player; fx = Game.sys("fx")
	if fx == null: print("  no fx system in the game"); return
	var only := OS.get_environment("SHOTS")
	build_room(Defs.ATM * 1.0); await frames(10)
	Sim.running = false
	var want := func(n: String) -> bool: return only == "" or only.contains(n)

	if want.call("spray"):
		for hp: float in [0.5, 0.25, 0.0]:
			b.panels[wall_key()].hp = 1.0; b.panels[wall_key()].ruptured = false; b.damage_panel(wall_key(), 1.0 - hp)
			if hp == 0.0: b.panels[wall_key()].ruptured = false
			p.set_lamp(false); stand(Vector3(1.6, 0.1, 3.4), 0.64, -0.12); await frames(70)
			await shot("spray_%d" % int(hp * 100))
		stand(Vector3(4.6, 0.1, 3.8), 0.95, -0.1); await frames(30); await shot("spray_wide")
		b.repair_panel(wall_key(), 1.0); b.panels[wall_key()].ruptured = false

	if want.call("out"):
		fx.clear()
		build_room(Defs.ATM * 7.0); await frames(6); Sim.running = false
		b.damage_panel(wall_key(), 0.8)
		p.set_lamp(true); stand(Vector3(-3.2, 0.2, 3.6), -0.94, 0.12); await frames(90); print("  leaks ", fx.leaks.count, " cand ", fx.leaks.candidates(), " bubbles ", fx.kinds.bubble.spawned, " eye ", fx.get("_eye"), " panel ", b.panels[wall_key()].hp); await shot("leak_out")
		stand(Vector3(-0.9, 0.2, 2.3), -0.76, 0.3); await frames(60); await shot("leak_out_close")
		b.damage_panel(wall_key(), 0.5); stand(Vector3(-3.2, 0.2, 3.6), -0.94, 0.12); await frames(60); await shot("leak_out_big")
		stand(Vector3(-4.5, 0.2, -1.0), -2.2, 0.1); await frames(10); await shot("leak_out_wide")
		build_room(Defs.ATM); await frames(4); Sim.running = false

	if want.call("blast"):
		fx.clear()
		stand(Vector3(4.4, 0.1, 1.2), PI / 2, 0.0); p.set_lamp(false); await frames(20)
		var c := b.to_world(Vector3(1.6, 0.9, 1.4))
		Events.explosion.emit(c, 3.0e5)
		await frames(5); await shot("blast_a"); await frames(10); await shot("blast_b"); await frames(26); await shot("blast_c")

	if want.call("weld"):
		fx.clear()
		stand(Vector3(3.0, 0.1, 1.25), PI / 2, -0.05); await frames(30)
		var q := wall_pos() + Vector3(0, -0.2, 0.1)
		for i in 14: fx.burst("weld", q, Vector3(1, 0, 0), 1.0); await frames(3)
		await shot("weld_dry")
		fx.burst("cut", q, Vector3(1, 0, 0), 1.0); await frames(2); await shot("cut_dry")
		p.set_lamp(true); p.teleport(Vector3(12, -20.5, 14)); p.rotation.y = 0.4; p._pitch = -0.1; await frames(20)
		var w := p.eye_pos() + p.camera.global_basis * Vector3(0.1, -0.1, -1.0)
		for i in 14: fx.burst("weld", w, -p.camera.global_basis.z, 1.0); await frames(3)
		await shot("weld_wet")
		for i in 10: fx.burst("chips", w, Vector3.UP, 1.0); await frames(4)
		await shot("chips_wet")

	if want.call("sea"):
		fx.clear()
		p.set_lamp(true); p.teleport(Vector3(14, -21.0, 12)); p.rotation.y = 0.6; p._pitch = 0.1; await frames(20)
		var fwd := -p.camera.global_basis.z
		var anchor := Node3D.new(); add_child(anchor); anchor.global_position = p.eye_pos() + fwd * 3.5 + Vector3(0.4, -1.8, 0)
		var em = fx.attach("bubbles", anchor, 3.0)
		for i in 18:
			fx.burst("breath", p.eye_pos() + fwd * 0.2 + Vector3(0, -0.1, 0), Vector3.UP, 0.8)
			Events.gas_vented.emit(anchor.global_position + Vector3(-1.0, 0, 0.5), 2.0)
			await frames(8)
		await shot("bubbles")
		fx.detach(anchor)
		fx.burst("implosion", p.eye_pos() + fwd * 5.0 + Vector3(0, -0.5, 0), Vector3.UP, 1.0); await frames(8); await shot("implosion_a"); await frames(22); await shot("implosion_b")
		var kick := p.eye_pos() + fwd * 3.0
		for i in 6: fx.burst("silt", Vector3(kick.x, WorldGen.height(kick.x, kick.z) + 0.1, kick.z), Vector3.UP, 1.5); await frames(5)
		await shot("silt")
		fx.burst("splash", Vector3(p.global_position.x + 1.0, 0.0, p.global_position.z), Vector3.UP, 2.0); await frames(20); await shot("splash")
		anchor.queue_free()
	g.queue_free(); Game.player = null
