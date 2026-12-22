class_name PlanarReflector
extends Node
## Planar reflection for flat water, with one global budget: one camera, one surface at a time (the nearest one in view within
## REACH m), on High and Ultra only. Everything else keeps its fallback (the room's reflection probe, the sky, analytic light).
## The camera always looks straight up and its near plane lies on the water, so nothing under the water gets into the picture and
## the picture maps 1:1 onto the surface rectangle (render/planar/planar.gdshaderinc does the lookup):
##   seen from above: the camera sits mirrored under the plane and draws what the water reflects, every frame, at about half the
##   size the water takes on screen;
##   seen from below: the camera sits just under the middle of the surface and draws the room above, the picture that fills
##   Snell's window; the room hardly changes, so it is drawn a few times a second.
## The planar camera skips the sea pass, the sun, water surfaces (CAMERA_ONLY), plants and creatures, smoke and the diver's hands.
##
## For others (a pool in the town or a cave):
##   PlanarReflector.attach(surface_node, plane_y, size, room := AABB())
##       surface_node: a Node3D whose own GeometryInstance3D and/or child GeometryInstance3Ds carry a ShaderMaterial that includes
##       res://render/planar/planar.gdshaderinc (for example build/water.gdshader on top, render/planar/water_under.gdshader below).
##       plane_y: world height of the water. size: the rectangle in metres along the node's own x and z, centred on the node.
##       room: the space above the water in the node's frame, y measured up from the plane (for parallax); a 2.5 m box if empty.
##       Call again whenever the water moves. Hide the node to drop it out of the running; freed nodes are forgotten by themselves.
##   PlanarReflector.detach(surface_node)
##   PlanarReflector.stats() -> {active: bool, mode: "mirror"|"window"|"", ms: float (GPU), size: Vector2i, surfaces: int}
##   PlanarReflector.force: -1 follow the graphics settings, 1 always allowed, 0 never (tests)

const REACH := 12.0                          ## m from the camera to the nearest edge of the water
const CAMERA_ONLY := 1 << 18                 ## art/reflection_probes.gd, world/sea_env.gd: the sea pass, sea surface, snow, sun, water
const HANDS := 2                             ## player/hands.gd LAYER
const SMOKE := 1 << 14                       ## world/terrain.gd SMOKE_LAYER
const MASK := 0xFFFFF & ~(Defs.R_LIFE | HANDS | CAMERA_ONLY | SMOKE)
const WINDOW_EVERY := 0.2                    ## s between two pictures of the room above, from below
const WINDOW_PX := {"high": 256, "ultra": 384}
const MIRROR_PX := {"high": 512, "ultra": 768}
const MIN_PX := 96
const SLOW := 0.5                            ## s between copies of the main environment's ambient light

class Surface:
	var node: Node3D
	var y := 0.0
	var size := Vector2.ONE
	var room := AABB()
	var geos: Array[GeometryInstance3D] = []
	var mats: Array[ShaderMaterial] = []

static var force := -1
static var _it: PlanarReflector
static var _surfaces := {}                   ## instance id -> Surface

var _vp: SubViewport
var _cam: Camera3D
var _env: Environment
var _active: Surface
var _mode := 0                               ## 0 none, 1 mirror, 2 window
var _window_t := 0.0
var _slow_t := 0.0
var _px := Vector2i.ZERO
var _dead: Array[int] = []

# ------------------------------------------------------------------------------------------------- for others
static func attach(surface_node: Node3D, plane_y: float, size: Vector2, room := AABB()) -> void:
	if surface_node == null: return
	var id := surface_node.get_instance_id()
	var s: Surface = _surfaces.get(id)
	if s == null:
		s = Surface.new(); s.node = surface_node; _surfaces[id] = s
	s.y = plane_y; s.size = Vector2(maxf(size.x, 0.05), maxf(size.y, 0.05))
	s.room = room if room.size.y > 0.01 else AABB(Vector3(-s.size.x * 0.5, 0.0, -s.size.y * 0.5), Vector3(s.size.x, 2.5, s.size.y))
	_ensure()

static func detach(surface_node: Node3D) -> void:
	if surface_node == null: return
	var id := surface_node.get_instance_id()
	if not _surfaces.has(id): return
	if _it and is_instance_valid(_it) and _it._active == _surfaces[id]: _it._release()
	_surfaces.erase(id)

static func stats() -> Dictionary:
	var on := _it != null and is_instance_valid(_it) and _it._active != null
	return {"active": on, "mode": ["", "mirror", "window"][_it._mode] if on else "", "size": _it._px if on else Vector2i.ZERO,
		"ms": RenderingServer.viewport_get_measured_render_time_gpu(_it._vp.get_viewport_rid()) if on else 0.0, "surfaces": _surfaces.size()}

