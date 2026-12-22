extends RefCounted
## Haldane on paper. Every world has its own town: the same modules, but where each one stands, how high, which way the blowout
## went, which windows are left and which lamps still work all come from the world seed and the ground under it. The same seed on
## the same ground always gives the same plan, so nothing of it is saved. Plan.legacy() is the one fixed layout of older saves.
## Cells are on the town's own structure grid (2.5 m): x along the tram tube, z away from it, y 0 the tube's floor. The power
## house always closes the tube's east end; the open lane between the two rows (z 5 to 8) is where the cable and the lines run.
const CELL := 2.5
const MIDDLE := Vector2(16.0, 9.5)                 ## cell coordinates of the town's middle: the site origin sits here
const Z := Vector3i(0, 0, 1)
const N := Vector3i(0, 0, -1)
const LANE := Vector2(12.5, 20.0)                  ## m, z of the lane
const CABLE_Z := 15.0
const PIPE_Z := 13.3
const LINE_Z := 17.4                               ## the hand line's stakes

## Modules. lo: where the oldest layout had it. All other cells count from the module's own low corner.
## front: the way in (cell, direction). back: its door to the tube. breaker: cell, direction, metres along the wall.
const MODULES := {
	"dorm_b": {"name": "Dormitory B", "short": "DORM B", "no": "4", "lo": Vector3i(0, 0, 1), "size": Vector3i(4, 2, 2), "front": [Vector3i(1, 0, 1), Z], "breaker": [Vector3i(2, 0, 1), Z, 0.55], "lamps": [Vector3i(2, 0, 0)]},
	"dorm_a": {"name": "Dormitory A", "short": "DORM A", "no": "3", "lo": Vector3i(6, 0, 1), "size": Vector3i(4, 2, 2), "front": [Vector3i(1, 0, 1), Z], "breaker": [Vector3i(2, 0, 1), Z, -0.55], "lamps": [Vector3i(2, 1, 0)]},
	"mess": {"name": "Mess hall", "short": "MESS", "no": "5", "lo": Vector3i(12, 0, 1), "size": Vector3i(4, 1, 3), "front": [Vector3i(1, 0, 2), Z], "back": [Vector3i(2, 0, 0), N], "breaker": [Vector3i(2, 0, 2), Z, 0.55], "lamps": [Vector3i(1, 0, 1)]},
	"workshop": {"name": "Workshop", "short": "WORKSHOP", "no": "6", "lo": Vector3i(18, 0, 1), "size": Vector3i(4, 1, 4), "front": [Vector3i(1, 0, 3), Z], "breaker": [Vector3i(3, 0, 3), Z, 0.3], "lamps": [Vector3i(1, 0, 1)]},
	"power": {"name": "Power house", "short": "POWER HOUSE", "no": "1", "lo": Vector3i(24, 0, 1), "size": Vector3i(4, 2, 4), "front": [Vector3i(1, 0, 3), Z], "back": [Vector3i(2, 0, 0), N], "breaker": [Vector3i(2, 0, 3), Z, -0.2], "lamps": [Vector3i(1, 1, 1), Vector3i(2, 1, 2)]},
	"admin": {"name": "Administration", "short": "OFFICE", "no": "2", "lo": Vector3i(2, 0, 8), "size": Vector3i(4, 2, 3), "front": [Vector3i(1, 0, 0), N], "breaker": [Vector3i(2, 0, 0), N, 0.0], "lamps": [Vector3i(1, 0, 1)]},
	"lab": {"name": "Materials lab", "short": "MATERIALS LAB", "no": "7", "lo": Vector3i(10, 0, 8), "size": Vector3i(3, 1, 3), "front": [Vector3i(1, 0, 0), N], "breaker": [Vector3i(2, 0, 0), N, 0.2], "lamps": [Vector3i(1, 0, 1)]},
	"dock": {"name": "Dock office", "short": "DOCK OFFICE", "no": "8", "lo": Vector3i(22, 0, 10), "size": Vector3i(2, 1, 2), "front": [Vector3i(0, 0, 0), N], "breaker": [Vector3i(1, 0, 0), N, 0.0], "lamps": [Vector3i(1, 0, 1)]},
}
## The order breakers and lights are listed in.
const ORDER := ["dorm_b", "dorm_a", "mess", "workshop", "power", "admin", "lab", "dock"]
const ROW := ["dorm_b", "dorm_a", "mess", "workshop"]     ## the modules along the tube, in any order, west of the power house
const TUBE_X := Vector2i(0, 27)

