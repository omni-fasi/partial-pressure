class_name HeavyCrate
extends CharacterBody3D
## A banded crate too heavy to swim with. Fit a lift bag (lift(player), from the lift bag tool or this crate's own use key) and it
## rises off the bottom; take its line and tow it (it slows you down); open it beside a moon pool or a locker of a base.
## For the places that hide them (pois, the town):
##   HeavyCrate.place(parent, floor_point, {"data_tape": 2, "salvage": 6}, "poi_12_crate", "Survey crate")
## loot is item id -> count, or an Array of slots {id, count, meta}; a "blueprint" key in the Dictionary is learned when it opens.
## A salvage part too heavy to carry (loot is that one item) is the same thing without the crate: it shows itself, hangs where it was
## unbolted until a bag takes it, and by a moon pool, a locker or the yard it becomes the item (docs/ROUND4.md 4C).
## Give a stable crate_id and GearWorld keeps what happened to it (raised, towed away, opened) across streaming and saves.
## While moved() is true the crate is not where it was placed: do not free it when its place streams out.

signal opened(crate: HeavyCrate)

enum { REST, LIFTED, OPEN, GONE }
const NET_KG := 45.0                          ## weight in the water: about what a diver can no longer swim with
const SIZE := Vector3(1.0, 0.62, 0.7)
const LINE := 3.2                             ## tow line
const HOVER := 1.8                            ## height off the bottom a raised crate trims itself to
const TOW_SPEED := 1.5                        ## the fastest a swimmer can drag it, m/s
const TOW_SPEED_SCOOTER := 2.6
const SPARE := 1.15                           ## gas over neutral when the bag is filled, so it lifts off
const BASE_REACH := 9.0                       ## a moon pool or a locker this close counts as home
const BOAT_REACH := 14.0                      ## a boat cannot always get right down beside a wreck
const WAKE_RANGE := 70.0                      ## further from the diver a crate at rest is left alone
const FLOOR_MASK := Defs.L_TERRAIN | Defs.L_STRUCTURE

var crate_id := ""
var part := ""                                ## the item id when this is a heavy salvage part
var hanging := false                          ## off its bolts but not yet on a bag: it stays put
var _home_in := 0.0
var title := "Heavy crate"
var loot: Variant = {}
var state := REST
var bag_mol := 0.0                            ## gas in the lift bag
var home_pos := Vector3.INF                   ## where it was placed (centre)
var towed_by: Node3D
var _floor := -INF
var _floor_in := 0.0
var _bag: Node3D
var _lid: Node3D
var _rope: MeshInstance3D
var _sling: Node3D
var _vent_in := 0.0
var _slipped := false
var _rehoming := false                        ## moving to GearWorld: its state goes along, nothing to store or restore

## The crate with this id that is in the sea now, or null.
static func live(id: String) -> HeavyCrate:
	if id == "" or GearWorld.it == null or not GearWorld.it.is_inside_tree(): return null
	for n in GearWorld.it.get_tree().get_nodes_in_group("liftable"):
		if n is HeavyCrate and (n as HeavyCrate).crate_id == id and not n.is_queued_for_deletion(): return n
	return null

## Puts a crate on the bottom at `floor_point`. Returns it, already in the tree. A crate with this id that was towed away and is still
## in the sea is returned as it is, never doubled.
static func place(parent: Node, floor_point: Vector3, loot_: Variant = {}, id := "", title_ := "") -> HeavyCrate:
	var there := live(id)
	if there: return there
	var c := HeavyCrate.new(); c.crate_id = id; c.loot = loot_; c.part = _part_of(loot_)
	if title_ != "": c.title = title_
	c.home_pos = floor_point + Vector3(0, SIZE.y * 0.5, 0)
	parent.add_child(c); c.global_position = c.home_pos
	if GearWorld.it and id != "" and GearWorld.it.crates.has(id): c.apply_state(GearWorld.it.crates[id])
	return c

static func _part_of(l: Variant) -> String:
	if l is Dictionary and (l as Dictionary).size() == 1:
		var id := String((l as Dictionary).keys()[0])
		var d := Registry.item(id)
		if d.get("cat", "") == "part" and d.get("heavy", false): return id
	return ""

