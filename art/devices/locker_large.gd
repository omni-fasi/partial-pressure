extends DeviceVisual
## Cargo rack. Crates, drums and cases appear as it fills up.
const B := preload("res://art/devices/lib_b.gd")
const SHELVES := [0.14, 0.78, 1.42]
var _goods: MeshInstance3D
var _shown := -1
var _word: MeshInstance3D
var _named := ""

func build() -> void:
	B.parts(self, "locker_large", _make)
	_goods = MeshInstance3D.new(); add_child(_goods); _stock(6)
	var inv := device.inventory() if device else null
	if inv: inv.changed.connect(_count.bind(inv)); _count(inv)
	_word = MeshInstance3D.new(); _word.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _word.visible = false; add_child(_word)
	refresh(0.0)

## The label hangs under the top rail.
func refresh(_dt: float) -> void:
	var w := Stores.label_of(device) if device else ""
	if w == _named: return
	_named = w; _word.visible = w != ""
	if w != "": _word.mesh = B.mesh("rack_label_" + w, _sign.bind(w))
static func _sign(k: MeshKit, w: String) -> void:
	k.box(Vector3(0.78, 0.2, 0.012), Vector3(0, 1.77, 0.384), "paint_orange", 0.004); k.box(Vector3(0.73, 0.155, 0.014), Vector3(0, 1.77, 0.387), "paint_white", 0.003)
	B.text(k, w.to_upper(), Vector3(0, 1.77, 0.395), 0.074)

func _count(inv: Inventory) -> void:
	var used := 0
	for s in inv.slots: if not s.is_empty(): used += 1
	_stock(ceili(9.0 * used / maxi(inv.slots.size(), 1)))
func _stock(n: int) -> void:
	if n == _shown: return
	_shown = n; _goods.mesh = B.mesh("rack_goods%d" % n, _load_up.bind(n)); _goods.visible = n > 0

func _load_up(k: MeshKit, n: int) -> void:
	for i in n:
		var p := Vector3(-0.62 + 0.62 * (i % 3), SHELVES[i / 3] + 0.012, 0.0)
		match [0, 1, 2, 3, 0, 1, 2, 3, 0][i]:
			0:                                              # slatted case
				k.box(Vector3(0.54, 0.4, 0.58), p + Vector3(0, 0.2, 0), "paint_orange", 0.02)
				for y in [0.09, 0.31]: k.box(Vector3(0.56, 0.05, 0.6), p + Vector3(0, y, 0), "paint_dark", 0.008)
				B.latch(k, p + Vector3(-0.15, 0.2, 0.29), 0.09); B.latch(k, p + Vector3(0.15, 0.2, 0.29), 0.09)
			1:                                              # two drums
				for x in [-0.14, 0.14]:
					k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.13, 0.14), Vector2(0.138, 0.15), Vector2(0.13, 0.16), Vector2(0.13, 0.3), Vector2(0.138, 0.31), Vector2(0.13, 0.32), Vector2(0.13, 0.44), Vector2(0.12, 0.44), Vector2(0.12, 0.43), Vector2(0, 0.43)]), p + Vector3(x, 0, 0.05), B.teal() if x < 0.0 else "paint_yellow", Vector3.ZERO, 22)
					k.cyl(0.02, 0.014, p + Vector3(x + 0.06, 0.435, 0.05), "steel", Vector3.ZERO, 8, 0.002)
			2:                                              # white container with lid
				k.box(Vector3(0.5, 0.32, 0.56), p + Vector3(0, 0.16, 0), "paint_white", 0.03); k.box(Vector3(0.54, 0.06, 0.6), p + Vector3(0, 0.34, 0), "paint_white", 0.02); DevKit.handle(k, 0.16, p + Vector3(0, 0.2, 0.28), Vector3.ZERO, "rubber", 0.01, 0.03)
				k.box(Vector3(0.14, 0.09, 0.004), p + Vector3(0.12, 0.1, 0.281), "paint_teal", 0.0)
			3:                                              # tote full of ore
				k.box(Vector3(0.52, 0.3, 0.58), p + Vector3(0, 0.15, 0), "steel_dark", 0.02); k.box(Vector3(0.55, 0.03, 0.61), p + Vector3(0, 0.295, 0), "steel", 0.006)
				for j in 9: k.sphere(0.075, p + Vector3(-0.16 + 0.16 * (j % 3), 0.31 + 0.012 * (j % 2), -0.18 + 0.18 * (j / 3)), "rust", 6)

func _make(k: MeshKit, d: MeshKit) -> void:
	for x in [-0.96, 0.96]:
		for z in [-0.36, 0.36]:
			k.box(Vector3(0.06, 1.98, 0.06), Vector3(x, 0.99, z), "paint_teal", 0.005); k.box(Vector3(0.09, 0.02, 0.09), Vector3(x, 0.01, z), "steel_dark", 0.004)
			for i in 9: d.box(Vector3(0.004, 0.04, 0.018), Vector3(x + signf(x) * 0.031, 0.25 + 0.2 * i, z), "black", 0.0)
		k.tube(PackedVector3Array([Vector3(x, 0.2, -0.33), Vector3(x, 0.95, 0.33), Vector3(x, 1.7, -0.33)]), 0.013, "steel", 6, 0.0)
	for y in SHELVES:
		k.box(Vector3(1.86, 0.02, 0.72), Vector3(0, y, 0), "steel_dark", 0.0)
		for z in [-0.36, 0.36]: k.box(Vector3(1.86, 0.08, 0.03), Vector3(0, y - 0.02, z), "paint_orange", 0.004)
	k.box(Vector3(1.86, 0.06, 0.03), Vector3(0, 1.95, -0.36), "paint_orange", 0.004); k.box(Vector3(1.86, 0.1, 0.03), Vector3(0, 1.92, 0.36), "paint_teal", 0.004)
	for s in [-1.0, 1.0]: k.tube(PackedVector3Array([Vector3(-0.93 * s, 0.2, -0.38), Vector3(0.93 * s, 1.9, -0.38)]), 0.01, "steel", 6, 0.0)
	for y in SHELVES: k.tube(PackedVector3Array([Vector3(-0.95, y + 0.17, 0.375), Vector3(0.0, y + 0.145, 0.385), Vector3(0.95, y + 0.17, 0.375)]), 0.012, "paint_yellow", 6, 0.3)          # cargo straps
	B.plate(d, "CARGO", Vector3(-0.6, 1.92, 0.376), 0.034); B.text(d, "MAX 400 KG PER SHELF", Vector3(0.45, 1.92, 0.376), 0.024, Vector3.ZERO, DevKit.CHALK)
