class_name Sets
extends RefCounted
## Ready-made rooms and kept boat designs (docs/ROUND4.md 4J and 5). Static, no nodes.
## A plan has the format of vehicles/templates.gd: {cells, lo, hi, parts, cost, rooms}, parts being ["panel", key, type] |
## ["device", name, id, xf, settings, extra?] | ["line", type, tier, from, port, to, port, len, points?]. With points a line lies exactly
## there, without them it is routed. In a kept design a line may hang off another line: its end is then "l<index of that part>", port -1.
## Set space: cell (0,0,0) holds the door, which looks along +Z; the rest lies behind it. frame() turns and moves it into the base.
##   survey(s, id, at, turns)    what placing it there means: {why, keep, swap, touch, cells, door}
##   bill(s, id, at, turns)      {cost, swap, hooks, why}: what is paid there (plates shared with the base are not paid twice)
##   begin() -> job, step(job, n)                         a job is plain data (the structure by uid): the builder steps it and saves it
##   capture(), keep(), kept_plan(), add_part(), fit_out()        boat designs, used by the yard
const Art := preload("res://build/line_art.gd")
const PanelArt := preload("res://build/panel_art.gd")
const Router := preload("res://build/line_router.gd")
const Tool := preload("res://build/tool_base.gd")
const Starter := preload("res://main/starter_base.gd")
const NAMES: Array[String] = ["set_room", "set_power", "set_air", "set_workshop"]
const TITLES := {"set_room": "Dry room", "set_power": "Power room", "set_air": "Air room", "set_workshop": "Workshop"}
const ABOUT := {
	"set_room": "Two cells of steel with a door, a lamp and an active vent. A place to live.",
	"set_power": "Two batteries behind a breaker. Against the base it cables itself up.",
	"set_air": "Makes oxygen, keeps a tank of it and takes the CO2 out. Hydrogen goes overboard.",
	"set_workshop": "Smelter, fabricator, locker and a rack for parts, all on one cable.",
}
const PARTS_PER_S := 9.0
const H := 0.07                            ## machines sit this far off the plane of a plate
const DOOR := Vector3i(0, 0, 1)            ## the door looks this way in set space
const PIVOT := Vector3(1.25, 0.0, 1.25)
const REACH := 11.0                        ## m of cable or pipe a set lays by itself to meet the base
const MOST_KEPT := 12
## What a set joins to the base it stands against: its own ports, and what they look for. "tank": rather a tank than a feed line.
const HOOKS := {
	"set_room": [{"type": "power", "tier": 0, "ends": ["vent", "lamp"]}, {"type": "gas", "tier": 0, "ends": ["vent"]}],
	"set_power": [{"type": "power", "tier": 1, "ends": ["breaker:1"]}],
	"set_air": [{"type": "power", "tier": 0, "ends": ["electrolyser", "vent", "scrubber", "monitor"]}, {"type": "gas", "tier": 0, "ends": ["tank"], "tank": true}],
	"set_workshop": [{"type": "power", "tier": 0, "ends": ["smelter", "fabricator"]}],
}
static var folder := "user://designs/"     ## tests keep theirs elsewhere
static var _plans := {}
static var _bill := {}                     ## the last one asked for, see bill()
static var _kept := {}                     ## file name -> shown name, read once per folder
static var _kept_of := ""

static func title(id: String) -> String: return TITLES.get(id, id)
## An empty plan for an unknown id.
static func plan(id: String) -> Dictionary:
	if not NAMES.has(id): return _blank()
	if not _plans.has(id): _plans[id] = _finish(_draw(id))
	return _plans[id]
static func cost(id: String) -> Dictionary: return plan(id).cost
static func _blank() -> Dictionary: return {"cells": [], "lo": Vector3.ZERO, "hi": Vector3.ZERO, "parts": [], "cost": {}, "rooms": {}}

# ------------------------------------------------------------------------------------------------- the four rooms
static func _wall(p: Vector3, n: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), p)
static func _floor(p: Vector3, turns := 0) -> Transform3D: return Transform3D(_yaw(turns), p)
static func _yaw(turns: int) -> Basis: var b := Basis(Vector3.UP, turns * PI * 0.5); return Basis(b.x.round(), b.y.round(), b.z.round())