static func shell(k: MeshKit, m: Callable) -> void:
	var h := SIZE * 0.5
	k.box(SIZE - Vector3(0.04, 0.10, 0.04), Vector3(0, -0.05, 0), m.call("tint:paint_white:5d6a5c"), 0.02)
	k.box(Vector3(SIZE.x, 0.03, SIZE.z), Vector3(0, -h.y + 0.015, 0), m.call("rust"), 0.008)
	for x: float in [-0.36, 0.36]:
		k.box(Vector3(0.05, SIZE.y - 0.08, SIZE.z + 0.012), Vector3(x, -0.04, 0), m.call("steel_dark"), 0.006)
		k.box(Vector3(0.05, 0.012, SIZE.z + 0.012), Vector3(x, -h.y + 0.04, 0), m.call("rust"), 0.004)
	for c: Vector3 in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(-1, -1, 1), Vector3(1, -1, 1)]: k.box(Vector3(0.07, 0.07, 0.07), Vector3(c.x * (h.x - 0.03), c.y * (h.y - 0.03), c.z * (h.z - 0.03)), m.call("hazard"), 0.01)
	k.box(Vector3(0.36, 0.16, 0.004), Vector3(0, -0.06, h.z - 0.015), m.call("paint_white"), 0.002).box(Vector3(0.36, 0.035, 0.005), Vector3(0, 0.005, h.z - 0.014), m.call("paint_orange"), 0.001)
	k.box(Vector3(0.22, 0.022, 0.0055), Vector3(-0.05, -0.08, h.z - 0.013), m.call("paint_dark"), 0.001).box(Vector3(0.12, 0.022, 0.0055), Vector3(0.09, -0.115, h.z - 0.013), m.call("paint_dark"), 0.001)
	for x: float in [-0.36, 0.36]: for z: float in [-0.24, 0.24]: k.ring(0.028, 0.008, Vector3(x, h.y - 0.02, z), m.call("brass"), Vector3(0, 0, 90), 12, 6)

static func lid_shell(k: MeshKit, m: Callable) -> void:
	k.box(Vector3(SIZE.x - 0.02, 0.07, SIZE.z - 0.02), Vector3(0, 0.035, SIZE.z * 0.5 - 0.01), m.call("tint:paint_white:56614f"), 0.015)
	for x: float in [-0.36, 0.36]: k.box(Vector3(0.05, 0.075, SIZE.z), Vector3(x, 0.035, SIZE.z * 0.5 - 0.01), m.call("steel_dark"), 0.006)
	k.box(Vector3(0.10, 0.04, 0.05), Vector3(0, 0.03, SIZE.z - 0.005), m.call("brass"), 0.006)

## The bag, full size. Scaled down while it holds less gas.
static func bag_shell(k: MeshKit, m: Callable) -> void:
	var p := PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.20, 0.05), Vector2(0.29, 0.20), Vector2(0.32, 0.40), Vector2(0.28, 0.58), Vector2(0.17, 0.70), Vector2(0.0, 0.74)])
	k.lathe(p, Vector3.ZERO, m.call("tint:paint_white:f0b22a"), Vector3.ZERO, 20, true)
	k.cyl(0.322, 0.03, Vector3(0, 0.40, 0), m.call("paint_orange"), Vector3.ZERO, 20, 0.0).cyl(0.06, 0.04, Vector3(0, 0.0, 0), m.call("rubber"), Vector3.ZERO, 12, 0.006)
	k.cyl(0.022, 0.06, Vector3(0.22, 0.62, 0), m.call("brass"), Vector3(0, 0, -40), 10, 0.004)

