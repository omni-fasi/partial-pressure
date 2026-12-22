extends RefCounted
## The diver's exploration gear (round 3). Tools live in player/tools/, what they leave in the sea in world/finds/.
## Blueprint locks for these are added by the progression agent, not here.
static func data() -> Dictionary:
	return {
		"reel": {"name": "Guide reel", "cat": "tool", "stack": 1, "color": "e8e2cc", "desc": "150 m of line. Tie off, swim out, follow it home."},
		"chem_light": {"name": "Light stick", "cat": "tool", "stack": 10, "color": "7fe08a", "desc": "Snap and throw. Glows ten minutes and stays where it lands."},
		"marker_buoy": {"name": "Marker buoy", "cat": "tool", "stack": 5, "color": "f2762e", "desc": "A weight, a float and a lamp. Shows on the compass."},
		"pinger": {"name": "Sonar pinger", "cat": "tool", "stack": 1, "color": "c8a05a", "desc": "One ping draws rock, openings and metal out to 80 m."},
		"detector": {"name": "Metal detector", "cat": "tool", "stack": 1, "color": "d8d2c0", "desc": "Clicks faster over buried metal. Dig where it races."},
		"lift_bag": {"name": "Lift bag", "cat": "tool", "stack": 2, "color": "f2b52a", "desc": "Raises what you cannot carry. Fills from your bottle."},
		"scooter_mk2": {"name": "Sea scooter mk2", "cat": "gear", "stack": 1, "color": "e0662a", "desc": "Rare-earth motor. Faster, and runs nearly twice as long."},
	}
