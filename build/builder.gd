extends Node3D
## The build tool. UI and hotbar call select(kind, id, tier); this node does the aiming, the preview, the checks and the paying.
##   select("panel", "hull")   select("device", "battery_small")   select("line", "gas", 0)   select("remove", "")
##   select("set", "set_room") places a ready-made room (build/tool_set.gd); add_job(job) lets one of Sets build itself, saved with the game
##   cancel()   active   hint: {title, valid, reason, cost (text), cost_items, state (0 ok, 1 warning, 2 no), hold (0..1), count, lines}
## Big machines (Assembly) go down as a frame with a click and whole with a hold, the other way round with Quick building.
## Everything is paid from the pockets first, then from the lockers of the base or boat beside: can_pay, pay, missing, have, stores.
## Primary places (hold and drag for rows and rooms), secondary steps back, "rotate" turns, "alt_interact" switches plate / room.
const Base := preload("res://build/tool_base.gd")
const DeviceNode := preload("res://build/device_node.gd")
const Progress := preload("res://data/items/progress.gd")
const TOOLS := {"panel": "res://build/tool_panel.gd", "device": "res://build/tool_device.gd", "line": "res://build/tool_line.gd", "remove": "res://build/tool_remove.gd", "set": "res://build/tool_set.gd"}
const REACH := 8.0
const HOTBAR := 8                                 ## player slots 0-7
const CONFIRM := 0.8                              ## seconds to hold when something bad would happen
const RISE := 1.2                                 ## seconds a machine built whole takes to go together
const FIDDLY := 3                                 ## after so many machines by hand, say once that there is a quicker way
const COLORS: Array[Color] = [Color("8fd89f"), Color("f0b63a"), Color("ef5040")]

signal changed()                                  ## selection changed

var active := false
var kind := ""
var id := ""
var tier := 0
var hint := {}
var aim_override: Array = []                      ## [from, dir] in world space, for tests and remote views
var loose := {}                                   ## "uid key" of frames left behind by a removed plate: they were never paid for

var jobs: Array = []                              ## sets under construction, see Sets.begin()

var _rising: Array = []                           ## machines built whole that are still going together: [structure uid, device uid, seconds left]
var _parts := 0.0                                 ## share of the next part of the jobs
var _tool: Base
var _held := 0.0                                  ## confirmation progress
var _need_release := true
var _last: Array = []
var _flashes: Array = []
static var _ghost: Array[ShaderMaterial] = []

func _ready() -> void:
	set_physics_process(false)
	Events.game_saving.connect(func(d: Dictionary) -> void: d["builder"] = {"loose": loose.keys(), "jobs": jobs.duplicate(true), "rising": _rising.duplicate(true)})
	Events.game_loading.connect(func(d: Dictionary) -> void:
		loose.clear(); _rising = ((d.get("builder", {}) as Dictionary).get("rising", []) as Array).duplicate(true); jobs = ((d.get("builder", {}) as Dictionary).get("jobs", []) as Array).duplicate(true)
		for k: String in (d.get("builder", {}) as Dictionary).get("loose", []): loose[k] = true)
	Events.assembly_finished.connect(_on_assembled)
	Events.structure_removed.connect(func(_s: Structure) -> void: if active: var l := _last; cancel(); select.callv(l))

# ------------------------------------------------------------------------------------------------- selection
func select(kind_: String, id_: String, tier_ := 0) -> void:
	_drop_tool()
	if not TOOLS.has(kind_) or (kind_ == "panel" and Registry.panel(id_).is_empty()) or (kind_ == "device" and Registry.device(id_).is_empty()) or (kind_ == "line" and not Line.TIERS.has(id_)) or (kind_ == "set" and not (Sets.NAMES.has(id_) and ResourceLoader.exists(TOOLS["set"]))):
		push_warning("builder: unknown part %s %s" % [kind_, id_]); active = false; hint = {}; return
	if kind_ in ["panel", "device"] and Progress.locked(id_):
		active = false; hint = {}; _last = []; Events.toast.emit(Progress.lock_line(id_), "bad"); return
	kind = kind_; id = id_; tier = clampi(tier_, 0, Line.TIERS[id_].size() - 1) if kind_ == "line" else tier_
	_tool = load(TOOLS[kind]).new(); _tool.b = self; _tool.id = id; _tool.tier = tier; _tool.start()
	active = true; _need_release = true; _held = 0.0; _last = [kind, id, tier]
	hint = {"title": title(), "valid": false, "state": Base.BAD, "reason": "", "cost": "", "cost_items": {}, "lines": [], "hold": 0.0, "count": 0}
	set_physics_process(true); changed.emit()
	if not _take_in_hand():                         # the part waits until the builder is in hand
		active = false; hint = {}; _drop_tool(); set_physics_process(false)
		Events.toast.emit("Take the builder in hand to place it." if _carried() >= 0 else "You are not carrying a builder.", "info")

