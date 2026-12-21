extends Node3D
## Light made by living things, beyond the animals themselves. Plankton that sparks where anything swims through it (the diver,
## a fish bolting, a hunter coming in the dark, a boat), a rare twinkle on its own, and now and then a light far off: a flash, a
## spinning ring, a chain of lamps drifting past. Only where daylight does not reach: the deep, or the shelf at night.
## All drawn on the GPU (sparks.gdshader, far_light.gdshader); this node feeds them a few numbers. Made and owned by world/fauna.gd.

## Plankton in two boxes that wrap round the camera: a dense one for sparks close by, a wide sparse one for wakes and twinkles further off.
const LAYERS: Array[Vector3] = [Vector3(7.0, 6000, 0.006), Vector3(22.0, 9000, 0.014)]    ## box size m, specks, share that twinkle by themselves
const STIRS := 12                              ## must match the arrays in sparks.gdshader
const OTHERS := 4                              ## animals and boats that stir the water, nearest first
const FARS := 3
const WRAP := 154.0                            ## both boxes fit a whole number of times: the drift can wrap without a jump
const QUAD: Array[int] = [0, 1, 2, 0, 2, 3]

var fauna: Node
var dark := 0.0                                ## 0 in daylight .. 1 where none reaches
var cost_usec := 0.0                           ## smoothed time one frame of this node takes
var _specks: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _far_mat: ShaderMaterial
var _far: Array[MeshInstance3D] = []
var _far_v: Array[Vector3] = []                ## drift of each far light, m/s
var _far_life := PackedFloat32Array()          ## seconds each far light lasts; 0 = not in use
var _far_age := PackedFloat32Array()
var _far_kind := PackedInt32Array()
var _far_seed := PackedFloat32Array()
var _drift := Vector3.ZERO
var _at := PackedVector4Array()
var _k := PackedVector4Array()
var _trail := PackedVector4Array()             ## where the diver was: xyz and how fast, newest first
var _trail_t := 0.0
var _next_far := 6.0
var _best_d := PackedFloat32Array()            ## the nearest movers this frame, nearest first
var _best: Array = []
var _fed := false
var _boats: Array = []                         ## submarine bodies, looked up now and then
var _boats_t := 0.0

func _ready() -> void:
	var shader: Shader = load("res://world/creatures/sparks.gdshader")
	for i in LAYERS.size():
		var l := LAYERS[i]; var m := ShaderMaterial.new(); m.shader = shader; m.set_shader_parameter("box", l.x); m.set_shader_parameter("own_share", l.z)
		var mi := MeshInstance3D.new(); mi.mesh = _speck_mesh(int(l.y), 77 + i); mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3.ONE * -l.x, Vector3.ONE * l.x * 2.0); mi.top_level = true; add_child(mi); _specks.append(mi); _mats.append(m)
	_far_mat = ShaderMaterial.new(); _far_mat.shader = load("res://world/creatures/far_light.gdshader")
	for i in FARS:
		var q := QuadMesh.new(); q.size = Vector2.ONE; var m := MeshInstance3D.new(); m.mesh = q; m.material_override = _far_mat; m.top_level = true
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 1.2, 1.2)); m.visible = false; add_child(m)
		_far.append(m); _far_v.append(Vector3.ZERO)
	_far_life.resize(FARS); _far_age.resize(FARS); _far_kind.resize(FARS); _far_seed.resize(FARS); _at.resize(STIRS); _k.resize(STIRS); _trail.resize(4)
	_best_d.resize(OTHERS); _best.resize(OTHERS)

static func _speck_mesh(count: int, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	v.resize(count * 4); uv.resize(count * 4); uv2.resize(count * 4); idx.resize(count * 6)
	var corner: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in count:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf()); var info := Vector2(rng.randf(), rng.randf())
		for j in 4: v[i * 4 + j] = at; uv[i * 4 + j] = corner[j]; uv2[i * 4 + j] = info
		for j in 6: idx[i * 6 + j] = i * 4 + QUAD[j]
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

## The water's numbers come from the sea (world/sea_env.gd): extinction, clock, lamps and which cells are rooms.
func _feed() -> void:
	var env := Game.env
	if _fed or env == null or not is_instance_valid(env) or not env.has_method("feed"): return
	for m in _mats: env.feed(m)
	env.feed(_far_mat); _fed = true

