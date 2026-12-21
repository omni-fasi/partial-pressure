extends Node
## Save and load of a mid-game state in the real game scene: an expanded base, a launched MINNOW with the diver aboard, filled lockers,
## a fabricator mid-queue, a hunter about, the story half done, ore cut, kelp cut, a log read, loose items. Saves, loads into a fresh
## scene, and compares every system's live state, then saves again and compares the two files. Also times the save itself.
var T
const BigBase := preload("res://tests/perf_base.gd")
const Plans := preload("res://vehicles/templates.gd")
const SLOT := "perftest"
var _diffs := PackedStringArray()

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

static func _dev(s: Structure, id: String) -> Device:
	for d: Device in s.devices.values(): if d.def_id == id: return d
	return null

# ------------------------------------------------------------------------------------------------- making the state
func _build() -> Dictionary:
	var info := {}
	var base := Sim.base
	BigBase.build(base)
	# lockers: ordinary items, a filled bottle, a stack
	var n := 0
	for d: Device in base.devices.values():
		if d.def_id == "locker" and d.inventory():
			d.inventory().add("titanium_plate", 7 + n); d.inventory().add("bottle_small", 1, Suit.filled("bottle_small", [0.2, 0.3, 0.0, 0.5, 0.0], 15000.0).meta)
			n += 1
	info.lockers = n
	# a fabricator three batches deep, a third of the way through the first
	var fab := _dev(base, "fabricator")
	if fab:
		var r: String = fab.recipes()[0]; var from := Inventory.new(32)
		var need: Dictionary = fab.missing(r, from, 3)
		for id: String in need: from.add(id, int(need[id]))
		T.check(fab.start(r, from, 3), "the fabricator takes a job of 3 %s" % r)
		fab.state.progress = 0.37; info.recipe = r
	# a door open and a panel dented
	for k: Vector4i in base.panels:
		if (base.panels[k] as Panel3).type == "door": base.set_open(k, true); info.door = k; break
	for k: Vector4i in base.panels:
		if (base.panels[k] as Panel3).type == "hull" and k.y == BigBase.LO.y + 1: base.damage_panel(k, 0.3); info.dent = k; break
	# a MINNOW launched beside the base, the diver aboard
	var at := base.to_world(Structure.cell_center(BigBase.LO + Vector3i(4, 1, 9)))
	at.y = maxf(at.y, WorldGen.height(at.x, at.z) + 6.0)
	var sub := Sim.add_structure("sub", "MINNOW", Transform3D(Basis(Vector3.UP, 0.6), at)); Plans.build(sub, "MINNOW")
	var boat: SubBody = SubBody.of(sub)
	if boat: boat.survey(); boat.launch()
	await _frames(3)
	var room: Compartment = sub.compartments[0] if not sub.compartments.is_empty() else null
	if room:
		var c := room.cells[0]; var floor_ := sub.to_world(Structure.cell_center(c) + Vector3(0, -Defs.CELL * 0.5 + 0.12, 0))
		Game.player.teleport(floor_)
	await _frames(20)
	info.sub = sub.uid; info.aboard = Game.player.aboard == sub
	T.check(Game.player.aboard == sub, "the diver is aboard the MINNOW (%s)" % [Game.player.aboard.name if Game.player.aboard else "outside"])
	# the diver's own state
	var p: Node = Game.player
	p.inventory.add("iron_ore", 5); p.inventory.add("copper_wire", 12); p.select_slot(2)
	p.physio.health = 77.0; p.physio.food = 0.55; p.physio.bends = 0.12
	if p.physio.tissues.size() > 0: p.physio.tissues[0].n2 = float(p.physio.tissues[0].n2) * 1.3
	p.suit.helmet = true
	# the story half way: lessons done, a few facts
	var story := Game.sys("story")
	if story:
		story.skip_tutorial(false); story.facts["vents"] = true; story.facts["crafted_glass"] = true; info.objective = story.current.get("id", "")
	# a hunter about, ambient life around
	var fauna := Game.sys("fauna")
	if fauna:
		var eye: Vector3 = p.global_position
		var c: Node = fauna.spawn("courser", eye + Vector3(30, 2, 10)); if c: c.hp = 99.0
		fauna.seen["bass"] = true
		info.hunters = 1 if c else 0
	# ore and kelp cut, a log read, a site found
	var res := Game.sys("resources")
	if res:
		for k in res._live:
			for o in res._live[k]:
				if is_instance_valid(o) and o.left > 1 and info.get("ore", "") == "": o.mine(float(o.DEF[o.item].hard) * 1.01); info.ore = o.item
	var flora := Game.sys("flora")
	if flora:
		for pk in flora._patches:
			var pt = flora._patches[pk]
			for id: String in pt.kinds:
				if flora.total_units(id) > 1 and not info.has("kelp"): info.kelp = flora.harvest(pk, id, 0, 1)
	var sites := Game.sys("sites")
	if sites and sites.all.size() > 0:
		sites.all[0].found = true
		if sites.has_method("read") and not sites._logs.is_empty(): sites.read(sites._logs.keys()[0])
	# loose things on the seabed
	ItemDrop.spawn("raw_fish", 2, base.to_world(Structure.cell_center(BigBase.LO + Vector3i(-2, 0, 0))))
	Game.flags["perf_flag"] = 3
	return info

