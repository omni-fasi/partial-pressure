extends RefCounted
## What the reflection rays can hit. Nodes are tracked as they enter and leave the tree (never a per-frame scan): every
## MeshInstance3D / MultiMeshInstance3D outside the excluded systems becomes an Item in a 32 m grid. A few times a second the
## items near the camera are picked for the top-level acceleration structure (TLAS); each Mesh resource gets one bottom-level
## structure (BLAS), cached by RID, built a few per frame, dropped least-recently-used past the VRAM budget.
## The ground comes from WorldGen on worker threads (1 m tiles), so the terrain's own tiles are never read back from the GPU.
##
## Main thread: add() remove() update(). Render thread (inside the compositor callback): gpu_sync() gpu_free().
## The game renders on the main thread (thread model "safe"); rt_reflections.gd switches itself off for a separate render thread.

const MASK_SOLID := 1
const MASK_GLASS := 2
const CELL := 32.0
const MAX_INSTANCES := 2048
const SELECT_EVERY := 0.2
const REFRESH_PER_FRAME := 48
const READ_EVERY := 0.35
const READ_BYTES := 1 << 20                 ## mesh data read back from the GPU in one go (one stall, not one per mesh)
const READ_MS := 4.0                        ## stop reading more meshes after this long (the wait for the GPU comes on top, once)
const ADMIT_PER_FRAME := 200                ## new nodes looked at per frame
const PARSE_PER_FRAME := 2500               ## multimesh transforms read per frame (one big field may go over)
const TINY := 0.03                          ## things smaller than this share of their distance are not traced
const MAX_MESH_VERTS := 60000               ## bigger meshes are not traced (they would cost a long stall and a big structure)
const MAX_ITEM_INSTANCES := 1024            ## multimesh instances taken from one node, nearest the camera
const REPARSE_MOVE := 10.0                  ## m the camera moves before a multimesh's near instances are picked again
const BUILD_MS := 1.5                       ## stop uploading and building new BLAS this frame after this long
const BUILD_TRIS := 120000                  ## triangles of new BLAS per frame
const TILE := 32.0
const TILE_N := 33                          ## samples per tile edge: 1 m
const TILE_TASKS := 2
const REC_BYTES := 64
const GEO_FLAGS := RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
const BUF_FLAGS := RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT
# surface flags in a hit record (rt_shaders.gd CLOSEST_HIT reads them)
const F_INDEX := 1                          ## has an index buffer
const F_TINT := 2                           ## vertex colours multiply the albedo
const F_FLAT := 4                           ## no normals: use the triangle's
const F_PANEL := 8                          ## build/panel.gdshader: vertex colour is the paint, alpha the kind of material
const F_COLORS := 16                        ## the vertex buffer ends with colours (only on this side)
const F_SRGB := 32                          ## vertex colours are sRGB
const F_GLASS := 64                         ## a pane: rays from a room see the sea there
## Shader materials that have no colour parameter to read: end of the shader's file name -> albedo (linear), roughness.
const SHADER_LOOKS := {
	"cave.gdshader": [Color(0.24, 0.22, 0.18), 0.9], "terrain.gdshader": [Color(0.42, 0.39, 0.32), 0.95], "kelp.gdshader": [Color(0.10, 0.12, 0.04), 0.7],
	"sway.gdshader": [Color(0.10, 0.14, 0.05), 0.7], "glass_reef.gdshader": [Color(0.5, 0.5, 0.45), 0.6]}
const SAND := Color(0.50, 0.47, 0.39)
const ROCK := Color(0.27, 0.27, 0.26)
const BASALT := Color(0.07, 0.07, 0.08)
const CRUST := Color(0.42, 0.34, 0.29)

## One BLAS: a Mesh resource, or a ground tile.
class MeshEntry:
	var ref: WeakRef                        ## the Mesh (null for ground tiles)
	var state := 0                          ## 0 wanted, 1 queued, 2 data ready, 3 built, 4 nothing to trace
	var packages: Array = []                ## [vb, ib, vcount, icount, flags, surface] until uploaded
	var surf := PackedInt32Array()          ## mesh surface of each BLAS geometry
	var info := PackedInt64Array()          ## per geometry: vb address, ib address, vcount, flags
	var vbs: Array[RID] = []
	var ibs: Array[RID] = []
	var shared_ib := false
	var blas: RID
	var tris := 0
	var bytes := 0
	var used := 0                           ## frame of the last TLAS that held it (least recently used goes first)
	var dist := INF
	var kinds: Array = []

## A mesh with one set of materials: its records in the hit buffer start at `base`.
class Kind:
	var mesh: MeshEntry
	var mats: Array = []                    ## per mesh surface: [albedo Color, metallic, roughness, emission Color, class]
	var base := -1
	var mask := MASK_SOLID
	var key := ""                           ## in _kinds
	var slots := 0                          ## records it holds

## One tracked node and the TLAS instances it gives.
class Item:
	var node: GeometryInstance3D
	var multi := false
	var kind: Kind
	var mesh_id := 0
	var mat_id := 0                         ## override material, else the first surface override
	var root: Node3D                        ## a moving ancestor (a submarine): followed every frame
	var rel := Transform3D.IDENTITY         ## node relative to the root
	var xf := Transform3D.IDENTITY
	var center := Vector3.ZERO
	var radius := 1.0
	var cell := Vector3i.ZERO
	var big := false
	var visible := true
	var far := 0.0                          ## visibility_range_end, 0 = none
	var locals: Array[Transform3D] = []     ## multimesh instances
	var mm_cache := PackedFloat32Array()
	var mm_sig := Vector2i(-1, -1)          ## instance count, visible count
	var parsed := false                     ## instances made (only while near)
	var parsed_at := Vector3.INF            ## camera position when they were picked
	var insts: Array[RDAccelerationStructureInstance] = []
	var near := 0
	var dist := 0.0
	var set_blas := RID()                   ## what the instances were last filled with
	var set_kind: Kind
	var set_count := -1

class Tile:
	var key := Vector2i.ZERO
	var entry: MeshEntry
	var kind: Kind
	var inst: RDAccelerationStructureInstance
	var near := true

