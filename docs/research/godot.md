# Godot 4.7.2 cheat sheet (Partial Pressure)
Legend: [V] = ran on this machine (godot 4.7.2.stable.arch_linux, RTX 3050 Laptop, Vulkan 1.4, scratch project /tmp/.../godot-research); [D] = from official docs/release notes; [U] = unverified, test before trusting.
Docs: use https://docs.godotengine.org/en/4.7/ . "stable" now points at 4.8 (a 4.8 shadowing-error change exists; NOT in 4.7).

## 1. Version deltas 4.4 -> 4.7 that hit GDScript projects
### 4.4 [D]
- Typed dictionaries: `var d: Dictionary[String, int] = {}` [V]. Nested typed collections (Array[Array[int]]) not supported [U].
- `.uid` files next to every .gd/.gdshader/.gdshaderinc [V]: commit them, never hand-delete; moving files outside editor breaks uid refs less than before but keep the .uid with the file. `@export_file` stores `uid://` now; 4.5 added `@export_file_path` for raw res://.
- Jolt integrated as option (`physics/3d/physics_engine`), 3D physics interpolation added, `FileAccess.store_*` return bool, CSG uses Manifold (non-manifold meshes unsupported), `Curve` min/max enforced.
- Shader: `get_default_texture_parameter` type is `Texture`.
### 4.5 [D]
- `@abstract` class and func annotations: `@abstract class Base:` / `@abstract func f() -> int` (the keyword form `abstract class` is a parse error [V]).
- Variadic: `func sum(...args: Array) -> int` [V] (rest param must be last).
- Stencil buffer: BaseMaterial3D `stencil_mode` + shader `stencil_mode` render modes (outlines, x-ray) [D, API names U].
- Shader baker (export option; precompiles shaders; big load-time win), SMAA 1x, specular occlusion option.
- Removed from GDScript: `RenderingServer.instance_set_interpolated`, `instance_reset_physics_interpolation`; `Node.get_rpc_config` -> `get_node_rpc_config`.
- `Resource.duplicate(true)` now only duplicates internal resources; use `duplicate_deep(Resource.DEEP_DUPLICATE_ALL)` for old behaviour.
- TileMapLayer physics chunking on by default. Navigation regions update async by default.
### 4.6 [D]
- Jolt is default ONLY for NEW projects (writes `physics/3d/physics_engine="Jolt Physics"`). In our scratch project with no setting, the value read back as "DEFAULT" [V]: ALWAYS set it explicitly in project.godot:
```
[physics]
3d/physics_engine="Jolt Physics"
common/physics_ticks_per_second=60
```
- .tscn: `load_steps` no longer written; unique node IDs saved. Run Project > Tools > Upgrade Project Files once to avoid VCS noise.
- Glow default blend now Screen (much brighter), intensity 0.8->0.3, new level defaults. **Volumetric fog blends more physically and looks brighter: lower density/energy** (matters for us).
- `MeshInstance3D.skeleton` default `""` not `".."`. `FileAccess.get_as_text(skip_cr)` removed. AnimationPlayer anim names are StringName now. `StreamPeerTCP`/`TCPServer` methods moved to base classes (still callable).
- New Windows default D3D12 (irrelevant on Linux). IK nodes, LibGodot, Modern editor theme.
### 4.7 [D]
- **GDScript: overriding a method with a typed return now REQUIRES an explicit `return`** (e.g. `return null`). Setting an element of a packed array no longer calls the property setter for the whole array.
- `Object.is_class(StringName)`. Input: mouse/keyboard `device` ids are `InputEvent.DEVICE_ID_MOUSE/KEYBOARD` (not 0).
- Jolt: `WorldBoundaryShape3D` plane.d sign flipped vs 4.6; `SoftBody3D` mass = 1 kg total, stiffness semantics changed; `Area3D` now reports SoftBody3D overlaps. `AudioStreamPlayer.area_mask` default now 0 (disabled).
- `LinearToSRGB` visual-shader node no longer clamps; CanvasItem lines lose AA feather (thinner). `RichTextLabel.add_image` width_in_percent -> width_unit.
- New: `Tween.tween_await()`, `AreaLight3D`, `DrawableTexture2D`, nearest-neighbour 3D viewport scaling, 3D particles scalable/rotatable, per-platform export-template downloader, per-pass environment UBO (perf).
- New-project defaults: stretch mode canvas_items, aspect expand.

