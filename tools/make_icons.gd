extends Node
## Photographs every item, machine, panel and line into assets/icons (128 px, transparent, same light and angle).
##   GD_TIMEOUT=170 tools/gd shot tools/make_icons.gd          everything, plus a contact sheet per kind in scratch
##   ICON_KIND=item ICON_IDS=flare,fins tools/gd shot ...      only some
const OUT := "res://assets/icons/"
const SCRATCH := "/tmp/claude-1000/s/906258323848/scratchpad/devb/"
const SHOOT := 512
const SIZE := 128
const FILL := 118                       ## longest side of the picture inside the tile
## Turn (degrees: yaw, pitch) for things that hide their best side.
const TURN := {"item": Vector2(-32, 34), "device": Vector2(-34, 20), "panel": Vector2(-30, 12), "line": Vector2(-32, 30)}
const SPECIAL := {"hatch": Vector2(-32, 42), "hatch_ti": Vector2(-32, 42), "moonpool": Vector2(-32, 38), "deck": Vector2(-32, 42), "ladder": Vector2(-32, 26)}
var T
var _vp: SubViewport
var _cam: Camera3D

func run() -> void:
	_studio()
	var only := OS.get_environment("ICON_KIND"); var ids := OS.get_environment("ICON_IDS")
	var all := {"item": Registry.items.keys(), "device": Registry.devices.keys(), "panel": Registry.panels.keys(), "line": Line.TIERS.keys()}
	for kind: String in all:
		if only != "" and only != kind: continue
		var list: Array = all[kind] if ids == "" else Array(ids.split(","))
		var cols := 9; var sheet := Image.create_empty(cols * 136, ceili(list.size() / float(cols)) * 136, false, Image.FORMAT_RGBA8); sheet.fill(Color("142425"))
		for i in list.size():
			var img := await _shoot(kind, list[i])
			T.check(img != null, "%s %s has a picture" % [kind, list[i]])
			if img == null: continue
			img.save_png(ProjectSettings.globalize_path(OUT + "%s_%s.png" % [kind, list[i]]))
			sheet.blend_rect(img, Rect2i(0, 0, SIZE, SIZE), Vector2i(i % cols, i / cols) * 136 + Vector2i(4, 4))
		DirAccess.make_dir_recursive_absolute(SCRATCH); sheet.save_png(SCRATCH + "icons_%s.png" % kind); print("SHEET ", SCRATCH, "icons_%s.png" % kind)

func _studio() -> void:
	_vp = SubViewport.new(); _vp.size = Vector2i(SHOOT, SHOOT); _vp.own_world_3d = true; _vp.transparent_bg = true; _vp.msaa_3d = Viewport.MSAA_4X; _vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(_vp)
	var sky_mat := ProceduralSkyMaterial.new(); sky_mat.sky_top_color = Color(0.85, 0.92, 1.0); sky_mat.sky_horizon_color = Color(0.50, 0.56, 0.60); sky_mat.ground_bottom_color = Color(0.10, 0.11, 0.12); sky_mat.ground_horizon_color = Color(0.34, 0.36, 0.38)
	var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR; e.sky = Sky.new(); e.sky.sky_material = sky_mat; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_sky_contribution = 1.0; e.ambient_light_energy = 0.62; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = e; _vp.add_child(we)
	_cam = Camera3D.new(); _cam.projection = Camera3D.PROJECTION_PERSPECTIVE; _cam.fov = 18.0; _vp.add_child(_cam)
	for l: Array in [[Vector3(-48, -38, 0), Color(1.0, 0.93, 0.82), 1.35], [Vector3(-20, 60, 0), Color(0.70, 0.85, 1.0), 0.55], [Vector3(-10, 165, 0), Color(1.0, 0.80, 0.55), 0.9]]:
		var d := DirectionalLight3D.new(); d.rotation_degrees = l[0]; d.light_color = l[1]; d.light_energy = l[2]; d.shadow_enabled = l[2] > 1.0; d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; d.directional_shadow_max_distance = 40.0; _vp.add_child(d)

