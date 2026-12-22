extends StyleBox
## Surfaces with thickness, drawn from flat shapes so they stay sharp at any size and cost nothing until something changes.
## key: a raised cap you can press. well: a cut into the panel. plate: a riveted sheet, with an orange strip when `strip` > 0.
enum { KEY, WELL, PLATE }
var kind := KEY
var face := Color.WHITE
var edge := Color("2b2820")              ## dark outline
var radius := 5
var strip := 0.0                         ## height of the coloured band along the top
var strip_color := Color("f2762e")
var screws := 0.0                        ## radius of the corner screws, 0 = none
var screw_in := Vector2(18, 18)          ## how far they sit from the corners
var down := false                        ## a key that is pushed in
var ring := Color.TRANSPARENT            ## second line inside the outline: focus or choice
var _f := StyleBoxFlat.new()

static func make(kind_: int, face_: Color, side := 13.0, top := 8.0, radius_ := 5) -> StyleBox:
	var b: StyleBox = load("res://ui/widgets/bevel.gd").new(); b.kind = kind_; b.face = face_; b.radius = radius_
	b.content_margin_left = side; b.content_margin_right = side; b.content_margin_top = top; b.content_margin_bottom = top
	return b
func _flat(ci: RID, r: Rect2, c: Color, rad: int, low_rad := -1) -> void:
	_f.bg_color = c; _f.draw_center = true; _f.set_border_width_all(0); _f.set_corner_radius_all(rad)
	if low_rad >= 0: _f.corner_radius_bottom_left = low_rad; _f.corner_radius_bottom_right = low_rad
	_f.draw(ci, r)
func _line(ci: RID, r: Rect2, c: Color, rad: int, l: int, t: int, right: int, b: int) -> void:
	_f.draw_center = false; _f.border_color = c; _f.border_width_left = l; _f.border_width_top = t; _f.border_width_right = right; _f.border_width_bottom = b
	_f.set_corner_radius_all(rad); _f.draw(ci, r)

func _draw(ci: RID, r: Rect2) -> void:
	match kind:
		KEY: _key(ci, r)
		WELL: _well(ci, r)
		_: _plate(ci, r)

func _key(ci: RID, r: Rect2) -> void:
	_flat(ci, r, edge, radius + 1)
	var q := r.grow(-1.5)
	if down:
		_flat(ci, q, face.darkened(0.10), radius); _line(ci, q, Color(0, 0, 0, 0.28), radius, 0, 3, 0, 0)
	else:
		_flat(ci, q, face.darkened(0.34), radius)                               # the side of the cap
		q.size.y -= 3.0; _flat(ci, q, face.lightened(0.45), radius)            # light catches its upper edge
		q.position.y += 1.5; q.size.y -= 1.5; _flat(ci, q, face, radius)
	if ring.a > 0.0: _line(ci, r.grow(-1.0), ring, radius, 2, 2, 2, 2)
func _well(ci: RID, r: Rect2) -> void:
	_flat(ci, r, Color(1, 1, 1, 0.45 if face.v > 0.4 else 0.16), radius + 1)    # lit lower lip
	var q := Rect2(r.position, r.size - Vector2(0, 1)); _flat(ci, q, edge, radius + 1)
	q = q.grow(-1.0); _flat(ci, q, face, radius)
	for i in 3: _line(ci, q, Color(0, 0, 0, 0.13 if face.v > 0.4 else 0.22), radius, mini(i, 1), i + 1, 0, 0)
	if ring.a > 0.0: _line(ci, r, ring, radius + 1, 2, 2, 2, 2)
func _plate(ci: RID, r: Rect2) -> void:
	_flat(ci, r, edge, radius + 1); var q := r.grow(-2.0)
	_flat(ci, q, face.darkened(0.30), radius); q.size.y -= 2.0
	_flat(ci, q, face.lightened(0.5) if face.v > 0.4 else face.lightened(0.16), radius); q.position.y += 1.5; q.size.y -= 1.5
	if strip > 0.0:
		_flat(ci, Rect2(q.position, Vector2(q.size.x, strip + 8.0)), strip_color, radius, 0)
		var y := q.position.y + strip
		_flat(ci, Rect2(q.position.x, y - 3.0, q.size.x, 3.0), strip_color.darkened(0.35), 0)
		_flat(ci, Rect2(q.position.x, y, q.size.x, q.end.y - y), face, 0, radius)
		_flat(ci, Rect2(q.position.x, y, q.size.x, 2.0), Color(0, 0, 0, 0.22), 0)
	else: _flat(ci, q, face, radius)
	if screws <= 0.0: return
	for i in 4: screw(ci, Vector2(r.position.x + screw_in.x if i % 2 == 0 else r.end.x - screw_in.x, r.position.y + strip + screw_in.y if i < 2 else r.end.y - screw_in.y), screws, 0.5 + i * 1.3)

static func screw(ci: RID, at: Vector2, r: float, turn: float) -> void:
	var rs := RenderingServer
	rs.canvas_item_add_circle(ci, at + Vector2(0, 1.0), r + 1.6, Color(0, 0, 0, 0.35), true); rs.canvas_item_add_circle(ci, at, r, Color("1d1c18"), true)
	rs.canvas_item_add_circle(ci, at - Vector2(0.4, 0.6), r - 1.2, Color("57534a"), true); rs.canvas_item_add_circle(ci, at + Vector2(0.2, 0.4), r - 1.8, Color("403d36"), true)
	var d := Vector2.from_angle(turn) * (r - 1.4); rs.canvas_item_add_line(ci, at - d, at + d, Color("12110e"), 1.8, true)
