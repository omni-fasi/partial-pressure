extends "res://world/sites/site.gd"
## MV Corrie, the KESTREL supply boat. Turned back in a swell with a hold full of cancelled stores and went down on the shelf
## edge. She sits nearly upright, bow down, listing to port. The wheelhouse still has its paperwork.
const L := 22.0
const B := 3.1                             ## half beam
const D := 2.6                             ## keel below the waterline
const NAVY := Color(0.13, 0.2, 0.3)

func setup() -> void: id = "supply_boat"; title = "Supply boat Corrie"; radius = 16.0

func locate() -> void:
	var c := WorldGen.canyon(150.0)
	pos = seek(float(c.x) + 34.0, 150.0, 38.0, 70.0, 6.0, 90.0); yaw = -0.45

func describe() -> String: return "Offshore supply boat, 24 m. Hull opened forward, below the waterline. The stores in her are still sealed."

func build() -> void:
	var boat := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-15.0), 0.0, deg_to_rad(-3.5))), Vector3(0, D - 0.85, 0))
	var k := MeshKit.new(); k.xf = boat
	_hull(k)
	_deck(k)
	var wh := _wheelhouse(k)
	add_kit(k)
	# her emergency strobe, lashed to the radar mast when she went down: the lithium cell is not done yet
	add_beacon(wh * Vector3(-0.6, 2.4 + 2.45, 0.0), Color(0.85, 0.93, 1.0), "flash", 2.6, {"energy": 4.0, "reach": 14.0, "halo": 3.4, "power": 22.0, "lens": 0.08})
	# the stores: one crate lashed on the after deck, the mail bag in the wheelhouse
	add_loot("deck_crate", "Stores crate", boat * Transform3D(Basis(Vector3.UP, 0.1), Vector3(-7.6, _deck_y(0.15) + 0.0, 0.9)),
		{"steel_plate": 6, "copper_wire": 10, "electronics": 2, "mechanical_parts": 2, "battery_cell": 2, "polymer": 3})
	add_loot("deck_crate2", "Stores crate", boat * Transform3D(Basis(Vector3.UP, -0.2), Vector3(-7.4, _deck_y(0.15), -1.1)),
		{"soda_lime": 3, "ration": 5, "acrylic": 2, "glass": 3, "pipe": 10})
	add_loot("mail", "Mail bag", wh * Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.9, 0.02, -1.0)), {"medkit": 1, "flare": 4}, "bag")
	add_note("corrie_log", "Deck log", wh * Transform3D(Basis(Vector3.UP, 0.15), Vector3(0.85, 1.02, 0.35)))
	add_note("corrie_order", "Telex printout", wh * Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.9, 1.02, -0.5)))
	add_note("perrin_note", "Faxed note", wh * Transform3D(Basis(Vector3.UP, 0.6), Vector3(-0.3, 0.02, 0.9)))
	add_note("corrie_letter", "Letter", wh * Transform3D(Basis(Vector3.UP, -0.9), Vector3(-1.25, 0.02, -0.25)))
	var r := RandomNumberGenerator.new(); r.seed = 1621
	for i in 4:
		var a := r.randf_range(0.0, TAU); var d := r.randf_range(9.0, 15.0); var p := Vector3(cos(a) * d * 1.2, 0.0, sin(a) * d * 0.7)
		p.y = floor_y(p) - 0.05
		add_scrap("scrap%d" % i, Transform3D(Basis(Vector3.UP, a), p), 4, i)

## Hull from stations: half breadth, keel depth and sheer at each, stern (u = 0) to bow (u = 1).
static func _station(u: float) -> Array:
	var fore := maxf(0.0, (u - 0.5) / 0.5)
	var b := B * (1.0 - pow(fore, 1.7)) * (0.9 + 0.1 * minf(1.0, u * 6.0))
	var d := D * (1.0 - 0.75 * pow(maxf(0.0, (u - 0.62) / 0.38), 1.4))
	var s := 1.5 + 1.0 * pow(u, 2.4)
	b = maxf(b, 0.05)
	return [Vector2(0.0, -d), Vector2(b * 0.5, -d * 0.95), Vector2(b * 0.88, -d * 0.62), Vector2(b, -d * 0.12), Vector2(b, s * 0.55), Vector2(b * 1.01, s)]
static func _x(u: float) -> float: return -L * 0.5 + u * L
func _deck_y(u: float) -> float: return 1.5 + 1.0 * pow(u, 2.4) - 0.95