func _shoot(kind: String, id: String) -> Image:
	var n := _model(kind, id)
	if n == null: return null
	_vp.add_child(n)
	for v in n.find_children("*", "Light3D", true, false): (v as Light3D).visible = false      # machines bring lamps; icons are lit by the studio
	for v in n.find_children("*", "GeometryInstance3D", true, false): (v as GeometryInstance3D).visibility_range_end = 0.0
	var b := _bounds(n)
	if b.size.length() < 0.001: n.queue_free(); return null
	var turn: Vector2 = SPECIAL.get(id, TURN[kind]); var c := b.get_center(); var r := b.size.length() * 0.5
	n.scale = Vector3.ONE / r; n.position = -c / r                                             # everything becomes a unit ball, so light and shadow match
	var dir := Basis(Vector3.UP, deg_to_rad(-turn.x)) * Basis(Vector3.RIGHT, deg_to_rad(-turn.y)) * Vector3.BACK
	_cam.position = dir * 1.02 / sin(deg_to_rad(9.0)); _cam.look_at(Vector3.ZERO); _cam.near = 0.5; _cam.far = 20.0
	if n is DeviceVisual: for i in 4: (n as DeviceVisual).refresh(0.2)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8); n.queue_free()
	var used := img.get_used_rect()
	if used.size.x < 4: return null
	img = img.get_region(used); var k := float(FILL) / maxi(used.size.x, used.size.y)
	img.fix_alpha_edges(); img.resize(maxi(1, roundi(used.size.x * k)), maxi(1, roundi(used.size.y * k)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8); out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(SIZE, SIZE) - img.get_size()) / 2)
	return out

func _model(kind: String, id: String) -> Node3D:
	match kind:
		"item": return Items3D.create(id)
		"device": return Visuals.create(id)
		"line": return _line(id)
	return _panel(id)

static func _bounds(n: Node3D) -> AABB:
	var b := AABB(); var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree(): continue
		var a: AABB = n.global_transform.affine_inverse() * m.global_transform * m.get_aabb(); b = a if first else b.merge(a); first = false
	return b

## Panels come from the hull builder's own library, assembled the way the player sees them.
func _panel(id: String) -> Node3D:
	var art: GDScript = load("res://build/panel_art.gd"); var root := Node3D.new(); var body := Node3D.new(); root.add_child(body)
	var floor_: bool = Registry.panel(id).get("orient", "any") == "floor"; var parts: Array = []
	match id:
		"moonpool", "frame", "deck": parts = [[id, Vector3.ZERO]]
		"ladder": parts = [["ladder", Vector3.ZERO]]
		"door", "door_ti": parts = [[id + "/in/wall/0", Vector3.ZERO], [art.leaf_id(id, -1), Vector3.ZERO], [art.leaf_id(id, 1), Vector3.ZERO]]
		"hatch", "hatch_ti": parts = [[id + "/in/floor/0", Vector3.ZERO], [art.lid_id(id), Vector3.ZERO]]
		"window", "window_ti": parts = [[id + "/in/wall/0", Vector3.ZERO], ["glass/%s/wall" % id, Vector3.ZERO]]
		_: parts = [[id + "/out/wall/%d" % (1 if id == "hull" else 0), Vector3.ZERO]]
	for p: Array in parts:
		var m := MeshInstance3D.new(); m.mesh = art.mesh(p[0]); m.position = p[1]; body.add_child(m)
	if floor_ or id in ["deck", "ladder"]: body.rotation_degrees.x = -90.0
	return root

func _line(type: String) -> Node3D:
	var k := MeshKit.new(); var pipe := type in ["gas", "water"]; var r: float = {"gas": 0.05, "water": 0.055, "power": 0.03, "data": 0.02}[type]
	var mat := Mats.tint("paint_white", DevKit.PORT_COLOR[type])
	var pts := PackedVector3Array([Vector3(-0.42, -0.2, 0.12), Vector3(0.1, -0.2, 0.12), Vector3(0.1, 0.24, 0.12), Vector3(0.1, 0.24, -0.4)])
	k.tube(pts, r, mat if pipe or type == "data" else Mats.get_mat("rubber"), 16, 0.12)
	if pipe:
		for e: Array in [[pts[0], Vector3.LEFT], [pts[3], Vector3.FORWARD]]: DevKit.port(k, type, e[0], e[1], 0.04)
		for y: float in [-0.02]: k.box(Vector3(0.16, 0.05, 0.03), Vector3(0.1, y, 0.06), "steel_dark", 0.005); k.pipe_ring(r + 0.012, r, 0.04, Vector3(0.1, y, 0.12), "steel", Vector3.ZERO, 20)
	else:
		if type == "power": k.tube(PackedVector3Array([pts[0] + Vector3(0.0, 0.065, 0), pts[1] + Vector3(-0.065, 0.065, 0), pts[2] + Vector3(-0.065, 0.065, 0), pts[3] + Vector3(-0.065, 0.065, 0)]), r, mat, 14, 0.12)
		for e: Array in [[pts[0], Vector3.LEFT], [pts[3], Vector3.FORWARD]]: DevKit.port(k, type, e[0], e[1], 0.05)
	var n := Node3D.new(); n.add_child(k.node())
	return n