## The node doing the work (made on the first attach), for tests.
static func instance() -> PlanarReflector: return _it if _it and is_instance_valid(_it) else null

static func _ensure() -> void:
	if _it != null and is_instance_valid(_it): return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	_it = PlanarReflector.new(); _it.name = "PlanarReflector"
	tree.root.add_child.call_deferred(_it)

# ------------------------------------------------------------------------------------------------- setup
func _ready() -> void:
	process_priority = 110                   # after the player, the subs and the sea moved the camera
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR; _env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; _env.tonemap_exposure = 1.0   # the picture stays linear light; the eye's camera tonemaps it
	_env.glow_enabled = false; _env.ssr_enabled = false; _env.ssao_enabled = false; _env.ssil_enabled = false
	_env.sdfgi_enabled = false; _env.fog_enabled = false; _env.volumetric_fog_enabled = false
	_vp = SubViewport.new(); _vp.name = "Planar"; _vp.size = Vector2i(MIN_PX, MIN_PX)
	_vp.use_hdr_2d = true                    # lamps reflect brighter than 1
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; _vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED; _vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; _vp.use_taa = false
	_vp.positional_shadow_atlas_size = 1024; _vp.mesh_lod_threshold = 4.0; _vp.gui_disable_input = true
	_vp.audio_listener_enable_3d = false; _vp.use_occlusion_culling = false
	_cam = Camera3D.new(); _cam.name = "Eye"; _cam.cull_mask = MASK; _cam.environment = _env
	_cam.projection = Camera3D.PROJECTION_FRUSTUM; _cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_vp.add_child(_cam); add_child(_vp)
	_cam.current = true
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)

func _exit_tree() -> void:
	if _it == self: _it = null

## Settings: High and Ultra only, and not with reflections switched off.
static func allowed() -> bool:
	if force >= 0: return force == 1
	var env: Node = Game.env if is_instance_valid(Game.env) else null
	var q: Variant = env.get("quality") if env else Settings.value("video/quality")
	if not (q is String and (q == "high" or q == "ultra")): return false
	var r: Variant = env.get("reflections") if env and env.get("reflections") is String else Settings.value("video/reflections")
	return not (r is String and r == "off")

static func _tier() -> String:
	var env: Node = Game.env if is_instance_valid(Game.env) else null
	var q: Variant = env.get("quality") if env else Settings.value("video/quality")
	return "ultra" if q is String and q == "ultra" else "high"

# ------------------------------------------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var pick: Surface = null
	if cam and allowed() and not _surfaces.is_empty():
		pick = _choose(cam)
	if pick == null:
		_release(); return
	if pick != _active:
		_release(); _take(pick)
	var mode := 1 if cam.global_position.y > pick.y + 0.004 else 2
	if mode != _mode: _mode = mode; _window_t = 0.0
	_slow_t -= dt
	if _slow_t <= 0.0: _slow_t = SLOW; _copy_light(pick)
	_place(pick, cam)
	if _mode == 1:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_window_t -= dt
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _window_t <= 0.0: _window_t = WINDOW_EVERY; _vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## The nearest surface in view within REACH. Upright surfaces only (a tilted submarine's water is not a mirror we can make).
func _choose(cam: Camera3D) -> Surface:
	var at := cam.global_position; var fwd := -cam.global_basis.z
	var vs := get_viewport().get_visible_rect().size
	var tan_d := tan(deg_to_rad(cam.fov) * 0.5) * sqrt(1.0 + pow(vs.x / maxf(vs.y, 1.0), 2.0))
	var best: Surface = null; var best_d := REACH
	_dead.clear()
	for id: int in _surfaces:
		var s: Surface = _surfaces[id]
		if not is_instance_valid(s.node): _dead.append(id); continue
		if not s.node.is_visible_in_tree(): continue
		var xf := s.node.global_transform
		if xf.basis.y.normalized().y < 0.995: continue
		var l := xf.affine_inverse() * at
		var dx := maxf(absf(l.x) - s.size.x * 0.5, 0.0); var dz := maxf(absf(l.z) - s.size.y * 0.5, 0.0); var dy := at.y - s.y
		var d := sqrt(dx * dx + dy * dy + dz * dz)
		if d >= best_d: continue
		var c := Vector3(xf.origin.x, s.y, xf.origin.z); var v := c - at; var dist := v.length(); var r := s.size.length() * 0.5
		if dist > r + 0.3 and v.dot(fwd) / dist < cos(minf(atan(tan_d) + asin(minf(r / dist, 1.0)), PI)): continue
		best = s; best_d = d
	for id in _dead: _surfaces.erase(id)
	return best