func _process(dt: float) -> void:
	if fauna == null or Game.state == Game.State.PAUSED: return
	var t0 := Time.get_ticks_usec(); _feed()
	var eye: Vector3 = fauna.eye; var env := Game.env
	var day: float = env.daylight(eye) if env and env.has_method("daylight") else clampf(exp(eye.y / 25.0) * Game.sun(), 0.0, 1.0)
	dark = move_toward(dark, clampf(1.0 - day * 30.0, 0.0, 1.0) if eye.y < 1.0 else 0.0, dt * 0.5)
	var on := dark > 0.01; _drift = (_drift + fauna.flow * dt).posmod(WRAP)
	for i in _specks.size():
		_specks[i].visible = on
		if on: _specks[i].global_position = eye; _mats[i].set_shader_parameter(&"cam", eye); _mats[i].set_shader_parameter(&"drift", _drift); _mats[i].set_shader_parameter(&"dark", dark)
	if on: _stir(dt, eye)
	_far_lights(dt, eye); cost_usec = lerpf(cost_usec, Time.get_ticks_usec() - t0, 0.03)

# ------------------------------------------------------------------------------------------------- what stirs the plankton
func _stir(dt: float, eye: Vector3) -> void:
	var n := 0; var d: Node3D = fauna.diver()
	_trail_t -= dt
	if _trail_t <= 0.0:
		_trail_t = 0.22
		for i in range(_trail.size() - 1, 0, -1): _trail[i] = _trail[i - 1]
		var v := 0.0; var at := Vector3.ZERO
		if d: at = d.global_position + Vector3.UP * 0.8; v = (d.velocity as Vector3).length() if "velocity" in d else 0.0
		_trail[0] = Vector4(at.x, at.y, at.z, v if d else -1.0)
	if d:                                                                          # the diver now, and where he was
		var v: float = (d.velocity as Vector3).length() if "velocity" in d else 0.0; var p := d.global_position + Vector3.UP * 0.8
		n = _put(n, p, 1.5, clampf((v - 0.3) / 1.6, 0.0, 1.0))
		for i in range(1, _trail.size()):
			var t := _trail[i]
			if t.w >= 0.0: n = _put(n, Vector3(t.x, t.y, t.z), 1.4 + i * 0.15, clampf((t.w - 0.3) / 1.6, 0.0, 1.0) * exp(-i * 0.5))
	_best_d.fill(INF); _best.fill(null)
	for c in fauna.creatures:                                                      # the nearest things that move fast
		if c.dist < 24.0 and c.fade > 0.5 and (c.speed if c is Creature else (c.vel as Vector3).length() * 0.6) > 0.7: _offer(c.dist, c)
	_boats_t -= dt
	if _boats_t <= 0.0:
		_boats_t = 0.5; var subs := Game.sys("subs"); _boats = subs.list() if subs and subs.has_method("list") else []
	for b in _boats:
		if is_instance_valid(b) and b.get("structure") is Structure and b.get("velocity") is Vector3 and (b.velocity as Vector3).length() > 0.5:
			var ball: Vector4 = fauna.hull_ball(b.structure); var at := Vector3(ball.x, ball.y, ball.z)
			if at.distance_to(eye) < 45.0: _offer(maxf(at.distance_to(eye) - ball.w, 0.0), b)
	for i in OTHERS:
		if _best_d[i] == INF: break
		var o: Node3D = _best[i]; var p := o.global_position; var v: Vector3; var r: float
		if o is Creature: v = o.fwd * o.speed; r = clampf(float(o.model.len) * 0.6, 1.0, 4.0)
		elif o.get("structure") is Structure: var ball: Vector4 = fauna.hull_ball(o.structure); p = Vector3(ball.x, ball.y, ball.z); v = o.velocity; r = minf(ball.w + 1.0, 6.0)
		else: v = o.vel; r = 2.2
		var k := clampf((v.length() - 0.6) / 3.0, 0.0, 1.0)
		n = _put(n, p, r, k); n = _put(n, p - v * 0.45, r * 1.2, k * 0.6)
	for m in _mats: m.set_shader_parameter(&"stir_at", _at); m.set_shader_parameter(&"stir_k", _k); m.set_shader_parameter(&"stir_n", n)
