extends Node
## The furnishings: every definition is whole, every model is cheap and stays inside its box, they can be put up in a room by the
## builder and taken down for a full refund, the few lively ones behave, and it all survives a save.
const Decor := preload("res://sim/devices/decor.gd")
const Audio := preload("res://art/devices/decor/radio_audio.gd")
const Node_ := preload("res://build/device_node.gd")
const WANTED := ["mess_table", "bench", "stool", "desk", "chair", "bunk_ladder", "shelf_unit", "chart_table", "filing_cabinet", "tool_wall", "workbench", "crate_stack",
	"gas_rack", "coat_hooks", "life_ring", "wall_clock", "radio", "desk_lamp", "photo", "notice_board", "poster_gas", "poster_line", "poster_sleep", "sign_exit",
	"sign_hatch", "sign_o2", "sign_nosmoking", "rug", "curtain", "potted_kelp", "fish_tank", "helmet_stand", "flag", "ship_bell", "dartboard", "kettle", "books", "trophy_shelf"]
const COMMON := ["steel_plate", "polymer", "glass", "copper_wire", "electronics", "mechanical_parts", "kelp_fiber"]
var T
var ids: Array[String] = []

func run() -> void:
	for id: String in Registry.devices:
		if Registry.devices[id].cat == "decor": ids.append(id)
	_definitions()
	_models()
	Sim.reset(Vector3(0, -30, 0))
	var s: Structure = Sim.base
	for x in 8: for z in 6:                                    # one dry room, 8 x 6 cells
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, z) + d
			if q.x < 0 or q.x > 7 or q.y != 0 or q.z < 0 or q.z > 5: s.set_panel(Structure.face_key(Vector3i(x, 0, z), d), "hull")
	Sim.step(); _dry(s)
	_place_all(s)
	_behaviour(s)
	_save_load(s)
	await _builder()

func _dry(s: Structure) -> void:
	for c: Compartment in s.compartments: c.water = 0.0; c.mix = GasMix.air(Defs.ATM, c.volume); c.temp = 291.0

func _definitions() -> void:
	T.check(ids.size() >= 30, "at least thirty furnishings: %d" % ids.size())
	for w: String in WANTED: T.check(Registry.devices.has("decor_" + w), "there is a " + w)
	for id in ids:
		var d: Dictionary = Registry.devices[id]
		T.check(String(d.name).length() > 2 and String(d.desc).length() > 8 and not String(d.desc).contains("!"), "%s is named and described" % id)
		T.check(d.mount in ["floor", "wall", "ceiling"] and d.place == "indoor", "%s goes indoors on a surface" % id)
		T.check(not d.cost.is_empty(), "%s costs something" % id)
		var total := 0
		for i: String in d.cost: T.check(i in COMMON and Registry.items.has(i), "%s is made of common things: %s" % [id, i]); total += int(d.cost[i])
		T.check(total <= 6, "%s is cheap: %d pieces" % [id, total])
		T.check(d.ports.size() == (1 if id == "decor_desk_lamp" else 0), "%s ports" % id)
		T.check(Registry.blueprint_of(id) == "", "%s needs no blueprint" % id)
		T.check(ResourceLoader.exists("res://assets/icons/device_%s.png" % id), "%s has a picture" % id)

func _models() -> void:
	for id in ids:
		var v := Visuals.create(id); add_child(v)
		var box := AABB(); var first := true; var surfaces := 0
		for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
			surfaces += m.mesh.get_surface_count()
			box = m.mesh.get_aabb() if first else box.merge(m.mesh.get_aabb()); first = false
		var size: Vector3 = v.def.size
		var want := Vector3(0, 0, size.z * 0.5) if v.def.mount == "wall" else Vector3(0, size.y * 0.5, 0)
		T.check(surfaces >= 1 and surfaces <= 3, "%s draws in %d calls" % [id, surfaces])
		T.check(box.size.x <= size.x + 0.08 and box.size.y <= size.y + 0.08 and box.size.z <= size.z + 0.08, "%s fits its box: %.2v in %.2v" % [id, box.size, size])
		T.check((box.get_center() - want).length() < size.length() * 0.09 + 0.03, "%s sits in its box: %.2v, wanted %.2v" % [id, box.get_center(), want])
		var w := Visuals.create(id); T.check((w.get_child(0) as MeshInstance3D).mesh == (v.get_child(0) as MeshInstance3D).mesh, "%s copies share one mesh" % id)
		w.free(); v.free()

