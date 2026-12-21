extends Node3D
## Event-driven visual effects: bubbles, vents, leak jets, sparks, silt, blasts. Everything is a pooled GPU particle system (art/fx/fx_kind.gd)
## or one of a few pooled blast meshes (art/fx/fx_blasts.gd): nothing is created while playing, and every pool has a hard cap.
##
## For other systems (Game.sys("fx"), check has_method):
##   burst(id, pos, dir := UP, scale := 1.0)
##     ids: breath splash weld cut chips build_dust silt blood vent sparks burn pipe foam breach rupture explosion implosion
##   attach(id, node, rate := 1.0) -> Emitter   a continuous emitter that follows `node` until it is freed; set emitter.rate / emitter.on
##     ids: bubbles thruster smoke sparks mist silt
##   detach(node)    set_quality("low"|"medium"|"high")
## Hooked to Events by itself: explosion, gas_vented, panel_breached, panel_ruptured, line_burned, line_burst. Leaks are found from the hulls near the eye.

const Kind := preload("res://art/fx/fx_kind.gd")
const Leaks := preload("res://art/fx/fx_leaks.gd")
const Blasts := preload("res://art/fx/fx_blasts.gd")

const BUBBLE := Color(0.86, 0.95, 1.0)
const WATER := Color(0.62, 0.78, 0.86)
const FOAM := Color(0.74, 0.82, 0.85)
const SAND := Color(0.40, 0.36, 0.29)
const SMOKE := Color(0.06, 0.055, 0.05)
const DUST := Color(0.38, 0.36, 0.33)
const BLOOD := Color(0.34, 0.025, 0.02)
const CHIP := Color(0.42, 0.40, 0.37)
const WHITE := Color(1, 1, 1)
const SOURCES := 10
const EMITTERS := 24
const GRAV := 9.81
const QUALITY := {"low": 0.4, "medium": 0.7, "high": 1.0}

## Particle kinds. shader: uniforms of fx_particle.gdshader.
const KINDS := {
	"bubble": {"amount": 1400, "life": 14.0, "grav": Vector3(0, 2.0, 0), "damp": Vector2(3.5, 5.0), "order": false, "budget": 260,
		"shader": {"style": 1, "size": 0.065, "grow": 1.8, "alpha": 0.95, "fade_in": 0.02, "fade_out": 0.3, "wobble": 0.03, "cull_surface": true, "near_fade": 0.22, "soft": 0.04, "floor_light": 0.07}},
	"mist": {"amount": 500, "life": 2.8, "grav": Vector3(0, 0.05, 0), "damp": Vector2(0.9, 1.6), "turb": Vector3(0.25, 2.0, 0.5), "budget": 60,
		"shader": {"style": 0, "size": 0.25, "grow": 2.6, "alpha": 0.13, "fade_in": 0.15, "fade_out": 0.7, "hard": 0.3, "soft": 0.5, "floor_light": 0.1}},
	"spray": {"amount": 1000, "life": 1.7, "grav": Vector3(0, -GRAV, 0), "damp": Vector2(0.0, 0.2), "order": false, "budget": 200,
		"shader": {"style": 3, "size": 0.026, "grow": 0.8, "alpha": 0.95, "fade_in": 0.01, "fade_out": 0.25, "stretch": 6.0, "soft": 0.1, "near_fade": 0.2, "floor_light": 0.1}},
	"foam": {"amount": 500, "life": 3.4, "grav": Vector3(0, 0.15, 0), "damp": Vector2(1.2, 2.2), "turb": Vector3(0.3, 2.0, 0.5), "budget": 60,
		"shader": {"style": 0, "size": 0.3, "grow": 2.4, "alpha": 0.5, "fade_in": 0.06, "fade_out": 0.6, "hard": 0.62, "soft": 0.25, "floor_light": 0.1}},
	"silt": {"amount": 700, "life": 7.0, "grav": Vector3(0, 0.02, 0), "damp": Vector2(1.5, 2.6), "turb": Vector3(0.18, 1.2, 0.6), "budget": 60,
		"shader": {"style": 0, "size": 0.9, "grow": 2.6, "alpha": 0.26, "fade_in": 0.12, "fade_out": 0.75, "hard": 0.1, "soft": 1.0, "near_fade": 0.6, "floor_light": 0.1}},
	"cloud": {"amount": 500, "life": 4.5, "grav": Vector3(0, 0.0, 0), "damp": Vector2(1.2, 2.2), "turb": Vector3(0.2, 1.6, 0.5), "budget": 60,
		"shader": {"style": 0, "size": 0.45, "grow": 2.6, "alpha": 0.38, "fade_in": 0.1, "fade_out": 0.7, "hard": 0.2, "soft": 0.5, "floor_light": 0.1}},
	"smoke": {"amount": 700, "life": 5.0, "grav": Vector3(0, 0.3, 0), "damp": Vector2(0.8, 1.3), "turb": Vector3(0.4, 1.5, 0.5), "budget": 60,
		"shader": {"style": 0, "size": 0.7, "grow": 3.2, "alpha": 0.5, "fade_in": 0.1, "fade_out": 0.6, "hard": 0.2, "soft": 0.8, "floor_light": 0.03}},
	"spark": {"amount": 500, "life": 0.9, "grav": Vector3(0, -GRAV, 0), "damp": Vector2(0.3, 0.9), "order": false, "budget": 160,
		"shader": {"style": 2, "size": 0.011, "grow": 0.7, "alpha": 1.0, "fade_in": 0.0, "fade_out": 0.3, "stretch": 9.0, "soft": 0.05, "near_fade": 0.1}},
	"spark_wet": {"amount": 300, "life": 0.5, "grav": Vector3(0, -0.8, 0), "damp": Vector2(5.0, 8.0), "order": false, "budget": 120,
		"shader": {"style": 2, "size": 0.012, "grow": 0.6, "alpha": 1.0, "fade_in": 0.0, "fade_out": 0.4, "stretch": 6.0, "soft": 0.05, "near_fade": 0.1}},
	"chip": {"amount": 400, "life": 2.6, "grav": Vector3(0, -2.2, 0), "damp": Vector2(0.9, 1.8), "order": false, "budget": 100,
		"shader": {"style": 3, "size": 0.012, "grow": 1.0, "alpha": 1.0, "fade_in": 0.0, "fade_out": 0.25, "stretch": 2.6, "soft": 0.05, "near_fade": 0.2, "floor_light": 0.05}},
}

