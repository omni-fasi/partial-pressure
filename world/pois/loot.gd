extends RefCounted
## What the finds hold, by table and depth. The same crate always rolls the same things (seeded by find and key), so a
## find can be freed and made again without its contents changing; what the player took is kept by the pois system.
## Ids that no data file defines (data_tape, rare_earth and calcite_spar come from other parts of the game) are left out.
## Values: a count, or a slot meta Dictionary for a gas bottle (as world/sites/site.gd add_loot).

## Each line: [item id, chance 0..1, least, most]. "bottle" is a part-filled cylinder, its gas chosen by depth.
const TABLES := {
	"stores": [["steel_plate", 0.8, 2, 6], ["copper_wire", 0.7, 3, 9], ["pipe", 0.6, 3, 8], ["polymer", 0.5, 1, 3], ["glass", 0.4, 1, 3], ["mechanical_parts", 0.35, 1, 2], ["ration", 0.35, 1, 3], ["data_tape", 0.3, 1, 1]],
	"galley": [["ration", 0.9, 2, 4], ["water_bottle", 0.8, 1, 3], ["flare", 0.5, 1, 2], ["medkit", 0.25, 1, 1]],
	"survival": [["ration", 0.95, 2, 4], ["water_bottle", 0.9, 2, 3], ["flare", 0.85, 2, 4], ["medkit", 0.7, 1, 1], ["o2_ampoule", 0.4, 1, 1]],
	"medical": [["medkit", 1.0, 1, 2], ["o2_ampoule", 0.7, 1, 2], ["water_bottle", 0.3, 1, 1]],
	"tech": [["electronics", 0.85, 1, 3], ["battery_cell", 0.6, 1, 2], ["copper_wire", 0.6, 2, 5], ["data_tape", 0.55, 1, 1], ["glass", 0.25, 1, 2]],
	"survey": [["data_tape", 0.7, 1, 1], ["electronics", 0.5, 1, 1], ["battery_cell", 0.5, 1, 2], ["flare", 0.6, 1, 3], ["ration", 0.5, 1, 2], ["bottle", 0.45, 1, 1], ["calcite_spar", 0.12, 1, 2]],
	"gas": [["bottle", 1.0, 1, 1], ["bottle", 0.5, 1, 1], ["flare", 0.8, 2, 3], ["o2_ampoule", 0.6, 1, 1], ["medkit", 0.4, 1, 1], ["calcite_spar", 0.15, 1, 2]],
	"salvage": [["salvage", 0.9, 3, 6], ["steel_plate", 0.6, 1, 3], ["pipe", 0.45, 1, 3], ["mechanical_parts", 0.3, 1, 1], ["data_tape", 0.15, 1, 1]],
	"car": [["ration", 0.7, 1, 2], ["water_bottle", 0.6, 1, 2], ["medkit", 0.5, 1, 1], ["flare", 0.5, 1, 2], ["mechanical_parts", 0.6, 1, 2], ["battery_cell", 0.4, 1, 1]],
	"workshop": [["mechanical_parts", 0.9, 2, 3], ["electronics", 0.7, 1, 2], ["pipe", 0.6, 3, 6], ["steel_plate", 0.6, 2, 5], ["data_tape", 0.6, 1, 1], ["copper_wire", 0.5, 2, 6], ["rare_earth", 0.08, 1, 1]],
	"wheelhouse": [["flare", 0.8, 1, 3], ["electronics", 0.5, 1, 1], ["battery_cell", 0.4, 1, 1], ["medkit", 0.4, 1, 1], ["data_tape", 0.35, 1, 1]],
	"old": [["copper_wire", 0.8, 3, 7], ["salvage", 0.6, 1, 3], ["glass", 0.6, 1, 3], ["mechanical_parts", 0.25, 1, 1]],
	"deep": [["adv_electronics", 0.4, 1, 1], ["titanium_plate", 0.45, 1, 3], ["battery_cell", 0.6, 1, 2], ["data_tape", 0.7, 1, 1], ["rare_earth", 0.12, 1, 2], ["sapphire_glass", 0.2, 1, 1]],
	"heavy": [["data_tape", 0.9, 1, 2], ["mechanical_parts", 0.7, 2, 4], ["electronics", 0.6, 1, 3], ["titanium_plate", 0.5, 2, 4], ["battery_cell", 0.5, 1, 2], ["adv_electronics", 0.2, 1, 1], ["rare_earth", 0.15, 1, 2], ["copper_wire", 0.5, 4, 10]],
	"cache": [["ration", 0.5, 1, 2], ["flare", 0.5, 1, 2], ["copper_wire", 0.4, 2, 5], ["battery_cell", 0.35, 1, 1], ["data_tape", 0.45, 1, 1], ["electronics", 0.3, 1, 1], ["medkit", 0.2, 1, 1], ["calcite_spar", 0.07, 1, 1], ["rare_earth", 0.07, 1, 1]],
}

