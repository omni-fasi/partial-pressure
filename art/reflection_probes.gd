extends Node3D
## Box-projected (parallax-corrected) reflection probes fitted to the rooms of every structure: the base, submarines, site and town
## buildings. A room is cut into a few boxes of whole cells; each box gets one interior ReflectionProbe that captures the room once
## (its own lamps, walls and machines, never the sea) and then lights it: reflections on metal and wet floors land where the walls
## really are, and the room's ambient light is the bounce of its own lamps instead of the blue of the sea.
## A probe is captured again when its room changes shape, a lamp in it switches or dims, a machine is added or removed, or the room
## floods or drains noticeably. Captures are staggered (the engine draws one probe face per frame, we start at most one probe every
## few frames). Only the rooms nearest the camera hold a live probe (the reflection atlas has a fixed number of slots): the farthest
## one gives its slot up first. Probes are children of the structure's view, so they ride along with submarines.
##
## The same bookkeeping hands out lamp shadows: a room lamp without one shines through its walls into the next room, so the lamps
## nearest the camera cast shadows, far enough out that no lit wall in sight is lit through another wall.
## And it tells the renderer which hull plates are solid, so rooms and seabed behind a wall are not drawn at all.
##
## For others:
##   set_quality(level)  set_enabled(on)  refresh(structure = null)  stats() -> {boxes, live, queued, captures, wanted}
##   probes_of(structure) -> Array[ReflectionProbe] (live ones)   covered(world_pos) -> bool (a live probe lights this point)
##   CAMERA_ONLY: render layer for things that must never be in a probe picture (the sea pass, the sun, the diver's own lamp)

const CAMERA_ONLY := 1 << 18
const HANDS := 2                           ## player/hands.gd LAYER: the first-person hands and held tools
const SMOKE := 1 << 14                     ## world/terrain.gd SMOKE_LAYER: vent smoke, which moves
const MASK := 0xFFFFF & ~(Defs.R_LIFE | HANDS | CAMERA_ONLY | SMOKE)
## The box reaches this far past the grid plane of the hull. Wall faces sit Art.H = 0.07 m inside, so the box covers its own walls
## fully but never the wall of the room next door; the blend is short for the same reason (a doorway is a real edge anyway).
const PAD := 0.05
const BLEND := 0.12
const MAX_PARTS := 4                       ## boxes per room; an odd room keeps its biggest ones
const SLOW := 0.25                         ## s between looks at what changed
const STAGGER := 6                         ## frames between two probes started
const MIN_GAP := 1.5                       ## s before the same probe is captured again
const REACH := 48.0                        ## m: farther rooms never hold a probe
const LAMP_RANGE := 5.0                    ## m: smaller lights (dials, burners) never cast
const LAMP_SEEN := 9.0                     ## m past the edge of a lamp's light within which it may cast
const FILL := Color(0.060, 0.056, 0.052)   ## the light in an unlit corner while a probe captures
const QUALITY := {
	"low": {"lamps": 3, "cap": 6, "shadows": false, "lod": 6.0},
	"medium": {"lamps": 4, "cap": 10, "shadows": false, "lod": 4.0},
	"high": {"lamps": 6, "cap": 14, "shadows": true, "lod": 2.0},
	"ultra": {"lamps": 6, "cap": 14, "shadows": true, "lod": 1.0},
}

class Box:
	var s: Structure
	var comp: Compartment
	var lo := Vector3.ZERO                 ## structure-local corners, PAD included
	var hi := Vector3.ZERO
	var cells := 0
	var node: ReflectionProbe
	var lights: Array[Light3D] = []
	var d2 := INF                          ## squared distance from the camera, 0 inside
	var sig := -1.0                        ## lamp light when it was captured
	var wet := -1.0                        ## share of the room under water when it was captured
	var at := -INF                         ## clock when it was captured
	var queued := false
	var stale := false                     ## changed while still too fresh to capture again
	func contains(p: Vector3) -> bool:
		return p.x >= lo.x and p.y >= lo.y and p.z >= lo.z and p.x <= hi.x and p.y <= hi.y and p.z <= hi.z

