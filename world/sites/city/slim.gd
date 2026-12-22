extends RefCounted
## Makes the town cheap to draw. A StructureView keeps one MultiMesh per 10 m block and plate model, right for a base that grows
## but some four hundred draw calls for a town that never does. This folds them together once the view exists: outer faces into
## two halves of the town, inner faces into one group per building drawn only near it. Plates keep working exactly as before
## (every slot stays valid), so cutting, welding and wear are untouched. Machines, doors and crates get short draw distances.
const Batch := preload("res://build/batch.gd")
const B := 10.0                                   ## m: a StructureView block
const IN_FAR := 23.0                              ## m from the middle of a group of rooms: beyond it the murk hides them
const PanelKit := preload("res://build/panel_kit.gd")
const Kit := preload("res://world/sites/city/kit.gd")
const SMALL := 22.0                               ## m: machines, doors, short cables
const DEVICE := 11.0                               ## m: a breaker, a lamp, a vent: many small parts each
const HALF := 4                                   ## blocks: where the west half ends

## True once done; false while the view does not exist yet.
static func apply(s: Structure) -> bool:
	var v := s.body as StructureView if s and is_instance_valid(s.body) else null
	if v == null or v._batches.is_empty(): return false
	_merge(v)
	for c: Node in v.get_children():
		if c.get("visual") != null or String(c.get_script().resource_path if c.get_script() else "").ends_with("door_node.gd"):
			var big: float = 1.0
			var d: Device = c.get("device") as Device if c.get("device") != null else null
			if d: var sz: Vector3 = d.def.get("size", Vector3.ONE); big = maxf(sz.x, maxf(sz.y, sz.z))
			reach(c, SMALL if d == null else (DEVICE if big < 1.8 or d.def_id == "battery_bank" else 32.0), d == null)
			if d == null: _age(c)
		elif c is MeshInstance3D and (c as MeshInstance3D).get_aabb().get_longest_axis_size() < 9.0:      # a pipe or cable inside one building
			(c as MeshInstance3D).visibility_range_end = SMALL; (c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

## A door or hatch wears the same dead paint as the hull round it. Its lamp and glass keep their own surfaces.
static func _age(n: Node) -> void:
	var clean: Material = PanelKit.material()
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh: for i in mi.mesh.get_surface_count(): if mi.get_active_material(i) == clean: mi.set_surface_override_material(i, Kit.material(0))

## Every mesh under `n` is drawn only this near, with or without a shadow. Meshes that already stop sooner keep their own reach.
static func reach(n: Node, far: float, shadows := false) -> void:
	for m: Node in n.find_children("*", "GeometryInstance3D", true, false):
		var g := m as GeometryInstance3D
		if g.visibility_range_end <= 0.0 or g.visibility_range_end > far: g.visibility_range_end = far
		if not shadows: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _inner(id: String) -> bool: return id.contains("/in") or id == "rungs"

static func _merge(v: StructureView) -> void:
	var groups := {}                              # group key -> [mesh id, [batch keys]]
	for key: String in v._batches:
		var cut := key.find("|"); var id := key.substr(cut + 1); var at := key.substr(0, cut).split(",")
		var bx := int(at[0]); var bz := int(at[2]); var inner := _inner(id)
		var g := ("in,%d,%d|" % [int(floorf(bx / 2.0)), 1 if bz >= 2 else 0] if inner else "out,%d|" % (0 if bx < HALF else 1)) + id
		if not groups.has(g): groups[g] = [id, inner, []]
		(groups[g][2] as Array).append(key)
	for g: String in groups:
		var id: String = groups[g][0]; var inner: bool = groups[g][1]; var old := {}
		for key: String in groups[g][2]: old[v._batches[key]] = true
		var box := AABB(); var first := true; var n := 0
		for b: Batch in old: box = b.node.custom_aabb if first else box.merge(b.node.custom_aabb); first = false; n += b.size()
		var mesh: Mesh = (old.keys()[0] as Batch)._mm.mesh
		var one := Batch.new(mesh, box, 0.0)
		one._mm.instance_count = maxi(8, n + 4)
		for b: Batch in old:
			for i in b._slots.size():
				var sl: Batch.Slot = b._slots[i]; sl.batch = one; sl.i = one._slots.size()
				one._slots.append(sl); one._xf.append(b._xf[i]); one._cu.append(b._cu[i])
				one._mm.set_instance_transform(sl.i, b._xf[i]); one._mm.set_instance_custom_data(sl.i, b._cu[i])
			b._slots.clear(); b.node.queue_free()
		one._mm.visible_instance_count = one._slots.size()
		one.node.visibility_range_end = IN_FAR if inner else (60.0 if id in ["node", "foot"] else (130.0 if id == "leg" else 300.0))       # as far as the windows and the growth on it
		# the outer plates throw the shadow of the whole hull: their inner halves, beams and glass need not
		if inner or id in ["node", "leg", "foot", "beam/out"] or id.begins_with("glass"): one.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not id.begins_with("glass"): one.node.material_override = Kit.material(1 if inner else 0)              # derelict steel for every plate, beam and leg
		v.add_child(one.node)
		for key: String in groups[g][2]: v._batches[key] = one
