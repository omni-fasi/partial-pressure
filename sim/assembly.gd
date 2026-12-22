class_name Assembly
extends RefCounted
## Machines put together by hand: a frame with sockets, the parts that go in, the weld that closes it (docs/ROUND4.md 4A and 5).
## A Device carries the state: stage (FRAME or DONE), fit (one item id per socket, "" = empty), weld (0..1). Everything here is static and
## touches the device only; inventories, sounds and prompts are the caller's. Every change emits device.assembly_changed.
##   build whole:  begin(d); for p in bill.parts: fit(d, p); finish(d, false)     sockets still empty get the standard part the bill paid for
const FRAME := 0
const DONE := 1
const WELD_TIME := 2.5                     ## s with the welder
const SWAP_TIME := 1.2
## slots: part types in order. frame: what the old cost leaves after the standard parts, at least 1 steel plate.
const SPECS := {
	"turbine_small": {"slots": ["rotor", "motor"], "frame": {"steel_plate": 1, "copper_wire": 4, "mechanical_parts": 1}},
	"turbine_large": {"slots": ["rotor", "motor", "gearbox"], "frame": {"steel_plate": 1, "titanium_plate": 6, "copper_wire": 20, "mechanical_parts": 5, "electronics": 2}},
	"electrolyzer": {"slots": ["board", "pump"], "frame": {"steel_plate": 1, "copper_wire": 4, "electronics": 1}},
	"smelter": {"slots": ["board", "pump"], "frame": {"steel_plate": 4, "copper_wire": 4, "electronics": 1}},
	"fabricator": {"slots": ["motor", "gearbox", "board"], "frame": {"steel_plate": 2, "electronics": 3}},
	"fabricator_mk2": {"slots": ["motor", "gearbox", "board", "gauges"], "frame": {"steel_plate": 1, "titanium_plate": 6, "electronics": 8, "mechanical_parts": 1}},
	"battery_bank": {"slots": ["cells", "cells", "board"], "frame": {"steel_plate": 1, "battery_cell": 2, "electronics": 2}},
	"reactor": {"slots": ["pump", "pump", "board", "gauges"], "frame": {"steel_plate": 1, "titanium_plate": 20, "adv_electronics": 6, "mechanical_parts": 8, "composite": 6}},
	"thruster": {"slots": ["motor", "gearbox", "propeller"], "frame": {"steel_plate": 1}},
	"thruster_large": {"slots": ["motor", "motor", "gearbox", "propeller"], "frame": {"steel_plate": 1, "titanium_plate": 6, "copper_wire": 4, "mechanical_parts": 4}},
	"ballast_tank": {"slots": ["pump", "gauges"], "frame": {"steel_plate": 3}},
	"helm": {"slots": ["board", "gauges"], "frame": {"steel_plate": 1, "electronics": 3, "glass": 1}},
}
const THIRST := ["watts", "noise"]         ## mods where less is better

# ------------------------------------------------------------------------------------------------- what a machine takes
static func is_assembly(def_id: String) -> bool: return SPECS.has(def_id)
static func slots(def_id: String) -> Array: return SPECS[def_id].slots if SPECS.has(def_id) else []
## For a machine that is no assembly both costs are its plain cost, so callers need not ask first.
static func frame_cost(def_id: String) -> Dictionary: return (SPECS[def_id].frame if SPECS.has(def_id) else Registry.device(def_id).get("cost", {}) as Dictionary).duplicate()
static func full_cost(def_id: String) -> Dictionary:
	var c := frame_cost(def_id)
	for t: String in slots(def_id): _add(c, inputs(t))
	return c
## Raw inputs of the standard part of a type.
static func inputs(type: String) -> Dictionary: return Registry.recipes[standard(type)]["in"]
static func _add(into: Dictionary, cost: Dictionary) -> void:
	for i: String in cost: into[i] = int(into.get(i, 0)) + int(cost[i])

static func part_type(item_id: String) -> String: return Registry.items[item_id].get("part", "") if Registry.items.has(item_id) else ""
static func standard(type: String) -> String: return "part_" + type
static func standard_fit(def_id: String) -> Array[String]:
	var out: Array[String] = []
	for t: String in slots(def_id): out.append(standard(t))
	return out
## How good a part is, 1.0 = standard. Only for choosing the best or the worst of several.
static func quality(item_id: String) -> float:
	var q := 1.0; var m: Dictionary = Registry.item(item_id).get("mods", {})
	for k: String in m: q *= 1.0 / float(m[k]) if k in THIRST else float(m[k])
	return q
static func quick() -> bool: return Game.creative or bool(Settings.value("game/quick_build"))

# ------------------------------------------------------------------------------------------------- the frame
static func begin(d: Device) -> void:
	if not is_assembly(d.def_id): return
	var none: Array[String] = []; none.resize(slots(d.def_id).size()); none.fill("")
	d.stage = FRAME; d.weld = 0.0; d.fit_order.clear(); d.active = false; d.powered = 0.0
	d.set_fit(none); _changed(d)
static func missing(d: Device) -> Array[String]:
	var out: Array[String] = []; var s := slots(d.def_id)
	if d.stage == FRAME: for i in s.size(): if d.fit[i] == "": out.append(s[i])
	return out
static func slot_for(d: Device, item_id: String) -> int:
	var t := part_type(item_id); var s := slots(d.def_id)
	if d.stage == FRAME and t != "": for i in s.size(): if s[i] == t and d.fit[i] == "": return i
	return -1
static func fit(d: Device, item_id: String) -> int:
	var i := slot_for(d, item_id)
	if i < 0: return -1
	_put(d, i, item_id); d.fit_order.append(i); d.weld = 0.0; _changed(d)
	Events.part_fitted.emit(d, i, item_id)
	return i
