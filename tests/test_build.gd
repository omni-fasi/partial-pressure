extends Node3D
## Build tool, views and lines on a real seabed, driven with explicit aim and buttons. No player, no UI.
var T
var s: Structure
var man: Node
var b: Node
var me: Stub
const V := preload("res://build/structure_view.gd")
const LineArt := preload("res://build/line_art.gd")
const Router := preload("res://build/line_router.gd")
const NO := {}

class Med extends RefCounted:
	var structure: Structure
class Stub extends Node3D:
	var inventory := Inventory.new(40, "Pockets")
	var medium := Med.new()
	func give(id: String, n: int) -> void: inventory.add(id, n)
class Hand extends Stub:                           ## a diver with a hotbar: slots 0-7, one of them in hand
	var held_slot := 0
	func held() -> Dictionary: return inventory.slots[held_slot]
	func select_slot(i: int) -> void: held_slot = i

func face(c: Vector3i, d: Vector3i) -> Vector4i: return Structure.face_key(c, d)
func ticks(n := 2) -> void:
	await get_tree().process_frame
	for q: Structure in Sim.structures.values(): if q.body: q.body.flush()
	for i in n: await get_tree().physics_frame
## Aim from one point to another in structure space.
func aim(from: Vector3, to: Vector3, st: Structure = null) -> void:
	var q := st if st else s; b.aim_override = [q.to_world(from), q.xform.basis * (to - from)]
func go(input := {}, dt := 0.05) -> void: b.step(dt, input)
func click() -> void: go({"primary": true, "just": true}); go()
func press_long() -> void:
	go({"primary": true, "just": true})
	for i in 20: go({"primary": true})
	go()
func stock(d: Dictionary) -> void:
	me.inventory = Inventory.new(40, "Pockets")
	for i: String in d: me.inventory.add(i, d[i])
func plates() -> int: return s.panels.size()
func ground(x: float, z: float) -> float: return s.to_local(Vector3(x, WorldGen.height(x, z), z)).y

func seabed() -> void:                             ## a height map patch like the terrain's own collider
	var n := 61; var data := PackedFloat32Array(); data.resize(n * n)
	for z in n: for x in n: data[z * n + x] = WorldGen.height(x - 30.0, z - 30.0)
	var h := HeightMapShape3D.new(); h.map_width = n; h.map_depth = n; h.map_data = data
	var body := StaticBody3D.new(); body.collision_layer = Defs.L_TERRAIN; body.collision_mask = 0; var c := CollisionShape3D.new(); c.shape = h; body.add_child(c); add_child(body)

func shell(st: Structure, size: Vector3i, at := Vector3i.ZERO, type := "hull") -> void:
	for x in size.x: for y in size.y: for z in size.z:
		var c := at + Vector3i(x, y, z)
		for d in Structure.DIRS:
			var q := c + d - at
			if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= size.x or q.y >= size.y or q.z >= size.z: st.set_panel(face(c, d), type)
func dry(st: Structure) -> void:
	st.rebuild_compartments()
	for c in st.compartments: c.water = 0.0; c.mix = GasMix.air(101.3, c.volume); c.temp = 293.0
func fresh() -> void:
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0)); s = Sim.base; s.xform.origin.y += 1.4; man.start(true); b.loose.clear(); await ticks()

func run() -> void:
	Game.world = self; WorldGen.setup(1337); Sim.running = false; Game.creative = false
	seabed(); me = Stub.new(); me.position = Vector3(0, 200, 0); add_child(me); Game.player = me
	man = load("res://build/structure_manager.gd").new(); add_child(man); b = load("res://build/builder.gd").new(); add_child(b); b.set_physics_process(false)
	await fresh()
	for part: Callable in [_first_plate, _rows, _rooms, _swap_and_remove, _machines, _pipes, _submarine, _doors, _titanium, _boat_roof, _hand, _bottom_row, _views, _saving, _room_search, _speed]:
		print("  -- ", part.get_method()); b.cancel(); b.aim_override = []; await fresh(); await part.call()
	b.cancel(); Game.player = null; Game.world = null; Sim.reset(Vector3.ZERO)

func _sel(kind: String, id: String, tier := 0) -> void:
	if b.aim_override.is_empty(): b.aim_override = [Vector3(0, 300, 0), Vector3.UP]
	b.select(kind, id, tier); b.set_physics_process(false); go()
func settle() -> void:
	go()
	for i in 200: if b._tool._busy: go()

