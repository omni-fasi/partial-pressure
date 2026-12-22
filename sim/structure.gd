class_name Structure
extends RefCounted
## A buildable pressure hull on a CELL grid: the seabed base, or one submarine.
## Faces between cells hold panels. Sealed groups of cells become Compartments. Devices and lines live in local space.

signal panel_changed(key: Vector4i)          ## placed, removed, opened, damaged visibly
signal compartments_changed()
signal device_added(d: Device)
signal device_removed(d: Device)
signal line_added(l: Line)
signal line_removed(l: Line)
signal nets_changed()

const DIRS: Array[Vector3i] = [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,1,0), Vector3i(0,-1,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
const CD := 0.6
const HULL_U := 0.5                          ## W/(m2 K) default

var uid := 0
var kind := "base"                           ## base | sub
var name := "Base"
var xform := Transform3D.IDENTITY            ## structure-local to world; subs update it every physics frame
var body: Node3D                             ## the node that shows it (StructureView / SubBody), may be null
var panels := {}                             ## Vector4i -> Panel3
var compartments: Array[Compartment] = []
var cell_comp := {}                          ## Vector3i -> Compartment
var devices := {}                            ## uid -> Device
var lines := {}                              ## uid -> Line
var nets: Array[Net] = []
var lockers: Array[Device] = []              ## kept by Stores while lockers_known
var lockers_known := false

var _dirty_rooms := false
var _dirty_nets := false
var _openings: Array = []                    ## [Panel3, Compartment|null (negative side), Compartment|null (positive side)]
var _openings_dirty := true
var _loads: Array[Panel3] = []               ## sealing panels between different rooms, see _refresh_loads()
var _load_pos := PackedVector3Array()        ## their local face centres
var _load_ab: Array[Vector2i] = []           ## index into `compartments` of the negative and positive side, -1 = sea
var _load_rating := PackedFloat32Array()
var _loads_dirty := true
var _comp_p := PackedFloat32Array()          ## per compartment, this step: pressure and local water level
var _comp_l := PackedFloat32Array()
var _next_comp := 1
var _creak_t := {}

# ------------------------------------------------------------------------------------------------- grid helpers
static func cell_of(p: Vector3) -> Vector3i: return Vector3i((p / Defs.CELL).floor())
static func cell_center(c: Vector3i) -> Vector3: return (Vector3(c) + Vector3.ONE * 0.5) * Defs.CELL
static func face_key(c: Vector3i, dir: Vector3i) -> Vector4i:
	if dir.x + dir.y + dir.z < 0: c += dir
	return Vector4i(c.x, c.y, c.z, 0 if dir.x != 0 else (1 if dir.y != 0 else 2))
static func face_cells(k: Vector4i) -> Array[Vector3i]:
	var a := Vector3i(k.x, k.y, k.z)
	return [a, a + axis_vec(k.w)]
static func axis_vec(axis: int) -> Vector3i: return [Vector3i(1,0,0), Vector3i(0,1,0), Vector3i(0,0,1)][axis]
static func face_center(k: Vector4i) -> Vector3:
	return cell_center(Vector3i(k.x, k.y, k.z)) + Vector3(axis_vec(k.w)) * Defs.CELL * 0.5
func to_local(world: Vector3) -> Vector3: return xform.affine_inverse() * world
func to_world(local: Vector3) -> Vector3: return xform * local
func comp_at_local(p: Vector3) -> Compartment: return cell_comp.get(cell_of(p))
func sea_pressure_local(p: Vector3) -> float: return Ocean.pressure((xform * p).y)

# ------------------------------------------------------------------------------------------------- panels
func set_panel(key: Vector4i, type: String) -> Panel3:
	var p := Panel3.new(key, type)
	panels[key] = p; _dirty_rooms = true; _openings_dirty = true
	panel_changed.emit(key)
	return p

## Removes a panel. If it was holding gas in or water out, an open frame stays behind so the room floods instead of vanishing.
func remove_panel(key: Vector4i) -> void:
	if not panels.has(key): return
	var c := face_cells(key)
	var a: Compartment = cell_comp.get(c[0]); var b: Compartment = cell_comp.get(c[1])
	var holds := panels[key] as Panel3
	if holds.seals() and a != b and (a == null or b == null) and holds.type != "frame":
		var room := a if a else b
		if not room.flooded():
			set_panel(key, "frame")
			return
	panels.erase(key); _dirty_rooms = true; _openings_dirty = true
	panel_changed.emit(key)

func set_open(key: Vector4i, open: bool) -> bool:
	var p: Panel3 = panels.get(key)
	if p == null or not p.def.get("operable", false) or p.locked or p.ruptured: return false
	p.open = open; _openings_dirty = true
	panel_changed.emit(key)
	return true

func repair_panel(key: Vector4i, amount: float) -> void:
	var p: Panel3 = panels.get(key)
	if p == null: return
	var before := p.breach_area()
	p.hp = minf(1.0, p.hp + amount)
	if p.hp >= 0.35: p.ruptured = false
	if p.breach_area() != before: _openings_dirty = true; panel_changed.emit(key)

func damage_panel(key: Vector4i, amount: float) -> void:
	var p: Panel3 = panels.get(key)
	if p == null or p.ruptured: return
	var before := p.hp
	p.hp = maxf(0.0, p.hp - amount)
	if before >= 0.6 and p.hp < 0.6:
		_openings_dirty = true; panel_changed.emit(key); Events.panel_breached.emit(self, key)
	if p.hp <= 0.0:
		p.ruptured = true; _openings_dirty = true
		panel_changed.emit(key); Events.panel_ruptured.emit(self, key)

# ------------------------------------------------------------------------------------------------- compartments
func _seals(c: Vector3i, d: Vector3i) -> bool:
	var p: Panel3 = panels.get(face_key(c, d))
	return p != null and p.seals()

func rebuild_compartments() -> void:
	_dirty_rooms = false; _openings_dirty = true; _loads_dirty = true
	var old := cell_comp
	cell_comp = {}
	var made: Array[Compartment] = []
	if not panels.is_empty():
		# The cells either side of every sealing plate are seeds. A flood that reaches the edge of the box around the hull, or a
		# cell already known to be open sea, is open sea and stops right there: the water round a big base is never walked in full.
		var lo := Vector3i.ONE * (1 << 20); var hi := -lo
		var shut := {}; var seeds: Array[Vector3i] = []
		for k: Vector4i in panels:
			var a := Vector3i(k.x, k.y, k.z); var b := a + DIRS[k.w * 2]
			lo = lo.min(a); hi = hi.max(b)
			if (panels[k] as Panel3).seals(): shut[k] = true; seeds.append(a); seeds.append(b)
		lo -= Vector3i.ONE; hi += Vector3i.ONE
		var seen := {}                                     # cell -> 1 in a room (or the flood under way), 2 open sea
		for s in seeds:
			if seen.has(s): continue
			var group: Array[Vector3i] = [s]; var sea := false
			seen[s] = 1
			var i := 0
			while i < group.size() and not sea:
				var c := group[i]; i += 1
				for j in 6:
					var q := c + DIRS[j]
					if q.x < lo.x or q.y < lo.y or q.z < lo.z or q.x > hi.x or q.y > hi.y or q.z > hi.z: sea = true; break
					var f := c if j % 2 == 0 else q                # DIRS alternate +axis, -axis: the face belongs to the lower cell
					if shut.has(Vector4i(f.x, f.y, f.z, j >> 1)): continue
					var was: int = seen.get(q, 0)
					if was == 2: sea = true; break
					if was == 0: seen[q] = 1; group.append(q)
			if sea:
				for c in group: seen[c] = 2
				continue
			var comp := Compartment.new(); comp.setup(group)
			for c in group: cell_comp[c] = comp
			made.append(comp)
	# carry contents over, cell by cell
	for comp in made:
		var energy := 0.0; var cap := 0.0; var best := {}
		var mix := GasMix.new(); var water := 0.0
		for c in comp.cells:
			var o: Compartment = old.get(c)
			if o == null:                                  # was open sea: sealed full of water
				water += Defs.CELL_VOL
				var pw := Ocean.pressure((xform * cell_center(c)).y)
				comp.p_full = maxf(comp.p_full, pw)
				energy += Ocean.temperature((xform * cell_center(c)).y) * 1000.0; cap += 1000.0
			else:
				var f := 1.0 / o.cells.size()
				for g in Defs.GAS_COUNT: mix.n[g] += o.mix.n[g] * f
				water += o.water * f; comp.p_full = o.p_full
				energy += o.temp * 1000.0; cap += 1000.0
				best[o] = best.get(o, 0) + 1
		comp.temp = energy / maxf(cap, 1.0); mix.temp = comp.temp
		comp.mix = mix; comp.water = minf(water, comp.volume)
		var top := 0
		for o in best:
			if best[o] > top: top = best[o]; comp.id = o.id; comp.name = o.name
		for other in made:
			if other != comp and other.id == comp.id: comp.id = 0
		if comp.id == 0:
			comp.id = _next_comp; _next_comp += 1; comp.name = "Room %d" % comp.id
	compartments = made
	_compute_ua()
	compartments_changed.emit()

func _compute_ua() -> void:
	for c in compartments: c.ua = 0.0
	for k: Vector4i in panels:
		var a: Compartment = cell_comp.get(Vector3i(k.x, k.y, k.z)); var b: Compartment = cell_comp.get(Vector3i(k.x, k.y, k.z) + DIRS[k.w * 2])
		if a == b: continue
		var u: float = panels[k].def.get("u", HULL_U) * Defs.FACE_AREA
		if a and not b: a.ua += u
		elif b and not a: b.ua += u

func _refresh_openings() -> void:
	_openings_dirty = false; _openings.clear()
	for k: Vector4i in panels:
		var p: Panel3 = panels[k]
		if p.open_area() <= 0.0: continue
		var s := face_cells(k)
		var a: Compartment = cell_comp.get(s[0]); var b: Compartment = cell_comp.get(s[1])
		if a != b: _openings.append([p, a, b])

# ------------------------------------------------------------------------------------------------- flows
func _step_flows(dt: float) -> void:
	if _openings_dirty: _refresh_openings()
	for o in _openings:
		var p: Panel3 = o[0]
		var area := p.open_area(); var c := face_center(p.key)
		if p.key.w == 1:
			_flow(o[1], o[2], c, area, dt)
			_overturn(o[1], o[2], c, area, dt)
		else:
			_flow(o[1], o[2], c + Vector3(0, -0.95, 0), area * 0.5, dt)
			_flow(o[1], o[2], c + Vector3(0, 0.55, 0), area * 0.5, dt)
		if o[1] and o[2] and area > 0.1: _mix_air(o[1], o[2], c.y, area, dt)

## Pressure-driven flow through an opening of `area` at local point `at`. A null side is the open sea.
func _flow(a: Compartment, b: Compartment, at: Vector3, area: float, dt: float) -> void:
	var sea := sea_pressure_local(at)
	var pa := a.pressure_at(at.y) if a else sea
	var pb := b.pressure_at(at.y) if b else sea
	var dp := pa - pb
	if absf(dp) < 0.005: return
	var src := a if dp > 0.0 else b
	var dst := b if dp > 0.0 else a
	dp = absf(dp)
	var wet := src == null or src.flooded() or src.is_wet_at(at.y)
	if wet:
		var q := CD * area * sqrt(2000.0 * dp / Defs.RHO) * dt
		var stiff := 0.0
		if dst: stiff += dst.stiffness() if not dst.flooded() else 1e9
		if src: stiff += src.stiffness() if not src.flooded() else 0.0
		if stiff > 0.0: q = minf(q, 0.5 * dp / stiff)
		if dst and dst.flooded(): dst.p_full = lerpf(dst.p_full, dst.p_full + dp, clampf(area * dt * 5.0, 0.0, 0.5))
		if src: q = minf(q, src.water)
		if dst: q = minf(q, dst.volume - dst.water)
		if q <= 0.0: return
		var t := src.temp if src else Ocean.temperature((xform * at).y)
		if src: src.water -= q
		if dst: dst.add_water(q, t)
		if dst and dst.flooded() and not src: dst.p_full = sea
	else:
		var vg := src.gas_volume(); var tot := src.mix.total()
		if tot < 1e-6: return
		var rho := maxf(src.pressure() * src.mix.molar_mass() / (Defs.R * src.temp), 0.05)
		var moles := tot / vg * CD * area * sqrt(2000.0 * dp / rho) * dt
		var k := Defs.R * src.temp / vg
		if dst and not dst.flooded(): k += Defs.R * dst.temp / dst.gas_volume()
		moles = minf(moles, 0.5 * dp / k)
		var m := src.mix.take(moles)
		if dst: dst.add_gas(m)
		else:
			src.vent_out += moles / dt

## Water resting above gas through a floor/ceiling opening cannot stay there: it falls, gas rises.
func _overturn(a: Compartment, b: Compartment, at: Vector3, area: float, dt: float) -> void:
	# negative side is below, positive side is above
	var above_wet := b == null or b.flooded() or b.is_wet_at(at.y + 0.05)
	var below_gas := a != null and not a.flooded() and not a.is_wet_at(at.y - 0.05)
	if not (above_wet and below_gas): return
	var q := minf(0.25 * area * dt, a.volume - a.water)
	if b: q = minf(q, b.water)
	var gas := a.mix.take_fraction(q / a.gas_volume())
	a.add_water(q, b.temp if b else Ocean.temperature((xform * at).y))
	if b: b.water -= q; b.add_gas(gas)
	else: a.vent_out += gas.total() / dt

func _mix_air(a: Compartment, b: Compartment, y: float, area: float, dt: float) -> void:
	if a.flooded() or b.flooded() or a.is_wet_at(y + 0.8) or b.is_wet_at(y + 0.8): return
	var v := area * 0.35 * dt
	var ma := a.mix.take_fraction(minf(0.4, v / a.gas_volume()))
	var mb := b.mix.take_fraction(minf(0.4, v / b.gas_volume()))
	a.add_gas(mb); b.add_gas(ma)

## Panels that carry a load, made once per room rebuild: a 300-plate base would otherwise redo the same lookups every step.
func _refresh_loads() -> void:
	_loads_dirty = false; _loads.clear(); _load_pos.clear(); _load_ab.clear(); _load_rating.clear()
	var index := {}
	for i in compartments.size(): index[compartments[i]] = i
	for k: Vector4i in panels:
		var p: Panel3 = panels[k]
		if not p.seals() or p.def.get("always_open", false): continue
		var s := face_cells(k)
		var a: Compartment = cell_comp.get(s[0]); var b: Compartment = cell_comp.get(s[1])
		if a == b: p.load_kpa = 0.0; continue
		_loads.append(p); _load_pos.append(face_center(k)); _load_ab.append(Vector2i(index.get(a, -1), index.get(b, -1))); _load_rating.append(maxf(p.rating(), 1.0))

func _step_loads(dt: float) -> void:
	if _loads_dirty: _refresh_loads()
	var n := compartments.size()
	_comp_p.resize(n); _comp_l.resize(n)
	for i in n: _comp_p[i] = compartments[i].pressure(); _comp_l[i] = compartments[i].level()
	for i in _loads.size():
		var p: Panel3 = _loads[i]; var c := _load_pos[i]; var ab := _load_ab[i]
		var sea := Ocean.pressure((xform * c).y)
		var pa := sea; var pb := sea
		if ab.x >= 0: pa = _comp_p[ab.x] + (Defs.RHO_G * (_comp_l[ab.x] - c.y) if c.y < _comp_l[ab.x] else 0.0)
		if ab.y >= 0: pb = _comp_p[ab.y] + (Defs.RHO_G * (_comp_l[ab.y] - c.y) if c.y < _comp_l[ab.y] else 0.0)
		p.load_kpa = pa - pb
		if p.ruptured: continue
		var r := absf(p.load_kpa) / _load_rating[i]
		if r > 0.8 and randf() < dt * 0.06 * r: Events.panel_creak.emit(self, p.key, r)
		if r > 1.0: damage_panel(p.key, (r - 1.0) * 0.04 * dt + 0.002 * dt)

# ------------------------------------------------------------------------------------------------- devices and lines
func add_device(def_id: String, local_xform: Transform3D, uid_ := 0) -> Device:
	var def := Registry.device(def_id)
	if def.is_empty(): push_error("unknown device " + def_id); return null
	var d: Device = load(def.script).new() if def.has("script") and ResourceLoader.exists(def.script) else Device.new()
	d.uid = uid_ if uid_ > 0 else Sim.next_uid()
	d.def_id = def_id; d.def = def; d.structure = self; d.xform = local_xform
	d.cell = cell_of(local_xform * mount_probe(def.get("mount", "floor")))
	d.nets.resize(d.ports().size())
	d.set_fit(Assembly.standard_fit(def_id))              # finished, whoever asks: only the build tool makes a frame of it (Assembly.begin)
	d._setup()
	devices[d.uid] = d; _dirty_nets = true; lockers_known = false
	device_added.emit(d)
	return d

func remove_device(uid_: int) -> void:
	var d: Device = devices.get(uid_)
	if d == null: return
	for l: Line in lines.values():
		if l.a.get("dev", 0) == uid_ or l.b.get("dev", 0) == uid_: remove_line(l.uid)
	d.on_removed(); devices.erase(uid_); _dirty_nets = true; lockers_known = false
	device_removed.emit(d)
	d.nets.clear()

## A point just inside the room for a device whose origin sits on a floor, wall or ceiling.
static func mount_probe(mount: String) -> Vector3:
	match mount:
		"wall": return Vector3(0, 0, 0.3)
		"ceiling": return Vector3(0, -0.3, 0)
	return Vector3(0, 0.3, 0)

func port_local(d: Device, i: int) -> Vector3: return d.xform * (d.ports()[i].get("pos", Vector3.ZERO) as Vector3)
func port_dir(d: Device, i: int) -> Vector3: return d.xform.basis * (d.ports()[i].get("dir", Vector3.UP) as Vector3)

func add_line(type: String, tier: int, a: Dictionary, b: Dictionary, pts: PackedVector3Array) -> Line:
	var l := Line.new(); l.uid = Sim.next_uid(); l.type = type; l.tier = tier; l.a = a; l.b = b; l.setup(pts)
	lines[l.uid] = l; _dirty_nets = true
	line_added.emit(l)
	return l

## Removing a line also removes tees that hang off it.
func remove_line(uid_: int) -> void:
	var l: Line = lines.get(uid_)
	if l == null: return
	lines.erase(uid_); _dirty_nets = true
	line_removed.emit(l)
	l.net = null
	for o: Line in lines.values():
		if o.a.get("line", 0) == uid_ or o.b.get("line", 0) == uid_: remove_line(o.uid)

func break_line(uid_: int, broken := true) -> void:
	var l: Line = lines.get(uid_)
	if l: l.broken = broken; _dirty_nets = true; line_removed.emit(l); line_added.emit(l)

func rebuild_nets() -> void:
	_dirty_nets = false
	# remember contents as shares of member volume
	var share := {}
	for net in nets:
		if net.type != Defs.NET_GAS and net.type != Defs.NET_WATER: continue
		for m in _members(net): share[m[0]] = [net, m[1] / maxf(net.volume, 1e-6)]
	var parent := {}
	var find := func(x: String) -> String:
		while parent[x] != x: x = parent[x]
		return x
	for d: Device in devices.values():
		for i in d.ports().size(): parent["p%d:%d" % [d.uid, i]] = "p%d:%d" % [d.uid, i]
	for l: Line in lines.values(): parent["l%d" % l.uid] = "l%d" % l.uid
	for l: Line in lines.values():
		if l.broken: continue
		for e: Dictionary in [l.a, l.b]:
			var other := ("p%d:%d" % [e.dev, e.port]) if e.has("dev") else ("l%d" % e.line if e.has("line") else "")
			if parent.has(other): parent[find.call("l%d" % l.uid)] = find.call(other)
	var by_root := {}
	for d: Device in devices.values():
		for i in d.ports().size():
			var r: String = find.call("p%d:%d" % [d.uid, i])
			var net: Net = by_root.get(r)
			if net == null: net = Net.new(); net.type = d.port_type(i); by_root[r] = net
			net.ports.append([d, i]); d.nets[i] = net
	for l: Line in lines.values():
		var r: String = find.call("l%d" % l.uid)
		var net: Net = by_root.get(r)
		if net == null: net = Net.new(); net.type = l.type; by_root[r] = net
		net.lines.append(l); l.net = net
	nets.assign(by_root.values())
	for net in nets:
		if net.type != Defs.NET_GAS and net.type != Defs.NET_WATER: continue
		for m in _members(net):
			net.volume += m[1]
			if share.has(m[0]):
				var s: Array = share[m[0]]
				net.mix.merge((s[0] as Net).mix.scaled(s[1])); net.water += (s[0] as Net).water * s[1]
	nets_changed.emit()

func _members(net: Net) -> Array:
	var out := []
	for p in net.ports: out.append(["p%d:%d" % [p[0].uid, p[1]], p[0].port_volume(p[1])])
	for l in net.lines: out.append(["l%d" % l.uid, l.volume()])
	return out

# ------------------------------------------------------------------------------------------------- step
func step(dt: float) -> void:
	if _dirty_rooms: rebuild_compartments()
	if _dirty_nets: rebuild_nets()
	for c in compartments: c.vent_out = 0.0
	for i in 2: _step_flows(dt * 0.5)
	for c in compartments:
		c.vent_out *= 0.5
		var t := Ocean.temperature((xform * Vector3(0, c.level(), 0)).y)
		if c.ua > 0.0: c.add_heat((t - c.temp) * c.ua * dt)
	for net in nets:
		if net.type == Defs.NET_POWER:
			net.step_power(dt)
			if net.overload > 4.0: _burn(net)
		elif net.type == Defs.NET_GAS and net.lines.size() > 0 and net.pressure() > net.capacity(): _burst(net)
	for d: Device in devices.values():
		if d.stage != 0: d.tick(dt)                       # a frame does nothing; its status is kept by Assembly
	_step_loads(dt)

func _burn(net: Net) -> void:
	net.overload = 0.0
	var weak: Line = net.lines[0]
	for l in net.lines:
		if l.capacity() < weak.capacity() or (l.capacity() == weak.capacity() and randf() < 0.3): weak = l
	Events.line_burned.emit(self, weak); break_line(weak.uid)

func _burst(net: Net) -> void:
	var l: Line = net.lines.pick_random()
	var out := net.mix.take_fraction(0.6)
	var c := comp_at_local(l.points[l.points.size() / 2])
	if c: c.add_gas(out)
	Events.line_burst.emit(self, l); break_line(l.uid)

func dispose() -> void:
	for d: Device in devices.values(): d.structure = null; d.nets.clear()
	for n in nets: n.ports.clear(); n.lines.clear()
	devices.clear(); lockers.clear(); lockers_known = false; lines.clear(); nets.clear(); panels.clear(); compartments.clear(); cell_comp.clear(); _openings.clear(); _loads.clear(); body = null

func to_data() -> Dictionary:
	if _dirty_rooms: rebuild_compartments()
	if _dirty_nets: rebuild_nets()
	var comps := []
	for c in compartments: comps.append([c.cells[0], c.mix.to_data(), c.water, c.temp, c.p_full, c.name, c.id])
	var nd := []
	for n in nets:
		if n.mix.total() > 0.0 or n.water > 0.0:
			nd.append([("l%d" % n.lines[0].uid) if n.lines.size() > 0 else ("p%d:%d" % [n.ports[0][0].uid, n.ports[0][1]]), n.mix.to_data(), n.water])
	return {"uid": uid, "kind": kind, "name": name, "xf": xform,
		"panels": panels.values().map(func(p): return p.to_data()),
		"devices": devices.values().map(func(d): return d.to_data()),
		"lines": lines.values().map(func(l): return l.to_data()), "comps": comps, "nets": nd, "nc": _next_comp}

func from_data(d: Dictionary) -> void:
	uid = d.uid; kind = d.kind; name = d.name; xform = d.xf; _next_comp = d.nc
	for p in d.panels: panels[p[0]] = Panel3.from_data(p)
	for e in d.devices:
		var dev := add_device(e.id, e.xf, e.uid)
		if dev: dev.from_data(e)
	for l in d.lines: lines[l[0]] = Line.from_data(l)
	rebuild_compartments(); rebuild_nets()
	for c in d.comps:
		var comp: Compartment = cell_comp.get(c[0])
		if comp: comp.mix = GasMix.from_data(c[1]); comp.water = c[2]; comp.temp = c[3]; comp.p_full = c[4]; comp.name = c[5]; comp.id = c[6]
	_next_comp = d.nc                                       # rebuild_compartments() above numbered the rooms afresh; the saved numbers won
	for comp in compartments: _next_comp = maxi(_next_comp, comp.id + 1)
	for n in d.nets:
		for net in nets:
			for m in _members(net):
				if m[0] == n[0]: net.mix = GasMix.from_data(n[1]); net.water = n[2]
