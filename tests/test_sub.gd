extends Node3D
## Submarines without a renderer: buoyancy, ballast, driving, collisions, docking, the drydock, the drill, saving.
var T
const Manager := preload("res://vehicles/sub_manager.gd")
const Plans := preload("res://vehicles/templates.gd")
var m: Node3D
var log_ := OS.has_environment("SUB_LOG")

func say(text: String) -> void: if log_: print("    ", text)
## Runs boats and simulation together, as the game does. each: called every physics tick.
func run_for(seconds: float, each := Callable()) -> void:
	for i in int(roundf(seconds * 10.0)):
		for j in 6:
			if each.is_valid(): each.call()
			m.advance(1.0 / 60.0)
		Sim.step(0.1)
func fresh(origin := Vector3(0, -24, 0)) -> void:
	Sim.reset(origin); m.start(true)
## Open water of at least this depth, near the start.
func deep(depth: float) -> Vector3:
	for r in range(0, 1400, 20): for a in 16:
		var p := Vector2.from_angle(TAU * a / 16.0) * r
		if WorldGen.height(p.x, p.y) < -depth and WorldGen.height(p.x + 40, p.y) < -depth and WorldGen.height(p.x, p.y + 40) < -depth: return Vector3(p.x, 0, p.y)
	return Vector3.INF
func boat(id: String, at: Vector3, yaw := 0.0) -> SubBody:
	var s := Sim.add_structure("sub", id, Transform3D(Basis(Vector3.UP, yaw), at)); Plans.build(s, id)
	var b := SubBody.of(s); b.survey(); b.launch(); Sim.step(0.1); return b
func dev(b: SubBody, id: String) -> Device:
	for d: Device in b.structure.devices.values(): if d.def_id == id: return d
	return null
func tilt_of(b: SubBody) -> float: return rad_to_deg(b.structure.xform.basis.y.angle_to(Vector3.UP))

func run() -> void:
	Game.seed_ = 1337; WorldGen.setup(1337); Sim.running = false; Game.creative = false; Sim.reset(Vector3(0, -24, 0))
	m = Manager.new(); m.set_physics_process(false); add_child(m); m.set_physics_process(false)
	var t0 := 0
	templates(); floating(); driving(); ballast(); flooding(); bumping(); docking(); drydock(); drilling(); saving()
	fresh(); var fast := boat("HERRING", deep(110.0) + Vector3(0, -40, 0)); t0 = Time.get_ticks_usec()
	for i in 600: m.advance(1.0 / 60.0)
	say("one HERRING costs %.0f us per physics tick" % ((Time.get_ticks_usec() - t0) / 600.0)); t0 = Time.get_ticks_usec()
	for i in 100: fast.sim_step(0.1)
	say("and %.0f us per simulation step" % ((Time.get_ticks_usec() - t0) / 100.0))
	Sim.reset(Vector3.ZERO); m.queue_free()

func templates() -> void:
	fresh()
	for id: String in Plans.NAMES:
		var s := Sim.add_structure("sub", id, Transform3D(Basis.IDENTITY, Vector3(0, -30, 0))); var t0 := Time.get_ticks_msec(); Plans.build(s, id); var ms := Time.get_ticks_msec() - t0
		var b := SubBody.of(s); b.clamped = true; Sim.step(0.1); Sim.step(0.1); b.sim_step(0.1)
		var cost: Dictionary = Plans.cost(id); say("%s cost %s, lead %.1f t, mass %.1f t, %d parts, built in %d ms" % [id, cost, b.lead / 1000.0, b.mass / 1000.0, Plans.plan(id).parts.size(), ms])
		T.check(b.lead > 0.0, "%s can float: lead %.0f" % [id, b.lead]); T.check(s.compartments.size() == (1 if id == "MINNOW" else 2), "%s rooms %d" % [id, s.compartments.size()])
		for e: Dictionary in b.launch_check(): T.check(e.ok, "%s check %s: %s" % [id, e.key, e.text])
		for d: Device in s.devices.values():
			var dry_: bool = d.def.get("place", "indoor") == "indoor"
			if d.def.get("place", "indoor") != "any": T.check(dry_ == (d.room() != null), "%s: %s is on the right side of the hull" % [id, d.def_id])
			for i in d.ports().size(): T.check(d.port_type(i) == Defs.NET_DATA or not d.net(i).lines.is_empty(), "%s: %s port %d is joined" % [id, d.def_id, i])
		for l: Line in s.lines.values():
			for i in range(1, l.points.size()):
				for e: Array in preload("res://build/line_art.gd").crossings(s, l.points[i - 1], l.points[i]):
					var p: Panel3 = s.panels[e[1]]; T.check(p.type.begins_with("hull") or preload("res://build/line_art.gd").solid_at(e[1], p, e[0]), "%s: a line runs through a %s" % [id, p.type])
		T.check(b.margin > 30.0, "%s margin %.0f" % [id, b.margin])

