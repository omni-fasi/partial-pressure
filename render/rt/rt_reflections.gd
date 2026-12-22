extends Node
## Hardware ray-traced reflections (system "rt"): a Vulkan ray tracing pipeline driven through RenderingDevice inside a
## CompositorEffect, hybrid with the screen. Glossy metal, wet paint and window glass reflect what is really around them; the
## rays fade in the murk the way the sea haze does. Off where the card or the renderer cannot do it, and then it does nothing.
##
## For other systems:
##   supported() -> bool        the card and renderer can trace rays and the pass started (false headless)
##   set_mode(mode: int)        0 off, 1 on (hybrid: engine SSR first, rays where it has no answer, probes and sky last)
##   stats() -> Dictionary      {ms_gpu, rays, blas, tlas_instances, vram_mb, on, error}
##   track(node) / untrack(node)  meshes outside the scene tree's usual places, or ones that should leave early
## Meshes enter by themselves when they join the tree (not under the player, fx, fauna, flora, env, ui, builder); set meta
## "rt_skip" on a node to keep it out, "rt_moving" on an ancestor that moves every frame (submarines are found by themselves).
## Parts: rt_effect.gd (GPU passes), rt_glass_effect.gd (glass after the transparent pass), rt_scene.gd (what rays hit),
## rt_shaders.gd (GLSL).

const Effect := preload("res://render/rt/rt_effect.gd")
const GlassEffect := preload("res://render/rt/rt_glass_effect.gd")
const RtScene := preload("res://render/rt/rt_scene.gd")
const EXCLUDE: Array[String] = ["player", "fx", "fauna", "flora", "env", "ui", "builder"]
const MAX_LAMPS := 8
const WATER_UNIFORMS := "shader_type spatial;\nuniform vec3 ext; uniform vec3 tint; uniform vec3 kd; uniform vec3 down; uniform vec3 deep_glow; uniform float sea_h;\nvoid fragment() {}\n"

var mode := 1

var _ok := false
var _effect: Effect
var _glass: GlassEffect
var _scene: RtScene
var _comp: Compositor
var _host: Object                           ## the WorldEnvironment or Camera3D that carries our compositor
var _lights: Array[Light3D] = []
var _water: ShaderMaterial
var _fed := false
var _lamp_t := 0.0
var _attach_t := 0.0
var _started := false

func _ready() -> void:
	process_priority = 150                  # after the player, the subs and the sea (100) moved things this frame
	_ok = _probe()
	if not _ok:
		set_process(false)
		return
	_scene = RtScene.new()
	_effect = Effect.new(); _effect.scene = _scene; _effect.mode = mode
	_glass = GlassEffect.new(); _glass.main = _effect
	_comp = Compositor.new()
	get_tree().node_added.connect(_on_added)
	get_tree().node_removed.connect(_on_removed)

## Can this machine run it at all? Never errors: headless, Compatibility, Mobile and cards without ray tracing say no.
static func _probe() -> bool:
	if DisplayServer.get_name() == "headless": return false
	if RenderingServer.get_current_rendering_method() != "forward_plus": return false
	if int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", 1)) == 2: return false     # scene data is shared with the render callback
	var rd := RenderingServer.get_rendering_device()
	return rd != null and rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE) and rd.has_feature(RenderingDevice.SUPPORTS_BUFFER_DEVICE_ADDRESS)

func start(_is_new: bool) -> void:
	if not _ok or _started: return
	_started = true
	for s: String in EXCLUDE:
		var n := Game.sys(s) if Game.world else null
		if n: _scene.excluded.append(n)
	_scene.terrain_root = Game.sys("terrain") if Game.world else null
	_scene.ground = _scene.terrain_root != null
	var top := get_parent() if get_parent() else get_tree().root
	for n: Node in top.find_children("*", "GeometryInstance3D", true, false): _scene.add(n)       # once: what was there before us
	for n: Node in top.find_children("*", "Light3D", true, false): _on_added(n)
	_attach()

func _exit_tree() -> void:
	if not _ok: return
	if get_tree().node_added.is_connected(_on_added): get_tree().node_added.disconnect(_on_added)
	if get_tree().node_removed.is_connected(_on_removed): get_tree().node_removed.disconnect(_on_removed)
	_detach()
	if _effect and _effect.ready: RenderingServer.call_on_render_thread(_effect.release)     # frees the GPU side, then the rest
	elif _scene: _scene.clear()