## Rooms with gas in them: the upper floors, reached through an open hatch from the flooded floor below. Cells from the module's
## corner. water: metres of water standing on the floor. pp: partial pressures O2, N2, CO2, He, H2 in kPa at the town's depth
## (a negative one takes up the rest). hatch: the cell above the open floor hatch.
const ROOMS := {
	"dorm_a_up": {"in": "dorm_a", "name": "Dormitory A, upper floor", "lo": Vector3i(2, 1, 0), "hi": Vector3i(3, 1, 1), "hatch": Vector3i(3, 1, 0), "water": 1.82,
		"pp": [13.0, 140.0, 2.3, -1.0, 0.0]},                              # stale heliox: thin, headachy, survivable for a while
	"dorm_b_up": {"in": "dorm_b", "name": "Dormitory B, upper floor", "lo": Vector3i(0, 1, 0), "hi": Vector3i(3, 1, 1), "hatch": Vector3i(0, 1, 0), "water": 0.45,
		"pp": [3.0, 200.0, 300.0, -1.0, 110.0]},                           # well gas thinned with dormitory air: no oxygen, deadly CO2
	"admin_up": {"in": "admin", "name": "Records room", "lo": Vector3i(0, 1, 0), "hi": Vector3i(3, 1, 2), "hatch": Vector3i(3, 1, 2), "water": 0.3,
		"pp": [0.4, 360.0, 1100.0, -1.0, 400.0]},                          # the north well's gas itself: CO2, helium, hydrogen, no oxygen
}

var fixed_layout := false                          ## the layout of saves made before towns differed
var seed_ := 0
var b := {}                                        ## building id -> MODULES entry with cells on the town's grid, plus lo, hi
var trapped := {}                                  ## room id -> ROOMS entry with cells on the town's grid
var da_window: Array = []                          ## [cell, direction] dormitory A's upper window that let go: gas sits only above it until welded
var da_bulkhead: Array[Vector3i] = []              ## dormitory A's upper floor was cut in two by a bulkhead east of these cells
var gap := Vector2i(16, 17)                        ## tube cells whose roof came down
var cut := 17.0                                    ## cell x where the cable from the power house is burnt through
var dock_dx := 0.0                                 ## m the dry dock is shifted along x
var dome := Vector2(45.0, 36.0)                    ## greenhouse centre
var flow := Vector2(1, 0)                          ## where the current runs to, in the town's frame (x, z)
var blast := Vector2(0, 1)                         ## which way the blowout went
var floor_y := 0.0                                 ## world y of the ground floor plates
var panes: Array = []                              ## windows: {cell, dir, bid, broken, crack, crust, lit, mode}
var torn: Array = []                               ## [cell, dir] plates burst outwards by the blowout
var pools: Array[Vector3i] = []                    ## floor cells opened as wet porches
var hulks: Array = []                              ## loose modules round the town: {kind, at: Vector2, yaw, tilt, r}
var keep: Array[Rect2] = []                        ## m: ground already spoken for