## 2. Underwater rendering at 1080p60 / 4 GB
### 2.1 Environment (camera submerged) [U values; property names D]
```gdscript
var env := Environment.new()
env.background_mode = Environment.BG_COLOR
env.background_color = Color(0.01, 0.07, 0.10)
env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
env.ambient_light_color = Color(0.05, 0.16, 0.22); env.ambient_light_energy = 0.8
env.fog_enabled = true; env.fog_light_color = Color(0.02, 0.18, 0.26)
env.fog_density = 0.03            # exp fog; ~0.02-0.06 for coastal water
env.fog_sky_affect = 1.0
env.volumetric_fog_enabled = true # only if budget allows (see 5)
env.volumetric_fog_density = 0.01 # 4.6+: brighter blend, start LOW
env.volumetric_fog_albedo = Color(0.1, 0.35, 0.45)
env.volumetric_fog_length = 48.0  # metres covered by froxel depth
env.volumetric_fog_detail_spread = 2.0
env.volumetric_fog_temporal_reprojection_enabled = true
env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
env.glow_enabled = true; env.glow_intensity = 0.3  # 4.6 default look
$WorldEnvironment.environment = env
```
- Froxel grid: project settings `rendering/environment/volumetric_fog/volume_size` (default 64) and `volume_depth` (64) are the cost knobs [U names]. Keep 64/64 or lower; use `FogVolume` (+`FogMaterial`) boxes for local murk (flooded room, vents) instead of raising global density.
- Switch Environment at the waterline: if `camera.global_position.y < water_y` use underwater env else air env (set `Camera3D.environment` per-camera override).
- God rays: volumetric fog + a DirectionalLight3D with `light_volumetric_fog_energy` (default 1) and shadows on; cheap fallback is additive cone/quad meshes with scrolling noise (no shadows).
### 2.2 Full-screen absorption quad  [V: compiled and rendered on the RTX, no errors; near floor stayed bright, far fogged to scatter colour]
Scene: `MeshInstance3D` child of the Camera3D (guaranteed not culled), `QuadMesh.size = Vector2(2,2)`, `flip_faces = true`, `extra_cull_margin = 16384`, `material_override = ShaderMaterial`.
```glsl
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, cull_disabled;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 absorb = vec3(0.45, 0.12, 0.05);   // 1/m per channel, red dies first
uniform vec3 scatter_col : source_color = vec3(0.02, 0.18, 0.25);
uniform float scatter_density = 0.06;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); } // reversed-Z: near plane is z=1 (4.3+)
void fragment() {
	float d = texture(depth_tex, SCREEN_UV).x;           // 1=near, 0=far (reversed-Z)
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);           // Vulkan: use d directly, NOT d*2-1
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	v.xyz /= v.w;                                        // view space position
	float dist = min(length(v.xyz), 200.0);              // sky (d=0) -> huge -> clamp
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	vec3 trans = exp(-absorb * dist);                    // Beer-Lambert
	float sc = 1.0 - exp(-scatter_density * dist);
	ALBEDO = col * trans + scatter_col * sc;
}
```
- Linear depth is `-v.z`; world pos is `(INV_VIEW_MATRIX * v).xyz`. Old `POSITION = vec4(VERTEX, 1.0)` is wrong on 4.3+ [D]. Compatibility renderer uses a different NDC formula (we are Forward+ only).
- Using screen_tex + depth_tex forces extra copies each frame (~0.3-0.8 ms at 1080p on this class of GPU [U]). Disable the quad when not submerged. Do not enable `fog_enabled` AND this quad at full strength; pick one as the base fog and tune the other as accent.
- Transparent objects do not write depth: the quad will not absorb behind them correctly (particles, glass). Accept or give glass `depth_draw_always` [U].
### 2.3 Caustics in world space (add inside the quad fragment before the absorb line) [U: not compiled]
```glsl
uniform sampler2D caustic_tex : repeat_enable, filter_linear_mipmap; // tileable noise/voronoi, CC0 or generated
uniform float caustic_scale = 0.15; uniform float caustic_depth_fade = 0.08; uniform float water_y = 0.0;
// ...
vec3 wp = (INV_VIEW_MATRIX * v).xyz;
vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));       // face normal; faceted but free
float up = clamp(n.y, 0.0, 1.0);                     // only surfaces facing the surface light
vec2 uv = wp.xz * caustic_scale;
float c = min(texture(caustic_tex, uv + vec2(TIME*0.03, 0.0)).r,
              texture(caustic_tex, uv*1.3 - vec2(0.0, TIME*0.04)).r);
c = pow(c, 3.0) * up * exp(-caustic_depth_fade * max(water_y - wp.y, 0.0));
col += vec3(0.5, 0.9, 1.0) * c * sun_visibility;     // sky pixels (d==0): skip
```
- Alternative: a SpotLight/DirectionalLight3D with `light_projector` texture (pre-baked animated flipbook) is zero-shader but casts only from that light [U].
### 2.4 Marine snow [U]
`GPUParticles3D`: `amount=1500`, `lifetime=12`, `local_coords=false`, `visibility_aabb` ~ 40 m box (else culled), follow the camera by parenting. `ParticleProcessMaterial`: `emission_shape=EMISSION_SHAPE_BOX`, `emission_box_extents=(15,10,15)`, `gravity=(0,-0.03,0)`, `turbulence_enabled=true`, `turbulence_noise_strength=0.3`. Draw pass: `QuadMesh 0.02` with StandardMaterial3D `shading_mode=UNSHADED`, `billboard_mode=BILLBOARD_ENABLED`, `transparency=ALPHA`, `albedo_color alpha ~0.5`, `no_depth_test=false`. Cost is negligible; overdraw is the risk.
### 2.5 Water surface seen from below / flooding room [U shader, standard technique]
```glsl
shader_type spatial; render_mode cull_disabled, specular_schlick_ggx, depth_draw_opaque;
uniform vec4 deep : source_color = vec4(0.02,0.2,0.3,0.7);
uniform sampler2D depth_tex : hint_depth_texture;
void fragment() {
	vec3 V = normalize(VIEW); vec3 N = normalize(NORMAL); // NORMAL faces viewer in cull_disabled? verify
	bool below = !FRONT_FACING;                           // plane normal +Y, camera under => back face
	float f = pow(1.0 - clamp(dot(V, N), 0.0, 1.0), 4.0); // fresnel
	// from below: past critical angle (~48.6 deg) = total internal reflection -> mirror-like bright "window" (Snell's window)
	ALBEDO = deep.rgb; ALPHA = below ? mix(0.35, 0.95, smoothstep(0.35, 0.65, f)) : deep.a;
	ROUGHNESS = 0.05; METALLIC = 0.0;
}
```
- Flooding room: one `MeshInstance3D` PlaneMesh (subdivided only if waves) sized to the room, raise `position.y` with a Tween/sim value; hide the global sub fog and apply a room-local `FogVolume` (box, `size.y` tied to water level) so air above stays clear. Camera below `water_y` AND inside the room's `Area3D` -> enable the absorption quad/underwater env. Floor decals/wet look via material uniform `wet_height`. Add `Area3D` buoyancy/swim state from the same `water_y`.

