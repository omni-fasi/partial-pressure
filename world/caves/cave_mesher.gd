extends RefCounted
## Turns one chunk of cave into mesh arrays, on a worker thread. The water is everything inside a void (WorldGen.cave_void)
## or above the seabed; the rock is the rest. Surface nets over that field give the walls; normals come from the field itself,
## so they are smooth and match across chunks. Each vertex carries a baked cavity shade, daylight, warmth and what the wall is
## made of, and stalactites, stalagmites and columns are grown on the walls here too. Plain data in, plain data out.
##   build(key) -> {walls: mesh arrays or [], ground: mesh arrays or [], faces: PackedVector3Array (collider), box: AABB, ms}
## `walls` uses the cave material; `ground` is the patch of seabed round a way in and uses the terrain's own material.

const SIZE := 16.0
const N := 32                                   ## cells per edge
const VOX := SIZE / N                           ## 0.5 m
const PAD := 2                                  ## samples beyond the chunk on each side: the neighbour sees the same field
const S := N + 1 + PAD * 2                      ## samples per edge
const CB := 4                                   ## fine samples per coarse step (2 m)
const CS := 12                                  ## coarse samples per edge, from -4 to 40 fine steps
const NB := 9                                   ## blocks per edge that hold cells of this chunk
const UNIFORM := 3.0                            ## a 2 m block whose corners are all this far from a wall has no wall in it
const KEEP := WorldGen.CAVE_CUT + 3.0           ## the seabed patch is kept this close to a void; the terrain's ragged cut lies inside it
const LIP_R := 1.0                              ## how round the edge of a way in is
const SINK := 0.05                              ## and sits this much under the true seabed, so the terrain wins where both exist
const BAND := 1.3                               ## rock and seabed both cover the lip this far to each side; the cave shader picks the edge
const BIG := 4.0
const NEAR := 0.75                              ## interpolated samples closer than this to a wall are worked out exactly

class Out:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()                  ## walls only: x how far past the lip, on the seabed side (< 0 in the cave)
	var idx := PackedInt32Array()
	func arrays() -> Array:
		if idx.is_empty(): return []
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = idx
		if uv2.size() == v.size(): a[Mesh.ARRAY_TEX_UV2] = uv2
		return a

static func origin(key: Vector3i) -> Vector3: return Vector3(key) * SIZE

static func _si(i: int, j: int, k: int) -> int: return (i + PAD) + (j + PAD) * S + (k + PAD) * S * S