static func _draw(id: String) -> Dictionary:
	var a := Vector3i.ZERO; var back := Vector3i(0, 0, -1); var L := H; var R := 2.5 - H; var top := 2.5 - H
	var p := {"cells": [a] if id == "set_power" else [a, back], "parts": [], "at": {}, "cost": {}, "rooms": {a: title(id)}, "lo": Vector3.ZERO, "hi": Vector3.ONE * 2.5}
	if id != "set_power": p.lo.z = -2.5
	match id:
		"set_room":
			_dev(p, "vent", "room_vent", _wall(Vector3(L, 1.75, -0.95), Vector3.RIGHT), {"mode": "Hold oxygen", "o2_target": 21.0})
			_dev(p, "lamp", "light_ceiling", _floor(Vector3(1.25, top, 0.0)))
			_wire(p, "power", 0, ["vent", "lamp"])
		"set_power":
			_dev(p, "battery_a", "battery_small", _floor(Vector3(0.62, H, 0.47)))
			_dev(p, "battery_b", "battery_small", _floor(Vector3(1.56, H, 0.47)))
			_dev(p, "breaker", "breaker", _wall(Vector3(R, 1.45, 1.35), Vector3.LEFT))
			_dev(p, "lamp", "light_wall", _wall(Vector3(L, 1.75, 1.3), Vector3.RIGHT))
			_wire(p, "power", 1, ["battery_a", "battery_b", "breaker", "lamp"])
		"set_air":
			_dev(p, "electrolyser", "electrolyzer", _floor(Vector3(0.56, H, -1.45), 1))
			_dev(p, "tank", "tank_gas", _floor(Vector3(1.84, H, -1.88), 3))
			_dev(p, "overboard", "sea_vent", _wall(Vector3(L, 1.95, -0.35), Vector3.RIGHT))
			_dev(p, "vent", "room_vent", _wall(Vector3(L, 1.6, 0.95), Vector3.RIGHT), {"mode": "Hold oxygen", "o2_target": 21.0})
			_dev(p, "scrubber", "scrubber_lime", _wall(Vector3(R, 1.5, -0.55), Vector3.LEFT), {"load": 1})
			_dev(p, "monitor", "wall_monitor", _wall(Vector3(R, 1.6, 1.0), Vector3.LEFT))
			_dev(p, "lamp", "light_ceiling", _floor(Vector3(1.25, top, 0.0)))
			_wire(p, "power", 0, ["electrolyser", "vent", "scrubber", "monitor", "lamp"])
			_wire(p, "gas", 0, ["electrolyser:1", "tank", "vent"])
			_wire(p, "gas", 0, ["electrolyser:2", "overboard"])
		"set_workshop":
			_dev(p, "smelter", "smelter", _floor(Vector3(1.25, H, -1.69)))
			_dev(p, "fabricator", "fabricator", _floor(Vector3(0.66, H, 0.02), 1))
			_dev(p, "locker", "locker", _floor(Vector3(R - 0.27, H, 1.45), 3))
			_dev(p, "rack", "parts_rack", _wall(Vector3(R, 1.4, -0.02), Vector3.LEFT))
			_dev(p, "lamp", "light_ceiling", _floor(Vector3(1.25, top, 0.7)))
			_wire(p, "power", 0, ["smelter", "fabricator", "lamp"])
	return p

static func _dev(p: Dictionary, name_: String, id: String, xf: Transform3D, settings := {}) -> void:
	if Registry.device(id).is_empty(): return
	p.parts.append(["device", name_, id, xf, settings]); p.at[name_] = [id, xf]
## [name, port] of "name" (its first port of that type) or "name:port".
static func _end(at: Dictionary, type: String, e: String) -> Array:
	var n := e.get_slice(":", 0)
	if e.contains(":"): return [n, int(e.get_slice(":", 1))]
	var ports: Array = Registry.device(at[n][0]).ports
	for i in ports.size(): if ports[i].type == type: return [n, i]
	return [n, 0]
static func _port_pos(at: Dictionary, e: Array) -> Vector3: return (at[e[0]][1] as Transform3D) * (Registry.device(at[e[0]][0]).ports[e[1]].pos as Vector3)

## Shortest tree over the given ports.
static func _wire(p: Dictionary, type: String, tier: int, ends: Array) -> void:
	var left := ends.map(func(e: String) -> Array: return _end(p.at, type, e)); var done := [left.pop_front()]
	while not left.is_empty():
		var best := INF; var from: Array = []; var to: Array = []
		for a: Array in done: for b: Array in left:
			var d := _far(_port_pos(p.at, a), _port_pos(p.at, b))
			if d < best: best = d; from = a; to = b
		p.parts.append(["line", type, tier, from[0], from[1], to[0], to[1], best]); done.append(to); left.erase(to)
static func _far(a: Vector3, b: Vector3) -> float: var d := (a - b).abs(); return d.x + d.y + d.z

