extends RefCounted
## Finds the openings in hulls near the player (5 Hz) and keeps the strongest few as leaks. Which way the water or gas goes, and how hard,
## comes from the two pressures either side of the panel, the way Structure._flow sees them. art/fx.gd turns the leaks into particles every frame.
## Candidates are tracked from Structure.panel_changed, so the scan never walks a whole base.

enum Mode { NONE, SPRAY, JET, BUBBLES, HISS }
const MAX := 14
const RANGE := 38.0

class Leak:
	extends RefCounted
	var s: Structure
	var key := Vector4i.ZERO
	var lpos := Vector3.ZERO           ## structure-local mouth of the jet
	var ldir := Vector3.ZERO           ## structure-local direction the flow leaves in
	var mode := Mode.NONE
	var strength := 0.0                ## 0..1
	var speed := 0.0                   ## m/s of the visible stream
	var score := 0.0
	var seen := false
	var floor_y := 0.0                 ## world height where a spray lands
	var acc := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

var leaks: Array[Leak] = []
var count := 0
var _cand := {}                        ## Structure -> Dictionary{Vector4i: true}

func _init() -> void:
	for i in MAX: leaks.append(Leak.new())

func watch(s: Structure) -> void:
	if _cand.has(s): return
	_cand[s] = {}
	s.panel_changed.connect(_on_panel.bind(s))
	for k: Vector4i in s.panels: _on_panel(k, s)
func forget(s: Structure) -> void:
	if not _cand.has(s): return
	if s.panel_changed.is_connected(_on_panel.bind(s)): s.panel_changed.disconnect(_on_panel.bind(s))
	_cand.erase(s)
func _on_panel(key: Vector4i, s: Structure) -> void:
	var p: Panel3 = s.panels.get(key)
	if p != null and p.open_area() > 0.0: _cand[s][key] = true
	else: (_cand[s] as Dictionary).erase(key)

func candidates() -> int:
	var n := 0
	for s: Structure in _cand: n += (_cand[s] as Dictionary).size()
	return n

static func _wet_at(c: Compartment, y: float, world_y: float) -> bool:
	if c == null: return world_y < 0.0
	return c.flooded() or c.is_wet_at(y)

## Strength 0..1 from the size of the hole and the pressure that drives it.
static func strength_of(area: float, dp: float) -> float: return clampf(pow(area * sqrt(maxf(dp, 0.0)), 0.45) / 2.6, 0.0, 1.0)

## Rebuilds `leaks` for a viewer at `eye`.
func scan(eye: Vector3) -> void:
	for l in leaks: l.seen = false
	for s: Structure in _cand.keys():
		if Sim.structures.get(s.uid) != s:                    # Sim.reset drops structures without a signal
			_cand.erase(s); continue
		for key: Vector4i in _cand[s]:
			var p: Panel3 = s.panels.get(key)
			if p == null: continue
			var lc := Structure.face_center(key)
			var wc := s.xform * lc
			var d2 := eye.distance_squared_to(wc)
			if d2 > RANGE * RANGE: continue
			var cells := Structure.face_cells(key)
			var a: Compartment = s.cell_comp.get(cells[0]); var b: Compartment = s.cell_comp.get(cells[1])
			if a == b: continue
			var sea := s.sea_pressure_local(lc)
			var dp := (a.pressure_at(lc.y) if a else sea) - (b.pressure_at(lc.y) if b else sea)
			if absf(dp) < 0.4: dp = 0.0
			var src := a if dp > 0.0 else b
			var dst := b if dp > 0.0 else a
			var dry_gas := src != null and not _wet_at(src, lc.y, wc.y)
			if dp == 0.0 and not (dry_gas and p.def.get("always_open", false) and src.vent_out > 0.01): continue
			var area := p.open_area()
			var str_ := strength_of(area, absf(dp))
			var vent_hint := 0.0
			if src != null and dry_gas: vent_hint = clampf(src.vent_out / 4.0, 0.0, 1.0)
			var ws := _wet_at(src, lc.y, wc.y); var wd := _wet_at(dst, lc.y, wc.y)
			var mode := Mode.NONE
			if ws and not wd: mode = Mode.SPRAY
			elif ws and wd: mode = Mode.JET if absf(dp) > 6.0 else Mode.NONE
			elif not ws and wd: mode = Mode.BUBBLES; str_ = maxf(str_, vent_hint * 0.7)
			else: mode = Mode.HISS if absf(dp) > 25.0 else Mode.NONE
			if mode == Mode.NONE or str_ < 0.012: continue
			var score := str_ / (1.0 + d2 / 300.0)
			var l := _slot(s, key, score)
			if l == null: continue
			l.s = s; l.key = key; l.seen = true; l.score = score
			l.lpos = lc; l.mode = mode; l.strength = str_
			l.ldir = Vector3(Structure.axis_vec(key.w)) * (1.0 if dp >= 0.0 else -1.0)
			var rho := 1025.0 if ws else maxf(src.pressure() * src.mix.molar_mass() / (Defs.R * src.temp), 0.1)
			l.speed = clampf(sqrt(2000.0 * absf(dp) / rho), 1.0, 30.0) * (0.8 if ws else 0.5)
			l.speed = minf(l.speed, 3.0 + 15.0 * str_)
			# where a spray comes down: the water in the room, else its floor
			if mode == Mode.SPRAY and dst != null:
				l.floor_y = (s.xform * Vector3(lc.x, dst.level(), lc.z)).y
	var n := 0
	for l in leaks:
		if l.seen: n += 1
		else: l.mode = Mode.NONE; l.s = null
	count = n

## The slot already holding this panel, else a free one, else the weakest if `score` beats it.
func _slot(s: Structure, key: Vector4i, score: float) -> Leak:
	var free: Leak = null; var weak: Leak = null
	for l in leaks:
		if l.s == s and l.key == key and l.mode != Mode.NONE: return l
		if l.mode == Mode.NONE or not l.seen:
			if free == null: free = l
		elif weak == null or l.score < weak.score: weak = l
	if free: return free
	if weak and score > weak.score: return weak
	return null
