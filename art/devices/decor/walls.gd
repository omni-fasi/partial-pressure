extends RefCounted
## Wall furnishings. Origin at the back centre on the wall, the model grows to +Z, +Y is up.
const K := preload("res://art/devices/decor/kit.gd")
const B := preload("res://art/devices/lib_b.gd")

static func build(id: String, k: MeshKit) -> bool:
	match id:
		"bunk_ladder": bunk_ladder(k)
		"tool_wall": tool_wall(k)
		"coat_hooks": coat_hooks(k)
		"life_ring": life_ring(k)
		"trophy_shelf": trophy_shelf(k)
		"wall_clock": wall_clock(k)
		"radio": radio(k)
		"desk_lamp": desk_lamp(k)
		"kettle": kettle(k)
		"books": books(k)
		"ship_bell": ship_bell(k)
		"dartboard": dartboard(k)
		"photo": photo(k)
		"notice_board": notice_board(k)
		"flag": flag(k)
		"poster_gas": poster_gas(k)
		"poster_line": poster_line(k)
		"poster_sleep": poster_sleep(k)
		"sign_exit": sign_exit(k)
		"sign_hatch": sign_hatch(k)
		"sign_o2": sign_o2(k)
		"sign_nosmoking": sign_nosmoking(k)
		_: return false
	return true

# ---- flat shapes on a wall (printed matter): boxes and fans a fraction of a millimetre apart --------------------
static func rect(k: MeshKit, x: float, y: float, w: float, h: float, z: float, m: Variant, turn := 0.0) -> void:
	k.quad(Vector2(w, h), Vector3(x, y, z), m, Vector3(0, 0, turn))
static func disc(k: MeshKit, x: float, y: float, r: float, z: float, m: Variant, seg := 24) -> void:
	sector(k, x, y, 0.0, r, 0.0, TAU, z, m, seg)
## Ring sector facing +Z, angles from +X counter-clockwise.
static func sector(k: MeshKit, x: float, y: float, r0: float, r1: float, a0: float, a1: float, z: float, m: Variant, seg := 4) -> void:
	var s := k._surf(m); var c := Vector3(x, y, z)
	for i in seg:
		var u := Vector3(cos(lerpf(a0, a1, i / float(seg))), sin(lerpf(a0, a1, i / float(seg))), 0); var v := Vector3(cos(lerpf(a0, a1, (i + 1) / float(seg))), sin(lerpf(a0, a1, (i + 1) / float(seg))), 0)
		if r0 <= 0.0: k._tri(s, k.xf, c, c + u * r1, c + v * r1, Vector3.BACK, Vector3.BACK, Vector3.BACK)
		else: k._quad(s, k.xf, c + u * r0, c + u * r1, c + v * r1, c + v * r0, Vector3.BACK)
static func tri(k: MeshKit, a: Vector2, b: Vector2, c: Vector2, z: float, m: Variant) -> void:
	k._tri(k._surf(m), k.xf, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), Vector3.BACK, Vector3.BACK, Vector3.BACK)
static func line(k: MeshKit, s: String, y: float, h: float, z: float, c: Color, x := 0.0) -> void:
	DevKit.text(k, s, Vector3(x, y, z), Vector3.ZERO, h, c)

# ---- tools, safety ----------------------------------------------------------------------------------------------
static func bunk_ladder(k: MeshKit) -> void:
	for x in [-0.2, 0.2]:
		k.tube(PackedVector3Array([Vector3(x, -0.9, 0.17), Vector3(x, 0.78, 0.17), Vector3(x, 0.88, 0.13), Vector3(x, 0.88, 0.02)]), 0.022, K.paint(K.ORANGE), 10, 0.07)
		k.cyl(0.04, 0.012, Vector3(x, 0.88, 0.006), "steel", Vector3(90, 0, 0), 12, 0.002)
		k.tube(PackedVector3Array([Vector3(x, -0.5, 0.17), Vector3(x, -0.5, 0.01)]), 0.012, "steel", 8, 0.0); k.cyl(0.03, 0.01, Vector3(x, -0.5, 0.005), "steel", Vector3(90, 0, 0), 10, 0.0)
	for i in 5:
		var y := -0.72 + i * 0.32
		k.box(Vector3(0.4, 0.028, 0.06), Vector3(0, y, 0.17), "steel", 0.008); k.box(Vector3(0.34, 0.004, 0.045), Vector3(0, y + 0.016, 0.17), "rubber", 0.0)