# --------------------------------------------------------------------------------------------------------------------
func _first_plate() -> void:
	T.check(b.active == false and b.hint.is_empty(), "idle builder has no hint")
	_sel("panel", "hull"); stock({"steel_plate": 3})
	var g := ground(6.0, 5.0); aim(Vector3(6, g + 2.0, 9.0), Vector3(6, g, 5)); go()
	T.check(b.active and b.hint.valid, "empty seabed takes a first plate: %s" % b.hint.get("reason", ""))
	T.check(b.hint.title == "Steel hull plate" and b.hint.cost is String and b.hint.cost.contains("2"), "hint has title and cost text: %s" % b.hint)
	click(); T.check(plates() == 1 and me.inventory.count("steel_plate") == 1, "one plate, two steel paid")
	var k: Vector4i = s.panels.keys()[0]; T.check(k.w == 1, "it is a floor"); T.check(Structure.face_center(k).y > g - 0.3, "it lies above the seabed")
	await ticks(); go(); T.check(not b.hint.valid and b.hint.reason.contains("steel plate"), "says what is missing: %s" % b.hint.reason)
	click(); T.check(plates() == 1, "nothing is built without parts")
	_sel("panel", "door"); aim(Vector3(-9, ground(-9, -9) + 2.0, -5), Vector3(-9, ground(-9, -9), -9)); go(); T.check(not b.hint.valid, "a door cannot start a base")
	aim(Vector3(6, g + 4.0, 9.0), Vector3(6, g + 9.0, 5)); go(); T.check(not b.hint.valid, "open water is no place")

func _rows() -> void:
	stock({"steel_plate": 200}); s.set_panel(Vector4i(0, 0, 0, 1), "hull"); await ticks()
	_sel("panel", "hull"); aim(Vector3(1.25, 4.2, 3.4), Vector3(3.6, 2.5, 1.25)); go()
	T.check(b.hint.valid, "a face next to the plate: %s" % b.hint.reason)
	go({"primary": true, "just": true}); T.check(plates() == 2 and s.panels.has(Vector4i(1, 0, 0, 1)), "first plate of a row at once")
	aim(Vector3(1.25, 4.2, 3.4), Vector3(11.0, 2.5, 1.25)); go({"primary": true}); T.check(b.hint.count == 3, "preview counts three more: %d" % b.hint.count)
	go(); T.check(plates() == 5, "row of four next to the first: %d" % plates()); T.check(me.inventory.count("steel_plate") == 192, "paid for each")
	stock({"steel_plate": 5}); await ticks()
	aim(Vector3(1.25, 4.2, 5.4), Vector3(1.25, 2.5, 3.6)); go({"primary": true, "just": true}); aim(Vector3(1.25, 4.2, 5.4), Vector3(8.75, 2.5, 3.6)); go({"primary": true})
	T.check(b.hint.count == 1 and b.hint.reason.contains("steel"), "a row stops where the parts stop: %s" % b.hint); go(); T.check(me.inventory.count("steel_plate") == 1, "and builds what it can")
	stock({"steel_plate": 90}); await ticks(); var n := plates(); aim(Vector3(1.25, 4.2, 1.9), Vector3(1.25, 2.6, 0.2)); go()
	var first: Vector4i = b._tool._plan[0][0]; T.check(first.w == 2 and first.z == -1, "looking at the edge of a floor offers the wall on it: %s" % first)
	go({"rotate": true}); T.check(b._tool._plan[0][0] != first, "turning offers another face")
	go({"primary": true, "just": true}); go({"back": true}); go({"primary": true}); go(); T.check(b.active and plates() <= n + 1, "right button stops a row")

func _rooms() -> void:
	stock({"steel_plate": 400}); _sel("panel", "hull"); go({"alt": true}); var g := ground(6.2, 6.2)
	aim(Vector3(6.2, g + 3.0, 11.0), Vector3(6.2, g, 6.2)); go(); T.check(b.hint.valid and b.hint.count == 6, "a one cell room is six plates: %s" % [b.hint])
	T.check(b.hint.cost.contains("12"), "its cost: %s" % b.hint.cost)
	go({"primary": true, "just": true}); aim(Vector3(6.2, g + 3.0, 11.0), Vector3(11.2, g + 0.2, 6.2)); go({"primary": true})
	T.check(b.hint.count > 6 and b.hint.title.begins_with("Room"), "dragging makes it longer: %s" % b.hint.title)
	var want: int = b.hint.count; go(); T.check(plates() == want and me.inventory.count("steel_plate") == 400 - want * 2, "whole room built and paid"); s.rebuild_compartments()
	T.check(s.compartments.size() == 1 and s.compartments[0].flooded(), "it is one sealed room full of water"); await ticks(3)
	var lo: Vector3i = s.cell_comp.keys()[0]                                  # a second room from the inside, behind the wall
	for c: Vector3i in s.cell_comp: lo = lo.min(c)
	var mid := Structure.cell_center(lo); aim(mid + Vector3(0.4, 0, 0), mid + Vector3(-1.25, 0, 0)); go(); T.check(b.hint.valid and b.hint.count == 5, "next room shares its wall: %s" % [b.hint])
	go({"rotate": true}); T.check(b.hint.count == 9, "two storeys: %d" % b.hint.count); stock({"steel_plate": 4}); go(); T.check(not b.hint.valid, "too expensive is red")

