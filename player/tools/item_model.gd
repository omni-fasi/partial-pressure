class_name ItemModel
extends RefCounted
## Small models for every item id, for loose drops and for the hand. Centred on the origin, about 0.2 m across.
## Unknown ids fall back to a tinted parts box, so new items never need code here.

const ROV := preload("res://vehicles/rov_model.gd")
static var _cache := {}

## Lets a model written with plain material names be drawn with the hand's materials. Painted lettering is left out.
class Through extends MeshKit:
	var m: Callable
	var _skip := SurfaceTool.new()
	func _surf(mat: Variant) -> SurfaceTool:
		if mat is String: return super(m.call(mat))
		_skip.clear(); _skip.begin(Mesh.PRIMITIVE_TRIANGLES); return _skip

static func mesh(id: String) -> ArrayMesh:
	if not _cache.has(id):
		var k := MeshKit.new(); build(k, id, ToolShapes.world); _cache[id] = k.mesh()
	return _cache[id]

static func build(k: MeshKit, id: String, m: Callable) -> void:
	var def := Registry.item(id); var c := Color(def.get("color", "9aa0a4")); var hex := c.to_html(false)
	var paint: Material = m.call("tint:paint_white:" + hex)
	if def.has("part"):                                     # machine parts: the real model at 0.42 of its size, the heavy ones at 0.24
		var was := k.xf; k.xf = was * Transform3D(Basis.from_scale(Vector3.ONE * (0.24 if def.get("heavy", false) else 0.42)), Vector3.ZERO); PartArt.build(k, id, m); k.xf = was
		return
	match id:
		"ore_iron", "ore_copper", "ore_titanium", "ore_uranium", "coral_lime", "sulfide_chunk", "nodule", "lithium_clay", "quartz_sand": _ore(k, id, c, m)
		"kelp_fiber":
			for i in 7:
				var x := (i - 3) * 0.016; var y := 0.01 * (i % 3)
				k.tube(PackedVector3Array([Vector3(x, y, -0.13), Vector3(x * 0.4, 0.012 + y, 0), Vector3(-x * 1.2, y, 0.13 + 0.01 * (i % 2))]), 0.009, m.call("tint:rubber:" + c.lightened(0.05 * (i % 3)).to_html(false)), 6, 0.05)
			k.ring(0.034, 0.006, Vector3(0, 0.012, 0), m.call(ToolShapes.HOSE), Vector3(90, 0, 0), 14, 6)
		"salvage":
			k.box(Vector3(0.20, 0.014, 0.13), Vector3(0, -0.02, 0), m.call("rust"), 0.004, Vector3(6, 14, 9)).box(Vector3(0.12, 0.012, 0.15), Vector3(0.03, 0.012, 0.01), m.call("steel_dark"), 0.004, Vector3(-12, 48, -14))
			k.cyl(0.022, 0.15, Vector3(-0.03, 0.03, 0.0), m.call("rust"), Vector3(80, 25, 0), 12).box(Vector3(0.05, 0.05, 0.05), Vector3(0.06, 0.03, -0.03), m.call("paint_dark"), 0.006, Vector3(20, 30, 10))
		"steel_plate", "titanium_plate", "composite":
			var mat: Material = m.call({"steel_plate": "steel", "titanium_plate": "tint:steel:b9b4c6", "composite": "tint:insulation:" + hex}[id])
			for i in 3: k.box(Vector3(0.24, 0.016, 0.17), Vector3(0.004 * (i - 1), (i - 1) * 0.019, 0.003 * (1 - i)), mat, 0.004, Vector3(0, (i - 1) * 3.0, 0))
			k.bolts(Vector2(0.20, 0.13), Vector3(0, 0.028, 0), m.call("steel_dark"), 0.007, Vector3(-90, 3, 0))
		"copper_wire":
			k.cyl(0.075, 0.012, Vector3(0, 0.05, 0), m.call("paint_dark")).cyl(0.075, 0.012, Vector3(0, -0.05, 0), m.call("paint_dark"))
			for i in 7: k.ring(0.052, 0.0072, Vector3(0, -0.039 + i * 0.013, 0), m.call("copper"), Vector3.ZERO, 20, 6)
		"pipe":
			k.pipe_ring(0.045, 0.036, 0.26, Vector3.ZERO, m.call("steel"), Vector3(0, 0, 90), 20)
			for x: float in [-0.12, 0.12]: k.pipe_ring(0.058, 0.036, 0.018, Vector3(x, 0, 0), m.call("steel_dark"), Vector3(0, 0, 90), 20)
		"glass", "acrylic", "sapphire_glass":
			for i in 2: k.box(Vector3(0.20, 0.012, 0.15), Vector3(0.006 * i, i * 0.02 - 0.01, 0), m.call("glass" if id != "sapphire_glass" else "tint:glass:7f9fffaa"), 0.003)
			for x: float in [-0.08, 0.08]: k.box(Vector3(0.018, 0.05, 0.16), Vector3(x, 0, 0), m.call("insulation"), 0.004)
		"polymer":
			for i in 3: k.ring(0.062, 0.017, Vector3(0, (i - 1) * 0.031, 0), paint, Vector3.ZERO, 22, 8)
			k.box(Vector3(0.03, 0.105, 0.01), Vector3(0, 0, 0.082), m.call(ToolShapes.HOSE), 0.003)
		"mechanical_parts":
			k.cyl(0.062, 0.026, Vector3(-0.03, 0, 0), m.call("steel"), Vector3.ZERO, 20).cyl(0.018, 0.09, Vector3(-0.03, 0.01, 0), m.call("brass"), Vector3.ZERO, 12)
			for i in 12: k.box(Vector3(0.015, 0.024, 0.016), Vector3(-0.03 + cos(i * TAU / 12) * 0.067, 0, sin(i * TAU / 12) * 0.067), m.call("steel"), 0.002, Vector3(0, -i * 30.0, 0))
			k.ring(0.034, 0.012, Vector3(0.065, 0.0, 0.03), m.call("steel_dark"), Vector3(12, 0, 20)).cyl(0.014, 0.11, Vector3(0.06, 0.0, -0.045), m.call("brass"), Vector3(90, 20, 0), 6)
		"electronics", "adv_electronics":
			k.box(Vector3(0.19, 0.008, 0.13), Vector3.ZERO, paint, 0.002)
			for e: Array in [[-0.05, -0.02, 0.05, 0.05], [0.035, 0.025, 0.06, 0.03], [0.04, -0.035, 0.03, 0.03], [-0.045, 0.04, 0.03, 0.018]]: k.box(Vector3(e[2], 0.014, e[3]), Vector3(e[0], 0.010, e[1]), m.call("black"), 0.002)
			for i in 4: k.cyl(0.007, 0.022, Vector3(0.078, 0.014, -0.045 + i * 0.022), m.call("brass"), Vector3.ZERO, 10, 0.002)
			k.box(Vector3(0.12, 0.012, 0.012), Vector3(-0.01, 0.008, 0.058), m.call("brass"), 0.002)
			if id == "adv_electronics": k.box(Vector3(0.10, 0.018, 0.07), Vector3(-0.02, 0.018, 0), m.call("steel"), 0.004)
		"battery_cell":
			for x: float in [-0.036, 0.036]: k.cyl(0.032, 0.14, Vector3(x, 0, 0), paint, Vector3.ZERO, 18, 0.006).cyl(0.0325, 0.03, Vector3(x, 0.045, 0), m.call("paint_dark"), Vector3.ZERO, 18, 0.0).cyl(0.011, 0.018, Vector3(x, 0.078, 0), m.call("brass"), Vector3.ZERO, 12, 0.003)
			k.box(Vector3(0.15, 0.022, 0.02), Vector3(0, -0.03, 0.028), m.call("rubber"), 0.004)
		"fuel_pellet":
			k.cyl(0.05, 0.13, Vector3.ZERO, m.call("steel"), Vector3.ZERO, 18).cyl(0.052, 0.03, Vector3.ZERO, m.call("hazard"), Vector3.ZERO, 18, 0.0).cyl(0.036, 0.03, Vector3(0, 0.075, 0), m.call("steel_dark"), Vector3.ZERO, 8)
			k.quad(Vector2(0.03, 0.03), Vector3(0, 0.035, 0.051), m.call("glow:b8e04a:0.7"))
		"soda_lime":
			k.cyl(0.058, 0.15, Vector3.ZERO, paint, Vector3.ZERO, 22, 0.004).cyl(0.061, 0.016, Vector3(0, 0.074, 0), m.call("steel_dark"), Vector3.ZERO, 22).cyl(0.061, 0.016, Vector3(0, -0.074, 0), m.call("steel_dark"), Vector3.ZERO, 22)
			k.cyl(0.0588, 0.034, Vector3(0, 0.01, 0), m.call("tint:paint_white:7fb6a0"), Vector3.ZERO, 22, 0.0).cyl(0.04, 0.012, Vector3(0, 0.082, 0), m.call("grate"), Vector3.ZERO, 18, 0.0)
		"raw_fish", "cooked_fish": _fish(k, c, m)
		"algae_bar":
			k.box(Vector3(0.17, 0.028, 0.055), Vector3.ZERO, m.call("tint:paint_white:cfd6c0"), 0.006).box(Vector3(0.05, 0.030, 0.050), Vector3(0.075, 0, 0), m.call("tint:insulation:" + c.darkened(0.2).to_html(false)), 0.006).box(Vector3(0.04, 0.0295, 0.056), Vector3(-0.03, 0, 0), paint, 0.002)
		"ration":
			k.box(Vector3(0.19, 0.055, 0.13), Vector3.ZERO, paint, 0.012).box(Vector3(0.194, 0.02, 0.134), Vector3(0, 0, 0), m.call("tint:paint_white:7d6440"), 0.008)
			k.box(Vector3(0.09, 0.004, 0.06), Vector3(0, 0.0285, 0), m.call("paint_white"), 0.001).box(Vector3(0.06, 0.004, 0.008), Vector3(0, 0.031, -0.012), m.call("paint_orange"), 0.001).box(Vector3(0.07, 0.004, 0.005), Vector3(0, 0.031, 0.008), m.call("paint_dark"), 0.001)
		"kelp_stew":
			k.lathe(PackedVector2Array([Vector2(0, -0.05), Vector2(0.06, -0.05), Vector2(0.066, -0.04), Vector2(0.066, 0.05), Vector2(0.060, 0.05), Vector2(0.060, 0.03), Vector2(0, 0.03)]), Vector3.ZERO, m.call("steel"), Vector3.ZERO, 22)
			k.cyl(0.0595, 0.006, Vector3(0, 0.034, 0), m.call("tint:insulation:" + hex), Vector3.ZERO, 20, 0.0)
			for i in 5: k.box(Vector3(0.022, 0.012, 0.014), Vector3(cos(i * 2.4) * 0.032, 0.038, sin(i * 2.4) * 0.032), m.call("tint:insulation:" + ("d6b48a" if i % 2 else "4c6a2a")), 0.003, Vector3(0, i * 50.0, 0))
			k.tube(PackedVector3Array([Vector3(0.066, 0.03, 0), Vector3(0.10, 0.03, 0), Vector3(0.10, -0.03, 0), Vector3(0.066, -0.03, 0)]), 0.006, m.call("steel_dark"), 8, 0.02)
		"water_bottle":
			k.lathe(PackedVector2Array([Vector2(0, -0.09), Vector2(0.036, -0.09), Vector2(0.040, -0.08), Vector2(0.040, 0.03), Vector2(0.034, 0.055), Vector2(0.017, 0.07), Vector2(0.017, 0.082), Vector2(0, 0.082)]), Vector3.ZERO, m.call("tint:glass:8fd0ee70"), Vector3.ZERO, 18, true)
			k.cyl(0.0345, 0.105, Vector3(0, -0.032, 0), m.call("tint:glass:5fb4e08c"), Vector3.ZERO, 16, 0.006).cyl(0.021, 0.024, Vector3(0, 0.09, 0), m.call("paint_orange"), Vector3.ZERO, 14, 0.003).cyl(0.0408, 0.036, Vector3(0, -0.02, 0), m.call("paint_white"), Vector3.ZERO, 18, 0.0)
		"medkit":
			k.box(Vector3(0.22, 0.15, 0.08), Vector3.ZERO, paint, 0.014).box(Vector3(0.224, 0.008, 0.084), Vector3(0, 0.02, 0), m.call("paint_dark"), 0.002)
			k.box(Vector3(0.075, 0.024, 0.006), Vector3(0, -0.022, 0.041), m.call("paint_white"), 0.001).box(Vector3(0.024, 0.075, 0.006), Vector3(0, -0.022, 0.0412), m.call("paint_white"), 0.001)
			k.tube(PackedVector3Array([Vector3(-0.045, 0.074, 0), Vector3(-0.045, 0.105, 0), Vector3(0.045, 0.105, 0), Vector3(0.045, 0.074, 0)]), 0.008, m.call("rubber"), 8, 0.02)
			for x: float in [-0.07, 0.07]: k.box(Vector3(0.022, 0.03, 0.012), Vector3(x, 0.022, 0.042), m.call("steel"), 0.003)
		"o2_ampoule":
			k.capsule(0.019, 0.15, Vector3.ZERO, m.call("tint:glass:8fdcffa0"), Vector3.ZERO, 14).cyl(0.021, 0.035, Vector3(0, -0.05, 0), m.call("brass"), Vector3.ZERO, 14, 0.003).cyl(0.0205, 0.012, Vector3(0, 0.03, 0), m.call("paint_orange"), Vector3.ZERO, 14, 0.0).cyl(0.0125, 0.075, Vector3(0, 0.0, 0), m.call("glow:6fd3ff:0.5"), Vector3.ZERO, 10, 0.003)
		"bottle_small": _bottle(k, Vector3.ZERO, 0.066, 0.42, m)
		"bottle_twin":
			for x: float in [-0.068, 0.068]: _bottle(k, Vector3(x, 0, 0), 0.062, 0.42, m)
			k.tube(PackedVector3Array([Vector3(-0.068, 0.235, 0), Vector3(-0.03, 0.262, 0), Vector3(0.03, 0.262, 0), Vector3(0.068, 0.235, 0)]), 0.009, m.call("brass"), 8, 0.02)
			for y: float in [-0.10, 0.07]: k.box(Vector3(0.28, 0.022, 0.05), Vector3(0, y, 0.04), m.call("steel_dark"), 0.004)
		"rebreather":
			k.box(Vector3(0.24, 0.32, 0.11), Vector3.ZERO, paint, 0.03).box(Vector3(0.17, 0.11, 0.02), Vector3(0, -0.06, 0.055), m.call("paint_dark"), 0.006).cyl(0.035, 0.012, Vector3(0.055, 0.09, 0.058), m.call("brass"), Vector3(90, 0, 0), 20).cyl(0.028, 0.004, Vector3(0.055, 0.09, 0.065), m.call("paint_white"), Vector3(90, 0, 0), 18, 0.0)
			for x: float in [-0.07, 0.07]: k.tube(PackedVector3Array([Vector3(x, 0.15, 0), Vector3(x, 0.24, 0.02), Vector3(x * 0.4, 0.25, 0.09), Vector3(x * 0.3, 0.17, 0.12)]), 0.021, m.call("rubber"), 12, 0.05)
			k.box(Vector3(0.09, 0.05, 0.05), Vector3(0, 0.17, 0.125), m.call("black"), 0.012)
		"fins":
			for x: float in [-0.075, 0.075]:
				k.box(Vector3(0.12, 0.014, 0.34), Vector3(x, 0, -0.06), paint, 0.005, Vector3(4, -x * 60.0, 0)).box(Vector3(0.086, 0.06, 0.13), Vector3(x * 0.92, 0.02, 0.14), m.call("rubber"), 0.02)
				for r: float in [-0.045, 0.0, 0.045]: k.box(Vector3(0.008, 0.02, 0.32), Vector3(x + r, 0.006, -0.05), m.call("rubber"), 0.003, Vector3(4, -x * 60.0, 0))
		"suit_thermal", "suit_hard":
			var hard := id == "suit_hard"; var cloth: Material = paint if hard else m.call("tint:rubber:" + c.lightened(0.15).to_html(false))
			k.box(Vector3(0.30, 0.13, 0.22), Vector3(0, -0.03, 0), cloth, 0.04).box(Vector3(0.27, 0.05, 0.20), Vector3(0, 0.055, 0), cloth, 0.022).box(Vector3(0.302, 0.03, 0.05), Vector3(0, 0.0, 0), m.call("rubber"), 0.008)
			k.ring(0.075, 0.014, Vector3(0, 0.085, 0), m.call("brass"))
			if hard: k.sphere(0.078, Vector3(0, 0.12, 0), m.call("glass_dark")).ring(0.10, 0.02, Vector3(0.0, -0.03, 0.115), m.call("steel_dark"), Vector3(90, 0, 0))
		"scooter", "scooter_mk2":
			SeaScooter.shell(k, m, Vector3.ZERO, id == "scooter_mk2"); SeaScooter.lens(k, Vector3.ZERO, m.call("glow:ffe2b0:0.4")); k.cyl(0.11, 0.02, Vector3(0, 0, 0.30), m.call("black"), Vector3(90, 0, 0), 18)
		"reel":
			ToolReel.shell(k, m); k.xf = Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 0)); ToolReel.spool(k, m); k.xf = Transform3D.IDENTITY
		"chem_light":
			for i in 3: k.xf = Transform3D(Basis.from_euler(Vector3(0, i * 0.5, PI / 2 + (i - 1) * 0.12)), Vector3((i - 1) * 0.026, 0, (i - 1) * 0.01)); ChemLight.shell(k, m, m.call("glow:7fe08a:0.5" if i != 1 else "glow:ffa040:0.5"))
			k.xf = Transform3D.IDENTITY
		"marker_buoy": MarkerBuoy.shell(k, m, m.call("glow:ffa040:0.4"), 0.30)
		"pinger": ToolPinger.shell(k, m)
		"detector": ToolDetector.shell(k, m)
		"lift_bag": ToolLiftBag.shell(k, m)
		"data_tape":                                                             # a half-inch reel lying in the open half of its scuffed can
			k.lathe(PackedVector2Array([Vector2(0, -0.022), Vector2(0.098, -0.022), Vector2(0.102, -0.018), Vector2(0.102, 0.014), Vector2(0.098, 0.014), Vector2(0.098, -0.014), Vector2(0, -0.014)]), Vector3.ZERO, m.call("tint:paint_white:8f9a96"), Vector3.ZERO, 30)
			k.cyl(0.076, 0.022, Vector3(0, 0.002, 0), m.call("tint:rubber:6b4a34"), Vector3.ZERO, 30, 0.0).cyl(0.033, 0.034, Vector3(0, 0.004, 0), m.call("paint_white"), Vector3.ZERO, 20, 0.003).cyl(0.011, 0.036, Vector3(0, 0.005, 0), m.call("black"), Vector3.ZERO, 12, 0.0)
			k.pipe_ring(0.092, 0.080, 0.003, Vector3(0, 0.0165, 0), m.call("steel"), Vector3.ZERO, 32)
			for i in 3: k.box(Vector3(0.026, 0.003, 0.062), Basis(Vector3.UP, TAU * i / 3.0) * Vector3(0, 0, 0.056) + Vector3(0, 0.0165, 0), m.call("steel"), 0.0, Vector3(0, 120.0 * i, 0))
			k.lathe(PackedVector2Array([Vector2(0, -0.006), Vector2(0.102, -0.006), Vector2(0.106, 0.0), Vector2(0.106, 0.010), Vector2(0.102, 0.010), Vector2(0.102, 0.0), Vector2(0, 0.0)]), Vector3(-0.045, 0.045, -0.085), m.call("tint:paint_white:9aa49e"), Vector3(66, 0, 0), 30)
			k.box(Vector3(0.10, 0.045, 0.002), Vector3(-0.045, 0.050, -0.0775), m.call("tint:paint_white:d9d2ba"), 0.0, Vector3(-24, 0, 0)).box(Vector3(0.10, 0.009, 0.0022), Vector3(-0.045, 0.062, -0.0825), m.call("paint_orange"), 0.0, Vector3(-24, 0, 0))
		"calcite_spar":
			var core: Material = m.call("tint:insulation:f2d9a4"); var clear: Material = m.call("tint:glass:ffeec468")
			for e: Array in [[0.105, Vector3(-0.03, 0.0, 0), Vector3(0.2, 0.5, 0.1)], [0.066, Vector3(0.075, -0.018, 0.035), Vector3(1.1, 1.7, 0.3)], [0.05, Vector3(0.045, -0.025, -0.07), Vector3(0.4, 2.6, 1.0)]]:
				_rhomb(k, e[0], e[1], e[2], clear); _rhomb(k, float(e[0]) * 0.62, e[1], e[2], core)
		"rare_earth":
			var skin: Material = m.call("tint:concrete:5e4438"); var dark: Material = m.call("tint:steel:4a4350")
			ToolShapes.lump(k, 0.082, Vector3(-0.02, 0, 0), skin, 41, Vector3(1.15, 0.85, 1)); ToolShapes.lump(k, 0.050, Vector3(0.075, -0.018, 0.035), dark, 47); ToolShapes.lump(k, 0.040, Vector3(0.035, -0.022, -0.075), skin, 52)
			for i in 7:                                                      # dark metal blades breaking out of the rusty skin
				var d := Vector3(cos(i * 2.2), 0.55 + 0.4 * sin(i * 1.3), sin(i * 2.2)).normalized()
				k.box(Vector3(0.009, 0.056 + 0.010 * (i % 3), 0.026), Vector3(-0.02, 0, 0) + d * 0.060, dark, 0.003, Vector3(i * 47.0, i * 71.0, i * 29.0))
		"rov":
			var q := Through.new(); q.m = m; q._st = k._st; q.xf = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3.ZERO); ROV._make(q, q)
			for s: float in [-1.0, 1.0]: q.xf = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3(0.024 * s, -0.165, -0.46) * 0.5); ROV._jaw(q, s)
			for x: float in [-0.2, 0.2]: k.cyl(0.018, 0.004, Vector3(x, 0.02, -0.327) * 0.5, m.call("glow:ffe2b0:0.6"), Vector3(90, 0, 0), 16, 0.0)
		"builder": ToolBuilder.shell(k, m)
		"cutter": ToolCutter.shell(k, m, false)
		"cutter_mk2": ToolCutter.shell(k, m, true)
		"welder": ToolWelder.shell(k, m)
		"scanner": ToolScanner.shell(k, m)
		"speargun": ToolSpeargun.shell(k, m); ToolSpeargun.spear(k, m, Vector3(0, 0.055, -0.36))
		"flare": ToolFlare.shell(k, m)
		_:
			k.box(Vector3(0.20, 0.13, 0.15), Vector3.ZERO, paint, 0.012).box(Vector3(0.205, 0.02, 0.155), Vector3(0, 0.03, 0), m.call("paint_dark"), 0.004)
			k.box(Vector3(0.09, 0.045, 0.004), Vector3(0, -0.02, 0.076), m.call("paint_white"), 0.001)

