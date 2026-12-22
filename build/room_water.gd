extends Node3D
## Water lying in the rooms of one structure, and the pool surface in open floors with air above and water below.
## Every surface is a holder with two sheets. The top (build/water.gdshader) is what the air sees: the water under it bent by the
## ripples, the room mirrored in it. The underside (render/planar/water_under.gdshader) is what the water sees: the room squeezed
## into Snell's window, the skirt and the dark water mirrored around it; it is opaque, so the sea pass hazes it like any wall.
## The nearest surface in view gets the planar reflection (render/planar/planar_reflector.gd). A pool also throws light
## (render/planar/caustic_volume.gdshader): a shimmer on the ceiling of its room, and the room's lamp focused into caustics on
## whatever lies under it. Rings spread where the diver breaks through, wades or breathes below, and where bubbles come up.
##   RoomWater.splash(world_pos, strength := 1.0, delay := 0.0)   rings on any water surface there; others may call it
const Kit := preload("res://build/panel_kit.gd")
const Art := preload("res://build/panel_art.gd")
const Planar := preload("res://render/planar/planar_reflector.gd")
const STEPS := 6                                ## surface quads per cell edge
const UNDER := 0.03                             ## the underside sits this far under the top, so the sea pass stops short of the waterline
const TRUNK := 0.36                             ## m: the skirt of a moon pool under the floor (build/panel_art.gd _moonpool)
const CAMERA_ONLY := 1 << 18                    ## never in a reflection probe or a planar picture (art/reflection_probes.gd)
const NEAR := 30.0                              ## m: pools farther away throw no light
const SLOW := 0.5                               ## s between looks at the lamps
const RING_COUNT := 8

class Sheet:
	var holder: Node3D
	var top: MeshInstance3D
	var bottom: MeshInstance3D
	var size := Vector2.ONE                     ## rectangle along the holder's x and z
	var room := AABB()                          ## the air above, in the holder's frame, y up from the water
	var lamp := Vector4(0.0, -1000.0, 0.0, 0.0)
	var lamp_col := Color(1.0, 0.86, 0.68, 0.0)
	var cam_above := true
	var wade_t := 0.0
	var breath_t := 0.0
class Room extends Sheet:
	var comp: Compartment
	var layer := -1
	var y := 0.0
	var agit := 0.0
	var lo := Vector3.ZERO                      ## the room's cells, structure space
	var hi := Vector3.ZERO
class Pool extends Sheet:
	var key: Vector4i
	var w := 2.4
	var depth := TRUNK
	var shimmer: MeshInstance3D
	var spill: MeshInstance3D

var structure: Structure
var _rooms: Array[Room] = []
var _pools: Array[Pool] = []
var _t := 0.0
var _slow := 0.0
var _lights: Array[Light3D] = []                ## lamps inside this structure

static var _top: ShaderMaterial
static var _under: ShaderMaterial
static var _glow: ShaderMaterial
static var _box: BoxMesh
static var _rings := PackedVector4Array()
static var _clock := 0.0
static var _frame := -1
static var _rings_dirty := true
var _sea_mat: ShaderMaterial                    ## the sea pass's, for its caustic net

## The shared materials: the top, the underside, the light a pool throws.
static func materials() -> Array[ShaderMaterial]:
	if _top == null:
		var noise := Kit.noise_tex(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5)
		_top = _make("res://build/water.gdshader", noise)
		_under = _make("res://render/planar/water_under.gdshader", noise)
		_glow = _make("res://render/planar/caustic_volume.gdshader", noise)
		_glow.render_priority = -100            # after the sea pass, before the water surfaces paint over the pool
		_box = BoxMesh.new(); _box.size = Vector3.ONE
	if _rings.size() != RING_COUNT: _rings.resize(RING_COUNT)
	return [_top, _under, _glow]