func cancel() -> void:
	_drop_tool(); active = false; hint = {}; kind = ""; id = ""
	set_physics_process(false); changed.emit()
## The hand picked the builder up again: go on with the part from before.
func equip(_player: Node = null) -> void:
	if not active and not _last.is_empty(): select.callv(_last)

func _drop_tool() -> void:
	if _tool: _tool.stop(); _tool.b = null; _tool = null
func _exit_tree() -> void: _drop_tool()

func title() -> String:
	match kind:
		"panel": return Registry.panel(id).get("name", id)
		"device": return Registry.device(id).get("name", id)
		"line": return Line.TIERS[id][tier].name
		"set": return Sets.title(id)
	return "Take apart"

## Choosing a part while something else is in hand puts the builder in hand. One in the pockets comes up to the hotbar first:
## into a free slot, else in place of what is in hand. False when there is none, or the hands are busy (at a helm).
func _take_in_hand() -> bool:
	var p := Game.player
	if p == null or not p.has_method("select_slot") or not "inventory" in p or _holding(): return true
	var at := _carried()
	if at < 0: return false
	var inv: Inventory = p.inventory
	if at >= HOTBAR:
		var to: int = p.held_slot
		for i in mini(HOTBAR, inv.slots.size()):
			if inv.slots[i].is_empty(): to = i; break
		inv.move(at, inv, to); at = to
	p.select_slot(at)
	return _holding()
## Slot of the first builder the player carries, hotbar first; -1 if none.
func _carried() -> int:
	var p := Game.player
	if p == null or not "inventory" in p: return -1
	var slots: Array[Dictionary] = (p.inventory as Inventory).slots
	for i in slots.size():
		if slots[i].get("id", "") == "builder": return i
	return -1
func _holding() -> bool:
	var p := Game.player
	return p == null or not p.has_method("held") or (p.held() as Dictionary).get("id", "") == "builder"

# ------------------------------------------------------------------------------------------------- every tick
func _physics_process(dt: float) -> void:
	var p := Game.player; var act: bool = p != null and p.has_method("can_act") and p.can_act() and _holding()
	if p == null and aim_override.is_empty(): return
	if not act: _need_release = true               # a click on a menu is not a click on the seabed
	step(dt, {"off": not act, "primary": act and p.pressed("primary"), "just": act and p.just_pressed("primary"), "rotate": act and p.just_pressed("rotate"), "alt": act and p.just_pressed("alt_interact"), "back": act and p.just_pressed("secondary")})

## One tick with explicit buttons {primary, just, rotate, alt, back}. off: the hands are busy, so a button that comes up was not let go.
func step(dt: float, input: Dictionary) -> void:
	if not active: return
	if _need_release:
		_need_release = input.get("primary", false); input["primary"] = false; input["just"] = false
	if input.get("back", false):
		_held = 0.0
		if not _tool.back(): _last = []; Sfx.play("ui_close"); cancel(); return
		Sfx.play("ui_click")
	_tool.tick(_aim(), input, dt)

func _aim() -> Dictionary:
	var from := Vector3.ZERO; var dir := Vector3.FORWARD; var p := Game.player
	if not aim_override.is_empty(): from = aim_override[0]; dir = (aim_override[1] as Vector3).normalized()
	elif p.has_method("eye_pos"): from = p.eye_pos(); dir = p.look_dir()
	else: from = p.camera.global_position; dir = -p.camera.global_basis.z
	return {"from": from, "dir": dir, "hit": ray(from, dir, Defs.L_TERRAIN | Defs.L_STRUCTURE)}
## Ray cast; adds "t" (distance), "view" (StructureView or null).
func ray(from: Vector3, dir: Vector3, mask: int, reach := REACH) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach, mask)
	if Game.player is CollisionObject3D: q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty(): h["t"] = from.distance_to(h.position); h["view"] = StructureView.of(h.collider)
	return h