func _swap_and_remove() -> void:
	shell(s, Vector3i(2, 1, 1)); dry(s); await ticks(3); stock({"steel_plate": 10, "acrylic": 4, "mechanical_parts": 2})
	var out := face(Vector3i(0, 0, 0), Vector3i(0, 0, 1)); var inside := Vector3(1.25, 1.4, 0.6); var wall := Vector3(1.25, 1.2, 2.5)
	_sel("panel", "window"); aim(inside, wall); go(); T.check(b.hint.valid and b.hint.lines[0].contains("Replaces"), "looking at a wall replaces it: %s" % [b.hint])
	click(); T.check(s.panels[out].type == "window", "window is in"); T.check(me.inventory.count("steel_plate") == 11 and me.inventory.count("acrylic") == 2, "paid new, got the old one back"); await ticks()
	_sel("panel", "deck"); aim(inside, Vector3(1.25, 0.0, 1.0)); go(); T.check(b.hint.state == 1 and b.hint.reason.contains("flood"), "warns before opening the floor: %s" % b.hint.reason)
	click(); T.check(s.panels[Vector4i(0, -1, 0, 1)].type == "hull", "a tap is not enough")
	_sel("remove", ""); var steel: int = me.inventory.count("steel_plate"); aim(inside, wall); go(); T.check(b.hint.state == 1 and b.hint.title == "Acrylic window", "removing it needs a longer press: %s" % [b.hint])
	click(); T.check(s.panels[out].type == "window", "still there after a tap"); press_long(); T.check(s.panels[out].type == "frame", "an open frame is left")
	T.check(me.inventory.count("acrylic") == 4 and me.inventory.count("steel_plate") == steel + 1, "full refund"); await ticks()
	s.rebuild_compartments(); steel = me.inventory.count("steel_plate"); aim(Vector3(1.25, 1.4, 0.6), Vector3(0.05, 1.2, 2.5)); go()
	aim(inside, wall + Vector3(1.17, 0, 0)); go()
	if b.hint.title == "Open frame": click(); T.check(me.inventory.count("steel_plate") == steel, "that frame is worth nothing")
	else: T.check(false, "the frame can be aimed at: %s" % [b.hint])
	var d := s.add_device("scrubber_lime", V.mount(face(Vector3i(1, 0, 0), Vector3i(0, 0, -1)), 1)); await ticks(); aim(Vector3(3.75, 0.8, 2.0), Vector3(2.7, 0.15, 0.05)); go()
	T.check(not b.hint.valid and b.hint.reason.contains("off it first"), "a plate that carries a machine stays: %s" % [b.hint])
	var had: int = me.inventory.count(d.def.cost.keys()[0]); aim(Vector3(3.75, 1.3, 2.2), d.xform.origin); go(); T.check(b.hint.title == d.display_name(), "machine under the crosshair: %s" % b.hint.title)
	press_long(); T.check(not s.devices.has(d.uid) and me.inventory.count(d.def.cost.keys()[0]) == had + int(d.def.cost.values()[0]), "machine comes back as parts")
	Game.creative = true; had = me.inventory.count("steel_plate"); aim(Vector3(3.75, 1.3, 1.2), Vector3(5.0, 1.2, 1.2)); go(); press_long(); T.check(me.inventory.count("steel_plate") == had, "creative gives nothing back"); Game.creative = false

