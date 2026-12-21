extends Node3D
## The titanium door and hatch, inside and out, shut and open, next to the steel ones. PPSHOT=name,name renders only those.
var T
var cam: Camera3D
var s: Structure
var out := "/tmp/claude-1000/s/906258323848/scratchpad/build/"
const V := preload("res://build/structure_view.gd")

func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func lamp(at: Vector3, e := 1.5) -> void:
	var l := OmniLight3D.new(); l.position = s.to_world(at); l.light_color = Color(1.0, 0.86, 0.66); l.light_energy = e; l.omni_range = 6.0; l.shadow_enabled = true; l.shadow_bias = 0.05; add_child(l)
func look(from: Vector3, to: Vector3, fov := 74.0) -> void:
	cam.position = s.to_world(from); cam.look_at(s.to_world(to)); cam.fov = fov

func run() -> void:
	Game.world = self; WorldGen.setup(1337)
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; s.xform.origin.y += 1.4
	cam = Camera3D.new(); cam.near = 0.04; cam.far = 600; add_child(cam); cam.make_current()
	var env: Node = load("res://world/sea_env.gd").new(); Game.env = env; add_child(env)
	var ter: Node = load("res://world/terrain.gd").new(); add_child(ter)
	var man: Node = load("res://build/structure_manager.gd").new(); add_child(man)
	for x in 3:
		var c := Vector3i(x, 0, 0)
		for d in Structure.DIRS:
			if d.x != 0 and x + d.x >= 0 and x + d.x < 3: continue
			s.set_panel(face(c, d), "hull_ti" if x < 2 else "hull")
	s.set_panel(face(Vector3i(0, 0, 0), Vector3i(1, 0, 0)), "door_ti")
	s.set_panel(face(Vector3i(1, 0, 0), Vector3i(1, 0, 0)), "door")
	s.set_panel(face(Vector3i(0, 0, 0), Vector3i(-1, 0, 0)), "door_ti")
	s.set_panel(face(Vector3i(1, 0, 0), Vector3i(0, 1, 0)), "hatch_ti")
	s.set_panel(face(Vector3i(2, 0, 0), Vector3i(0, 1, 0)), "hatch")
	s.set_panel(face(Vector3i(2, 0, 0), Vector3i(0, 0, 1)), "window")
	s.rebuild_compartments()
	for c in s.compartments: c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(s.xform.origin.y), c.volume); c.temp = 293.0
	man.start(true); env.start(true); ter.start(true)
	for p in [Vector3(1.25, 2.1, 1.25), Vector3(3.75, 2.1, 1.25), Vector3(6.25, 2.1, 1.25)]: lamp(p)
	var only := OS.get_environment("PPSHOT").split(",", false)
	var shots := {                                    # rooms first, while the faceplate is dry
		"ti_in": [Vector3(4.6, 1.55, 0.6), Vector3(2.5, 1.1, 1.25)], "ti_hatch_in": [Vector3(2.6, 0.9, 0.5), Vector3(3.75, 2.5, 1.25)],
		"ti_out": [Vector3(-3.6, 1.6, 3.4), Vector3(0.0, 1.1, 1.25)], "ti_hatch_top": [Vector3(2.0, 5.4, 3.2), Vector3(3.75, 2.5, 1.25)],
		"ti_side": [Vector3(4.0, 2.2, 7.0), Vector3(3.75, 1.2, 1.25)],
	}
	look(Vector3(4.6, 1.55, 0.6), Vector3(2.5, 1.1, 1.25))
	for i in 160: await get_tree().process_frame
	for id in shots:
		if only.size() > 0 and not id in only: continue
		look(shots[id][0], shots[id][1]); await T.shot(out + id + ".png", 20)
	if only.is_empty() or "ti_open" in only:
		s.set_open(face(Vector3i(0, 0, 0), Vector3i(1, 0, 0)), true); s.set_open(face(Vector3i(1, 0, 0), Vector3i(0, 1, 0)), true)
		look(Vector3(4.6, 1.55, 0.6), Vector3(2.5, 1.1, 1.25))
		for i in 170: await get_tree().process_frame
		await T.shot(out + "ti_open.png", 10)
	var v: StructureView = s.body
	T.check(v._doors.size() == 5, "every door and hatch moves: %d" % v._doors.size())
	Game.world = null