## First thing inside a box, or null. Used to keep parts out of machines, rocks and people.
func occupant(xf: Transform3D, size: Vector3, mask: int, skip: Array[RID] = []) -> Node:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _sized(size); q.transform = xf; q.collision_mask = mask; q.exclude = skip; q.margin = 0.0
	for r in get_world_3d().direct_space_state.intersect_shape(q, 1): return r.collider
	return null
var _box := BoxShape3D.new()
func _sized(size: Vector3) -> BoxShape3D: _box.size = size.max(Vector3.ONE * 0.02); return _box

## True once the button was held long enough in a warning state.
func confirm(input: Dictionary, dt: float) -> bool:
	if not input.get("primary", false): _held = 0.0; return false
	_held += dt; hint["hold"] = clampf(_held / CONFIRM, 0.0, 1.0)
	if _held < CONFIRM: return false
	_held = 0.0; _need_release = true
	return true

func show_hint(state: int, reason: String, cost: Dictionary, lines: Array, count := 1, title_ := "") -> void:
	hint = {"title": title_ if title_ != "" else title(), "valid": state != Base.BAD, "state": state, "reason": reason, "cost": "" if Game.creative or cost.is_empty() else Fmt.cost(cost),
		"cost_items": {} if Game.creative else cost, "lines": lines, "count": count, "hold": clampf(_held / CONFIRM, 0.0, 1.0)}

# ------------------------------------------------------------------------------------------------- parts and pockets
func _pockets() -> Inventory: return Game.player.inventory if Game.player and "inventory" in Game.player else null
## Lockers and racks that pay too: those of the base or boat the player is in, or stands within Stores.NEAR of.
func stores() -> Array[Inventory]:
	var none: Array[Inventory] = []; var p := Game.player
	return Stores.near(p.global_position) if p and is_instance_valid(p) and p.is_inside_tree() else none
func have(item: String) -> int: return Stores.count(_pockets(), stores(), item)
func can_pay(cost: Dictionary) -> bool: return Game.creative or Stores.missing(_pockets(), stores(), cost).is_empty()
func pay(cost: Dictionary) -> bool: return Game.creative or Stores.pay(_pockets(), stores(), cost)
func give(cost: Dictionary) -> void:
	if Game.creative or Game.player == null: return
	for i: String in cost:
		if cost[i] <= 0: continue
		if Game.player.has_method("give"): Game.player.give(i, cost[i])
		else: _pockets().add(i, cost[i])
## "Need 6 more steel plate."
func missing(cost: Dictionary) -> String:
	var out := []; var short := Stores.missing(_pockets(), stores(), cost)
	for i: String in short: out.append("%d more %s" % [short[i], Registry.item_name(i).to_lower()])
	return "Need " + ", ".join(out)
static func times(cost: Dictionary, n: int) -> Dictionary:
	var o := {}
	for i in cost: o[i] = cost[i] * n
	return o
static func merge(into: Dictionary, cost: Dictionary) -> void:
	for i in cost: into[i] = into.get(i, 0) + cost[i]

func frame_id(s: Structure, k: Vector4i) -> String: return "%d %s" % [s.uid, k]
## What taking this plate off gives back. A frame that was left by the sea is worth nothing, nor is a plate a ready-made room has already paid back.
func panel_value(s: Structure, k: Vector4i) -> Dictionary:
	var p: Panel3 = s.panels.get(k)
	if p and not jobs.is_empty() and jobs.any(func(j: Dictionary) -> bool: return j.get("s", 0) == s.uid and (j.get("swap", []) as Array).has(k)): return {}
	if p == null or (p.type == "frame" and loose.has(frame_id(s, k))): return {}
	return p.def.get("cost", {})

func built(what: String, part: String, s: Structure, _at: Vector3) -> void: Events.built.emit(what, part, s)     # the sound comes with the event

## Building a machine whole: {parts: [one item per socket], pay: {everything it takes, those parts among it}}.
## Standard parts that lie in the pockets or lockers are used, the others are paid as what they are made of. Parts from wrecks stay where they are.
func whole(device_id: String) -> Dictionary:
	var parts := Assembly.standard_fit(device_id)
	if Game.creative: return {"parts": parts, "pay": {}}
	var bill := Assembly.whole_bill(device_id, _pockets(), stores()); var cost: Dictionary = bill.cost
	for p: String in bill.parts: cost[p] = int(cost.get(p, 0)) + 1
	return {"parts": parts, "pay": cost}