## The order of fitting is not saved: after a load the default is the last full socket.
static func take(d: Device, slot := -1) -> String:
	if d.stage != FRAME: return ""
	if slot < 0:
		if not d.fit_order.is_empty(): slot = d.fit_order.back()
		else: for i in d.fit.size(): if d.fit[i] != "": slot = i
	if slot < 0 or slot >= d.fit.size() or d.fit[slot] == "": return ""
	var was := d.fit[slot]
	_put(d, slot, ""); d.fit_order.erase(slot); d.weld = 0.0; _changed(d)
	Events.part_taken.emit(d, slot, was)
	return was
static func weld(d: Device, share: float) -> bool:
	if d.stage == DONE: return true
	if not missing(d).is_empty(): return false
	d.weld = minf(1.0, d.weld + share)
	if d.weld >= 0.9999: finish(d); return true
	d.assembly_changed.emit()
	return false
static func finish(d: Device, by_hand := true) -> void:
	if d.stage == DONE: return
	for i in d.fit.size(): if d.fit[i] == "": _put(d, i, standard(slots(d.def_id)[i]))
	d.stage = DONE; d.weld = 0.0; d.fit_order.clear(); d.status = ""
	if by_hand: Game.flags["hand_built"] = int(Game.flags.get("hand_built", 0)) + 1
	d.assembly_changed.emit(); Events.assembly_finished.emit(d)

# ------------------------------------------------------------------------------------------------- the finished machine
## The socket a part would go into: of the right type, not holding the same part already, the worst one first. -1 if none.
static func swap_slot(d: Device, item_id: String) -> int:
	var t := part_type(item_id); var s := slots(d.def_id); var best := -1
	if d.stage != DONE or t == "": return -1
	for i in s.size():
		if s[i] == t and d.fit[i] != item_id and (best < 0 or quality(d.fit[i]) < quality(d.fit[best])): best = i
	return best
static func swap(d: Device, item_id: String) -> String:
	var i := swap_slot(d, item_id)
	if i < 0: return ""
	var was := d.fit[i]
	_put(d, i, item_id); d.assembly_changed.emit()
	Events.part_taken.emit(d, i, was); Events.part_fitted.emit(d, i, item_id)
	return was

## Everything taking it apart gives back. Works for any machine: one that is no assembly gives its cost.
static func refund(d: Device) -> Dictionary:
	var c := frame_cost(d.def_id)
	for p in d.fit: if p != "": c[p] = int(c.get(p, 0)) + 1
	return c

# ------------------------------------------------------------------------------------------------- words and bills
static func needs_text(d: Device) -> String:
	if d.stage == DONE: return ""
	var n := {}
	for t in missing(d): n[t] = int(n.get(t, 0)) + 1
	if n.is_empty(): return "Weld the casing shut."
	var words := PackedStringArray()
	for t: String in n:
		var w := Registry.item_name(standard(t)).to_lower()
		words.append(w if n[t] == 1 else "%d %ss" % [n[t], w])
	return "Needs %s." % ", ".join(words)

## What building it whole takes from these pockets and stores: parts that lie there, best first, and raw inputs for every part that does not.
## `cost` holds the frame too and is not checked against what is there; the caller takes both, or nothing.
static func whole_bill(def_id: String, pockets: Inventory, stores: Array) -> Dictionary:
	var parts: Array[String] = []; var cost := frame_cost(def_id); var left := {}
	for t: String in slots(def_id):
		if not left.has(t): left[t] = _lying(t, pockets, stores)
		if (left[t] as Array).is_empty(): _add(cost, inputs(t))
		else: parts.append((left[t] as Array).pop_front())
	return {"parts": parts, "cost": cost}
static func _lying(type: String, pockets: Inventory, stores: Array) -> Array:
	var out := []
	for v: Inventory in ([pockets] if pockets else []) + stores:
		for s in v.slots: if not s.is_empty() and part_type(s.id) == type: for k in int(s.count): out.append(s.id)
	out.sort_custom(func(a: String, b: String) -> bool: return quality(a) > quality(b))
	return out

# ------------------------------------------------------------------------------------------------- where the sockets are
## Centre of a socket in device space: a row along the longest side of the machine, first one on top or to the left. Not scaled: see slot_room().
static func slot_xform(def: Dictionary, slot: int) -> Transform3D:
	var n := maxi(1, slots(def.get("id", "")).size()); var s: Vector3 = def.get("size", Vector3.ONE); var ax := s.max_axis_index()
	var at := middle(def)
	at[ax] += ((slot + 0.5) / n - 0.5) * s[ax] * (-1.0 if ax == 1 else 1.0)
	return Transform3D(Basis.IDENTITY, at)
## Middle of the machine's box in device space, by how it is mounted.
static func middle(def: Dictionary) -> Vector3:
	var s: Vector3 = def.get("size", Vector3.ONE)
	match def.get("mount", "floor"):
		"wall": return Vector3(0, 0, s.z * 0.5)
		"ceiling": return Vector3(0, -s.y * 0.5, 0)
	return Vector3(0, s.y * 0.5, 0)
## Edge of the cube one socket has to itself.
static func slot_room(def: Dictionary) -> float:
	var s: Vector3 = def.get("size", Vector3.ONE); var ax := s.max_axis_index(); s[ax] /= maxi(1, slots(def.get("id", "")).size())
	return s[s.min_axis_index()] * 0.9

# ------------------------------------------------------------------------------------------------- inside
static func _put(d: Device, slot: int, item_id: String) -> void:
	var f := d.fit.duplicate(); f[slot] = item_id; d.set_fit(f)
static func _changed(d: Device) -> void: d.status = needs_text(d); d.assembly_changed.emit()
