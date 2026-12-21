extends RefCounted
## A MultiMesh whose instances can be added and removed one by one. Hands out Slots that stay valid while others come and go.
class Slot:
	var batch: RefCounted
	var i := 0

var node := MultiMeshInstance3D.new()
var _mm := MultiMesh.new()
var _slots: Array[Slot] = []
var _xf: Array[Transform3D] = []
var _cu := PackedColorArray()

func _init(mesh: Mesh, box: AABB, far := 0.0) -> void:
	_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_custom_data = true; _mm.mesh = mesh
	node.multimesh = _mm; node.custom_aabb = box
	if far > 0.0: node.visibility_range_end = far
func size() -> int: return _slots.size()
func dispose() -> void: _slots.clear()               ## slots point back here: break the circle when the view goes

func add(xf: Transform3D, custom: Color) -> Slot:
	var s := Slot.new(); s.batch = self; s.i = _slots.size()
	_slots.append(s); _xf.append(xf); _cu.append(custom)
	if _slots.size() > _mm.instance_count:                     # growing wipes the buffer: write it all again
		_mm.instance_count = maxi(8, _slots.size() * 2)
		for k in _slots.size(): _mm.set_instance_transform(k, _xf[k]); _mm.set_instance_custom_data(k, _cu[k])
	else: _mm.set_instance_transform(s.i, xf); _mm.set_instance_custom_data(s.i, custom)
	_mm.visible_instance_count = _slots.size()
	return s

func remove(s: Slot) -> void:
	var last := _slots.size() - 1
	if s.i != last:                                            # the last one moves into the hole
		var m := _slots[last]
		_slots[s.i] = m; _xf[s.i] = _xf[last]; _cu[s.i] = _cu[last]; m.i = s.i
		_mm.set_instance_transform(m.i, _xf[m.i]); _mm.set_instance_custom_data(m.i, _cu[m.i])
	_slots.pop_back(); _xf.pop_back(); _cu.resize(last)
	_mm.visible_instance_count = last

func set_custom(s: Slot, c: Color) -> void:
	_cu[s.i] = c; _mm.set_instance_custom_data(s.i, c)
func custom(s: Slot) -> Color: return _cu[s.i]