## Adds the shell, lays every line once and for all (so the price is exact and all four turnings look alike), puts the parts in the
## order they go up in: floor, what stands on it, walls, what hangs there, lines, roof, lamps, door. The machines are seen going in.
static func _finish(p: Dictionary) -> Dictionary:
	var cells: Array = p.cells; var door := Structure.face_key(Vector3i.ZERO, DOOR); var shell := []
	for c: Vector3i in cells: for d in Structure.DIRS:
		if not cells.has(c + d): var k := Structure.face_key(c, d); shell.append(["panel", k, "door" if k == door else "hull"])
	var dry := Structure.new(); dry.kind = "sub"                                 # a drawing board: only the router looks at it
	for e: Array in shell: dry.panels[e[1]] = Panel3.new(e[1], e[2])
	for e: Array in p.parts: if e[0] == "device": dry.devices[e[1]] = _stand_in(e[2], e[3])
	for e: Array in p.parts:
		if e[0] != "line": continue
		var pts := _route(dry, e[1], e[2], dry.devices[e[3]], e[4], dry.devices[e[5]], e[6]); e[7] = _length(pts); e.append(pts)
	dry.devices.clear()
	var order := func(e: Array) -> int:
		match e[0]:
			"panel": return 8 if e[1] == door else ((0 if e[1].y < 0 else 5) if e[1].w == 1 else 2)
			"device": return {"floor": 1, "wall": 3}.get(Registry.device(e[2]).get("mount", ""), 6)
		return 7 if e[3] == "lamp" or e[5] == "lamp" else 4
	var all: Array = shell + p.parts; var sorted := []
	for i in 9: sorted.append_array(all.filter(func(e: Array) -> bool: return order.call(e) == i))
	p.parts = sorted; p.erase("at"); p.cost = _price(p.parts)
	return p
static func _stand_in(id: String, xf: Transform3D) -> Device: var d := Device.new(); d.def_id = id; d.def = Registry.device(id); d.xform = xf; return d
static func _length(pts: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()): l += pts[i].distance_to(pts[i - 1])
	return l
static func _route(s: Structure, type: String, tier: int, a: Device, ap: int, b: Device, bp: int) -> PackedVector3Array:
	var pa := s.port_local(a, ap); var pb := s.port_local(b, bp)
	var pts: PackedVector3Array = Router.new().route(s, pa, s.port_dir(a, ap), pb, s.port_dir(b, bp), Art.radius(type, tier))
	return pts if pts.size() > 1 else PackedVector3Array([pa, pb])

static func part_cost(e: Array) -> Dictionary:
	match e[0]:
		"panel": return Registry.panel(e[2]).get("cost", {})
		"device":
			var c := Assembly.full_cost(e[2])
			if (e[4] as Dictionary).has("load"): c["soda_lime"] = int(c.get("soda_lime", 0)) + int(e[4].load)
			return c
	return Art.cost(e[1], e[2], e[7])
static func _price(parts: Array) -> Dictionary:
	var c := {}
	for e: Array in parts: _add(c, part_cost(e))
	return c
static func _add(into: Dictionary, c: Dictionary) -> void: for i: String in c: into[i] = int(into.get(i, 0)) + int(c[i])

# ------------------------------------------------------------------------------------------------- into the base
## Set space to structure space.
static func frame(at: Vector3i, turns: int) -> Transform3D:
	var b := _yaw(turns); return Transform3D(b, Vector3(at) * Defs.CELL + PIVOT - b * PIVOT)
static func turned(c: Vector3i, at: Vector3i, turns: int) -> Vector3i: return at + Vector3i((_yaw(turns) * Vector3(c)).round())
static func turned_key(k: Vector4i, at: Vector3i, turns: int) -> Vector4i:
	var c := Structure.face_cells(k); var a := turned(c[0], at, turns); return Structure.face_key(a, turned(c[1], at, turns) - a)

## Box of a machine in the space of `xf`.
static func box_of(def: Dictionary, xf: Transform3D) -> AABB:
	var size: Vector3 = def.get("size", Vector3.ONE); return xf * AABB(Assembly.middle(def) - size * 0.5, size)
static func _no(out: Dictionary, why: String) -> Dictionary: out.why = why; return out
static func _name(d: Device) -> String: return d.display_name().to_lower()