func _place_all(s: Structure) -> void:
	var made: Array[Device] = []
	for i in ids.size():
		var d := s.add_device(ids[i], Transform3D(Basis.IDENTITY, Vector3(1.0 + (i % 8) * 1.8, 0.6, 1.0 + (i / 8) * 2.0)))
		T.check(d != null and d.get_script() == Decor, "%s can be placed" % ids[i])
		made.append(d)
	for i in 5: Sim.step()
	for d in made:
		T.check(d.room() != null, d.def_id + " is in the room")
		T.check(d.controls().is_empty(), d.def_id + " has nothing to tune")
		if d.def_id != "decor_desk_lamp": T.check(d.demand(0) == 0.0 and d.status == "" or d.def_id == "decor_kettle", "%s asks for nothing: %s" % [d.def_id, d.status])
	for d in made: s.remove_device(d.uid)
	T.check(s.devices.is_empty(), "all taken down again")

func _dev(s: Structure, id: String) -> Device: return s.add_device(id, Transform3D(Basis.IDENTITY, Vector3(3.0, 0.6, 3.0)))

func _behaviour(s: Structure) -> void:
	# the clock follows the game time
	var clock := _dev(s, "decor_wall_clock"); var v := Visuals.create("decor_wall_clock", clock); add_child(v)
	for hour: float in [0.0, 6.5, 13.25, 23.9]:
		Sim.time = fposmod(hour / 24.0 - 0.33, 1.0) * Defs.DAY_LENGTH; v.refresh(0.016)
		T.near(float(v.minute), hour * 60.0, 1.5, "clock shows %.2f h" % hour)
		T.near(float(clock.readouts()[0].value), hour, 0.02, "clock readout")
	Sim.time = fposmod(13.25 / 24.0 - 0.33, 1.0) * Defs.DAY_LENGTH + 0.001
	T.check(Decor.clock_text() == "13:15", "clock text: " + Decor.clock_text())
	T.check(clock.use_text("interact") == "Read the time" and clock.on_use(null, "interact"), "the clock can be read")
	var bare := Visuals.create("decor_wall_clock"); T.check(bare.minute == 610, "an unplaced clock shows ten past ten"); bare.free(); v.free()
	# the radio: off when built, switches, plays, needs no power
	var radio := _dev(s, "decor_radio"); v = Visuals.create("decor_radio", radio); add_child(v)
	Sim.step(); T.check(not radio.on and not radio.active and radio.use_text("interact") == "Switch on", "a new radio is silent")
	radio.on_use(null, "interact"); Sim.step()
	T.check(radio.on and radio.active and radio.use_text("interact") == "Switch off", "switched on")
	var frames := 0; var slowest := 0.0
	while (v.speaker == null or v.speaker.stream == null) and frames < 200:
		var t := Time.get_ticks_usec(); v.refresh(0.016); slowest += (Time.get_ticks_usec() - t) / 1000.0; frames += 1
	var stream: AudioStreamWAV = v.speaker.stream
	T.check(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end == Audio.length(), "a looping programme, ready after %d frames" % frames)
	print("  radio: %d frames to tune in, %.1f ms a frame, %.1f s loop" % [frames, slowest / maxi(frames, 1), stream.get_length()])
	T.check(stream.get_length() > 15.0, "long enough not to nag")
	var peak := 0; var sum := 0.0
	for i in range(0, stream.data.size(), 2): var a := absi(stream.data.decode_s16(i)); peak = maxi(peak, a); sum += a * a
	T.check(peak < 31000 and sqrt(sum / (stream.data.size() / 2.0)) > 800.0, "audible and not clipped: peak %d" % peak)
	T.check(v.speaker.playing and v.lit == 1.0, "playing, dial lit")
	radio.on_use(null, "interact"); v.refresh(0.016); T.check(not v.speaker.playing and v.lit == 0.0, "off again")
	v.free()
	# the desk lamp: nothing without a cable, light with one, and a very small draw
	var lamp := _dev(s, "decor_desk_lamp"); v = Visuals.create("decor_desk_lamp", lamp); add_child(v)
	Sim.step(); v.refresh(0.016); T.check(not lamp.active and lamp.status == "No power" and not v.light.visible, "dark without power: " + lamp.status)
	var bat := s.add_device("battery_small", Transform3D(Basis.IDENTITY, Vector3(5.0, 0.6, 5.0))); bat.state.charge = 3.6e6
	var line := s.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": lamp.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(lamp, 0)]))
	T.check(line != null, "a cable reaches the lamp")
	for i in 20: Sim.step()
	v.refresh(0.016); T.check(lamp.active and v.light.visible and v.light.light_energy > 0.5, "lit: " + lamp.status)
	T.check(lamp.demand(0) == 8.0, "8 W")
	lamp.on_use(null, "interact"); Sim.step(); v.refresh(0.016); T.check(not v.light.visible and lamp.demand(0) == 0.0 and lamp.status == "Switched off", "switched off")
	v.free()
	# bell, darts, kettle, trophies
	var bell := _dev(s, "decor_ship_bell"); v = Visuals.create("decor_ship_bell", bell); add_child(v)
	bell.on_use(null, "interact"); v.refresh(0.016); T.check(v.speaker != null and v.speaker.playing and v.swing > 0.1, "the bell rings and swings")
	for i in 600: v.refresh(0.016)
	T.check(v.swing == 0.0, "and comes to rest"); v.free()
	var darts := _dev(s, "decor_dartboard")
	darts.on_use(null, "interact"); T.check(darts.state.throws == 1 and darts.state.last >= 0 and darts.state.best == darts.state.last, "a dart is thrown")
	darts.throw_dart(0); darts.throw_dart(7); T.check(darts.state.best == 60 and darts.state.last == 5, "the best throw stays")
	var kettle := _dev(s, "decor_kettle"); Sim.step(); T.check(not kettle.on and kettle.use_text("interact") == "Put the kettle on", "cold kettle")
	kettle.on_use(null, "interact"); Sim.step(); T.check(kettle.status == "Heating" and kettle.use_text("interact") == "", "heating")
	for i in int(Decor.BOIL_S / Defs.SIM_DT) + 3: Sim.step()
	T.check(not kettle.on and kettle.status == "", "boiled and switched itself off")
	var had := Game.known.duplicate()
	var shelf := _dev(s, "decor_trophy_shelf"); Game.known.clear(); v = Visuals.create("decor_trophy_shelf", shelf); add_child(v)
	T.check(v._have == 1, "one cup to begin with"); Game.known["bp_scooter"] = {}; Game.known["bp_pinger"] = {}; v.refresh(0.016); T.check(v._have == 3, "a keepsake per plan")
	for i in 10: Game.known["bp_test%d" % i] = {}
	v.refresh(0.016); T.check(v._have == 6, "the shelf holds six"); v.free(); Game.known = had
	var rug := _dev(s, "decor_rug"); T.check(rug.use_text("interact") == "" and rug.on_use(null, "interact") and rug.on_use(null, "alt_interact"), "a rug opens no window")
	for u: int in s.devices.keys(): s.remove_device(u)

