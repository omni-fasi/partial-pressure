extends RefCounted
## Materials that only the caves give (world/caves/). calcite_spar grows in the Sink's galleries, rare_earth in the lava tubes.
static func data() -> Dictionary:
	return {
		"calcite_spar": {"name": "Calcite spar", "cat": "raw", "stack": 20, "color": "e8dcc0", "desc": "Clear calcite from the Sink galleries. It splits light in two. Lenses, sonar crystals, rated boards."},
		"rare_earth": {"name": "Rare earth ore", "cat": "raw", "stack": 20, "color": "7a4b3a", "desc": "Heavy dark stone from the lava tubes. Makes magnets strong enough for good motors."},
	}