## The meshes are modelled once and shared by every crate. The pois system calls warm() while the game loads.
static var _parts := {}
static func warm() -> void: for id: String in ["shell", "lid", "sling", "slings", "bag", "rope"]: _mesh_of(id)
static func _mesh_of(id: String) -> Mesh:
	if _parts.has(id): return _parts[id]
	var k := MeshKit.new(); var out: Mesh
	match id:
		"shell": shell(k, ToolShapes.world)
		"lid": lid_shell(k, ToolShapes.world)
		"bag": bag_shell(k, ToolShapes.world)
		"sling":
			for x: float in [-0.36, 0.36]: for z: float in [-0.24, 0.24]: k.tube(PackedVector3Array([Vector3(x, SIZE.y * 0.5 - 0.02, z), Vector3(0, SIZE.y * 0.5 + 0.55, 0)]), 0.012, "rubber_orange", 6, 0.0)
			k.ring(0.04, 0.01, Vector3(0, SIZE.y * 0.5 + 0.57, 0), "steel", Vector3(90, 0, 0), 14, 6)
		"slings":                                    # two straps round a bare part, up to the same ring
			for x: float in [-0.14, 0.14]:
				k.tube(PackedVector3Array([Vector3(x, -0.2, -0.16), Vector3(x, 0.14, -0.2), Vector3(0, SIZE.y * 0.5 + 0.55, 0), Vector3(x, 0.14, 0.2), Vector3(x, -0.2, 0.16), Vector3(x, -0.2, -0.16)]), 0.014, "rubber_orange", 6, 0.0)
			k.ring(0.04, 0.01, Vector3(0, SIZE.y * 0.5 + 0.57, 0), "steel", Vector3(90, 0, 0), 14, 6)
		"rope":
			var rc := CylinderMesh.new(); rc.top_radius = 0.006; rc.bottom_radius = 0.006; rc.height = 1.0; rc.radial_segments = 6; rc.rings = 1
			rc.cap_top = false; rc.cap_bottom = false; rc.material = Mats.get_mat("rubber_orange"); out = rc
	if out == null: out = k.mesh()
	_parts[id] = out
	return out
static func _part(id: String) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = _mesh_of(id)
	if id == "sling": n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _ready() -> void:
	add_to_group("liftable"); collision_layer = Defs.L_DEVICE; collision_mask = FLOOR_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING; safe_margin = 0.02
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = SIZE; c.shape = b; add_child(c)
	_lid = Node3D.new(); _lid.position = Vector3(0, SIZE.y * 0.5 - 0.05, -SIZE.z * 0.5 + 0.01); add_child(_lid)
	_sling = Node3D.new(); add_child(_sling)
	if part == "":
		add_child(_part("shell")); _lid.add_child(_part("lid")); _sling.add_child(_part("sling"))
	else:
		var m := MeshInstance3D.new(); m.mesh = PartArt.mesh(part); m.name = "Part"; add_child(m)
		_sling.add_child(_part("slings"))
	_bag = Node3D.new(); _bag.position = Vector3(0, SIZE.y * 0.5 + 0.58, 0); add_child(_bag)
	_bag.add_child(_part("bag"))
	_rope = _part("rope"); _rope.top_level = true; _rope.visible = false; _rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_rope)
	if home_pos == Vector3.INF: home_pos = global_position
	_show()

func _enter_tree() -> void:
	if GearWorld.it and crate_id != "" and GearWorld.it.crates.has(crate_id) and is_node_ready() and not _rehoming: apply_state(GearWorld.it.crates[crate_id])
func _exit_tree() -> void:
	if GearWorld.it and crate_id != "" and not _rehoming: GearWorld.it.crates[crate_id] = to_state()

## A crate on a bag no longer belongs to the place that made it: it moves under GearWorld, which never streams out.
func _rehome() -> void:
	var gw := GearWorld.it
	if gw == null or not gw.is_inside_tree() or get_parent() == gw: return
	_rehoming = true; reparent(gw, true); _rehoming = false

# ---- gas -------------------------------------------------------------------------------------------------------------
## mol of gas that makes the crate exactly weightless at height y.
static func neutral_mol(y: float) -> float: return NET_KG / Defs.RHO * Ocean.pressure(y) / (Defs.R * Ocean.temperature(y))
## mol a fill costs here.
func gas_needed() -> float: return neutral_mol(global_position.y) * SPARE
## mol the diver's active bottle can still push into a bag at pressure p (a regulator needs a little over ambient).
static func bottle_free(pl: Player, p: float) -> float:
	var s := pl.suit; var slot := s.active_tank; var a: Array = (s.gear[slot] as Dictionary).get("meta", {}).get("mix", [])
	var v := s.bottle_volume(slot)
	if a.is_empty() or v <= 0.0: return 0.0
	return maxf(0.0, s.bottle_kpa(slot) - p - 100.0) * v / (Defs.R * float(a[5]))