static func tool_wall(k: MeshKit) -> void:
	k.box(Vector3(1.4, 0.95, 0.025), Vector3(0, 0, 0.0125), K.paint(K.TEAL), 0.006)
	DevKit.bolt_frame(k, Vector2(1.34, 0.89), 5, 3, Vector3(0, 0, 0.025), Vector3.ZERO, 0.012, "steel")
	var z := 0.028; var sh := K.matte(Color(0.82, 0.80, 0.72))
	# spanners, small to large, on painted shadows
	for i in 4:
		var x := -0.58 + i * 0.11; var h := 0.24 + i * 0.05; var y := 0.36 - h * 0.5
		rect(k, x, y, 0.045, h + 0.02, z, sh); disc(k, x, y + h * 0.5, 0.042, z + 0.0005, sh); disc(k, x, y - h * 0.5, 0.038, z + 0.0005, sh)
		k.box(Vector3(0.024, h - 0.05, 0.016), Vector3(x, y, 0.045), "steel", 0.005)
		for s in [-1.0, 1.0]: k.ring(0.022 + i * 0.002, 0.009, Vector3(x, y + s * (h * 0.5 - 0.012), 0.045), "steel", Vector3(90, 0, 0), 14, 6)
	# hammer
	rect(k, -0.08, 0.17, 0.05, 0.36, z, sh); rect(k, -0.08, 0.35, 0.18, 0.09, z + 0.0005, sh)
	k.cyl(0.018, 0.32, Vector3(-0.08, 0.15, 0.048), K.wood(K.WOOD_C), Vector3.ZERO, 10, 0.004); k.box(Vector3(0.15, 0.06, 0.05), Vector3(-0.08, 0.34, 0.05), "steel_dark", 0.01)
	# saw
	tri(k, Vector2(0.08, 0.38), Vector2(0.62, 0.38), Vector2(0.62, 0.2), z, sh)
	var blade := k._surf("steel")
	k._quad(blade, k.xf, Vector3(0.11, 0.37, 0.042), Vector3(0.5, 0.37, 0.042), Vector3(0.5, 0.23, 0.042), Vector3(0.11, 0.33, 0.042), Vector3.BACK)
	k.box(Vector3(0.11, 0.17, 0.035), Vector3(0.54, 0.29, 0.046), K.wood(K.WOOD_D), 0.025)
	# pliers, cutters, tape, coil, an empty shadow
	for i in 3:
		var x := -0.56 + i * 0.15
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(x - 0.03 * s, -0.12, 0.042), Vector3(x + 0.012 * s, -0.2, 0.042), Vector3(x + 0.035 * s, -0.33, 0.042)]), 0.011, K.paint([K.RED, K.YELLOW, K.RED][i]) if i != 1 else K.paint(K.YELLOW), 8, 0.03)
			k.box(Vector3(0.02, 0.07, 0.012), Vector3(x - 0.02 * s, -0.09, 0.04), "steel", 0.004, Vector3(0, 0, 14.0 * s))
		k.cyl(0.018, 0.02, Vector3(x, -0.19, 0.04), "steel_dark", Vector3(90, 0, 0), 10, 0.002)
	for i in 3: k.ring(0.13 - i * 0.008, 0.012, Vector3(0.06, -0.19 - i * 0.008, 0.045 + i * 0.012), K.paint(K.ORANGE), Vector3(90, 0, 0), 28, 6)
	k.cyl(0.02, 0.06, Vector3(0.06, -0.04, 0.045), "steel", Vector3(90, 0, 0), 10, 0.003)
	rect(k, 0.34, -0.18, 0.07, 0.32, z, sh); disc(k, 0.34, -0.0, 0.07, z + 0.0005, sh)
	k.ring(0.06, 0.025, Vector3(0.54, -0.2, 0.05), K.matte(K.RUBBER), Vector3(90, 0, 0), 20, 8); k.cyl(0.025, 0.07, Vector3(0.54, -0.2, 0.05), "steel", Vector3(90, 0, 0), 12, 0.003)
	line(k, "PUT IT BACK", -0.415, 0.075, z, K.PAPER)

static func coat_hooks(k: MeshKit) -> void:
	k.box(Vector3(1.0, 0.09, 0.03), Vector3(0, 0.74, 0.015), K.wood(K.WOOD_D), 0.008)
	for x in [-0.34, 0.02, 0.36]:
		k.tube(PackedVector3Array([Vector3(x, 0.75, 0.03), Vector3(x, 0.74, 0.11), Vector3(x, 0.81, 0.13)]), 0.012, "brass", 8, 0.04); k.sphere(0.018, Vector3(x, 0.815, 0.132), "brass", 8)
	# wet suit: black neoprene, orange panels, on a hanger
	var sx := -0.24; var neo := K.gloss(Color(0.055, 0.062, 0.07)); var stripe := K.gloss(K.ORANGE)
	k.tube(PackedVector3Array([Vector3(sx - 0.18, 0.60, 0.12), Vector3(sx, 0.69, 0.12), Vector3(sx + 0.18, 0.60, 0.12)]), 0.012, K.wood(K.WOOD_C), 8, 0.03)
	k.tube(PackedVector3Array([Vector3(sx, 0.69, 0.12), Vector3(sx + 0.1, 0.77, 0.11)]), 0.006, "steel", 6, 0.0)
	k.box(Vector3(0.36, 0.56, 0.12), Vector3(sx, 0.34, 0.12), neo, 0.055)
	k.box(Vector3(0.364, 0.16, 0.124), Vector3(sx, 0.50, 0.12), stripe, 0.055); k.box(Vector3(0.01, 0.48, 0.005), Vector3(sx, 0.34, 0.182), "steel", 0.0)
	k.box(Vector3(0.14, 0.05, 0.08), Vector3(sx, 0.64, 0.12), neo, 0.02)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(sx + 0.15 * s, 0.57, 0.12), Vector3(sx + 0.23 * s, 0.34, 0.13), Vector3(sx + 0.21 * s, -0.04, 0.14)]), 0.052, neo, 12, 0.1)
		k.cyl(0.055, 0.04, Vector3(sx + 0.212 * s, -0.01, 0.138), stripe, Vector3.ZERO, 12, 0.006)
		k.tube(PackedVector3Array([Vector3(sx + 0.085 * s, 0.1, 0.12), Vector3(sx + 0.095 * s, -0.32, 0.13), Vector3(sx + 0.09 * s, -0.7, 0.12)]), 0.068, neo, 12, 0.1)
		k.cyl(0.072, 0.05, Vector3(sx + 0.09 * s, -0.68, 0.12), stripe, Vector3.ZERO, 12, 0.006)
		k.box(Vector3(0.11, 0.08, 0.16), Vector3(sx + 0.09 * s, -0.75, 0.14), K.matte(K.RUBBER), 0.035)
	# towel and hard hat
	k.box(Vector3(0.22, 0.62, 0.05), Vector3(0.13, 0.43, 0.09), K.cloth(K.PAPER), 0.022)
	for y in [0.2, 0.24]: k.box(Vector3(0.224, 0.022, 0.054), Vector3(0.13, y, 0.09), K.cloth(K.TEAL), 0.004)
	k.sphere(0.12, Vector3(0.36, 0.66, 0.15), K.gloss(K.YELLOW), 20); k.cyl(0.14, 0.022, Vector3(0.36, 0.63, 0.15), K.gloss(K.YELLOW), Vector3(14, 0, 0), 24, 0.008)
	k.box(Vector3(0.035, 0.03, 0.2), Vector3(0.36, 0.775, 0.15), K.gloss(K.YELLOW), 0.012)
	k.box(Vector3(0.9, 0.025, 0.22), Vector3(0.0, -0.82, 0.11), "steel_dark", 0.004)