# ------------------------------------------------------------------------------------------------- reading it back
static func _min_cell(c: Compartment) -> Vector3i:
	var m := c.cells[0]
	for q in c.cells: if q.x < m.x or (q.x == m.x and (q.y < m.y or (q.y == m.y and q.z < m.z))): m = q
	return m

func _snap() -> Dictionary:
	var out := {"time": Sim.time, "flags": Game.flags.duplicate(true), "creative": Game.creative, "difficulty": Game.difficulty}
	var ss := {}
	for s: Structure in Sim.structures.values():
		var e := {"kind": s.kind, "name": s.name, "xf": s.xform}
		var pan := {}
		for k: Vector4i in s.panels: var pp: Panel3 = s.panels[k]; pan[k] = [pp.type, pp.hp, pp.open, pp.locked, pp.ruptured]
		e.panels = pan
		var comps := {}
		for c in s.compartments: comps[_min_cell(c)] = {"name": c.name, "id": c.id, "water": c.water, "temp": c.temp, "n": Array(c.mix.n), "cells": c.cells.size()}
		e.rooms = comps
		var devs := {}
		for d: Device in s.devices.values():
			var inv := d.inventory()
			devs[d.uid] = {"id": d.def_id, "on": d.on, "hp": d.hp, "pr": d.priority, "label": d.label, "set": d.settings.duplicate(true), "st": d.state.duplicate(true), "inv": inv.to_data() if inv else [], "xf": d.xform}
		e.devices = devs
		var lines := {}
		for l: Line in s.lines.values(): lines[l.uid] = l.to_data()
		e.lines = lines
		var nets := {}
		for nt: Net in s.nets:
			if nt.type != Defs.NET_GAS and nt.type != Defs.NET_WATER: continue
			var keys := []
			for pr in nt.ports: keys.append("%d:%d" % [pr[0].uid, pr[1]])
			keys.sort()
			nets[",".join(keys)] = {"n": Array(nt.mix.n), "water": nt.water, "vol": nt.volume}
		e.nets = nets
		ss[s.uid] = e
	out.structures = ss
	var p: Node = Game.player
	if p:
		out.player = {"pos": p.global_position, "aboard": p.aboard.uid if p.aboard else 0, "yaw": p.rotation.y if not p.aboard else 0.0, "slot": p.held_slot, "lamp": p.lamp_on,
			"inv": p.inventory.to_data(), "suit": p.suit.to_data(), "physio": p.physio.to_data(), "dead": p.dead}
	var subs := Game.sys("subs")
	if subs:
		var b := {}
		for uid in subs.bodies: var sb: SubBody = subs.bodies[uid]; b[uid] = {"v": sb.velocity, "clamped": sb.clamped, "keel": sb.keel, "hold_y": sb.hold_y}
		out.subs = b
	var fauna := Game.sys("fauna")
	if fauna:
		out.fauna = {"seen": fauna.seen.duplicate(), "next": fauna._next.duplicate(), "said": fauna._said.duplicate()}
	var story := Game.sys("story")
	if story: out.story = {"done": story.done.duplicate(), "facts": story.facts.duplicate(), "current": story.current.get("id", ""), "ending": story.ending, "skipped": story.tutorial_skipped, "queue": story._queue.duplicate(true)}
	var res := Game.sys("resources")
	if res: out.resources = res._state.duplicate(true)
	var flora := Game.sys("flora")
	if flora: out.flora = flora._cut.duplicate(true)
	var sites := Game.sys("sites")
	if sites:
		var f := {}
		for s in sites.all: f[s.id] = s.found
		out.sites = {"found": f, "read": sites._read.duplicate()}
	var hz := Game.sys("hazards")
	if hz and "_done" in hz: out.hazards = hz._done.duplicate()
	var drops := []
	for d in get_tree().get_nodes_in_group("item_drop"):
		if d is ItemDrop and not d.is_queued_for_deletion(): drops.append([d.item, d.count])
	drops.sort()
	out.drops = drops
	return out