func _hull(k: MeshKit) -> void:
	var n := 18; var navy := Mats.tint("paint_white", NAVY)
	for i in n:
		var u0 := float(i) / n; var u1 := float(i + 1) / n
		var a: Array = _station(u0); var b: Array = _station(u1)
		for j in a.size() - 1:
			var mat: Variant = "paint_red" if j < 3 else (navy if j < 4 else ("paint_white" if j == 4 and i % 9 != 4 else navy))
			if j == 2 and i % 5 == 2: mat = "rust"
			for side in [-1.0, 1.0]:
				var p := [Vector3(_x(u0), a[j].y, a[j].x * side), Vector3(_x(u1), b[j].y, b[j].x * side), Vector3(_x(u1), b[j + 1].y, b[j + 1].x * side), Vector3(_x(u0), a[j + 1].y, a[j + 1].x * side)]
				var nrm: Vector3 = ((p[1] - p[0]).cross(p[3] - p[0])).normalized() * side
				if nrm.dot(Vector3(0, 0, side) + Vector3(0, -0.3, 0)) < 0.0: nrm = -nrm
				k._quad(k._surf(mat), k.xf, p[0], p[1], p[2], p[3], nrm)
				if j >= 4: k._quad(k._surf(navy), k.xf, p[0], p[1], p[2], p[3], -nrm)       # inside of the bulwark
	# transom
	var st: Array = _station(0.0)
	for j in st.size() - 1:
		for side in [-1.0, 1.0]:
			var p := [Vector3(_x(0.0), st[j].y, 0.0), Vector3(_x(0.0), st[j].y, st[j].x * side), Vector3(_x(0.0), st[j + 1].y, st[j + 1].x * side), Vector3(_x(0.0), st[j + 1].y, 0.0)]
			k._quad(k._surf(Mats.tint("paint_white", NAVY) if j > 2 else "paint_red"), k.xf, p[0], p[1], p[2], p[3], Vector3.LEFT)
	paint(k, "CORRIE", Vector3(_x(0.0) - 0.03, 1.0, 0.0), Vector3(0, -90, 0), 0.42)
	paint(k, "CORRIE", Vector3(_x(0.86), 1.85, B * 0.62), Vector3(0, -12, 0), 0.5)
	# rubbing strake and keel
	for side in [-1.0, 1.0]: k.box(Vector3(L * 0.8, 0.14, 0.12), Vector3(-1.4, 1.1, (B + 0.04) * side), "rubber", 0.03)
	k.box(Vector3(L * 0.7, 0.35, 0.16), Vector3(-2.5, -D - 0.1, 0), "paint_red", 0.03)
	k.cyl(0.55, 0.12, Vector3(_x(0.02) + 0.2, -D * 0.55, 0), "brass", Vector3(0, 0, 90), 12, 0.02)    # propeller hub
	for i in 4: k.box(Vector3(0.05, 0.7, 0.3), Vector3(_x(0.02) + 0.2, -D * 0.55, 0), "brass", 0.02, Vector3(i * 90 + 20, 0, 0))
	k.box(Vector3(0.9, 1.4, 0.08), Vector3(_x(0.0) - 0.1, -D * 0.5, 0), "steel_dark", 0.02)        # rudder

func _deck(k: MeshKit) -> void:
	var n := 12
	for i in n:
		var u0 := float(i) / n * 0.97; var u1 := float(i + 1) / n * 0.97
		var b0: float = (_station(u0)[5] as Vector2).x; var b1: float = (_station(u1)[5] as Vector2).x
		var y0 := _deck_y(u0); var y1 := _deck_y(u1)
		k._quad(k._surf("steel_dark"), k.xf, Vector3(_x(u0), y0, -b0), Vector3(_x(u1), y1, -b1), Vector3(_x(u1), y1, b1), Vector3(_x(u0), y0, b0), Vector3.UP)
	# after deck gear: A-frame, winch, bollards
	var yd := _deck_y(0.1)
	for s in [-1.0, 1.0]: k.cyl(0.12, 4.2, Vector3(_x(0.02) + 0.6, yd + 1.9, 2.3 * s), "paint_yellow", Vector3(-14 * s, 0, 16), 10, 0.02)
	k.cyl(0.14, 4.6, Vector3(_x(0.02) + 1.1, yd + 3.9, 0), "paint_yellow", Vector3(90, 0, 0), 10, 0.02)
	k.cyl(0.5, 1.6, Vector3(-6.2, yd + 0.55, 0), "paint_grey", Vector3(90, 0, 0), 16, 0.03)
	k.cyl(0.36, 1.62, Vector3(-6.2, yd + 0.55, 0), "rust", Vector3(90, 0, 0), 16, 0.02)
	for p in [Vector3(-9.6, 0, 2.3), Vector3(-9.6, 0, -2.3), Vector3(5.5, 0, 2.0), Vector3(5.5, 0, -2.0)]:
		k.cyl(0.12, 0.45, Vector3(p.x, _deck_y((p.x + L * 0.5) / L) + 0.22, p.z), "paint_dark", Vector3.ZERO, 10, 0.02)
	# fore hatch, cover jammed half open
	var yf := _deck_y(0.7)
	k.box(Vector3(2.4, 0.3, 2.0), Vector3(4.6, yf + 0.15, 0), "paint_dark", 0.03)
	k.box(Vector3(2.3, 0.08, 1.9), Vector3(4.2, yf + 0.55, 0.3), "paint_yellow", 0.02, Vector3(0, 0, 18))