## The whole job for one chunk.
static func build(key: Vector3i) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var o := origin(key)
	var out := {"walls": [], "ground": [], "faces": PackedVector3Array(), "box": AABB(o, Vector3.ONE * SIZE), "ms": 0.0, "verts": 0}
	# ground heights: is the seabed anywhere near this chunk?
	var lo := INF; var hi := -INF
	for q in 9:
		var y := WorldGen.height(o.x + SIZE * 0.5 * (q % 3), o.z + SIZE * 0.5 * (q / 3)); lo = minf(lo, y); hi = maxf(hi, y)
	if o.y > hi + 6.0: out.ms = (Time.get_ticks_usec() - t0) / 1000.0; return out          # all open water
	var surf := o.y + SIZE > lo - 6.0
	var hg := PackedFloat32Array()
	if surf:
		hg.resize(S * S)
		for k in S: for i in S: hg[i + k * S] = WorldGen.height(o.x + (i - PAD) * VOX, o.z + (k - PAD) * VOX)
	# coarse pass: the void field every 2 m, from 2 m before the chunk to 4 m after it
	var cv := PackedFloat32Array(); cv.resize(CS * CS * CS)
	var any_void := false
	for k in CS: for j in CS: for i in CS:
		var d := WorldGen.cave_void(o + Vector3(i * CB - 4, j * CB - 4, k * CB - 4) * VOX)
		cv[i + j * CS + k * CS * CS] = d
		any_void = any_void or d < UNIFORM
	if not any_void: out.ms = (Time.get_ticks_usec() - t0) / 1000.0; return out
	# blocks of 2 m: only those the surface may pass through are sampled finely and walked. Block b holds the cells whose first
	# sample is 4b - 4 .. 4b - 1 and the samples 4b - 4 .. 4b.
	var mixed: Array[Vector3i] = []
	var bfill := PackedFloat32Array(); bfill.resize(NB * NB * NB)
	for bk in NB: for bj in NB: for bi in NB:
		var c0 := bi + bj * CS + bk * CS * CS; var mn := INF; var mx := -INF
		for q in 8:
			var d := cv[c0 + (q & 1) + ((q >> 1) & 1) * CS + (q >> 2) * CS * CS]; mn = minf(mn, d); mx = maxf(mx, d)
		var state := 0.0                                                         # 0 mixed, else the value to fill with
		if mn > UNIFORM: state = -BIG
		elif mx < -UNIFORM: state = BIG
		if surf and state <= 0.0:                                               # the seabed itself may cross a rock block
			var y0 := o.y + (bj * CB - 4) * VOX; var y1 := y0 + CB * VOX
			var hlo := INF; var hhi := -INF
			for q in 4:
				var hy := hg[clampi(bi * CB - 4 + (q & 1) * CB + PAD, 0, S - 1) + clampi(bk * CB - 4 + (q >> 1) * CB + PAD, 0, S - 1) * S]; hlo = minf(hlo, hy); hhi = maxf(hhi, hy)
			if y0 > hhi + 1.5 and state < 0.0: state = BIG
			elif y1 > hlo - 1.5: state = 0.0
		bfill[bi + bj * NB + bk * NB * NB] = state
		if state == 0.0: mixed.append(Vector3i(bi, bj, bk))
	if mixed.is_empty(): out.ms = (Time.get_ticks_usec() - t0) / 1000.0; return out
	var all := WorldGen.cave_voids_in(AABB(o, Vector3.ONE * SIZE).grow(4.0))
	var solids := WorldGen.cave_voids_in(AABB(o, Vector3.ONE * SIZE).grow(4.0), true)
	# fine samples: uniform blocks are filled, mixed ones (and one more sample round them, for the gradients) are evaluated
	var f := PackedFloat32Array(); f.resize(S * S * S); f.fill(-BIG)
	var vf := PackedFloat32Array(); vf.resize(S * S * S); vf.fill(BIG)
	for b in NB * NB * NB:
		if bfill[b] != BIG: continue
		var bi := b % NB; var bj := (b / NB) % NB; var bk := b / (NB * NB)
		for k in range(maxi(bk * CB - 4, -PAD), mini(bk * CB, N + PAD) + 1):
			for j in range(maxi(bj * CB - 4, -PAD), mini(bj * CB, N + PAD) + 1):
				var s0 := _si(0, j, k)
				for i in range(maxi(bi * CB - 4, -PAD), mini(bi * CB, N + PAD) + 1): f[s0 + i] = BIG; vf[s0 + i] = -BIG
	# a 1 m lattice is evaluated in and round every mixed block; between its points the field is interpolated, and evaluated
	# again only where that comes within NEAR of a wall
	var ev := PackedByteArray(); ev.resize(S * S * S)
	for m in mixed:
		var list := _block_list(o + Vector3(m * CB - Vector3i(2, 2, 2)) * VOX, all)
		var i0 := maxi(m.x * CB - 6, -PAD); var i1 := mini(m.x * CB + 2, N + PAD)
		var j0 := maxi(m.y * CB - 6, -PAD); var j1 := mini(m.y * CB + 2, N + PAD)
		var k0 := maxi(m.z * CB - 6, -PAD); var k1 := mini(m.z * CB + 2, N + PAD)
		for k in range(k0, k1 + 1, 2):
			for j in range(j0, j1 + 1, 2):
				for i in range(i0, i1 + 1, 2):
					var s := _si(i, j, k)
					if ev[s]: continue
					ev[s] = 1
					vf[s] = WorldGen.cave_eval(o + Vector3(i, j, k) * VOX, list, solids)
		for k in range(maxi(m.z * CB - 5, -PAD), mini(m.z * CB + 1, N + PAD) + 1):
			for j in range(maxi(m.y * CB - 5, -PAD), mini(m.y * CB + 1, N + PAD) + 1):
				for i in range(maxi(m.x * CB - 5, -PAD), mini(m.x * CB + 1, N + PAD) + 1):
					var s := _si(i, j, k)
					if ev[s]: continue
					var offs: PackedInt32Array = PAR[(i & 1) | ((j & 1) << 1) | ((k & 1) << 2)]   # the lattice points round it
					var v := 0.0
					for d in offs: v += vf[s + d]
					v /= offs.size()
					if absf(v) < NEAR: v = WorldGen.cave_eval(o + Vector3(i, j, k) * VOX, list, solids)
					vf[s] = v; ev[s] = 2
	for k in range(-PAD, N + PAD + 1):
		for j in range(-PAD, N + PAD + 1):
			var y := o.y + j * VOX; var s0 := _si(0, j, k)
			for i in range(-PAD, N + PAD + 1):
				var s := s0 + i
				if not ev[s]: continue
				f[s] = _smax(-vf[s], y - hg[(i + PAD) + (k + PAD) * S]) if surf else -vf[s]
	# one vertex per cell the surface passes through
	var cells := S - 1
	var vid := PackedInt32Array(); vid.resize(cells * cells * cells); vid.fill(-1)
	var walls := Out.new(); var ground := Out.new()
	var pos := PackedVector3Array(); var nrm := PackedVector3Array(); var is_ground := PackedByteArray(); var vvoid := PackedFloat32Array(); var edge := PackedFloat32Array(); var owned := PackedByteArray()
	var corner := PackedFloat32Array(); corner.resize(8)
	# the cells that need a vertex: the four round every edge the surface crosses, where this chunk owns the edge
	var want_cell := PackedByteArray(); want_cell.resize(cells * cells * cells)
	var todo := PackedInt32Array()
	var C1 := cells; var C2 := cells * cells
	for m in mixed:
		for k in range(maxi(m.z * CB - 4, 0), mini(m.z * CB, N)):
			for j in range(maxi(m.y * CB - 4, 0), mini(m.y * CB, N)):
				var s0 := _si(0, j, k); var c0 := PAD + (j + PAD) * C1 + (k + PAD) * C2
				for i in range(maxi(m.x * CB - 4, 0), mini(m.x * CB, N)):
					var a := f[s0 + i] > 0.0
					var c := c0 + i
					if (f[s0 + i + 1] > 0.0) != a:
						for cc: int in [c, c - C1, c - C2, c - C1 - C2]:
							if not want_cell[cc]: want_cell[cc] = 1; todo.append(cc)
					if (f[s0 + i + S] > 0.0) != a:
						for cc: int in [c, c - 1, c - C2, c - 1 - C2]:
							if not want_cell[cc]: want_cell[cc] = 1; todo.append(cc)
					if (f[s0 + i + S * S] > 0.0) != a:
						for cc: int in [c, c - 1, c - C1, c - 1 - C1]:
							if not want_cell[cc]: want_cell[cc] = 1; todo.append(cc)
	for cc in todo:
		var i := cc % C1 - PAD; var j := (cc / C1) % C1 - PAD; var k := cc / C2 - PAD
		var s := _si(i, j, k)
		for q in 8: corner[q] = f[s + (q & 1) + ((q >> 1) & 1) * S + (q >> 2) * S * S]
		var acc := Vector3.ZERO; var cnt := 0
		for e: Vector2i in EDGES:
			var a := corner[e.x]; var b := corner[e.y]
			if (a > 0.0) == (b > 0.0): continue
			acc += _corner(e.x).lerp(_corner(e.y), a / (a - b)); cnt += 1
		var lp := acc / cnt
		var p := o + (Vector3(i, j, k) + lp) * VOX
		var g := Vector3.ZERO                                       # the field's gradient, trilinear between the corners
		for q in 8:
			var w := (lp.x if q & 1 else 1.0 - lp.x) * (lp.y if (q >> 1) & 1 else 1.0 - lp.y) * (lp.z if (q >> 2) & 1 else 1.0 - lp.z)
			g += _grad(f, s + (q & 1) + ((q >> 1) & 1) * S + (q >> 2) * S * S) * w
		var nn := g.normalized() if g.length_squared() > 1e-10 else Vector3.UP
		var e := -99.0; var vv := 0.0
		if surf: vv = _tri(vf, s, lp); e = p.y - _bil(hg, i, k, lp) + vv
		vid[(i + PAD) + (j + PAD) * cells + (k + PAD) * cells * cells] = pos.size()
		pos.append(p); nrm.append(nn); is_ground.append(1 if e > -0.8 else 0); vvoid.append(vv); edge.append(e)
		owned.append(1 if i >= 0 and j >= 0 and k >= 0 else 0)
	if pos.is_empty(): out.ms = (Time.get_ticks_usec() - t0) / 1000.0; return out
	# the quads of every edge this chunk owns, with their vertices made on first use
	var map := PackedInt32Array(); map.resize(pos.size()); map.fill(-1)
	var gmap := PackedInt32Array(); gmap.resize(pos.size()); gmap.fill(-1)
	var faces := PackedVector3Array()
	var infos := {}
	for m in mixed:
		for k in range(maxi(m.z * CB - 4, 0), mini(m.z * CB, N)):
			for j in range(maxi(m.y * CB - 4, 0), mini(m.y * CB, N)):
				for i in range(maxi(m.x * CB - 4, 0), mini(m.x * CB, N)):
					var s := _si(i, j, k); var a := f[s]
					for ax in 3:
						var b := f[s + (1 if ax == 0 else (S if ax == 1 else S * S))]
						if (a > 0.0) == (b > 0.0): continue
						var q := _quad(vid, i, j, k, ax, cells)
						if q.x < 0 or q.y < 0 or q.z < 0 or q.w < 0: continue
						var flip := (b > a) != (ax == 1)                                 # the front faces the water, whatever shape the quad is
						for half in 2:
							var ia := q.x; var ib := q.y if half == 0 else q.z; var ic := q.z if half == 0 else q.w
							if flip: var t := ib; ib = ic; ic = t
							faces.append(pos[ia]); faces.append(pos[ib]); faces.append(pos[ic])
							var em := (edge[ia] + edge[ib] + edge[ic]) / 3.0
							if em > 0.0 and (vvoid[ia] + vvoid[ib] + vvoid[ic]) / 3.0 > KEEP:      # plain seabed: the terrain draws it
								faces.resize(faces.size() - 3); continue
							if em > -BAND:
								for id: int in [ia, ib, ic]:
									if gmap[id] < 0: gmap[id] = ground.v.size(); _ground_vertex(ground, pos[id] - nrm[id] * SINK, nrm[id])
									ground.idx.append(gmap[id])
							if em < BAND:
								for id: int in [ia, ib, ic]:
									if map[id] < 0: map[id] = walls.v.size(); walls.uv2.append(Vector2(edge[id], 0.0)); _wall_vertex(walls, pos[id], nrm[id], f, o, _info(infos, pos[id]))
									walls.idx.append(map[id])
	_formations(walls, faces, pos, nrm, owned, is_ground, o)
	var had := walls.uv2.size(); walls.uv2.resize(walls.v.size())
	for q in range(had, walls.v.size()): walls.uv2[q] = Vector2(-99.0, 0.0)
	out.walls = walls.arrays(); out.ground = ground.arrays(); out.faces = faces; out.verts = walls.v.size() + ground.v.size()
	if not faces.is_empty():
		var box := AABB(faces[0], Vector3.ZERO)
		for p in faces: box = box.expand(p)
		out.box = box
	out.ms = (Time.get_ticks_usec() - t0) / 1000.0
	return out