## Takes up to `mol` from the active bottle. Returns what it got.
static func draw_gas(pl: Player, mol: float, p: float) -> float:
	var s := pl.suit; var slot := s.active_tank; var a: Array = (s.gear[slot] as Dictionary).get("meta", {}).get("mix", [])
	var got := minf(mol, bottle_free(pl, p))
	if got <= 0.0 or a.is_empty(): return 0.0
	var t: float = a[0] + a[1] + a[2] + a[3] + a[4]
	var f := maxf(0.0, 1.0 - got / maxf(t, 1e-9))
	for i in Defs.GAS_COUNT: a[i] = float(a[i]) * f
	return got

## Fits a lift bag from the diver's pockets and fills it from their active bottle. False (and a toast) when it cannot.
func lift(by: Node) -> bool:
	var pl := by as Player
	if pl == null or state == OPEN or state == GONE: return false
	if state == LIFTED: _say("It already has a bag on it."); return false
	if pl.inventory.count("lift_bag") <= 0: _say("You need a lift bag."); return false
	var p := Ocean.pressure(global_position.y); var need := gas_needed()
	if bottle_free(pl, p) < need: _say("Not enough gas in %s to fill the bag here." % Suit.SLOT_NAMES.get(pl.suit.active_tank, "the bottle")); return false
	pl.inventory.remove("lift_bag", 1)
	bag_mol = draw_gas(pl, need, p); state = LIFTED; _slipped = false; hanging = false; global_basis = Basis(Vector3.UP, global_rotation.y)
	Sfx.play("valve", global_position); _bubbles(0.8)
	if pl.suit.bottle_fraction(pl.suit.active_tank) < 0.25: _say("%s is low." % Suit.SLOT_NAMES.get(pl.suit.active_tank, "The bottle"), "warn")
	_rehome(); _wake(); _show()
	return true

## Lets the gas out: the crate settles and the bag comes back to `by`.
func dump_bag(by: Node) -> void:
	if state != LIFTED: return
	release(); bag_mol = 0.0; state = REST; _bubbles(1.2); Sfx.play("valve", global_position)
	if by and by.has_method("give"): by.give("lift_bag", 1)
	_wake(); _show()

func tow(by: Node3D) -> void:
	if state != LIFTED: return
	towed_by = by; _slipped = false; _rope.visible = true; Sfx.play("pickup", global_position)
func release() -> void:
	towed_by = null
	if _rope: _rope.visible = false
func can_lift() -> bool: return state == REST
func moved() -> bool: return not hanging and state == LIFTED or (home_pos != Vector3.INF and global_position.distance_to(home_pos) > 0.5)

# ---- motion ----------------------------------------------------------------------------------------------------------
func _wake() -> void: set_physics_process(true)