func rng(tag: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = hash("%d %s" % [seed_, tag]); return r

# ---- making one ------------------------------------------------------------------------------------------------------
## `h` gives the world height of the ground under a point of the town's frame (metres). flow_: see `flow`.
static func make(sd: int, h: Callable, flow_: Vector2) -> RefCounted:
	var best: RefCounted = null; var least := INF
	for t in 48:
		var p: RefCounted = new(); p.seed_ = sd; p.flow = flow_
		p._roll(p.rng("layout %d" % t))
		if not p._clear(): continue
		var bad: float = p._settle(h)
		if bad < least: least = bad; best = p
		if bad < 1.0: break
	if best == null: best = new(); best.seed_ = sd; best.flow = flow_; best._stand({}); best._settle(h)
	best._details(); best._scatter(h)
	return best

## The one layout of older saves, on the ground floor they were built at.
static func legacy(sd: int, flow_: Vector2, floor_: float) -> RefCounted:
	var p: RefCounted = new(); p.seed_ = sd; p.flow = flow_; p.fixed_layout = true; p.floor_y = floor_
	p._stand({}); p._details()
	return p

## What an older town looks like now: its windows and torn plates come from the structure it was saved as.
func read(s: Structure) -> void:
	var r := rng("windows"); panes = []; torn = []
	for id: String in ORDER:
		for c: Vector3i in building_cells(id):
			for d: Vector3i in Structure.DIRS:
				var p: Panel3 = s.panels.get(Structure.face_key(c, d))
				if p == null or owner_of(c + d) == id: continue
				if p.type == "window": var e := _pane(r, id, [c, d], true); e.broken = p.ruptured; panes.append(e)
				elif p.ruptured: torn.append([c, d])

## Puts every module at its place: `at` gives low corners, the rest stand where they first did.
func _stand(at: Dictionary) -> void:
	for id: String in MODULES:
		var m: Dictionary = MODULES[id]; var lo: Vector3i = at.get(id, m.lo); var e := m.duplicate()
		e.lo = lo; e.hi = lo + (m.size as Vector3i) - Vector3i.ONE
		for key: String in ["front", "back", "breaker"]:
			if m.has(key): var f: Array = (m[key] as Array).duplicate(); f[0] = lo + (f[0] as Vector3i); e[key] = f
		var l: Array[Vector3i] = []
		for c: Vector3i in m.lamps: l.append(lo + c)
		e.lamps = l; b[id] = e
	for tid: String in ROOMS:
		var r: Dictionary = (ROOMS[tid] as Dictionary).duplicate(); var o: Vector3i = b[r["in"]].lo
		for key: String in ["lo", "hi", "hatch"]: r[key] = o + (r[key] as Vector3i)
		trapped[tid] = r
	var d: Vector3i = b.dorm_a.lo
	da_window = [d + Vector3i(3, 1, 1), Z]
	da_bulkhead = [d + Vector3i(1, 1, 0), d + Vector3i(1, 1, 1)]

## A layout: the order of the modules along the tube and the gaps between them, how far each stands back, the south side.
func _roll(r: RandomNumberGenerator) -> void:
	var row: Array = ROW.duplicate()
	for i in range(row.size() - 1, 0, -1): var j := r.randi_range(0, i); var v: Variant = row[i]; row[i] = row[j]; row[j] = v
	var cut_after := r.randi_range(1, 2)                          # the cable is burnt west of the third or the last module
	var gaps := [0, 1, 1, 1, 1]
	gaps[cut_after + 1] = 2; gaps[row.find("dorm_a") + 1] = 2      # the gas bank needs room beside dormitory A
	while gaps[0] + gaps[1] + gaps[2] + gaps[3] + gaps[4] < 8:
		var i := r.randi_range(0, 4)
		if gaps[i] < 4: gaps[i] += 1
	var at := {}; var x := 0
	for i in 4:
		x += gaps[i]; var back := 0 if row[i] in ["mess", "workshop"] else r.randi_range(0, 2)
		at[row[i]] = Vector3i(x, 0, 1 + back); x += 4
		if i == cut_after: cut = x + gaps[i + 1] * 0.5
	at["admin"] = Vector3i(r.randi_range(-1, 13), 0, 8 + r.randi_range(0, 2))
	at["lab"] = Vector3i(r.randi_range(0, 17), 0, 8 + r.randi_range(0, 2))
	var dx := r.randi_range(-4, 1); dock_dx = dx * CELL
	at["dock"] = Vector3i(22 + dx, 0, r.randi_range(8, 10))
	dome = Vector2(r.randf_range(2.0, 52.0 + dock_dx), r.randf_range(34.0, 47.0))
	_stand(at)
	var spots: Array[int] = []                                   # the tube's roof is down over two cells that no door opens on
	var door: int = b.mess.back[0].x
	for c in range(2, 23): if absi(c - door) > 2 and absi(c + 1 - door) > 2: spots.append(c)
	var g: int = spots[r.randi_range(0, spots.size() - 1)]; gap = Vector2i(g, g + 1)

## m: the ground a building takes, x and z.
func rect(id: String) -> Rect2:
	var lo: Vector3i = b[id].lo; var hi: Vector3i = b[id].hi
	return Rect2(lo.x * CELL, lo.z * CELL, (hi.x - lo.x + 1) * CELL, (hi.z - lo.z + 1) * CELL)
func basin() -> Rect2: return Rect2(61.5 + dock_dx, 31.0, 15.0, 19.0)
func bank_rect() -> Rect2: var d := rect("dorm_a"); return Rect2(d.end.x + 0.6, d.position.y - 0.6, 3.6, 5.6)
func tube_rect() -> Rect2: return Rect2(TUBE_X.x * CELL, 0.0, (TUBE_X.y - TUBE_X.x + 1) * CELL, CELL)
func _clear() -> bool:
	var all: Array[Rect2] = [rect("power"), basin().grow(1.0), Rect2(dome - Vector2.ONE * 7.0, Vector2.ONE * 14.0)]
	for id: String in ["admin", "lab", "dock"]: all.append(rect(id))
	for i in all.size():
		for j in range(i + 1, all.size()): if all[i].grow(1.1).intersects(all[j].grow(1.1)): return false
	return true

## Heights: the tube, the mess and the power house share one level; every other module stands a storey lower or higher where the
## ground asks for it, and now and then because someone wanted the view. Returns how badly it fits.
func _settle(h: Callable) -> float:
	var top := -INF; var low := INF
	for r: Rect2 in [tube_rect(), rect("mess"), rect("power")]: var e := span(h, r); top = maxf(top, e.y); low = minf(low, e.x)
	floor_y = top + 0.45
	var bad := maxf(0.0, floor_y - low - 6.0) * 10.0; var at := {}; var r := rng("heights")
	for id: String in ORDER:
		var lo: Vector3i = b[id].lo
		if not id in ["mess", "power"]:
			var e := span(h, rect(id)); var y := ceili((e.y + 0.4 - floor_y) / CELL)
			if y < 0: y = -1
			if y > 1: bad += 50.0; y = 1
			if y == 0 and id in ["dorm_b", "admin", "workshop"] and floor_y + CELL - e.x < 7.0 and r.randf() < 0.35: y = 1
			bad += maxf(0.0, floor_y + y * CELL - e.x - 8.0) * 10.0
			lo.y = y
		at[id] = lo
	for r2: Rect2 in [basin(), Rect2(dome - Vector2.ONE * 6.0, Vector2.ONE * 12.0)]: var e := span(h, r2); bad += maxf(0.0, floor_y - e.x - 8.0) * 5.0 + maxf(0.0, e.y - e.x - 2.5) * 2.0
	_stand(at)
	return bad

## Lowest and highest ground (x, y) under a rectangle.
static func span(h: Callable, r: Rect2) -> Vector2:
	var lo := INF; var hi := -INF; var nx := maxi(2, ceili(r.size.x / 5.0)); var nz := maxi(2, ceili(r.size.y / 5.0))
	for i in nx + 1: for j in nz + 1:
		var y: float = h.call(r.position.x + r.size.x * i / nx, r.position.y + r.size.y * j / nz); lo = minf(lo, y); hi = maxf(hi, y)
	return Vector2(lo, hi)

# ---- what the years did ------------------------------------------------------------------------------------------------
func _details() -> void:
	var r := rng("blast"); blast = Vector2.from_angle([PI * 0.5, 0.0, -PI * 0.5][r.randi_range(0, 2)] + r.randf_range(-0.4, 0.4))
	_windows(); _burst()
	keep = [tube_rect().grow(1.0), basin().grow(3.0), Rect2(dome - Vector2.ONE * 8.0, Vector2.ONE * 16.0), Rect2(70.0, 1.0, 10.0, 9.0), bank_rect().grow(0.5)]
	for id: String in b: keep.append(rect(id).grow(1.2))
	keep.append(Rect2(-3.0, LANE.x - 0.5, 84.0, LANE.y - LANE.x + 0.5))

## Cells of the outside wall of a module that nothing uses: [cell, direction].
func _walls(id: String) -> Array:
	var lo: Vector3i = b[id].lo; var hi: Vector3i = b[id].hi; var out := []; var busy := {}
	for key: String in ["front", "back", "breaker"]: if b[id].has(key): busy[[b[id][key][0], b[id][key][1]]] = true
	if id == "lab": busy[[lo, N]] = true                          # carries the door actuator
	if id == "workshop": busy[[lo + Vector3i(2, 0, 3), Z]] = true  # the roller door
	if id == "dorm_a":                                            # the regulator and both vents hang on this wall, the monitor and scrubber opposite
		for c: Vector3i in [Vector3i(3, 1, 0), Vector3i(3, 1, 1)]: busy[[lo + c, Vector3i.RIGHT]] = true
		busy[[lo + Vector3i(3, 1, 0), N]] = true; busy[da_window] = true
	if id == "dorm_a": for z in 2: busy[[lo + Vector3i(0, 0, z), Vector3i.LEFT]] = true                 # the notice board
	if id == "dock": for z in 2: busy[[lo + Vector3i(1, 0, z), Vector3i.RIGHT]] = true                  # the dock board
	for c: Vector3i in cells(lo, hi):
		for d: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Z, N]:
			var q := c + d
			if q.x >= lo.x and q.x <= hi.x and q.z >= lo.z and q.z <= hi.z: continue
			if q.z == 0 and q.y == 0: continue                     # against the tube
			if not busy.has([c, d]): out.append([c, d])
	return out