## A part from a wreck that would do this machine good and lies in the pockets or lockers, "" if there is none.
func treasure(device_id: String) -> String:
	for v: Inventory in ([_pockets()] if _pockets() else []) + stores():
		for e in v.slots: if not e.is_empty() and Assembly.is_salvage(e.id) and Assembly.part_type(e.id) in Assembly.slots(device_id) and DeviceNode.helps(device_id, e.id): return e.id
	return ""
## Stands the paid machine up as a frame; with parts it then goes together by itself. They are all in it from the first moment, so nothing
## can get lost on the way: what the player sees arriving one by one is only the picture.
func stand(s: Structure, device_id: String, xf: Transform3D, parts: Array[String] = []) -> Device:
	var d := s.add_device(device_id, xf)
	if not parts.is_empty() and Assembly.quick(): Events.assembly_finished.emit(d); return d      # quick is quick: it stands there, as machines did before there were frames
	Assembly.begin(d); var n := DeviceNode.of(d)
	if n: n.drop(parts, RISE)
	for p in parts: Assembly.fit(d, p)
	Sfx.play("frame_down", s.to_world(xf.origin))
	if not parts.is_empty(): _rising.append([s.uid, d.uid, RISE])
	return d
func _rise(dt: float) -> void:
	for e: Array in _rising:
		e[2] -= dt; var q: Structure = Sim.structures.get(e[0]); var n := DeviceNode.of(q.devices.get(e[1])) if q and q.devices.has(e[1]) else null
		if n and e[2] < 0.4: n.close(1.0 - e[2] / 0.4)
	for e: Array in _rising.filter(func(x: Array) -> bool: return x[2] <= 0.0):
		_rising.erase(e); var s: Structure = Sim.structures.get(e[0]); var d: Device = s.devices.get(e[1]) if s else null
		if d == null or d.finished() or not Assembly.missing(d).is_empty(): continue         # taken apart meanwhile
		Assembly.finish(d, false); Sfx.play("casing_shut", d.world_pos(), -5.0)
func _on_assembled(_d: Device) -> void:
	if Game.flags.get("quick_hint", false) or Assembly.quick() or int(Game.flags.get("hand_built", 0)) < FIDDLY: return
	Game.flags["quick_hint"] = true; Events.toast.emit("Too fiddly? Hold the button to build it whole.", "info")

## Ready-made sets go up by themselves, whatever is in hand meanwhile.
func add_job(job: Dictionary) -> void: if not job.is_empty(): jobs.append(job)
func _work(dt: float) -> void:
	_parts += Sets.PARTS_PER_S * dt; var n := int(_parts); _parts -= n
	if n > 0: jobs = jobs.filter(func(j: Dictionary) -> bool: return not Sets.step(j, n))

## Say so when building has just closed a room: it is full of water and needs air.
var _watch := {}
func watch_rooms(s: Structure, before: int) -> void: _watch = {"s": s, "before": before, "left": 12}
func _process(dt: float) -> void:
	if not jobs.is_empty() and Sim.running: _work(dt)
	if not _rising.is_empty(): _rise(dt)
	if _watch.is_empty(): return
	var s: Structure = _watch.s; _watch.left -= 1
	if s._dirty_rooms and _watch.left > 0: return
	if s.compartments.size() > _watch.before:
		for c in s.compartments:
			if c.flooded() and c.mix.total() < 0.01: Events.toast.emit("%s is sealed and full of sea water. Pump it out or blow it down." % c.name, "good"); break
	_watch = {}

# ------------------------------------------------------------------------------------------------- drawing
static func ghost(state: int) -> ShaderMaterial:
	if _ghost.is_empty():
		for c in COLORS: var m := ShaderMaterial.new(); m.shader = load("res://build/ghost.gdshader"); m.set_shader_parameter("tint", c); m.render_priority = 20; _ghost.append(m)
	return _ghost[state]

## The seams of new plates glow for a second. xfs are in structure space.
func flash(s: Structure, mesh: Mesh, xfs: Array) -> void:
	if not s.body is Node3D or xfs.is_empty() or DisplayServer.get_name() == "headless": return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = load("res://build/weld.gdshader"); m.render_priority = 21; n.material_override = m
	s.body.add_child(n)
	var t := n.create_tween(); t.tween_method(func(h: float) -> void: m.set_shader_parameter("heat", h), 1.0, 0.0, 1.1).set_ease(Tween.EASE_IN); t.tween_callback(n.queue_free)