var budget_mb := 300.0
var reach := 48.0                           ## radius of the TLAS around the camera
var ground := true                          ## make ground tiles from WorldGen
var excluded: Array[Node] = []              ## systems whose meshes never count (player, fx, fauna, ...)
var terrain_root: Node
var sbt_range := 0
var frame := 0
# read by the effect and stats()
var tlas := RID()
var records := RID()
var tlas_count := 0
var blas_count := 0
var glass_count := 0
var vram_bytes := 0
var readbacks := 0
var read_ms := 0.0                          ## longest wait for mesh data so far, main thread
var sync_what := ""
var blas_ms := 0.0                          ## longest creation of one BLAS
var sync_max := 0.0                         ## longest gpu_sync() so far (uploads, builds, instance list)
var wait_max := 0.0                         ## the part of read_ms spent waiting for the GPU
var cpu_max := 0.0                          ## longest update() so far, without the reads
var cpu_ms := 0.0                           ## smoothed main thread time of update()

var _items := {}                            ## node instance id -> Item
var _grid := {}                             ## Vector3i -> Array of Item
var _big: Array = []
var _dynamic: Array = []
var _near: Array = []
var _pending: Array = []                    ## nodes that joined the tree, admitted next frame (they may be gone by then)
var _meshes := {}                           ## mesh RID id -> MeshEntry
var _kinds := {}                            ## String -> Kind
var _mat_ids := PackedInt64Array()
var _mat_refs: Array = []
var _mat_i := 0
var _free_recs := {}                        ## record count -> starts of freed runs
var _mats := {}                             ## material instance id -> Array
var _shader_ok := {}                        ## shader RID id -> bool
var _want: Array = []                       ## MeshEntry to read back
## Release builds of Godot 4.7 note no highest index for an index buffer (rendering_device.cpp, only #ifdef DEBUG_ENABLED) and then refuse
## every BLAS that has one. There the BLAS gets plain triangles; the shader still reads the index buffer by its address.
static var soup := not OS.is_debug_build()
var _soups: Array[Soup] = []
class Soup:                                 ## the triangles of an indexed surface written out, on a worker thread
	var pos: PackedVector3Array
	var idx: PackedInt32Array
	var out := PackedByteArray()
	var task := -1
	func _init(p: PackedVector3Array, i: PackedInt32Array) -> void: pos = p; idx = i; task = WorkerThreadPool.add_task(run, false, "rt triangles")
	func run() -> void: out = write(pos, idx)
	func ready() -> bool: return task < 0 or WorkerThreadPool.is_task_completed(task)
	func finish() -> void:
		if task >= 0: WorkerThreadPool.wait_for_task_completion(task); task = -1
	static func write(p: PackedVector3Array, ids: PackedInt32Array) -> PackedByteArray:
		var n := ids.size() - ids.size() % 3; var v := PackedVector3Array(); v.resize(n)
		for i in n: v[i] = p[ids[i]]
		return v.to_byte_array()
var _uploads: Array = []                    ## MeshEntry with data ready
var _drop: Array = []                       ## MeshEntry to free on the render thread
var _tiles := {}                            ## Vector2i -> Tile
var _tile_jobs := {}                        ## Vector2i -> WorkerThreadPool task
var _tile_done: Array = []                  ## [key, vb bytes] from workers
var _mx := Mutex.new()
var _tile_idx := PackedByteArray()
var _tile_icount := 0
var _tile_ib := RID()
var _tile_kind: Kind
var _tile_recs: Array[int] = []             ## record slots of dropped ground tiles, for the next ones
var _rec := PackedByteArray()
var _rec_count := 0
var _rec_cap := 0
var _rec_dirty := true
var _tlas_dirty := true
var _list: Array[RDAccelerationStructureInstance] = []
var _cam := Vector3.INF
var _sel_cam := Vector3.INF
var _sel_t := 0.0
var _read_t := 0.0
var _rr := 0
var _sel := 0
var _tlas_frame := 0
var _limit := INF                           ## m: nearer than reach while there are too many instances
var _parse_left := PARSE_PER_FRAME

func _init() -> void:
	_tile_kind = Kind.new()
	_tile_kind.mats = [[Color(1, 1, 1), 0.0, 0.95, Color(0, 0, 0), 0, 0]]
	var idx := PackedInt32Array()
	for z in TILE_N - 1:
		for x in TILE_N - 1:
			var a := z * TILE_N + x; var b := a + 1; var c := a + TILE_N; var d := c + 1
			if (x + z) & 1: idx.append_array([a, b, d, a, d, c])
			else: idx.append_array([a, b, c, b, d, c])
	_tile_idx = idx.to_byte_array(); _tile_icount = idx.size()

# ------------------------------------------------------------------------------------------------- tracking (main thread)
func add(n: Node) -> void:
	if (n is MeshInstance3D or n is MultiMeshInstance3D) and not _items.has(n.get_instance_id()): _pending.append(n)

func remove(n: Node) -> void:
	var it: Item = _items.get(n.get_instance_id())
	if it == null: return
	_items.erase(n.get_instance_id())
	_unplace(it)
	_dynamic.erase(it)
	if it.near == _sel: _near.erase(it); _tlas_dirty = true

func _admit(n: Node) -> void:
	if not n.is_inside_tree() or _items.has(n.get_instance_id()) or n.has_meta(&"rt_skip"): return
	for r: Node in excluded:
		if is_instance_valid(r) and (r == n or r.is_ancestor_of(n)): return
	if terrain_root and is_instance_valid(terrain_root) and n.get_parent() == terrain_root and n is MeshInstance3D and _is_ground(n as MeshInstance3D): return
	var it := Item.new(); it.node = n as GeometryInstance3D; it.multi = n is MultiMeshInstance3D
	it.root = _moving_root(n)
	if it.root: it.rel = it.root.global_transform.affine_inverse() * it.node.global_transform; _dynamic.append(it)
	_items[n.get_instance_id()] = it
	_refresh(it, true)

## The terrain's own ground tiles are replaced by tiles made from WorldGen here.
static func _is_ground(m: MeshInstance3D) -> bool:
	if m.mesh == null or m.mesh.get_surface_count() != 1: return false
	var mat := m.mesh.surface_get_material(0) as ShaderMaterial
	return mat != null and mat.shader != null and mat.shader.resource_path.contains("terrain")

static func _moving_root(n: Node) -> Node3D:
	var p := n
	while p != null:
		if p is RigidBody3D or p is CharacterBody3D or p is AnimatableBody3D: return p as Node3D
		if p is StructureView and (p as StructureView).structure != null and (p as StructureView).structure.kind == "sub": return p as Node3D
		if p.has_meta(&"rt_moving"): return p as Node3D
		p = p.get_parent()
	return null

