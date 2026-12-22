extends RefCounted
## Recipes for the exploration gear. calcite_spar and rare_earth come from the caves (data/items/caves.gd).
static func data() -> Dictionary:
	return {
		"reel": {"at": "fabricator", "in": {"polymer": 2, "steel_plate": 1}, "out": {"reel": 1}, "time": 5.0},
		"chem_light": {"at": "chem_bench", "in": {"polymer": 1, "glass": 1, "coral_lime": 1}, "out": {"chem_light": 5}, "time": 5.0},
		"marker_buoy": {"at": "fabricator", "in": {"polymer": 2, "electronics": 1, "battery_cell": 1, "steel_plate": 1}, "out": {"marker_buoy": 2}, "time": 6.0},
		"pinger": {"at": "fabricator", "in": {"calcite_spar": 2, "electronics": 2, "copper_wire": 2, "battery_cell": 1}, "out": {"pinger": 1}, "time": 10.0},
		"detector": {"at": "fabricator", "in": {"copper_wire": 6, "electronics": 2, "battery_cell": 1, "polymer": 1}, "out": {"detector": 1}, "time": 8.0},
		"lift_bag": {"at": "fabricator", "in": {"polymer": 3, "mechanical_parts": 1}, "out": {"lift_bag": 1}, "time": 6.0},
		"scooter_mk2": {"at": "fabricator", "in": {"scooter": 1, "rare_earth": 3, "battery_cell": 3, "titanium_plate": 1}, "out": {"scooter_mk2": 1}, "time": 18.0, "tier": 1},
	}