## Everything about one spot. `keep`: plates of the base that serve as they are, `swap`: plates that give way, both by key.
## `touch`: it stands against a room. `door`: "base" | "sea".
static func survey(s: Structure, id: String, at: Vector3i, turns: int) -> Dictionary:
	var out := {"why": "", "keep": {}, "swap": {}, "touch": false, "door": "sea", "cells": []}
	if not NAMES.has(id): return _no(out, "Not a known set.")
	if s == null or s.kind != "base": return _no(out, "Goes on the base, not on a boat.")
	var p := plan(id); var xf := frame(at, turns); var cells: Array = p.cells.map(func(c: Vector3i) -> Vector3i: return turned(c, at, turns)); out.cells = cells
	for c: Vector3i in cells:
		if s.cell_comp.has(c): return _no(out, "The base is in the way.")
		if s.to_world(Vector3(c + Vector3i.UP) * Defs.CELL).y > -1.5: return _no(out, "Too close to the surface.")
		for d in Structure.DIRS: if cells.has(c + d) and s.panels.has(Structure.face_key(c, d)): return _no(out, "A plate is in the way.")
	for c in _pending(s): if cells.has(c): return _no(out, "Another room is going up here.")
	var boxes: Array = cells.map(func(c: Vector3i) -> AABB: return AABB(Vector3(c) * Defs.CELL, Vector3.ONE * Defs.CELL).grow(-0.12))
	for d: Device in s.devices.values():
		if s.cell_comp.has(d.cell): continue
		var b := box_of(d.def, d.xform)
		for q: AABB in boxes: if q.intersects(b): return _no(out, "The %s is in the way." % _name(d))
	var mine := []
	for e: Array in p.parts: if e[0] == "device": mine.append([Registry.device(e[2]), xf * (e[3] as Transform3D)])
	for e: Array in p.parts:
		if e[0] != "panel": continue
		var k := turned_key(e[1], at, turns); var c := Structure.face_center(k); var w := s.to_world(c); var g := WorldGen.height(w.x, w.z)
		if k.w == 1 and g > w.y + 0.1 or k.w != 1 and g > w.y - 0.55: return _no(out, "The seabed is in the way.")
		var sides := Structure.face_cells(k); var beyond := sides[1] if cells.has(sides[0]) else sides[0]; var room := s.cell_comp.has(beyond)
		if room: out.touch = true
		if room and e[2] == "door": out.door = "base"
		var old: Panel3 = s.panels.get(k)
		if old == null: continue
		var why := _shared(s, k, old, e[2], mine, out)
		if why != "": return _no(out, why)
	for m: Array in mine:                                                       # gas has to get out somewhere
		if String(m[0].get("script", "")).ends_with("/sea_vent.gd") and s.cell_comp.has(Structure.cell_of((m[1] as Transform3D) * Vector3(0, 0, -0.4))):
			return _no(out, "The overboard vent needs the sea behind it. Turn it.")
	return out

## A plate that is already there: does it stay, give way, or stop us? "" or why.
static func _shared(s: Structure, k: Vector4i, old: Panel3, want: String, mine: Array, out: Dictionary) -> String:
	if old.ruptured: return "A plate there is torn open. Weld it first."
	var form: String = PanelArt.form(old.type)
	if form == "moonpool": return "Would close off the moon pool."
	if form == "deck" or form == "ladder": return "Take the %s off first." % String(old.def.name).to_lower()
	if form == "frame": out.swap[k] = true; return ""
	if want == "door":
		if form == "door": out.keep[k] = true; return ""
		var gap := _opening(k, 0.7)
		for d: Device in s.devices.values(): if gap.intersects(box_of(d.def, d.xform)): return "The %s is where the door goes." % _name(d)
		for l: Line in s.lines.values(): for i in range(1, l.points.size()):
			if gap.grow(-0.08).intersects_segment(l.points[i - 1], l.points[i]): return "A %s runs where the door goes." % ("pipe" if Art.is_pipe(l.type) else "cable")
		out.swap[k] = true; return ""
	out.keep[k] = true
	if form.begins_with("hull"): return ""
	var glass := form.begins_with("window"); var hole := _opening(k, 0.12 if glass else 0.7)      # a machine may stand in front of a window, not hang on it
	for m: Array in mine: if hole.intersects(box_of(m[0], m[1])): return "Would block the %s of the base. Turn it." % ("window" if glass else form)
	return ""
## The way through a door, window or hatch, reaching `deep` to both sides.
static func _opening(k: Vector4i, deep: float) -> AABB:
	var half := Vector3(0.62, 1.0, 0.62) if k.w != 1 else Vector3(0.62, 0.0, 0.62); half[k.w] = deep
	return AABB(Structure.face_center(k) - half, half * 2.0)