static func material() -> ShaderMaterial: return materials()[0]
static func _make(path: String, noise: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(path); m.set_shader_parameter("ripple_tex", noise)
	return m

## Rings on the water at this point (world space): bubbles arriving, a diver breaking through. strength about 0.3 .. 2;
## delay in seconds (bubbles still on their way up).
static func splash(world_pos: Vector3, strength := 1.0, delay := 0.0) -> void:
	materials()
	var slot := 0; var weakest := INF
	for i in RING_COUNT:                       # take the ring that has faded most
		var r := _rings[i]; var age := _clock - r.z
		var left := 0.0 if r.w <= 0.0 or age > 3.5 else r.w * exp(-1.15 * maxf(age, 0.0))
		if left < weakest: weakest = left; slot = i
	_rings[slot] = Vector4(world_pos.x, world_pos.z, _clock + maxf(delay, 0.0), clampf(strength, 0.0, 3.0))
	_rings_dirty = true

func _ready() -> void:
	var env: Node = Game.sys("env") if Game.sys("env") else Game.env
	for m in materials():
		if env and env.has_method("feed"): env.feed(m)
	get_tree().node_added.connect(_on_node_added); get_tree().node_removed.connect(_on_node_removed)
	Events.gas_vented.connect(_on_vented)
	_scan_lights.call_deferred()

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added): get_tree().node_added.disconnect(_on_node_added)
	if get_tree().node_removed.is_connected(_on_node_removed): get_tree().node_removed.disconnect(_on_node_removed)
	if Events.gas_vented.is_connected(_on_vented): Events.gas_vented.disconnect(_on_vented)

# ------------------------------------------------------------------------------------------------- building
func _sheet_pair(h: Node3D, mesh: ArrayMesh) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for m in [_top, _under]:
		var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.layers = CAMERA_ONLY
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		h.add_child(n); out.append(n)
	out[1].position.y = -UNDER
	return out
func _holder() -> Node3D:
	var h := Node3D.new(); h.visible = false; add_child(h)
	return h