static func life_ring(k: MeshKit) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var s := k._surf(K.paint(K.ORANGE if i % 2 == 0 else K.WHITE))
		var n := 6; var m := 10
		for u in n:
			var rows := []
			for e in 2:
				var t := a + TAU / 8.0 * (u + e) / n; var d := Vector3(cos(t), sin(t), 0); var row := []
				for v in m + 1:
					var p := TAU * v / m; var nrm := d * cos(p) + Vector3(0, 0, sin(p))
					row.append([d * 0.27 + nrm * 0.062 + Vector3(0, 0, 0.065), nrm])
				rows.append(row)
			for v in m:
				var a0: Array = rows[0][v]; var a1: Array = rows[0][v + 1]; var b0: Array = rows[1][v]; var b1: Array = rows[1][v + 1]
				k._tri(s, k.xf, a0[0], b0[0], b1[0], a0[1], b0[1], b1[1]); k._tri(s, k.xf, a0[0], b1[0], a1[0], a0[1], b1[1], a1[1])
	# grab line and bracket
	var pts := PackedVector3Array()
	for i in 33:
		var t := TAU * i / 32.0; var r := 0.335 + (0.022 if i % 8 == 4 else 0.0) - 0.004; pts.append(Vector3(cos(t) * r, sin(t) * r, 0.07))
	k.tube(pts, 0.008, K.cloth(K.CANVAS), 6, 0.0)
	for x in [-0.14, 0.14]: k.box(Vector3(0.04, 0.05, 0.07), Vector3(x, 0.25, 0.035), "steel_dark", 0.008)
	line(k, "PERSEVERANCE", 0.27, 0.052, 0.128, K.INK)

static func trophy_shelf(k: MeshKit) -> void:
	k.box(Vector3(1.0, 0.035, 0.22), Vector3(0, -0.13, 0.11), K.wood(K.WOOD_C), 0.008)
	for x in [-0.36, 0.36]:
		tri_bracket(k, x, -0.148, 0.18, 0.09)
	k.box(Vector3(0.96, 0.46, 0.016), Vector3(0, 0.02, 0.008), K.cloth(K.NAVY), 0.004)
	k.box(Vector3(0.3, 0.05, 0.004), Vector3(0, 0.21, 0.02), "brass", 0.0); line(k, "BROUGHT HOME", 0.21, 0.042, 0.023, K.INK)
	var y := -0.112
	# 1 cup, 2 nautilus, 3 ingot of spar, 4 old lamp, 5 bottle with a chart, 6 gold bolt
	var cup := K.metal(K.BRASS, 0.25, 6.0)
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.04, 0), Vector2(0.038, 0.012), Vector2(0.01, 0.022), Vector2(0.008, 0.06), Vector2(0.045, 0.085), Vector2(0.052, 0.15), Vector2(0.044, 0.15)]), Vector3(-0.4, y, 0.11), cup, Vector3.ZERO, 18)
	for s in [-1.0, 1.0]: k.ring(0.022, 0.006, Vector3(-0.4 + s * 0.055, y + 0.11, 0.11), cup, Vector3(90, 0, 0), 12, 6)
	for i in 9:
		var a := i * 0.62; var r := 0.008 + i * 0.004
		k.sphere(r, Vector3(-0.23 + cos(a) * r * 1.3, y + 0.075 + sin(a) * r * 1.3, 0.11), K.gloss(Color(0.9, 0.55, 0.3) if i % 2 == 0 else K.PAPER, 6.1), 10)
	for p: Array in [[-0.07, 0.12, 0.0, 0.03], [-0.03, 0.09, -16.0, 0.022], [-0.11, 0.075, 18.0, 0.02]]:
		k.cyl(p[3], p[1], Vector3(p[0], y + p[1] * 0.5, 0.11), K.glow(Color(0.65, 0.85, 0.9), 0.5, 6.2), Vector3(0, 0, p[2]), 6, 0.012, 0.004)
	var lamp := K.metal(Color(0.75, 0.45, 0.3), 0.35, 6.3)
	k.cyl(0.04, 0.02, Vector3(0.1, y + 0.01, 0.11), lamp, Vector3.ZERO, 16, 0.004); k.cyl(0.028, 0.07, Vector3(0.1, y + 0.055, 0.11), K.glow(Color(1.0, 0.62, 0.2), 1.6, 6.3), Vector3.ZERO, 12, 0.004)
	k.cyl(0.04, 0.02, Vector3(0.1, y + 0.1, 0.11), lamp, Vector3.ZERO, 16, 0.006); k.ring(0.022, 0.005, Vector3(0.1, y + 0.128, 0.11), lamp, Vector3(90, 0, 0), 12, 6)
	for i in 3: k.tube(PackedVector3Array([Vector3(0.1 + cos(i * 2.1) * 0.034, y + 0.015, 0.11 + sin(i * 2.1) * 0.034), Vector3(0.1 + cos(i * 2.1) * 0.034, y + 0.095, 0.11 + sin(i * 2.1) * 0.034)]), 0.004, lamp, 5, 0.0)
	k.cyl(0.045, 0.13, Vector3(0.25, y + 0.046, 0.11), K.gloss(Color(0.16, 0.42, 0.33), 6.4), Vector3(0, 20, 90), 14, 0.015)
	k.cyl(0.018, 0.05, Vector3(0.33, y + 0.046, 0.079), K.gloss(Color(0.16, 0.42, 0.33), 6.4), Vector3(0, 20, 90), 10, 0.004); k.cyl(0.02, 0.016, Vector3(0.36, y + 0.046, 0.068), K.wood(K.WOOD_C, 6.4), Vector3(0, 20, 90), 10, 0.002)
	var gold := K.metal(Color(0.95, 0.72, 0.25), 0.2, 6.5)
	k.box(Vector3(0.09, 0.03, 0.09), Vector3(0.43, y + 0.015, 0.11), K.wood(K.WOOD_D, 6.5), 0.006); k.cyl(0.016, 0.075, Vector3(0.43, y + 0.065, 0.11), gold, Vector3.ZERO, 10, 0.003); k.cyl(0.034, 0.028, Vector3(0.43, y + 0.115, 0.11), gold, Vector3.ZERO, 6, 0.004)
static func tri_bracket(k: MeshKit, x: float, y: float, deep: float, tall: float) -> void:
	k.box(Vector3(0.02, tall, 0.014), Vector3(x, y - tall * 0.5, 0.007), "steel_dark", 0.002)
	k.box(Vector3(0.02, 0.014, deep), Vector3(x, y - 0.007, deep * 0.5), "steel_dark", 0.002)
	k.tube(PackedVector3Array([Vector3(x, y - tall, 0.012), Vector3(x, y - 0.01, deep * 0.8)]), 0.006, "steel_dark", 6, 0.0)