var enabled := true
var quality := "high"
var captures := 0                          ## probes started since the game began
var _boxes := {}                           ## Structure -> Array[Box]
var _dirty := {}                           ## Structure -> true: cut its rooms again
var _live: Array[Box] = []
var _queue: Array[Box] = []
var _lights := {}                          ## Light3D -> Structure (only lamps fixed in a structure)
var _pending: Array[Light3D] = []          ## lamps not placed yet
var _walls := {}                           ## Structure -> OccluderInstance3D over its solid plates
var _walls_dirty := {}
var _hold: Node3D                          ## probes of structures without a view
var _casting: Array[Light3D] = []          ## lamps that cast shadows now
var _slow_t := 0.0
var _cool := 0
var _clock := 0.0
var _lamp_done: Node                       ## the diver whose lamp was moved to CAMERA_ONLY
var _conns := {}                           ## Structure -> [[signal, callable]] to let go of it again

func _ready() -> void:
	_hold = Node3D.new(); _hold.name = "Loose"; add_child(_hold)
	Events.structure_added.connect(_watch); Events.structure_removed.connect(_unwatch)
	for s: Structure in Sim.structures.values(): _watch(s)
	get_tree().node_added.connect(_on_node_added); get_tree().node_removed.connect(_on_node_removed)
	for n in get_tree().root.find_children("*", "Light3D", true, false): _on_node_added(n)
	if Game.env and "quality" in Game.env: set_quality(String(Game.env.get("quality")))

func start(_is_new: bool) -> void:
	for s: Structure in Sim.structures.values(): _watch(s); _dirty[s] = true
	_own_lamp()
	_slow_t = 0.0

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added): get_tree().node_added.disconnect(_on_node_added)
	if get_tree().node_removed.is_connected(_on_node_removed): get_tree().node_removed.disconnect(_on_node_removed)
	for s: Structure in _boxes.keys(): _unwatch(s)

# ------------------------------------------------------------------------------------------------- for others
func set_quality(level: String) -> void:
	if not QUALITY.has(level): level = "medium"
	quality = level
	var q: Dictionary = QUALITY[level]
	for b in _live:
		if b.node: b.node.enable_shadows = q.shadows; b.node.mesh_lod_threshold = q.lod
	_slow_t = 0.0

func set_enabled(on: bool) -> void:
	if on == enabled: return
	enabled = on
	if not on:
		for b in _live: _drop(b)
		_live.clear(); _queue.clear()
	_slow_t = 0.0

## Captures every live probe again (or those of one structure).
func refresh(s: Structure = null) -> void:
	for b in _live:
		if s == null or b.s == s: b.at = -INF; _enqueue(b)

func stats() -> Dictionary:
	var n := 0; var made := 0
	for list: Array in _boxes.values(): n += list.size()
	for b in _live:
		if b.node and is_instance_valid(b.node): made += 1
	return {"boxes": n, "live": made, "wanted": _live.size(), "queued": _queue.size(), "captures": captures}

func probes_of(s: Structure) -> Array[ReflectionProbe]:
	var out: Array[ReflectionProbe] = []
	for b in _live:
		if b.s == s and b.node and is_instance_valid(b.node): out.append(b.node)
	return out

func covered(world_pos: Vector3) -> bool:
	for b in _live:
		if b.node and is_instance_valid(b.node) and b.at > -INF and b.contains(b.s.to_local(world_pos)): return true
	return false

func boxes_of(s: Structure) -> Array:
	return _boxes.get(s, [])

# ------------------------------------------------------------------------------------------------- structures
func _watch(s: Structure) -> void:
	if _boxes.has(s): return
	_boxes[s] = []; _dirty[s] = true; _walls_dirty[s] = true
	var list := [[s.compartments_changed, _on_rooms.bind(s)], [s.panel_changed, _on_panel.bind(s)], [s.device_added, _on_device.bind(s)], [s.device_removed, _on_device.bind(s)]]
	for c: Array in list: (c[0] as Signal).connect(c[1])
	_conns[s] = list

func _unwatch(s: Structure) -> void:
	if not _boxes.has(s): return
	for c: Array in _conns.get(s, []):
		if (c[0] as Signal).is_connected(c[1]): (c[0] as Signal).disconnect(c[1])
	_conns.erase(s)
	for b: Box in _boxes[s]: _forget(b)
	_boxes.erase(s); _dirty.erase(s); _walls_dirty.erase(s)
	if _walls.has(s) and is_instance_valid(_walls[s]): (_walls[s] as Node).queue_free()
	_walls.erase(s)
	for l: Variant in _lights.keys():
		if _lights[l] == s: _lights.erase(l)

func _on_rooms(s: Structure) -> void: _dirty[s] = true
func _on_panel(key: Vector4i, s: Structure) -> void: _touch(s, Structure.face_center(key)); _walls_dirty[s] = true