func floating() -> void:
	fresh(); var o := deep(110.0); T.check(o != Vector3.INF, "deep water exists")
	for id: String in Plans.NAMES:
		var b := boat(id, o + Vector3(0, -40, 0)); var d0 := b.depth(); run_for(40.0)
		say("%s idle: depth %.2f -> %.2f, tilt %.2f, moved %.1f, speed %.2f" % [id, d0, b.depth(), tilt_of(b), (b.structure.xform.origin - o).length() - 40.0, b.velocity.length()])
		T.near(b.depth(), d0, 0.6, id + " hangs still"); T.check(tilt_of(b) < 2.0, "%s floats level: %.2f" % [id, tilt_of(b)])
		dev(b, "helm").on = false; var y := b.depth(); run_for(40.0); say("%s dead: %.2f -> %.2f" % [id, y, b.depth()]); T.near(b.depth(), y, 2.0, id + " hangs without power")
		Sim.remove_structure(b.structure)
	# at the surface it lies awash instead of jumping out
	var b := boat("MINNOW", o + Vector3(0, -8, 0)); b.emergency_blow(); run_for(60.0); say("surface: y %.2f v %.2f tilt %.1f" % [b.structure.xform.origin.y, b.velocity.y, tilt_of(b)])
	T.check(b.structure.xform.origin.y > -3.4 and b.structure.xform.origin.y < 1.0, "blown boat lies at the surface: %.2f" % b.structure.xform.origin.y); T.check(tilt_of(b) < 8.0, "and upright: %.1f" % tilt_of(b))

func driving() -> void:
	var o := deep(110.0)
	for id: String in Plans.NAMES:
		fresh(); var b := boat(id, o + Vector3(0, -45, 0)); var h := dev(b, "helm"); b.pilot = self; var d0 := b.depth()
		var go := func(v: Vector3) -> Callable: return func() -> void: h.control({"move": v}, 1.0 / 60.0)
		run_for(12.0, go.call(Vector3(0, 0, -1))); var v := b.speed; T.check(v > 2.5 and v < 7.0, "%s speed ahead %.2f" % [id, v]); T.near(b.depth(), d0, 1.5, id + " keeps depth under way"); T.check(b.velocity.dot(b.bow()) > 2.0, id + " goes where the bow points")
		run_for(3.0, go.call(Vector3.ZERO)); var turn0 := b.heading(); run_for(5.0, go.call(Vector3(1, 0, 0))); var dh := rad_to_deg(angle_difference(turn0, b.heading())); T.check(dh > 25.0 and dh < 150.0, "%s turns to starboard: %.0f" % [id, dh])
		run_for(4.0, go.call(Vector3.ZERO)); var h1 := b.heading(); run_for(10.0, go.call(Vector3.ZERO)); T.check(absf(rad_to_deg(angle_difference(h1, b.heading()))) < 4.0, "%s holds its heading: %.1f" % [id, rad_to_deg(angle_difference(h1, b.heading()))])
		d0 = b.depth(); var worst := 0.0
		for i in 8: run_for(1.0, go.call(Vector3(0, -1, 0))); worst = maxf(worst, tilt_of(b))
		var down := b.depth() - d0; T.check(down > 4.0, "%s dives on the spot: %.1f m in 8 s" % [id, down]); run_for(8.0, go.call(Vector3.ZERO)); var d1 := b.depth(); run_for(20.0, go.call(Vector3.ZERO)); T.near(b.depth(), d1, 1.2, id + " holds the new depth")
		say("%s v %.2f turn %.0f dive %.1f m, settles %.1f -> %.1f, power %s" % [id, v, dh, down, d1, b.depth(), Fmt.watts(b.energy().flow)])
		for i in 12: run_for(1.0, go.call(Vector3(1.0 if i % 4 < 2 else -1.0, -1.0 if i % 6 < 3 else 1.0, -1))); worst = maxf(worst, tilt_of(b))
		T.check(worst < 20.5, "%s never tips over 20 degrees: %.1f" % [id, worst]); say("worst tilt %.1f" % worst)
		run_for(10.0, go.call(Vector3(0, 0, 1))); T.check(b.speed < -0.8, "%s goes astern %.2f" % [id, b.speed])

