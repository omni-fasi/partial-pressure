extends Node3D
## Water lying in the rooms of one structure, and the pool surface in open floors with air above and sea below.
const Kit := preload("res://build/panel_kit.gd")
const Art := preload("res://build/panel_art.gd")
const STEPS := 6                                ## surface quads per cell edge

class Room:
	var comp: Compartment
	var node: MeshInstance3D
	var layer := -1
	var y := 0.0
	var agit := 0.0
class Pool:
	var key: Vector4i
	var node: MeshInstance3D

var structure: Structure
var _rooms: Array[Room] = []
var _pools: Array[Pool] = []
var _t := 0.0
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = load("res://build/water.gdshader"); _mat.set_shader_parameter("noise_t", Kit.noise_tex(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5))
	return _mat

func _ready() -> void:
	var env := Game.sys("env")
	material().set_shader_parameter("detail", 1.0 if env and env.has_method("feed") else 0.0)

func _node() -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.material_override = material(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false
	add_child(n)
	return n

func rebuild() -> void:                          ## after rooms or floor openings changed
	var old := {}
	for r in _rooms: old[r.comp.id] = r.y; r.node.queue_free()
	_rooms.clear()
	for c in structure.compartments:
		var r := Room.new(); r.comp = c; r.node = _node(); r.y = old.get(c.id, c.level()); _rooms.append(r)
	for p in _pools: p.node.queue_free()
	_pools.clear()
	for k: Vector4i in structure.panels:
		if k.w == 1 and (structure.panels[k] as Panel3).open_area() > 0.3:
			var p := Pool.new(); p.key = k; p.node = _node(); p.node.position = Structure.face_center(k)
			var w := 2.4
			match Art.form((structure.panels[k] as Panel3).type):
				"moonpool": w = Art.POOL + 0.02
				"hatch": w = 1.0
			p.node.mesh = _patch(w); _pools.append(p)
	_check_pools()

func _check_pools() -> void:                     ## a pool shows only while the room above is dry down to the floor and the space below is wet
	for p in _pools:
		var c := Structure.face_cells(p.key); var up: Compartment = structure.cell_comp.get(c[1]); var down: Compartment = structure.cell_comp.get(c[0])
		var y := (c[1].y) * Defs.CELL
		p.node.visible = up != null and not up.is_wet_at(y + 0.05) and (down == null or down.is_wet_at(y - 0.1)) and (down != null or structure.to_world(p.node.position).y < 0.0)

func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0: _t = 0.2; _check_pools()
	for r in _rooms:
		var to := r.comp.level(); var floor_y := r.comp.y_min * Defs.CELL
		var show_it := r.comp.water > 0.01 and not r.comp.flooded() and to > floor_y + Art.H * 0.6
		r.node.visible = show_it
		if not show_it: r.y = to; r.agit = 0.0; continue
		r.agit = lerpf(r.agit, clampf(absf(to - r.y) * 14.0, 0.0, 1.0), minf(1.0, dt * 2.5))
		r.y = to if absf(to - r.y) > 1.5 else lerpf(r.y, to, minf(1.0, dt * 9.0))
		var layer := clampi(int(floorf((r.y - floor_y) / Defs.CELL)), 0, r.comp.layers.size() - 1)
		if layer != r.layer: r.layer = layer; r.node.mesh = _sheet(r.comp, r.comp.y_min + layer)
		r.node.position.y = r.y; r.node.set_instance_shader_parameter("rough_water", r.agit)

## One flat grid over every cell of the room in this layer; vertex colour marks the walls.
static func _sheet(comp: Compartment, layer: int) -> ArrayMesh:
	var has := {}
	for c in comp.cells:
		if c.y == layer: has[Vector2i(c.x, c.z)] = true
	var v := PackedVector3Array(); var col := PackedColorArray(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
	for q: Vector2i in has:
		var base := v.size()
		for j in STEPS + 1: for i in STEPS + 1:
			var f := Vector2(i, j) / STEPS; v.append(Vector3((q.x + f.x) * Defs.CELL, 0, (q.y + f.y) * Defs.CELL)); nn.append(Vector3.UP)
			var d := 9.0
			if not has.has(q + Vector2i(-1, 0)): d = minf(d, f.x)
			if not has.has(q + Vector2i(1, 0)): d = minf(d, 1.0 - f.x)
			if not has.has(q + Vector2i(0, -1)): d = minf(d, f.y)
			if not has.has(q + Vector2i(0, 1)): d = minf(d, 1.0 - f.y)
			col.append(Color(clampf(1.0 - d * 4.0, 0.0, 1.0), 0, 0))
		_weave(ix, base, STEPS)
	return _bake(v, nn, col, ix)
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