func _physics_process(dt: float) -> void:
	if state == OPEN or state == GONE: set_physics_process(false); return
	if towed_by != null and not is_instance_valid(towed_by): release()
	var me := global_position
	if hanging: velocity = Vector3.ZERO; set_physics_process(false); return
	if part != "" and state != GONE:                              # home: it becomes the item by itself
		_home_in -= dt
		if _home_in <= 0.0:
			_home_in = 0.5
			if Game.player and is_instance_valid(Game.player) and base_near().ok: take_in(Game.player); return
	if state == REST and towed_by == null and _far(me): set_physics_process(false); return
	_floor_in -= dt
	if _floor_in <= 0.0: _floor_in = 0.25; _floor = _floor_y(me)
	var rest_y := _floor + SIZE.y * 0.5
	var p := Ocean.pressure(me.y); var t := Ocean.temperature(me.y); var neutral := neutral_mol(me.y)
	if state == LIFTED:
		bag_mol = minf(bag_mol, neutral * 1.12)                 # rising gas expands: the dump valve spills what is over
		var target := rest_y + HOVER
		if towed_by: target = maxf(rest_y + 0.6, towed_by.global_position.y - 0.3)
		if me.y < target - 0.3 and bag_mol < neutral * 1.04 and towed_by is Player:      # deeper: the diver's inflator tops it up
			bag_mol += draw_gas(towed_by as Player, minf(neutral * 1.06 - bag_mol, 4.0 * dt), p)
		var floats := bag_mol >= neutral * 0.97
		var vy := clampf((target - me.y) * 0.9, -0.9, 0.9) if floats else -0.8
		velocity.y = lerpf(velocity.y, vy, 1.0 - exp(-2.0 * dt))
		_vent_in -= dt
		if me.y > target + 0.2 and _vent_in <= 0.0: _vent_in = 1.6; _bubbles(0.35)
		if not floats and not _slipped and towed_by:
			_slipped = true; release(); _say("The bag cannot hold it this deep. Top up your bottle.", "warn")
	else: velocity.y = lerpf(velocity.y, -0.8 if me.y > rest_y + 0.02 else 0.0, 1.0 - exp(-2.0 * dt))
	var flat := Vector3(velocity.x, 0, velocity.z) * exp(-1.4 * dt)
	if towed_by: flat = _tow(me, flat, dt)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	move_and_slide()
	var at := global_position
	if at.y < rest_y - 0.02: global_position.y = rest_y; velocity.y = maxf(velocity.y, 0.0)
	if state == REST and towed_by == null and at.y <= rest_y + 0.03 and flat.length() < 0.05: velocity = Vector3.ZERO; set_physics_process(false)
	_show_bag(p, t)

## Horizontal pull on the line. The diver feels it as a cap on how fast they can swim away from the crate.
func _tow(me: Vector3, flat: Vector3, dt: float) -> Vector3:
	var pp := towed_by.global_position; var d := Vector3(pp.x - me.x, 0, pp.z - me.z); var dist := d.length()
	if dist > LINE * 3.0: release(); _say("The crate's line slipped out of your hand."); return flat
	var want := Vector3.ZERO
	if dist > LINE: want = d / dist * minf((dist - LINE) * 2.4, 4.5)
	flat = flat.lerp(want, 1.0 - exp(-3.0 * dt))
	var pl := towed_by as Player
	if pl and dist > LINE:
		var dir := d / dist; var cap := TOW_SPEED_SCOOTER if pl.hands.scooter_active() else TOW_SPEED
		var away := pl.velocity.dot(dir)
		if away > cap: pl.velocity -= dir * (away - cap) * 0.5
	return flat

func _far(me: Vector3) -> bool:
	var pl: Node3D = Game.player as Node3D if is_instance_valid(Game.player) else null
	return pl == null or not is_instance_valid(pl) or pl.global_position.distance_to(me) > WAKE_RANGE

func _floor_y(me: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(me, me - Vector3(0, 60, 0), FLOOR_MASK, [get_rid()]))
	var ground := -INF if _in_cave(me) else WorldGen.height(me.x, me.z)
	if not h.is_empty(): return maxf((h.position as Vector3).y, ground)
	return ground if ground > -INF else me.y - SIZE.y * 0.5
static func _in_cave(p: Vector3) -> bool:
	var caves := Game.sys("caves")
	return caves != null and caves.has_method("inside") and bool(caves.inside(p))

func _process(_dt: float) -> void:
	if towed_by == null or not is_instance_valid(towed_by): return
	var a := global_position + global_basis * Vector3(0, SIZE.y * 0.5 + 0.57, 0); var b := towed_by.global_position + Vector3(0, 0.35, 0)
	GuideLine._stretch(_rope, a, b)

# ---- picture ---------------------------------------------------------------------------------------------------------
func _show() -> void:
	if _lid == null: return
	_lid.rotation = Vector3(-1.9, 0, 0) if state == OPEN else Vector3.ZERO
	_sling.visible = state == LIFTED; _bag.visible = state == LIFTED; _rope.visible = towed_by != null
	_show_bag(Ocean.pressure(global_position.y), Ocean.temperature(global_position.y))