func _machines() -> void:
	shell(s, Vector3i(2, 1, 2)); s.set_panel(Vector4i(0, -1, 0, 1), "moonpool"); s.set_panel(face(Vector3i(1, 0, 1), Vector3i(1, 0, 0)), "window"); dry(s); await ticks(3)
	var all := {}
	for id: String in ["electrolyzer", "scrubber_lime", "battery_small", "turbine_small"]: b.merge(all, b.times(Registry.device(id).cost, 6))
	stock(all); var eye := Vector3(2.5, 1.7, 2.6)
	_sel("device", "battery_small"); aim(eye, Vector3(3.7, 0.05, 3.7)); go(); T.check(b.hint.valid, "battery on the floor: %s" % b.hint.reason); T.check(b._tool._model.visible, "ghost shows")
	click(); T.check(s.devices.size() == 1, "battery stands"); var d: Device = s.devices.values()[0]; T.near(d.xform.origin.y, 0.07, 0.01, "on the floor surface"); T.near(snappedf(d.xform.origin.x, 0.25), d.xform.origin.x, 0.001, "on the 25 cm grid"); T.check(s.cell_comp.has(d.cell), "it is in the room")
	await ticks(); go(); T.check(not b.hint.valid and b.hint.reason.contains("in the way"), "not twice in one place: %s" % b.hint.reason)
	aim(eye, Vector3(4.95, 0.6, 1.2)); go()
	if b.hint.valid: click(); var e: Device = s.devices.values().back(); var ext := (e.xform.basis * (e.def.size as Vector3)).abs(); T.check(e.xform.origin.x + ext.x * 0.5 <= 4.94, "slides in front of the wall: %.2f" % e.xform.origin.x)
	else: T.check(false, "against the wall: %s" % b.hint.reason)
	aim(eye, Vector3(1.25, 0.07, 2.3)); go(); T.check(not b.hint.valid, "not over the moon pool: %s" % b.hint.reason)
	_sel("device", "scrubber_lime"); aim(eye, Vector3(3.7, 1.3, 4.95)); go(); T.check(b.hint.valid, "scrubber on the wall: %s" % b.hint.reason); click(); await ticks(); var sc: Device = s.devices.values().back(); T.check(sc.def_id == "scrubber_lime" and sc.xform.basis.z.z < -0.9, "faces the room")
	aim(eye, Vector3(4.95, 1.3, 3.75)); go(); T.check(not b.hint.valid and b.hint.reason.contains("lass"), "glass does not carry it: %s" % b.hint.reason)
	aim(Vector3(1.25, 1.3, 9.0), Vector3(1.25, 1.3, 5.0)); go(); T.check(not b.hint.valid and b.hint.reason.contains("inside"), "not on the outside: %s" % b.hint.reason)
	_sel("device", "turbine_small"); aim(eye, Vector3(3.7, 0.05, 1.3)); go(); T.check(not b.hint.valid, "a turbine stays outside: %s" % b.hint.reason)
	var g := ground(12, 9); aim(Vector3(12, g + 2.5, 14), Vector3(12, g, 9)); go(); T.check(b.hint.state != 2, "turbine on the seabed: %s" % b.hint.reason); press_long(); T.check(s.devices.values().back().def_id == "turbine_small", "it stands there")
	var n := s.devices.size(); stock({}); aim(eye, Vector3(3.7, 0.05, 1.3)); _sel("device", "electrolyzer"); go(); T.check(not b.hint.valid and b.hint.reason.begins_with("Need"), "missing parts: %s" % b.hint.reason); click(); T.check(s.devices.size() == n, "nothing for free")
	for id: String in Registry.devices: _sel("device", id); go()                 # every ghost loads
	T.check(true, "all ghosts")

func _pipes() -> void:
	shell(s, Vector3i(3, 1, 2)); s.set_panel(face(Vector3i(1, 0, 0), Vector3i(1, 0, 0)), "door"); s.set_panel(face(Vector3i(1, 0, 1), Vector3i(1, 0, 0)), "hull"); dry(s)
	var bat := s.add_device("battery_small", V.mount(Vector4i(0, -1, 0, 1), 1, 0.0, -0.5)); var scr := s.add_device("scrubber_lime", V.mount(face(Vector3i(0, 0, 1), Vector3i(-1, 0, 0)), 1)); var far := s.add_device("scrubber_lime", V.mount(face(Vector3i(2, 0, 1), Vector3i(0, 0, 1)), 1)); await ticks(3)
	stock({"copper_wire": 200, "pipe": 100}); _sel("line", "power", 0); var p0 := s.port_local(bat, 0); var p1 := s.port_local(scr, 0); var n0 := s.port_dir(bat, 0); var n1 := s.port_dir(scr, 0); var eye := Vector3(1.6, 1.5, 2.6)
	aim(eye, p0); b._tool._scan = 0.0; go(); T.check(b._tool._ports.size() >= 3, "power ports are lit: %d" % b._tool._ports.size()); T.check(b.hint.valid, "port under the crosshair: %s" % [b.hint]); T.check(b.hint.cost.contains("per metre"), "price per metre: %s" % b.hint.cost)
	click(); T.check(not b._tool._from.is_empty(), "started"); aim(eye, p1); settle(); T.check(b.hint.valid, "way found: %s" % b.hint.reason); var len_: float = b._tool._way_len; T.check(len_ > p0.distance_to(p1) - 0.01 and len_ < 12.0, "sensible length %.1f m" % len_)
	click(); T.check(s.lines.size() == 1, "cable laid"); var l: Line = s.lines.values()[0]; T.check(l.points[0].distance_to(p0) < 0.02 and l.points[-1].distance_to(p1) < 0.02, "it ends on both ports"); T.check(me.inventory.count("copper_wire") == 200 - int(LineArt.cost("power", 0, l.length).copper_wire), "paid by length")
	for i in range(1, l.points.size()):
		var q := l.points[i] - l.points[i - 1]
		if not (absf(q.normalized()[q.abs().max_axis_index()]) > 0.999): T.check(false, "runs square: %s" % q); break
	await ticks(); s.rebuild_nets(); T.check(bat.net(0) == scr.net(0) and bat.net(0) != null, "one network")
	var m := (l.points[l.points.size() / 2] + l.points[l.points.size() / 2 - 1]) * 0.5; aim(eye, m); b._tool._ports.clear(); b._tool._scan = 9.0; go()
	T.check(b.hint.lines.any(func(x: String) -> bool: return x.contains("Tee")), "tee offered on a run: %s" % [b.hint]); click()
	if not b._tool._from.is_empty():
		b._tool._scan = 0.0; aim(Vector3(6.2, 1.5, 2.8), s.port_local(far, 0)); settle(); T.check(b.hint.valid, "through the bulkhead: %s" % b.hint.reason); click(); T.check(s.lines.size() == 2, "branch laid"); s.rebuild_nets(); T.check(far.net(0) == bat.net(0), "branch joins the network")
	var wire: int = me.inventory.count("copper_wire"); await ticks(); _sel("remove", ""); aim(eye, m); go(); T.check(b.hint.title == Line.TIERS.power[0].name, "line under the crosshair: %s" % b.hint.title); press_long(); T.check(s.lines.is_empty() and me.inventory.count("copper_wire") == 200, "both runs come back in full: %d of %d" % [me.inventory.count("copper_wire"), wire])
	_sel("line", "gas"); aim(eye, Vector3(2.4, 0.07, 3.5)); go(); T.check(not b.hint.valid, "no gas port, no pipe"); T.check(n0.length() > 0.9 and n1.length() > 0.9, "ports have directions")
	_sel("line", "power"); aim(eye, p0); b._tool._scan = 0.0; click(); aim(eye, Vector3(2.0, 0.07, 3.5)); settle(); click(); T.check(b._tool._pts.size() > 1, "pinned on the floor"); go({"back": true}); T.check(b._tool._pts.is_empty() and not b._tool._from.is_empty(), "one step back"); go({"back": true}); T.check(b._tool._from.is_empty() and b.active, "two steps back"); go({"back": true}); T.check(not b.active, "and away")