## A continuous emitter that follows a node. Keep it to change `rate` (1 = normal) or switch it with `on`.
class Emitter:
	extends RefCounted
	var id := ""
	var node: Node3D
	var rate := 1.0
	var on := true
	var acc := 0.0

class Source:
	extends RefCounted
	var pos := Vector3.ZERO
	var rate := 0.0                 ## mol/s
	var ttl := 0.0
	var acc := 0.0

var quality := 1.0
var kinds := {}
var leaks := Leaks.new()
var blasts: Blasts
var plumes := true                  ## smoking vents, unless the terrain already draws them
var emitters: Array[Emitter] = []
var _sources: Array[Source] = []
var _eye := Vector3.ZERO
var _t5 := 0.0
var _t1 := 0.0
var _last := {}                     ## burst id -> ms of the last accepted call, for ids that may be called every frame
var _wet_pos := Vector3(INF, 0, 0)
var _wet_ms := 0
var _wet_val := true
var _vents: Array[Vector3] = []
var _plume_acc := PackedFloat32Array([0.0, 0.0, 0.0])

func _ready() -> void:
	process_priority = 50
	for id: String in KINDS:
		var k := Kind.new(); k.setup(id, KINDS[id]); k.budget = int(KINDS[id].get("budget", 140))
		add_child(k); kinds[id] = k
	blasts = Blasts.new(); blasts.name = "Blasts"; add_child(blasts)
	for i in SOURCES: _sources.append(Source.new())
	Events.explosion.connect(_on_explosion); Events.gas_vented.connect(_on_vented)
	Events.panel_breached.connect(_on_breached); Events.panel_ruptured.connect(_on_ruptured)
	Events.line_burned.connect(_on_line_burned); Events.line_burst.connect(_on_line_burst)
	Events.structure_added.connect(leaks.watch); Events.structure_removed.connect(leaks.forget)
	for s: Structure in Sim.structures.values(): leaks.watch(s)

func start(_is_new: bool) -> void:
	for s: Structure in Sim.structures.values(): leaks.watch(s)
	var t := Game.sys("terrain")
	plumes = t == null or t.get("_smokers") == null
	_refresh_env()