## Reads the node again: mesh, materials, transforms, visibility. Marks the TLAS for a rebuild when something it holds changed.
## Instances (one per multimesh transform) exist only while the item is near the camera.
func _refresh(it: Item, first := false) -> void:
	var n := it.node
	var vis := n.is_visible_in_tree()
	var mesh: Mesh = (n as MeshInstance3D).mesh if not it.multi else ((n as MultiMeshInstance3D).multimesh.mesh if (n as MultiMeshInstance3D).multimesh else null)
	var mid := mesh.get_rid().get_id() if mesh else 0
	var over := n.material_override
	if over == null and not it.multi and mesh != null and (n as MeshInstance3D).get_surface_override_material_count() > 0: over = (n as MeshInstance3D).get_surface_override_material(0)
	var mat := over.get_instance_id() if over else 0
	var changed := first or vis != it.visible or mid != it.mesh_id or mat != it.mat_id
	it.visible = vis; it.far = n.visibility_range_end
	if mid != it.mesh_id or mat != it.mat_id or first:           # a lamp switched on usually means another material
		it.mesh_id = mid; it.mat_id = mat
		it.kind = _kind_of(n, mesh) if mesh else null
	var xf := n.global_transform
	if first: it.xf = Transform3D(Basis(), Vector3.INF)
	if it.root and is_instance_valid(it.root): it.rel = it.root.global_transform.affine_inverse() * xf
	if it.multi and it.parsed:
		var mm := (n as MultiMeshInstance3D).multimesh
		var sig := Vector2i(mm.instance_count, mm.visible_instance_count) if mm else Vector2i.ZERO
		# the engine keeps a CPU copy for multimeshes written instance by instance (and the terrain makes one): no readback
		if sig != it.mm_sig or (mm != null and mm.instance_count <= 256 and mm.buffer != it.mm_cache):     # big fields: counts only
			_parse(it); changed = true
	if xf != it.xf:
		it.xf = xf; changed = true
		_set_xforms(it)
		var box := n.get_aabb()
		var s := maxf(xf.basis.x.length(), maxf(xf.basis.y.length(), xf.basis.z.length()))
		it.center = xf * box.get_center(); it.radius = box.size.length() * 0.5 * s + 0.1
		if not it.root: _place(it)
	if changed and it.near == _sel: _tlas_dirty = true

## A multimesh's transforms, from its CPU buffer (rows of 3x4, then colour and custom data) or instance by instance.
func _parse(it: Item) -> void:
	var mm := (it.node as MultiMeshInstance3D).multimesh
	it.parsed = true
	it.locals.clear()
	if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
		it.mm_sig = Vector2i.ZERO; it.mm_cache = PackedFloat32Array(); _resize_insts(it, 0); return
	var buf := mm.buffer
	it.mm_cache = buf if mm.instance_count <= 256 else PackedFloat32Array()
	it.mm_sig = Vector2i(mm.instance_count, mm.visible_instance_count)
	var count := mm.instance_count if mm.visible_instance_count < 0 else mini(mm.visible_instance_count, mm.instance_count)
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var from_buf := buf.size() >= mm.instance_count * stride and mm.instance_count > 0
	# only the instances within reach of the camera (a rock field has thousands), at most MAX_ITEM_INSTANCES
	var inv := it.node.global_transform.affine_inverse()
	var here := inv * _cam if _cam != Vector3.INF else Vector3.ZERO
	var r2 := (reach + 4.0) * (reach + 4.0) / maxf(it.node.global_transform.basis.get_scale().x, 0.001) ** 2
	it.parsed_at = _cam
	_parse_left -= count
	var size := mm.mesh.get_aabb().size.length() * 0.5 if mm.mesh else 0.0
	var small := minf(r2, (size / TINY + REPARSE_MOVE) ** 2)         # beyond this one instance is too small to matter
	for i in count:
		var t: Transform3D
		if from_buf:
			var j := i * stride
			var dx := buf[j + 3] - here.x; var dy := buf[j + 7] - here.y; var dz := buf[j + 11] - here.z
			if _cam != Vector3.INF and dx * dx + dy * dy + dz * dz > small: continue
			t = Transform3D(Vector3(buf[j], buf[j + 4], buf[j + 8]), Vector3(buf[j + 1], buf[j + 5], buf[j + 9]), Vector3(buf[j + 2], buf[j + 6], buf[j + 10]), Vector3(buf[j + 3], buf[j + 7], buf[j + 11]))
		else: t = mm.get_instance_transform(i)
		if _cam != Vector3.INF and t.origin.distance_squared_to(here) > r2: continue
		it.locals.append(t)
		if it.locals.size() >= MAX_ITEM_INSTANCES: break
	_resize_insts(it, it.locals.size())
	_set_xforms(it)

## Forgets an item's instances when it is no longer near (memory stays bounded by what is near).
func _unparse(it: Item) -> void:
	it.insts.clear(); it.locals.clear(); it.parsed = false; it.set_count = -1
	it.mm_cache = PackedFloat32Array(); it.mm_sig = Vector2i(-1, -1)

func _resize_insts(it: Item, count: int) -> void:
	it.set_count = -1
	while it.insts.size() < count:
		var inst := RDAccelerationStructureInstance.new()
		inst.flags = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT
		it.insts.append(inst)
	it.insts.resize(count)

func _set_xforms(it: Item) -> void:
	if it.multi:
		for i in mini(it.locals.size(), it.insts.size()): it.insts[i].transform = it.xf * it.locals[i]
	elif not it.insts.is_empty(): it.insts[0].transform = it.xf

func _place(it: Item) -> void:
	var big := it.radius > CELL * 0.75
	var c := Vector3i((it.center / CELL).floor())
	if big == it.big and c == it.cell and (big or _grid.get(c, []).has(it)): return
	_unplace(it)
	it.big = big; it.cell = c
	if big: _big.append(it)
	else:
		if not _grid.has(c): _grid[c] = []
		_grid[c].append(it)

func _unplace(it: Item) -> void:
	if it.big: _big.erase(it)
	elif _grid.has(it.cell):
		var a: Array = _grid[it.cell]; a.erase(it)
		if a.is_empty(): _grid.erase(it.cell)

# ------------------------------------------------------------------------------------------------- materials
func _kind_of(n: GeometryInstance3D, mesh: Mesh) -> Kind:
	var key := str(mesh.get_rid().get_id())
	var mats: Array = []
	for s in mesh.get_surface_count():
		var m: Material = null
		if n is MeshInstance3D: m = (n as MeshInstance3D).get_active_material(s)
		else: m = n.material_override if n.material_override else mesh.surface_get_material(s)
		key += ":" + (str(m.get_instance_id()) if m else "0")
		mats.append(_material(m))
	if _kinds.has(key): return _kinds[key]
	var solid := 0; var glass := 0
	for m: Array in mats:
		if m[4] == 0: solid += 1
		elif m[4] == 1: glass += 1
	if solid + glass == 0: _kinds[key] = null; return null
	var k := Kind.new(); k.key = key; k.mats = mats; k.mask = MASK_GLASS if solid == 0 else MASK_SOLID
	k.mesh = _entry_for(mesh); k.mesh.kinds.append(k)
	_kinds[key] = k
	if k.mesh.state == 3: _write_records(k)
	return k