const LIP := 1.6                                ## how fast a void's distance can change, per metre, at most
const REACH := 2.6                              ## from a block's centre to the corners of its samples, ring included

## The voids that can change the field anywhere in the block round c (exactly: the rest are further than the nearest by more
## than its blend, and too far for their wall relief).
static func _block_list(c: Vector3, all: PackedInt32Array) -> PackedInt32Array:
	var v := WorldGen._cave_v
	var ds := PackedFloat32Array(); ds.resize(all.size())
	var best := INF
	for n in all.size():
		var o := all[n]
		ds[n] = WorldGen._cave_prim(o, c).x
		best = minf(best, ds[n] + (REACH + v[o + 19]) * LIP)
	var out := PackedInt32Array()
	for n in all.size():
		var o := all[n]
		if ds[n] - (REACH + v[o + 19]) * LIP <= maxf(WorldGen.CAVE_AMP_REACH, best + v[o + 13]): out.append(o)
	return out

## Offsets from a sample to the lattice points round it, by which of its coordinates are odd.
static var PAR: Array[PackedInt32Array] = _parity()
static func _parity() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for odd in 8:
		var l := PackedInt32Array()
		for q in 8:
			if (q & ~odd) != 0: continue
			var d := 0
			for ax in 3:
				if odd & (1 << ax): d += (1 if q & (1 << ax) else -1) * [1, S, S * S][ax]
			l.append(d)
		out.append(l)
	return out

