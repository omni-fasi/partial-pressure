extends "res://tools/make_icons.gd"
## Pictures of the ready-made rooms for the build menu, cut open: assets/icons/set_<id>.png.   GD_TIMEOUT=170 tools/gd shot tests/shot_set_icons.gd
func run() -> void:
	_studio()
	for id in Sets.NAMES:
		var img := await _shoot("panel", id); T.check(img != null, "%s has a picture" % id)
		if img: img.save_png(ProjectSettings.globalize_path(OUT + "set_%s.png" % id))
func _panel(id: String) -> Node3D:
	var art: GDScript = load("res://build/panel_art.gd"); var root := Node3D.new(); var p := Sets.plan(id); var gone := {}      # what is fixed to the side that is cut away
	for e: Array in p.parts: if e[0] == "device" and (e[3] as Transform3D).basis.z.x < -0.5 and e[1] != "tank": gone[e[1]] = true
	for e: Array in p.parts:
		if e[0] == "device" and gone.has(e[1]) or e[0] == "line" and (gone.has(e[3]) or gone.has(e[5])): continue
		if e[0] == "device": var v := Visuals.create(e[2]); v.transform = e[3]; root.add_child(v)
		elif e[0] == "panel":
			var k: Vector4i = e[1]
			if k.w == 1 and k.y >= 0 or k.w == 2 and k.z >= 0 or k.w == 0 and k.x >= 0: continue      # no roof, no front, no near side
			var m := MeshInstance3D.new(); m.mesh = art.mesh("hull/in/%s/0" % ("floor" if k.w == 1 else "wall")); m.transform = StructureView.face_xf(k); root.add_child(m)
		elif e[0] == "line":
			var l := Line.new(); l.type = e[1]; l.tier = e[2]; l.setup(e[8]); var m := MeshInstance3D.new(); m.mesh = load("res://build/line_art.gd").mesh(l, Structure.new()); root.add_child(m)
	return root