# ---- small things ----------------------------------------------------------------------------------------------
static func wall_clock(k: MeshKit) -> void:
	k.lathe(PackedVector2Array([Vector2(0.215, 0.0), Vector2(0.222, 0.05), Vector2(0.205, 0.075), Vector2(0.185, 0.075), Vector2(0.178, 0.042)]), Vector3.ZERO, "brass", Vector3(90, 0, 0), 36)
	disc(k, 0, 0, 0.19, 0.04, K.matte(Color(0.90, 0.88, 0.78)), 36)
	for i in 60:
		var a := TAU * i / 60.0; var big := i % 5 == 0
		var r := 0.166 if big else 0.172
		rect(k, sin(a) * r, cos(a) * r, 0.007 if big else 0.003, 0.022 if big else 0.01, 0.042, K.matte(K.INK), -rad_to_deg(a))
	for i in range(1, 13):
		var a := TAU * i / 12.0; line(k, str(i), cos(a) * 0.126, 0.042, 0.042, K.INK, sin(a) * 0.126)
	line(k, "SHELF TIME", -0.055, 0.024, 0.042, K.TEAL)
	var hour := K.matte(K.INK, 1.0); var minute := K.matte(K.INK, 2.0)
	k.box(Vector3(0.016, 0.105, 0.004), Vector3(0, 0.038, 0.050), hour, 0.0); k.box(Vector3(0.01, 0.16, 0.004), Vector3(0, 0.062, 0.056), minute, 0.0)
	disc(k, 0, 0, 0.014, 0.0595, K.gloss(K.RED), 14)
	disc_glass(k, 0.186, 0.066)
static func disc_glass(k: MeshKit, r: float, z: float) -> void:
	sector(k, 0, 0, 0.0, r, 0.0, TAU, z, "glass", 28)

static func radio(k: MeshKit) -> void:
	k.box(Vector3(0.62, 0.025, 0.25), Vector3(0, -0.168, 0.125), K.wood(K.WOOD_D), 0.005)
	for x in [-0.22, 0.22]: tri_bracket(k, x, -0.18, 0.2, 0.028)
	k.box(Vector3(0.52, 0.29, 0.17), Vector3(-0.02, -0.01, 0.105), K.paint(K.ORANGE), 0.035)
	k.box(Vector3(0.48, 0.25, 0.008), Vector3(-0.02, -0.01, 0.192), K.paint(K.WHITE), 0.012)
	# speaker slats
	disc(k, -0.14, -0.015, 0.09, 0.1975, K.matte(K.RUBBER))
	for i in 7:
		var y := -0.015 - 0.072 + i * 0.024; var w := 2.0 * sqrt(maxf(0.0081 - pow(y + 0.015, 2.0), 0.0004))
		k.box(Vector3(w, 0.009, 0.008), Vector3(-0.14, y, 0.201), "steel", 0.002)
	# dial window, needle, knobs
	k.box(Vector3(0.21, 0.07, 0.006), Vector3(0.095, 0.055, 0.198), "brass", 0.002); k.box(Vector3(0.19, 0.052, 0.003), Vector3(0.095, 0.055, 0.2015), K.glow(Color(1.0, 0.72, 0.30), 1.4), 0.0)
	for i in 11: rect(k, 0.014 + i * 0.016, 0.043, 0.002, 0.012 if i % 5 == 0 else 0.007, 0.204, K.matte(K.INK))
	line(k, "540  800  1600", 0.066, 0.022, 0.2035, K.INK, 0.095)
	rect(k, 0.13, 0.055, 0.004, 0.048, 0.2045, K.matte(K.RED))
	for x in [0.035, 0.155]: DevKit.knob(k, 0.028, Vector3(x, -0.055, 0.196), Vector3.ZERO, "black", 40.0 if x < 0.1 else -60.0)
	k.sphere(0.009, Vector3(0.215, -0.055, 0.2), K.glow(Color(1.0, 0.45, 0.05), 2.4), 8)
	k.tube(PackedVector3Array([Vector3(-0.24, 0.12, 0.06), Vector3(-0.285, 0.205, 0.06)]), 0.005, "steel", 6, 0.0)
	k.tube(PackedVector3Array([Vector3(-0.14, 0.13, 0.11), Vector3(-0.14, 0.175, 0.11), Vector3(0.1, 0.175, 0.11), Vector3(0.1, 0.13, 0.11)]), 0.012, K.matte(K.RUBBER), 8, 0.035)

static func desk_lamp(k: MeshKit) -> void:
	k.cyl(0.075, 0.028, Vector3(0, -0.12, 0.014), "brass", Vector3(90, 0, 0), 24, 0.008); DevKit.bolt_circle(k, 0.055, 3, Vector3(0, -0.12, 0.028), Vector3.ZERO, 0.007)
	k.tube(PackedVector3Array([Vector3(0, -0.12, 0.025), Vector3(0, -0.11, 0.09), Vector3(0, 0.17, 0.17), Vector3(0, 0.17, 0.32)]), 0.011, "brass", 10, 0.06)
	k.sphere(0.02, Vector3(0, -0.11, 0.09), "brass", 10); k.sphere(0.022, Vector3(0, 0.17, 0.17), "brass", 10)
	var old := k.xf; k.xf = old * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-24)), Vector3(0, 0.155, 0.335))
	k.lathe(PackedVector2Array([Vector2(0.108, -0.07), Vector2(0.1, -0.045), Vector2(0.072, 0.01), Vector2(0.03, 0.04), Vector2(0.015, 0.055), Vector2(0, 0.058)]), Vector3.ZERO, K.paint(K.TEAL), Vector3.ZERO, 26, true)
	k.lathe(PackedVector2Array([Vector2(0, 0.03), Vector2(0.066, 0.0), Vector2(0.1, -0.068)]), Vector3.ZERO, K.glow(Color(1.0, 0.80, 0.50), 0.8), Vector3.ZERO, 26, true)
	k.sphere(0.038, Vector3(0, -0.045, 0), K.glow(Color(1.0, 0.84, 0.55), 4.0), 14)
	k.ring(0.108, 0.006, Vector3(0, -0.07, 0), "brass", Vector3.ZERO, 28, 6)
	k.xf = old
	k.tube(PackedVector3Array([Vector3(0, -0.19, 0.03), Vector3(0, -0.145, 0.02)]), 0.008, K.matte(K.RUBBER), 8, 0.0)
	DevKit.port(k, "power", Vector3(0, -0.2, 0.05), Vector3.DOWN, 0.02)