const EDGES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7),
	Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]
static func _corner(q: int) -> Vector3: return Vector3(q & 1, (q >> 1) & 1, q >> 2)

static func _grad(f: PackedFloat32Array, s: int) -> Vector3:
	return Vector3(f[s + 1] - f[s - 1], f[s + S] - f[s - S], f[s + S * S] - f[s - S * S])

## Trilinear value inside the cell whose first sample is s.
static func _tri(f: PackedFloat32Array, s: int, l: Vector3) -> float:
	var r := 0.0
	for q in 8:
		var w := (l.x if q & 1 else 1.0 - l.x) * (l.y if (q >> 1) & 1 else 1.0 - l.y) * (l.z if (q >> 2) & 1 else 1.0 - l.z)
		r += f[s + (q & 1) + ((q >> 1) & 1) * S + (q >> 2) * S * S] * w
	return r
static func _bil(hg: PackedFloat32Array, i: int, k: int, l: Vector3) -> float:
	var a := (i + PAD) + (k + PAD) * S
	return lerpf(lerpf(hg[a], hg[a + 1], l.x), lerpf(hg[a + S], hg[a + S + 1], l.x), l.z)

## The four cells round an edge from sample (i, j, k) along axis ax, as vertex ids.
static func _quad(vid: PackedInt32Array, i: int, j: int, k: int, ax: int, cells: int) -> Vector4i:
	var c := func(x: int, y: int, z: int) -> int: return vid[(x + PAD) + (y + PAD) * cells + (z + PAD) * cells * cells]
	match ax:
		0: return Vector4i(c.call(i, j - 1, k - 1), c.call(i, j, k - 1), c.call(i, j, k), c.call(i, j - 1, k))
		1: return Vector4i(c.call(i - 1, j, k - 1), c.call(i, j, k - 1), c.call(i, j, k), c.call(i - 1, j, k))
	return Vector4i(c.call(i - 1, j - 1, k), c.call(i, j - 1, k), c.call(i, j, k), c.call(i - 1, j, k))