## Wheelhouse with open windows and a door. Returns its frame (floor centre) for what lies inside.
func _wheelhouse(k: MeshKit) -> Transform3D:
	var at := Vector3(-1.2, _deck_y(0.45), 0.0); var w := 3.2; var d := 3.0; var h := 2.4; var t := 0.08
	var o := k.xf; k.xf = o * Transform3D(Basis.IDENTITY, at)
	var white := "paint_white"
	k.box(Vector3(d, t, w), Vector3(0, t * 0.5, 0), "steel_dark", 0.01)                       # floor
	k.box(Vector3(d + 0.3, t, w + 0.3), Vector3(0.1, h, 0), white, 0.02)                      # roof
	# front (towards the bow, +x): sill, header and posts between three windows
	k.box(Vector3(t, 1.05, w), Vector3(d * 0.5, 0.52, 0), white, 0.01)
	k.box(Vector3(t, 0.35, w), Vector3(d * 0.5, h - 0.17, 0), white, 0.01)
	for z in [-w * 0.5 + 0.06, -0.53, 0.53, w * 0.5 - 0.06]: k.box(Vector3(t, h, 0.12), Vector3(d * 0.5, h * 0.5, z), white, 0.01)
	# sides: one window each
	for s in [-1.0, 1.0]:
		k.box(Vector3(d, 1.05, t), Vector3(0, 0.52, s * w * 0.5), white, 0.01)
		k.box(Vector3(d, 0.4, t), Vector3(0, h - 0.2, s * w * 0.5), white, 0.01)
		k.box(Vector3(0.9, h, t), Vector3(-d * 0.5 + 0.45, h * 0.5, s * w * 0.5), white, 0.01)
		k.box(Vector3(0.5, h, t), Vector3(d * 0.5 - 0.25, h * 0.5, s * w * 0.5), white, 0.01)
	# back: door gap on the starboard side
	k.box(Vector3(t, h, w * 0.5 + 0.2), Vector3(-d * 0.5, h * 0.5, -w * 0.25 + 0.1), white, 0.01)
	k.box(Vector3(t, 0.4, 1.0), Vector3(-d * 0.5, h - 0.2, w * 0.5 - 0.5), white, 0.01)
	# console and chart table, a seat knocked over
	k.box(Vector3(0.7, 1.0, w - 0.3), Vector3(d * 0.5 - 0.42, 0.5, 0), "paint_dark", 0.02)
	k.box(Vector3(0.66, 0.05, w - 0.25), Vector3(d * 0.5 - 0.44, 1.0, 0), "paint_grey", 0.01, Vector3(0, 0, 8))
	for z in [-0.9, 0.0, 0.9]: k.cyl(0.09, 0.06, Vector3(d * 0.5 - 0.3, 1.08, z), "glass_dark", Vector3(0, 0, 70), 14, 0.01)
	k.cyl(0.22, 0.05, Vector3(d * 0.5 - 0.55, 1.15, 0.0), "steel", Vector3(0, 0, 70), 16, 0.01)
	k.box(Vector3(0.5, 0.06, 0.5), Vector3(-0.2, 0.25, 0.6), "rubber", 0.02, Vector3(80, 10, 0))
	k.cyl(0.04, 0.5, Vector3(-0.4, 0.12, 0.6), "steel", Vector3(0, 0, 90), 8, 0.01)
	# mast with a radar on the roof
	k.cyl(0.08, 2.2, Vector3(-0.6, h + 1.1, 0), "paint_white", Vector3.ZERO, 10, 0.01)
	k.box(Vector3(0.12, 0.12, 1.8), Vector3(-0.6, h + 2.2, 0), "paint_dark", 0.02)
	k.cyl(0.04, 1.2, Vector3(-0.6, h + 1.8, 0), "steel", Vector3(0, 0, 90), 8, 0.01)
	k.xf = o
	return o * Transform3D(Basis.IDENTITY, at + Vector3(0, 0.08, 0))