## Nothing shows through: a plain plate without a hole in it.
static func _solid(p: Panel3) -> bool:
	return p.seals() and not p.ruptured and p.hp >= 0.6 and not p.def.get("transparent", false) and not p.def.get("operable", false) and not p.def.get("always_open", false)

func _wall_up(s: Structure) -> void:
	var v := PackedVector3Array(); var idx := PackedInt32Array(); var h := Defs.CELL * 0.5
	for k: Vector4i in s.panels:
		if not _solid(s.panels[k]): continue
		var c := Structure.face_center(k); var a := Vector3(0, h, 0) if k.w != 1 else Vector3(h, 0, 0); var b := Vector3(0, 0, h) if k.w != 2 else Vector3(h, 0, 0)
		var n := v.size()
		v.append_array([c - a - b, c + a - b, c + a + b, c - a + b]); idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var node: OccluderInstance3D = _walls[s] if _walls.has(s) and is_instance_valid(_walls[s]) else null
	if v.is_empty():
		if node: node.queue_free(); _walls.erase(s)
		return
	if node == null:
		node = OccluderInstance3D.new(); node.name = "Walls"; node.occluder = ArrayOccluder3D.new(); _walls[s] = node
		var parent := _parent_for(s)
		if parent == _hold: node.transform = s.xform
		parent.add_child(node)
	(node.occluder as ArrayOccluder3D).set_arrays(v, idx)
func _on_device(d: Device, s: Structure) -> void: _touch(s, d.xform.origin)
## Something changed at this structure-local point: the probes that see it are captured again.
func _touch(s: Structure, p: Vector3) -> void:
	for b: Box in _boxes.get(s, []):
		if b.node and b.contains(p): _enqueue(b)

## Cuts every room into boxes of whole cells. Boxes that did not move keep their probe and only get captured again.
func _cut(s: Structure) -> void:
	var old: Array = _boxes.get(s, [])
	var made: Array[Box] = []
	for comp in s.compartments:
		for part in _parts(comp):
			var b := Box.new(); b.s = s; b.comp = comp
			b.lo = Vector3(part[0]) * Defs.CELL - Vector3.ONE * PAD; b.hi = Vector3(part[1] + Vector3i.ONE) * Defs.CELL + Vector3.ONE * PAD
			var n: Vector3i = part[1] - part[0] + Vector3i.ONE; b.cells = n.x * n.y * n.z
			for o: Box in old:
				if o.node and o.lo.is_equal_approx(b.lo) and o.hi.is_equal_approx(b.hi):
					b.node = o.node; b.sig = o.sig; b.wet = o.wet; b.at = o.at; o.node = null
					var li := _live.find(o)
					if li >= 0: _live[li] = b
					var qi := _queue.find(o)
					if qi >= 0: _queue[qi] = b; b.queued = true
					o.queued = false
					break
			made.append(b)
	for o: Box in old:
		if o.node or _live.has(o): _forget(o)
	_boxes[s] = made
	for l: Variant in _lights:
		if _lights[l] == s and is_instance_valid(l): _place_light(l, s)

## Greedy split of a room into boxes: grow along x, then z, then y while every cell is free and in the room.
static func _parts(comp: Compartment) -> Array:
	var left := {}
	for c in comp.cells: left[c] = true
	var order: Array[Vector3i] = comp.cells.duplicate()
	order.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y or (a.y == b.y and (a.z < b.z or (a.z == b.z and a.x < b.x))))
	var out := []
	for c in order:
		if not left.has(c): continue
		var hi := c
		while left.has(Vector3i(hi.x + 1, c.y, c.z)): hi.x += 1
		while _slab_free(left, Vector3i(c.x, c.y, hi.z + 1), Vector3i(hi.x, c.y, hi.z + 1)): hi.z += 1
		while _slab_free(left, Vector3i(c.x, hi.y + 1, c.z), Vector3i(hi.x, hi.y + 1, hi.z)): hi.y += 1
		for x in range(c.x, hi.x + 1): for y in range(c.y, hi.y + 1): for z in range(c.z, hi.z + 1): left.erase(Vector3i(x, y, z))
		out.append([c, hi])
	if out.size() > MAX_PARTS:
		out.sort_custom(func(a: Array, b: Array) -> bool: return _volume(a) > _volume(b))
		out.resize(MAX_PARTS)
	return out