## Wipes every particle and blast at once (a new game, a loaded save, a test).
func clear() -> void:
	for id: String in kinds:
		var k: GPUParticles3D = kinds[id]
		k.restart(); k.emitting = false
	for b in blasts.blasts: b.t = 1.0
	for s in _sources: s.ttl = 0.0

func set_quality(level: String) -> void: quality = QUALITY.get(level, 0.7)

# ------------------------------------------------------------------------------------------------- public API
func burst(id: String, pos: Vector3, dir := Vector3.UP, scale := 1.0) -> void:
	if not is_finite(pos.x + pos.y + pos.z): return
	if id in ["weld", "cut", "chips", "silt", "build_dust", "sparks"]:
		var now := Time.get_ticks_msec()
		if now - int(_last.get(id, -1000)) < 45: return
		_last[id] = now
	var n := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var sc := clampf(scale, 0.05, 6.0)
	match id:
		"breath": _breath(pos, sc)
		"splash": _splash(pos, sc)
		"weld": _work(pos, n, sc, 8.0, 0.0)
		"cut": _work(pos, n, sc, 14.0, 4.0)
		"chips": _chips(pos, n, sc)
		"build_dust": _dust(pos, sc)
		"silt": _silt(pos, n, sc)
		"blood": _blood(pos, sc)
		"vent": _bubbles(pos, n, int(24.0 * sc), 1.4 * sc, 0.5)
		"sparks": _sparks(pos, n, int(14.0 * sc), 1.0, _wet(pos))
		"burn": _burn(pos)
		"pipe": _pipe(pos, sc)
		"foam": _foam(pos, int(8.0 * sc), 1.0 * sc)
		"breach": _breach(pos, n)
		"rupture": _rupture(pos, n)
		"explosion": _explode(pos, 1.0e4 * pow(10.0, sc - 1.0) if sc > 0.0 else 1.0e4)
		"implosion": _implode(pos, n, sc)

## A continuous emitter on `node`. Returns it so the owner can change rate or switch it off. Null when the pool is full.
func attach(id: String, node: Node3D, rate := 1.0) -> Emitter:
	for e in emitters:
		if e.node == node and e.id == id: e.rate = rate; return e
	if emitters.size() >= EMITTERS: return null
	var e := Emitter.new(); e.id = id; e.node = node; e.rate = rate; emitters.append(e)
	return e

func detach(node: Node3D) -> void:
	for i in range(emitters.size() - 1, -1, -1):
		if emitters[i].node == node: emitters.remove_at(i)

# ------------------------------------------------------------------------------------------------- frame
func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if dt <= 0.0: return
	for id: String in kinds: (kinds[id] as Kind).new_frame()
	var cam := get_viewport().get_camera_3d()
	if cam: _eye = cam.global_position
	_t5 += dt
	if _t5 >= 0.2: _slow(_t5); _t5 = 0.0
	_t1 += dt
	if _t1 >= 2.0: _t1 = 0.0; _refresh_env()
	_leaks(dt); _vent_sources(dt); _emit_attached(dt); _emit_plumes(dt)

func _refresh_env() -> void:
	var env := Game.env
	if env == null: return
	if env.has_method("visibility"):
		var k := 1.8 / maxf(env.visibility(), 5.0)
		for id: String in kinds: (kinds[id] as Kind).set_param("fog_k", k)
		if blasts: blasts.fog_k = k
	var q = env.get("quality")
	if q is String and QUALITY.has(q): quality = QUALITY[q]

## 5 Hz: find leaks, silt kicked up, smoking vents.
func _slow(_dt: float) -> void:
	leaks.scan(_eye)
	_kick_silt()
	if plumes: _find_vents()

# ------------------------------------------------------------------------------------------------- small helpers
func _sp(id: String, pos: Vector3, vel: Vector3, tint: Color, size := 1.0) -> void: (kinds[id] as Kind).spawn(pos, vel, tint, size)
func _n(base: float) -> int: return int(base * quality + randf())

func _cone(dir: Vector3, ang: float) -> Vector3:
	var t := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var b := dir.cross(t); var a := randf() * TAU; var r := tan(ang) * sqrt(randf())
	return (dir + t * (cos(a) * r) + b * (sin(a) * r)).normalized()

