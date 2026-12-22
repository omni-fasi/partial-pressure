class_name Stores
extends RefCounted
## The lockers and racks of a structure as one purse: count, pay, put away (docs/ROUND4.md 4D and 5). Static, never runs per step.
## `stores` is what of() or near() returned; pockets may be null. Creative mode is the caller's business: nothing here is free.
const LABELS: Array[String] = ["Metal", "Parts", "Electrics", "Gas", "Food", "Finds", "Tools", "Spare"]
const KEEPERS := ["locker.gd", "parts_rack.gd"]            ## device scripts that count as stores
const FIRST_SLOT := 8                                       ## pockets below this are the hotbar and never put away
const KINDS := {"steel_plate": "Metal", "titanium_plate": "Metal", "composite": "Metal", "pipe": "Metal", "salvage": "Metal", "mechanical_parts": "Parts",
	"copper_wire": "Electrics", "electronics": "Electrics", "adv_electronics": "Electrics", "battery_cell": "Electrics", "fuel_pellet": "Electrics",
	"soda_lime": "Gas", "o2_ampoule": "Gas", "data_tape": "Finds", "calcite_spar": "Finds", "rare_earth": "Finds", "kelp_fiber": "Spare", "coral_lime": "Spare", "quartz_sand": "Spare"}

## Which of the eight labels an item belongs under. Ores are metal, medicine lies with the food, what fits nowhere is spare.
static func kind(item_id: String) -> String:
	if KINDS.has(item_id): return KINDS[item_id]
	match String(Registry.item(item_id).get("cat", "")):
		"raw": return "Metal"
		"part": return "Parts"
		"gas": return "Gas"
		"food", "medical": return "Food"
		"tool", "gear": return "Tools"
	return "Spare"
## settings.keep, else a typed name that is one of the eight words. A parts rack is always Parts.
static func label_of(d: Device) -> String:
	var k := String(d.settings.get("keep", ""))
	return k if k != "" else (d.label if d.label in LABELS else ("Parts" if is_rack(d) else ""))
static func is_rack(d: Device) -> bool: return String(d.def.get("script", "")).ends_with("/parts_rack.gd")

## Every locker and rack that is not wrecked. The list is kept on the structure until a device comes or goes.
static func devices(s: Structure) -> Array[Device]:
	if not s.lockers_known:
		s.lockers.clear(); s.lockers_known = true
		for d: Device in s.devices.values(): if String(d.def.get("script", "")).get_file() in KEEPERS and d.inventory(): s.lockers.append(d)
	return s.lockers.filter(func(d: Device) -> bool: return d.hp > 0.0)
static func of(s: Structure) -> Array[Inventory]:
	var out: Array[Inventory] = []
	if s: for d in devices(s): out.append(d.inventory())
	return out
const NEAR := 25.0                        ## m from a locker at which its things still count: the ground a base is built on, its turbines too
## Stores of the structure this point is inside of, else of the one whose nearest locker is within reach.
## A boat in the clamps or at the collar shares the stores of the base that holds it, so the build tool counts what the yard counts.
static func near(world_pos: Vector3, reach := NEAR) -> Array[Inventory]:
	var s := structure_near(world_pos, reach); var out := of(s); var h := _host(s)
	if h: out.append_array(of(h))
	return out
static func _host(s: Structure) -> Structure:
	var b := SubBody.of(s) if s and s.kind == "sub" else null
	if b == null: return null
	if not b.clamped: return b.docked_to()
	var k := _yard(s, b)
	return k.structure if k else null
static func _yard(s: Structure, b: SubBody) -> Device:
	for q: Structure in Sim.structures.values():
		var k: Device = q.devices.get(b.keel) if q != s else null
		if k and int(k.state.get("sub", 0)) == s.uid: return k
	return null
static func structure_near(world_pos: Vector3, reach := NEAR) -> Structure:
	var inside := Sim.sample(world_pos).structure
	if inside: return inside
	var best: Structure = null; var close := reach
	for s: Structure in Sim.structures.values():
		for d in devices(s):
			var m := d.world_pos().distance_to(world_pos)
			if m <= close: close = m; best = s
	if best: return best
	for s: Structure in Sim.structures.values():                 # beside a hull in the clamps the lockers may be far: the yard's base pays
		var b := SubBody.of(s) if s.kind == "sub" else null
		if b == null or not b.clamped: continue
		var k := _yard(s, b)
		if k and k.world_pos().distance_to(world_pos) <= reach + 6.0: return k.structure
	return null

static func count(pockets: Inventory, stores: Array, id: String) -> int:
	var n := pockets.count(id) if pockets else 0
	for v: Inventory in stores: n += v.count(id)
	return n
## What is still short: {item: count}. Empty means it can be paid.
static func missing(pockets: Inventory, stores: Array, cost: Dictionary) -> Dictionary:
	var out := {}
	for id: String in cost:
		var n := int(cost[id]) - count(pockets, stores, id)
		if n > 0: out[id] = n
	return out
static func pay(pockets: Inventory, stores: Array, cost: Dictionary) -> bool:
	if not missing(pockets, stores, cost).is_empty(): return false
	for id: String in cost:
		var n := int(cost[id])
		for v: Inventory in ([pockets] if pockets else []) + stores:
			var k := mini(n, v.count(id))
			if k > 0: v.remove(id, k); n -= k
	return true

## Puts everything outside the hotbar away: with its like, else under its label, else into `at`, else wherever there is room.
## Bottles stay. What fits nowhere stays in the pockets. {moved: items, lockers: how many took something}
static func stow(pockets: Inventory, s: Structure, at: Device) -> Dictionary:
	var moved := 0; var used := {}; var all := devices(s)
	if at and all.has(at): all.erase(at); all.push_front(at)
	for i in range(FIRST_SLOT, pockets.slots.size()):
		if pockets.slots[i].is_empty(): continue
		var id := String(pockets.slots[i].id); var word := kind(id)
		if Registry.item(id).has("litres"): continue
		var order: Array[Device] = []
		for pass_ in 3:
			for d in all:
				if order.has(d) or not takes(d, id): continue
				if pass_ == 2 or (d.inventory().count(id) > 0 if pass_ == 0 else label_of(d) == word): order.append(d)
		for d in order:
			if pockets.slots[i].is_empty(): break
			var had := int(pockets.slots[i].count); pockets.move(i, d.inventory())
			var gone := had - int(pockets.slots[i].get("count", 0))
			if gone > 0: moved += gone; used[d.uid] = true
	if moved > 0: Events.stowed.emit(moved, used.size())
	return {"moved": moved, "lockers": used.size()}
## A parts rack hangs up machine parts and nothing else.
static func takes(d: Device, item_id: String) -> bool: return Assembly.part_type(item_id) != "" or not is_rack(d)