static func _slab_free(left: Dictionary, a: Vector3i, b: Vector3i) -> bool:
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): for z in range(a.z, b.z + 1):
		if not left.has(Vector3i(x, y, z)): return false
	return true
static func _volume(p: Array) -> int:
	var n: Vector3i = p[1] - p[0] + Vector3i.ONE
	return n.x * n.y * n.z

# ------------------------------------------------------------------------------------------------- lamps
func _on_node_added(n: Node) -> void:
	if n is OmniLight3D or n is SpotLight3D: _pending.append(n)
func _on_node_removed(n: Node) -> void:
	if not (n is OmniLight3D or n is SpotLight3D): return
	_pending.erase(n)
	if _lights.has(n):
		var s: Structure = _lights[n]; _lights.erase(n)
		for b: Box in _boxes.get(s, []):
			if b.lights.has(n): b.lights.erase(n); _enqueue(b)

## A lamp belongs to a structure when it sits under its view (machines, built lamps). Loose lights (the diver, flares, fish) never count.
func _resolve(l: Light3D) -> void:
	if not is_instance_valid(l) or not l.is_inside_tree(): return
	var v := StructureView.of(l)
	if v == null or v.structure == null or not _boxes.has(v.structure): return
	_lights[l] = v.structure
	var lv := l.get_parent()
	if l is OmniLight3D and (l as OmniLight3D).omni_range >= LAMP_RANGE and lv is LampVisual and lv.shadow_range > 0.0:
		if lv._cast: lv._set_cast(false)
		lv.shadow_range = 0.0; l.set_meta(&"room_lamp", true)             # from here on its shadow is ours
	if not l.visibility_changed.is_connected(_on_switch): l.visibility_changed.connect(_on_switch.bind(l))
	_place_light(l, v.structure)

func _place_light(l: Light3D, s: Structure) -> void:
	var p := s.to_local(l.global_position)
	for b: Box in _boxes.get(s, []):
		var has := b.lights.has(l)
		if b.contains(p) and not has: b.lights.append(l)
		elif has and not b.contains(p): b.lights.erase(l)

func _on_switch(l: Light3D) -> void:
	if not _lights.has(l): return
	for b: Box in _boxes.get(_lights[l], []):
		if b.node and b.lights.has(l): _enqueue(b)

static func _signature(b: Box) -> float:
	var sum := 0.0
	for l in b.lights:
		if is_instance_valid(l) and l.is_visible_in_tree(): sum += l.light_energy * (l.light_color.r + l.light_color.g + l.light_color.b)
	return sum

func _lamp_shadows(eye: Vector3) -> void:
	var cap: int = QUALITY[quality].lamps
	var best: Array[Light3D] = []; var score := PackedFloat32Array()
	for l: Variant in _lights:
		if not is_instance_valid(l) or not l.has_meta(&"room_lamp") or l.light_energy < 0.05 or not l.is_visible_in_tree(): continue
		var d: float = l.global_position.distance_to(eye)
		if d > l.omni_range + LAMP_SEEN: continue
		if l.shadow_enabled: d -= 1.5
		var i := best.size()
		while i > 0 and score[i - 1] > d: i -= 1
		if i >= cap: continue
		best.insert(i, l); score.insert(i, d)
		if best.size() > cap: best.resize(cap); score.resize(cap)
	for l: Variant in _casting:
		if is_instance_valid(l) and not best.has(l): l.shadow_enabled = false
	for l in best:
		if not l.shadow_enabled: l.shadow_enabled = true                     # setting it again would draw a cached shadow map once more
	_casting = best

## The diver's own lamp must not be painted into the rooms: it lives on a layer only the camera sees.
func _own_lamp() -> void:
	var p := Game.player
	if p == null or not is_instance_valid(p) or p == _lamp_done: return
	var lamp: Variant = p.get("lamp")
	if lamp is Light3D: (lamp as Light3D).layers = CAMERA_ONLY; _lamp_done = p

# ------------------------------------------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	_clock += dt
	_cool -= 1
	if _cool <= 0 and not _queue.is_empty(): _capture_next()
	_slow_t -= dt
	if _slow_t > 0.0: return
	_slow_t = SLOW
	_tick()