# ------------------------------------------------------------------------------------------------- API
func supported() -> bool: return _ok and _effect != null and not _effect.failed

func set_mode(m: int) -> void:
	mode = clampi(m, 0, 1)
	if _effect: _effect.mode = mode
	if _ok and _started:
		if mode == 1: _attach()
		else: _detach()

func stats() -> Dictionary:
	if not _ok or _effect == null:
		return {"ms_gpu": 0.0, "rays": 0, "blas": 0, "tlas_instances": 0, "vram_mb": 0.0, "on": false, "error": ""}
	return {"ms_gpu": _effect.ms_gpu, "rays": _effect.launches if mode == 1 else 0, "blas": _scene.blas_count,
		"tlas_instances": _scene.tlas_count, "vram_mb": _scene.vram_mb(), "on": mode == 1 and _effect.ready, "error": _effect.error,
		"frames": _effect.traced_frames, "readbacks": _scene.readbacks, "read_ms": _scene.read_ms, "cpu_ms": _scene.cpu_ms, "cpu_max": _scene.cpu_max, "sync_max": _scene.sync_max, "wait_max": _scene.wait_max, "split": _effect.split, "scene": _scene.counts()}

## Adds a node (and the meshes under it) to what the rays can hit.
func track(node: Node) -> void:
	if not _ok or node == null: return
	_scene.add(node)
	for n: Node in node.find_children("*", "GeometryInstance3D", true, false): _scene.add(n)

func untrack(node: Node) -> void:
	if not _ok or node == null: return
	_scene.remove(node)
	for n: Node in node.find_children("*", "GeometryInstance3D", true, false): _scene.remove(n)

## Tuning for the settings page and the tests: debug 1 shows the reflection alone.
func set_option(key: String, value: Variant) -> void:
	if _effect and key in ["debug", "glass_on", "rough_cut", "lum_clamp", "replace"]: _effect.set(key, value)
	if _scene and key in ["budget_mb", "reach"]: _scene.set(key, value)

# ------------------------------------------------------------------------------------------------- tree
func _on_added(n: Node) -> void:
	if n is GeometryInstance3D: _scene.add(n)
	elif (n is SpotLight3D or n is OmniLight3D) and not _lights.has(n): _lights.append(n as Light3D)

func _on_removed(n: Node) -> void:
	if n is GeometryInstance3D: _scene.remove(n)
	elif n is Light3D: _lights.erase(n)

## A camera's compositor hides the WorldEnvironment's, so ours joins the camera's when it has one, else the WorldEnvironment's,
## else a new one on the camera. Our two effects are appended to what is there and put back if someone replaces the list.
func _attach() -> void:
	if mode == 0: return
	var cam := get_viewport().get_camera_3d()
	var host: Object = null
	if cam and cam.compositor: host = cam
	if host == null:
		var env := Game.env if Game.env and is_instance_valid(Game.env) else null
		var we: Array = env.find_children("*", "WorldEnvironment", false, false) if env else []
		if we.is_empty() and env == null: we = get_tree().root.find_children("*", "WorldEnvironment", true, false)
		if not we.is_empty(): host = we[0]
	if host == null: host = cam
	if host == null: return
	if host != _host: _detach()
	_host = host
	var c: Compositor = host.get("compositor")
	if c == null: c = _comp; host.set("compositor", c)
	var list: Array[CompositorEffect] = c.compositor_effects
	if not list.has(_effect) or not list.has(_glass):
		list.erase(_effect); list.erase(_glass)
		list.append(_effect); list.append(_glass)
		c.compositor_effects = list

func _detach() -> void:
	if _host == null or not is_instance_valid(_host): _host = null; return
	var c: Compositor = _host.get("compositor")
	if c:
		var list: Array[CompositorEffect] = c.compositor_effects
		if list.has(_effect) or list.has(_glass):
			list.erase(_effect); list.erase(_glass); c.compositor_effects = list
		if c == _comp and list.is_empty(): _host.set("compositor", null)
	_host = null

# ------------------------------------------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if not _started: return
	if mode == 0: _scene.admit(); return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	_attach_t -= dt
	if _attach_t <= 0.0: _attach_t = 1.0; _attach()
	var at := cam.global_position
	_effect.main_cam = cam.get_camera_transform()
	_scene.update(at, dt)
	_water_state(at)
	_lamp_t -= dt
	if _lamp_t <= 0.0: _lamp_t = 0.1; _pick_lamps(at)

