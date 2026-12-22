extends Node3D
## The boat's name on both sides of the bow: an enamel board in the boat's colour, bolted across the hull's stiffeners. Lies on the plain
## plate nearest the bow with nothing in the way, and stays off when there is none. SubBody calls sync() every other second.
const SIZE := Vector2(1.96, 0.40)
const UP := 0.68                                ## m above the middle of the plate, clear of tanks hung low
const OUT := 0.232                              ## m from the grid plane: the stiffeners end at 0.22
const CREAM := Color(0.86, 0.80, 0.66)
var _was := ""
static var _font: Font

func sync(b: SubBody) -> void:
	var s := b.structure
	if s == null: return
	var paint: Color = b.helm.call("paint") if b.helm else Color.BLACK
	var at := [_place(b, -1.0), _place(b, 1.0)] if b.helm and not s.compartments.is_empty() else [null, null]
	var now := "%s|%s|%s" % [s.name, paint.to_html(), at]
	if now == _was: return
	_was = now
	for c in get_children(): remove_child(c); c.queue_free()
	for xf: Variant in at: if xf is Transform3D: _board(xf, s.name, paint)

## Middle of the board on this side (-1 port, 1 starboard), or null.
func _place(b: SubBody, side: float) -> Variant:
	var s := b.structure; var f := b._fwd; var n := f.cross(Vector3.UP) * side; var d := Vector3i(n.round()); var best: Variant = null; var far := -INF
	for c: Vector3i in s.cell_comp:
		var k := Structure.face_key(c, d); var p: Panel3 = s.panels.get(k)
		if p == null or p.ruptured or not p.type.begins_with("hull") or s.cell_comp.has(c + d): continue
		var mid := Structure.face_center(k); var xf := Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), mid + n * OUT + Vector3.UP * UP); var ahead := mid.dot(f) + mid.y * 0.1
		if ahead > far and _clear(s, xf): far = ahead; best = xf
	return best
static func _clear(s: Structure, xf: Transform3D) -> bool:
	var inv := xf.affine_inverse()
	for d: Device in s.devices.values():
		var z: Vector3 = d.def.get("size", Vector3.ONE); var m := inv * SubBody._mid(d); var b := inv.basis * d.xform.basis
		var h := (b.x * z.x).abs() * 0.5 + (b.y * z.y).abs() * 0.5 + (b.z * z.z).abs() * 0.5
		if m.z + h.z > 0.0 and m.z - h.z < 0.5 and absf(m.x) < h.x + SIZE.x * 0.5 and absf(m.y) < h.y + SIZE.y * 0.5: return false
	return true

func _board(xf: Transform3D, text: String, paint: Color) -> void:
	var k := MeshKit.new(); var cream := Mats.tint("paint_white", CREAM); var w := SIZE.x * 0.5; var h := SIZE.y * 0.5
	k.box(Vector3(SIZE.x, SIZE.y, 0.028), Vector3(0, 0, 0.0), cream, 0.01); k.box(Vector3(SIZE.x - 0.05, SIZE.y - 0.05, 0.012), Vector3(0, 0, 0.012), Mats.tint("paint_white", paint), 0.004)
	for x: float in [-0.625, 0.625]: for y: float in [-h + 0.055, h - 0.055]: DevKit.bolt(k, 0.014, Vector3(x, y, 0.018), "steel")
	for x: float in [-0.625, 0.625]: k.box(Vector3(0.05, SIZE.y * 0.7, 0.05), Vector3(x, 0, -0.03), "steel_dark", 0.0)
	var n := k.node(); n.transform = xf; n.visibility_range_end = 70.0; add_child(n)
	if _font == null: _font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	var t := TextMesh.new(); t.font = _font; t.text = text.to_upper(); t.font_size = 64; t.pixel_size = 0.0052; t.depth = 0.0; t.curve_step = 1.0
	var l := MeshInstance3D.new(); l.mesh = t; l.material_override = cream; l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; l.visibility_range_end = 60.0
	var wide := t.get_aabb().size.x; var fit := minf(1.4, (w * 2.0 - 0.22) / maxf(wide, 0.1))
	l.transform = xf * Transform3D(Basis.from_scale(Vector3(fit, fit, 1.0)), Vector3(0, 0, 0.0205)); add_child(l)
