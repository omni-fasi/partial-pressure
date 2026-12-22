extends RefCounted
## What the cave materials are good for besides the exploration gear (data/recipes/gear.gd).
static func data() -> Dictionary:
	return {
		"spar_boards": {"at": "fabricator", "in": {"electronics": 2, "calcite_spar": 1, "polymer": 1}, "out": {"adv_electronics": 1}, "time": 10.0, "tier": 1},
		"magnet_parts": {"at": "fabricator", "in": {"rare_earth": 1, "copper_wire": 2, "steel_plate": 1}, "out": {"mechanical_parts": 5}, "time": 6.0},
	}