func ballast() -> void:
	var o := deep(200.0); T.check(o != Vector3.INF, "water of 200 m exists"); var used := []
	for depth: float in [30.0, 90.0]:
		fresh(); var b := boat("MINNOW", o + Vector3(0, -depth, 0)); b.clamped = true; var t := b.tanks()[0]; var n := t.net(1); t.state.water = 2.5; t.settings.mode = "Blow"; b.tanks()[1].settings.mode = "Shut"
		for v: Device in b.structure.devices.values(): if v.def_id == "room_vent": v.on = false
		var before := n.mix.total(); run_for(20.0); T.check(t.state.water < 0.05, "tank blown at %d m, %.2f m3 left: %s" % [int(depth), t.state.water, t.status]); used.append(before - n.mix.total())
	say("blow cost %s mol" % [used]); T.near(used[1] / used[0], Ocean.pressure(-90.0) / Ocean.pressure(-30.0), 0.35, "blowing costs air in proportion to the sea pressure")
	fresh(); var b := boat("MINNOW", o + Vector3(0, -150, 0)); b.clamped = true; var t := b.tanks()[0]; t.net(1).mix = GasMix.air(900.0, t.net(1).volume); t.settings.mode = "Blow"; run_for(2.0); T.near(t.state.water, 1.05, 0.05, "without air to blow with its own pump lifts, slowly"); T.check(t.status == "Pumping, out of air", "and it says why: " + t.status)
	t.settings.mode = "Flood"; t.state.air = 50.0; run_for(8.0); T.near(t.state.water, 2.5, 0.01, "flood valves fill it"); T.near(t.state.air, 0.0, 0.5, "and the air is gone")