## Records every difference between a and b under `path` (floats within tol, positions within 0.05 m).
func _diff(a: Variant, b: Variant, path: String, tol := 1e-3) -> void:
	if _diffs.size() > 40: return
	if a is Dictionary and b is Dictionary:
		for k in a:
			if not b.has(k): _diffs.append("%s/%s: missing after" % [path, k]); continue
			_diff(a[k], b[k], "%s/%s" % [path, k], tol)
		for k in b: if not a.has(k): _diffs.append("%s/%s: new after (%s)" % [path, k, str(b[k]).left(60)])
		return
	if (a is Array or a is PackedFloat64Array or a is PackedFloat32Array or a is PackedVector3Array) and (b is Array or b is PackedFloat64Array or b is PackedFloat32Array or b is PackedVector3Array):
		if a.size() != b.size(): _diffs.append("%s: %d items before, %d after" % [path, a.size(), b.size()]); return
		for i in a.size(): _diff(a[i], b[i], "%s[%d]" % [path, i], tol)
		return
	if (a is float or a is int) and (b is float or b is int):
		if absf(float(a) - float(b)) > tol * maxf(1.0, absf(float(a))): _diffs.append("%s: %s -> %s" % [path, a, b])
		return
	if a is Vector2 and b is Vector2:
		if (a as Vector2).distance_to(b) > 1e-3: _diffs.append("%s: %s -> %s" % [path, a, b])
		return
	if a is Vector3 and b is Vector3:
		if (a as Vector3).distance_to(b) > 0.05: _diffs.append("%s: %s -> %s" % [path, a, b])
		return
	if a is Transform3D and b is Transform3D:
		if (a as Transform3D).origin.distance_to((b as Transform3D).origin) > 0.05 or not (a as Transform3D).basis.is_equal_approx((b as Transform3D).basis): _diffs.append("%s: %s -> %s" % [path, a, b])
		return
	if typeof(a) != typeof(b) or a != b: _diffs.append("%s: %s -> %s" % [path, str(a).left(80), str(b).left(80)])

func _report(what: String) -> void:
	if not _diffs.is_empty(): print("  %s differences:\n    %s" % [what, "\n    ".join(_diffs)])
	T.check(_diffs.is_empty(), "%s: nothing lost or changed (%d differences)" % [what, _diffs.size()])
	_diffs.clear()

func run() -> void:
	Game.seed_ = 4242; Game.creative = false; Game.difficulty = "standard"; Game.flags = {}; Game.pending_load = {}
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(60)
	var info: Dictionary = await _build()
	await _frames(30)
	print("  built: ", info)
	Sim.running = false
	var story := Game.sys("story")
	if story and story.radio_up(): story._say("perf_line", "Marigold here. Still with us.", 400.0)      # a radio line waiting for a quiet moment
	var before := _snap()
	var t0 := Time.get_ticks_usec()
	T.check(Game.save_game(SLOT), "the game saves")
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var d1 := Game.read_save(SLOT)
	print("PERF save took %.1f ms, %d KB on disk" % [ms, FileAccess.open(Game.save_path(SLOT), FileAccess.READ).get_length() / 1024])
	T.check(ms < 50.0, "saving a big mid-game state takes under 50 ms (%.1f)" % ms)
	T.check(not d1.is_empty(), "the save reads back")
	# a fresh scene, as Game.start_load would make it
	g.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	Game.flags = {}; Game.creative = true; Game.difficulty = "hard"
	Game.seed_ = d1.seed; Game.difficulty = d1.difficulty; Game.creative = d1.creative; Game.flags = d1.flags; Game.pending_load = d1
	t0 = Time.get_ticks_usec()
	var g2: Node = load("res://main/game.tscn").instantiate(); add_child(g2)
	print("PERF load took %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	Sim.running = false
	var after := _snap()
	_diff(before, after, "")
	_report("load into a fresh scene")
	T.check(Game.save_game(SLOT + "2"), "the loaded game saves again")
	var d2 := Game.read_save(SLOT + "2")
	for d: Dictionary in [d1, d2]: d.erase("meta")
	_diff(d1, d2, "save")
	_report("save, load, save")
	# a little later the world has settled: the diver is still aboard, the hunter is back, nothing fell apart
	Sim.running = true
	await _frames(40)
	var p: Node = Game.player
	T.check(p.aboard != null and p.aboard.uid == int(info.get("sub", -1)), "the diver is still aboard the MINNOW after loading")
	var fauna := Game.sys("fauna")
	if fauna and info.get("hunters", 0) > 0: T.check(fauna.count_of("courser") == 1, "the hunter that was about came back")
	var fab := _dev(Sim.base, "fabricator")
	if fab: T.check(fab.queue.size() > 0 and fab.progress > 0.3, "the fabricator carries on with its job (%d queued, %.2f done)" % [fab.queue.size(), fab.progress])
	for slot in [SLOT, SLOT + "2"]: DirAccess.remove_absolute(Game.save_path(slot))
	g2.queue_free(); await get_tree().process_frame