func _submarine() -> void:
	var sub := Sim.add_structure("sub", "Test boat", Transform3D(Basis(Vector3.UP, 0.7), s.to_world(Vector3(-12, 6, -12)))); await ticks(); stock({"steel_plate": 200})
	T.check(sub.body is StructureView, "sub has a view"); _sel("panel", "hull"); aim(Vector3(1.25, 1.25, 6.0), Vector3(1.25, 1.25, 0), sub); go(); T.check(b.hint.valid, "an empty sub takes its first plate: %s" % b.hint.reason); click(); T.check(sub.panels.size() == 1 and s.panels.is_empty(), "on the sub, not on the base")
	sub.panels.clear(); shell(sub, Vector3i(2, 1, 1)); dry(sub); await ticks(3)
	sub.xform = Transform3D(Basis.from_euler(Vector3(0.1, 1.4, 0.05)), sub.xform.origin + Vector3(1, 0.5, 2)); await ticks(3); T.check(sub.body.global_transform.is_equal_approx(sub.xform), "view follows the hull")
	var c: Dictionary = Registry.device("battery_small").cost; stock(c); _sel("device", "battery_small"); aim(Vector3(1.0, 1.7, 1.9), Vector3(3.5, 0.05, 1.0), sub); go(); T.check(b.hint.valid, "machine inside a tilted sub: %s" % b.hint.reason); click(); T.check(sub.devices.size() == 1, "stands in the sub")
	Sim.remove_structure(sub)
	await ticks(); T.check(b.active, "builder survives a sub that is gone")

func _doors() -> void:
	shell(s, Vector3i(2, 1, 1)); var k := face(Vector3i(0, 0, 0), Vector3i(1, 0, 0)); s.set_panel(k, "door"); s.set_panel(Vector4i(1, 0, 0, 1), "hatch"); dry(s); await ticks(3)
	var v: StructureView = s.body; var door: Node = v._doors[k]; T.check(door != null and door.has_method("interact_info"), "a door answers")
	var info: Dictionary = door.interact_info(me); T.check(info.has("actions") and not info.actions.is_empty(), "closed door offers to open: %s" % [info])
	var from := s.to_world(Vector3(1.25, 0.9, 1.25)); var to := s.to_world(Vector3(3.75, 0.9, 1.25)); var q := PhysicsRayQueryParameters3D.create(from, to, Defs.L_STRUCTURE)
	T.check(not get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "closed door blocks"); door.interact(me, "interact"); T.check(s.panels[k].open, "interact opens it"); await ticks(70)
	T.check(get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "open door lets you through"); door.interact(me, "interact"); T.check(not s.panels[k].open, "and closes")
	s.cell_comp[Vector3i(1, 0, 0)].water = 15.0; info = door.interact_info(me); T.check(str(info).to_lower().contains("flooded") or str(info).contains("water"), "warns about water on the other side: %s" % [info])