func flooding() -> void:
	var o := deep(110.0); fresh(); var b := boat("MINNOW", o + Vector3(0, -30, 0)); var y := b.structure.xform.origin.y; var k := Vector4i(0, 0, 0, 1)
	k = Structure.face_key(Vector3i(0, 0, 1), Vector3i(1, 0, 0)); b.structure.damage_panel(k, 2.0); run_for(20.0); var c := b.structure.compartments[0]
	say("torn plate: water %.1f m3, sank %.1f m, tilt %.1f, balance %.0f kN" % [c.water, y - b.structure.xform.origin.y, tilt_of(b), b.balance / 1000.0]); T.check(c.water > 4.0, "a torn plate lets water in: %.1f" % c.water)
	run_for(60.0); T.check(b.structure.xform.origin.y < y - 10.0, "a flooded boat sinks: %.1f m" % (y - b.structure.xform.origin.y)); T.check(tilt_of(b) < 20.5, "and does not roll over: %.1f" % tilt_of(b)); T.check(b.flood_kg > 4000.0, "water weighs")
	run_for(60.0); T.check(b.altitude > -0.3 and b.altitude < 1.0, "it comes to rest on the bottom: %.2f" % b.altitude); T.check(b.velocity.length() < 0.4, "and lies still: %.2f" % b.velocity.length())
	# trim: water at the stern lowers the stern
	fresh(); b = boat("HERRING", o + Vector3(0, -30, 0)); dev(b, "helm").on = false; b.tanks().map(func(t: Device) -> void: t.settings.mode = "Shut")
	for t in b.tanks(): t.state.water = 2.5 if t.xform.origin.z > 2.0 else 0.0
	run_for(15.0); say("stern ballast: nose %.1f" % b.trim_angles().x); T.check(b.trim_angles().x > 2.0, "full stern tanks lift the nose: %.1f" % b.trim_angles().x)
	# the moon pool stays dry while diving and does not lose the boat
	fresh(); b = boat("HERRING", o + Vector3(0, -30, 0)); var h := dev(b, "helm"); var wet: Compartment = b.structure.cell_comp[Vector3i(1, 0, 2)]; var most := 0.0
	for i in 30: run_for(1.0, func() -> void: h.control({"move": Vector3(0, -1, 0)}, 0.016)); most = maxf(most, wet.water_depth())
	say("pool: dived to %.1f, water %.2f m deep at worst, now %.2f, room %.0f kPa, air %s" % [b.depth(), most, wet.water_depth(), wet.pressure(), b.air()]); T.check(b.depth() > 55.0 and most < 0.5, "pool guard keeps the wet room dry: %.2f m" % most)
	run_for(10.0); T.check(wet.water_depth() < 0.12, "and settles: %.2f" % wet.water_depth()); T.check(b.air().kpa > 2000.0, "without spending all the air: %.0f" % b.air().kpa)

func bumping() -> void:
	fresh(); var p := Vector3(90, 0, 40); var g := WorldGen.height(p.x, p.z); var b := boat("MINNOW", Vector3(p.x, g + 8.0, p.z)); var h := dev(b, "helm"); b.pilot = self
	var hp := func() -> float: return b.structure.panels.values().map(func(q: Panel3) -> float: return q.hp).min()
	run_for(14.0, func() -> void: h.control({"move": Vector3(0, -1, 0)}, 0.016)); say("set down: altitude %.2f, hull %.2f" % [b.altitude, hp.call()]); T.check(b.altitude > -0.25 and b.altitude < 0.6, "sits on the seabed: %.2f" % b.altitude); T.check(hp.call() > 0.7, "a gentle landing costs little: %.2f" % hp.call())
	b.velocity = Vector3(0, 0, 0); b.structure.xform.origin.y += 6.0; b.velocity = Vector3(0, -5.0, 0); run_for(2.0); say("hard hit: hull %.2f" % hp.call()); T.check(hp.call() < 0.9, "a hard one bends plates: %.2f" % hp.call())

## A base room with a pressure door and a collar on its +X side.
func harbour() -> Device:
	var s := Sim.base
	for d in Structure.DIRS: s.set_panel(Structure.face_key(Vector3i.ZERO, d), "door" if d == Vector3i(1, 0, 0) else "hull")
	s.rebuild_compartments(); var c := s.compartments[0]; c.water = 0.0; c.mix = GasMix.air(Ocean.pressure(s.xform.origin.y), c.volume, 290.0); c.name = "Harbour"
	var col := s.add_device("dock_collar", StructureView.mount(Structure.face_key(Vector3i.ZERO, Vector3i(1, 0, 0)), 1)); var bat := s.add_device("battery_bank", Transform3D(Basis.IDENTITY, Vector3(1.2, 0.07, 0.5))); bat.state.charge = 2.0e7
	s.add_line("power", 1, {"dev": bat.uid, "port": 0}, {"dev": col.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(col, 0)])); Sim.step(0.1)
	return col