func _tick() -> void:
	for s: Structure in _boxes.keys():                        # a new world (Sim.reset, a load) drops structures without a word
		if Sim.structures.get(s.uid) != s: _unwatch(s)
	for s: Structure in _dirty.keys():
		if _boxes.has(s): _cut(s)
	_dirty.clear()
	for s: Structure in _walls:                                # the view was made again (a load)
		if not is_instance_valid(_walls[s]) or (_walls[s] as Node).get_parent() != _parent_for(s): _walls_dirty[s] = true
	for s: Structure in _walls_dirty:
		if not _boxes.has(s): continue
		if _walls.has(s) and is_instance_valid(_walls[s]) and (_walls[s] as Node).get_parent() != _parent_for(s): (_walls[s] as Node).queue_free(); _walls.erase(s)
		_wall_up(s)
	_walls_dirty.clear()
	var n := mini(_pending.size(), 64)
	for i in n: _resolve(_pending[i])
	_pending = _pending.slice(n)
	if Game.player and Game.player != _lamp_done: _own_lamp()
	_choose()
	for b in _live:
		if b.node == null: continue
		if not is_instance_valid(b.node) or b.node.get_parent() != _parent_for(b.s): _drop(b); _enqueue(b); continue       # the view was made again (a load)
		if b.queued: continue
		var wet := b.comp.water / maxf(b.comp.volume, 0.01)
		var sig := _signature(b)
		if b.stale or absf(sig - b.sig) > 0.15 * maxf(b.sig, 0.4) or absf(wet - b.wet) > 0.12 or (wet > 0.985) != (b.wet > 0.985): _enqueue(b)

## The live set: the boxes nearest the camera, as many as the atlas holds. A live box keeps its slot against a slightly nearer one.
func _choose() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	_lamp_shadows(eye)
	if not enabled: return
	var cap: int = QUALITY[quality].cap
	var best: Array[Box] = []
	for s: Structure in _boxes:
		if s.compartments.is_empty(): continue
		var p := s.to_local(eye)
		for b: Box in _boxes[s]:
			var q := p.clamp(b.lo, b.hi)
			b.d2 = p.distance_squared_to(q)
			if b.node: b.d2 = maxf(0.0, b.d2 - 9.0)
			if b.d2 > REACH * REACH: continue
			var i := best.size()
			while i > 0 and best[i - 1].d2 > b.d2: i -= 1
			if i >= cap: continue
			best.insert(i, b)
			if best.size() > cap: best.resize(cap)
	for b in _live:
		if not best.has(b): _drop(b)
	_live = best
	for b in _live:
		if b.node == null and not b.queued: _enqueue(b)
	_queue.sort_custom(func(a: Box, c: Box) -> bool: return a.d2 < c.d2)

func _enqueue(b: Box) -> void:
	if b.queued or not enabled: return
	if b.node and _clock - b.at < MIN_GAP: b.stale = true; return
	b.queued = true; b.stale = false; _queue.append(b)

func _capture_next() -> void:
	while not _queue.is_empty():
		var b: Box = _queue.pop_front(); b.queued = false
		if not _live.has(b) or b.s.compartments.is_empty(): continue
		if b.node == null: _make(b)
		else: b.node.update_mode = ReflectionProbe.UPDATE_ONCE              # setting it again marks the probe for one more capture
		b.sig = _signature(b); b.wet = b.comp.water / maxf(b.comp.volume, 0.01); b.at = _clock
		captures += 1; _cool = STAGGER
		return

func _parent_for(s: Structure) -> Node3D:
	return s.body if s.body and is_instance_valid(s.body) and s.body.is_inside_tree() else _hold

func _make(b: Box) -> void:
	var q: Dictionary = QUALITY[quality]
	var p := ReflectionProbe.new(); p.name = "RoomProbe"
	p.update_mode = ReflectionProbe.UPDATE_ONCE; p.interior = true; p.box_projection = true
	p.size = b.hi - b.lo; p.position = (b.lo + b.hi) * 0.5; p.blend_distance = BLEND; p.max_distance = 0.0
	p.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT; p.ambient_color = FILL; p.ambient_color_energy = 1.0
	p.cull_mask = MASK; p.enable_shadows = q.shadows; p.mesh_lod_threshold = q.lod; p.intensity = 1.0
	var parent := _parent_for(b.s)
	if parent == _hold: p.transform = b.s.xform * p.transform
	parent.add_child(p); b.node = p

func _drop(b: Box) -> void:
	if b.node and is_instance_valid(b.node): b.node.queue_free()
	b.node = null; b.at = -INF
	if b.queued: _queue.erase(b); b.queued = false

func _forget(b: Box) -> void:
	_drop(b); _live.erase(b)