func _volume(h: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = _box; n.material_override = _glow; n.layers = CAMERA_ONLY; n.visible = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	h.add_child(n)
	return n

func rebuild() -> void:                          ## after rooms or floor openings changed
	materials()
	var old := {}
	for r in _rooms: old[r.comp.id] = r.y; _drop(r)
	_rooms.clear()
	for c in structure.compartments:
		var r := Room.new(); r.comp = c; r.holder = _holder(); r.y = old.get(c.id, c.level())
		r.lo = Vector3.ONE * INF; r.hi = -r.lo
		for q in c.cells: r.lo = r.lo.min(Vector3(q) * Defs.CELL); r.hi = r.hi.max(Vector3(q + Vector3i.ONE) * Defs.CELL)
		_rooms.append(r)
	for p in _pools: _drop(p)
	_pools.clear()
	for k: Vector4i in structure.panels:
		if k.w == 1 and (structure.panels[k] as Panel3).open_area() > 0.3:
			var p := Pool.new(); p.key = k; p.holder = _holder(); p.holder.position = Structure.face_center(k)
			match Art.form((structure.panels[k] as Panel3).type):
				"moonpool": p.w = Art.POOL + 0.02
				"hatch": p.w = 1.0; p.depth = 0.1
				_: p.depth = 0.1
			p.size = Vector2(p.w, p.w)
			var pair := _sheet_pair(p.holder, _patch(p.w)); p.top = pair[0]; p.bottom = pair[1]
			p.shimmer = _volume(p.holder); p.spill = _volume(p.holder)
			# from just above the floor (the floor round the opening gets none) up past the ceiling plate, so the ceiling is inside
			p.shimmer.position = Vector3(0.0, (0.1 + Defs.CELL + 0.02) * 0.5, 0.0); p.shimmer.scale = Vector3(Defs.CELL - 0.1, Defs.CELL - 0.08, Defs.CELL - 0.1)
			var up: Compartment = structure.cell_comp.get(Structure.face_cells(k)[1])
			if up:
				var lo := Vector3.ONE * INF; var hi := -lo
				for q in up.cells: lo = lo.min(Vector3(q) * Defs.CELL); hi = hi.max(Vector3(q + Vector3i.ONE) * Defs.CELL)
				p.room = AABB(lo - p.holder.position, hi - lo)
			for n in [p.top, p.bottom]: (n as GeometryInstance3D).set_instance_shader_parameter("walls", Vector4(p.w * 0.5, p.w * 0.5, p.depth, 0.0))
			_pools.append(p)
	_check_pools(); _slow = 0.0

func _drop(s: Sheet) -> void:
	Planar.detach(s.holder); s.holder.queue_free()

func _check_pools() -> void:                     ## a pool shows only while the room above is dry down to the floor and the space below is wet
	for p in _pools:
		var c := Structure.face_cells(p.key); var up: Compartment = structure.cell_comp.get(c[1]); var down: Compartment = structure.cell_comp.get(c[0])
		var y := (c[1].y) * Defs.CELL
		var show_it := up != null and not up.is_wet_at(y + 0.05) and (down == null or down.is_wet_at(y - 0.1)) and (down != null or structure.to_world(p.holder.position).y < 0.0)
		if show_it != p.holder.visible:
			p.holder.visible = show_it
			for n in [p.top, p.bottom]: (n as GeometryInstance3D).set_instance_shader_parameter("sea_below", 1.0 if down == null else 0.0)
		if show_it:
			var wy := structure.to_world(p.holder.position).y
			Planar.attach(p.holder, wy, p.size, p.room)
			_fit_spill(p, wy, down == null)
	_sun_net()

## The sea pass lays the sun's caustic net on the sea floor, but a pool seen from above paints over the sea pass, so it lays the same
## net itself: same texture, same strength. Read off the sea pass's material (guarded: the env may be half built).
func _sun_net() -> void:
	if _sea_mat == null:
		var env: Node = Game.sys("env") if Game.sys("env") else Game.env
		var sp := env.get_node_or_null("SeaPass") as GeometryInstance3D if env else null
		_sea_mat = sp.material_override as ShaderMaterial if sp else null
		if _sea_mat == null: return
		_top.set_shader_parameter("caustic_tex", _sea_mat.get_shader_parameter("caustic_tex"))
	var c: Variant = _sea_mat.get_shader_parameter("caustic")
	_top.set_shader_parameter("caustic", float(c) if c != null else 0.0)

## The box under a pool reaches down to the sea floor (or one room down) and wide enough for the lamp's slanted light.
func _fit_spill(p: Pool, wy: float, sea: bool) -> void:
	var w := p.holder.global_position
	var deep := clampf(wy - WorldGen.height(w.x, w.z) + 0.8, 1.5, 14.0) if sea else Defs.CELL
	var slant := 0.0
	if p.lamp.w > 0.0: slant = Vector2(p.lamp.x - w.x, p.lamp.z - w.z).length() / maxf(p.lamp.y - wy, 0.4)
	var side := minf(p.w + 2.0 * deep * slant + 1.0, 30.0)
	p.spill.position = Vector3(0.0, -deep * 0.5 - 0.02, 0.0); p.spill.scale = Vector3(side, deep, side)

# ------------------------------------------------------------------------------------------------- lamps
func _scan_lights() -> void:
	var view := get_parent()
	if view == null: return
	for n in view.find_children("*", "Light3D", true, false):
		if not n in _lights: _lights.append(n)
func _on_node_added(n: Node) -> void:
	if n is Light3D and get_parent() and get_parent().is_ancestor_of(n) and not n in _lights: _lights.append(n)
func _on_node_removed(n: Node) -> void:
	if n is Light3D: _lights.erase(n)

## The brightest lamp in a room and how well the whole room is lit (the sea's own measure in world/sea_env.gd).
func _light_room(comp: Compartment, s: Sheet) -> void:
	var best: Light3D = null; var best_e := 0.0; var sum := Vector4.ZERO
	if comp:
		for l in _lights:
			if not is_instance_valid(l) or not l.is_visible_in_tree() or l.light_energy <= 0.01: continue
			if structure.comp_at_local(structure.to_local(l.global_position)) != comp: continue
			var r := (l as SpotLight3D).spot_range if l is SpotLight3D else (l as OmniLight3D).omni_range if l is OmniLight3D else 5.0
			var e := l.light_energy * minf(1.0, r / 5.0); var c := l.light_color.srgb_to_linear()
			sum += Vector4(c.r * e, c.g * e, c.b * e, e)
			if e > best_e: best_e = e; best = l
	var lamp := Vector4(0.0, -1000.0, 0.0, 0.0)
	if best: var at := best.global_position; lamp = Vector4(at.x, at.y, at.z, best.light_energy)
	var col := Color(1.0, 0.86, 0.68, 0.0)
	if sum.w > 0.01: col = Color(sum.x / sum.w, sum.y / sum.w, sum.z / sum.w, clampf(sum.w * 1.1 / pow(maxf(1.0, comp.cells.size()), 0.6), 0.0, 1.0))
	if lamp == s.lamp and col == s.lamp_col: return
	s.lamp = lamp; s.lamp_col = col
	var nodes: Array = [s.top, s.bottom]
	if s is Pool: nodes.append_array([(s as Pool).shimmer, (s as Pool).spill])
	for n: GeometryInstance3D in nodes:
		n.set_instance_shader_parameter("room_lamp", lamp); n.set_instance_shader_parameter("room_light", col)

# ------------------------------------------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	_tick_rings(dt)
	_t -= dt
	if _t <= 0.0: _t = 0.2; _check_pools()
	_slow -= dt
	var slow := _slow <= 0.0
	if slow: _slow = SLOW
	for r in _rooms:
		var to := r.comp.level(); var floor_y := r.comp.y_min * Defs.CELL
		var show_it := r.comp.water > 0.01 and not r.comp.flooded() and to > floor_y + Art.H * 0.6
		r.holder.visible = show_it
		if not show_it: r.y = to; r.agit = 0.0; continue
		var agit := lerpf(r.agit, clampf(absf(to - r.y) * 14.0, 0.0, 1.0), minf(1.0, dt * 2.5))
		r.y = to if absf(to - r.y) > 1.5 else lerpf(r.y, to, minf(1.0, dt * 9.0))
		var layer := clampi(int(floorf((r.y - floor_y) / Defs.CELL)), 0, r.comp.layers.size() - 1)
		if layer != r.layer:
			r.layer = layer
			var sh := _sheet(r.comp, r.comp.y_min + layer)
			Planar.detach(r.holder)               # new sheets: the reflector must hand them its picture again
			for n in r.holder.get_children(): n.queue_free()
			var pair := _sheet_pair(r.holder, sh[0]); r.top = pair[0]; r.bottom = pair[1]
			var c: Vector3 = sh[1]; r.holder.position = Vector3(c.x, r.y, c.z); r.size = sh[2]
			r.lamp = Vector4.ZERO; slow = true
		r.holder.position.y = r.y
		if absf(agit - r.agit) > 0.005 or slow:
			r.top.set_instance_shader_parameter("rough_water", agit); r.bottom.set_instance_shader_parameter("rough_water", agit)
		r.agit = agit
		var rel := r.lo - r.holder.position
		r.room = AABB(Vector3(rel.x, 0.0, rel.z), Vector3(r.hi.x - r.lo.x, maxf(r.hi.y - r.y, 0.1), r.hi.z - r.lo.z))
		Planar.attach(r.holder, structure.to_world(r.holder.position).y, r.size, r.room)
		if slow:
			_light_room(r.comp, r)
			r.bottom.set_instance_shader_parameter("walls", Vector4(r.size.x * 0.5, r.size.y * 0.5, maxf(r.y - floor_y, 0.05), 0.0))
	var cam := get_viewport().get_camera_3d()
	for p in _pools:
		if not p.holder.visible: continue
		if slow: _light_room(structure.cell_comp.get(Structure.face_cells(p.key)[1]), p)
		var near := cam != null and cam.global_position.distance_to(p.holder.global_position) < NEAR
		p.shimmer.visible = near
		p.spill.visible = near and p.lamp.w > 0.0
		if near:
			var at := p.holder.global_position
			p.shimmer.set_instance_shader_parameter("pool", Vector4(at.x, at.y, at.z, 0.0))
			p.shimmer.set_instance_shader_parameter("opening", Vector4(p.w * 0.5, p.w * 0.5, 1.0, 0.0))
			p.spill.set_instance_shader_parameter("pool", Vector4(at.x, at.y, at.z, 1.0))
			p.spill.set_instance_shader_parameter("opening", Vector4(p.w * 0.5, p.w * 0.5, 1.0, 0.0))
	_player_rings(dt)

## The clock and the rings, once a frame for every water material.
func _tick_rings(dt: float) -> void:
	var f := Engine.get_process_frames()
	if f == _frame: return
	_frame = f; _clock += dt
	_top.set_shader_parameter("ring_now", _clock); _under.set_shader_parameter("ring_now", _clock); _glow.set_shader_parameter("ring_now", _clock)
	if _rings_dirty:
		_rings_dirty = false
		_top.set_shader_parameter("rings", _rings); _under.set_shader_parameter("rings", _rings); _glow.set_shader_parameter("rings", _rings)

## Rings where the diver breaks through the surface, wades in it, or breathes out under it.
func _player_rings(dt: float) -> void:
	var p := Game.player as Node3D if is_instance_valid(Game.player) else null
	if p == null: return
	var cam: Variant = p.get("camera")
	var head: Vector3 = (cam as Camera3D).global_position if cam is Camera3D else p.global_position + Vector3.UP * 1.6
	var feet := p.global_position
	var vel: Variant = p.get("velocity")
	var speed := (vel as Vector3).length() if vel is Vector3 else 0.0
	for s in _pools: _diver(s, head, feet, speed, dt)
	for s in _rooms: _diver(s, head, feet, speed, dt)
func _diver(s: Sheet, head: Vector3, feet: Vector3, speed: float, dt: float) -> void:
	if not s.holder.visible: return
	var xf := s.holder.global_transform
	if xf.origin.distance_squared_to(head) > 400.0: return
	var l := xf.affine_inverse() * head
	var inside := absf(l.x) < s.size.x * 0.5 + 0.2 and absf(l.z) < s.size.y * 0.5 + 0.2
	var y := xf.origin.y
	var above := head.y > y
	if inside and above != s.cam_above: splash(Vector3(head.x, y, head.z), 1.6)
	s.cam_above = above
	if not inside: return
	s.wade_t -= dt; s.breath_t -= dt
	if feet.y < y - 0.1 and head.y > y - 0.2:
		if speed > 0.25 and s.wade_t <= 0.0: s.wade_t = 0.3; splash(Vector3(feet.x, y, feet.z), 0.45 + minf(speed, 3.0) * 0.3)
	elif head.y < y and y - head.y < 7.0 and s.breath_t <= 0.0:
		s.breath_t = 2.8; splash(Vector3(head.x + randf_range(-0.1, 0.1), y, head.z + randf_range(-0.1, 0.1)), 0.5, (y - head.y) / 0.9)

## Bubbles from a vent come up through any pool or room water above them.
func _on_vented(world_pos: Vector3, mol_s: float) -> void:
	for s in _pools: _bubbles(s, world_pos, mol_s)
	for s in _rooms: _bubbles(s, world_pos, mol_s)
func _bubbles(s: Sheet, world_pos: Vector3, mol_s: float) -> void:
	if not s.holder.visible: return
	var xf := s.holder.global_transform; var y := xf.origin.y
	if world_pos.y > y or y - world_pos.y > 15.0: return
	var l := xf.affine_inverse() * world_pos
	if absf(l.x) > s.size.x * 0.5 or absf(l.z) > s.size.y * 0.5: return
	splash(Vector3(world_pos.x, y, world_pos.z), clampf(0.35 + mol_s * 0.02, 0.35, 1.2), (y - world_pos.y) / 0.8)

# ------------------------------------------------------------------------------------------------- meshes
## One flat grid over every cell of the room in this layer, centred on the layer's rectangle; vertex colour marks the walls.
## Returns [mesh, centre (structure space, y 0), size of the rectangle].
static func _sheet(comp: Compartment, layer: int) -> Array:
	var has := {}; var lo := Vector2i(1 << 20, 1 << 20); var hi := -lo
	for c in comp.cells:
		if c.y == layer: has[Vector2i(c.x, c.z)] = true; lo = lo.min(Vector2i(c.x, c.z)); hi = hi.max(Vector2i(c.x, c.z))
	if has.is_empty(): return [ArrayMesh.new(), Vector3.ZERO, Vector2.ONE]
	var centre := Vector3((lo.x + hi.x + 1) * 0.5, 0.0, (lo.y + hi.y + 1) * 0.5) * Defs.CELL
	var v := PackedVector3Array(); var col := PackedColorArray(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
	for q: Vector2i in has:
		var base := v.size()
		for j in STEPS + 1: for i in STEPS + 1:
			var f := Vector2(i, j) / STEPS
			v.append(Vector3((q.x + f.x) * Defs.CELL - centre.x, 0, (q.y + f.y) * Defs.CELL - centre.z)); nn.append(Vector3.UP)
			var d := 9.0
			if not has.has(q + Vector2i(-1, 0)): d = minf(d, f.x)
			if not has.has(q + Vector2i(1, 0)): d = minf(d, 1.0 - f.x)
			if not has.has(q + Vector2i(0, -1)): d = minf(d, f.y)
			if not has.has(q + Vector2i(0, 1)): d = minf(d, 1.0 - f.y)
			col.append(Color(clampf(1.0 - d * 4.0, 0.0, 1.0), 0, 0))
		_weave(ix, base, STEPS)
	return [_bake(v, nn, col, ix), centre, Vector2(hi.x - lo.x + 1, hi.y - lo.y + 1) * Defs.CELL]
static func _patch(w: float) -> ArrayMesh:
	var v := PackedVector3Array(); var col := PackedColorArray(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
	for j in STEPS + 1: for i in STEPS + 1:
		var f := Vector2(i, j) / STEPS; v.append(Vector3((f.x - 0.5) * w, 0, (f.y - 0.5) * w)); nn.append(Vector3.UP)
		col.append(Color(clampf(1.0 - minf(minf(f.x, 1.0 - f.x), minf(f.y, 1.0 - f.y)) * 5.0, 0.0, 1.0), 0, 0))
	_weave(ix, 0, STEPS)
	return _bake(v, nn, col, ix)
static func _weave(ix: PackedInt32Array, base: int, n: int) -> void:
	for j in n: for i in n:
		var a := base + j * (n + 1) + i; ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
static func _bake(v: PackedVector3Array, nn: PackedVector3Array, col: PackedColorArray, ix: PackedInt32Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty(): return m
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