func _ball() -> Vector3:
	var v := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
	return v.normalized() * pow(randf(), 0.33) if v.length() > 0.01 else Vector3.UP

## Is this point in water? Cached for half a second so a tool calling every frame costs one lookup, not sixty.
func _wet(pos: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	if now - _wet_ms < 500 and pos.distance_squared_to(_wet_pos) < 0.5: return _wet_val
	_wet_ms = now; _wet_pos = pos; _wet_val = Sim.sample(pos).wet
	return _wet_val

# ------------------------------------------------------------------------------------------------- emitters of the world
func _leaks(dt: float) -> void:
	for l in leaks.leaks:
		if l.mode == Leaks.Mode.NONE or l.s == null: continue
		var wpos := l.s.xform * l.lpos
		var wdir := (l.s.xform.basis * l.ldir).normalized()
		var lod := clampf(1.5 - wpos.distance_to(_eye) / Leaks.RANGE, 0.25, 1.0) * quality
		var st := l.strength
		match l.mode:
			Leaks.Mode.SPRAY:
				var drip := st < 0.07
				var spread := 0.05 + 0.1 * (1.0 - st)
				for i in _take(l, 0, ((1.5 + 50.0 * st) if drip else (14.0 + 420.0 * st)) * lod, dt):
					var v := wdir * randf_range(0.2, 0.9) if drip else _cone(wdir, spread) * l.speed * randf_range(0.85, 1.1)
					_sp("spray", wpos + wdir * 0.04 + _ball() * (0.015 + 0.04 * st), v, WATER, randf_range(0.7, 1.3) * (1.4 if drip else 1.0))
				if drip: continue
				for i in _take(l, 1, (2.0 + 28.0 * st) * lod, dt):
					_sp("mist", wpos + wdir * (0.1 + randf() * 0.8), _cone(wdir, 0.35) * l.speed * 0.25 + _ball() * 0.1, FOAM, randf_range(0.5, 1.1) * (0.6 + st))
				if st > 0.1:
					# where the stream comes down: the water in the room, else its floor
					var h := maxf(wpos.y - l.floor_y, 0.15); var v := wdir * l.speed
					var tt := (v.y + sqrt(v.y * v.y + 2.0 * GRAV * h)) / GRAV
					var run := (Vector3(v.x, 0.0, v.z) * minf(tt, 0.9)).limit_length(4.0)
					var land := Vector3(wpos.x + run.x, l.floor_y + 0.04, wpos.z + run.z)
					for i in _take(l, 2, (4.0 + 26.0 * st) * lod, dt):
						_sp("foam", land + _ball() * 0.2, Vector3(randf_range(-0.5, 0.5), 0.15, randf_range(-0.5, 0.5)), FOAM, randf_range(0.6, 1.2) * (0.5 + st))
			Leaks.Mode.BUBBLES:
				for i in _take(l, 0, (2.0 + 110.0 * st) * lod, dt):
					_sp("bubble", wpos + wdir * 0.12 + _ball() * (0.02 + 0.05 * st), _cone(wdir, 0.3) * minf(l.speed * 0.3, 4.0), BUBBLE, randf_range(0.6, 1.4) * lerpf(0.8, 1.5, st))
				if st > 0.45:
					for i in _take(l, 1, 10.0 * st * lod, dt):
						_sp("foam", wpos + wdir * randf_range(0.1, 0.6), _cone(wdir, 0.4) * 1.2, FOAM, randf_range(0.4, 0.9))
			Leaks.Mode.JET:
				for i in _take(l, 0, (3.0 + 24.0 * st) * lod, dt):
					_sp("cloud", wpos + wdir * 0.1, _cone(wdir, 0.2) * l.speed * 0.3, WATER, randf_range(0.4, 0.9) * (0.5 + st))
				for i in _take(l, 1, (1.0 + 5.0 * st) * lod, dt):
					_sp("bubble", wpos + _ball() * 0.04, _cone(wdir, 0.4) * 0.5, BUBBLE, randf_range(0.3, 0.8))
			Leaks.Mode.HISS:
				for i in _take(l, 0, (2.0 + 30.0 * st) * lod, dt):
					_sp("mist", wpos + wdir * 0.05, _cone(wdir, 0.25) * l.speed * 0.3, FOAM, randf_range(0.3, 0.7))

## How many particles `rate` per second owes this frame; the remainder is carried in the leak.
func _take(l: Leaks.Leak, slot: int, rate: float, dt: float) -> int:
	l.acc[slot] += rate * dt
	var n := mini(int(l.acc[slot]), 40)
	l.acc[slot] -= floorf(l.acc[slot])
	return n

func _on_vented(pos: Vector3, mol_s: float) -> void:
	if not is_finite(pos.x + pos.y + pos.z) or pos.distance_squared_to(_eye) > 90.0 * 90.0: return
	if mol_s > 40.0:                                                # a whole tank at once
		_bubbles(pos, Vector3.UP, _n(70.0 + minf(mol_s, 400.0) * 0.3), 2.5, 1.0); return
	var src: Source = null
	for s in _sources:
		if s.ttl > 0.0 and s.pos.distance_squared_to(pos) < 0.5: src = s; break
		if src == null and s.ttl <= 0.0: src = s
	if src == null:
		src = _sources[0]
		for s in _sources: if s.ttl < src.ttl: src = s
	src.pos = pos; src.rate = mol_s; src.ttl = 0.8

func _vent_sources(dt: float) -> void:
	for s in _sources:
		if s.ttl <= 0.0: continue
		s.ttl -= dt
		s.acc += (3.0 + 70.0 * clampf(sqrt(s.rate) / 3.0, 0.0, 1.0)) * quality * dt
		var n := mini(int(s.acc), 20); s.acc -= floorf(s.acc)
		for i in n: _sp("bubble", s.pos + _ball() * 0.06, Vector3(randf_range(-0.2, 0.2), randf_range(0.2, 0.6), randf_range(-0.2, 0.2)), BUBBLE, randf_range(0.5, 1.4))

func _emit_attached(dt: float) -> void:
	var i := emitters.size() - 1
	while i >= 0:
		var e := emitters[i]
		i -= 1
		if not is_instance_valid(e.node) or not e.node.is_inside_tree(): emitters.remove_at(i + 1); continue
		if not e.on or e.rate <= 0.0: continue
		var p := e.node.global_position; var b := e.node.global_basis
		var back := b.z.normalized(); var up := b.y.normalized()
		var lod := clampf(1.5 - p.distance_to(_eye) / 60.0, 0.0, 1.0) * quality * e.rate
		if lod <= 0.0: continue
		var per := 0.0
		match e.id:
			"bubbles": per = 14.0
			"smoke": per = 9.0
			"mist": per = 12.0
			"sparks": per = 22.0
			"silt": per = 8.0
			"thruster": per = 36.0
		e.acc += per * lod * dt
		var n := mini(int(e.acc), 30); e.acc -= floorf(e.acc)
		var wet := e.id == "sparks" and _wet(p)
		for j in n:
			match e.id:
				"bubbles": _sp("bubble", p + _ball() * 0.05, Vector3(0, randf_range(0.2, 0.5), 0), BUBBLE, randf_range(0.5, 1.2))
				"smoke": _sp("smoke", p + _ball() * 0.1, up * randf_range(0.6, 1.1) + _ball() * 0.15, SMOKE, randf_range(0.5, 1.0))
				"mist": _sp("mist", p + _ball() * 0.1, up * 0.4 + _ball() * 0.2, FOAM, randf_range(0.5, 1.0))
				"sparks": _spark_one(p, _cone(up, 0.9), wet)
				"silt": _sp("silt", p + _ball() * 0.3, _ball() * 0.2, SAND, randf_range(0.5, 1.0))
				"thruster":
					_sp("bubble", p + back * 0.3 + _ball() * 0.12, back * randf_range(0.8, 2.0) + _ball() * 0.3, BUBBLE, randf_range(0.3, 0.9))
					_sp("cloud", p + back * 0.5 + _ball() * 0.1, back * randf_range(1.0, 2.2) + _ball() * 0.2, WATER, randf_range(0.25, 0.5))

# ------------------------------------------------------------------------------------------------- silt and vents
func _ground(p: Vector3) -> float: return WorldGen.height(p.x, p.z)

func _kick_silt() -> void:
	var pl := Game.player as CharacterBody3D
	if pl != null and is_instance_valid(pl):
		var m: Medium = pl.get("medium")
		if m != null and m.wet and m.structure == null:
			var sp := pl.velocity.length(); var gap := pl.global_position.y - _ground(pl.global_position)
			if sp > 0.9 and gap < 2.2:
				var n := _n(0.5 + minf(sp, 6.0) * 0.5) * (1 if gap > 0.4 else 2)
				var g := Vector3(pl.global_position.x, _ground(pl.global_position) + 0.1, pl.global_position.z)
				for i in n: _sp("silt", g + _ball() * 0.4, -pl.velocity * 0.12 + Vector3(0, 0.25, 0) + _ball() * 0.3, SAND, randf_range(0.35, 0.8))
	var subs := Game.sys("subs")
	if subs == null or not subs.has_method("list"): return
	for b in subs.list():
		var body := b as Node3D
		if body == null or not is_instance_valid(body): continue
		var th: float = body.get("throttle") if body.get("throttle") != null else 0.0
		if th < 0.15 or body.global_position.distance_squared_to(_eye) > 70.0 * 70.0: continue
		var g := _ground(body.global_position); var gap := body.global_position.y - g
		if gap > 9.0: continue
		var k := _n(6.0 * th * (1.0 - gap / 9.0)) + 1
		for i in k:
			var off := Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
			var gp := Vector3(body.global_position.x + off.x, _ground(body.global_position + off) + 0.2, body.global_position.z + off.z)
			_sp("silt", gp, Vector3(off.x, 0.3, off.z) * 0.25, SAND, randf_range(0.8, 1.8))

func _find_vents() -> void:
	_vents.clear()
	for v in WorldGen.vents():
		var d := v.distance_squared_to(_eye)
		if d > 90.0 * 90.0: continue
		if _vents.size() < 3: _vents.append(v)

func _emit_plumes(dt: float) -> void:
	if not plumes: return
	for i in _vents.size():
		_plume_acc[i] += 7.0 * quality * dt
		var n := mini(int(_plume_acc[i]), 6); _plume_acc[i] -= floorf(_plume_acc[i])
		for j in n: _sp("smoke", _vents[i] + Vector3(randf_range(-0.3, 0.3), 2.2, randf_range(-0.3, 0.3)), Vector3(randf_range(-0.2, 0.2), randf_range(1.0, 1.8), randf_range(-0.2, 0.2)), SMOKE, randf_range(1.0, 1.8))

# ------------------------------------------------------------------------------------------------- bursts
func _bubbles(pos: Vector3, dir: Vector3, count: int, speed: float, size: float) -> void:
	for i in _n(float(count)): _sp("bubble", pos + _ball() * 0.1 * size, _cone(dir, 0.6) * randf() * speed, BUBBLE, randf_range(0.4, 1.3) * size)

func _breath(pos: Vector3, sc: float) -> void:
	for i in _n(3.0 + 5.0 * sc): _sp("bubble", pos + _ball() * 0.04, Vector3(randf_range(-0.15, 0.15), randf_range(0.2, 0.55), randf_range(-0.15, 0.15)), BUBBLE, randf_range(0.35, 1.0) * clampf(sc, 0.5, 1.3))

func _splash(pos: Vector3, sc: float) -> void:
	for i in _n(14.0 * sc): _sp("spray", pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), _cone(Vector3.UP, 0.55) * randf_range(1.5, 2.5 + 2.5 * sc), WATER, randf_range(0.8, 1.5))
	for i in _n(4.0 + 6.0 * sc):
		var a := randf() * TAU
		_sp("foam", pos + Vector3(cos(a), 0.0, sin(a)) * randf() * 0.4, Vector3(cos(a), 0.0, sin(a)) * randf_range(0.4, 1.2), FOAM, randf_range(0.7, 1.4) * sc)
	for i in _n(18.0 * sc): _sp("bubble", pos + Vector3(randf_range(-0.4, 0.4), -randf_range(0.0, 0.5), randf_range(-0.4, 0.4)), Vector3(randf_range(-0.5, 0.5), randf_range(-1.2, 0.0), randf_range(-0.5, 0.5)), BUBBLE, randf_range(0.3, 1.1))