## Cells of rooms that are still going up.
static func _pending(s: Structure) -> Array:
	var out := []; var b := Game.sys("builder")
	if b and "jobs" in b:
		for j: Dictionary in b.jobs:
			if j.get("s", 0) == s.uid: for c: Vector3i in plan(j.id).cells: out.append(turned(c, j.at, j.turns))
	return out

## "" when it fits, else why not.
static func fits(s: Structure, id: String, at: Vector3i, turns: int) -> String: return survey(s, id, at, turns).why

## What it costs there and how it joins the base. Laying the joining lines on paper takes some milliseconds: the build tool asks for a
## quote() and advances it a little every tick, everybody else gets the answer at once.
static func bill(s: Structure, id: String, at: Vector3i, turns: int) -> Dictionary:
	var key := _key(s, id, at, turns)
	if _bill.get("key", []) == key: return _bill
	var q := quote(s, id, at, turns); q.advance(1 << 60)
	return _bill
static func _key(s: Structure, id: String, at: Vector3i, turns: int) -> Array:
	return [s.uid if s else 0, id, at, posmod(turns, 4)] + ([s.panels.size(), s.devices.size(), s.lines.size(), s.nets.size()] if s else [])
static func quote(s: Structure, id: String, at: Vector3i, turns: int) -> Quote:
	var q := Quote.new(); q.start(s, id, at, posmod(turns, 4)); return q

class Quote:
	var res := {}                              ## the bill, once advance() says so
	var _todo: Array = []                      ## lines to lay: [hook, [name, port], base device, port]
	var _paper: Structure                      ## the base as it will be, without touching the base
	var _way: RefCounted
	var _parts: Array

	func start(s: Structure, id: String, at: Vector3i, turns: int) -> void:
		var v := Sets.survey(s, id, at, turns); res = {"key": Sets._key(s, id, at, turns), "why": v.why, "cost": {}, "keep": v.keep, "swap": v.swap, "hooks": []}
		if v.why != "": return
		_parts = Sets.plan(id).parts
		for e: Array in _parts: if e[0] != "panel" or not v.keep.has(Sets.turned_key(e[1], at, turns)): Sets._add(res.cost, Sets.part_cost(e))
		if not v.touch: return
		var xf := Sets.frame(at, turns); var where := {}
		for e: Array in _parts: if e[0] == "device": where[e[1]] = [e[2], xf * (e[3] as Transform3D)]
		for h: Dictionary in HOOKS.get(id, []): var to := Sets._partner(s, h, where); if not to.is_empty(): _todo.append(to)
		if _todo.is_empty(): return
		_paper = Structure.new(); _paper.kind = s.kind; _paper.xform = s.xform; _paper.panels = s.panels.duplicate(); _paper.devices = s.devices.duplicate()
		for e: Array in _parts: if e[0] == "panel": var k := Sets.turned_key(e[1], at, turns); if not v.keep.has(k): _paper.panels[k] = Panel3.new(k, e[2])
		for n: String in where: _paper.devices[n] = Sets._stand_in(where[n][0], where[n][1])

	## Works for about so long; true when `res` is complete.
	func advance(usec: int) -> bool:
		while not _todo.is_empty():
			var j: Array = _todo[0]; var h: Dictionary = j[0]; var a: Device = _paper.devices[j[1][0]]; var ap: int = j[1][1]; var b: Device = j[2]; var bp: int = j[3]
			var pa := _paper.port_local(a, ap); var pb := _paper.port_local(b, bp)
			if _way == null: _way = Router.new(); _way.begin(_paper, pa, _paper.port_dir(a, ap), pb, _paper.port_dir(b, bp), Art.radius(h.type, h.tier))
			if not _way.advance(usec): return false
			var pts: PackedVector3Array = _way.points if _way.points.size() > 1 else PackedVector3Array([pa, pb])
			var e := ["line", h.type, h.tier, j[1][0], ap, b.uid, bp, Sets._length(pts), pts]; (res.hooks as Array).append(e); Sets._add(res.cost, Sets.part_cost(e)); _way = null; _todo.pop_front()
			if usec < 1 << 40: break
		if not _todo.is_empty(): return false
		if _paper: _paper.devices.clear(); _paper = null
		Sets._bill = res
		return true

