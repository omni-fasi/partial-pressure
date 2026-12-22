extends DeviceVisual
## Enamel board on the wall with six hooks. Whatever part is on a hook hangs there as its real model, with a count when it is more than one.
const B := preload("res://art/devices/lib_b.gd")
const CELL := Vector2(0.62, 0.46)
const SAMPLE := ["part_motor", "part_propeller", "part_gauges", "part_pump", "", "part_board"]   ## for the build menu picture

var _hung: Array[MeshInstance3D] = []
var _count: Array[MeshInstance3D] = []
var _shown: Array[String] = []

static func hook(i: int) -> Vector3: return Vector3((i % 3 - 1) * CELL.x, 0.17 - (i / 3) * CELL.y - 0.04, 0.0)

func build() -> void:
	B.parts(self, "parts_rack", _make)
	for i in 6:
		var m := MeshInstance3D.new(); add_child(m); _hung.append(m)
		var c := MeshInstance3D.new(); c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(c); _count.append(c)
		_shown.append("?")
	var inv := device.inventory() if device else null
	if inv: inv.changed.connect(_hang_all.bind(inv)); _hang_all(inv)
	else:
		for i in 6: _hang(i, SAMPLE[i], 1)

func _hang_all(inv: Inventory) -> void:
	for i in 6:
		var s: Dictionary = inv.slots[i] if i < inv.slots.size() else {}
		_hang(i, s.get("id", ""), int(s.get("count", 0)))

func _hang(i: int, id: String, n: int) -> void:
	var key := "%s:%d" % [id, n]
	if _shown[i] == key: return
	_shown[i] = key
	var m := _hung[i]; var c := _count[i]
	m.visible = id != ""; c.visible = n > 1
	if id == "": return
	m.mesh = PartArt.mesh(id)
	var box := m.mesh.get_aabb(); var f := minf(1.0, minf(0.46 / box.size.x, minf(0.34 / box.size.y, 0.30 / box.size.z)))
	var at := hook(i)
	m.scale = Vector3.ONE * f
	m.position = Vector3(at.x, at.y, 0.07 + box.size.z * f * 0.5) - box.get_center() * f
	if n > 1:
		c.mesh = B.mesh("rack_count%d" % n, func(k: MeshKit) -> void: B.plate(k, "x%d" % n, Vector3.ZERO, 0.038, Vector3.ZERO, "paint_orange", DevKit.CHALK))
		c.position = Vector3(at.x + 0.22, at.y - 0.17, 0.34)

func _make(k: MeshKit, d: MeshKit) -> void:
	k.box(Vector3(1.96, 1.16, 0.03), Vector3(0, 0, 0.015), "paint_white", 0.008)
	for s in [-1.0, 1.0]:
		k.box(Vector3(2.0, 0.045, 0.06), Vector3(0, s * 0.577, 0.03), "paint_orange", 0.01)
		k.box(Vector3(0.045, 1.2, 0.06), Vector3(s * 0.977, 0, 0.03), "paint_orange", 0.01)
		for y in [-0.5, 0.5]: DevKit.bolt(k, 0.014, Vector3(s * 0.92, y, 0.03), "steel")
	for i in 6:
		var at := hook(i)
		k.box(Vector3(0.52, 0.024, 0.28), Vector3(at.x, at.y - 0.19, 0.17), "steel_dark", 0.005)          # cradle
		k.box(Vector3(0.52, 0.045, 0.014), Vector3(at.x, at.y - 0.178, 0.315), "paint_orange", 0.004)
		for s in [-1.0, 1.0]: d.box(Vector3(0.02, 0.02, 0.29), Vector3(at.x + s * 0.2, at.y - 0.212, 0.155), "steel", 0.003)
		d.tube(PackedVector3Array([Vector3(at.x, at.y + 0.2, 0.02), Vector3(at.x, at.y + 0.2, 0.1), Vector3(at.x, at.y + 0.155, 0.105)]), 0.011, "brass", 8, 0.02)
	B.plate(d, "PARTS", Vector3(0, 0.5, 0.032), 0.05)
