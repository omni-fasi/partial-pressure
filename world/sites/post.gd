extends "res://world/sites/site.gd"
## An acoustic listening post near the trench, still recording. Its tape index logged the knocks from KESTREL every evening
## and filed them as machinery.
var _lamp: MeshInstance3D
var _blink := 0.0
static var _on: StandardMaterial3D
static var _off: StandardMaterial3D

func setup() -> void: id = "post"; title = "Listening post"; radius = 8.0

func locate() -> void:
	var c := WorldGen.canyon(1290.0)
	pos = seek(float(c.x) - 22.0, 1290.0, 700.0, 240.0, 10.0, 800.0, 4.5); yaw = 0.6

func describe() -> String: return "Hydrophone array on a riser, recorder can at the foot. Still running on its batteries."

func build() -> void:
	var k := MeshKit.new(); var y0 := floor_y(Vector3.ZERO); var base := Vector3(0, y0, 0)
	k.box(Vector3(1.6, 0.9, 1.6), base + Vector3(0, 0.3, 0), "concrete", 0.06)
	k.cyl(0.07, 7.0, base + Vector3(0, 4.2, 0), "paint_yellow", Vector3.ZERO, 10, 0.01)
	for i in 3:
		var y := 2.4 + i * 2.0
		k.sphere(0.2, base + Vector3(0, y, 0), "paint_dark", 14)
		k.box(Vector3(0.5, 0.06, 0.06), base + Vector3(0, y - 0.25, 0), "steel", 0.01, Vector3(0, i * 60, 0))
	k.sphere(0.42, base + Vector3(0, 7.9, 0), "paint_orange", 16)                                     # float
	k.cyl(0.08, 0.14, base + Vector3(0, 8.36, 0), "paint_dark", Vector3.ZERO, 10, 0.01)                 # marker lamp on top of it
	# recorder can and its cable to the riser
	var can := base + Vector3(2.2, 0.0, 0.6); can.y = floor_y(can - base + Vector3(0, 0, 0)) + 0.38
	k.cyl(0.36, 1.2, can, "paint_white", Vector3(0, 0, 90), 18, 0.04)
	for x in [-0.6, 0.6]: k.cyl(0.4, 0.1, can + Vector3(x, 0, 0), "steel_dark", Vector3(0, 0, 90), 18, 0.02)
	k.box(Vector3(1.5, 0.12, 0.7), Vector3(can.x, can.y - 0.36, can.z), "paint_dark", 0.02)
	paint(k, "NORTHLINE ACOUSTIC  LP-4", can + Vector3(0, 0.12, 0.37), Vector3.ZERO, 0.09, Color(0.1, 0.1, 0.1))
	k.tube(PackedVector3Array([base + Vector3(0.0, 0.8, 0.0), base + Vector3(0.9, 0.05, 0.3), can + Vector3(-0.65, 0, 0)]), 0.03, "rubber", 6, 0.3)
	add_kit(k)
	add_beacon(base + Vector3(0, 8.5, 0), Color(1.0, 0.2, 0.08), "flash", 2.0, {"energy": 2.5, "reach": 10.0, "halo": 2.6, "power": 16.0, "lens": 0.06})
	if _on == null: _on = Mats.glow(Color(1.0, 0.25, 0.05), 3.0); _off = Mats.get_mat("black")
	var lk := MeshKit.new(); lk.sphere(0.04, Vector3.ZERO, "glass", 8)
	_lamp = MeshInstance3D.new(); _lamp.mesh = lk.mesh(); _lamp.position = can + Vector3(0.3, 0.38, 0.0); _lamp.material_override = _off; add_child(_lamp)
	add_note("post_tape", "Recorder printout", Transform3D(Basis(Vector3.UP, 0.0), can + Vector3(-0.25, 0.36, 0.05)), "papers")
	add_loot("batteries", "Spare battery pack", Transform3D(Basis(Vector3.UP, 0.9), base + Vector3(-1.6, floor_y(Vector3(-1.6, 0, 1.0)) - y0, 1.0)), {"battery_cell": 3, "electronics": 1}, "case")

## A slow red blink: one flash every two seconds, so it can be seen from a distance in the dark.
func live(dt: float) -> void:
	_blink += dt
	if _lamp: _lamp.material_override = _on if fmod(_blink, 2.0) < 0.5 else _off