func _spark_one(pos: Vector3, vel: Vector3, wet: bool) -> void:
	if wet: _sp("spark_wet", pos, vel * randf_range(1.5, 4.0), WHITE, randf_range(0.7, 1.3))
	else: _sp("spark", pos, vel * randf_range(2.0, 6.0), WHITE, randf_range(0.6, 1.4))

func _sparks(pos: Vector3, dir: Vector3, count: int, spread: float, wet: bool) -> void:
	for i in _n(float(count)): _spark_one(pos, _cone(dir, spread), wet)

## Welding and cutting. Under water the sparks die within a hand's width and a few bubbles and some haze remain.
func _work(pos: Vector3, n: Vector3, sc: float, sparks: float, chips: float) -> void:
	var wet := _wet(pos)
	_sparks(pos, n, int(sparks * sc), 1.0, wet)
	if wet:
		for i in _n(2.0 * sc): _sp("bubble", pos + _ball() * 0.03, n * 0.3 + Vector3(0, 0.3, 0), BUBBLE, randf_range(0.3, 0.8))
		if randf() < 0.25: _sp("cloud", pos + n * 0.05, n * 0.15 + Vector3(0, 0.15, 0), DUST, randf_range(0.12, 0.25))
	elif randf() < 0.3: _sp("smoke", pos + n * 0.05, n * 0.3 + Vector3(0, 0.5, 0), SMOKE, randf_range(0.2, 0.4))
	for i in _n(chips * sc): _sp("chip", pos, _cone(n, 0.8) * randf_range(1.0, 3.0), CHIP, randf_range(0.6, 1.2))

