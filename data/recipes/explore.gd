extends RefCounted
## A spare vehicle, for when the first one is somewhere you will not go. Cheaper than the dock it flies from.
static func data() -> Dictionary:
	return {
		"rov": {"at": "fabricator", "in": {"titanium_plate": 1, "electronics": 2, "copper_wire": 4, "battery_cell": 2, "rare_earth": 1, "polymer": 1}, "out": {"rov": 1}, "time": 16.0},
	}