## Field value anywhere in the chunk's samples (clamped), for the cavity shade.
static func _at(f: PackedFloat32Array, o: Vector3, p: Vector3) -> float:
	var l := (p - o) / VOX
	var i := clampi(floori(l.x), -PAD, N + PAD - 1); var j := clampi(floori(l.y), -PAD, N + PAD - 1); var k := clampi(floori(l.z), -PAD, N + PAD - 1)
	return _tri(f, _si(i, j, k), (l - Vector3(i, j, k)).clamp(Vector3.ZERO, Vector3.ONE))

## A wall vertex. COLOR: r bare rock (0 = silt), g basalt, b calcite (karst) or bacterial mat (lava), a cavity shade.
## UV: x daylight that reaches this far in, y warmth (lava glow).
static func _wall_vertex(w: Out, p: Vector3, n: Vector3, f: PackedFloat32Array, o: Vector3, info: Dictionary) -> void:
	var kind: int = info.get("kind", 0); var heat: float = info.get("heat", 0.0); var sky: float = info.get("sky", 0.0)
	var occ := 0.0
	for e: Vector2 in [Vector2(0.6, 0.45), Vector2(1.2, 0.3), Vector2(2.2, 0.25)]:
		occ += maxf(0.0, e.x - _at(f, o, p + n * e.x)) / e.x * e.y
	var shade := clampf(1.0 - occ * 1.25, 0.25, 1.0)
	var floor_ := smoothstep(0.5, 0.85, n.y)
	var patch := WorldGen._cave_warp.get_noise_3d(p.x * 2.6 + 50.0, p.y * 2.6, p.z * 2.6)
	var c := Color(1.0, 0.0, 0.0, shade)
	match kind:
		WorldGen.CaveKind.KARST:
			c.r = 1.0 - floor_ * smoothstep(-0.35, 0.1, patch + 0.25)
			c.b = smoothstep(0.05, 0.4, patch) * (1.0 - floor_) * (0.6 + 0.4 * smoothstep(0.0, -0.8, n.y))      # flowstone: draped walls and roofs
		WorldGen.CaveKind.LAVA:
			c.r = 1.0 - floor_ * 0.45 * smoothstep(-0.2, 0.3, patch); c.g = 1.0
			c.b = smoothstep(0.15, 0.6, heat) * floor_ * smoothstep(-0.3, 0.2, patch)                       # bacterial mats where it is warm
		_:
			c.r = 1.0 - floor_ * 0.8 * smoothstep(-0.25, 0.25, patch); c.g = 0.55
	w.v.append(p); w.n.append(n); w.c.append(c); w.uv.append(Vector2(sky, heat))

