extends RefCounted
## Exploration gear: the reel, light sticks, marker buoys, the pinger, the metal detector, lift bags and scooters.
static func data() -> Dictionary:
	var o := {}
	o["gear_way_home"] = {"title": "Finding your way home", "cat": "Deep", "order": 300, "links": ["gear_reel", "gear_lights", "gear_pinger", "gear_detector", "gear_lift_bag", "gear_scooter", "fd_gas_clock"], "body": """Before you go somewhere new, decide how you will find the way back.

Turn round when a third of your gas is gone. Half of what is left gets you home, the rest is for what goes wrong.

[ul]
[url=gear_reel]Guide reel[/url]: a line you can follow home blind.
[url=gear_lights]Light sticks and marker buoys[/url]: lights to steer by, and marks on the compass.
[url=gear_pinger]Sonar pinger[/url]: rock, openings and metal out to 80 m.
[url=gear_detector]Metal detector[/url]: what is buried under the sand.
[url=gear_lift_bag]Lift bags[/url]: bringing home what you cannot carry.
[url=gear_scooter]Sea scooters[/url]: going further on the same gas.
[/ul]

In a cave the way out is never the way you think it is. Lay a line."""}
	o["gear_reel"] = {"title": "Guide reel", "cat": "Deep", "order": 310, "links": ["gear_way_home", "gear_lights"], "body": """A spool of 150 m of line. Tie it off outside, swim in, and follow it out again.

[b]Tie off.[/b] Aim at rock or a structure within reach and press {key:primary}. The line pays out behind you as you swim. It bends round rock on its own; each bend and each tie-off carries an orange arrow that points back to where you started.
[b]More tie-offs.[/b] {key:primary} on rock again while laying adds a tie-off. Do it at every turn: it keeps the line out of the silt.
[b]Reel in.[/b] Hold {key:secondary}. The reel winds in and pulls you back along the line, anchor by anchor, to the first tie-off.
[b]Let go.[/b] Put the reel away and the line is clipped off where you are. Come back to that end with the same reel and press {key:primary} to take it up again.
[b]Follow.[/b] Beside any line, with nothing in the crosshair, hold {key:interact} and it pulls you towards the tie-off. Hold {key:alt_interact} to go the other way.

When the reel is empty the line stops you. One line per reel. Lines stay where you leave them, saved with the game."""}
	o["gear_lights"] = {"title": "Light sticks and marker buoys", "cat": "Deep", "order": 320, "links": ["gear_way_home", "gear_reel"], "body": """Light sticks glow for ten minutes where they land. Buoys stand until you take them back.

[b]Light sticks.[/b] {key:primary} snaps one and throws it; it sticks to whatever it hits. {key:secondary} picks green or amber. Use one colour for the way in and the other for danger. A stick lights the water round it while it is one of the few nearest you; further off it is a glowing point you can steer by.
[b]Marker buoys.[/b] A weight, a short line, a float and an amber lamp that blinks every two seconds. {key:primary} sets one on the bottom where you look, or straight below you, with the next number. {key:secondary} sets one and asks for a name. Every buoy shows on the compass with its name and range.
[b]Take it back.[/b] {key:interact} on a buoy puts it back in your pockets. {key:alt_interact} renames it.

Light sticks are made at the chem bench, buoys at the fabricator."""}
	o["gear_pinger"] = {"title": "Sonar pinger", "cat": "Deep", "order": 330, "links": ["gear_way_home", "gear_detector"], "body": """One ping draws the rock round you, the openings in it and any metal, out to 80 m.

Press {key:primary}. A sweep goes round in under a second and paints a scope on the right of the view: you in the middle, the way you face at the top, rings every 20 m.

[ul]
Green dots: rock. Brighter is closer to your own depth.
Brackets: a gap in the rock close on both sides. A way through.
Amber squares: metal, with range and height. Wrecks, lost gear, boats, crates.
Rings: caves the sonar can hear.
[/ul]

An echo nobody has visited reads as a metal echo or a cave opening, and goes on your map as heard. The picture fades after a few seconds; ping again as you move. The lens is optical calcite from the caves."""}
	o["gear_detector"] = {"title": "Metal detector", "cat": "Deep", "order": 340, "links": ["gear_way_home", "gear_pinger"], "body": """Finds metal buried under the sand. The clicks and the needle speed up as you close in.

Swim low and slow. The coil hears about 10 m. When the clicks run together and the needle is hard over, you are on top of it.
[b]Dig.[/b] Get down to the sand and hold {key:primary}. It takes a couple of seconds and lifts a cloud of silt. Rock cannot be dug.

Survey camps and old moorings are where buried caches tend to be."""}
	o["gear_lift_bag"] = {"title": "Lift bags and heavy crates", "cat": "Deep", "order": 350, "links": ["gear_way_home", "cylinders", "moon_pools", "dev_locker"], "body": """A heavy crate weighs about 45 kg in the water. A lift bag full of your own gas makes it weightless.

[b]Fill.[/b] Hold a lift bag, aim at the crate and hold {key:primary}. The bag fills from the bottle you are breathing. The readout says what it costs before you start: a few bar at 30 m, a great deal at 250 m, because gas is squeezed by depth.
[b]Tow.[/b] The crate rises off the bottom and trims itself a little under two metres up. {key:interact} takes its line. It follows you and slows you down: about 1.5 m/s swimming, more with a scooter. Going deeper, the bag tops itself up from your bottle; going up, it vents.
[b]Open.[/b] Crates are banded shut. Bring it to a base or a boat, near a moon pool or a locker, and hold {key:interact}. What is inside goes into the locker if there is one, otherwise to you, and the bag comes back.
[b]Dump.[/b] {key:alt_interact} lets the gas out. The crate sinks and you get the bag back.

Watch your gas. A bag filled deep can cost more than the swim home."""}
	o["gear_scooter"] = {"title": "Sea scooters", "cat": "Deep", "order": 360, "links": ["gear_way_home", "power_budget"], "body": """Hold a scooter and it pulls you at twice swimming pace while you breathe less hard.

Hold {key:primary} or {key:move_forward}. {key:secondary} switches its lamp, which reaches further than the helmet lamp.
[b]Battery.[/b] The plain scooter runs about six minutes, the lamp barely matters. It charges from the base batteries while you are inside a base or a boat with it in your pockets, at 1.5 kW. That is real energy: watch the batteries.
[b]Mk2.[/b] A rare-earth motor from the lava tubes: about a quarter faster and nearly twice as long on a charge. Made from a plain scooter at the fabricator.

Close to the bottom the wash lifts silt. In a cave that takes the view away. Keep off the floor."""}
	return o