## 3. Procedural terrain [U unless noted]
- Chunk = 64x64 cells (65x65 verts), world cell 1-2 m; build off-thread, add on main thread. [HeightMapShape3D ran headless [V]].
```gdscript
func build_chunk(h: PackedFloat32Array, n: int, cell: float) -> ArrayMesh:   # h has n*n floats
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	v.resize(n*n); nr.resize(n*n); uv.resize(n*n)
	for z in n: for x in n:
		var i := z*n+x; v[i] = Vector3(x*cell, h[i], z*cell); uv[i] = Vector2(x, z)
		var hl := h[z*n+maxi(x-1,0)]; var hr := h[z*n+mini(x+1,n-1)]
		var hu := h[maxi(z-1,0)*n+x]; var hd := h[mini(z+1,n-1)*n+x]
		nr[i] = Vector3(hl-hr, 2.0*cell, hu-hd).normalized()   # use neighbour-chunk samples at edges to avoid seams
	for z in n-1: for x in n-1:
		var a := z*n+x; var b := a+1; var c := a+n; var d := c+1
		idx.append_array([a, b, c, b, d, c])                    # Godot front face = CLOCKWISE seen from front: verify top faces up
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v; arr[Mesh.ARRAY_NORMAL]=nr; arr[Mesh.ARRAY_TEX_UV]=uv; arr[Mesh.ARRAY_INDEX]=idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
```
- Collider: `HeightMapShape3D` (`map_width`, `map_depth`, `map_data: PackedFloat32Array`), 1 unit per sample and centred on its node: place `CollisionShape3D` at chunk centre, `scale = Vector3(cell,1,cell)`. Only create colliders for chunks within ~64 m of the player/sub; free beyond. Jolt wants a square map (believed; keep n x n) [U]. For overhangs/caves use a `ConcavePolygonShape3D` from the mesh (static only, slower to build).
- Seams: share edge rows between chunks, compute normals using neighbour heights. Skirts avoid cracks across LODs. LOD: 65 verts near, 33/17 far with `visibility_range_begin/end` (+ fade) on MeshInstance3D.
- Triplanar (use built-ins, cheap, mobile-class safe):
```glsl
shader_type spatial;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile = 0.2; uniform float sharp = 4.0;
varying vec3 wpos; varying vec3 wnrm;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; wnrm = normalize((MODEL_MATRIX * vec4(NORMAL,0.0)).xyz); }
vec3 tri(sampler2D t, vec3 p, vec3 w){ return texture(t,p.zy).rgb*w.x + texture(t,p.xz).rgb*w.y + texture(t,p.xy).rgb*w.z; }
void fragment() {
	vec3 w = pow(abs(wnrm), vec3(sharp)); w /= (w.x+w.y+w.z);
	vec3 p = wpos * tile;
	float flat_ = smoothstep(0.6, 0.9, wnrm.y);
	ALBEDO = mix(tri(rock,p,w), tri(sand,p,w), flat_); ROUGHNESS = 0.9;
}
```