static func kettle(k: MeshKit) -> void:
	k.box(Vector3(0.55, 0.025, 0.25), Vector3(0, -0.14, 0.125), K.wood(K.WOOD_C), 0.005)
	for x in [-0.2, 0.2]: tri_bracket(k, x, -0.152, 0.2, 0.09)
	k.box(Vector3(0.2, 0.02, 0.2), Vector3(-0.11, -0.118, 0.12), K.paint(K.DARK), 0.006)
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.092, 0), Vector2(0.1, 0.03), Vector2(0.092, 0.13), Vector2(0.06, 0.175), Vector2(0.03, 0.182), Vector2(0, 0.184)]), Vector3(-0.11, -0.108, 0.12), "steel", Vector3.ZERO, 26, true)
	k.sphere(0.018, Vector3(-0.11, 0.09, 0.12), K.matte(K.RUBBER), 10)
	k.tube(PackedVector3Array([Vector3(-0.185, -0.03, 0.12), Vector3(-0.235, 0.01, 0.12), Vector3(-0.255, 0.06, 0.12)]), 0.014, "steel", 10, 0.03)
	k.tube(PackedVector3Array([Vector3(-0.17, 0.045, 0.12), Vector3(-0.17, 0.14, 0.12), Vector3(-0.05, 0.14, 0.12), Vector3(-0.05, 0.045, 0.12)]), 0.011, K.matte(K.RUBBER), 8, 0.045)
	for p: Array in [[0.09, K.WHITE], [0.2, K.ORANGE]]:
		var at := Vector3(p[0], -0.127, 0.13)
		k.cyl(0.04, 0.085, at + Vector3(0, 0.043, 0), K.gloss(p[1]), Vector3.ZERO, 14, 0.005); k.pipe_ring(0.042, 0.035, 0.008, at + Vector3(0, 0.088, 0), K.gloss(K.NAVY), Vector3.ZERO, 14)
		k.cyl(0.033, 0.002, at + Vector3(0, 0.0875, 0), K.gloss(Color(0.14, 0.07, 0.03)), Vector3.ZERO, 14, 0.0); k.ring(0.022, 0.006, at + Vector3(0, 0.045, 0.047), K.gloss(p[1]), Vector3(0, 0, 90), 12, 6)
	k.cyl(0.05, 0.12, Vector3(0.15, -0.067, 0.055), K.paint(K.GREEN), Vector3.ZERO, 16, 0.008)
	rect(k, 0.15, -0.067, 0.06, 0.04, 0.107, K.matte(K.PAPER)); line(k, "TEA", -0.067, 0.035, 0.108, K.INK, 0.15)

static func books(k: MeshKit) -> void:
	k.box(Vector3(0.8, 0.022, 0.2), Vector3(0, -0.135, 0.1), K.wood(K.WOOD_D), 0.005)
	for x in [-0.28, 0.28]: tri_bracket(k, x, -0.146, 0.16, 0.024)
	for x in [-0.385, 0.385]: k.box(Vector3(0.012, 0.13, 0.17), Vector3(x, -0.06, 0.095), "steel_dark", 0.003)
	var cols := [K.RED, K.NAVY, K.CANVAS, K.TEAL, K.ORANGE, K.GREEN, K.DARK, K.YELLOW, K.RED, K.PAPER, K.TEAL]
	var x := -0.36
	for i in cols.size():
		var w: float = [0.045, 0.06, 0.03, 0.05, 0.035, 0.065, 0.04, 0.028, 0.05, 0.032, 0.055][i]
		var h: float = 0.2 + 0.05 * absf(sin(i * 2.7))
		var lean := -14.0 if i == cols.size() - 1 else 0.0
		var at := Vector3(x + w * 0.5 + (0.05 if i == cols.size() - 1 else 0.0), -0.124 + h * 0.5, 0.095)
		k.box(Vector3(w - 0.004, h, 0.14), at, K.matte(cols[i]), 0.006, Vector3(0, 0, -lean))
		if lean == 0.0:
			rect(k, at.x, at.y + h * 0.27, w - 0.01, 0.018, 0.1665, K.matte(K.PAPER if i != 9 else K.RED)); rect(k, at.x, at.y - h * 0.3, w - 0.01, 0.006, 0.1665, K.matte(K.BRASS))
		x += w
	for i in 2: k.box(Vector3(0.14, 0.032, 0.14), Vector3(0.28, -0.108 + i * 0.033, 0.095), K.matte([K.NAVY, K.CANVAS][i]), 0.005, Vector3(0, [6.0, -9.0][i], 0))

static func ship_bell(k: MeshKit) -> void:
	k.cyl(0.07, 0.022, Vector3(0, 0.14, 0.011), "brass", Vector3(90, 0, 0), 20, 0.006); DevKit.bolt_circle(k, 0.052, 4, Vector3(0, 0.14, 0.022), Vector3.ZERO, 0.007)
	k.tube(PackedVector3Array([Vector3(0, 0.14, 0.02), Vector3(0, 0.19, 0.08), Vector3(0, 0.19, 0.16), Vector3(0, 0.135, 0.16)]), 0.014, "brass", 10, 0.05)
	var m := K.metal(Color(0.88, 0.66, 0.28), 0.22, 5.0)
	k.ring(0.022, 0.007, Vector3(0, 0.11, 0.16), m, Vector3(90, 0, 0), 14, 6)
	k.lathe(PackedVector2Array([Vector2(0.128, -0.14), Vector2(0.132, -0.12), Vector2(0.102, -0.09), Vector2(0.085, -0.03), Vector2(0.075, 0.04), Vector2(0.045, 0.08), Vector2(0, 0.09)]), Vector3(0, 0, 0.16), m, Vector3.ZERO, 30, true)
	k.lathe(PackedVector2Array([Vector2(0, 0.07), Vector2(0.06, 0.04), Vector2(0.075, -0.04), Vector2(0.115, -0.135), Vector2(0.128, -0.14)]), Vector3(0, 0, 0.16), K.metal(Color(0.5, 0.36, 0.14), 0.45, 5.0), Vector3.ZERO, 30, true)
	for y in [-0.105, 0.03]: k.ring(0.108 if y < 0.0 else 0.078, 0.004, Vector3(0, y, 0.16), m, Vector3.ZERO, 30, 6)
	k.tube(PackedVector3Array([Vector3(0, 0.05, 0.16), Vector3(0, -0.14, 0.16)]), 0.006, K.metal(K.STEEL, 0.4, 5.0), 6, 0.0)
	k.sphere(0.022, Vector3(0, -0.15, 0.16), K.metal(K.STEEL, 0.4, 5.0), 10)
	k.tube(PackedVector3Array([Vector3(0, -0.165, 0.16), Vector3(0.015, -0.21, 0.165), Vector3(0.0, -0.24, 0.16)]), 0.008, K.cloth(K.CANVAS, 5.0), 6, 0.02)