## The titanium door and hatch move and seal like the steel ones, with their own parts, and say who holds them shut.
func _titanium() -> void:
	shell(s, Vector3i(2, 1, 1), Vector3i.ZERO, "hull_ti"); var k := face(Vector3i(0, 0, 0), Vector3i(1, 0, 0)); var out := face(Vector3i(1, 0, 0), Vector3i(1, 0, 0))
	s.set_panel(k, "door_ti"); s.set_panel(out, "door_ti"); s.set_panel(Vector4i(1, 0, 0, 1), "hatch_ti"); dry(s); await ticks(3)
	T.check(s.compartments.size() == 2, "a titanium door splits the room")
	var v: StructureView = s.body; T.check(v._doors.has(k) and v._doors.has(out) and v._doors.has(Vector4i(1, 0, 0, 1)), "titanium doors and hatches move")
	var door: Node = v._doors[k]; T.check((door._leaves[0] as MeshInstance3D).mesh == V.Art.mesh("door_leaf/-1/ti"), "with titanium leaves")
	T.check((v._doors[Vector4i(1, 0, 0, 1)]._leaves[0] as MeshInstance3D).mesh == V.Art.mesh("hatch_lid/ti"), "and a titanium lid")
	for id: String in ["door_ti/in/wall/0", "door_ti/out/wall/0", "hatch_ti/in/floor/0", "hatch_ti/out/floor/0", "hatch_ti/in/ceil/0", "ghost/door_ti/wall", "ghost/hatch_ti/floor"]:
		T.check(V.Art.mesh(id).get_surface_count() > 0, "%s has a model" % id)
	var from := s.to_world(Vector3(1.25, 0.9, 1.25)); var to := s.to_world(Vector3(3.75, 0.9, 1.25)); var q := PhysicsRayQueryParameters3D.create(from, to, Defs.L_STRUCTURE)
	T.check(not get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "closed, it blocks"); door.interact(me, "interact"); T.check(s.panels[k].open, "it opens"); await ticks(70)
	T.check(get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "open, it lets you through"); T.check(not LineArt.solid_at(k, s.panels[k], Structure.face_center(k)), "nothing mounts in its doorway")
	var info: Dictionary = door.interact_info(me); s.panels[k].locked = true; info = door.interact_info(me); T.check(info.lines.has("Held by the airlock controller") and info.actions.is_empty(), "locked: says by what %s" % [info.lines])
	s.panels[k].set_meta("lock_reason", "Bolted from the inside"); info = door.interact_info(me); T.check(info.lines.has("Bolted from the inside"), "a story can say why %s" % [info.lines])
	s.add_device("dock_collar", V.mount(out, 1)); s.panels[out].locked = true; info = v._doors[out].interact_info(me); T.check(info.lines.has("Held by the docking collar"), "a collar holds its own door %s" % [info.lines])
	var types: Array = Registry.panels.keys(); T.check(types.has("door_ti") and types.has("hatch_ti"), "the parts list has them"); T.check(Icons.has_icon("panel", "door_ti") and Icons.has_icon("panel", "hatch_ti"), "with pictures")
	stock({"titanium_plate": 9, "mechanical_parts": 3}); _sel("panel", "door_ti"); T.check(b.hint.title == "Titanium pressure door", "the builder takes it: %s" % b.hint.title)

## Thrusters and lamps go on a boat's roof and keel, standing out of the plate; on a base they still want a wall.
func _boat_roof() -> void:
	var sub := Sim.add_structure("sub", "Roof boat", Transform3D(Basis.IDENTITY, s.to_world(Vector3(-12, 6, -12)))); shell(sub, Vector3i(2, 1, 1)); dry(sub); await ticks(3)
	stock(b.times(Registry.device("thruster").cost, 3)); _sel("device", "thruster")
	aim(Vector3(1.4, 5.5, 1.1), Vector3(1.3, 2.5, 1.2), sub); go(); T.check(b.hint.valid, "a thruster on the roof: %s" % b.hint.reason); click()
	var d: Device = sub.devices.values().back() if not sub.devices.is_empty() else null
	T.check(d != null and d.xform.basis.z.y > 0.99 and absf(d.xform.origin.y - (2.5 + V.Art.H)) < 0.01, "stands up out of the roof")
	aim(Vector3(3.8, -3.0, 1.3), Vector3(3.7, 0.0, 1.2), sub); go(); T.check(b.hint.valid, "and under the keel: %s" % b.hint.reason); click()
	d = sub.devices.values().back(); T.check(sub.devices.size() == 2 and d.xform.basis.z.y < -0.99, "hangs down from the keel")
	aim(Vector3(1.25, 1.25, 6.0), Vector3(1.25, 1.25, 2.5), sub); go(); T.check(b.hint.valid, "walls still take it: %s" % b.hint.reason)
	aim(Vector3(1.0, 1.7, 0.9), Vector3(1.6, 0.0, 1.2), sub); go(); T.check(not b.hint.valid, "but not the floor inside: %s" % b.hint.reason)
	Sim.remove_structure(sub); await ticks()
	shell(s, Vector3i(1, 1, 1)); dry(s); await ticks(2); stock(b.times(Registry.device("sub_lamp").cost, 2)); _sel("device", "sub_lamp")
	aim(Vector3(1.2, 5.0, 1.3), Vector3(1.25, 2.5, 1.25)); go(); T.check(not b.hint.valid, "a base roof does not: %s" % b.hint.reason)