## A drowned works has few windows and most of them are blind. state: broken (gone), crack 0..1, crust 0..1 (overgrown),
## lit 0..1 (how much a lamp behind it still shows), mode 0 steady, 1 flickering, 2 burns for a while and dies.
func _windows() -> void:
	var r := rng("windows"); panes = []
	if fixed_layout: return                                       # an old town keeps the plates it was saved with: city.gd reads them
	for id: String in ORDER:
		var walls := _walls(id); var want: int = {"dock": 2, "lab": 3, "workshop": 3, "power": 4}.get(id, 5)
		for i in range(walls.size() - 1, 0, -1): var j := r.randi_range(0, i); var v: Variant = walls[i]; walls[i] = walls[j]; walls[j] = v
		for w: Array in walls:
			if want <= 0: break
			if id == "power" and (w[0] as Vector3i).y == (b.power.lo as Vector3i).y: continue        # the turbine hall is blank at the bottom
			want -= 1; panes.append(_pane(r, id, w, gassed(w[0])))
	var last := _pane(r, "dorm_a", da_window, false); last.broken = true; panes.append(last)
	for id: String in ORDER:                                      # one window in every module still lets some light out
		var mine: Array = panes.filter(func(e: Dictionary) -> bool: return e.bid == id and not e.broken)
		if not mine.is_empty() and mine.all(func(e: Dictionary) -> bool: return e.lit <= 0.0): mine[0].lit = r.randf_range(0.35, 0.7); mine[0].crust = minf(mine[0].crust, 0.55)
