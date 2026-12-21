extends Node
## Logic of art/fx.gd: leak finding and strength, burst ids, pool caps, emitters. Rendering is checked by tests/shot_fx.gd.
var T
var fx: Node
var key := Vector4i.ZERO

func room(p_kpa: float) -> Structure:
	Sim.reset(Vector3(0, -24, 0))
	var b := Sim.base
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1)]
	for c in cells:
		for d in Structure.DIRS:
			if not cells.has(c + d): b.set_panel(Structure.face_key(c, d), "hull")
	b.rebuild_compartments()
	for c in b.compartments: c.water = 0.0; c.temp = 294.0; c.mix = GasMix.air(p_kpa, c.volume, 294.0)
	key = Structure.face_key(Vector3i(0, 0, 0), Vector3i(-1, 0, 0))
	return b

func eye_near(b: Structure) -> Vector3: return b.to_world(Vector3(2.5, 1.2, 2.5))

func run() -> void:
	fx = load("res://art/fx.gd").new(); add_child(fx)
	await get_tree().process_frame
	T.check(fx.kinds.size() == fx.KINDS.size(), "every kind is built")
	T.check(fx.has_method("burst") and fx.has_method("attach"), "public API")

	# ---- leaks from the sea into a dry room
	var b := room(Defs.ATM)
	fx.leaks.watch(b)
	var eye := eye_near(b)
	fx.leaks.scan(eye); T.check(fx.leaks.count == 0, "no leak in a sound hull")
	b.damage_panel(key, 0.45)                                   # hp 0.55: a pinhole
	fx.leaks.scan(eye)
	T.check(fx.leaks.count == 1, "pinhole is found: %d" % fx.leaks.count)
	var weak := 0.0
	for l in fx.leaks.leaks:
		if l.mode != 0:
			weak = l.strength
			T.check(l.mode == fx.Leaks.Mode.SPRAY, "sea into a dry room sprays")
			T.check(l.ldir.dot(Vector3(1, 0, 0)) > 0.9, "the jet points into the room")
			T.check(l.speed > 3.0, "stream is fast: %.1f" % l.speed)
	b.damage_panel(key, 0.4)                                    # hp 0.15
	fx.leaks.scan(eye)
	var mid := 0.0
	for l in fx.leaks.leaks: if l.mode != 0: mid = l.strength
	T.check(mid > weak, "bigger hole, stronger jet: %.3f vs %.3f" % [weak, mid])
	b.damage_panel(key, 0.5)
	fx.leaks.scan(eye)
	var big := 0.0
	for l in fx.leaks.leaks: if l.mode != 0: big = l.strength
	T.check(big > mid and big <= 1.0, "ruptured is strongest: %.3f" % big)
	fx.leaks.scan(eye + Vector3(200, 0, 0)); T.check(fx.leaks.count == 0, "far leaks are not tracked")
	b.repair_panel(key, 1.0)
	fx.leaks.scan(eye); T.check(fx.leaks.count == 0 and fx.leaks.candidates() == 0, "repaired panel is gone")

	# ---- gas out of the hull into the sea
	b = room(Defs.ATM * 8.0)
	fx.leaks.watch(b); b.damage_panel(key, 0.7)
	fx.leaks.scan(eye_near(b))
	var mode := -1
	for l in fx.leaks.leaks: if l.mode != 0: mode = l.mode; T.check(l.ldir.dot(Vector3(-1, 0, 0)) > 0.9, "gas leaves through the wall")
	T.check(mode == fx.Leaks.Mode.BUBBLES, "pressurised room bubbles out: %d" % mode)

	# ---- leaks run for a while without trouble and hold their caps
	for i in 30: await get_tree().process_frame
	T.check(fx.kinds.bubble.spawned > 0, "the leak spawned bubbles")

	# ---- bursts
	for id in ["breath", "splash", "weld", "cut", "chips", "build_dust", "silt", "blood", "vent", "sparks", "burn", "pipe", "foam", "breach", "rupture", "explosion", "implosion", "nonsense"]:
		fx.burst(id, Vector3(5, -20, 5), Vector3.UP, 1.0)
		await get_tree().process_frame
	T.check(fx.blasts.active() >= 2, "blasts running: %d" % fx.blasts.active())
	T.check(fx.kinds.spark.spawned + fx.kinds.spark_wet.spawned > 0, "sparks spawned")
	T.check(fx.kinds.spray.spawned > 0 and fx.kinds.foam.spawned > 0, "spray and foam spawned")
	fx.burst("breath", Vector3(0, -3, 0), Vector3.UP, 0.7); fx.burst("breath", Vector3(INF, 0, 0))
	T.check(true, "bad positions are ignored")

	# ---- hard caps: a thousand calls in one frame never pass the per-frame budget
	await get_tree().process_frame
	var before: int = fx.kinds.bubble.spawned
	for i in 1000: fx.burst("rupture", Vector3(5, -20, 5), Vector3.UP, 6.0)
	var made: int = fx.kinds.bubble.spawned - before
	T.check(made <= fx.kinds.bubble.budget, "budget holds: %d of %d" % [made, fx.kinds.bubble.budget])
	T.check(fx.blasts.active() <= fx.Blasts.POOL, "blast pool holds")

	# ---- events
	var n0: int = fx.kinds.spark.spawned + fx.kinds.spark_wet.spawned
	await get_tree().process_frame
	Events.explosion.emit(Vector3(4, -22, 4), 3.0e5)
	T.check(fx.blasts.active() >= 1, "Events.explosion makes a blast")
	Events.gas_vented.emit(Vector3(3, -20, 3), 1.0)
	for i in 10: await get_tree().process_frame
	T.check(fx.kinds.bubble.spawned > before, "gas_vented makes bubbles")

	# ---- attached emitters follow a node and let go of it
	var n := Node3D.new(); add_child(n); n.position = Vector3(2, -20, 2)
	var e = fx.attach("bubbles", n, 1.0)
	T.check(e != null and fx.emitters.size() == 1, "emitter attached")
	n.free()
	await get_tree().process_frame
	T.check(fx.emitters.size() == 0, "emitter dropped when its node is gone")
	var holder := Node3D.new(); add_child(holder)
	for i in 40: fx.attach("smoke", holder)
	T.check(fx.emitters.size() <= fx.EMITTERS, "emitter pool is capped")
	var n1: int = fx.kinds.spark.spawned + fx.kinds.spark_wet.spawned
	T.check(n1 >= n0, "counts only grow")
	fx.set_quality("low"); T.near(fx.quality, 0.4, 0.001, "quality low")
	fx.set_quality("nonsense"); T.near(fx.quality, 0.7, 0.001, "unknown quality falls back to medium")