## Choosing a part brings the builder to hand: from the hotbar, or up from the pockets.
func _hand() -> void:
	var hand := Hand.new(); hand.position = Vector3(0, 200, 0); add_child(hand); Game.player = hand; b.aim_override = [Vector3(0, 300, 0), Vector3.UP]
	var inv := hand.inventory; inv.slots[0] = {"id": "cutter", "count": 1}; inv.slots[3] = {"id": "builder", "count": 1}
	b.select("panel", "hull"); b.set_physics_process(false); T.check(b.active and hand.held_slot == 3, "from the hotbar: slot %d" % hand.held_slot)
	b.cancel(); hand.held_slot = 0; inv.slots[3] = {}; inv.slots[20] = {"id": "builder", "count": 1}
	b.select("panel", "hull"); b.set_physics_process(false); T.check(b.active and hand.held_slot == 1 and inv.slots[1].get("id", "") == "builder" and inv.slots[20].is_empty(), "up from the pockets into a free slot: %d" % hand.held_slot)
	b.cancel(); inv.slots[1] = {}; inv.slots[20] = {"id": "builder", "count": 1}
	for i in 8: inv.slots[i] = {"id": "flare", "count": 1}
	hand.held_slot = 2; b.select("device", "battery_small"); b.set_physics_process(false)
	T.check(b.active and hand.held_slot == 2 and inv.slots[2].get("id", "") == "builder" and inv.slots[20].get("id", "") == "flare", "a full hotbar swaps it for what is in hand")
	b.cancel(); inv.slots[2] = {}; b.select("panel", "hull"); b.set_physics_process(false); T.check(not b.active, "no builder, no part")
	Game.player = me; hand.queue_free()

## The bottom row of outer walls carries a flag for the boot-top band; it moves when the row below comes or goes.
func _bottom_row() -> void:
	shell(s, Vector3i(1, 2, 1)); dry(s); await ticks(3); var v: StructureView = s.body
	var low := face(Vector3i(0, 0, 0), Vector3i(0, 0, 1)); var high := face(Vector3i(0, 1, 0), Vector3i(0, 0, 1))
	var flag := func(k: Vector4i) -> bool: return (v._slots[k] as Array).any(func(sl) -> bool: return sl.batch.custom(sl).a >= 1.0)
	T.check(flag.call(low) and not flag.call(high), "the lowest outer wall wears the band")
	s.remove_panel(low); s.panels.erase(low); s.panel_changed.emit(low); await ticks(2); T.check(flag.call(high), "the wall above takes it over")
	T.check(not (v._slots[face(Vector3i(0, 0, 0), Vector3i(0, -1, 0))] as Array).any(func(sl) -> bool: return sl.batch.custom(sl).a >= 1.0), "floors never")

## Rooms are found with a flood that gives up early in open sea: it must find exactly what the plain flood found.
func _room_search() -> void:
	var types := ["hull", "hull", "hull", "window", "door", "door_ti", "frame", "deck", "moonpool", "hatch", "ladder"]; var rng := RandomNumberGenerator.new(); var bad := 0
	for n in 30:
		rng.seed = n; var st := Structure.new()
		for r in rng.randi_range(1, 6): shell(st, Vector3i(rng.randi_range(1, 4), rng.randi_range(1, 2), rng.randi_range(1, 4)), Vector3i(rng.randi_range(-4, 4), rng.randi_range(-1, 1), rng.randi_range(-4, 4)))
		var keys := st.panels.keys()
		for m in rng.randi_range(0, 8):
			var k: Vector4i = keys[rng.randi() % keys.size()]
			if rng.randf() < 0.3: st.remove_panel(k)
			else: st.set_panel(k, types[rng.randi() % types.size()])
		st.rebuild_compartments(); var want := _plain_rooms(st)
		if want.size() != st.compartments.size() or range(want.size()).any(func(i: int) -> bool: return want[i] != st.compartments[i].cells): bad += 1
	T.check(bad == 0, "30 random hulls: the same rooms, cell for cell (%d differ)" % bad)
	var st := Structure.new()
	for i in 5: for j in 5: shell(st, Vector3i(2, 1, 2), Vector3i(i * 3, 0, j * 3))
	st.rebuild_compartments(); var t := Time.get_ticks_usec()
	for i in 5: st.rebuild_compartments()
	var ms := (Time.get_ticks_usec() - t) / 5000.0; print("     rooms of %d plates: %.2f ms" % [st.panels.size(), ms]); T.check(st.compartments.size() == 25 and ms < 8.0, "finding 25 rooms in 400 plates is quick: %.2f ms" % ms)
