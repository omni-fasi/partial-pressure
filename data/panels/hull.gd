extends RefCounted
## Everything that can sit on a cell face. rating = pressure difference in kPa it survives forever.
static func data() -> Dictionary:
	return {
		"hull": {"name": "Steel hull plate", "desc": "Welded steel. Holds a one-atmosphere room down to about 55 m.", "rating": 560.0, "orient": "any", "cost": {"steel_plate": 2}, "tier": 0, "u": 0.5},
		"hull_ti": {"name": "Titanium hull plate", "desc": "Ribbed titanium for the slope. Good for 260 m at one atmosphere.", "rating": 2650.0, "orient": "any", "cost": {"titanium_plate": 2, "steel_plate": 1}, "tier": 1, "u": 0.45},
		"hull_syn": {"name": "Composite hull plate", "blueprint": "bp_composite", "desc": "Syntactic composite over titanium. Rated to 1000 m.", "rating": 10200.0, "orient": "any", "cost": {"composite": 2, "titanium_plate": 1}, "tier": 2, "u": 0.2},
		"window": {"name": "Acrylic window", "desc": "Thick acrylic. The view costs strength: 45 m at one atmosphere.", "rating": 460.0, "orient": "any", "transparent": true, "cost": {"acrylic": 2, "steel_plate": 1}, "tier": 0, "u": 0.9},
		"window_ti": {"name": "Deep viewport", "desc": "Conical sapphire port in a titanium ring. Good for 250 m.", "rating": 2550.0, "orient": "any", "transparent": true, "cost": {"sapphire_glass": 1, "titanium_plate": 2}, "tier": 1, "u": 0.8},
		"door": {"name": "Pressure door", "desc": "Bulkhead door. Close it and the other side can flood without you.", "rating": 900.0, "orient": "wall", "operable": true, "open_area": 2.0, "cost": {"steel_plate": 3, "mechanical_parts": 1}, "tier": 0, "u": 0.6},
		"door_ti": {"name": "Titanium pressure door", "desc": "Bulkhead door for the slope and for boats. Holds 26 bar of difference.", "rating": 2650.0, "orient": "wall", "operable": true, "open_area": 2.0, "cost": {"titanium_plate": 3, "mechanical_parts": 1}, "tier": 1, "u": 0.55},
		"hatch_ti": {"name": "Titanium hatch", "desc": "Round titanium hatch. Holds 26 bar of difference.", "rating": 2650.0, "orient": "floor", "operable": true, "open_area": 1.0, "cost": {"titanium_plate": 3, "mechanical_parts": 1}, "tier": 1, "u": 0.55},
		"hatch": {"name": "Floor hatch", "desc": "Round hatch between decks, or down into the sea.", "rating": 900.0, "orient": "floor", "operable": true, "open_area": 1.0, "cost": {"steel_plate": 2, "mechanical_parts": 1}, "tier": 0, "u": 0.6},
		"moonpool": {"name": "Moon pool", "desc": "An open floor. Water stays out only while room pressure matches the sea at this depth.", "rating": 1.0e9, "orient": "floor", "always_open": true, "open_area": 3.6, "cost": {"steel_plate": 4}, "tier": 0, "u": 1.5},
		"frame": {"name": "Open frame", "desc": "A bare frame. Holds nothing back.", "rating": 1.0e9, "orient": "any", "always_open": true, "open_area": 5.0, "cost": {"steel_plate": 1}, "tier": 0, "u": 2.0},
		"deck": {"name": "Deck grating", "desc": "A floor you can walk on. Air and water pass through.", "rating": 1.0e9, "orient": "floor", "seals": false, "cost": {"steel_plate": 1}, "tier": 0},
		"ladder": {"name": "Ladder opening", "desc": "Deck opening with a ladder. Does not seal.", "rating": 1.0e9, "orient": "floor", "seals": false, "cost": {"steel_plate": 1}, "tier": 0},
	}