## The sea's numbers, through env.feed() (the same uniforms the sea pass gets), and the room's light.
func _water_state(at: Vector3) -> void:
	var e := _effect
	var env := Game.env if Game.env and is_instance_valid(Game.env) else null
	if env == null:
		e.wet = 1.0 if at.y < 0.0 else 0.0; e.indoors = 0.0; e.sea_h = 0.0
		e.sun_col = Vector3.ZERO
		return
	if not _fed and env.has_method("feed"):
		_water = ShaderMaterial.new(); var sh := Shader.new(); sh.code = WATER_UNIFORMS; _water.shader = sh
		env.call("feed", _water); _fed = true
	if _water:
		e.w_ext = _vec(_water.get_shader_parameter("ext"), e.w_ext)
		e.w_tint = _vec(_water.get_shader_parameter("tint"), e.w_tint)
		e.w_kd = _vec(_water.get_shader_parameter("kd"), e.w_kd)
		e.w_down = _vec(_water.get_shader_parameter("down"), e.w_down)
		e.w_glow = _vec(_water.get_shader_parameter("deep_glow"), e.w_glow)
		var h: Variant = _water.get_shader_parameter("sea_h")
		if h is float: e.sea_h = h
	var uw: Variant = env.get("underwater"); e.wet = clampf(float(uw), 0.0, 1.0) if uw != null else (1.0 if at.y < e.sea_h else 0.0)
	var ind: Variant = env.get("indoors"); e.indoors = clampf(float(ind), 0.0, 1.0) if ind != null else 0.0
	var en: Variant = env.get("environment")
	if en is Environment:
		var amb := (en as Environment).ambient_light_color.srgb_to_linear() * (en as Environment).ambient_light_energy
		e.room = Vector3(amb.r, amb.g, amb.b)
		e.ssr_on = (en as Environment).ssr_enabled
	var sun: Variant = env.get("sun")
	if sun is DirectionalLight3D and (sun as DirectionalLight3D).is_visible_in_tree():
		var s := sun as DirectionalLight3D
		var c := s.light_color.srgb_to_linear() * s.light_energy
		e.sun_dir = s.global_basis.z.normalized(); e.sun_col = Vector3(c.r, c.g, c.b)
	else: e.sun_col = Vector3.ZERO

static func _vec(v: Variant, fallback: Vector3) -> Vector3: return v if v is Vector3 else fallback

## The few lamps that matter around the camera, nearest reach first: lit hits off screen use them, the composite takes
## their direct highlight out of the engine's specular before replacing the rest.
func _pick_lamps(at: Vector3) -> void:
	var best: Array = []
	var i := 0
	while i < _lights.size():
		var l := _lights[i]
		if not is_instance_valid(l): _lights.remove_at(i); continue
		i += 1
		if not l.is_visible_in_tree() or l.light_energy <= 0.0: continue
		var r := (l as SpotLight3D).spot_range if l is SpotLight3D else (l as OmniLight3D).omni_range
		var d := l.global_position.distance_to(at) - r
		if d > _scene.reach: continue
		best.append([d, l, r])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := mini(best.size(), MAX_LAMPS)
	var f := _effect.lamp_data
	f.resize(maxi(n, 1) * 16)
	for k in n:
		var l: Light3D = best[k][1]; var r: float = best[k][2]
		var c := l.light_color.srgb_to_linear() * l.light_energy
		var p := l.global_position; var o := k * 16
		f[o] = p.x; f[o + 1] = p.y; f[o + 2] = p.z; f[o + 3] = r
		f[o + 4] = c.r; f[o + 5] = c.g; f[o + 6] = c.b; f[o + 7] = l.light_specular * 2.0
		if l is SpotLight3D:
			var s := l as SpotLight3D; var dir := -s.global_basis.z.normalized()
			f[o + 8] = dir.x; f[o + 9] = dir.y; f[o + 10] = dir.z; f[o + 11] = cos(deg_to_rad(s.spot_angle))
			f[o + 12] = s.spot_attenuation; f[o + 13] = s.spot_angle_attenuation
		else:
			f[o + 8] = 0.0; f[o + 9] = -1.0; f[o + 10] = 0.0; f[o + 11] = -2.0
			f[o + 12] = (l as OmniLight3D).omni_attenuation; f[o + 13] = 1.0
		f[o + 14] = 0.0; f[o + 15] = 0.0
	_effect.lamp_data = f
	_effect.lamp_count = n