## 4. Walking inside a moving submarine
Known facts [D]: `CharacterBody3D` follows moving floors using the floor body's velocity at the contact point (`get_platform_velocity()`, valid after `move_and_slide()`); `platform_on_leave` default ADD_VELOCITY (0); `platform_floor_layers` default all; `platform_wall_layers` default 0 (walls do NOT carry/push you); `floor_snap_length` 0.1; `motion_mode` GROUNDED. Forum reports [D-secondary]: players slide/jitter on moving vehicles, character does not rotate with a rotating platform, `is_on_floor()` flicker at lips; Jolt + CharacterBody3D + (Animatable|Rigid)Body3D is the best-reported combo.
Pitfalls: (1) yaw of the sub is not applied to the player; (2) a physics-moved platform updated AFTER the player gives 1-tick lag/jitter; (3) interior colliders that are `StaticBody3D` children of a moved node are teleported, not swept -> no platform velocity; (4) sub tilts/pitch make "up" ambiguous; (5) camera interpolation vs physics rate.
### Most robust pattern (recommended) [U: design, not yet game-tested]
**Interior-local simulation**: the player lives in the sub's local frame, which is a fixed, non-moving physics world. Never let world physics move the interior.
```gdscript
# Submarine interior root sits at a fixed far-away origin (e.g. Vector3(0, 10000, 0)). All interior
# StaticBody3D/Area3D are children of it and never move. Player CharacterBody3D lives there in normal
# gravity (up = +Y), hull motion is shown as camera shake/lean + sound + gentle tilt of the *view*.
# The ocean exterior is rendered through windows by a second Camera3D/SubViewport (or a portal-ish
# trick) placed at sub_world_transform * (player_local_pos), so no physics coupling exists.
```
- Cost: window views need SubViewport (VRAM: 1 extra 1080p target ~ 8-16 MB; avoid per-window viewports, use 1 shared). Interior lighting independent of exterior.
Alternative if players must be physically on a moving hull (deck, airlock outside): sub = `AnimatableBody3D` (sync_to_physics true) driven in `_physics_process` BEFORE the player (`process_physics_priority` lower on sub); each tick apply the sub's delta to the player manually:
```gdscript
func _physics_process(dt: float) -> void:
	var d: Transform3D = sub.global_transform * sub_prev.affine_inverse()   # delta of last tick
	global_transform = d * global_transform                                  # carries pos AND yaw
	sub_prev = sub.global_transform
	velocity = input_dir_local * speed + Vector3(0, velocity.y - g*dt, 0)    # velocity relative to the sub
	move_and_slide()
```
and set `platform_on_leave = PLATFORM_ON_LEAVE_DO_NOTHING` and `floor_snap_length = 0.3` to avoid double-counting platform velocity (the built-in carry + your manual delta would double-move: choose ONE; the manual one is more predictable for rotating subs, then set `platform_floor_layers = 0`) [U].
Keep sub accelerations smooth (jerk-limit) or the player will slide.

