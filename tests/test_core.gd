extends Node
var T
func box(s: Structure, a: Vector3i, size: Vector3i, floor_type := "hull") -> void:
	for x in size.x: for y in size.y: for z in size.z:
		var c := a + Vector3i(x, y, z)
		for d in Structure.DIRS:
			var q := c + d - a
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z:
				s.set_panel(Structure.face_key(c, d), floor_type if d.y < 0 and x == 0 and z == 0 else "hull")
func run() -> void:
	T.near(GasMix.air(101.325, 15.0).pressure(15.0), 101.325, 0.01, "gas law")
	# sealed box starts full of sea water
	Sim.reset(Vector3(0, -40, 0)); var s := Sim.base
	box(s, Vector3i.ZERO, Vector3i(2, 1, 2))
	Sim.step(); var c: Compartment = s.compartments[0]
	T.check(s.compartments.size() == 1 and c.cells.size() == 4, "one 4-cell room")
	T.check(c.flooded(), "new room is flooded"); T.near(c.pressure(), Ocean.pressure(-38.75), 30.0, "flooded pressure")
	# pump it dry with air at 1 atm: holds, no leaks
	c.water = 0.0; c.mix = GasMix.air(Defs.ATM, c.volume, 291.0); c.temp = 291.0
	for i in 600: Sim.step()
	T.near(c.pressure(), 101.0, 6.0, "dry room holds 1 atm"); T.check(s.panels.values().all(func(p): return p.hp == 1.0), "steel holds at 40 m")
	T.check(absf(c.temp - Ocean.temperature(-38.75)) < absf(291.0 - Ocean.temperature(-38.75)), "room drifts to sea temperature"); print("  temp after 60 s ", Defs.k_to_c(c.temp))
	# moon pool: at 1 atm it floods until the air is compressed to sea pressure
	Sim.reset(Vector3(0, -40, 0)); s = Sim.base
	box(s, Vector3i.ZERO, Vector3i(2, 1, 1), "moonpool"); Sim.step(); c = s.compartments[0]
	c.water = 0.0; c.mix = GasMix.air(Defs.ATM, c.volume)
	for i in 900: Sim.step()
	print("  moonpool at 1 atm: level %.2f p %.1f sea %.1f" % [c.level(), c.pressure(), Ocean.pressure(-40.0 + c.level())])
	T.near(c.pressure(), Ocean.pressure(-40.0 + c.level()), 6.0, "moon pool balances")
	T.check(c.level() > 1.5, "room at 1 atm mostly floods")
	# at ambient pressure the pool stays put; excess bubbles away
	c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(-40.0) + 60.0, c.volume)
	for i in 600: Sim.step()
	print("  moonpool at ambient: level %.3f p %.1f sea %.1f" % [c.level(), c.pressure(), Ocean.pressure(-40.0)])
	T.check(c.level() < 0.2, "ambient pressure holds the pool"); T.near(c.pressure(), Ocean.pressure(-40.0), 4.0, "excess vents")
	# overload: one-atmosphere steel box at 90 m must fail and flood
	Sim.reset(Vector3(0, -90, 0)); s = Sim.base; box(s, Vector3i.ZERO, Vector3i(1, 1, 1)); Sim.step(); c = s.compartments[0]
	c.water = 0.0; c.mix = GasMix.air(Defs.ATM, c.volume)
	var t := 0.0
	while t < 120.0 and c.water < c.volume * 0.5: Sim.step(); t += 0.1
	print("  90 m steel box half flooded after %.0f s" % t); T.check(t < 119.0 and t > 5.0, "over-depth hull fails, but not instantly")
	# two rooms with a door: opening it equalises gas and moves water
	Sim.reset(Vector3(0, -40, 0)); s = Sim.base; box(s, Vector3i.ZERO, Vector3i(2, 1, 1))
	var dk := Structure.face_key(Vector3i.ZERO, Vector3i(1, 0, 0)); s.set_panel(dk, "door"); Sim.step()
	T.check(s.compartments.size() == 2, "door splits the room")
	var a := s.comp_at_local(Vector3(1, 1, 1)); var b := s.comp_at_local(Vector3(3.5, 1, 1))
	a.water = 5.0; a.mix = GasMix.air(200.0, a.gas_volume()); b.water = 0.0; b.mix = GasMix.at_pressure([0, 1], 80.0, b.volume)
	var before := a.mix.total() + b.mix.total(); var w0 := a.water + b.water
	s.set_open(dk, true)
	for i in 600: Sim.step()
	T.near(a.pressure(), b.pressure(), 0.5, "door equalises"); T.near(a.mix.total() + b.mix.total(), before, before * 0.001, "moles conserved")
	T.near(a.water + b.water, w0, 0.01, "water conserved"); T.near(a.water, b.water, 0.3, "water levels out"); T.near(a.mix.fraction(0), b.mix.fraction(0), 0.02, "air mixes")
	# save round trip
	var d := Sim.to_data(); Sim.from_data(bytes_to_var(var_to_bytes(d)))
	T.near(Sim.base.comp_at_local(Vector3(1, 1, 1)).water, a.water if a else 0.0, 0.05, "save keeps water")
	var us := Time.get_ticks_usec()
	Sim.reset(Vector3(0, -40, 0)); box(Sim.base, Vector3i.ZERO, Vector3i(8, 2, 8)); Sim.step(); us = Time.get_ticks_usec()
	for i in 100: Sim.step()
	print("  step cost, %d panels: %.2f ms" % [Sim.base.panels.size(), (Time.get_ticks_usec() - us) / 100000.0])