func _entry_for(mesh: Mesh) -> MeshEntry:
	var id := mesh.get_rid().get_id()
	var e: MeshEntry = _meshes.get(id)
	if e and e.ref.get_ref() == null: e = null
	if e == null:
		e = MeshEntry.new(); e.ref = weakref(mesh); _meshes[id] = e
	return e

## [albedo (linear), metallic, roughness, emission (linear), class 0 solid | 1 glass | 2 ignored, record flags]
func _material(m: Material) -> Array:
	if m == null: return [Color(0.5, 0.5, 0.5), 0.0, 0.8, Color(0, 0, 0), 0, 0]
	var id := m.get_instance_id()
	if not _mats.has(id): _mats[id] = _read_material(m); _mat_refs.append(weakref(m)); _mat_ids.append(id)
	return _mats[id]

## Materials change while they are used (lamps dim, metal glows): a few are read again every frame.
func _watch_materials() -> void:
	for i in mini(2, _mat_ids.size()):
		_mat_i = (_mat_i + 1) % _mat_ids.size()
		var id := _mat_ids[_mat_i]
		var m: Material = (_mat_refs[_mat_i] as WeakRef).get_ref()
		if m == null:                                              # gone: the last one takes its place
			_mats.erase(id); var z := _mat_ids.size() - 1
			_mat_ids[_mat_i] = _mat_ids[z]; _mat_refs[_mat_i] = _mat_refs[z]; _mat_ids.resize(z); _mat_refs.resize(z)
			if z == 0: return
			continue
		var old: Array = _mats[id]; var now := _read_material(m)
		if old == now: continue
		for k in now.size(): old[k] = now[k]                       # in place: the kinds hold this very array
		for kd: Kind in _kinds.values():
			if kd == null or kd.mesh.state != 3: continue
			for mm: Array in kd.mats: if is_same(mm, old): _write_records(kd); break

func _read_material(m: Material) -> Array:
	var out: Array = [Color(0.5, 0.5, 0.5), 0.0, 0.8, Color(0, 0, 0), 0, 0]
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		var alb := b.albedo_color.srgb_to_linear()
		if b.albedo_texture: alb *= 0.85                         # dirt and texture darken the plain colour a little
		var em := Color(0, 0, 0)
		if b.emission_enabled: em = b.emission.srgb_to_linear() * b.emission_energy_multiplier
		var cls := 0
		if b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX and b.blend_mode != BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA: cls = 2
		elif b.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS] and b.albedo_color.a < 0.97:
			cls = 1 if b.roughness < 0.35 and b.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED else 2
		if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: em += alb; alb = Color(0, 0, 0)
		var fl := (F_TINT | (F_SRGB if b.vertex_color_is_srgb else 0)) if b.vertex_color_use_as_albedo else 0
		out = [alb, b.metallic, b.roughness, em, cls, fl | (F_GLASS if cls == 1 else 0)]
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var path := sm.shader.resource_path if sm.shader else ""
		if path.ends_with("glass.gdshader"): out[4] = 1; out[2] = 0.05; out[5] = F_GLASS
		elif sm.shader == null or not _shader_usable(sm.shader): out[4] = 2
		elif path.ends_with("build/panel.gdshader"): out[0] = Color(1, 1, 1); out[2] = 0.5; out[5] = F_PANEL
		else:
			var look: Array = SHADER_LOOKS.get(path.get_file(), [])
			if not look.is_empty(): out[0] = look[0]; out[2] = look[1]
			for p: String in ["albedo", "albedo_color", "color", "base_color", "tint"]:
				var v: Variant = sm.get_shader_parameter(p)
				if v is Color: out[0] = (v as Color).srgb_to_linear(); break
				if v is Vector3: out[0] = Color((v as Vector3).x, (v as Vector3).y, (v as Vector3).z); break
			var r: Variant = sm.get_shader_parameter("roughness")
			if r is float: out[2] = r
			var mt: Variant = sm.get_shader_parameter("metallic")
			if mt is float: out[1] = mt
	return out

## Shaders that draw what the mesh is (not halos, beams, billboards or additive light).
func _shader_usable(sh: Shader) -> bool:
	var id := sh.get_rid().get_id()
	if _shader_ok.has(id): return _shader_ok[id]
	var code := sh.code
	var ok := true
	for bad: String in ["blend_add", "blend_mul", "blend_sub", "depth_draw_never", "MODELVIEW_MATRIX =", "hint_screen_texture", "shader_type particles", "shader_type canvas_item", "shader_type sky", "shader_type fog"]:
		if code.contains(bad): ok = false; break
	_shader_ok[id] = ok
	return ok

# ------------------------------------------------------------------------------------------------- per frame (main thread)
## Looks at the nodes that joined the tree, a few hundred per frame (also while the pass is off, so the list never piles up).
func admit() -> void:
	if not _pending.is_empty():
		var last := maxi(_pending.size() - ADMIT_PER_FRAME, 0)
		for i in range(last, _pending.size()):
			var n: Variant = _pending[i]
			if is_instance_valid(n): _admit(n as Node)
		_pending.resize(last)