static func dartboard(k: MeshKit) -> void:
	k.cyl(0.272, 0.05, Vector3(0, 0, 0.025), K.wood(K.WOOD_D), Vector3(90, 0, 0), 36, 0.01)
	disc(k, 0, 0, 0.232, 0.0515, K.matte(Color(0.06, 0.06, 0.07)), 40)
	var black := K.matte(Color(0.09, 0.09, 0.09)); var cream := K.matte(Color(0.86, 0.80, 0.62)); var red := K.matte(K.RED); var green := K.matte(Color(0.08, 0.38, 0.18))
	for i in 20:
		var a0 := TAU * (i - 0.5) / 20.0 + PI * 0.5; var a1 := a0 + TAU / 20.0
		var f := black if i % 2 == 0 else cream; var d := red if i % 2 == 0 else green
		sector(k, 0, 0, 0.026, 0.104, a0, a1, 0.053, f, 2); sector(k, 0, 0, 0.104, 0.118, a0, a1, 0.053, d, 2)
		sector(k, 0, 0, 0.118, 0.174, a0, a1, 0.053, f, 2); sector(k, 0, 0, 0.174, 0.19, a0, a1, 0.053, d, 2)
		var am := TAU * i / 20.0
		line(k, str([20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5][i]), cos(am) * 0.21, 0.032, 0.0535, K.PAPER, sin(am) * 0.21)
	sector(k, 0, 0, 0.012, 0.026, 0.0, TAU, 0.054, green, 20); disc(k, 0, 0, 0.012, 0.0545, red, 14)
	k.ring(0.232, 0.003, Vector3(0, 0, 0.053), "steel", Vector3(90, 0, 0), 48, 5)
	for p: Array in [[0.012, 0.07, K.YELLOW], [-0.05, 0.028, K.TEAL], [0.09, -0.08, K.YELLOW]]:
		var at := Vector3(p[0], p[1], 0.053)
		k.tube(PackedVector3Array([at, at + Vector3(0, 0.002, 0.025)]), 0.0025, "steel", 6, 0.0); k.cyl(0.006, 0.025, at + Vector3(0, 0.004, 0.037), "brass", Vector3(96, 0, 0), 8, 0.001)
		for r in [0.0, 90.0]: k.box(Vector3(0.024, 0.002, 0.014), at + Vector3(0, 0.006, 0.054), K.paint(p[2]), 0.0, Vector3(6, 0, r + 45.0))

static func photo(k: MeshKit) -> void:
	k.box(Vector3(0.44, 0.34, 0.022), Vector3(0, 0, 0.011), K.wood(K.WOOD_C), 0.008)
	rect(k, 0, 0, 0.39, 0.29, 0.0235, K.matte(K.PAPER))
	rect(k, 0, 0.045, 0.34, 0.15, 0.0245, K.matte(Color(0.62, 0.70, 0.72)))
	disc(k, 0.11, 0.075, 0.025, 0.0255, K.matte(Color(0.90, 0.84, 0.66)))
	rect(k, 0, -0.045, 0.34, 0.05, 0.0255, K.matte(Color(0.20, 0.32, 0.38)))
	rect(k, 0, -0.09, 0.34, 0.052, 0.0265, K.matte(Color(0.36, 0.30, 0.24)))
	# the crew: four of them, one short
	for p: Array in [[-0.12, 1.0, K.ORANGE], [-0.045, 1.12, K.NAVY], [0.035, 0.86, K.ORANGE], [0.11, 1.05, K.GREEN]]:
		var x: float = p[0]; var s: float = p[1]
		rect(k, x, -0.055 + 0.025 * s, 0.048, 0.075 * s, 0.0275, K.matte((p[2] as Color).darkened(0.15)))
		for q in [-0.012, 0.012]: rect(k, x + q, -0.09, 0.016, 0.04, 0.028, K.matte(K.INK))
		disc(k, x, -0.055 + 0.025 * s + 0.0375 * s + 0.018, 0.019, 0.0285, K.matte(Color(0.72, 0.52, 0.38)), 14)
		sector(k, x, -0.055 + 0.025 * s + 0.0375 * s + 0.023, 0.0, 0.02, 0.1, PI - 0.1, 0.029, K.matte(K.YELLOW if s > 1.1 else K.INK), 10)
	line(k, "FIRST CREW  1971", -0.128, 0.026, 0.0255, K.INK)
	k.quad(Vector2(0.39, 0.29), Vector3(0, 0, 0.031), "glass")

static func notice_board(k: MeshKit) -> void:
	k.box(Vector3(1.0, 0.75, 0.025), Vector3(0, 0, 0.0125), K.wood(K.WOOD_D), 0.008)
	rect(k, 0, 0, 0.94, 0.69, 0.027, K.cloth(Color(0.58, 0.40, 0.22)))
	var z := 0.029
	_note(k, -0.29, 0.14, 0.3, 0.32, z, K.PAPER, -3.0, K.RED)
	line(k, "DIVE ROTA", 0.265, 0.052, z + 0.002, K.INK, -0.29)
	for i in 6: line(k, ["MON  HALE", "TUE  ORTIZ", "WED  HALE", "THU  BRANDT", "FRI  ORTIZ", "SAT  ANYONE"][i], 0.205 - i * 0.038, 0.032, z + 0.002, K.INK, -0.3)
	_note(k, 0.07, 0.17, 0.26, 0.2, z + 0.0004, Color(0.96, 0.84, 0.35), 4.0, K.NAVY)
	line(k, "LOST: ONE GLOVE", 0.21, 0.035, z + 0.0026, K.INK, 0.07); line(k, "LEFT HAND", 0.165, 0.035, z + 0.0026, K.INK, 0.07); line(k, "ASK HALE", 0.12, 0.028, z + 0.0026, K.INK, 0.07)
	_note(k, 0.32, -0.02, 0.24, 0.26, z + 0.0008, Color(0.80, 0.88, 0.90), -6.0, K.YELLOW)
	# a fish, drawn by someone off shift
	disc(k, 0.3, -0.02, 0.055, z + 0.0025, K.matte(K.ORANGE)); tri(k, Vector2(0.345, -0.02), Vector2(0.405, 0.03), Vector2(0.4, -0.07), z + 0.003, K.matte(K.ORANGE))
	disc(k, 0.275, -0.005, 0.009, z + 0.004, K.matte(K.INK), 10); line(k, "THE BIG ONE", -0.11, 0.03, z + 0.003, K.INK, 0.32)
	_note(k, -0.02, -0.17, 0.34, 0.2, z + 0.0012, K.PAPER, 2.0, K.TEAL)
	line(k, "SEAL THE HATCH", -0.125, 0.043, z + 0.0034, K.RED, -0.02); line(k, "BEHIND YOU.", -0.17, 0.043, z + 0.0034, K.RED, -0.02); line(k, "THE MANAGEMENT", -0.228, 0.027, z + 0.0034, K.INK, -0.02)
	_note(k, -0.32, -0.22, 0.24, 0.16, z + 0.0016, Color(0.75, 0.86, 0.72), 7.0, K.RED)
	for i in 4: rect(k, -0.32, -0.19 - i * 0.022, 0.17 - (i % 2) * 0.04, 0.006, z + 0.0037, K.matte(K.INK), 7.0)
