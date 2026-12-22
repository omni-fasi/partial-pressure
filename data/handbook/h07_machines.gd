extends RefCounted
## Machines: lamps, beds, lockers, food, fabrication, mining, sonar.
static func data() -> Dictionary:
	var o := {}
	o["making_things"] = {"title": "Making things", "cat": "Machines", "order": 10, "links": ["dev_fabricator", "dev_smelter", "dev_chem_bench", "dev_galley", "dev_auto_miner", "co2_first"], "body": """Four stations turn what you mine into what you build.

[table=3]
[cell][b]Station[/b]   [/cell][cell][b]Makes[/b]   [/cell][cell][b]From[/b][/cell]
[cell][url=dev_smelter]Arc smelter[/url]   [/cell][cell]Steel, copper wire, glass, titanium   [/cell][cell]Ore, sand, salvage, sulfide[/cell]
[cell][url=dev_fabricator]Fabricator[/url]   [/cell][cell]Pipe, electronics, mechanical parts, battery cells, tools, bottles, suits, rebreathers   [/cell][cell]Metal and wire[/cell]
[cell][url=dev_chem_bench]Chemistry bench[/url]   [/cell][cell]Polymer, acrylic, soda lime, composite, medkits, fuel pellets, sapphire glass   [/cell][cell]Coral lime, kelp, glass[/cell]
[cell][url=dev_galley]Galley[/url]   [/cell][cell]Cooked fish, kelp stew   [/cell][cell]Fish, kelp[/cell]
[/table]

[b]Working.[/b] Open the station, choose a recipe and a count. The materials leave your pockets at once. Finished items land in the tray, 12 slots. If the tray is full the station waits: "Tray is full". You can cancel a queued batch and get the materials back.

[b]Time.[/b] Recipes list their time at full power. A station on low power takes proportionally longer. A better station is 60% faster per tier above what the recipe needs.

[b]Side effects.[/b] They heat the room, and the smelter breathes CO2 into it, 0.08 mol a second while working: the CO2 of eight resting people. Give it its own room, with its own scrubber, or switch the scrubber on from a logic rule. See [url=co2_first]CO2 first[/url].

[b]Standby.[/b] Idle stations draw 15 W."""}
	o["dev_light_wall"] = {"title": "Wall lamp", "cat": "Machines", "order": 100, "device": "light_wall", "links": ["dev_light_ceiling", "dev_light_flood", "dev_sub_lamp", "dev_locker"], "body": """A wall lamp: 25 W, and it works under water.

It is potted. {key:interact} switches it. {key:alt_interact} opens the window, with brightness 0 to 100%; at 0 it draws nothing. It dims when the power is low.

[b]Status.[/b] "Switched off". "Broken". "No power". "Low power".

Lights are the cheapest thing to switch off when the battery runs down. See [url=logic_examples]shedding load[/url]. Hunters come to warm lamps in the dark. See [url=sea_hunters]hunters[/url]."""}
	o["dev_light_ceiling"] = {"title": "Ceiling lamp", "cat": "Machines", "order": 101, "device": "light_ceiling", "links": ["dev_light_wall"], "body": """More light. 45 W, 1.8 times the wall lamp. It hangs from a ceiling and lights a whole room. The same controls: brightness and on and off."""}
	o["dev_light_flood"] = {"title": "Floodlight", "cat": "Machines", "order": 102, "device": "light_flood", "links": ["dev_light_wall", "sea_hunters"], "body": """A lit patch of seabed. Things notice.

160 W, six times the wall lamp, outdoors. Use it over a work site, a miner, a docking spot. Do not use it for fun in the dark below 100 m. See [url=sea_hunters]hunters[/url]: some are drawn to light, some to the hum of machines that run beside it."""}
	o["dev_bed"] = {"title": "Bunk", "cat": "Machines", "order": 103, "device": "bed", "links": ["fd_day", "co2_first", "dev_alarm"], "body": """Sleep passes the night and saves the game.

{key:interact} sleeps until morning, or in daytime for four game hours. The base and your body keep running while you do. You wake if the air goes bad, if a danger alarm sounds or if you lose health. You heal three times as fast asleep and your tiredness clears.

[b]It refuses when.[/b]
[ul]
The room is under water, or the floor is wet: "Water on the floor".
Oxygen under 16 kPa or over 140 kPa.
CO2 over 1 kPa.
More than 3% hydrogen.
Under 5 C or over 40 C.
[/ul]
Once you are asleep the limits are a little wider, so a small drift will not wake you: oxygen 14 kPa, CO2 2 kPa, 1 C. It says why in a line on the screen. Sleeping needs a monitor and a scrubber that you trust. Put an [url=dev_alarm]alarm[/url] in the room."""}
	o["dev_locker"] = {"title": "Locker", "cat": "Machines", "order": 104, "device": "locker", "links": ["dev_locker_large", "dev_drill_arm", "dev_sub_keel"], "body": """24 slots. Plain storage.

Take the locker down and its contents go into your pockets. Submarines use the lockers aboard as cargo: a drill arm puts ore in the nearest. A drydock marker draws from every locker of the base it belongs to when it builds a boat.

Put a locker next to each station you use most."""}
	o["dev_locker_large"] = {"title": "Cargo rack", "cat": "Machines", "order": 105, "device": "locker_large", "links": ["dev_locker", "dev_drill_arm"], "body": """60 slots, for a boat or a base that has outgrown its lockers. The same as a locker, two and a half times the room. Take it down and the contents come to you."""}
	o["dev_algae_tank"] = {"title": "Algae tank", "cat": "Machines", "order": 106, "device": "algae_tank", "links": ["co2_first", "dev_scrubber_lime", "dev_galley", "dev_water_tap"], "body": """Eats CO2 and light, gives oxygen and dinner. Slowly.

A dense culture takes 0.3 mol of CO2 a minute, half of what one resting person makes, and makes the same of oxygen. It needs light (its own lamp, 220 W), a water pipe and a room between 6 and 40 C.

[b]Growth.[/b] It starts thin and grows in about four minutes. Without light it dies back in fifteen. Every 4 mol of CO2 becomes an algae bar: one every 13 minutes at best. {key:alt_interact} harvests them. It holds 8 bars; fuller than that and it chokes to 40% speed: "Too thick. Harvest it". Cutting back costs a little of the culture.

[b]Status.[/b] "No light". "No water in the pipe". "Starved of CO2" under 0.03 kPa. "Too cold for algae" or "Too hot for algae".

Algae are a supplement, not a plan. One tank is half a person. A lime scrubber is the plan."""}
	o["dev_galley"] = {"title": "Galley", "cat": "Machines", "order": 107, "device": "galley", "links": ["making_things", "dev_algae_tank"], "body": """Turns fish into food. 900 W, a little CO2.

Raw fish is 10 points of food and a one in three chance of making you sick. Cooked fish is 38. Kelp stew is 55, and 18 of water. An algae bar is 24 and needs no cooking. Ration packs are 45 each and finite.

Food drops about 1.3 points a minute at rest. A ration pack covers about 35 minutes. Hunger is slow but it never stops."""}
	o["dev_fabricator"] = {"title": "Fabricator", "cat": "Machines", "order": 108, "device": "fabricator", "links": ["making_things", "dev_fabricator_mk2", "dev_smelter"], "body": """Makes parts and tools. 1100 W.

Pipe, electronics, mechanical parts, battery cells, cutters, welders, scanners, flares, fins, scooters, speargun, bottles, rebreathers, thermal and hard suits. The list grows as you find what you need.

Keep it fed from a locker nearby. Heat: it puts out 40% of its power into the room. Standby 15 W."""}
	o["dev_fabricator_mk2"] = {"title": "Precision fabricator", "cat": "Machines", "order": 109, "device": "fabricator_mk2", "links": ["dev_fabricator", "making_things"], "body": """Makes the parts that make you comfortable at 600 m. 2600 W, tier one.

Rated electronics, hard suits and anything else that needs a tier-one fabricator. On the recipes the ordinary one can also make, it is 60% faster."""}
	o["dev_smelter"] = {"title": "Arc smelter", "cat": "Machines", "order": 110, "device": "smelter", "links": ["making_things", "co2_first", "dev_scrubber_lime", "heat"], "body": """Ore to metal. Heats the room, and spits CO2 into it.

2400 W. Iron ore into steel, copper ore into wire, quartz sand into glass, ilmenite into titanium plate, salvage back into steel and parts.

[b]The room.[/b] 90% of the power ends up as heat and it breathes out 0.08 mol of CO2 a second, which in a four-cell room is 0.2 kPa a minute. A lime scrubber cartridge is gone in 19 minutes of smelting. Put the smelter in its own room with a scrubber, or run it for short bursts with a door shut."""}
	o["dev_chem_bench"] = {"title": "Chemistry bench", "cat": "Machines", "order": 111, "device": "chem_bench", "links": ["making_things", "dev_scrubber_lime", "panel_hull_syn"], "body": """Polymer, acrylic, soda lime, and later composites. 700 W.

Soda lime is two coral lime for a cartridge. Medkits from kelp and lime. Fuel pellets for the reactor. Composite for the hull of the deep. Sapphire glass for the viewports."""}
	o["dev_auto_miner"] = {"title": "Seabed miner", "cat": "Machines", "order": 112, "device": "auto_miner", "links": ["making_things", "dev_light_flood", "sea_hunters"], "body": """Chews the seabed under it into ore while you sleep. 1800 W.

One lump every nine seconds at full power into a 12-slot hopper. What comes up depends on where it stands. Move it to change the haul.

It must stand within 3 m of the ground. "Hopper is full" means it has stopped. Empty it before you sleep.

It is loud, and creatures that hunt by sound come to it. Do not leave one running where a harker can find it."""}
	o["dev_sonar_station"] = {"title": "Sonar station", "cat": "Machines", "order": 113, "device": "sonar_station", "links": ["dev_sonar_mast", "sea_hunters", "dev_helm", "power_budget"], "body": """Maps the seabed around you, and whatever is moving on it. 450 W.

Open the map with {key:map}. The list shows animals, wrecks, boats and vents, nearest first, with a bearing (0 is north) and depth.

[b]Active.[/b] Pings every six seconds out to the range you set, 100 to 1000 m. The ping is heard.
[b]Passive.[/b] Listens only. Half the range, and silent.

Use passive when something big is near. Use active when you need a vent."""}
	return o