## What the cave says about the 2 m block round p: kind, daylight and warmth change slowly, so one look serves a block.
static func _info(cache: Dictionary, p: Vector3) -> Dictionary:
	var k := Vector3i(floori(p.x * 0.5), floori(p.y * 0.5), floori(p.z * 0.5))
	if not cache.has(k): cache[k] = WorldGen.cave_info(Vector3(k) * 2.0 + Vector3.ONE)
	var i: Dictionary = cache[k]
	if i.is_empty(): i = WorldGen.cave_info(p); cache[k] = i
	return i

## Rock is under the seabed and outside every void; where the two meet the edge is rounded over LIP_R metres, so a way in has
## a worn lip instead of a staircase.
static func _smax(a: float, b: float) -> float:
	var h := maxf(LIP_R - absf(a - b), 0.0) / LIP_R
	return maxf(a, b) + h * h * LIP_R * 0.25

static func _ground_vertex(g: Out, p: Vector3, n: Vector3) -> void:
	var c := WorldGen.cave_ground_tint(p.x, p.z, WorldGen.surface(p.x, p.z, p.y, n.y))
	g.v.append(p); g.n.append(n); g.c.append(c); g.uv.append(Vector2.ZERO)

# ------------------------------------------------------------------------------------------------- formations
## Stalactites hang from roofs, stalagmites stand on floors, and where the two would meet a column grows. Lava tubes get small
## dark drips instead. Only vertices of this chunk's own cells start one, so a formation is made exactly once.
static func _formations(w: Out, faces: PackedVector3Array, pos: PackedVector3Array, nrm: PackedVector3Array, owned: PackedByteArray, gnd: PackedByteArray, o: Vector3) -> void:
	for i in pos.size():
		if not owned[i] or gnd[i]: continue
		var p := pos[i]; var n := nrm[i]
		if absf(n.y) < 0.72: continue
		var h := hash(Vector3i(floori(p.x * 2.0), floori(p.y * 2.0), floori(p.z * 2.0)))
		var r0 := float(h & 0xFFFF) / 65535.0
		if r0 > 0.16: continue
		var info := WorldGen.cave_info(p)
		if info.is_empty() or int(info.flags) & WorldGen.CF_SQUEEZE: continue
		var kind: int = info.kind
		if kind == WorldGen.CaveKind.FISSURE: continue
		var zone := smoothstep(-0.15, 0.45, WorldGen._cave_warp.get_noise_3d(p.x * 0.9 + 300.0, p.y * 0.9, p.z * 0.9))
		var r1 := float((h >> 16) & 0xFFFF) / 65535.0; var r2 := float((h >> 8) & 0xFF) / 255.0
		var ceiling := n.y < 0.0
		if kind == WorldGen.CaveKind.LAVA:
			if not ceiling or r0 > 0.12: continue
			var ln := lerpf(0.12, 0.38, r1)
			_cone(w, faces, p + Vector3(0, 0.08, 0), Vector3.DOWN, ln, ln * 0.22, 5, Color(1, 1, 0.05, 0.8), Vector2(0.0, float(info.heat)), false)
			continue
		var chance := (0.035 + 0.11 * zone) if ceiling else (0.012 + 0.03 * zone)
		if r0 > chance: continue
		var free := _free(p + Vector3(0, -0.2 if ceiling else 0.2, 0), Vector3.DOWN if ceiling else Vector3.UP, 5.0)
		var tint := Color(1.0, 0.0, 1.0, 0.9)
		if free < 4.2 and free > 1.2 and zone > 0.3 and r2 < 0.45:                 # a column: roof to floor
			var end := p + (Vector3.DOWN if ceiling else Vector3.UP) * (free + 0.35)
			var a := end if ceiling else p; var b := p if ceiling else end
			_column(w, faces, a + Vector3(0, -0.2, 0), b + Vector3(0, 0.2, 0), lerpf(0.28, 0.65, r1), tint, Vector2(float(info.sky), 0.0))
		elif ceiling:
			var ln := minf(lerpf(0.35, 2.4, r1 * r1), free * 0.45)
			if ln < 0.25: continue
			_cone(w, faces, p + Vector3(0, 0.12, 0), Vector3.DOWN, ln, ln * lerpf(0.09, 0.16, r2), 6, tint, Vector2(float(info.sky), 0.0), ln > 1.4)
		else:
			var ln := minf(lerpf(0.3, 1.6, r1 * r1), free * 0.35)
			if ln < 0.25: continue
			_cone(w, faces, p - Vector3(0, 0.12, 0), Vector3.UP, ln, ln * lerpf(0.22, 0.34, r2), 7, tint, Vector2(float(info.sky), 0.0), ln > 0.7, true)

