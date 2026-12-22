extends CompositorEffect
## The ray-traced reflection pass. Runs after the opaque pass and the sky (POST_SKY), before the sea haze and everything transparent.
##
## How it composites, and why (Godot 4.7, forward clustered):
##   The engine's own SSR is sampled inside the scene shader:  indirect = indirect * (1 - ssr.a) + ssr.rgb,  and the indirect
##   term is weighted by the split-sum environment BRDF (Fresnel with roughness). A compositor effect cannot reach inside that
##   shader. Asking the engine for a separate specular buffer would allow an exact swap, but it makes every material compile a
##   second set of pipelines at once: +400 MB of memory and a long stall (measured), so this pass works from the finished colour:
##     colour C = diffuse + direct + K * (E * (1 - a) + ssr)     K: environment BRDF, E: probe/sky light, a: SSR confidence
##     metal has no diffuse light:  K * E * (1 - a) = C - direct - K * ssr, direct recomputed here from the same lamps (GGX)
##     paint and plastic:  E is taken as the ambient light, K is a few per cent, so what is left over is small
##     colour += w * ((1 - a) * K * R - K * E * (1 - a))         R: ray-traced light, w: how sure the ray's answer is
##   Where SSR found the reflection it stays (screen space first), the ray tracer fills where it did not, the probes and the sky
##   keep what neither reaches (rough surfaces, rays that leave a room).
##   Ray hits that are on screen and not hidden take their light straight from this frame's colour buffer (exact lighting,
##   shadows, emission: an SSR-quality answer with exact geometry); hits off screen are shaded here.
const S := preload("res://render/rt/rt_shaders.gd")
const CTX := &"rt_reflections"
const PARAM_BYTES := 464
const LAMP_BYTES := 64
const FC := &"forward_clustered"

var scene: RefCounted                 ## rt_scene.gd: what the rays can hit
var mode := 1                         ## 0 off, 1 on
var debug := 0                        ## 1: show only the reflection
var glass_on := true
var rough_cut := 0.5                  ## no rays on rougher surfaces
var lum_clamp := 6.0                  ## brightest light one ray may bring (fireflies)
var replace := 1.0                    ## share of the engine's indirect specular that a ray-traced answer replaces

# what the system node hands over each frame (main thread, before rendering)
var w_ext := Vector3(0.08, 0.045, 0.04)
var w_tint := Vector3(0.01, 0.12, 0.2)
var w_kd := Vector3(0.076, 0.044, 0.030)
var w_down := Vector3(1.5, 1.4, 1.26)
var w_glow := Vector3(0.00035, 0.0013, 0.0019)
var sea_h := 0.0
var wet := 1.0
var indoors := 0.0
var room := Vector3(0.05, 0.05, 0.05)
var len_out := 40.0
var len_in := 9.0
var sun_dir := Vector3.UP
var sun_col := Vector3.ZERO
var lamp_data := PackedFloat32Array()  ## 16 floats per lamp
var lamp_count := 0
var ssr_on := false
var main_cam := Transform3D(Basis(), Vector3.INF)   ## the player's view: other cameras in the world (mirrors, monitors) get no rays

# results
var ready := false
var failed := false
var error := ""
var ms_gpu := 0.0
var launches := 0
var traced_frames := 0

var _rd: RenderingDevice
var _rt_shader: RID
var _pipeline: RID
var _sbt: RID
var _cs := {}                         ## name -> [shader, pipeline]
var _nearest: RID
var _linear: RID
var _ubo: RID
var _lamps: RID
var _lamp_cap := 0
var _black: RID
var _params := PackedFloat32Array()
var _bytes := PackedByteArray()
var _states := {}                     ## RenderSceneBuffers instance id -> per-view state
var _frame := 0
var _ts_names := PackedStringArray(["rt>", "rt trace", "rt rays", "rt temporal", "rt spatial", "rt<"])
var split := {}                       ## ms per part, for tests and tuning

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_SKY
	needs_motion_vectors = false          # asking for them makes the engine double every multimesh (CPU and GPU): flora alone is hundreds of MB
	needs_normal_roughness = true
	needs_separate_specular = false       # see above: it doubles every pipeline
	_params.resize(PARAM_BYTES / 4)