func _offer(d: float, o: Node3D) -> void:
	if d >= _best_d[OTHERS - 1]: return
	var i := OTHERS - 1
	while i > 0 and _best_d[i - 1] > d: _best_d[i] = _best_d[i - 1]; _best[i] = _best[i - 1]; i -= 1
	_best_d[i] = d; _best[i] = o
func _put(n: int, p: Vector3, r: float, k: float) -> int:
	if n >= STIRS or k < 0.02: return n
	_at[n] = Vector4(p.x, p.y, p.z, r); _k[n] = Vector4(k, 0, 0, 0); return n + 1

# ------------------------------------------------------------------------------------------------- lights far off
func _far_lights(dt: float, eye: Vector3) -> void:
	for i in FARS:
		if _far_life[i] <= 0.0: continue
		_far_age[i] += dt; var t := _far_age[i]; var life := _far_life[i]; var m := _far[i]
		if t >= life or dark < 0.3: _far_life[i] = 0.0; m.visible = false; continue
		m.global_position += (_far_v[i] + fauna.flow * 0.5) * dt
		var power := 0.0
		match _far_kind[i]:
			0: power = 6.0 * (smoothstep(0.0, 0.08, t) * exp(-t * 3.0) + 0.75 * smoothstep(0.42, 0.5, t) * exp(-maxf(t - 0.5, 0.0) * 2.4))
			1: power = 2.6 * smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(life - 1.6, life, t))
			_: power = 3.6 * smoothstep(0.0, 5.0, t) * (1.0 - smoothstep(life - 7.0, life, t))
		m.set_instance_shader_parameter(&"look", Vector4(_far_kind[i], t, power * dark, _far_seed[i]))
	_next_far -= dt
	if _next_far > 0.0: return
	_next_far = randf_range(9.0, 28.0)
	if dark < 0.7 or eye.y > -20.0: return
	var slot := _far_life.find(0.0)
	if slot < 0: return
	var kind := 0 if randf() < 0.5 else (1 if randf() < 0.5 or _far_kind.has(2) and _far_life[_far_kind.find(2)] > 0.0 else 2)      # one chain at a time
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var ahead := -cam.global_basis.z if cam else Vector3.FORWARD; ahead.y = 0.0; ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	for _try in 6:                                                                 # mostly where the diver is looking, or nobody sees it
		var dir := ahead.rotated(Vector3.UP, randf_range(-1.1, 1.1) if randf() < 0.7 else randf() * TAU)
		var far := randf_range(26.0, 55.0) if kind == 0 else (randf_range(13.0, 28.0) if kind == 1 else randf_range(32.0, 58.0))
		var p := eye + dir * far; var g := WorldGen.height(p.x, p.z); p.y = clampf(eye.y + randf_range(-7.0, 9.0), g + (2.0 if kind < 2 else 5.0), -6.0)
		if p.y > g + 1.0 and fauna.away_from_hulls(p, 4.0) == Vector3.ZERO: show_far(kind, p); return

## Lights something up far off: 0 a flash (and a second one), 1 a ring of lights running round, 2 a chain of lamps drifting by.
func show_far(kind: int, p: Vector3) -> void:
	var slot := _far_life.find(0.0)
	if slot < 0: slot = 0
	var b := Basis.from_scale(Vector3.ONE * (randf_range(1.4, 2.2) if kind == 0 else randf_range(1.6, 2.4))); _far_v[slot] = Vector3.ZERO
	_far_life[slot] = 2.6 if kind == 0 else randf_range(4.0, 6.5)
	if kind == 2:
		var along := Vector3(randf() - 0.5, randf_range(-0.12, 0.12), randf() - 0.5).normalized()
		b = _chain_basis(along, randf_range(7.0, 14.0)); _far_v[slot] = along * randf_range(0.15, 0.35); _far_life[slot] = randf_range(26.0, 40.0)
	var m := _far[slot]; m.global_transform = Transform3D(b, p); m.visible = true; _far_age[slot] = 0.0; _far_kind[slot] = kind; _far_seed[slot] = randf()
	m.set_instance_shader_parameter(&"look", Vector4(kind, 0.0, 0.0, _far_seed[slot]))

## Model X along the chain, scaled to its length; Y is the width of the strip the chain may sway in.
static func _chain_basis(along: Vector3, length: float) -> Basis:
	var side := along.cross(Vector3.UP).normalized() if absf(along.y) < 0.95 else Vector3.RIGHT
	return Basis(along * length, along.cross(side).normalized() * 1.4, side)