## Metres of water from p along dir before rock, up to `reach`.
static func _free(p: Vector3, dir: Vector3, reach: float) -> float:
	var d := 0.0
	while d < reach:
		var v := WorldGen.cave_void(p + dir * d)
		if v >= -0.05: return d
		d += clampf(-v * 0.8, 0.25, 1.0)
	return reach

## A tapering, slightly knobbly cone from `base` along `axis`. Big ones go into the collider too.
static func _cone(w: Out, faces: PackedVector3Array, base: Vector3, axis: Vector3, ln: float, r0: float, sides: int, col: Color, uv: Vector2, solid: bool, blunt := false) -> void:
	var x := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized(); var z := axis.cross(x)
	var rings := 5; var first := w.v.size()
	var seed_ := base.x * 3.1 + base.z * 1.7
	for r in rings:
		var u := float(r) / (rings - 1)
		var rad := r0 * (pow(1.0 - u, 1.25) if not blunt else sqrt(maxf(0.0, 1.0 - u * u * u)) * (1.0 - 0.35 * u))
		rad *= 1.0 + 0.12 * sin(u * 9.0 + seed_)
		var c := base + axis * ln * u + (x * sin(seed_ + u * 3.0) + z * cos(seed_ * 1.3 + u * 2.0)) * ln * 0.03 * u
		for s in sides:
			var a := TAU * s / sides + seed_
			var d := x * cos(a) + z * sin(a)
			w.v.append(c + d * rad); w.n.append((d + axis * (r0 / ln) * 0.8).normalized())
			var sh := col; sh.a *= lerpf(0.6, 1.0, u if axis.y < 0.0 else 1.0 - u * 0.4)
			w.c.append(sh); w.uv.append(uv)
	var tip := w.v.size(); w.v.append(base + axis * ln * (1.04 if not blunt else 1.0)); w.n.append(axis); w.c.append(col); w.uv.append(uv)
	for r in rings - 1:
		for s in sides:
			var a := first + r * sides + s; var b := first + r * sides + (s + 1) % sides
			_tri_out(w, faces, a, b, b + sides, solid); _tri_out(w, faces, a, b + sides, a + sides, solid)
	for s in sides:
		_tri_out(w, faces, first + (rings - 1) * sides + s, first + (rings - 1) * sides + (s + 1) % sides, tip, solid)

