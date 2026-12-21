class_name ItemDrop
extends RigidBody3D
## Something lying around: a stack of items, a bottle, or the crate you left behind when you died.
## Sinks or floats as the real thing would, rides along inside submarines, and is saved by the player script.

const FLOATS := ["kelp_fiber", "polymer", "composite", "insulation", "water_bottle", "algae_bar", "raw_fish", "cooked_fish", "fins", "suit_thermal"]
const MERGE := 0.9
const MOST := 160                              ## oldest loose items go first beyond this

var item := ""
var count := 1
var meta := {}
var _wet := false
var _surface := 0.0
var _look_in := 0.0
var _age := 0.0
var _flow := Vector3.ZERO

static func _home(at: Vector3) -> Array:       ## [parent node, structure or null]
	var m := Sim.sample(at)
	if m.structure and m.structure.kind == "sub" and m.structure.body is Node3D and is_instance_valid(m.structure.body): return [m.structure.body, m.structure]
	var w: Node = Game.world if Game.world and is_instance_valid(Game.world) else null
	if w == null and Game.player and is_instance_valid(Game.player): w = Game.player.get("_home")
	return [w, null]

static func spawn(id: String, n: int, at: Vector3, vel := Vector3.ZERO, meta_ := {}) -> ItemDrop:
	var home := _home(at)
	if home[0] == null or n <= 0: return null
	var tree: SceneTree = (home[0] as Node).get_tree()
	if meta_.is_empty():                       # top up a heap that is already there
		for o in tree.get_nodes_in_group("item_drop"):
			if o is ItemDrop and o.item == id and o.meta.is_empty() and not o.is_queued_for_deletion() and o.global_position.distance_to(at) < MERGE: o.count += n; o.sleeping = false; return o
	var all := tree.get_nodes_in_group("item_drop")
	if all.size() >= MOST:
		for o in all:
			if o is ItemDrop and o.item != "crate" and o.meta.is_empty(): o.queue_free(); break
	var d := ItemDrop.new(); d.item = id; d.count = n; d.meta = meta_.duplicate(true)
	home[0].add_child(d); d.global_position = at; d.linear_velocity = vel
	d.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4)); d.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	if home[1]: d._stow_aboard()
	return d

## Everything a dead diver carried, in one case.
static func spawn_crate(slots: Array, at: Vector3) -> ItemDrop: return spawn("crate", 1, at, Vector3.ZERO, {"slots": slots})

func _ready() -> void:
	add_to_group("item_drop"); collision_layer = Defs.L_ITEM; collision_mask = Defs.L_SOLID
	var crate := item == "crate"
	mass = 14.0 if crate else 2.0; linear_damp = 0.1; angular_damp = 0.8; can_sleep = true; continuous_cd = true
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(0.62, 0.40, 0.42) if crate else Vector3(0.18, 0.12, 0.16); c.shape = b; add_child(c)
	var pick := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = 0.09; pick.shape = s
	if not crate: add_child(pick)
	var n := MeshInstance3D.new(); n.mesh = _crate_mesh() if crate else Items3D.mesh(item); n.visibility_range_end = 60.0 if not crate else 0.0; add_child(n)
	if item.begins_with("bottle"): n.rotation_degrees.z = 90.0
	if crate:
		var l := OmniLight3D.new(); l.position.y = 0.30; l.light_color = Color(1.0, 0.62, 0.2); l.omni_range = 5.0; l.light_energy = 1.2; add_child(l); add_to_group("crates")

static var _crate: ArrayMesh
static func _crate_mesh() -> ArrayMesh:
	if _crate: return _crate
	var k := MeshKit.new(); k.box(Vector3(0.62, 0.36, 0.42), Vector3.ZERO, "paint_orange", 0.03).box(Vector3(0.63, 0.03, 0.43), Vector3(0, 0.075, 0), "paint_dark", 0.008)
	for x: float in [-0.24, 0.24]: k.box(Vector3(0.05, 0.38, 0.44), Vector3(x, 0, 0), "steel_dark", 0.010).box(Vector3(0.05, 0.08, 0.02), Vector3(x, 0.075, 0.225), "steel", 0.005)
	k.tube(PackedVector3Array([Vector3(-0.09, 0.18, 0), Vector3(-0.09, 0.23, 0), Vector3(0.09, 0.23, 0), Vector3(0.09, 0.18, 0)]), 0.012, "rubber").box(Vector3(0.20, 0.10, 0.004), Vector3(0, -0.06, 0.211), "paint_white", 0.0)
	k.cyl(0.018, 0.04, Vector3(0.17, 0.20, 0.1), "brass").sphere(0.020, Vector3(0.17, 0.225, 0.1), Mats.glow(Color(1.0, 0.55, 0.15), 4.0), 10)
	_crate = k.mesh()
	return _crate