## Frees every GPU object of this pass and of the scene. Safe to call twice.
func release() -> void:
	if _rd == null: return
	if scene and scene.has_method("gpu_free"): scene.gpu_free(_rd)
	for e: Array in _cs.values():
		if e[1].is_valid(): _rd.free_rid(e[1])
		if e[0].is_valid(): _rd.free_rid(e[0])
	_cs.clear()
	for r: RID in [_pipeline, _rt_shader, _nearest, _linear, _ubo, _lamps, _black]:
		if r.is_valid(): _rd.free_rid(r)
	_pipeline = RID(); _rt_shader = RID(); _sbt = RID(); _nearest = RID(); _linear = RID(); _ubo = RID(); _lamps = RID(); _black = RID()
	ready = false

# ------------------------------------------------------------------------------------------------- set up (render thread)
func _compile(src: RDShaderSource, what: String) -> RDShaderSPIRV:
	var spirv := _rd.shader_compile_spirv_from_source(src, true)
	for st: int in [RenderingDevice.SHADER_STAGE_RAYGEN, RenderingDevice.SHADER_STAGE_MISS, RenderingDevice.SHADER_STAGE_CLOSEST_HIT, RenderingDevice.SHADER_STAGE_COMPUTE]:
		var e := spirv.get_stage_compile_error(st)
		if e != "": error = "%s: %s" % [what, e]; return null
	return spirv

func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null or not _rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE) or not _rd.has_feature(RenderingDevice.SUPPORTS_BUFFER_DEVICE_ADDRESS):
		failed = true; error = "no ray tracing pipeline"; return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_raygen = S.RAYGEN; src.source_miss = S.MISS; src.source_closest_hit = S.CLOSEST_HIT
	var spirv := _compile(src, "trace")
	if spirv == null: failed = true; return
	_rt_shader = _rd.shader_create_from_spirv(spirv, "rt_trace")
	if not _rt_shader.is_valid(): failed = true; error = "trace shader"; return
	var ps := RDPipelineShader.new(); ps.shader = _rt_shader
	var hg := RDHitGroup.new(); hg.closest_hit_shader = ps
	_pipeline = _rd.raytracing_pipeline_create([ps], [ps], [hg], 1)
	if not _pipeline.is_valid(): failed = true; error = "trace pipeline"; return
	_sbt = _rd.hit_sbt_create(_pipeline, 4)
	var rng := _rd.hit_sbt_range_alloc(_sbt, 1)
	if rng == 0 or _rd.hit_sbt_range_update(_sbt, rng, 0, PackedInt32Array([0])) != OK: failed = true; error = "hit table"; return
	scene.sbt_range = rng
	for e: Array in [["temporal", S.TEMPORAL], ["spatial", S.SPATIAL], ["composite", S.COMPOSITE], ["glass", S.GLASS]]:
		var cs := RDShaderSource.new(); cs.language = RenderingDevice.SHADER_LANGUAGE_GLSL; cs.source_compute = e[1]
		var sp := _compile(cs, e[0])
		if sp == null: failed = true; return
		var sh := _rd.shader_create_from_spirv(sp, "rt_" + e[0])
		var pl := _rd.compute_pipeline_create(sh)
		if not pl.is_valid(): failed = true; error = e[0] + " pipeline"; return
		_cs[e[0]] = [sh, pl]
	var ss := RDSamplerState.new()
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_nearest = _rd.sampler_create(ss)
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_linear = _rd.sampler_create(ss)
	_ubo = _rd.uniform_buffer_create(PARAM_BYTES)
	_lamp_cap = 16
	_lamps = _rd.storage_buffer_create(_lamp_cap * LAMP_BYTES)
	var tf := RDTextureFormat.new(); tf.width = 1; tf.height = 1; tf.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	tf.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	var zero := PackedByteArray(); zero.resize(8)
	_black = _rd.texture_create(tf, RDTextureView.new(), [zero])
	ready = true