func _show_bag(p: float, t: float) -> void:
	if not _bag.visible: return
	var vol := bag_mol * Defs.R * t / p; var full := NET_KG / Defs.RHO * 1.12
	_bag.scale = Vector3.ONE * clampf(pow(vol / full, 1.0 / 3.0), 0.35, 1.0)
func _bubbles(scale_: float) -> void:
	var fx := Game.sys("fx")
	if fx and fx.has_method("burst"): fx.burst("breath", global_position + Vector3(0, SIZE.y * 0.5 + 1.2, 0), Vector3.UP, scale_)

# ---- opening ---------------------------------------------------------------------------------------------------------
## {ok, locker: Inventory or null}: a moon pool or a locker of a base or boat within BASE_REACH.
func base_near() -> Dictionary:
	var me := global_position; var out := {"ok": false, "locker": null}
	for s: Structure in Sim.structures.values():
		if s.panels.is_empty() and s.devices.is_empty(): continue
		if s.xform.origin.distance_to(me) > 400.0: continue
		var reach := BASE_REACH if s.kind != "sub" else BOAT_REACH
		for d: Device in s.devices.values():
			var sc := String(d.def.get("script", ""))
			if not (sc.contains("locker") or (part != "" and (sc.ends_with("parts_rack.gd") or sc.ends_with("sub_keel.gd")))): continue
			if d.world_pos().distance_to(me) < reach:
				out.ok = true
				if out.locker == null and sc.contains("locker"): out.locker = d.inventory()
		if out.ok: return out
		for k: Vector4i in s.panels:
			if (s.panels[k] as Panel3).type == "moonpool" and s.to_world(Structure.face_center(k)).distance_to(me) < reach: out.ok = true; return out
	return out

## [[id, count, meta], ...] from whatever form the loot came in.
func items() -> Array:
	var out := []
	if loot is Dictionary:
		for id in loot:
			if String(id) == "blueprint": continue
			out.append([String(id), int(loot[id]), {}])
	elif loot is Array:
		for e in loot:
			if e is Dictionary and (e as Dictionary).has("id"): out.append([String(e.id), int(e.get("count", 1)), e.get("meta", {})])
	return out

## A heavy part that has come home: into the pockets, or a locker when they are full. The bag comes back.
func take_in(by: Node) -> bool:
	if part == "" or state == GONE: return false
	var base := base_near()
	if not base.ok: return false
	var pl := by as Player
	if state == LIFTED and by and by.has_method("give"): by.give("lift_bag", 1)
	var where := " It is in your pockets."
	if pl and pl.inventory.add(part, 1) > 0:
		var into: Inventory = base.locker
		if into and into.add(part, 1) == 0: where = " It is in the locker."
		else: pl.give(part, 1); where = ""
	elif pl == null and by and by.has_method("give"): by.give(part, 1)
	release(); bag_mol = 0.0; state = GONE; Sfx.play("stow", global_position)
	if GearWorld.it and crate_id != "": GearWorld.it.crates[crate_id] = to_state()
	_say("%s is home.%s" % [title, where], "good")
	Events.salvage_taken.emit(part, crate_id.get_slice(":", 2))
	queue_free()
	return true

func open_crate(by: Node) -> bool:
	if part != "": return take_in(by)
	if state == OPEN or state == GONE: return false
	var base := base_near()
	if not base.ok: _say("Banded shut. Open it at a base: by a moon pool or a locker."); return false
	var into: Inventory = base.locker; var names := PackedStringArray(); var spill := 0
	for e: Array in items():
		var left: int = e[1]
		if into: left = into.add(e[0], e[1], e[2])
		if left > 0 and by and by.has_method("give"): spill += by.give(e[0], left, e[2])
		names.append("%d %s" % [e[1], Registry.item_name(e[0]).to_lower()])
	if state == LIFTED and by and by.has_method("give"): by.give("lift_bag", 1)
	var bp := String((loot as Dictionary).get("blueprint", "")) if loot is Dictionary else ""
	if bp != "": Game.learn(bp, title)
	release(); bag_mol = 0.0; state = OPEN; Sfx.play("creak_1", global_position); _show()
	var where := " Into the locker." if into else ""
	_say(("Crate opened: %s.%s" % [", ".join(names), where]) if not names.is_empty() else "The crate was empty.", "good")
	opened.emit(self)
	return true