func update(cam: Vector3, dt: float) -> void:
	var start := Time.get_ticks_usec()
	frame += 1
	_cam = cam
	admit()
	for it: Item in _dynamic:
		if not is_instance_valid(it.node) or not is_instance_valid(it.root): continue
		var xf := it.root.global_transform * it.rel
		if xf != it.xf:
			it.xf = xf; _set_xforms(it)
			var box := it.node.get_aabb()
			it.center = xf * box.get_center(); it.radius = box.size.length() * 0.5 + 0.1
			if it.near == _sel: _tlas_dirty = true
	_parse_left = PARSE_PER_FRAME
	_sel_t -= dt
	if _sel_t <= 0.0 or cam.distance_to(_sel_cam) > 6.0:
		_sel_t = SELECT_EVERY; _select(cam)
		if ground: _ground(cam)
	var n := _near.size()
	if n > 0:
		for i in mini(REFRESH_PER_FRAME, n):
			_rr = (_rr + 1) % n
			var it: Item = _near[_rr]
			if is_instance_valid(it.node) and it.node.is_inside_tree(): _refresh(it)
	_take_tiles()
	_watch_materials()
	_read_t -= dt
	if _read_t <= 0.0 and not _want.is_empty():
		_read_t = READ_EVERY if _near_wanted() else READ_EVERY * 2.5
		var t0 := Time.get_ticks_usec(); _read_meshes()
		if frame > 30: read_ms = maxf(read_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	elif frame > 60:
		cpu_max = maxf(cpu_max, (Time.get_ticks_usec() - start) / 1000.0)
		cpu_ms = lerpf(cpu_ms, (Time.get_ticks_usec() - start) / 1000.0, 0.05)

func _select(cam: Vector3) -> void:
	_sel_cam = cam
	_sel += 1
	var near: Array = []
	var span := ceili(reach / CELL)
	var c0 := Vector3i((cam / CELL).floor())
	for x in range(-span, span + 1):
		for y in range(-span, span + 1):
			for z in range(-span, span + 1):
				var a: Array = _grid.get(c0 + Vector3i(x, y, z), [])
				for it: Item in a: _consider(it, cam, near)
	for it: Item in _big: _consider(it, cam, near)
	for it: Item in _dynamic: _consider(it, cam, near)
	var total := 0
	for it: Item in near: total += it.insts.size()
	if total > MAX_INSTANCES:
		near.sort_custom(func(a: Item, b: Item) -> bool: return a.dist < b.dist)
		var keep := 0; total = 0
		while keep < near.size() and total + (near[keep] as Item).insts.size() <= MAX_INSTANCES:
			total += (near[keep] as Item).insts.size(); keep += 1
		_limit = maxf((near[keep] as Item).dist * 0.95, 4.0)         # look less far until it thins out
		for i in range(keep, near.size()): (near[i] as Item).near = 0; _unparse(near[i])
		near.resize(keep)
	elif total < MAX_INSTANCES * 0.7: _limit = minf(_limit * 1.03, reach) if _limit < reach else reach
	var changed := near.size() != _near.size()
	for it: Item in _near:
		if it.near != _sel:
			changed = true
			_unparse(it)
	_near = near
	if changed: _tlas_dirty = true

func _consider(it: Item, cam: Vector3, near: Array) -> void:
	if not is_instance_valid(it.node): return
	var d := it.center.distance_to(cam) - it.radius
	if d > minf(reach, _limit): return
	it.visible = it.node.is_visible_in_tree()
	if it.kind == null:
		var m: Mesh = (it.node as MeshInstance3D).mesh if not it.multi else ((it.node as MultiMeshInstance3D).multimesh.mesh if (it.node as MultiMeshInstance3D).multimesh else null)
		if m != null and m.get_rid().get_id() != it.mesh_id: _refresh(it)
	if it.kind == null or not it.visible: return
	if it.far > 0.0 and d > it.far: return
	if d > 6.0 and it.radius < d * TINY: return
	if it.multi:
		if not it.parsed or cam.distance_to(it.parsed_at) > REPARSE_MOVE:
			if _parse_left <= 0: _sel_t = 0.0                    # the rest next frame
			else: _parse(it); _tlas_dirty = true
	elif it.insts.is_empty():
		it.parsed = true; _resize_insts(it, 1); _set_xforms(it)
	if it.insts.is_empty(): return
	it.dist = d; it.near = _sel; near.append(it)
	var e := it.kind.mesh
	if e.state == 0: e.state = 1; e.dist = maxf(d, 0.0); _want.append(e)
	elif e.state == 1: e.dist = minf(e.dist, maxf(d, 0.0))

## Mesh data comes back from the GPU only through a full stall of the pipeline (RenderingServer.mesh_surface_get_arrays):
## read several meshes in one go, nearest first, a few times a second at most, and only for meshes near the camera.
func _read_meshes() -> void:
	_want.sort_custom(func(a: MeshEntry, b: MeshEntry) -> bool: return a.dist < b.dist)
	var bytes := 0; var taken := 0
	var t0 := Time.get_ticks_usec(); var first := 0.0
	while taken < _want.size() and bytes < READ_BYTES:
		if taken > 0 and (Time.get_ticks_usec() - t0) > first + READ_MS * 1000.0: break
		var e: MeshEntry = _want[taken]; taken += 1
		var mesh: Mesh = e.ref.get_ref() if e.ref else null
		if mesh == null: e.state = 4; continue
		e.packages.clear(); e.surf.clear()
		var size := _size_of(mesh)
		if size < 0 or size > MAX_MESH_VERTS: e.state = 4; continue
		if taken > 1 and bytes + size * 32 > READ_BYTES: taken -= 1; break           # next time
		for s in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			if mesh is ImmediateMesh: continue
			var a := mesh.surface_get_arrays(s)
			readbacks += 1
			if first == 0.0: first = float(Time.get_ticks_usec() - t0)          # this one waited for the GPU
			var v: Variant = a[Mesh.ARRAY_VERTEX]
			if not v is PackedVector3Array or (v as PackedVector3Array).size() < 3: continue
			var pos := v as PackedVector3Array
			if pos.size() > MAX_MESH_VERTS: continue
			var flags := 0
			var vb := pos.to_byte_array()
			var nr: Variant = a[Mesh.ARRAY_NORMAL]
			if nr is PackedVector3Array and (nr as PackedVector3Array).size() == pos.size(): vb.append_array((nr as PackedVector3Array).to_byte_array())
			else: flags |= F_FLAT
			var cl: Variant = a[Mesh.ARRAY_COLOR]
			if flags == 0 and cl is PackedColorArray and (cl as PackedColorArray).size() == pos.size(): vb.append_array((cl as PackedColorArray).to_byte_array()); flags |= F_COLORS
			var ix: Variant = a[Mesh.ARRAY_INDEX]
			var ib := PackedByteArray(); var icount := 0; var vcount := pos.size(); var made: Soup = null
			if ix is PackedInt32Array and (ix as PackedInt32Array).size() >= 3:
				var idx := ix as PackedInt32Array
				icount = idx.size() - idx.size() % 3
				ib = idx.to_byte_array(); flags |= F_INDEX
				if soup: made = Soup.new(pos, idx); _soups.append(made)
			else:
				vcount -= vcount % 3
			e.packages.append([vb, ib, vcount, icount, flags, s, made])
			e.surf.append(s)
			bytes += vb.size() + ib.size()
		e.state = 2 if not e.packages.is_empty() else 4
		if e.state == 2: _uploads.append(e)
	_want = _want.slice(taken)
	if frame > 30: wait_max = maxf(wait_max, first / 1000.0)

## Something close by still waits for its mesh.
func _near_wanted() -> bool:
	for e: MeshEntry in _want: if e.dist < 10.0: return true
	return false

## Vertex count of a mesh without reading it back (-1: not a triangle mesh this can trace).
static func _size_of(mesh: Mesh) -> int:
	if mesh is ImmediateMesh: return -1
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		var n := 0
		for s in am.get_surface_count():
			if am.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES: n += am.surface_get_array_len(s)
		return n
	return 0                                 # primitive meshes are made on the CPU and small

## The items with the most instances, for tests and tuning.
func heaviest(n: int) -> String:
	var a := _near.duplicate(); a.sort_custom(func(x: Item, y: Item) -> bool: return x.insts.size() > y.insts.size())
	var out := ""
	for it: Item in a.slice(0, n): out += "%d x %s  " % [it.insts.size(), str(it.node.get_path()).right(60)]
	return out

## Counters for tests and tuning.
func counts() -> Dictionary:
	var inst := 0
	for it: Item in _near: inst += it.insts.size()
	return {"items": _items.size(), "near": _near.size(), "instances": inst, "want": _want.size(), "uploads": _uploads.size(), "meshes": _meshes.size(), "tiles": _tiles.size()}

# ------------------------------------------------------------------------------------------------- ground tiles
func _ground(cam: Vector3) -> void:
	var r := reach * 0.9
	var lo := Vector2i(floori((cam.x - r) / TILE), floori((cam.z - r) / TILE))
	var hi := Vector2i(floori((cam.x + r) / TILE), floori((cam.z + r) / TILE))
	var keep := {}
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var k := Vector2i(x, z)
			var nx := clampf(cam.x, x * TILE, (x + 1) * TILE); var nz := clampf(cam.z, z * TILE, (z + 1) * TILE)
			if Vector2(cam.x - nx, cam.z - nz).length() > r: continue
			keep[k] = true
			if not _tiles.has(k) and not _tile_jobs.has(k) and _tile_jobs.size() < TILE_TASKS:
				var job := _make_tile.bind(k)
				_tile_jobs[k] = WorkerThreadPool.add_task(job, false, "rt ground")
	for k: Vector2i in _tiles.keys():
		var t: Tile = _tiles[k]
		var was := t.near
		t.near = keep.has(k)
		if was != t.near: _tlas_dirty = true
		var cx := (k.x + 0.5) * TILE; var cz := (k.y + 0.5) * TILE
		if Vector2(cam.x - cx, cam.z - cz).length() > reach + TILE * 2.0:
			_tiles.erase(k); _drop.append(t.entry); _tlas_dirty = true
			if t.kind.base >= 0: _tile_recs.append(t.kind.base)

## Worker thread: plain data only (WorldGen is static and thread safe; the terrain does the same).
func _make_tile(k: Vector2i) -> void:
	var n := TILE_N; var w := n + 2; var step := TILE / (n - 1)
	var x0 := k.x * TILE; var z0 := k.y * TILE
	var h := PackedFloat32Array(); h.resize(w * w)
	for z in w:
		for x in w: h[z * w + x] = WorldGen.height(x0 + (x - 1) * step, z0 + (z - 1) * step)
	var pos := PackedVector3Array(); pos.resize(n * n)
	var nrm := PackedVector3Array(); nrm.resize(n * n)
	var col := PackedColorArray(); col.resize(n * n)
	var i := 0
	for z in n:
		for x in n:
			var j := (z + 1) * w + x + 1; var y := h[j]
			var nn := Vector3(h[j - 1] - h[j + 1], 2.0 * step, h[j - w] - h[j + w]).normalized()
			pos[i] = Vector3(x * step, y, z * step); nrm[i] = nn
			var s := WorldGen.surface(x0 + x * step, z0 + z * step, y, nn.y)
			var c := SAND.lerp(ROCK, clampf(s.r, 0.0, 1.0)).lerp(BASALT, clampf(s.g, 0.0, 1.0)).lerp(CRUST, clampf(s.b, 0.0, 1.0) * 0.6)
			col[i] = c
			i += 1
	var vb := pos.to_byte_array(); vb.append_array(nrm.to_byte_array()); vb.append_array(col.to_byte_array())
	_mx.lock(); _tile_done.append([k, vb, Soup.write(pos, _tile_idx.to_int32_array()) if soup else PackedByteArray()]); _mx.unlock()

func _take_tiles() -> void:
	if _tile_jobs.is_empty(): return
	_mx.lock(); var done := _tile_done; _tile_done = []; _mx.unlock()
	for d: Array in done:
		var k: Vector2i = d[0]
		if _tile_jobs.has(k): WorkerThreadPool.wait_for_task_completion(_tile_jobs[k]); _tile_jobs.erase(k)
		if _tiles.has(k): continue
		var e := MeshEntry.new(); e.shared_ib = true; e.state = 2
		e.packages = [[d[1], PackedByteArray(), TILE_N * TILE_N, _tile_icount, 1 | 2, 0, d[2]]]; e.surf = PackedInt32Array([0])
		var kd := Kind.new(); kd.mats = _tile_kind.mats; kd.mesh = e; e.kinds.append(kd)
		if not _tile_recs.is_empty(): kd.base = _tile_recs.pop_back()
		var t := Tile.new(); t.key = k; t.entry = e; t.kind = kd
		t.inst = RDAccelerationStructureInstance.new()
		t.inst.transform = Transform3D(Basis(), Vector3(k.x * TILE, 0.0, k.y * TILE))
		t.inst.flags = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT
		_tiles[k] = t
		_uploads.append(e)

## Waits for the ground workers (before this object goes away).
func finish() -> void:
	for id: int in _tile_jobs.values(): WorkerThreadPool.wait_for_task_completion(id)
	_tile_jobs.clear()
	for t in _soups: t.finish()
	_soups.clear()

# ------------------------------------------------------------------------------------------------- GPU (render thread)
func gpu_sync(rd: RenderingDevice, f: int) -> void:
	var start := Time.get_ticks_usec()
	var left := BUILD_TRIS; var later: Array = []
	while not _uploads.is_empty() and left > 0 and Time.get_ticks_usec() - start < BUILD_MS * 1000.0:
		var e: MeshEntry = _uploads.pop_front()
		if e.state != 2: continue
		if e.packages.any(func(p: Array) -> bool: return p[6] is Soup and not (p[6] as Soup).ready()): later.append(e); continue
		_build(rd, e, f)
		left -= maxi(e.tris, 1)
	_uploads.append_array(later)
	if not _soups.is_empty():
		var open: Array[Soup] = []
		for t in _soups:
			if t.ready(): t.finish()
			else: open.append(t)
		_soups = open
	var built := Time.get_ticks_usec(); var listed := built
	for e: MeshEntry in _drop: _free_entry(rd, e); e.kinds.clear()      # a ground tile and its kind point at each other
	_drop.clear()
	if _rec_dirty or not records.is_valid(): _upload_records(rd)
	if _tlas_dirty or not tlas.is_valid():
		_tlas_dirty = false
		_list.clear()
		var glass := 0
		for it: Item in _near:
			var k := it.kind
			if k == null or k.mesh.state != 3 or not is_instance_valid(it.node): continue
			if _list.size() + it.insts.size() > MAX_INSTANCES: break
			if it.set_blas != k.mesh.blas or it.set_kind != k or it.set_count != it.insts.size():
				it.set_blas = k.mesh.blas; it.set_kind = k; it.set_count = it.insts.size()
				for inst: RDAccelerationStructureInstance in it.insts:
					inst.blas = k.mesh.blas; inst.id = k.base; inst.mask = k.mask; inst.hit_sbt_range = sbt_range
			_list.append_array(it.insts)
			k.mesh.used = f
			if k.mask == MASK_GLASS: glass += 1
		for t: Tile in _tiles.values():
			if not t.near or t.entry.state != 3 or _list.size() >= MAX_INSTANCES: continue
			t.inst.blas = t.entry.blas; t.inst.id = t.kind.base; t.inst.mask = MASK_SOLID; t.inst.hit_sbt_range = sbt_range
			_list.append(t.inst); t.entry.used = f
		if not tlas.is_valid():
			tlas = rd.tlas_create(MAX_INSTANCES, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
		_tlas_frame = f
		tlas_count = 0
		listed = Time.get_ticks_usec()
		if tlas.is_valid() and not _list.is_empty() and sbt_range != 0 and rd.tlas_build(tlas, _list) == OK: tlas_count = _list.size()
		glass_count = glass
	var made := Time.get_ticks_usec()
	if f % 30 == 0 or vram_bytes > int(budget_mb * 1048576.0): _evict(rd)
	if f % 15 == 0:
		blas_count = 0
		for e: MeshEntry in _meshes.values(): if e.state == 3: blas_count += 1
		for t: Tile in _tiles.values(): if t.entry.state == 3: blas_count += 1

	var ms := (Time.get_ticks_usec() - start) / 1000.0
	if f > 60 and ms > sync_max: sync_max = ms; sync_what = "%s ms: %d triangles in %.1f, list %.1f, TLAS %.1f, clean-up %.1f, longest BLAS %.1f" % [ms, BUILD_TRIS - left, (built - start) / 1000.0, (listed - built) / 1000.0, (made - listed) / 1000.0, (Time.get_ticks_usec() - made) / 1000.0, blas_ms]

func _build(rd: RenderingDevice, e: MeshEntry, f: int) -> void:
	var geoms: Array[RDAccelerationStructureGeometry] = []
	e.info.clear(); e.tris = 0; e.bytes = 0
	for p: Array in e.packages:
		var vbytes: PackedByteArray = p[0]; var ibytes: PackedByteArray = p[1]
		var vcount: int = p[2]; var icount: int = p[3]; var flags: int = p[4]
		if soup and flags & 1:
			# one buffer for all of it: triangles, then what the shader reads by address. The engine waits for the upload of the buffers a BLAS is
			# made of and of no others; an index buffer on its own was read before it had arrived, and the card was lost.
			var all: PackedByteArray = (p[6] as Soup).out if p[6] is Soup else p[6]
			while all.size() % 16 != 0: all.append(0)
			var at := all.size(); all.append_array(vbytes)
			while all.size() % 16 != 0: all.append(0)
			var ix := all.size(); all.append_array(_tile_idx if e.shared_ib else ibytes)
			var one := rd.vertex_buffer_create(all.size(), PackedByteArray(), BUF_FLAGS)
			if not one.is_valid(): continue
			rd.buffer_update(one, 0, all.size(), all); e.vbs.append(one)
			var tri := RDAccelerationStructureGeometry.new()
			tri.flags = GEO_FLAGS; tri.vertex_buffer = one; tri.vertex_offset = 0; tri.vertex_stride = 12; tri.vertex_count = icount
			tri.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
			geoms.append(tri)
			var base := rd.buffer_get_device_address(one)
			e.info.append(base + at); e.info.append(base + ix); e.info.append(vcount); e.info.append(flags)
			e.tris += icount / 3; e.bytes += all.size()
			continue
		# empty first, then filled through the staging blocks the engine already has: creating it with data waits for a transfer (10 ms and more)
		var vb := rd.vertex_buffer_create(vbytes.size(), PackedByteArray(), BUF_FLAGS)
		if not vb.is_valid(): continue
		rd.buffer_update(vb, 0, vbytes.size(), vbytes)
		e.vbs.append(vb)
		var ib := RID()
		if flags & 1:
			if e.shared_ib:
				if not _tile_ib.is_valid(): _tile_ib = rd.index_buffer_create(_tile_icount, RenderingDevice.INDEX_BUFFER_FORMAT_UINT32, _tile_idx, false, BUF_FLAGS)
				ib = _tile_ib
			else:
				ib = rd.index_buffer_create(icount, RenderingDevice.INDEX_BUFFER_FORMAT_UINT32, ibytes, false, BUF_FLAGS)       # with its data: the engine notes the highest index
				if ib.is_valid(): e.ibs.append(ib)
			if not ib.is_valid(): continue
		var g := RDAccelerationStructureGeometry.new()
		g.flags = GEO_FLAGS; g.vertex_buffer = vb; g.vertex_offset = 0; g.vertex_stride = 12; g.vertex_count = vcount
		g.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
		if ib.is_valid(): g.index_buffer = ib; g.index_offset = 0; g.index_count = icount
		geoms.append(g)
		e.info.append(rd.buffer_get_device_address(vb)); e.info.append(rd.buffer_get_device_address(ib) if ib.is_valid() else 0)
		e.info.append(vcount); e.info.append(flags)
		e.tris += (icount if flags & 1 else vcount) / 3
		e.bytes += vbytes.size() + (ibytes.size() if not e.shared_ib else 0)
	e.packages = []
	if geoms.is_empty(): e.state = 4; _free_buffers(rd, e); return
	var t0 := Time.get_ticks_usec()
	e.blas = rd.blas_create(geoms, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
	if not e.blas.is_valid() or rd.blas_build(e.blas) != OK:
		if e.blas.is_valid(): rd.free_rid(e.blas)
		e.blas = RID(); e.state = 4; _free_buffers(rd, e); return
	blas_ms = maxf(blas_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	e.bytes += e.tris * 160                 # the structure and its build scratch, roughly
	vram_bytes += e.bytes
	e.state = 3; e.used = f
	for k: Kind in e.kinds: _write_records(k)
	_tlas_dirty = true

func _write_records(k: Kind) -> void:
	var e := k.mesh
	var n := e.info.size() / 4
	if n == 0: return
	if k.base < 0:
		var free: Array = _free_recs.get(n, [])
		if free.is_empty(): k.base = _rec_count; _rec_count += n
		else: k.base = free.pop_back()
		k.slots = n
	var need := (k.base + n) * REC_BYTES
	if _rec.size() < need: _rec.resize(maxi(need, _rec.size() * 2))
	for g in n:
		var o := (k.base + g) * REC_BYTES
		var va := e.info[g * 4]; var ia := e.info[g * 4 + 1]
		_rec.encode_u32(o, va & 0xFFFFFFFF); _rec.encode_u32(o + 4, (va >> 32) & 0xFFFFFFFF)
		_rec.encode_u32(o + 8, ia & 0xFFFFFFFF); _rec.encode_u32(o + 12, (ia >> 32) & 0xFFFFFFFF)
		_rec.encode_u32(o + 16, e.info[g * 4 + 2]); _rec.encode_u32(o + 24, 0); _rec.encode_u32(o + 28, 0)
		var s := e.surf[g] if g < e.surf.size() else 0
		var m: Array = k.mats[s] if s < k.mats.size() else k.mats[0]
		var alb: Color = m[0]; var em: Color = m[3]
		var fl := e.info[g * 4 + 3]
		fl |= int(m[5]) if fl & F_COLORS else int(m[5]) & F_GLASS        # colour flags only count when the mesh has colours
		_rec.encode_u32(o + 20, fl & 0xFFFFFFFF)
		_rec.encode_float(o + 32, alb.r); _rec.encode_float(o + 36, alb.g); _rec.encode_float(o + 40, alb.b); _rec.encode_float(o + 44, m[1])
		_rec.encode_float(o + 48, em.r); _rec.encode_float(o + 52, em.g); _rec.encode_float(o + 56, em.b); _rec.encode_float(o + 60, m[2])
	_rec_dirty = true

func _upload_records(rd: RenderingDevice) -> void:
	_rec_dirty = false
	var used := maxi(_rec_count, 1) * REC_BYTES
	if _rec.size() < used: _rec.resize(used)
	if not records.is_valid() or used > _rec_cap * REC_BYTES:
		if records.is_valid(): rd.free_rid(records)
		_rec_cap = maxi(256, maxi(_rec_count, 1) * 2)
		var init := _rec.duplicate(); init.resize(_rec_cap * REC_BYTES)
		records = rd.storage_buffer_create(init.size(), init)
		return
	rd.buffer_update(records, 0, used, _rec)

## Least recently used first, never what the current TLAS holds.
func _evict(rd: RenderingDevice) -> void:
	var limit := int(budget_mb * 1048576.0)
	var dead: Array = []
	for id: int in _meshes:
		var e: MeshEntry = _meshes[id]
		if e.ref.get_ref() == null and e.used != _tlas_frame: dead.append(id)
	for id: int in dead:
		var e: MeshEntry = _meshes[id]
		_free_entry(rd, e); _meshes.erase(id)
		for k: Kind in e.kinds:                                    # its records go to the next mesh
			_kinds.erase(k.key)
			if k.base >= 0:
				if not _free_recs.has(k.slots): _free_recs[k.slots] = []
				_free_recs[k.slots].append(k.base)
				k.base = -1
		e.kinds.clear()
	if vram_bytes <= limit: return
	var old: Array = []
	for e: MeshEntry in _meshes.values():
		if e.state == 3 and e.used != _tlas_frame: old.append(e)
	old.sort_custom(func(a: MeshEntry, b: MeshEntry) -> bool: return a.used < b.used)
	for e: MeshEntry in old:
		if vram_bytes <= limit * 0.9: break
		_free_entry(rd, e)

func _free_entry(rd: RenderingDevice, e: MeshEntry) -> void:
	if e.state == 3: vram_bytes -= e.bytes
	if e.blas.is_valid(): rd.free_rid(e.blas)
	e.blas = RID()
	_free_buffers(rd, e)
	e.state = 0 if e.ref != null and e.ref.get_ref() != null else 4
	e.packages = []; e.info.clear()
	_uploads.erase(e)

func _free_buffers(rd: RenderingDevice, e: MeshEntry) -> void:
	for r: RID in e.vbs: if r.is_valid(): rd.free_rid(r)
	for r: RID in e.ibs: if r.is_valid(): rd.free_rid(r)
	e.vbs.clear(); e.ibs.clear()

func gpu_free(rd: RenderingDevice) -> void:
	finish()
	if tlas.is_valid(): rd.free_rid(tlas)
	tlas = RID()
	for e: MeshEntry in _meshes.values(): _free_entry(rd, e)
	for t: Tile in _tiles.values(): _free_entry(rd, t.entry)
	_tiles.clear()
	if _tile_ib.is_valid(): rd.free_rid(_tile_ib)
	_tile_ib = RID()
	if records.is_valid(): rd.free_rid(records)
	records = RID(); _rec_cap = 0; _rec_dirty = true; _tlas_dirty = true
	for k: Kind in _kinds.values(): if k: k.base = -1
	_rec_count = 0; vram_bytes = 0; tlas_count = 0; blas_count = 0
	clear()

## Forgets everything on the CPU side (and breaks the entry <-> kind references so they are freed).
func clear() -> void:
	finish()
	for e: MeshEntry in _meshes.values(): e.kinds.clear()
	for k: Kind in _kinds.values(): if k: k.mesh = null
	for t: Tile in _tiles.values(): t.entry.kinds.clear(); t.kind.mesh = null
	_meshes.clear(); _kinds.clear(); _items.clear(); _grid.clear(); _big.clear(); _dynamic.clear(); _near.clear(); _tiles.clear()
	_pending.clear(); _want.clear(); _uploads.clear(); _drop.clear(); _mats.clear(); _mat_ids.clear(); _mat_refs.clear(); _free_recs.clear(); _list.clear(); excluded.clear()

## Estimated GPU memory of everything here, MB.
func vram_mb() -> float:
	return (vram_bytes + _rec_cap * REC_BYTES + MAX_INSTANCES * 192) / 1048576.0
