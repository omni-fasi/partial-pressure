extends Node
## Air pockets (sim/air_pocket.gd) and blueprints (Game.knows / learn).
var T
func run() -> void:
	Sim.reset(Vector3(0, -30, 0)); Game.creative = false; Game.known = {}
	var p := AirPocket.make(Vector3(40, 0, 40), 2.0, -50.0, 1.5, [0.21, 0.79, 0, 0, 0], 0.8)
	Sim.add_pocket(p)
	T.near(p.surface_y(), -50.0 - 1.5 * 0.8, 0.05, "pocket fills 80 % of its lip")
	var air := Sim.sample(Vector3(40, -50.3, 40)); var water := Sim.sample(Vector3(40, -52.5, 40)); var out := Sim.sample(Vector3(50, -50.3, 40))
	T.check(not air.wet and air.comp == p and air.structure == null, "head in the dome is dry and the medium names the pocket")
	T.near(air.partial(Defs.Gas.O2), 0.21 * Ocean.pressure(p.surface_y()), 1.0, "O2 partial pressure is ambient at the waterline")
	T.check(water.wet and water.comp == p and absf(water.surface_y - p.surface_y()) < 0.01, "below the waterline is wet with the pocket's surface above")
	T.check(out.wet and out.comp == null, "beside the dome is open sea")
	var n0 := p.mix.total(); p.add_gas(GasMix.air(Ocean.pressure(-50), 8.0)); for i in 50: Sim.step(0.1)
	T.check(p.mix.total() < n0 + GasMix.air(Ocean.pressure(-50), 8.0).total() * 0.7, "too much gas spills under the lip")
	T.check(p.surface_y() >= -50.0 - 1.5 - 0.01, "the waterline never drops below the lip")
	p.mix.n[Defs.Gas.CO2] = 5.0; for i in 600: Sim.step(0.1)
	T.check(p.mix.n[Defs.Gas.CO2] < 5.0 * 0.95 and p.mix.n[Defs.Gas.CO2] > 1.0, "CO2 slowly dissolves into the sea")
	var d := p.to_data(); var q := AirPocket.make(Vector3(40, 0, 40), 2.0, -50.0, 1.5, [1, 0, 0, 0, 0], 0.1); q.from_data(d)
	T.near(q.surface_y(), p.surface_y(), 0.01, "pocket survives a save")
	Sim.remove_pocket(p); T.check(Sim.sample(Vector3(40, -50.3, 40)).comp == null, "removed pocket is gone")
	# blueprints
	Registry.items["_bp_test"] = {"id": "_bp_test", "name": "Test", "blueprint": "bp_test"}
	Registry.recipes["_bp_test_r"] = {"id": "_bp_test_r", "at": "fabricator", "in": {}, "out": {"_bp_test": 1}}
	T.check(not Game.knows("_bp_test") and not Game.knows("_bp_test_r"), "locked item and its recipe are unknown")
	T.check(Game.knows("steel_plate"), "ordinary items are known")
	var heard := []; var f := func(bp: String, from: String) -> void: heard.append([bp, from])
	Events.learned.connect(f)
	T.check(Game.learn("bp_test", "test") and not Game.learn("bp_test"), "learn once")
	T.check(Game.knows("_bp_test") and Game.knows("_bp_test_r") and heard.size() == 1, "learned unlocks item and recipe and tells everyone")
	Events.learned.disconnect(f); Registry.items.erase("_bp_test"); Registry.recipes.erase("_bp_test_r"); Game.known = {}