# ------------------------------------------------------------------------------------------------- per frame
func _render_callback(type: int, data: RenderData) -> void:
	if type != EFFECT_CALLBACK_TYPE_POST_SKY or mode == 0 or failed or scene == null: return
	if not ready:
		_setup()
		if failed: return
	var rb := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var sd := data.get_render_scene_data() as RenderSceneDataRD
	if rb == null or sd == null or rb.get_view_count() != 1: return
	if rb.get_msaa_3d() != RenderingServer.VIEWPORT_MSAA_DISABLED: return        # the colour is resolved after us: SMAA, FXAA and TAA only
	var size := rb.get_internal_size()
	if size.x < 16 or size.y < 16: return
	var cx := sd.get_cam_transform()
	if main_cam.origin != Vector3.INF and (cx.origin.distance_to(main_cam.origin) > 0.75 or cx.basis.z.dot(main_cam.basis.z) < 0.9): return
	if not rb.has_texture(FC, &"normal_roughness"): return
	_frame += 1
	_read_timestamps()
	_rd.capture_timestamp(_ts_names[0])                     # the structure builds count too
	scene.gpu_sync(_rd, _frame)
	if scene.tlas_count <= 0 or not scene.tlas.is_valid(): return
	var st := _state(rb, size)
	var half: Vector2i = st.half
	var ssr := _ssr_texture(rb)
	var vel := rb.get_texture(&"render_buffers", &"velocity") if rb.has_texture(&"render_buffers", &"velocity") else RID()     # only with TAA or FSR 2
	if not vel.is_valid(): vel = _black
	_params[112] = 0.0 if vel == _black else 1.0
	_write_params(sd, size, half, st)
	_write_lamps()
	var color := rb.get_color_layer(0, false)
	var depth := rb.get_depth_layer(0, false)
	var normal := rb.get_texture(FC, &"normal_roughness")
	var t_metal := rb.get_texture(CTX, &"metal")

	var cur: int = st.parity; var prev := 1 - cur
	var t_trace := rb.get_texture(CTX, &"trace"); var t_aux := rb.get_texture(CTX, &"aux"); var t_glass := rb.get_texture(CTX, &"glass")
	var g_cur := rb.get_texture(CTX, StringName("guide%d" % cur)); var g_prev := rb.get_texture(CTX, StringName("guide%d" % prev))
	var h_cur := rb.get_texture(CTX, StringName("hist%d" % cur)); var h_prev := rb.get_texture(CTX, StringName("hist%d" % prev))
	var n_cur := rb.get_texture(CTX, StringName("count%d" % cur)); var n_prev := rb.get_texture(CTX, StringName("count%d" % prev))
	var t_filt := rb.get_texture(CTX, &"filt")

	var set0 := UniformSetCacheRD.get_cache(_rt_shader, 0, [
		_u_as(0, scene.tlas), _u_buf(1, _ubo, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER),
		_u_tex(2, depth, _nearest), _u_tex(3, normal, _nearest), _u_tex(4, color, _nearest), _u_img(5, t_metal),
		_u_img(6, t_trace), _u_img(7, t_aux), _u_img(8, g_cur), _u_img(9, t_glass),
		_u_buf(10, scene.records, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER), _u_buf(11, _lamps, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER)])
	_rd.capture_timestamp(_ts_names[1])
	var rl := _rd.raytracing_list_begin()
	_rd.raytracing_list_bind_raytracing_pipeline(rl, _pipeline)
	_rd.raytracing_list_bind_uniform_set(rl, set0, 0)
	_rd.raytracing_list_trace_rays(rl, 0, _sbt, half.x, half.y, 1)
	_rd.raytracing_list_end()
	launches = half.x * half.y
	_rd.capture_timestamp(_ts_names[2])

	var gx := ceili(half.x / 8.0); var gy := ceili(half.y / 8.0)
	_dispatch("temporal", [_u_tex(0, t_trace, _nearest), _u_buf(1, _ubo, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER), _u_tex(2, g_cur, _nearest),
		_u_tex(3, h_prev, _nearest), _u_tex(4, g_prev, _nearest), _u_tex(5, n_prev, _nearest), _u_tex(6, vel, _nearest),
		_u_img(7, h_cur), _u_img(8, n_cur)], gx, gy)
	_rd.capture_timestamp(_ts_names[3])
	_dispatch("spatial", [_u_tex(0, h_cur, _nearest), _u_buf(1, _ubo, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER), _u_tex(2, g_cur, _nearest),
		_u_tex(3, t_aux, _nearest), _u_img(4, t_filt)], gx, gy)
	_rd.capture_timestamp(_ts_names[4])
	_dispatch("composite", [_u_tex(0, t_filt, _nearest), _u_buf(1, _ubo, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER), _u_tex(2, g_cur, _nearest),
		_u_tex(3, t_aux, _nearest), _u_tex(4, depth, _nearest), _u_tex(5, normal, _nearest), _u_tex(6, t_metal, _nearest), _u_img(7, color),
		_u_tex(8, ssr, _linear), _u_buf(11, _lamps, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER)], ceili(size.x / 8.0), ceili(size.y / 8.0))
	_rd.capture_timestamp(_ts_names[5])
	st.parity = prev
	st.frames = int(st.frames) + 1
	st.traced = _frame
	traced_frames += 1