func docking() -> void:
	var o := deep(110.0); fresh(Vector3(o.x, -40, o.z)); var col := harbour(); var c := Sim.base.compartments[0]; var b := boat("MINNOW", Vector3(o.x + 12, -41, o.z + 4.0), 0.4); var h := dev(b, "helm"); var mine := dev(b, "dock_collar"); b.pilot = self
	var room := b.structure.compartments[0]; var bank := Sim.base.devices.values().filter(func(d: Device) -> bool: return d.def_id == "battery_bank")[0] as Device
	# fly there: hand the boat to the magnets close by, stern first and a bit crooked
	b.structure.xform = Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.35), Vector3(o.x + 11.5, -39.4, o.z + 2.2)); b.velocity = Vector3.ZERO; b._read_pose(); var t := 0.0
	while not b.is_docked() and t < 60.0: run_for(0.5); t += 0.5
	say("docked %s after %.1f s: %s" % [b.is_docked(), t, b.dock_view]); T.check(b.is_docked(), "magnets bring the boat in"); if not b.is_docked(): return
	T.check(t < 40.0, "in good time: %.1f" % t); var p0 := room.pressure() * room.gas_volume() + c.pressure() * c.gas_volume(); run_for(12.0); var gap: Transform3D = b.structure.xform * mine.face(); var there: Transform3D = Sim.base.xform * col.face()
	T.near(gap.origin.distance_to(there.origin), 0.02, 0.01, "collars sit together"); T.near(rad_to_deg(gap.basis.z.angle_to(-there.basis.z)), 0.0, 0.5, "face to face")
	say("phase %s %s | %s | rooms %.1f %.1f" % [mine.state.phase, mine.status, col.status, room.pressure(), c.pressure()]); T.check(mine.state.phase == 2, "doors open: " + mine.status); T.check(mine.door().open and col.door().open, "both of them")
	T.near(room.pressure(), c.pressure(), 1.5, "one pressure"); T.near((room.pressure() * room.gas_volume() + c.pressure() * c.gas_volume()) / p0, 1.0, 0.03, "no gas is lost"); T.check(room.water < 0.05 and c.water < 0.05, "no water gets in: %.3f %.3f" % [room.water, c.water])
	for x: float in [0.1, 0.5, 0.62, 0.9, 1.2]: var md: Medium = Sim.sample(there.origin + there.basis.z * (x - 0.6)); T.check(not md.wet and md.comp != null, "the tunnel is dry at %.1f" % x)
	T.check(Sim.sample(there.origin + Vector3(0, 0, 3.4)).wet, "beside it is the sea")
	# power crosses
	for d: Device in b.structure.devices.values(): if d.def_id == "battery_small": d.state.charge = 1.0e5
	var had: float = bank.state.charge; run_for(60.0); var got := 0.0
	for d: Device in b.structure.devices.values(): if d.def_id == "battery_small": got += d.state.charge
	say("batteries aboard %.2f MJ, base lost %.2f MJ" % [got / 1e6, (had - bank.state.charge) / 1e6]); T.check(got > 3.0e5, "shore power fills the boat's batteries: %.2f MJ" % (got / 1e6)); T.check(had - bank.state.charge > (got - 2.0e5) * 0.95, "and it comes from the base")
	# cast off
	var before := c.pressure(); h.set_control("cast_off", true); run_for(4.0); say("cast off: docked %s, distance %.1f, base water %.3f" % [b.is_docked(), (b.structure.xform * mine.face()).origin.distance_to(there.origin), c.water]); T.check(not b.is_docked() and not mine.door().open and not col.door().open, "doors shut, clamps off")
	run_for(6.0); T.check((b.structure.xform * mine.face()).origin.distance_to(there.origin) > 1.0, "the boat drifts clear"); T.check(c.water < 0.05 and room.water < 0.05, "nobody gets wet: %.3f %.3f" % [c.water, room.water]); T.near(c.pressure(), before, 3.0, "and the air stays in"); T.check(Sim.sample(there.origin).wet, "the tunnel is sea again")
	# different pressures ask first
	c.mix = GasMix.air(200.0, c.volume, 290.0); t = 0.0
	while not b.is_docked() and t < 60.0: run_for(0.5); t += 0.5
	T.check(b.is_docked(), "docks again"); run_for(6.0); T.check(mine.state.phase == 1, "waits when pressures differ: " + mine.status); mine.set_control("equalise", true); run_for(25.0); say("equalise: %s, %.0f %.0f" % [mine.status, room.pressure(), c.pressure()]); T.check(mine.state.phase == 2, "opens when told to: " + mine.status)
	var d := Sim.to_data(); var sd := {}; m._save(sd); Sim.from_data(d); m._load(sd); var b2: SubBody = m.list()[0]; T.check(b2 != b and b2.is_docked(), "still docked after loading"); run_for(5.0)
	var r2 := b2.structure.compartments[0]; T.check(r2.water < 0.05 and Sim.base.compartments[0].water < 0.05, "and still dry: %.3f" % r2.water); T.check(b2.cast_off() == "", "casts off after loading"); run_for(5.0); T.check(not b2.is_docked(), "and is free")