## 5. Performance (RTX 3050 Mobile 4 GB, 7 GB RAM) [U targets]
- Budget: 16.6 ms frame; aim GPU <= 11 ms to keep headroom; CPU main thread <= 6 ms. Check `Performance.get_monitor(Performance.RENDER_TOTAL_DRAWCALLS_IN_FRAME)`, `RENDER_VIDEO_MEM_USED`, and `--print-fps`/Debugger monitors. Keep VRAM < ~3 GB (desktop compositor takes some).
- Draw calls: keep < ~2000/frame. Static dressing (rocks, kelp, coral, rivets) -> `MultiMeshInstance3D`; set `custom_aabb`, use `visible_instance_count`, per-instance data via `use_custom_data`, `multimesh_allocate_data(... use_indirect)` is new in 4.4. Set `visibility_range_end` and `GeometryInstance3D.lod_bias`. Generate meshes once and share Mesh/Material resources.
- Shadows: 1 DirectionalLight3D, `directional_shadow_mode = SHADOW_PARALLEL_2_SPLITS`, `directional_shadow_max_distance` 30-50, `rendering/lights_and_shadows/directional_shadow/size`=2048, positional shadow atlas 2048-4096 with <= 4 shadowed omni/spot lights at once; interior lights unshadowed except 1-2; underwater, sunlight dies within ~30 m so cap shadow distance there. SDFGI off (VRAM/time); use baked `LightmapGI` for sub interior or `VoxelGI` small [U]; SSAO/SSIL off or low; SSR off.
- Resolution scaling: `get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2` (or BILINEAR), `scaling_3d_scale = 0.77` as a dynamic quality knob; MSAA off, use TAA or SMAA (4.5) [U].
- Occlusion culling: `rendering/occlusion_culling/use_occlusion_culling=true` + baked `OccluderInstance3D` for sub hull/rooms/terrain big blocks; it does not occlude dynamic terrain chunks without manual occluders.
- Volumetric fog: the priciest effect here (est 1-2 ms [U]); use temporal reprojection; drop volume_size to 48/32 on low preset.
- Texture VRAM: compress (VRAM Compressed BPTC on desktop), mipmaps on, max 2K for hero textures. Procedural textures: generate at 512-1024.
- Simulation tick (oxygen, pressure, flooding graph): run at 10 Hz independent of frames. Threading rules: no SceneTree/Node/RenderingServer-object access off the main thread (RenderingServer calls are OK with thread-safe setting only [U]). Pattern:
```gdscript
var _task := -1
var _snap_mutex := Mutex.new(); var _snap: Dictionary = {}
func _kick() -> void:
	if _task != -1 and not WorkerThreadPool.is_task_completed(_task): return
	if _task != -1: WorkerThreadPool.wait_for_task_completion(_task)
	var input := _gather_input()                 # main thread copies plain data
	_task = WorkerThreadPool.add_task(func(): var r := Sim.step(input, 0.1); _snap_mutex.lock(); _snap = r; _snap_mutex.unlock())
func _process(_dt: float) -> void:               # main thread applies result
	_snap_mutex.lock(); var s := _snap; _snap = {}; _snap_mutex.unlock()
	if not s.is_empty(): _apply(s)
```
  Use `call_deferred`/`set_deferred` for tree changes from threads. Terrain chunk generation: `WorkerThreadPool.add_group_task` for height sampling, then add mesh/collider on main thread. Physics at 60 Hz; `Engine.physics_jitter_fix` default fine; consider physics interpolation (4.4+) `physics/common/physics_interpolation=true` for smooth camera [U].

