extends RefCounted
## Finds on the seabed: wrecks, camps, landers and lost gear, the plans five of them hold, and the caches buried in the sand.
static func data() -> Dictionary:
	var o := {}
	o["finds_wrecks"] = {"title": "Wrecks and finds", "cat": "Deep", "order": 200, "links": ["finds_plans", "finds_caches", "finds_reading", "gear_pinger", "prog_blueprints"], "body": """A century of work and accidents lies on this seabed. Most of it is worth a look.

[b]What is down there[/b]
[ul]
Boats: trawlers, lifeboats, an old schooner, the barge Brekke 7, the dive ship Halcyon.
Science: survey camps, research landers, a hydrophone line, cable repeaters.
Lost things: an aircraft, cars off the ferry, containers, moorings, divers' caches, debris.
[/ul]

[b]Finding them[/b]
Logs and radio name places; they go on the map as heard. A [url=gear_pinger]sonar ping[/url] shows metal as amber squares; an echo nobody has visited reads as a metal echo on the map until you get there. Some finds carry a lamp that still works, and a few have a float on a line, visible from further off than the wreck itself.

[b]What to take[/b]
Lockers, cases and crates can be searched; what you leave in them stays there. Loose steel and chain can be cut for salvage. Papers and boards are logs: read them, they often name the next place. Deeper wrecks hold better things and cost more gas to reach.

A find is named and filed in the journal when you first get within about 15 m of it, or put the scanner on it."""}
	o["finds_plans"] = {"title": "Plans in the wrecks", "cat": "Deep", "order": 210, "links": ["finds_wrecks", "prog_blueprints", "gear_detector", "gear_pinger", "gear_lift_bag"], "body": """Five finds keep drawings you cannot get anywhere else. Take them and the plan is yours.

[table=3]
[cell][b]Where[/b]   [/cell][cell][b]Depth[/b]   [/cell][cell][b]Plan[/b][/cell]
[cell]Survey camp   [/cell][cell]25 to 45 m   [/cell][cell][url=gear_detector]Metal detector[/url][/cell]
[cell]Research lander   [/cell][cell]60 to 95 m   [/cell][cell][url=gear_pinger]Sonar pinger[/url][/cell]
[cell]Barge Brekke 7   [/cell][cell]40 to 80 m   [/cell][cell][url=gear_lift_bag]Lift bag[/url][/cell]
[cell]Hydrophone line   [/cell][cell]160 to 240 m   [/cell][cell]Sonar mast[/cell]
[cell]Dive ship Halcyon   [/cell][cell]100 to 150 m   [/cell][cell]Recompression chamber[/cell]
[/table]

Only one camp, one lander and one hydrophone line hold drawings. Logs found at the others, and at the first ones, point the way on. The drawings are a tube or a folder near the work: in the camp's sled, by the lander's feet, in the barge's rigging locker, at the junction can, in the dive control hut on Halcyon's deck. {key:interact} to take them. The scanner says what a find holds."""}
	o["finds_caches"] = {"title": "Buried caches", "cat": "Deep", "order": 220, "links": ["gear_detector", "finds_wrecks", "finds_plans"], "body": """Survey crews and divers buried what they meant to come back for. About thirty such caches lie under the sand.

[b]Where.[/b] Near camps, moorings, wrecks and old work sites, and along the routes between them: the cable, and the lines the survey boats ran. Never in rock, never far below 700 m.
[b]Finding.[/b] Nothing shows above the sand. A [url=gear_detector]metal detector[/url] hears them about 10 m off.
[b]Digging.[/b] Get down to the sand over the spot and dig. What comes up goes into your pockets; what does not fit is dropped beside you. A cache is dug once.

Typical contents: salvage, steel, copper wire, a part-filled bottle, food, a medical kit, sometimes a data tape or a piece of rare earth. Caches below 300 m sometimes hold deep-work gear as well."""}
	o["finds_reading"] = {"title": "Reading a wreck", "cat": "Deep", "order": 230, "links": ["finds_wrecks", "sea_deep_floor"], "body": """What grows on a find tells you how long it has been down, and roughly how deep you are.

[b]Shelf.[/b] Pink crust, olive weed, orange sponges and soft coral. A wreck down a century is more reef than steel.
[b]Slope.[/b] Pale crust, ochre sponges, white and peach anemones.
[b]Deep.[/b] A grey skin of silt on everything flat, glass sponges and white anemones. Old steel grows rusticles: brown icicles of rust hanging from every edge.

Clean paint means a recent loss; recent losses are the ones with lockers worth opening. Moorings and survey gear were left on purpose and still carry their numbers."""}
	return o