## The glass pass, called by rt_glass_effect.gd after the transparent pass of the same frame.
func render_glass(data: RenderData) -> void:
	if not ready or failed or mode == 0 or not glass_on or scene == null or scene.glass_count <= 0: return
	var rb := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if rb == null: return
	var st: Dictionary = _states.get(rb.get_instance_id(), {})
	if st.is_empty() or int(st.traced) != _frame or not rb.has_texture(CTX, &"glass"): return
	var size := rb.get_internal_size()
	_dispatch("glass", [_u_tex(0, rb.get_texture(CTX, &"glass"), _nearest), _u_buf(1, _ubo, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER),
		_u_img(7, rb.get_color_layer(0, false))], ceili(size.x / 8.0), ceili(size.y / 8.0))

func _dispatch(pass_name: String, uniforms: Array, gx: int, gy: int) -> void:
	var e: Array = _cs[pass_name]
	var set0 := UniformSetCacheRD.get_cache(e[0], 0, uniforms)
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, e[1])
	_rd.compute_list_bind_uniform_set(cl, set0, 0)
	_rd.compute_list_dispatch(cl, gx, gy, 1)
	_rd.compute_list_end()

## The engine's SSR result for this frame, when it ran: the composite keeps it where it is sure (screen space first).
func _ssr_texture(rb: RenderSceneBuffersRD) -> RID:
	_params[111] = 0.0
	if not ssr_on: return _black
	if rb.has_texture(&"rb_ssr", &"final"):
		_params[111] = 1.0
		return rb.get_texture(&"rb_ssr", &"final")
	if rb.has_texture(&"rb_ssr", &"ssr"):
		_params[111] = 2.0                                  # stored tone-mapped (full-size resolve): undone in the shader
		return rb.get_texture(&"rb_ssr", &"ssr")
	return _black

func _state(rb: RenderSceneBuffersRD, size: Vector2i) -> Dictionary:
	var id := rb.get_instance_id()
	var st: Dictionary = _states.get(id, {})
	if st.is_empty() or st.size != size or not rb.has_texture(CTX, &"trace"):
		rb.clear_context(CTX)
		var half := Vector2i((size.x + 1) / 2, (size.y + 1) / 2)
		var use := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		var f16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		for n: String in ["trace", "aux", "glass", "guide0", "guide1", "hist0", "hist1", "filt"]:
			rb.create_texture(CTX, StringName(n), f16, use, RenderingDevice.TEXTURE_SAMPLES_1, half, 1, 1, true, false)
		for n: String in ["count0", "count1"]:
			rb.create_texture(CTX, StringName(n), RenderingDevice.DATA_FORMAT_R16_SFLOAT, use, RenderingDevice.TEXTURE_SAMPLES_1, half, 1, 1, true, false)
		rb.create_texture(CTX, &"metal", RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, use, RenderingDevice.TEXTURE_SAMPLES_1, half, 1, 1, true, false)
		st = {"size": size, "half": half, "parity": 0, "frames": 0, "traced": -1, "prev": Projection.IDENTITY}
		_states[id] = st
	return st