func _save_load(s: Structure) -> void:
	for u: int in s.devices.keys(): s.remove_device(u)
	var radio := _dev(s, "decor_radio"); radio.on_use(null, "interact")
	var darts := _dev(s, "decor_dartboard"); darts.throw_dart(0)
	var bell := _dev(s, "decor_ship_bell"); bell.on_use(null, "interact")
	var clock := _dev(s, "decor_wall_clock")
	var kettle := _dev(s, "decor_kettle"); kettle.on_use(null, "interact")
	for i in 3: Sim.step()
	var heat: float = kettle.state.heat
	var uids := [radio.uid, darts.uid, bell.uid, clock.uid, kettle.uid]
	Sim.from_data(bytes_to_var(var_to_bytes(Sim.to_data())))
	var t: Structure = Sim.base
	T.check(t.devices.size() == 5, "all five came back: %d" % t.devices.size())
	T.check(t.devices[uids[0]].on and t.devices[uids[0]].def_id == "decor_radio", "the radio is still on")
	T.check(int(t.devices[uids[1]].state.best) == 60, "the dart score is kept")
	T.check(int(t.devices[uids[2]].state.rung) == 1, "the bell count is kept")
	var v := Visuals.create("decor_ship_bell", t.devices[uids[2]]); add_child(v); v.refresh(0.016)
	T.check(v.speaker == null, "a loaded bell does not ring by itself"); v.free()
	T.check(t.devices[uids[4]].on and absf(float(t.devices[uids[4]].state.heat) - heat) < 0.01, "the kettle is still heating")

