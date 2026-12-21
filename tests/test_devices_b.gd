extends Node3D
## The gas, water, living and submarine models against live machines: they build, stay inside their box, and follow the numbers.
const Shot := preload("res://tests/shot_devices_b.gd")
const B := preload("res://art/devices/lib_b.gd")
var T

func run() -> void:
	Sim.reset(Vector3(0, -30, 0)); var s := Sim.base
	for x in 6: for z in 2:                                    # one dry 12-cell room
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, z) + d
			if q.x < 0 or q.x > 5 or q.y != 0 or q.z < 0 or q.z > 1: s.set_panel(Structure.face_key(Vector3i(x, 0, z), d), "hull")
	Sim.step(); var room: Compartment = s.compartments[0]; room.water = 0.0; room.mix = GasMix.air(Defs.ATM, room.volume); room.temp = 291.0
	var worst := 0.0; var views := {}
	for i in Shot.IDS.size():
		var id: String = Shot.IDS[i]
		var code: GDScript = load(Registry.device(id).script) if ResourceLoader.exists(Registry.device(id).script) else null
		if code == null or not code.can_instantiate(): print("  no simulation yet: ", id); continue
		var d := s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(1.0 + 0.4 * (i % 30), 0.6, 1.5 + 2.0 * (i % 2))))
		T.check(d != null, id + " can be placed")
		if d == null: continue
		var t0 := Time.get_ticks_usec(); var v := Visuals.create(id, d); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0); add_child(v); views[id] = v
	for i in 40:
		Sim.step()
		for id in views: views[id].refresh(0.05)
	var us := Time.get_ticks_usec()
	for i in 100: for id in views: views[id].refresh(0.016)
	var each := (Time.get_ticks_usec() - us) / 100.0 / maxi(views.size(), 1)
	print("  %d live models, slowest build %.0f ms, refresh %.1f us each" % [views.size(), worst, each]); T.check(each < 60.0, "refresh is cheap")
	for id: String in Shot.IDS:
		var g := Visuals.create(id); add_child(g); var size: Vector3 = g.def.size; var b := Shot.bounds(g); var c := b.get_center()
		var want := Vector3(0, 0, size.z * 0.5) if g.def.mount == "wall" else Vector3(0, size.y * 0.5, 0)
		T.check(b.size.x <= size.x + 0.08 and b.size.y <= size.y + 0.08 and b.size.z <= size.z + 0.08, "%s fits its box: %.2v in %.2v" % [id, b.size, size])
		T.check((c - want).length() < size.length() * 0.09 + 0.03, "%s sits in its box: %.2v, wanted %.2v" % [id, c, want])
		for i in 5: g.refresh(0.1)
		g.queue_free()
	# numbers reach the models
	if views.has("tank_gas"):
		var d: Device = views.tank_gas.device; var n := d.net(0); n.mix = GasMix.at_pressure([0, 0, 0, 1], 10000.0, n.volume)
		for i in 30: views.tank_gas.refresh(0.1)
		T.near(views.tank_gas._needle.value, sqrt(0.5), 0.05, "tank gauge reads the tank"); T.check(views.tank_gas._gas == Defs.Gas.HE, "tank band shows helium")
	if views.has("tank_water"):
		var n: Net = views.tank_water.device.net(0); n.water = n.volume * 0.25
		for i in 60: views.tank_water.refresh(0.1)
		T.near(views.tank_water._level.level, 0.25, 0.02, "level glass reads the tank")
	if views.has("gas_valve"):
		views.gas_valve.device.on = false; for i in 30: views.gas_valve.refresh(0.1)
		T.near(views.gas_valve._lever.rotation.z, PI * 0.5, 0.05, "shut valve lies across the pipe")
	if views.has("locker_large"):
		var inv: Inventory = views.locker_large.device.inventory(); T.check(views.locker_large._shown == 0, "empty rack is empty")
		inv.add("steel_plate", 50 * 40); T.check(views.locker_large._shown == 6, "rack fills up, %d" % views.locker_large._shown)
	if views.has("scrubber_lime"):
		var d: Device = views.scrubber_lime.device; d.state["loaded"] = true; d.state["used"] = 45.0; for i in 60: views.scrubber_lime.refresh(0.1)
		T.near(views.scrubber_lime._lime.level, 0.5, 0.05, "lime window shows half a cartridge")
	if views.has("thruster"):
		var d: Device = views.thruster.device; d.state["throttle"] = 1.0; d.powered = 1.0; for i in 30: views.thruster.refresh(0.1)
		T.check(views.thruster._prop.w > 20.0, "propeller turns with the throttle")
	for v in views.values(): v.queue_free()
	for kind in ["item", "device", "panel", "line"]:
		for id in {"item": Registry.items, "device": Registry.devices, "panel": Registry.panels, "line": Line.TIERS}[kind]:
			T.check(Icons.has_icon(kind, id), "icon for %s %s" % [kind, id]); T.check(Icons.get_icon(kind, id) != null, "a picture always comes back")
	T.check(Icons.get_icon("item", "no_such_thing").get_width() == 128, "unknown things get a plain tile")