static func _note(k: MeshKit, x: float, y: float, w: float, h: float, z: float, c: Color, turn: float, pin: Color) -> void:
	rect(k, x, y, w, h, z, K.matte(c), turn)
	k.sphere(0.012, Vector3(x, y + h * 0.5 - 0.018, z + 0.008), K.gloss(pin), 8)

static func flag(k: MeshKit) -> void:
	k.tube(PackedVector3Array([Vector3(-0.49, 0.29, 0.035), Vector3(0.49, 0.29, 0.035)]), 0.012, "brass", 8, 0.0)
	for x in [-0.49, 0.49]:
		k.sphere(0.022, Vector3(x, 0.29, 0.035), "brass", 10); k.box(Vector3(0.02, 0.02, 0.035), Vector3(x * 0.94, 0.29, 0.0175), "brass", 0.004)
	# cloth with a slow fold in it, printed in bands that follow the folds
	var cols := 24
	var bands := [[0.28, 0.06, K.NAVY], [0.06, -0.01, K.PAPER], [-0.01, -0.09, K.ORANGE], [-0.09, -0.16, K.PAPER], [-0.16, -0.31, K.NAVY]]
	for i in cols:
		var x0 := -0.45 + 0.9 * i / cols; var x1 := -0.45 + 0.9 * (i + 1) / cols
		var z0 := 0.03 + sin(i * 0.9) * 0.012; var z1 := 0.03 + sin((i + 1) * 0.9) * 0.012
		var sag0 := sin(i / float(cols) * PI) * -0.012; var sag1 := sin((i + 1) / float(cols) * PI) * -0.012
		for b: Array in bands:
			var s := k._surf(K.cloth(b[2])); var t: float = b[0]; var u: float = b[1]
			var st := 0.0 if t > 0.27 else 1.0
			var nrm := Vector3(z0 - z1, 0, x1 - x0).normalized()
			k._quad(s, k.xf, Vector3(x0, t + sag0 * st, z0), Vector3(x1, t + sag1 * st, z1), Vector3(x1, u + sag1, z1), Vector3(x0, u + sag0, z0), nrm)
	disc(k, 0, 0.17, 0.082, 0.047, K.cloth(K.PAPER)); disc(k, 0, 0.17, 0.064, 0.0485, K.cloth(K.ORANGE))
	line(k, "SB", 0.17, 0.085, 0.05, K.PAPER); line(k, "SHELF AND BENTHIC CO.", -0.235, 0.056, 0.047, K.PAPER)

# ---- posters and signs ----------------------------------------------------------------------------------------
static func _sheet(k: MeshKit, paper: Color, border: Color) -> float:
	k.box(Vector3(0.6, 0.85, 0.004), Vector3(0, 0, 0.002), K.matte(paper), 0.0)
	rect(k, 0, 0, 0.55, 0.80, 0.005, K.matte(border)); rect(k, 0, 0, 0.53, 0.78, 0.0062, K.matte(paper))
	for x in [-0.275, 0.275]: for y in [-0.4, 0.4]: k.sphere(0.009, Vector3(x, y, 0.008), "brass", 8)
	return 0.0075

static func poster_gas(k: MeshKit) -> void:
	var z := _sheet(k, K.PAPER, K.NAVY)
	rect(k, 0, 0.27, 0.49, 0.19, z, K.matte(K.ORANGE))
	line(k, "CHECK YOUR", 0.31, 0.086, z + 0.001, K.PAPER); line(k, "GAS.", 0.23, 0.108, z + 0.001, K.PAPER)
	# a pressure gauge, needle well down
	disc(k, 0, 0.01, 0.135, z, K.matte(K.NAVY), 36); disc(k, 0, 0.01, 0.115, z + 0.001, K.matte(Color(0.93, 0.91, 0.84)), 36)
	sector(k, 0, 0.01, 0.08, 0.108, PI * 0.9, PI * 1.28, z + 0.002, K.matte(K.RED), 10)
	for i in 11:
		var a := PI * 1.25 - PI * 1.5 * i / 10.0; rect(k, cos(a) * 0.095, 0.01 + sin(a) * 0.095, 0.022, 0.006, z + 0.003, K.matte(K.INK), rad_to_deg(a))
	rect(k, -0.038, -0.012, 0.095, 0.011, z + 0.004, K.matte(K.INK), 30.0); disc(k, 0, 0.01, 0.016, z + 0.005, K.matte(K.INK), 14)
	line(k, "BAR", 0.055, 0.035, z + 0.002, K.INK)
	line(k, "THEN CHECK IT", -0.205, 0.072, z + 0.001, K.NAVY); line(k, "AGAIN.", -0.29, 0.095, z + 0.001, K.RED)