static func _column(w: Out, faces: PackedVector3Array, a: Vector3, b: Vector3, r: float, col: Color, uv: Vector2) -> void:
	var axis := (b - a).normalized(); var ln := a.distance_to(b)
	var x := Vector3.RIGHT; var z := Vector3.BACK
	var rings := maxi(4, int(ln / 0.5)); var sides := 9; var first := w.v.size(); var seed_ := a.x * 2.3 + a.z
	for q in rings + 1:
		var u := float(q) / rings
		var rad := r * (0.55 + 0.45 * (pow(absf(u * 2.0 - 1.0), 2.2) * 1.6 + 0.25)) * (1.0 + 0.1 * sin(u * 13.0 + seed_))
		var c := a + axis * ln * u
		for s in sides:
			var ang := TAU * s / sides + seed_
			var d := x * cos(ang) + z * sin(ang)
			var bump := 1.0 + 0.08 * sin(ang * 3.0 + u * 7.0 + seed_)
			w.v.append(c + d * rad * bump); w.n.append(d); w.c.append(col); w.uv.append(uv)
	for q in rings:
		for s in sides:
			var i0 := first + q * sides + s; var i1 := first + q * sides + (s + 1) % sides
			_tri_out(w, faces, i0, i1 + sides, i1, true); _tri_out(w, faces, i0, i0 + sides, i1 + sides, true)

## A triangle whose outer side is where its vertex normals point.
static func _tri_out(w: Out, faces: PackedVector3Array, a: int, b: int, c: int, solid: bool) -> void:
	var want := w.n[a] + w.n[b] + w.n[c]
	if (w.v[c] - w.v[a]).cross(w.v[b] - w.v[a]).dot(want) < 0.0: var t := b; b = c; c = t
	w.idx.append_array([a, b, c])
	if solid: faces.append_array([w.v[a], w.v[b], w.v[c]])