func drydock() -> void:
	fresh(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); var p := Vector3(30, 0, 22); p.y = WorldGen.height(p.x, p.z); var s := Sim.base; var k := s.add_device("sub_keel", Transform3D(Basis.IDENTITY, s.to_local(p))); run_for(0.5)
	T.check(k.hull() != null and k.hull().kind == "sub" and k.hull().panels.is_empty(), "the marker lays an empty hull: " + k.status); k.set_control("launch", true); T.check(k.hull() != null, "which cannot be launched")
	k.set_control("design", "MINNOW"); k.set_control("build", true); T.check(not k.busy(), "designs cost material")
	Game.creative = true; k.set_control("build", true); T.check(k.busy(), "the yard takes the order"); run_for(3.0); T.check(k.busy() and k.hull().panels.size() > 5, "and works part by part")
	var t := 0.0
	while k.busy() and t < 40.0: run_for(1.0); t += 1.0
	run_for(1.0); Game.creative = false; var b: SubBody = k.boat(); say("assembled in %.0f s: %s" % [t, k.status]); T.check(k.status == "Ready to launch", "ready: " + k.status); T.check(b.clamped, "held")
	var y := b.structure.xform.origin; run_for(10.0); T.check(b.structure.xform.origin == y, "clamps hold still"); T.check(b.altitude > 0.6, "clear of the ground: %.2f" % b.altitude)
	var bat := dev(b, "battery_small"); var gen := s.add_device("battery_bank", Transform3D(Basis.IDENTITY, Vector3(1, 0.1, 1))); gen.state.charge = 2e7; s.add_line("power", 1, {"dev": gen.uid, "port": 0}, {"dev": k.uid, "port": 0}, PackedVector3Array([Vector3.ZERO, Vector3.ONE])); var c0: float = bat.state.charge; run_for(30.0); say("shore charge +%.0f kJ" % ((bat.state.charge - c0) / 1000.0)); T.check(bat.state.charge > c0 + 1.0e4, "shore power charges it")
	dev(b, "helm").on = false; run_for(1.0); T.check(not (k.status == "Ready to launch"), "a dead helm is noticed: " + k.status); k.set_control("launch", true); T.check(b.clamped, "launch is refused"); dev(b, "helm").on = true; run_for(1.0); k.set_control("launch", true); T.check(not b.clamped and k.hull() == null, "launch cuts it loose"); run_for(10.0); T.check(b.altitude > 0.3, "it floats: %.2f" % b.altitude)
	k.set_control("haul", true); run_for(7.0); T.check(b.clamped and k.hull() == b.structure, "and can be hauled back"); k.on_removed(); T.check(not b.clamped, "taking the marker away frees it")
	# a hull of one's own: sealed full of sea water, pumped dry from the shore
	b.structure.xform.origin += Vector3(40, 0, 0); var k2 := s.add_device("sub_keel", Transform3D(Basis.IDENTITY, s.to_local(p) + Vector3(-12, 0, 0))); run_for(0.5); var own: Structure = k2.hull(); T.check(own != null and own.panels.is_empty(), "a second marker lays its own hull")
	for d in Structure.DIRS: own.set_panel(Structure.face_key(Vector3i.ZERO, d), "hull")
	run_for(1.2); T.check(own.compartments.size() == 1 and own.compartments[0].flooded(), "a new room starts full of sea"); T.check(k2.status.contains("water"), "the check list says so: " + k2.status)
	var air := s.add_device("tank_gas", Transform3D(Basis.IDENTITY, Vector3(4, 0.1, 1))); s.add_line("gas", 0, {"dev": air.uid, "port": 0}, {"dev": k2.uid, "port": 1}, PackedVector3Array([Vector3.ZERO, Vector3.ONE])); s.add_line("power", 1, {"dev": gen.uid, "port": 0}, {"dev": k2.uid, "port": 0}, PackedVector3Array([Vector3.ZERO, Vector3.ONE]))
	run_for(0.2); air.net(0).mix = GasMix.air(5000.0, air.net(0).volume, 285.0); k2.set_control("drain", true); run_for(140.0); var r: Compartment = own.compartments[0]
	say("pumped: water %.2f, %.0f kPa vs sea %.0f, %s" % [r.water, r.pressure(), own.sea_pressure_local(Vector3(0, 0, 0)), k2.status]); T.check(r.water < 0.05, "shore pumps empty it: %.2f m3" % r.water); T.near(r.pressure(), own.sea_pressure_local(Vector3.ZERO), 25.0, "and fill it with air at sea pressure"); T.check(not k2.state.drain, "then stop")

