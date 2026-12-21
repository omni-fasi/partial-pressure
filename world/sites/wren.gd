extends "res://world/sites/site.gd"
## WREN, KESTREL's lockout submarine, on a ledge of the canyon wall. She left the station on 3 March with three of the crew
## at 91 bar inside, bound for LARK, lost a thruster against the wall in the current and never got off the ledge.
## Mirela Costin put a letter in a sample jar and the jar in the outside basket, where someone might find it.

func setup() -> void: id = "wren"; title = "Submarine WREN"; radius = 10.0

func locate() -> void:
	var c := WorldGen.canyon(1130.0)
	pos = seek(float(c.x) + 30.0, 1130.0, 520.0, 210.0, 10.0, 600.0); yaw = 2.3

func describe() -> String: return "Lockout submarine, three seats. Port thruster torn off. Hatch shut. Nobody answers a knock."

func build() -> void:
	var k := MeshKit.new(); var y0 := floor_y(Vector3.ZERO)
	var hull := Transform3D(Basis.from_euler(Vector3(deg_to_rad(24.0), 0, deg_to_rad(-11.0))), Vector3(0, y0 + 1.35, 0))
	k.xf = hull
	var yel := "paint_yellow"; var white := "paint_white"
	k.capsule(1.05, 6.4, Vector3.ZERO, "paint_grey", Vector3(0, 0, 90), 20)                        # pressure hull
	k.box(Vector3(5.6, 0.6, 1.9), Vector3(-0.2, 0.95, 0), white, 0.15)                              # upper casing
	k.box(Vector3(5.2, 0.3, 2.4), Vector3(-0.2, -0.95, 0), white, 0.1)
	k.box(Vector3(1.5, 1.1, 0.4), Vector3(0.4, 1.65, 0), yel, 0.12)                                 # sail
	k.cyl(0.42, 0.12, Vector3(0.4, 2.22, 0), "steel_dark", Vector3.ZERO, 18, 0.02)                  # hatch
	k.ring(0.42, 0.035, Vector3(0.4, 2.28, 0), "steel", Vector3.ZERO, 18, 6)
	paint(k, "WREN", Vector3(0.4, 1.55, 0.21), Vector3.ZERO, 0.36, Color(0.1, 0.1, 0.1))
	paint(k, "WREN", Vector3(0.4, 1.55, -0.21), Vector3(0, 180, 0), 0.36, Color(0.1, 0.1, 0.1))
	k.sphere(0.85, Vector3(3.05, -0.1, 0), "glass_dark", 20)                                         # bow dome
	k.ring(0.86, 0.06, Vector3(2.75, -0.1, 0), "steel_dark", Vector3(0, 0, 90), 24, 6)
	for s in [-1.0, 1.0]:
		k.box(Vector3(5.8, 0.16, 0.18), Vector3(-0.2, -1.42, 0.75 * s), "paint_dark", 0.04)            # skids
		for x in [-2.0, 0.0, 2.0]: k.box(Vector3(0.12, 0.5, 0.12), Vector3(x, -1.18, 0.75 * s), "paint_dark", 0.02)
		k.sphere(0.48, Vector3(-1.2, -0.35, 1.25 * s), white, 14)                                    # ballast spheres
		k.cyl(0.05, 0.4, Vector3(-3.0, 0.2, 1.05 * s), "steel", Vector3(90, 0, 0), 8, 0.01)
	# starboard thruster still on; port one torn off, its stub and cable
	k.pipe_ring(0.42, 0.36, 0.5, Vector3(-3.4, 0.2, 1.4), yel, Vector3(0, 0, 90), 20)
	k.cyl(0.1, 0.4, Vector3(-3.4, 0.2, 1.4), "steel_dark", Vector3(0, 0, 90), 10, 0.02)
	for a in 3: k.box(Vector3(0.05, 0.62, 0.16), Vector3(-3.4, 0.2, 1.4), "brass", 0.01, Vector3(a * 60, 0, 0))
	k.box(Vector3(0.3, 0.24, 0.3), Vector3(-3.1, 0.2, 1.2), yel, 0.02)
	k.box(Vector3(0.3, 0.24, 0.3), Vector3(-3.1, 0.2, -1.2), "rust", 0.02, Vector3(20, 10, 30))
	k.tube(PackedVector3Array([Vector3(-3.1, 0.2, -1.3), Vector3(-3.3, -0.3, -1.6), Vector3(-3.0, -1.2, -1.9)]), 0.03, "rubber", 6, 0.3)
	k.box(Vector3(0.25, 0.9, 0.4), Vector3(-3.55, 0.6, 0), yel, 0.03)                               # rudder fin
	# manipulator arm hanging slack, and the sample basket under the dome
	k.tube(PackedVector3Array([Vector3(2.4, -0.9, -0.7), Vector3(2.9, -1.3, -0.9), Vector3(3.2, -1.6, -0.6)]), 0.07, "paint_dark", 8, 0.2)
	k.box(Vector3(0.9, 0.45, 1.1), Vector3(2.7, -1.25, 0.25), "grate", 0.02)
	k.cyl(0.08, 0.16, Vector3(-0.2, 2.28, 0), "paint_dark", Vector3.ZERO, 10, 0.01)          # strobe housing on the sail
	k.xf = Transform3D.IDENTITY
	add_kit(k)
	add_beacon(hull * Vector3(-0.2, 2.43, 0.0), Color(0.85, 0.93, 1.0), "double", 5.0, {"energy": 4.0, "reach": 13.0, "halo": 3.2, "power": 22.0, "lens": 0.07})
	add_note("wren_letter", "Sample jar", hull * Transform3D(Basis(Vector3.UP, 0.3), Vector3(2.7, -1.02, 0.3)), "jar")
	add_note("wren_teo", "Data recorder", hull * Transform3D(Basis(Vector3.UP, 0.0), Vector3(-1.6, 1.25, 0.25)), "box")
	add_loot("spares", "Battery locker, outside", hull * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.8, -0.72, 1.2)), {"battery_cell": 4, "adv_electronics": 1, "composite": 2, "sapphire_glass": 1}, "case")
	var r := RandomNumberGenerator.new(); r.seed = 3003
	for i in 3:
		var p := Vector3(r.randf_range(-7.0, -3.0), 0.0, r.randf_range(-4.0, -1.5)); p.y = floor_y(p) - 0.05
		add_scrap("scrap%d" % i, Transform3D(Basis(Vector3.UP, r.randf_range(0, TAU)), p), 3, i)