## Ready machine parts, one line each: [item id, chance]. Somebody else's workshop saves the diver a turn at his own. At most one to a
## crate, and rolled after everything else, so that the rest of a crate is what it was before there were parts.
const PARTS := {
	"workshop": [["part_motor", 0.4], ["part_gearbox", 0.4], ["part_pump", 0.5]], "wheelhouse": [["part_gauges", 0.5], ["part_board", 0.35]],
	"tech": [["part_board", 0.45]], "salvage": [["part_pump", 0.25], ["part_motor", 0.25]], "stores": [["part_propeller", 0.2], ["part_pump", 0.2]], "heavy": [["part_motor", 0.5], ["part_gearbox", 0.6], ["part_cells", 1.0]],
}

## Items for one crate: id -> count (or a bottle's slot meta). Never empty when anything in the table exists.
static func roll(table: String, depth: float, seed_: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	var lines: Array = TABLES.get(table, TABLES.salvage)
	var out := {}
	for l: Array in lines:
		var chance: float = l[1]
		if str(l[0]) == "rare_earth" and depth < 150.0: chance *= 0.3             # lava tube stone: rarer high up
		if r.randf() >= chance: continue
		_put(out, str(l[0]), r.randi_range(int(l[2]), int(l[3])), depth, r, table == "gas")
	if depth > 300.0 and table != "deep" and r.randf() < 0.35:                     # deep crates were packed for deep work
		var d: Array = TABLES.deep[r.randi() % (TABLES.deep as Array).size()]
		_put(out, str(d[0]), r.randi_range(int(d[2]), int(d[3])), depth, r)
	if out.is_empty():
		for l: Array in lines:
			_put(out, str(l[0]), int(l[2]), depth, r, table == "gas")
			if not out.is_empty(): break
	for l: Array in PARTS.get(table, []):
		if r.randf() < float(l[1]): _put(out, str(l[0]), 1, depth, r); break
	return out

static func _put(out: Dictionary, id: String, n: int, depth: float, r: RandomNumberGenerator, staged := false) -> void:
	if id == "bottle":
		var key := "bottle_small"
		if out.has(key): key = "bottle_twin" if Registry.items.has("bottle_twin") and not out.has("bottle_twin") else ""
		if key == "" or not Registry.items.has(key): return
		out[key] = Suit.filled(key, mix_for(depth, staged), r.randf_range(5000.0, 17000.0)).meta
		return
	if not Registry.items.has(id): return
	out[id] = int(out.get(id, 0)) + n

## What a diver would have left in a bottle at this depth: air shallow, deeper a helium mix with the oxygen of a rich breath and
## nitrogen under what makes a diver drunk, both worked out from the pressure there. `staged` gas (cave divers' boxes) was carried
## for somewhere deeper: lean, breathable where it lies, good to about three and a half times that pressure.
static func mix_for(depth: float, staged := false) -> Array:
	if depth < 30.0 and not staged: return [0.21, 0.79, 0.0, 0.0, 0.0]
	var kpa := Ocean.pressure(-depth)
	var o2 := minf(0.21, (45.0 if staged else 100.0) / kpa); var n2 := minf(1.0 - o2, (70.0 if staged else 230.0) / kpa)
	return [o2, n2, 0.0, 1.0 - o2 - n2, 0.0]

## Fills an inventory from roll().
static func fill(inv: Inventory, items: Dictionary) -> void:
	for id: String in items:
		var v: Variant = items[id]
		if v is Dictionary: inv.add(id, 1, v)
		else: inv.add(id, int(v))