func drilling() -> void:
	fresh(); var p := Vector3(60, 0, -50); var g := WorldGen.height(p.x, p.z); var b := boat("HERRING", Vector3(p.x, g + 1.0, p.z)); var h := dev(b, "helm"); var arm := dev(b, "drill_arm"); b.pilot = self
	run_for(6.0, func() -> void: h.control({"move": Vector3(0, -1, 0)}, 0.016)); run_for(30.0, func() -> void: h.control({"move": Vector3.ZERO, "primary": true}, 0.016)); var n := 0
	for sl: Dictionary in dev(b, "locker_large").inventory().slots: n += int(sl.get("count", 0))
	say("drill: %s, %d lumps, altitude %.2f" % [arm.status, n, b.altitude]); T.check(n >= 3, "the drill fills the rack: %d, %s" % [n, arm.status])
	h.control({"move": Vector3.ZERO, "secondary": true}, 0.016); run_for(2.0); T.check(b.sonar.sweep >= 1.0 and b.sonar.rays.size() == 72, "a ping maps the ground around"); T.check(b.noise > 0.3, "and is heard: %.2f" % b.noise)

func saving() -> void:
	var o := deep(110.0); fresh(); var b := boat("HERRING", o + Vector3(0, -50, 0), 1.0); var h := dev(b, "helm"); b.pilot = self; run_for(6.0, func() -> void: h.control({"move": Vector3(0.4, 0, -1)}, 0.016))
	var d := Sim.to_data(); var sd := {}; m._save(sd); var bytes := var_to_bytes([d, sd]); var back: Array = bytes_to_var(bytes); var at := b.structure.xform; var v := b.velocity; Sim.from_data(back[0]); m._load(back[1]); var c: SubBody = m.list()[0]
	T.check(m.list().size() == 1 and c.structure != b.structure, "one boat after loading"); T.near(c.structure.xform.origin.distance_to(at.origin), 0.0, 0.01, "same place"); T.near(c.velocity.distance_to(v), 0.0, 0.01, "same speed"); T.near(rad_to_deg(c.pose().get_euler().y - at.basis.get_euler().y), 0.0, 0.3, "same heading"); run_for(5.0); T.check(c.structure.compartments.size() == 2 and c.structure.compartments[0].water < 0.1, "still dry"); T.check(tilt_of(c) < 15.0, "still upright")