## Through the builder itself, every one of them: aim, pay, place, take apart, get everything back.
func _builder() -> void:
	var world := Node3D.new(); add_child(world)
	Game.world = world; WorldGen.setup(1337); Sim.running = false; Game.creative = false
	var me := Stub.new(); me.position = Vector3(0, 200, 0); add_child(me); Game.player = me
	Sim.reset(Vector3(0, -30, 0))
	var man: Node = load("res://build/structure_manager.gd").new(); add_child(man)
	var b: Node3D = load("res://build/builder.gd").new(); add_child(b); b.set_physics_process(false)
	man.start(true); b.loose.clear()
	var s: Structure = Sim.base
	for x in 3: for z in 3:
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, z) + d
			if q.x < 0 or q.x > 2 or q.y != 0 or q.z < 0 or q.z > 2: s.set_panel(Structure.face_key(Vector3i(x, 0, z), d), "hull")
	Sim.step(); _dry(s)
	await _ticks()
	var H: float = Defs.CELL
	var eye := Vector3(H * 1.5, 1.7, H * 1.5)
	# every furnishing: floor ones against the far wall, wall ones on the two walls in view
	var back := false
	for id: String in ids:
		var floor_: bool = Registry.device(id).mount == "floor"
		back = not back
		var spot := Vector3(H * 1.5, 0.1, 0.9) if floor_ else (Vector3(H * 1.5, 1.3, 0.1) if back else Vector3(0.1, 1.3, H * 1.5))
		var cost: Dictionary = Registry.device(id).cost
		me.inventory = Inventory.new(30)
		for i: String in cost: me.inventory.add(i, cost[i])
		b.aim_override = [s.to_world(eye), s.xform.basis * (spot - eye)]
		b.select("device", id); b.set_physics_process(false)
		b.step(0.05, {}); b.step(0.05, {})
		T.check(b.hint.get("valid", false), "%s fits there: %s" % [id, b.hint.get("reason", "")])
		var before := s.devices.size()
		b.step(0.05, {"primary": true, "just": true}); b.step(0.05, {})
		T.check(s.devices.size() == before + 1, "%s is built" % id)
		for i: String in cost: T.check(me.inventory.count(i) == 0, "%s cost was paid" % id)
		if s.devices.size() == before: continue
		b.cancel(); await _ticks()
		var d: Device = s.devices.values().back()
		b.aim_override = [s.to_world(eye), s.xform.basis * (d.xform * Node_.centre(d.def) - eye)]
		b.select("remove", ""); b.set_physics_process(false); b.step(0.05, {})
		b.step(0.05, {"primary": true, "just": true})
		for n in 60:
			if s.devices.size() == before: break
			b.step(0.05, {"primary": true})
		T.check(s.devices.size() == before, "%s comes apart: %s" % [id, b.hint.get("reason", "")])
		for i: String in cost: T.check(me.inventory.count(i) == cost[i], "%s gives back %d %s, got %d" % [id, cost[i], i, me.inventory.count(i)])
		b.cancel(); b.step(0.05, {}); await _ticks()
	b.queue_free(); man.queue_free(); me.queue_free(); world.queue_free()
	Game.player = null; Game.world = null; Sim.reset(Vector3.ZERO)

func _ticks(n := 3) -> void:
	await get_tree().process_frame
	for q: Structure in Sim.structures.values(): if q.body: q.body.flush()
	for i in n: await get_tree().physics_frame

class Med extends RefCounted:
	var structure: Structure
class Stub extends Node3D:
	var inventory := Inventory.new(30)
	var medium := Med.new()
	func give(id: String, n: int) -> void: inventory.add(id, n)