## The nearest port of the base that suits a hook: [hook, [name, port], base device, port], or [].
static func _partner(s: Structure, h: Dictionary, where: Dictionary) -> Array:
	var best := INF; var out := []; var worth := {}; var ends: Array = h.ends.map(func(e: String) -> Array: return _end(where, h.type, e))
	for d: Device in s.devices.values():
		if not d.finished() or d.hp <= 0.0: continue
		for i in d.ports().size():
			if d.port_type(i) != h.type: continue
			var n := d.net(i)
			if n == null: continue
			if not worth.has(n): worth[n] = _worth(n, h)
			if worth[n] == INF: continue
			for a: Array in ends:
				var far := _far(_port_pos(where, a), s.port_local(d, i))
				if far > REACH: continue
				far += worth[n] + (0.0 if d.room() else 4.0)
				if far < best: best = far; out = [h, a, d, i]
	return out
## Extra metres a circuit counts as, INF when it is no use. Power wants a source; gas wants nearly pure oxygen.
static func _worth(n: Net, h: Dictionary) -> float:
	if h.type == "power":
		for p in n.ports: if p[0].is_battery(p[1]) or (p[0] as Device).def.has("rated"): return 0.0
		return 20.0 if not n.lines.is_empty() else INF
	if n.lines.is_empty() or n.mix.total() < 1.0 or n.mix.fraction(Defs.Gas.O2) < 0.6: return INF
	return 20.0 if h.get("tank", false) and n.volume < 1.0 else 0.0

# ------------------------------------------------------------------------------------------------- going up
## The job that builds it, {} when it cannot stand there. Paying bill().cost is the caller's part, and so is handing back the plates
## in bill().swap. Hand the job to builder.add_job().
static func begin(s: Structure, id: String, at: Vector3i, turns: int) -> Dictionary:
	var b := bill(s, id, at, turns)
	if b.why != "": return {}
	return {"s": s.uid, "id": id, "at": at, "turns": posmod(turns, 4), "i": 0, "made": {}, "keep": (b.keep as Dictionary).keys(), "swap": (b.swap as Dictionary).keys(), "hooks": (b.hooks as Array).duplicate(true)}

## Places the next n parts; true when finished (an empty job is). What no longer fits, because somebody built there meanwhile, is handed back.
static func step(job: Dictionary, n: int) -> bool:
	var s: Structure = Sim.structures.get(job.get("s", 0))
	if s == null or not NAMES.has(job.get("id", "")): return true
	var parts: Array = plan(job.id).parts; var total: int = parts.size() + job.hooks.size()
	while n > 0 and job.i < total:
		var i: int = job.i; job.i += 1
		if _place(s, job, parts[i] if i < parts.size() else job.hooks[i - parts.size()], i >= parts.size()): n -= 1
	if job.i < total: return false
	_dry(s, job)
	Events.toast.emit("%s is up. %s" % [title(job.id), "Dry, and the air is good."], "good"); Sfx.play("ui_good")
	return true
## A ready-made room is handed over like a boat from the yard: pumped out, with the lander's kind of gas at the pressure outside. Only
## its own room, and only while it is still full of water: what somebody opened to the base or the sea meanwhile stays as it is.
static func _dry(s: Structure, job: Dictionary) -> void:
	s.rebuild_compartments(); var mine: Array = plan(job.id).cells.map(func(c: Vector3i) -> Vector3i: return turned(c, job.at, job.turns)); var c: Compartment = s.cell_comp.get(mine[0])
	if c == null or not c.flooded() or c.cells.size() != mine.size() or not c.cells.all(func(q: Vector3i) -> bool: return mine.has(q)): return
	var sea := Ocean.pressure(s.to_world(Vector3(0, c.y_min * Defs.CELL, 0)).y); c.water = 0.0; c.temp = Starter.TEMP; c.mix = GasMix.at_pressure(Starter.mix_for(sea), sea, c.volume, c.temp)
## How far a job is, 0..1.
static func progress(job: Dictionary) -> float: return clampf(float(job.get("i", 0)) / maxf(1.0, plan(job.get("id", "")).parts.size() + job.get("hooks", []).size()), 0.0, 1.0)

static func _place(s: Structure, job: Dictionary, e: Array, hook: bool) -> bool:
	var xf := frame(job.at, job.turns)
	match e[0]:
		"panel":
			var k := turned_key(e[1], job.at, job.turns)
			if job.keep.has(k): return false
			if s.panels.has(k) and not job.swap.has(k): _give(part_cost(e)); return false
			(job.swap as Array).erase(k)                              # from here on the plate there is a paid one again
			s.set_panel(k, e[2]); _show(s, "panel", e[2], Structure.face_center(k), k)
		"device":
			var d := _machine(s, e, xf * (e[3] as Transform3D)); job.made[e[1]] = d.uid; _show(s, "device", e[2], xf * ((e[3] as Transform3D) * Assembly.middle(d.def)))
		"line":
			var a: Device = s.devices.get(job.made.get(e[3], 0)); var b: Device = s.devices.get(e[5] if hook else job.made.get(e[5], 0))
			if a == null or b == null: _give(part_cost(e)); return false
			var pts: PackedVector3Array = e[8] if hook else xf * (e[8] as PackedVector3Array)
			s.add_line(e[1], e[2], {"dev": a.uid, "port": e[4]}, {"dev": b.uid, "port": e[6]}, pts); _show(s, "line", e[1], pts[pts.size() / 2])
	return true