func _pane(r: RandomNumberGenerator, id: String, w: Array, dry: bool) -> Dictionary:
	var e := {"cell": w[0], "dir": w[1], "bid": id, "broken": false, "crack": 0.0, "crust": r.randf_range(0.45, 1.0), "lit": 0.0, "mode": 0}
	if not dry and r.randf() < 0.12: e.broken = true
	elif r.randf() < 0.4: e.crack = r.randf_range(0.26, 0.38)       # crazed, not leaking
	if r.randf() < 0.28: e.lit = r.randf_range(0.25, 0.9); e.mode = [0, 0, 1, 2][r.randi_range(0, 3)]; e.crust = r.randf_range(0.3, 0.75)
	return e
func gassed(c: Vector3i) -> bool:
	for tid: String in trapped:
		var lo: Vector3i = trapped[tid].lo; var hi: Vector3i = trapped[tid].hi
		if c.x >= lo.x and c.x <= hi.x and c.y == lo.y and c.z >= lo.z and c.z <= hi.z: return true
	return false
func pane_at(c: Vector3i, d: Vector3i) -> Dictionary:
	for e: Dictionary in panes: if e.cell == c and e.dir == d: return e
	return {}

## The well came up through the turbine hall floor: plates burst on the side it went, two in the roof, one in the neighbour's wall.
func _burst() -> void:
	torn = []
	if fixed_layout: return
	var r := rng("burst"); var lo: Vector3i = b.power.lo
	var side: Array = _walls("power").filter(func(w: Array) -> bool: return Vector2(w[1].x, w[1].z).dot(blast) > 0.6 and pane_at(w[0], w[1]).is_empty())
	for i in range(side.size() - 1, 0, -1): var j := r.randi_range(0, i); var v: Variant = side[i]; side[i] = side[j]; side[j] = v
	torn.append_array(side.slice(0, 3))
	torn.append([lo + Vector3i(3, 1, 0), Vector3i.UP]); torn.append([lo + Vector3i(2, 1, 2 + r.randi_range(0, 1)), Vector3i.UP])
	torn.append([lo + Vector3i(2, 0, 3), Vector3i.DOWN])
	for id: String in ["workshop", "mess"]:                       # a wall and a roof plate that let go in the rush
		var w: Array = _walls(id).filter(func(e: Array) -> bool: return pane_at(e[0], e[1]).is_empty() and (e[1] as Vector3i).x != 0)
		if not w.is_empty(): torn.append(w[r.randi_range(0, w.size() - 1)])
	var m: Vector3i = b.mess.lo; torn.append([m + Vector3i(r.randi_range(0, 3), 0, r.randi_range(0, 2)), Vector3i.UP])