static func poster_line(k: MeshKit) -> void:
	var z := _sheet(k, K.PAPER, K.TEAL)
	rect(k, 0, -0.02, 0.49, 0.44, z, K.matte(Color(0.07, 0.20, 0.28)))
	for i in 3: rect(k, 0, 0.14 - i * 0.02, 0.49, 0.02, z + 0.0005, K.matte(Color(0.16, 0.38, 0.45).darkened(0.18 * i)))
	# a diver and the line home
	var d := K.matte(K.ORANGE)
	rect(k, 0.02, -0.02, 0.15, 0.065, z + 0.001, d, 18.0); disc(k, 0.115, 0.022, 0.043, z + 0.0015, K.matte(K.YELLOW)); disc(k, 0.13, 0.022, 0.019, z + 0.002, K.matte(K.INK))
	rect(k, -0.02, 0.028, 0.09, 0.038, z + 0.0012, K.matte(K.PAPER), 18.0)
	for p: Array in [[-0.09, -0.055, 8.0], [-0.085, -0.09, 36.0]]: rect(k, p[0], p[1], 0.11, 0.022, z + 0.0018, K.matte(K.INK), p[2])
	for p: Array in [[-0.155, -0.064], [-0.14, -0.13]]: tri(k, Vector2(p[0], p[1]), Vector2(p[0] - 0.07, p[1] + 0.01), Vector2(p[0] - 0.055, p[1] - 0.05), z + 0.002, K.matte(K.YELLOW))
	for i in 24:
		var t0 := i / 24.0; var t1 := (i + 1) / 24.0
		var a := Vector2(lerpf(0.04, -0.245, t0), -0.05 - sin(t0 * PI) * 0.14 - t0 * 0.05); var b := Vector2(lerpf(0.04, -0.245, t1), -0.05 - sin(t1 * PI) * 0.14 - t1 * 0.05)
		var m := (a + b) * 0.5
		rect(k, m.x, m.y, a.distance_to(b) + 0.004, 0.007, z + 0.0025, K.matte(K.PAPER), rad_to_deg((b - a).angle()))
	for p: Array in [[0.18, 0.09, 0.012], [0.2, 0.14, 0.008], [0.17, 0.17, 0.006]]: disc(k, p[0], p[1], p[2], z + 0.002, K.matte(Color(0.75, 0.88, 0.90)), 10)
	line(k, "MIND YOUR", 0.315, 0.09, z + 0.001, K.TEAL); line(k, "LINE.", 0.235, 0.108, z + 0.001, K.RED)
	line(k, "IT IS THE WAY HOME.", -0.3, 0.062, z + 0.001, K.INK)

static func poster_sleep(k: MeshKit) -> void:
	var z := _sheet(k, Color(0.90, 0.78, 0.45), K.INK)
	line(k, "TIRED DIVERS", 0.31, 0.078, z + 0.001, K.INK)
	rect(k, 0, 0.245, 0.47, 0.01, z, K.matte(K.RED))
	# a bunk, a moon in a porthole
	disc(k, 0, 0.06, 0.13, z, K.matte(K.INK), 36); disc(k, 0, 0.06, 0.108, z + 0.001, K.matte(K.NAVY), 36)
	disc(k, 0.012, 0.07, 0.055, z + 0.002, K.matte(K.PAPER)); disc(k, 0.04, 0.09, 0.052, z + 0.003, K.matte(K.NAVY))
	for p: Array in [[-0.06, 0.1], [-0.045, 0.01], [0.06, 0.005]]: disc(k, p[0], p[1], 0.006, z + 0.003, K.matte(K.PAPER), 8)
	for i in 8:
		var a := TAU * i / 8.0 + 0.4; disc(k, cos(a) * 0.119, 0.06 + sin(a) * 0.119, 0.008, z + 0.003, K.matte(K.BRASS), 8)
	rect(k, 0, -0.14, 0.36, 0.055, z + 0.001, K.matte(K.RED)); rect(k, -0.13, -0.1, 0.085, 0.04, z + 0.002, K.matte(K.PAPER)); rect(k, -0.19, -0.13, 0.018, 0.13, z + 0.002, K.matte(K.INK)); rect(k, 0.19, -0.15, 0.018, 0.09, z + 0.002, K.matte(K.INK))
	line(k, "MAKE SHORT", -0.26, 0.078, z + 0.001, K.INK); line(k, "CAREERS.", -0.34, 0.078, z + 0.001, K.RED)

static func _plate(k: MeshKit, w: float, h: float, ground: Color, edge: Color) -> void:
	k.box(Vector3(w, h, 0.012), Vector3(0, 0, 0.006), K.paint(edge), 0.004)
	rect(k, 0, 0, w - 0.035, h - 0.035, 0.0135, K.paint(ground))
	for x in [-0.5, 0.5]: DevKit.bolt(k, 0.007, Vector3(x * (w - 0.018), 0, 0.012), "steel")

static func sign_exit(k: MeshKit) -> void:
	_plate(k, 0.6, 0.22, Color(0.05, 0.38, 0.18), K.PAPER)
	line(k, "EXIT", 0, 0.14, 0.015, K.PAPER, -0.09)
	rect(k, 0.12, 0, 0.09, 0.035, 0.0155, K.matte(K.PAPER)); tri(k, Vector2(0.15, 0.065), Vector2(0.15, -0.065), Vector2(0.23, 0.0), 0.0158, K.matte(K.PAPER))

static func sign_hatch(k: MeshKit) -> void:
	_plate(k, 0.6, 0.22, K.YELLOW, K.INK)
	for x in [-0.215, 0.215]:
		for i in 4: rect(k, x + (i - 1.5) * 0.026, 0, 0.013, 0.17, 0.0145 + 0.0001 * i, K.matte(K.INK), -28.0)
	line(k, "HATCH", 0, 0.13, 0.016, K.INK)

static func sign_o2(k: MeshKit) -> void:
	_plate(k, 0.55, 0.34, K.PAPER, Color(0.05, 0.38, 0.18))
	rect(k, 0, 0.055, 0.51, 0.16, 0.0145, K.matte(Color(0.05, 0.38, 0.18)))
	line(k, "O2 STORE", 0.055, 0.125, 0.0155, K.PAPER)
	line(k, "NO OIL  NO FLAME", -0.085, 0.065, 0.015, K.INK)

static func sign_nosmoking(k: MeshKit) -> void:
	_plate(k, 0.4, 0.48, K.PAPER, K.INK)
	disc(k, 0, 0.055, 0.14, 0.0145, K.matte(K.RED), 36); disc(k, 0, 0.055, 0.108, 0.0155, K.matte(K.PAPER), 36)
	rect(k, -0.015, 0.045, 0.12, 0.028, 0.0164, K.matte(K.INK)); rect(k, 0.062, 0.045, 0.028, 0.028, 0.0167, K.matte(K.ORANGE))
	for i in 2:
		rect(k, 0.062 - i * 0.022, 0.082 + i * 0.025, 0.034, 0.008, 0.0168, K.matte(K.INK), 70.0 - i * 40.0)
	rect(k, 0, 0.055, 0.25, 0.032, 0.0178, K.matte(K.RED), -45.0)
	line(k, "NO SMOKING", -0.14, 0.062, 0.015, K.INK)
