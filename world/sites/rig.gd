extends "res://world/sites/site.gd"
## KESTREL's science rig beside a vent on the plain: a skid of instruments, a gas rack and a boom that held a collector hood
## over the chimney. Mirela Costin's notes on the vent gas are still on it.
var vent := Vector3.ZERO

func setup() -> void: id = "rig"; title = "Vent research rig"; radius = 10.0

func locate() -> void:
	var want := Vector3(float(WorldGen.canyon(700.0).x), -230.0, 700.0); var best := INF
	vent = Vector3(want.x + 40.0, WorldGen.height(want.x + 40.0, 700.0), 700.0)
	for v: Vector3 in WorldGen.vents():
		var d := Vector2(v.x - want.x, v.z - want.z).length() + absf(-v.y - 230.0) * 2.0
		if d < best: best = d; vent = v
	# stand beside the chimneys, on the side facing the canyon, on the flattest ground nearby
	var away := Vector3(want.x - vent.x, 0, want.z - vent.z).normalized()
	if away == Vector3.ZERO: away = Vector3.LEFT
	var score := INF
	for i in 9:
		var a := (i - 4) * 0.3; var d := away.rotated(Vector3.UP, a) * 9.0
		var s := slope(vent.x + d.x, vent.z + d.z) + absf(a) * 0.5
		if s < score: score = s; pos = ground(vent.x + d.x, vent.z + d.z)
	var to := vent - pos; yaw = atan2(to.x, to.z) - PI * 0.5            # the boom (+x) points at the vent

func describe() -> String: return "Instrument skid and gas rack, KESTREL science programme. Boom over the vent, hood empty."

func build() -> void:
	var k := MeshKit.new(); var y0 := floor_y(Vector3.ZERO)
	var base := Vector3(0, y0, 0)
	k.box(Vector3(3.4, 0.22, 2.8), base + Vector3(0, 0.15, 0), "paint_yellow", 0.03)                 # skid
	for x in [-1.6, 1.6]: k.box(Vector3(0.2, 0.3, 3.0), base + Vector3(x, 0.08, 0), "paint_dark", 0.03)
	k.box(Vector3(3.3, 0.04, 2.7), base + Vector3(0, 0.28, 0), "grate", 0.005)
	# instrument rack
	k.box(Vector3(0.7, 1.5, 0.6), base + Vector3(-1.1, 1.05, -0.9), "paint_white", 0.03)
	for i in 4: k.box(Vector3(0.6, 0.26, 0.04), base + Vector3(-1.1, 0.55 + i * 0.32, -0.58), "paint_dark" if i % 2 else "paint_grey", 0.01)
	for i in 3: k.cyl(0.03, 0.02, base + Vector3(-1.32 + i * 0.12, 1.65, -0.58), Mats.glow(Color(0.3, 0.9, 0.4), 0.6) if i == 0 else "black", Vector3(90, 0, 0), 8, 0.004)
	# sample carousel: twelve tubes round a drum
	var cs := base + Vector3(0.1, 0.3, -0.85)
	k.cyl(0.45, 0.9, cs + Vector3(0, 0.45, 0), "steel_dark", Vector3.ZERO, 20, 0.03)
	for i in 12:
		var a := i * TAU / 12.0
		k.cyl(0.045, 0.8, cs + Vector3(cos(a) * 0.5, 0.48, sin(a) * 0.5), "glass" if i % 4 else "glass_dark", Vector3.ZERO, 8, 0.008)
	k.cyl(0.5, 0.05, cs + Vector3(0, 0.93, 0), "paint_dark", Vector3.ZERO, 20, 0.01)
	# gas rack: four quads
	for i in 4:
		var q := base + Vector3(-1.1 + i * 0.36, 1.1, 0.95)
		k.cyl(0.15, 1.5, q, Mats.tint("paint_white", Color(0.75, 0.62, 0.3)) if i < 2 else Mats.tint("paint_white", Color(0.45, 0.55, 0.62)), Vector3.ZERO, 14, 0.04)
		k.cyl(0.05, 0.12, q + Vector3(0, 0.8, 0), "brass", Vector3.ZERO, 8, 0.01)
	k.box(Vector3(1.6, 0.08, 0.5), base + Vector3(-0.56, 0.5, 0.95), "paint_dark", 0.01)
	k.box(Vector3(1.6, 0.08, 0.5), base + Vector3(-0.56, 1.7, 0.95), "paint_dark", 0.01)
	# the boom and its hood, reaching over the vent
	var reach := maxf(4.0, Vector2(vent.x - pos.x, vent.z - pos.z).length() - 1.0)
	var top := base + Vector3(1.4, 3.2, 0.0)
	k.cyl(0.12, 3.0, base + Vector3(1.4, 1.75, 0.0), "paint_yellow", Vector3.ZERO, 12, 0.02)
	k.tube(PackedVector3Array([top, top + Vector3(reach * 0.5, 0.6, 0), top + Vector3(reach, 0.2, 0)]), 0.09, "paint_yellow", 10, 0.6)
	var hood := top + Vector3(reach, -0.3, 0)
	k.lathe(PackedVector2Array([Vector2(0.9, -0.4), Vector2(0.75, 0.0), Vector2(0.25, 0.35), Vector2(0.12, 0.5)]), hood, "steel_dark", Vector3.ZERO, 20, false)
	k.lathe(PackedVector2Array([Vector2(0.12, 0.5), Vector2(0.25, 0.35), Vector2(0.75, 0.0), Vector2(0.9, -0.4)]), hood, "rust", Vector3.ZERO, 20, false)
	k.tube(PackedVector3Array([hood + Vector3(0, 0.5, 0), top + Vector3(reach * 0.5, 0.2, 0), base + Vector3(1.0, 0.6, 0.9)]), 0.04, "rubber", 8, 0.4)
	# sign
	k.box(Vector3(1.3, 0.45, 0.05), base + Vector3(-0.2, 1.9, -1.25), "paint_dark", 0.01)
	paint(k, "KESTREL SCIENCE  V-2", base + Vector3(-0.2, 1.84, -1.28), Vector3(0, 180, 0), 0.12, Color(0.95, 0.93, 0.85))
	k.cyl(0.1, 0.2, top + Vector3(0, 0.12, 0), "paint_dark", Vector3.ZERO, 10, 0.01)
	add_kit(k)
	add_beacon(top + Vector3(0, 0.33, 0), Color(1.0, 0.66, 0.2), "pulse", 5.0, {"energy": 2.5, "reach": 11.0, "halo": 2.8, "power": 15.0, "lens": 0.07})
	add_note("rig_gas", "Analysis sheet", Transform3D(Basis(Vector3.UP, 0.3), cs + Vector3(0.0, 0.96, 0.0)))
	add_note("rig_oxygen", "Note taped to the rack", Transform3D(Basis(Vector3.UP, PI), base + Vector3(-0.56, 1.1, 0.64)), "clipboard")
	add_loot("stores", "Science stores", Transform3D(Basis(Vector3.UP, -0.2), base + Vector3(0.9, 0.3, 0.8)), {"titanium_plate": 4, "electronics": 3, "polymer": 4, "battery_cell": 2})