## Wet porches and the loose modules round the town, where the ground has room for them.
func _scatter(h: Callable) -> void:
	var r := rng("scatter")
	for id: String in ["dorm_b", "admin", "workshop"]:
		var lo: Vector3i = b[id].lo; var c: Vector3i = lo + ({"dorm_b": Vector3i(2, 0, 1), "admin": Vector3i(2, 0, 2), "workshop": Vector3i(1, 0, 2)}[id] as Vector3i)
		var e := span(h, Rect2(c.x * CELL, c.z * CELL, CELL, CELL))
		if floor_y + c.y * CELL - e.y > 2.1: pools.append(c)
	var kinds := ["imploded", "tipped", "torn", "tipped"]
	for i in kinds.size():
		for t in 160:
			var rad: float = {"imploded": 4.6, "tipped": 4.8, "torn": 4.2}[kinds[i]]
			var p := Vector2(r.randf_range(-10.0, 86.0), r.randf_range(-13.0, 60.0))
			if i == 0: p = Vector2(65.0, 9.0) + blast.rotated(r.randf_range(-0.7, 0.7) * (1.0 + t / 50.0)) * r.randf_range(13.0, 24.0 + t * 0.12)       # the one the blowout took
			var box := Rect2(p - Vector2.ONE * rad, Vector2.ONE * rad * 2.0)
			if keep.any(func(q: Rect2) -> bool: return q.intersects(box)): continue
			var e := span(h, box)
			if e.y - e.x > 3.2 or e.x < floor_y - 8.0 or e.y > floor_y + 8.0: continue
			keep.append(box); hulks.append({"kind": kinds[i], "at": p, "yaw": r.randf() * TAU, "tilt": r.randf_range(0.18, 0.5), "r": rad, "no": 9 + i}); break

# ---- questions -----------------------------------------------------------------------------------------------------------
static func cells(lo: Vector3i, hi: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1): out.append(Vector3i(x, y, z))
	return out
func building_cells(id: String) -> Array[Vector3i]: return cells(b[id].lo, b[id].hi)
static func tube_cells() -> Array[Vector3i]: return cells(Vector3i(TUBE_X.x, 0, 0), Vector3i(TUBE_X.y, 0, 0))
func in_gap(c: Vector3i) -> bool: return c.z == 0 and c.y == 0 and c.x >= gap.x and c.x <= gap.y
## Which building a cell belongs to, "tube", or "".
func owner_of(c: Vector3i) -> String:
	for id: String in b:
		var lo: Vector3i = b[id].lo; var hi: Vector3i = b[id].hi
		if c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y and c.z >= lo.z and c.z <= hi.z: return id
	return "tube" if c.z == 0 and c.y == 0 and c.x >= TUBE_X.x and c.x <= TUBE_X.y else ""
## The town's frame, m: where a module's own low corner is.
func origin(id: String) -> Vector3: return Vector3(b[id].lo) * CELL
## Does the cable reach this building without crossing the burnt stretch?
func fed(id: String) -> bool: return id == "power" or (float(b[id].breaker[0].x) + 0.5) >= cut + 1.4
## The way in, m: middle of the doorway's sill, and the direction out.
func door(id: String) -> Array:
	var c: Vector3i = b[id].front[0]; var d: Vector3i = b[id].front[1]
	return [Vector3((c.x + 0.5) * CELL, c.y * CELL, (c.z + (1.0 if d.z > 0 else 0.0)) * CELL), Vector3(d)]
## Something that tells two plans apart.
func signature() -> String:
	var s := "%s %s %.1f %s" % [gap, dock_dx, cut, dome.round()]
	for id: String in b: s += " %s%s" % [id, b[id].lo]
	return s

## Footprints in cells (x0, z0, width, depth) the search for a level place looks at: the first layout, which the others stay close to.
static func footprints() -> Array[Rect2]:
	var out: Array[Rect2] = [Rect2(0, 5, 32, 3)]
	for id: String in MODULES:
		var lo: Vector3i = MODULES[id].lo; var sz: Vector3i = MODULES[id].size
		out.append(Rect2(lo.x, lo.z, sz.x, sz.z))
	out.append(Rect2(TUBE_X.x, 0, TUBE_X.y - TUBE_X.x + 1, 1))
	return out