static func _give(c: Dictionary) -> void:
	if Game.creative or Game.player == null or not Game.player.has_method("give"): return
	for i: String in c: Game.player.give(i, c[i])

static func _machine(s: Structure, e: Array, xf: Transform3D) -> Device:
	var d := s.add_device(e[2], xf)
	if d == null: return null
	var set_: Dictionary = e[4]
	for k: String in set_:
		if k == "charge": d.state.charge = d.battery_capacity() * float(set_[k])
		elif k == "load": d.inventory().add("soda_lime", int(set_[k]))
		elif e.size() > 5: d.settings[k] = set_[k].duplicate(true) if set_[k] is Array or set_[k] is Dictionary else set_[k]     # kept: exactly as it was
		else: d.set_control(k, set_[k])
	if e.size() > 5: d.on = e[5].on; d.priority = e[5].priority; d.label = e[5].label
	return d

## Seen and heard: the event brings the sound, a plate gets its hot seam, a machine some sparks.
static func _show(s: Structure, kind: String, id: String, at: Vector3, k := Vector4i.ZERO) -> void:
	Events.built.emit(kind, id, s)
	var b := Game.sys("builder"); var fx := Game.sys("fx")
	if kind == "panel" and b and b.has_method("flash"): b.flash(s, PanelArt.mesh("ghost/%s/%s" % [id, "floor" if k.w == 1 else "wall"]), [StructureView.face_xf(k)])
	elif kind == "device" and fx and fx.has_method("burst"): fx.burst("weld", s.to_world(at), Vector3.UP, 1.0)

# ------------------------------------------------------------------------------------------------- your own boats
## The plan of a whole hull as it stands: plates, machines with their settings, cables, pipes. Parts are stored as their standard type,
## torn plates and burnt cables as whole ones. What lies in lockers stays out of it.
static func capture(s: Structure) -> Dictionary:
	var p := _blank()
	if s == null or s.panels.is_empty(): return p
	if s._dirty_rooms: s.rebuild_compartments()
	p.cells = s.cell_comp.keys(); p.cells.sort()
	for c in s.compartments: p.rooms[c.cells[0]] = c.name
	var box := AABB(); var first := true
	for k: Vector4i in s.panels:
		p.parts.append(["panel", k, (s.panels[k] as Panel3).type]); var at := Structure.face_center(k); var half := Vector3.ONE * 1.25; half[k.w] = 0.1
		var b := AABB(at - half, half * 2.0); box = b if first else box.merge(b); first = false
	var name_of := {}
	for d: Device in s.devices.values():
		var set_ := d.settings.duplicate(true); name_of[d.uid] = "d%d" % name_of.size()
		if d.is_battery(0): set_["charge"] = 0.7                               # the yard charges and loads what it builds
		if String(d.def.get("script", "")).ends_with("/scrubber_lime.gd"): set_["load"] = 1
		p.parts.append(["device", name_of[d.uid], d.def_id, d.xform, set_, {"on": d.on, "priority": d.priority, "label": d.label}]); box = box.merge(box_of(d.def, d.xform))
	var line_no := {}; var left: Array = s.lines.values()
	while not left.is_empty():                                                  # a line that hangs off another one comes after it
		var later := []
		for l: Line in left:
			var ends := []
			for e: Dictionary in [l.a, l.b]:
				if name_of.has(e.get("dev", 0)): ends.append([name_of[e.dev], e.port])
				elif line_no.has(e.get("line", 0)): ends.append(["l%d" % line_no[e.line], -1])
			if ends.size() < 2: later.append(l); continue
			line_no[l.uid] = p.parts.size(); p.parts.append(["line", l.type, l.tier, ends[0][0], ends[0][1], ends[1][0], ends[1][1], l.length, l.points])
		if later.size() == left.size(): break
		left = later
	p.lo = box.position; p.hi = box.end; p.cost = _price(p.parts)
	return p