func _chips(pos: Vector3, n: Vector3, sc: float) -> void:
	for i in _n(9.0 * sc): _sp("chip", pos, _cone(n, 0.7) * randf_range(1.0, 3.2), CHIP, randf_range(0.6, 1.3))
	var tint := SAND if _wet(pos) else DUST
	for i in _n(2.0 * sc): _sp("silt", pos + n * 0.1, _cone(n, 0.8) * 0.5, tint, randf_range(0.25, 0.5))

func _dust(pos: Vector3, sc: float) -> void:
	var tint := SAND if _wet(pos) else DUST
	for i in _n(6.0 * sc): _sp("cloud", pos + _ball() * 0.3, _ball() * 0.5 + Vector3(0, 0.15, 0), tint, randf_range(0.5, 1.0))
	for i in _n(3.0 * sc): _sp("chip", pos, _ball() * 1.4, CHIP, randf_range(0.6, 1.1))

func _silt(pos: Vector3, n: Vector3, sc: float) -> void:
	for i in _n(4.0 * sc): _sp("silt", pos + _ball() * 0.25, n * 0.5 + _ball() * 0.35, SAND, randf_range(0.4, 0.9))

func _blood(pos: Vector3, sc: float) -> void:
	for i in _n(5.0 * sc): _sp("cloud", pos + _ball() * 0.15, _ball() * 0.4, BLOOD, randf_range(0.4, 0.8))