func break_up(by: Node) -> void:
	if state != OPEN: return
	if by and by.has_method("give"): by.give("salvage", 2)
	state = GONE; Sfx.play("remove", global_position)
	if GearWorld.it and crate_id != "": GearWorld.it.crates[crate_id] = to_state()
	queue_free()

# ---- use -------------------------------------------------------------------------------------------------------------
func interact_info(by: Node) -> Dictionary:
	if state == OPEN: return {"title": title + ", open", "lines": ["Empty."], "actions": [{"action": "interact", "text": "Break it up for salvage", "hold": 1.5, "do": "break"}]}
	var pl := by as Player; var lines: Array = []; var acts: Array = []; var first := {}; var second := {}
	if state == REST:
		lines.append("Too heavy to swim with: about %d kg in the water." % int(NET_KG))
		if pl and pl.inventory.count("lift_bag") > 0: first = {"text": "Fit a lift bag", "hold": 1.2, "do": "lift"}
		else:
			lines.append("A lift bag would raise it.")
			if part != "" and not base_near().ok: lines.append("Or stop a boat with a locker close beside it.")
			if part != "" and not Game.known.has("bp_lift_bag"): lines.append("The salvage barge has the drawings.")
	else:
		lines.append("On a lift bag.")
		first = {"text": "Let go of the line", "do": "release"} if towed_by == by else {"text": "Take the line", "do": "tow"}
		second = {"text": "Dump the bag", "do": "dump"}
	if base_near().ok: second = first; first = {"text": "Take it in" if part != "" else "Open it here", "hold": 1.2, "do": "open"}
	else: lines.append("Tow it to a base: a moon pool, a locker or the yard." if part != "" else "Open it at a base: by a moon pool or a locker.")
	if not first.is_empty(): first["action"] = "interact"; acts.append(first)
	if not second.is_empty(): second["action"] = "alt_interact"; acts.append(second)
	return {"title": title, "lines": lines, "actions": acts}

func interact(by: Node, action: String) -> void:
	for a: Dictionary in interact_info(by).actions:
		if a.action != action: continue
		match String(a.get("do", "")):
			"open": open_crate(by)
			"lift": lift(by)
			"tow": tow(by as Node3D)
			"release": release()
			"dump": dump_bag(by)
			"break": break_up(by)
		return

func scan_info() -> Dictionary:
	if part != "": return {"id": "part:" + part, "title": title, "lines": [String(Registry.item(part).get("desc", "")), ["Off its bolts.", "On a lift bag.", "", ""][state]]}
	return {"id": "heavy_crate", "title": title, "lines": ["Steel crate, banded shut.", "About %d kg in the water." % int(NET_KG), ["On the bottom.", "On a lift bag.", "Opened.", ""][state]]}

func _say(text: String, kind := "info") -> void: Events.toast.emit(text, kind)

# ---- saving ----------------------------------------------------------------------------------------------------------
## A crate that has left its place carries all it needs to be put back without it.
func to_state() -> Dictionary:
	var d := {"pos": global_position, "state": state, "bag": bag_mol}
	if hanging: d["hang"] = true
	if moved() and state != GONE: d["loot"] = loot; d["home"] = home_pos; d["title"] = title; d["yaw"] = rotation.y
	return d
func apply_state(d: Dictionary) -> void:
	state = int(d.get("state", REST)); bag_mol = float(d.get("bag", 0.0)); towed_by = null
	if state == GONE: queue_free(); return
	if d.get("pos") is Vector3: global_position = d.pos
	if d.has("yaw"): rotation.y = float(d.yaw)
	hanging = bool(d.get("hang", false))
	if is_node_ready(): _show()
	_wake()