# ------------------------------------------------------------------------------------------------- uniforms
func _write_params(sd: RenderSceneDataRD, size: Vector2i, half: Vector2i, st: Dictionary) -> void:
	var proj := _device_projection(sd.get_cam_projection())
	var cam := sd.get_cam_transform()
	var w2c := proj * Projection(cam.affine_inverse())
	_mat(0, proj.inverse()); _mat(16, Projection(cam)); _mat(32, w2c)
	_mat(48, st.prev if int(st.frames) > 0 else w2c)
	st.prev = w2c
	var p := _params
	_v4(64, cam.origin, float(_frame % 65536))
	p[68] = size.x; p[69] = size.y; p[70] = half.x; p[71] = half.y
	_v4(72, w_ext, wet); _v4(76, w_tint, indoors); _v4(80, w_kd, sea_h); _v4(84, w_down, len_out); _v4(88, w_glow, len_in)
	_v4(92, room, float(lamp_count)); _v4(96, sun_dir, 1.0 if sun_col.length_squared() > 1e-6 else 0.0); _v4(100, sun_col, 50.0)
	_v4(104, Vector3(rough_cut, lum_clamp, 0.08), 1.0 if glass_on and scene.glass_count > 0 else 0.0)
	p[108] = float(debug); p[109] = replace; p[110] = 1.0 if int(st.frames) > 0 and debug < 2 else 0.0
	_bytes = p.to_byte_array()
	_rd.buffer_update(_ubo, 0, PARAM_BYTES, _bytes)

## The projection as the depth buffer was written with: Vulkan clip space, y down, reversed z in 0..1 (near = 1), as the
## engine's own SSR builds it. The camera projection may come in OpenGL form or already corrected; both end up the same.
var proj_seen := Projection.IDENTITY
func _device_projection(cp: Projection) -> Projection:
	proj_seen = cp
	if cp.z.z < -0.5 or cp.is_orthogonal() and cp.z.z < 0.0:                # OpenGL form: z from -1 (near) to 1 (far)
		return Projection.create_depth_correction(true) * cp
	if cp.y.y > 0.0:                                                         # z done, y still up
		var flip := Projection.IDENTITY; flip.y.y = -1.0
		return flip * cp
	return cp

func _mat(at: int, m: Projection) -> void:
	for c in 4:
		var v: Vector4 = m[c]
		_params[at + c * 4] = v.x; _params[at + c * 4 + 1] = v.y; _params[at + c * 4 + 2] = v.z; _params[at + c * 4 + 3] = v.w

func _v4(at: int, v: Vector3, w: float) -> void:
	_params[at] = v.x; _params[at + 1] = v.y; _params[at + 2] = v.z; _params[at + 3] = w

func _write_lamps() -> void:
	if lamp_count <= 0: return
	if lamp_count > _lamp_cap:
		_rd.free_rid(_lamps); _lamp_cap = lamp_count; _lamps = _rd.storage_buffer_create(_lamp_cap * LAMP_BYTES)
	var b := lamp_data.to_byte_array()
	_rd.buffer_update(_lamps, 0, mini(b.size(), lamp_count * LAMP_BYTES), b)

func _u_tex(b: int, tex: RID, smp: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b; u.add_id(smp); u.add_id(tex); return u
func _u_img(b: int, tex: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = b; u.add_id(tex); return u
func _u_buf(b: int, buf: RID, type: int) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = type; u.binding = b; u.add_id(buf); return u
func _u_as(b: int, as_: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE; u.binding = b; u.add_id(as_); return u

## GPU time of the pass, from the engine's timestamp queries (they come back a few frames late).
func _read_timestamps() -> void:
	if _frame % 8 != 0: return
	var at := PackedFloat64Array(); at.resize(_ts_names.size()); at.fill(-1.0)
	for i in _rd.get_captured_timestamps_count():
		var k := _ts_names.find(_rd.get_captured_timestamp_name(i))
		if k >= 0: at[k] = float(_rd.get_captured_timestamp_gpu_time(i))
	var last := at.size() - 1
	if at[0] < 0.0 or at[last] <= at[0]: return
	var ms := (at[last] - at[0]) / 1e6                                       # ns
	ms_gpu = lerpf(ms_gpu, ms, 0.2) if ms_gpu > 0.0 else ms
	for k in range(1, at.size()): split[_ts_names[k]] = snappedf((at[k] - at[k - 1]) / 1e6, 0.01)