## 6. CLI, tests, export
- [V] flags all behave as listed: `godot --headless --path DIR --script res://t.gd` (script `extends SceneTree`, call `quit()`); `godot --path DIR --import` (creates .godot/ cache + .uid); `--quit-after N` (frames/iterations); `--check-only -s file.gd` parse check; unknown args are silently ignored [D]. Pass your own args after `--`.
- Headless uses the dummy renderer: NO shader compile, NO viewport texture. For rendering/screenshots run windowed (Wayland here): [V]
```
timeout 40 godot --path DIR --rendering-driver vulkan   # main.gd awaits ~6 frames, then:
#   get_viewport().get_texture().get_image().save_png("res://shot.png"); get_tree().quit()
```
  Movie alternative: `--write-movie out.png --fixed-fps 30 --quit-after 120` (frames out_00000000.png...) [D]. Read pixels back with `Image.get_pixel` to assert (e.g. fog colour) [V]. Shader errors print at load time in the log; grep for "SHADER ERROR" [D].
- One Godot process at a time on this 7 GB machine; always `timeout`.
- Export: needs `export_presets.cfg` (create in editor once; preset name e.g. "Linux") and templates. `godot --headless --path DIR --export-release "Linux" build/game.x86_64` (target dir must exist; implies --import). `--export-pack` for pck only.
- Templates for 4.7.2: not installed here [V]. Location: `~/.local/share/godot/export_templates/4.7.2.stable/` containing `linux_release.x86_64`, `linux_debug.x86_64`, `version.txt` [D folder-name convention]. Source: https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz (HTTP 200 on HEAD, ~1.28 GB [V]); a .tpz is a zip: extract its `templates/` folder contents into that directory. Also Editor > Manage Export Templates (4.7 can fetch per-platform). The Arch `godot` package (4.7.2-2.1) has no templates [U]. Enable the shader baker in the preset [D]. Add `*.uid`-aware excludes: don't export `docs/`, screenshots.