## The flood fill as it was first written: every group, sea ones dropped, in seed order.
static func _plain_rooms(st: Structure) -> Array:
	var out := []; var lo := Vector3i.ONE * (1 << 20); var hi := -lo
	for k: Vector4i in st.panels:
		for c in Structure.face_cells(k): lo = lo.min(c); hi = hi.max(c)
	lo -= Vector3i.ONE; hi += Vector3i.ONE
	var seen := {}; var seeds: Array[Vector3i] = []
	for k: Vector4i in st.panels:
		if st.panels[k].seals(): seeds.append_array(Structure.face_cells(k))
	for c0 in seeds:
		if seen.has(c0): continue
		var group: Array[Vector3i] = [c0]; var sea := false; seen[c0] = true; var i := 0
		while i < group.size():
			var c := group[i]; i += 1
			for d in Structure.DIRS:
				var q := c + d
				if q.x < lo.x or q.y < lo.y or q.z < lo.z or q.x > hi.x or q.y > hi.y or q.z > hi.z: sea = true; continue
				if seen.has(q) or st._seals(c, d): continue
				seen[q] = true; group.append(q)
		if not sea: out.append(group)
	return out

func _views() -> void:
	shell(s, Vector3i(3, 1, 2)); dry(s); await ticks(3); var v: StructureView = s.body; T.check(v._owners.size() == s.panels.size(), "every plate has a collider: %d of %d" % [v._owners.size(), s.panels.size()])
	for k: Vector4i in s.panels.keys():
		if k.w == 0: s.panels.erase(k); s.panel_changed.emit(k)
	s._dirty_rooms = true; s.rebuild_compartments(); await ticks(3); T.check(v._owners.size() == s.panels.size(), "removed plates leave no colliders"); var uid := s.uid; Sim.reset(s.xform.origin); man.start(true); await ticks(2); s = Sim.base
	T.check(is_instance_valid(s.body) and s.body.structure == s, "a new game gets a new view (%d)" % uid)
	shell(s, Vector3i(1, 1, 1)); dry(s); await ticks(2); var w := face(Vector3i.ZERO, Vector3i(0, 0, 1)); s.damage_panel(w, 2.0); await ticks(2); T.check(s.panels[w].ruptured, "plate is torn"); var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s.to_world(Vector3(1.25, 1.25, 1.0)), s.to_world(Vector3(1.25, 1.25, 4.0)), Defs.L_STRUCTURE)); T.check(h.is_empty(), "torn hole is open")

func _saving() -> void:
	b.loose["1 (0, 0, 0, 1)"] = true; var d := {}; b.cancel(); Events.game_saving.emit(d); T.check(d.has("builder"), "saves"); b.loose.clear(); Events.game_loading.emit(JSON.parse_string(JSON.stringify(d))); T.check(b.loose.size() == 1, "loads")

func _speed() -> void:
	var t := Time.get_ticks_usec(); var n := 0
	for i in 5: for j in 5: shell(s, Vector3i(2, 1, 2), Vector3i(i * 3, 0, j * 3)); n += 1
	s.rebuild_compartments(); var sim := Time.get_ticks_usec() - t; t = Time.get_ticks_usec(); s.body.flush(); var full := Time.get_ticks_usec() - t; print("     %d plates: rooms %.1f ms, view %.1f ms" % [plates(), sim / 1000.0, full / 1000.0])
	T.check(plates() == 400, "four hundred plates"); T.check(full < 1500000, "they appear in well under two seconds on a busy machine"); await ticks(3)
	s.set_panel(Vector4i(0, 0, 0, 1), "window"); s.rebuild_compartments(); t = Time.get_ticks_usec(); s.body.flush(); var one := Time.get_ticks_usec() - t; print("     one change %.2f ms" % [one / 1000.0]); s.set_panel(Vector4i(0, 0, 0, 1), "hull"); s.rebuild_compartments(); s.body.flush(); s.set_panel(Vector4i(0, 0, 0, 1), "window"); s.rebuild_compartments(); t = Time.get_ticks_usec(); s.body.flush(); one = Time.get_ticks_usec() - t; print("     the same again %.2f ms" % [one / 1000.0]); T.check(one < 25000, "one change is cheap")
	Game.creative = true; _sel("panel", "hull"); aim(Vector3(20, 6, 20), Vector3(12, 1, 7)); go(); t = Time.get_ticks_usec()
	for i in 60: aim(Vector3(20, 6, 20), Vector3(12 + i * 0.01, 1, 7)); go()
	var each := (Time.get_ticks_usec() - t) / 60.0; print("     builder tick %.2f ms" % [each / 1000.0]); T.check(each < 6000.0, "aiming is cheap"); Game.creative = false
	var usual: PackedStringArray = load("res://build/panel_art.gd").usual(); var bad := []
	for id in usual: if load("res://build/panel_art.gd").mesh(id).get_surface_count() == 0: bad.append(id)
	T.check(bad.is_empty(), "every usual plate model has a mesh: %s" % [bad])
	var r := Router.new(); t = Time.get_ticks_usec(); var pts := r.route(s, Vector3(0.6, 0.3, 0.6), Vector3.UP, Vector3(12.0, 0.4, 6.8), Vector3.UP, 0.03); print("     long route %.1f ms, %.1f m, %d corners, '%s'" % [(Time.get_ticks_usec() - t) / 1000.0, r.length, pts.size(), r.blocked])
