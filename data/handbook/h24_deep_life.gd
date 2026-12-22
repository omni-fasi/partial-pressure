extends RefCounted
## Sea life in the new places: the caves, the vents and seeps, Haldane, and the deep floor. Each species is named by the scanner.
static func data() -> Dictionary:
	var o := {}
	o["sea_caves"] = {"title": "Cave life", "cat": "Sea life", "order": 110, "links": ["sea_cave_eel", "sea_warm_life", "sea_haldane_life", "sea_deep_floor", "sea_fish"], "body": """Caves are dark, still and short of food. What lives in them has given up eyes and colour, and none of it is food.

[table=3]
[cell][b]Animal[/b]   [/cell][cell][b]Where[/b]   [/cell][cell][b]Note[/b][/cell]
[cell]Blind shrimp   [/cell][cell]Every cave   [/cell][cell]Thousands hanging in the still water. A lamp means nothing to them; a kick scatters them.[/cell]
[cell]Ghostfish   [/cell][cell]The Sink, the Fissure   [/cell][cell]Pale, eyeless, keeps out of the way of anything that moves the water.[/cell]
[cell]Crevice eel   [/cell][cell]Cracks in the walls   [/cell][cell]Bites. See [url=sea_cave_eel]crevice eel[/url].[/cell]
[cell]Glow-worm curtain   [/cell][cell]Cave roofs   [/cell][cell]Larvae letting down threads of glowing beads. Harmless.[/cell]
[/table]

[b]Glow-worms[/b] dim under a lamp held on them. Turn the lamp off, wait a few seconds, and the roof lights up again, enough to see the shape of the chamber by.

[b]Swimming quietly[/b] keeps the shrimp where they are. A shrimp cloud bursting apart behind you means something else moved the water.

No hunter follows a diver into a cave. Warm life in the lava tubes is under [url=sea_warm_life]warm water[/url]."""}
	o["sea_cave_eel"] = {"title": "Crevice eel", "cat": "Sea life", "order": 120, "links": ["sea_caves", "sea_fish"], "body": """Keep two metres from any crack in a cave wall that shows a pair of green eyes in your lamp.

The eel lives in its crack and never leaves it. Its eyes have a mirror behind them, so a lamp picks them out from twenty metres: two points of light in the rock, steady, looking back.

[ul]
Within about six metres it comes half out and opens its mouth. That is the warning.
Within two metres, for half a second, it strikes. The bite is about 16 points.
After a strike, or a hit, it pulls back in and stays in for a minute.
[/ul]

Pass on the far side of the chamber, or wait for it to sulk. A speargun works, and it is two meals, but the crack is usually where you want to swim."""}
	o["sea_warm_life"] = {"title": "Vents, seeps and the warm tubes", "cat": "Sea life", "order": 130, "links": ["sea_crabs", "sea_caves", "sea_deep_floor"], "body": """Where warm or sour water comes out of the floor, there is food without daylight, and life crowds round it.

[b]Bacteria mats.[/b] Orange and faintly lit round the vents and in the warm lava tubes; white at the cold seeps on the plain. A mat is a sign of chemistry, not of heat on its own.
[b]Tube worms.[/b] White tubes with red plumes, packed close to the warmest water. Where the worms stop, the water is too hot or too cold for them.
[b]Seep mussels.[/b] Long dark shells in clumps round a white mat on the plain. Each clump is a cold seep: methane, no heat.
[b]Vent crabs.[/b] They follow the warmth, in the lava tubes too. See [url=sea_crabs]crabs[/url].

None of these are food. A white mat with mussels on open plain is worth a mark on the map: nothing else on the plain looks like it."""}
	o["sea_haldane_life"] = {"title": "The tenants of Haldane", "cat": "Sea life", "order": 140, "links": ["sea_caves", "sea_fish", "sea_deep_floor"], "body": """Five years under water have turned the town into a reef. Look in the flooded rooms before you go in.

[b]Haldane grouper.[/b] A metre of fish living in the flooded ground floors, one or two to a room. Slow and curious; it comes to the door to look at a lamp. Three meals, and it does not leave its room, so it is easy to find again.
[b]Den octopus.[/b] Has taken one small room. It watches whoever comes in, goes pale and flat when you come close, and leaves for the far corner if you reach for it. Harmless.
[b]Plumed anemones[/b] and anemones grow on the hull plates; sponges and tube worms on the roofs. Plates covered in growth have been under water a long time.

The groupers are the best food in the town. Spear one in its room and it cannot get away."""}
	o["sea_deep_floor"] = {"title": "The deep plain, wall and trench", "cat": "Sea life", "order": 150, "links": ["sea_warm_life", "sea_haldane_life", "sea_caves", "sea_hunters"], "body": """Below the vents, almost nothing is food and almost nothing is dangerous, except what is listed under [url=sea_hunters]hunters[/url].

[table=3]
[cell][b]Name[/b]   [/cell][cell][b]Where[/b]   [/cell][cell][b]Note[/b][/cell]
[cell]Black angler   [/cell][cell]Plain, wall, trench   [/cell][cell]A lit rod over a large mouth, a few metres off the bottom. Harmless. The light twitches.[/cell]
[cell]Chain siphonophore   [/cell][cell]Wall and trench, below 300 m   [/cell][cell]Twelve metres of colony with a lit line hanging from every link. Its sting does not reach through a suit.[/cell]
[cell]Giant isopod   [/cell][cell]Trench floor   [/cell][cell]Walks the bottom looking for the dead.[/cell]
[cell]Glass sponge reef   [/cell][cell]The wall, 330 to 760 m   [/cell][cell]White lattice chimneys on the ledges.[/cell]
[cell]Sea pens   [/cell][cell]Plain and trench mud   [/cell][cell]Feather shapes standing in the mud.[/cell]
[/table]

[b]A light that does not move[/b] is a lantern sitter or an angler. A light that drifts in a long line is a siphonophore.

[b]Isopods come to raw fish.[/b] Drop one on the trench floor and they arrive within a minute or two from twenty metres round: a way to see what else is about."""}
	return o