## A cleaved block of calcite: six leaning faces, the way the mineral always breaks.
static func _rhomb(k: MeshKit, size: float, at: Vector3, turn: Vector3, mat: Variant) -> void:
	var s := k._surf(mat); var t := k.xf * Transform3D(Basis.from_euler(turn), at)
	var ax: Array[Vector3] = [Vector3(1.0, 0.0, 0.0) * size * 1.25, Vector3(-0.21, 0.98, 0.0) * size * 0.9, Vector3(-0.21, -0.26, 0.94) * size]
	for i in 3:
		var u := ax[(i + 1) % 3] * 0.5; var v := ax[(i + 2) % 3] * 0.5; var n := u.cross(v).normalized()
		if n.dot(ax[i]) < 0.0: n = -n
		for sg: float in [-1.0, 1.0]:
			var c := ax[i] * 0.5 * sg; k._quad(s, t, c - u - v, c + u - v, c + u + v, c - u + v, n * sg)

static func _ore(k: MeshKit, id: String, c: Color, m: Callable) -> void:
	var rock := Color("8a867e").lerp(c, 0.45)
	var a: Material = m.call("tint:concrete:" + c.lightened(0.12).to_html(false)); var b: Material = m.call("tint:concrete:" + rock.to_html(false)); var sd := id.hash() % 97
	match id:
		"nodule":
			for e: Array in [[0.070, Vector3(-0.045, 0, 0.01)], [0.055, Vector3(0.055, -0.01, 0.035)], [0.048, Vector3(0.03, -0.012, -0.06)]]: ToolShapes.lump(k, e[0], e[1], a, sd + int(e[0] * 1000.0), Vector3(1, 0.8, 1))
			return
		"quartz_sand":
			ToolShapes.ellipsoid(k, Vector3(0.095, 0.060, 0.08), Vector3(0, -0.01, 0), m.call("tint:insulation:b7ae97")); k.ring(0.030, 0.010, Vector3(0, 0.052, 0), m.call(ToolShapes.HOSE), Vector3.ZERO, 14, 6)
			ToolShapes.ellipsoid(k, Vector3(0.036, 0.022, 0.036), Vector3(0, 0.065, 0), m.call("tint:insulation:b7ae97")); return
	ToolShapes.lump(k, 0.080, Vector3(-0.02, 0, 0), b, sd); ToolShapes.lump(k, 0.055, Vector3(0.07, -0.012, 0.03), a, sd + 3); ToolShapes.lump(k, 0.045, Vector3(0.03, 0.0, -0.07), b, sd + 5)
	var vein: Material = a
	match id:
		"ore_copper": vein = m.call("tint:concrete:62c6a0")
		"sulfide_chunk": vein = m.call("brass")
		"ore_titanium": vein = m.call("steel_dark")
		"ore_uranium": vein = m.call("glow:a8c84a:0.45")
	for i in 5:
		var d := Vector3(cos(i * 2.1), sin(i * 1.7) * 0.7 + 0.3, sin(i * 2.6)).normalized(); ToolShapes.lump(k, 0.022 + 0.004 * (i % 3), Vector3(-0.02, 0, 0) + d * 0.066, vein, sd + 11 + i)