## Puts part `i` of a plan into a hull, in plan space. `made` maps names to uids and is kept by the caller.
static func add_part(s: Structure, p: Dictionary, i: int, made: Dictionary) -> void:
	var e: Array = p.parts[i]
	match e[0]:
		"panel": s.set_panel(e[1], e[2])
		"device": var d := _machine(s, e, e[3]); if d: made[e[1]] = d.uid
		"line":
			var ends := []
			for q: Array in [[e[3], e[4]], [e[5], e[6]]]:
				var uid: int = made.get(q[0], 0)
				if int(q[1]) < 0 and s.lines.has(uid): ends.append({"line": uid})
				elif int(q[1]) >= 0 and s.devices.has(uid): ends.append({"dev": uid, "port": int(q[1])})
			if ends.size() < 2: return                          # somebody took it off while the yard was at work
			var pts: PackedVector3Array = e[8] if e.size() > 8 else _route(s, e[1], e[2], s.devices[ends[0].dev], e[4], s.devices[ends[1].dev], e[6])
			made["l%d" % i] = s.add_line(e[1], e[2], ends[0], ends[1], pts).uid
## Dry rooms with breathable gas at the pressure outside, charged air tanks: how the yard hands a boat over.
static func fit_out(s: Structure, p: Dictionary) -> void:
	s.rebuild_compartments(); s.rebuild_nets()
	for c in s.compartments:
		var sea := Ocean.pressure((s.xform * Vector3(0, c.y_min * Defs.CELL, 0)).y); var o2 := clampf(30.0 / sea, 0.05, 0.3)
		c.water = 0.0; c.temp = 292.0; c.mix = GasMix.at_pressure([o2, 1.0 - o2], sea, c.volume, 292.0)
		for at: Vector3i in p.rooms: if c.cells.has(at): c.name = p.rooms[at]
	for n in s.nets: if n.type == Defs.NET_GAS and n.volume > 1.0: n.mix = GasMix.air(5200.0, n.volume, 285.0)
	s.compartments_changed.emit()

## Names of the kept designs, sorted.
static func kept() -> Array[String]:
	_look(); var out: Array[String] = []; out.assign(_kept.values()); out.sort(); return out
static func _look() -> void:
	if _kept_of == folder: return
	_kept_of = folder; _kept.clear()
	if not DirAccess.dir_exists_absolute(folder): return
	for f in DirAccess.get_files_at(folder):
		if f.get_extension() == "json": var d := _read(folder + f); if not d.is_empty(): _kept[f.get_basename()] = d.name
static func _file(name_: String) -> String: return name_.strip_edges().to_lower().validate_filename().replace(" ", "_")
static func _path(name_: String) -> String: return folder + _file(name_) + ".json"
## Why a design cannot be kept, "" when it can. One of the same name is replaced.
static func keep_fault(name_: String, p: Dictionary) -> String:
	_look(); var f := _file(name_)
	if f == "" or f.begins_with("."): return "Give the boat a name first."
	if (p.get("cells", []) as Array).is_empty(): return "The hull is not closed yet."
	if not _kept.has(f) and _kept.size() >= MOST_KEPT: return "%d designs are kept already. Forget one first." % MOST_KEPT
	return ""
static func keep(name_: String, p: Dictionary) -> bool:
	if keep_fault(name_, p) != "": return false
	DirAccess.make_dir_recursive_absolute(folder); var tmp := _path(name_) + ".tmp"; var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"version": 1, "name": name_.strip_edges(), "plan": JSON.from_native(p)})); f.close()
	if DirAccess.rename_absolute(tmp, _path(name_)) != OK: return false
	_kept[_file(name_)] = name_.strip_edges()
	return true
static func forget(name_: String) -> void:
	_look()
	if _kept.erase(_file(name_)): DirAccess.remove_absolute(_path(name_))
## The blank plan when there is no such design, or when it holds a part this version of the game does not know.
static func kept_plan(name_: String) -> Dictionary:
	_look()
	if not _kept.has(_file(name_)): return _blank()
	var d := _read(_path(name_)); if d.is_empty(): return _blank()
	d.plan.cost = _price(d.plan.parts)                                          # today's prices
	return d.plan
static func _read(path: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary or not (j.data as Dictionary).has_all(["name", "plan"]): return {}
	var p: Variant = JSON.to_native(j.data.plan)
	if not p is Dictionary or not (p as Dictionary).has_all(["cells", "parts", "lo", "hi", "rooms"]): return {}
	for e: Array in p.parts:
		if e[0] == "panel" and Registry.panel(e[2]).is_empty() or e[0] == "device" and Registry.device(e[2]).is_empty() or e[0] == "line" and not Line.TIERS.has(e[1]): return {}
	return {"name": String(j.data.name), "plan": p}
