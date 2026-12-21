extends MachineVisual
## Nine glass panels hinged into a quilt that settles over uneven sand, held down by ballast blocks.
static var _cells: StandardMaterial3D

func build() -> void:
	DevKit.add(self, "solar_mat", _model); lamp(0.018, Vector3(0.10, 0.372, -0.985), Vector3(-90, 0, 0)); settle()

static func cell_mat() -> StandardMaterial3D:                # silicon wafers with silver fingers, 8 cm pitch
	if _cells == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for y in 64: for x in 64:
			var corner := absi(x - 32) + absi(y - 32) > 56; var c := Color(0.012, 0.028, 0.085).lerp(Color(0.03, 0.06, 0.15), 0.5 + 0.5 * sin(x * 0.21 + y * 0.13))
			if x % 63 == 0 or y % 63 == 0 or corner: c = Color(0.30, 0.33, 0.36)
			elif x == 21 or x == 42: c = Color(0.55, 0.58, 0.60)
			elif y % 5 == 0: c = c.lerp(Color(0.4, 0.45, 0.5), 0.28)
			img.set_pixel(x, y, c)
		img.generate_mipmaps(); _cells = StandardMaterial3D.new(); _cells.albedo_texture = ImageTexture.create_from_image(img); _cells.uv1_triplanar = true; _cells.uv1_scale = Vector3.ONE * 11.1; _cells.uv1_triplanar_sharpness = 8.0
		_cells.roughness = 0.10; _cells.metallic_specular = 0.8; _cells.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _cells

func _model(k: MeshKit) -> void:
	var tilt := [Vector3(4, 0, 5), Vector3(3, 0, -1), Vector3(5, 0, -5), Vector3(-1, 0, 5), Vector3(0, 0, 0), Vector3(1, 0, -6), Vector3(-5, 0, 4), Vector3(-3, 0, 1), Vector3(-4, 0, -4)]
	for i in 9:
		var c := Vector3((i % 3 - 1) * 0.76, 0.215 + (0.0 if i != 4 else 0.055) + 0.025 * (i % 2), (i / 3 - 1) * 0.72 + 0.10); var old := k.xf
		k.xf = Transform3D(Basis.from_euler(tilt[i] * (PI / 180.0)), c)
		k.box(Vector3(0.715, 0.030, 0.675), Vector3.ZERO, "steel_dark", 0.006); k.box(Vector3(0.655, 0.010, 0.615), Vector3(0, 0.017, 0), cell_mat(), 0.0)
		for s in [-1.0, 1.0]: k.box(Vector3(0.715, 0.022, 0.028), Vector3(0, 0.022, s * 0.3225), "paint_orange", 0.004); k.box(Vector3(0.028, 0.022, 0.62), Vector3(s * 0.3435, 0.022, 0), "paint_orange", 0.004)
		for sx in [-1.0, 1.0]: for sz in [-1.0, 1.0]: k.cyl(0.011, 0.008, Vector3(sx * 0.3435, 0.036, sz * 0.3225), "steel", Vector3.ZERO, 6, 0.0)
		k.xf = old
	for i in 3:                                               # braided hinges and links between the panels
		for s in [-1.0, 1.0]:
			for d in [-0.2, 0.2]:
				k.tube(PackedVector3Array([Vector3(s * 0.30, 0.225, (i - 1) * 0.72 + 0.10 + d), Vector3(s * 0.38, 0.262, (i - 1) * 0.72 + 0.10 + d), Vector3(s * 0.46, 0.225, (i - 1) * 0.72 + 0.10 + d)]), 0.013, "rubber", 6, 0.05)
				k.tube(PackedVector3Array([Vector3((i - 1) * 0.76 + d, 0.225, s * 0.28 + 0.10), Vector3((i - 1) * 0.76 + d, 0.262, s * 0.36 + 0.10), Vector3((i - 1) * 0.76 + d, 0.225, s * 0.44 + 0.10)]), 0.013, "rubber", 6, 0.05)
	for sx in [-1.0, 1.0]:                                    # legs and ballast
		for sz in [-0.86, 0.10, 1.04]:
			k.box(Vector3(0.22, 0.12, 0.20), Vector3(sx * 1.06, 0.06, sz), "concrete", 0.02); k.tube(PackedVector3Array([Vector3(sx * 1.06, 0.12, sz), Vector3(sx * 0.98, 0.21, sz)]), 0.014, "steel", 6, 0.0); k.ring(0.028, 0.008, Vector3(sx * 1.06, 0.14, sz + 0.05), "steel", Vector3(90, 0, 0), 12, 5)
		k.cyl(0.02, 0.17, Vector3(sx * 0.38, 0.085, 0.46), "steel_dark", Vector3.ZERO, 8, 0.0); k.cyl(0.02, 0.17, Vector3(sx * 0.38, 0.085, -0.26), "steel_dark", Vector3.ZERO, 8, 0.0)
	# junction housing at the back edge
	k.box(Vector3(0.44, 0.24, 0.18), Vector3(0, 0.245, -1.035), "paint_white", 0.02)
	k.box(Vector3(0.50, 0.12, 0.24), Vector3(0, 0.06, -1.035), "concrete", 0.02); DevKit.text(k, "LIGHT MAT", Vector3(-0.06, 0.365, -1.02), Vector3(-90, 0, 0), 0.05); DevKit.bolt_frame(k, Vector2(0.38, 0.13), 3, 2, Vector3(0, 0.365, -1.035), Vector3(-90, 0, 0), 0.008)
	for x in [-0.30, 0.30]: k.tube(PackedVector3Array([Vector3(x * 0.72, 0.26, -1.03), Vector3(x, 0.26, -1.03), Vector3(x * 1.4, 0.20, -0.90)]), 0.013, "rubber", 7, 0.05)
	DevKit.ports(k, def, 0.05)