static func _fish(k: MeshKit, c: Color, m: Callable) -> void:
	var skin: Material = m.call("tint:steel:" + c.lightened(0.1).to_html(false)); var dark: Material = m.call("tint:rubber:" + c.darkened(0.2).to_html(false))
	ToolShapes.ellipsoid(k, Vector3(0.115, 0.042, 0.024), Vector3(0.0, 0, 0), skin, Vector3.ZERO, 16, 10)
	k.box(Vector3(0.05, 0.075, 0.006), Vector3(-0.128, 0, 0), dark, 0.002, Vector3(0, 0, 45)).box(Vector3(0.05, 0.03, 0.005), Vector3(-0.01, 0.045, 0), dark, 0.002, Vector3(0, 0, -14)).box(Vector3(0.03, 0.02, 0.005), Vector3(0.02, -0.038, 0), dark, 0.002, Vector3(0, 0, 20))
	for z: float in [-0.017, 0.017]: k.sphere(0.0075, Vector3(0.082, 0.010, z), m.call("black"), 8)

static func _bottle(k: MeshKit, at: Vector3, r: float, h: float, m: Callable) -> void:
	var y := at.y
	var pf := PackedVector2Array([Vector2(0, -h * 0.5), Vector2(r * 0.55, -h * 0.5), Vector2(r * 0.88, -h * 0.47), Vector2(r, -h * 0.42), Vector2(r, h * 0.30), Vector2(r * 0.86, h * 0.38), Vector2(r * 0.5, h * 0.44), Vector2(r * 0.24, h * 0.46), Vector2(r * 0.24, h * 0.50)])
	k.lathe(pf, at, m.call("paint_yellow"), Vector3.ZERO, 20, true)
	k.cyl(r * 1.008, 0.035, Vector3(at.x, y + h * 0.17, at.z), m.call("paint_white"), Vector3.ZERO, 20, 0.0).cyl(r * 1.06, 0.045, Vector3(at.x, y - h * 0.46, at.z), m.call("rubber"), Vector3.ZERO, 20, 0.006)
	k.cyl(0.017, 0.05, Vector3(at.x, y + h * 0.54, at.z), m.call("brass"), Vector3.ZERO, 12, 0.003).cyl(0.020, 0.026, Vector3(at.x + 0.034, y + h * 0.55, at.z), m.call("rubber"), Vector3(0, 0, 90), 10, 0.004)