func _foam(pos: Vector3, count: int, size: float) -> void:
	for i in _n(float(count)): _sp("foam", pos + _ball() * 0.25 * size, _ball() * 0.6 * size, FOAM, randf_range(0.6, 1.2) * size)

func _burn(pos: Vector3) -> void:
	var wet := _wet(pos)
	_sparks(pos, Vector3.UP, 26, 1.3, wet)
	for i in _n(5.0): _sp("smoke", pos + _ball() * 0.1, Vector3(0, randf_range(0.5, 1.0), 0) + _ball() * 0.2, SMOKE, randf_range(0.5, 1.0))
	if wet: _bubbles(pos, Vector3.UP, 8, 0.4, 0.7)

func _pipe(pos: Vector3, sc: float) -> void:
	var wet := _wet(pos)
	if wet: _bubbles(pos, Vector3.UP, 36, 1.6, 1.0 * sc)
	else:
		for i in _n(14.0 * sc): _sp("mist", pos + _ball() * 0.1, _ball() * 2.2, FOAM, randf_range(0.5, 1.2))
	_sparks(pos, Vector3.UP, 8, 1.4, wet)

func _breach(pos: Vector3, n: Vector3) -> void:
	_foam(pos, 6, 0.8)
	if _wet(pos + n * 0.6): _bubbles(pos, n, 10, 1.5, 0.8)
	else:
		for i in _n(24.0): _sp("spray", pos + n * 0.05, _cone(n, 0.5) * randf_range(2.0, 6.0), WATER, randf_range(0.8, 1.4))