func _take(s: Surface) -> void:
	_active = s; _mode = 0
	s.geos.clear(); s.mats.clear()
	var list: Array[Node] = [s.node]
	list.append_array(s.node.get_children())
	for n in list:
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0:
				m = (g as MeshInstance3D).get_active_material(0)
			if m is ShaderMaterial:
				s.geos.append(g)
				if not s.mats.has(m): s.mats.append(m as ShaderMaterial)
	for g in s.geos: g.set_instance_shader_parameter("planar_on", 1.0)
	for m in s.mats: m.set_shader_parameter("planar_tex", _vp.get_texture())

func _release() -> void:
	if _active:
		for g in _active.geos:
			if is_instance_valid(g): g.set_instance_shader_parameter("planar_on", 0.0)
		for m in _active.mats: m.set_shader_parameter("planar_mode", 0)
	_active = null; _mode = 0
	if _vp: _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

## Where the planar camera goes and what its frustum covers; hands the same numbers to the materials.
func _place(s: Surface, cam: Camera3D) -> void:
	var xf := s.node.global_transform
	var ex := Vector3(xf.basis.x.x, 0.0, xf.basis.x.z).normalized()
	var ez := ex.cross(Vector3.UP)
	var c := Vector3(xf.origin.x, s.y, xf.origin.z)
	var half := s.size * 0.5
	var at := cam.global_position
	var eye := c - Vector3.UP * minf(half.x, half.y) * 0.32       # window: wide enough to see the walls (about 72 degrees)
	if _mode == 1: eye = Vector3(at.x, minf(2.0 * s.y - at.y, s.y - 0.04), at.z)
	var near := s.y - eye.y
	var reach := maxf(s.room.size.y, 2.5) + s.room.size.length() + 4.0
	_cam.global_transform = Transform3D(Basis(ex, ez, Vector3.DOWN), eye)
	_cam.set_frustum(half.y * 2.0, Vector2((c - eye).dot(ex), (c - eye).dot(ez)), near, near + reach)
	_resize(s, cam, half)
	for m in s.mats:
		m.set_shader_parameter("planar_mode", _mode)
		m.set_shader_parameter("planar_c", c); m.set_shader_parameter("planar_ex", ex); m.set_shader_parameter("planar_ez", ez)
		m.set_shader_parameter("planar_half", half); m.set_shader_parameter("planar_eye", eye)
		m.set_shader_parameter("planar_lo", s.room.position); m.set_shader_parameter("planar_hi", s.room.end)

## About half the size the water takes on screen; only changed when it is off by a quarter, so the texture is not made every frame.
func _resize(s: Surface, cam: Camera3D, half: Vector2) -> void:
	var tier := _tier(); var want: Vector2i
	if _mode == 2:
		var w: int = WINDOW_PX[tier]
		want = Vector2i(w, w)
	else:
		var vs := get_viewport().get_visible_rect().size
		var dist := maxf(cam.global_position.distance_to(s.node.global_position), 0.5)
		var px_per_m := vs.y / (2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5)) * 0.5
		var cap: int = MIRROR_PX[tier]
		var big := clampf(maxf(half.x, half.y) * 2.0 * px_per_m, MIN_PX, cap)
		var k := big / maxf(half.x, half.y)
		var wx := maxi(int(half.x * k) / 16 * 16, 32)
		want = Vector2i(wx, maxi(roundi(wx * half.y / half.x), 16))   # exactly the rectangle's shape: the frustum keeps the height
	if _px == Vector2i.ZERO or absf(float(want.x - _px.x)) > _px.x * 0.25 or absf(float(want.y - _px.y)) > _px.y * 0.25 or _mode == 2 and want != _px:
		_px = want; _vp.size = want

## Light the picture with what the eye's camera has: the same ambient, the same sky for reflections, the water's colour in windows.
func _copy_light(s: Surface) -> void:
	var env: Node = Game.env if is_instance_valid(Game.env) else null
	var main: Environment = env.get("environment") if env and env.get("environment") is Environment else null
	if main:
		_env.ambient_light_color = main.ambient_light_color; _env.ambient_light_energy = main.ambient_light_energy
		_env.sky = main.sky
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if main.sky else Environment.REFLECTION_SOURCE_DISABLED
	var day := 0.0
	if env and env.has_method("daylight"): day = float(env.call("daylight", Vector3(0.0, s.y, 0.0)))
	_env.background_color = Color(0.003, 0.018, 0.024) + Color(0.012, 0.10, 0.13) * day