## 7. Common LLM mistakes in Godot 4.x GDScript (wrong -> right)
1. `abstract class A` / `abstract func` -> `@abstract class A` / `@abstract func f()` [V].
2. `onready var n = $N`, `export var x` -> `@onready var n := $N as Node3D`, `@export var x: float = 1.0`.
3. `yield(x, "sig")` -> `await x.sig`; `connect("sig", self, "_fn")` -> `x.sig.connect(_fn)`; `emit_signal("s")` -> `s.emit()`.
4. `velocity = move_and_slide(velocity, Vector3.UP)` -> set `velocity` member, then `move_and_slide()` (no args; `up_direction` is a property).
5. Godot 3 names: `Spatial`, `KinematicBody`, `MeshInstance`, `translation`, `rand_range`, `OS.get_ticks_msec` -> `Node3D`, `CharacterBody3D`, `MeshInstance3D`, `position`, `randf_range`, `Time.get_ticks_msec()`. `set_shader_param` -> `set_shader_parameter`.
6. `var x := dict["k"]` / `var n := get_node("A")` fails ("cannot infer type" for Variant) -> `var x: int = dict["k"]`, `var n := get_node("A") as Node3D` (or `$A as Node3D`).
7. Untyped literal into typed collection: `var a: Array[Vector3] = [Vector3.ZERO]` ok; `var a: Array[int] = some_untyped_array` errors -> `a.assign(src)`. Typed dict is `Dictionary[String, int]`.
8. Mesh index/vertex arrays must be `Packed*Array` (PackedInt32Array indices), `arr.resize(Mesh.ARRAY_MAX)` first, and Godot front faces are CLOCKWISE; wrong winding = invisible terrain. Generate normals via `SurfaceTool.generate_normals()` if lazy.
9. `Tween.new()` -> `create_tween()`; `tween_property(node, "position:y", 2.0, 1.0)`; `tween.tween_callback(fn)`; kill old tween before restarting. 4.7 adds `tween_await`.
10. Raycast: `get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))` (not 4 positional args), only valid in `_physics_process`; result is `{}` when no hit -> check `.is_empty()`.
11. Shader: no `SCREEN_TEXTURE`/`DEPTH_TEXTURE` builtins -> `uniform sampler2D t : hint_screen_texture` / `hint_depth_texture`; depth is reversed-Z in 4.3+; `POSITION = vec4(VERTEX.xy,1.,1.)` for fullscreen quads [V]. Uniform hints: `source_color`, `hint_range(0,1)`, `repeat_enable`.
12. Using `$Node` / `get_node` in `_init` or on nodes not yet in the tree (null). Build children in `_ready` / after `add_child`; `look_at()` needs the node in tree; `global_position` set before add_child is ignored on some paths.
13. Free-ing: `node.free()` mid-iteration crashes; use `queue_free()`; check `is_instance_valid(n)`. Removed node still in group until freed.
14. Integer division truncates (`5/2 == 2`, warning INTEGER_DIVISION) -> `5.0/2` or `float(a)/b`. `%` on floats invalid -> `fposmod`/`fmod`.
15. `Input.get_axis`/`get_vector` for movement; `Input.is_action_just_pressed` only works in `_process`/`_physics_process`, not `_input` events (use `event.is_action_pressed`). Mouse look: `Input.mouse_mode = Input.MOUSE_MODE_CAPTURED`, use `event.relative` in `_unhandled_input`, never multiply by delta.
16. `MultiMesh`: set `transform_format` (and `use_colors`/`use_custom_data`) BEFORE `instance_count`; then `set_instance_transform(i, xf)`. Mesh must be assigned. Instance count change resets data.
17. Material property names: `albedo_color`, `shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED`, `transparency = BaseMaterial3D.TRANSPARENCY_ALPHA`, `cull_mode`, `emission_enabled` (+ `emission`, `emission_energy_multiplier`). Not `flags_unshaded`.
18. Lambdas capture locals by value (reassigning a captured int inside the lambda does not update outside); use an Array/Dictionary or member var.
19. `class_name` that equals an autoload name or a built-in class -> parse error; don't give autoload scripts a `class_name` identical to the autoload. Cyclic `preload` between scripts fails -> `load()` at runtime or use `class_name`.
20. `assert()` is stripped in release builds (side effects vanish); `print` spam kills perf in `_process`. `@tool` scripts run in editor.
21. 4.7: overriding a typed-return method without `return` errors; `GDScript` warnings-as-errors for UNUSED_*/SHADOWED_* configurable in project settings `debug/gdscript/warnings/*`; 4.8 turns member shadowing into an error, so avoid local vars named like members now.
22. Wrong property types in Environment/lights: `light_energy`, `shadow_enabled`, `omni_range`, `directional_shadow_mode`; `Light3D.light_volumetric_fog_energy`. `WorldEnvironment` must exist once per scene tree/viewport; `Camera3D.environment` overrides it.
23. Shapes: `ConcavePolygonShape3D` only for static bodies; `CharacterBody3D` capsule `radius*2 <= height`; scale on `CollisionShape3D` with Jolt should be uniform (non-uniform scale gives wrong/unsupported results) [U].
24. Physics code in `_process` (use `_physics_process`), `delta` for velocity integration yes but not for `move_and_slide` (it uses `velocity` as m/s itself; do not multiply by delta).
25. Threads: `Thread.new()` closures touching nodes -> crashes; use `WorkerThreadPool` + deferred apply; always `wait_to_finish()` threads before freeing.