func _rupture(pos: Vector3, n: Vector3) -> void:
	_foam(pos, 30, 2.0)
	if _wet(pos + n * 0.6): _bubbles(pos, n, 90, 4.0, 1.3)
	else:
		for i in _n(60.0): _sp("spray", pos + n * 0.1, _cone(n, 0.8) * randf_range(3.0, 11.0), WATER, randf_range(0.8, 1.5))
	for i in _n(8.0): _sp("silt", pos + _ball() * 0.8, n * 1.5 + _ball(), DUST, randf_range(0.8, 1.6))
	blasts.fire("water", pos, n, 1.6)

func _implode(pos: Vector3, n: Vector3, sc: float) -> void:
	_bubbles(pos, n, 70, 5.0 * sc, 1.4)
	_foam(pos, 50, 2.5 * sc)
	for i in _n(30.0 * sc): _sp("cloud", pos + _ball() * 1.0, _ball() * 3.0 * sc, DUST, randf_range(1.0, 2.0))
	for i in _n(40.0 * sc): _sp("chip", pos + _ball() * 0.5, _ball() * 5.0, CHIP, randf_range(0.8, 1.6))
	blasts.fire("water", pos, n, 2.8 * sc)

## Hydrogen and everything like it. `energy` is the J of Events.explosion.
func _explode(pos: Vector3, energy: float) -> void:
	var r := clampf(0.8 + (log(maxf(energy, 10.0)) / log(10.0) - 2.0) * 0.7, 0.8, 4.5)
	var wet := _wet(pos)
	blasts.fire("water" if wet else "fire", pos, Vector3.UP, r)
	if wet:
		_bubbles(pos, Vector3.UP, int(40.0 * r), 3.5 * r, 1.4)
		_foam(pos, int(16.0 * r), 1.6 * r)
	else:
		_sparks(pos, Vector3.UP, int(30.0 * r), 3.0, false)
		for i in _n(10.0 * r): _sp("smoke", pos + _ball() * r * 0.4, _ball() * r * 1.4, SMOKE, randf_range(1.0, 2.0) * r * 0.6)
	for i in _n(18.0 * r): _sp("chip", pos, _ball() * r * 3.0, CHIP, randf_range(0.8, 1.6))
	var d := _eye.distance_to(pos)
	if Game.env and Game.env.has_method("flash") and d < r * 8.0:
		Game.env.flash(Color(1.0, 0.7, 0.4) if not wet else Color(0.6, 0.85, 1.0), clampf((1.0 - d / (r * 8.0)) * 0.7, 0.0, 0.7))

# ------------------------------------------------------------------------------------------------- events
func _on_explosion(pos: Vector3, energy: float) -> void:
	if is_finite(pos.x + pos.y + pos.z): _explode(pos, energy)

## World direction the water or gas leaves a panel in: from the side at the higher pressure to the lower.
func _flow_dir(s: Structure, key: Vector4i) -> Vector3:
	var lc := Structure.face_center(key)
	var cells := Structure.face_cells(key)
	var a: Compartment = s.cell_comp.get(cells[0]); var b: Compartment = s.cell_comp.get(cells[1])
	var sea := s.sea_pressure_local(lc)
	var pa := a.pressure_at(lc.y) if a else sea
	var pb := b.pressure_at(lc.y) if b else sea
	return (s.xform.basis * Vector3(Structure.axis_vec(key.w))).normalized() * (1.0 if pa >= pb else -1.0)

func _on_breached(s: Structure, key: Vector4i) -> void:
	# the jet itself keeps going from the leak scan; this is the first spurt
	_breach(s.xform * Structure.face_center(key), _flow_dir(s, key))

func _on_ruptured(s: Structure, key: Vector4i) -> void:
	_rupture(s.xform * Structure.face_center(key), _flow_dir(s, key))

func _line_mid(s: Structure, l: Line) -> Vector3:
	if l.points.is_empty(): return s.xform.origin
	return s.xform * l.points[l.points.size() / 2]

func _on_line_burned(s: Structure, l: Line) -> void: _burn(_line_mid(s, l))
func _on_line_burst(s: Structure, l: Line) -> void: _pipe(_line_mid(s, l), 1.0)
