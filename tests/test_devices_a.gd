extends Node
## Every power, industry and control model against its real machine: builds, stays in its box, survives every state.
var T
const IDS := ["battery_small", "battery_bank", "crank", "turbine_small", "turbine_large", "solar_mat", "thermo_vent", "fuel_cell", "reactor", "transformer", "breaker", "fabricator", "fabricator_mk2", "smelter", "chem_bench", "auto_miner",
	"wall_monitor", "alarm", "door_actuator", "airlock_panel", "logic_chip", "console", "sonar_station", "light_wall", "light_ceiling", "light_flood"]

func run() -> void:
	Sim.reset(Vector3(0, -40, 0)); var s := Sim.base
	for x in 4: for y in 2: for z in 3:                       # one big room to stand in
		for d in Structure.DIRS:
			var q := Vector3i(x, y, z) + d
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x > 3 or q.y > 1 or q.z > 2: s.set_panel(Structure.face_key(Vector3i(x, y, z), d), "hull_syn")
	s.rebuild_compartments(); var room: Compartment = s.cell_comp.get(Vector3i.ZERO)
	T.check(room != null, "a room to test in")
	if room: room.water = 0.0; room.temp = 293.0; room.mix = GasMix.air(101.3, room.volume, 293.0)
	var worst := 0.0
	for id: String in IDS:
		var def := Registry.device(id); var size: Vector3 = def.size; var d := s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(5, 0.05, 3.7)))
		var ghost := Visuals.create(id); T.check(ghost.get_script().resource_path.ends_with("/%s.gd" % id), id + " has its own model"); ghost.free()
		var v := Visuals.create(id, d); add_child(v)
		var box := _bounds(v); var lo := Vector3(-size.x * 0.5, 0, -size.z * 0.5)
		match def.mount:
			"wall": lo = Vector3(-size.x * 0.5, -size.y * 0.5, 0)
			"ceiling": lo = Vector3(-size.x * 0.5, -size.y, -size.z * 0.5)
		var out := maxf(maxf(lo.x - box.position.x, box.end.x - lo.x - size.x), maxf(maxf(lo.y - box.position.y, box.end.y - lo.y - size.y), maxf(lo.z - box.position.z, box.end.z - lo.z - size.z)))
		T.check(out < 0.045, "%s stays in its box (%.3f out)" % [id, out])
		for state in 6:
			d.on = state != 1; d.hp = 0.0 if state == 2 else 1.0; d.powered = [1.0, 0.0, 0.0, 0.0, 0.5, 1.0][state]; d.active = state in [0, 4, 5]; d.status = ["", "Switched off", "Broken. Weld it.", "No power", "Low power", "Nothing queued"][state]
			for i in 8: v.refresh(0.11)
		for i in 5: Sim.step(); v.refresh(0.1)
		var t := Time.get_ticks_usec(); for i in 200: v.refresh(1.0 / 60.0)
		var us := (Time.get_ticks_usec() - t) / 200.0; worst = maxf(worst, us); T.check(us < 400.0, "%s refresh costs %.0f us" % [id, us]); print("  %-16s refresh %.0f us" % [id, us])
		s.remove_device(d.uid); v.refresh(0.3); v.free()
	var gauge := Node3D.new(); add_child(gauge); var g := DevDial.make(gauge, 0.05, Vector3.ZERO); g.show_kpa(342.0); T.near(g.value * 5.0 * g._times, 3.42, 0.001, "gauge reads 3.42 bar"); g.show_kpa(9100.0); T.near(g.value * 5.0 * g._times, 91.0, 0.01, "gauge reads 91 bar"); gauge.free()
	# a lamp nobody stands next to still goes dark when the power fails
	var l := s.add_device("light_wall", Transform3D(Basis.IDENTITY, Vector3(5, 1.5, 0.1))); var lv := Visuals.create("light_wall", l) as LampVisual; add_child(lv); l.powered = 1.0; l.active = true
	for i in 20: lv.refresh(0.1)
	T.check(lv.lights[0].light_energy > 1.0, "a powered lamp is lit"); l.powered = 0.0; l.active = false; await get_tree().create_timer(2.2).timeout; T.check(not lv.lights[0].visible, "a far lamp goes dark by itself")
	s.remove_device(l.uid); lv.free()
	# the scope must show terrain: some ground answers, some lies in shadow
	var so := s.add_device("sonar_station", Transform3D.IDENTITY); var sv := Visuals.create("sonar_station", so); add_child(sv); var hot := 0; var dark := 0; var all := 0
	for b in DevScope.BEARINGS: sv.call("_echo", b)
	var map: Image = sv.get("scope")._img
	for b in DevScope.BEARINGS: for r in DevScope.RANGES: var e := map.get_pixel(r, b).r; all += 1; hot += int(e > 0.35); dark += int(e < 0.04)
	print("  scope: strong %.0f%%  dark %.0f%%" % [100.0 * hot / all, 100.0 * dark / all]); T.check(hot > all / 20 and dark > all / 20, "the sonar scope shows terrain")
	s.remove_device(so.uid); sv.free()
	DevKit._meshes.clear(); DevKit.prewarm(["light_ceiling", "crank"]); T.check(DevKit._meshes.has("light_ceiling") and DevKit._meshes.has("crank") and not DevKit._meshes.has("reactor"), "chosen models can be built ahead of time")
	DevKit.prewarm(); T.check(DevKit._meshes.has("reactor") and DevKit._meshes.has("sonar_station"), "all models can be built ahead of time")
	T.check(LampVisual._casting == 0, "no lamp leaks its shadow slot")
	var bare := Device.new(); bare.def = {}; bare.on = true; bare.status = "Nothing queued"; T.check(DevKit.state_of(bare) == DevKit.AMBER, "an idle machine is amber"); bare.status = "No coolant"; T.check(DevKit.state_of(bare) == DevKit.RED, "a stopped machine is red")
	bare.status = ""; bare.active = true; T.check(DevKit.state_of(bare) == DevKit.GREEN, "a working machine is green"); bare.on = false; T.check(DevKit.state_of(bare) == DevKit.OFF, "a switched off machine is dark")

## Mesh bounds, moving parts excluded (their swept volume is checked by eye).
func _bounds(v: Node3D) -> AABB:
	var out := AABB(); var first := true
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() != v: continue
		var b: AABB = m.transform * m.get_aabb(); out = b if first else out.merge(b); first = false
	return out