## Inside a moving hull: put it on the floor and freeze it, so it travels with its parent.
func _stow_aboard() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; freeze = true; linear_velocity = Vector3.ZERO
	var up := (get_parent() as Node3D).global_basis.y.normalized(); var from := global_position
	await get_tree().physics_frame
	if not is_inside_tree(): return
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - up * 4.0, Defs.L_STRUCTURE | Defs.L_DEVICE))
	rotation = Vector3(0, rotation.y, 0)
	if not h.is_empty(): global_position = (h.position as Vector3) + up * (0.20 if item == "crate" else 0.07)

func _physics_process(dt: float) -> void:
	if freeze: return
	_age += dt
	if sleeping and _age > 2.0: return
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = 0.2; var m := Sim.sample(global_position); _wet = m.wet; _surface = m.surface_y
		_flow = Ocean.current(global_position, Sim.time) * 0.25 if m.comp == null and _wet else Vector3.ZERO
		var under := WorldGen.height(global_position.x, global_position.z)          # terrain may not have loaded below it yet
		if m.comp == null and global_position.y < under - 1.0: global_position.y = under + 0.3; linear_velocity = Vector3.ZERO
	if not _wet: gravity_scale = 1.0; linear_damp = 0.1; return
	linear_damp = 1.6; angular_damp = 2.0
	if item in FLOATS:
		var dive := clampf((_surface - global_position.y) * 4.0, 0.0, 1.0); gravity_scale = lerpf(1.0, -0.12, dive)
	else: gravity_scale = 0.22
	if _flow != Vector3.ZERO and linear_velocity.length() > 0.15: apply_central_force(_flow * mass)

# ---- picking up
func interact_info(_player: Node) -> Dictionary:
	if item == "crate":
		var n := 0
		for s: Dictionary in meta.get("slots", []): n += int(s.get("count", 0))
		return {"title": "Your gear", "lines": ["%d items" % n], "actions": [{"action": "interact", "text": "Take everything"}]}
	var lines: Array = []
	if meta.has("mix"): lines.append("%s, %s" % [Suit.mix_name(meta.mix), Fmt.bar(_bottle_kpa())])
	return {"title": Registry.item_name(item) + (" x %d" % count if count > 1 else ""), "lines": lines, "actions": [{"action": "interact", "text": "Pick up"}]}

func _bottle_kpa() -> float: return GasMix.from_data(meta.mix).pressure(float(Registry.item(item).get("litres", 12.0)) / 1000.0)

func interact(player: Node, action: String) -> void:
	if action != "interact" or is_queued_for_deletion(): return
	var inv: Inventory = player.inventory
	if item == "crate": _empty_into(inv); return
	var left := inv.add(item, count, meta)
	if left < count: Events.item_gained.emit(item, count - left); Sfx.play("pickup", global_position)
	count = left
	if count <= 0: queue_free()
	else: Events.toast.emit("Pockets full.", "warn")

func _empty_into(inv: Inventory) -> void:
	var rest: Array = []; var took := false
	for s: Dictionary in meta.get("slots", []):
		var left := inv.add(s.id, s.count, s.get("meta", {}))
		if left < int(s.count): took = true; Events.item_gained.emit(s.id, int(s.count) - left)
		if left > 0: s.count = left; rest.append(s)
	if took: Sfx.play("pickup", global_position)
	meta.slots = rest
	if rest.is_empty(): queue_free()
	else: Events.toast.emit("Pockets full. The rest stays in the case.", "warn")

func scan_info() -> Dictionary:
	var d := Registry.item(item)
	return {"id": item, "title": "Your gear" if item == "crate" else d.get("name", item), "text": d.get("desc", "")}

# ---- saving
func to_data() -> Dictionary:
	var m := Sim.sample(global_position); var s := m.structure if m.structure and m.structure.kind == "sub" else null
	return {"id": item, "n": count, "meta": meta.duplicate(true), "pos": s.to_local(global_position) if s else global_position, "sub": s.uid if s else 0, "yaw": rotation.y}
static func from_data(d: Dictionary) -> void:
	var s: Structure = Sim.structures.get(d.get("sub", 0)); var o := spawn(d.id, d.n, s.to_world(d.pos) if s else d.pos, Vector3.ZERO, d.meta)
	if o: o.rotation = Vector3(0, d.yaw, 0); o.angular_velocity = Vector3.ZERO
