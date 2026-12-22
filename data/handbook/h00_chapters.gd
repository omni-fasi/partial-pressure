extends RefCounted
## One front page per category. They come first so that the handbook lists the categories in this order.
static func data() -> Dictionary:
	var o := {}
	o["ch_first_day"] = {"title": "Start here", "cat": "First day", "order": 0, "links": ["fd_hour", "fd_lander", "fd_keys", "fd_gas_clock", "fd_first_room", "fd_day", "fd_order", "fd_chapters"], "body": """Air first, then power, then everything else.

[ul]
[url=fd_hour]The first hour[/url]
[url=fd_lander]The lander[/url]
[url=fd_keys]Keys and tools[/url]
[url=fd_gas_clock]Your gas clock[/url]
[url=fd_first_room]Seal and drain your first room[/url]
[url=fd_day]Days, tides and sleeping[/url]
[url=fd_order]What to build, in order[/url]
[url=fd_chapters]The goal and the five chapters[/url]
[/ul]

The rest of the handbook is reference. Use the search box. Every machine has an article, and every article says what to do in its first line.

Times are at standard difficulty. Relaxed is about half as demanding on food, air and warmth, hard about 40% more."""}
	o["fd_chapters"] = {"title": "The goal and the five chapters", "cat": "First day", "order": 70, "links": ["fd_hour", "fd_order", "prog_blueprints", "gear_way_home"], "body": """The goal in the top left corner always says what to do next. The journal keeps it too, with the places you have heard of, the plans you have found and the logs you have read.

The story runs in five chapters:
[ul]
Survive: air, power, a room of your own, oxygen and lime. The checklist by the moon pool skips these lessons.
Look around: the Sink, the journal, a guide reel, the research bench and its data tapes.
Deeper: deep gas, titanium, the vent field, a boat, the lava tubes.
Haldane: the drowned mining town, its power house and its drawings.
KESTREL: the station at the bottom of the trench, and why it went quiet.
[/ul]

A place named in a goal goes on the map as heard of, with its depth and bearing. Something done early is ticked off when the list reaches it. Reach a later chapter's place first and the story follows you there; the lessons stay until you do them or skip them.

Some machines and gear are locked until you find their plans: see [url=prog_blueprints]Blueprints and the journal[/url]. Before you swim far, read [url=gear_way_home]Finding your way home[/url]."""}
	o["ch_breathing"] = {"title": "Breathing: the chapter", "cat": "Breathing", "order": 0, "links": ["partial_pressure", "co2_first", "room_air", "narcosis", "oxygen_toxicity", "trimix", "heliox", "cylinders", "gas_sources"], "body": """Four things can go wrong with the air: too little oxygen, too much CO2, too much oxygen, too much nitrogen. The numbers are in kPa.

[ul]
[url=partial_pressure]Partial pressure[/url]
[url=co2_first]CO2 first[/url]
[url=room_air]How long a room lasts[/url]
[url=hydrogen]Hydrogen[/url]
[url=narcosis]Nitrogen narcosis[/url]
[url=oxygen_toxicity]Oxygen toxicity[/url]
[url=trimix]Mixing trimix[/url] and [url=heliox]heliox[/url]
[url=cylinders]Cylinders and bottle stations[/url]
[url=gas_sources]Where gas comes from[/url]
[/ul]

The five gases: [url=gas_o2]oxygen[/url], [url=gas_n2]nitrogen[/url], [url=gas_co2]carbon dioxide[/url], [url=gas_he]helium[/url], [url=gas_h2]hydrogen[/url].

The machines that make, clean, move and store gas are listed below, with their guides."""}
	o["ch_pressure"] = {"title": "Pressure: the chapter", "cat": "Pressure", "order": 0, "links": ["one_atm_vs_ambient", "moon_pools", "hull_ratings", "bends", "saturation", "airlocks"], "body": """You choose what pressure to live at. Everything depends on it.

[ul]
[url=one_atm_vs_ambient]One atmosphere or ambient[/url]
[url=moon_pools]Moon pools[/url]
[url=hull_ratings]How deep each plate goes[/url]
[url=bends]The bends, and how to plan an ascent[/url]
[url=saturation]Living at depth[/url]
[url=airlocks]Airlocks[/url]
[url=dev_recompression_chamber]The recompression chamber[/url]
[/ul]"""}
	o["ch_power"] = {"title": "Power: the chapter", "cat": "Power", "order": 0, "links": ["power_budget", "tides", "circuits", "dev_turbine_small", "dev_battery_small", "dev_crank"], "body": """Every watt comes from somewhere and the tide stops four times a day.

[ul]
[url=power_budget]Power budgeting[/url], with a worked example
[url=tides]Tides and slack water[/url]
[url=circuits]Circuits, cables and priority[/url]
[/ul]

Sources: [url=dev_crank]crank[/url], [url=dev_turbine_small]turbine[/url], [url=dev_solar_mat]light mat[/url], [url=dev_thermo_vent]vent generator[/url], [url=dev_fuel_cell]fuel cell[/url], [url=dev_reactor]reactor[/url]. Stores: [url=dev_battery_small]battery[/url], [url=dev_battery_bank]bank[/url]."""}
	o["ch_water"] = {"title": "Water and heat: the chapter", "cat": "Water and heat", "order": 0, "links": ["water_supply", "heat", "dev_bilge_pump", "dev_desalinator", "dev_heater"], "body": """Drinking water, dry floors, warm rooms.

[ul]
[url=water_supply]Drinking water[/url]
[url=heat]Heat and cold[/url]
[/ul]"""}
	o["ch_building"] = {"title": "Building: the chapter", "cat": "Building", "order": 0, "links": ["building_rules", "reading_networks", "hull_ratings", "panel_hull"], "body": """The builder, the grid, and every kind of plate.

[ul]
[url=building_rules]Building rules[/url]
[url=reading_networks]Reading a pipe network[/url]
[url=hull_ratings]How deep each plate goes[/url]
[/ul]

Plates: [url=panel_hull]steel hull[/url], [url=panel_hull_ti]titanium[/url], [url=panel_hull_syn]composite[/url], [url=panel_window]window[/url], [url=panel_window_ti]deep viewport[/url], [url=panel_door]door[/url], [url=panel_door_ti]titanium door[/url], [url=panel_hatch]hatch[/url], [url=panel_hatch_ti]titanium hatch[/url], [url=panel_moonpool]moon pool[/url], [url=panel_frame]frame[/url], [url=panel_deck]deck[/url], [url=panel_ladder]ladder[/url]."""}
	o["ch_machines"] = {"title": "Machines: the chapter", "cat": "Machines", "order": 0, "links": ["making_things", "em_not_working", "dev_fabricator", "dev_smelter"], "body": """Things that make things, and things that keep you comfortable.

[ul]
[url=making_things]Making things[/url]
[url=em_not_working]Why is my machine not working[/url]
[/ul]"""}
	o["ch_deep"] = {"title": "Deep: the chapter", "cat": "Deep", "order": 0, "links": ["deep_tiers", "hpns", "rebreather", "hard_suit", "deep_cold", "vent_helium", "finds_wrecks", "cave_diving", "cave_places", "town_haldane", "gear_way_home", "prog_blueprints"], "body": """Below the shelf the rules change, and the things worth finding are down there.

[ul]
[url=deep_tiers]Three tiers of depth[/url]
[url=hpns]Helium tremor[/url]
[url=rebreather]Rebreather[/url]
[url=hard_suit]Hard suit[/url]
[url=deep_cold]Cold at depth[/url]
[url=vent_helium]Helium from vents[/url]
[/ul]

Exploring:
[ul]
[url=finds_wrecks]Wrecks and finds[/url]
[url=cave_diving]Diving in caves[/url] and [url=cave_places]the caves[/url]
[url=town_haldane]Haldane[/url], the drowned town
[url=cave_air]Trapped air[/url]
[url=gear_way_home]Finding your way home[/url]
[url=prog_blueprints]Blueprints and the journal[/url]
[/ul]"""}
	o["ch_submarines"] = {"title": "Submarines: the chapter", "cat": "Submarines", "order": 0, "links": ["sub_float", "sub_build", "sub_dock", "dev_helm", "dev_sub_keel"], "body": """Build in the drydock, float, trim and blow.

[ul]
[url=sub_float]Float, trim and blow[/url]
[url=sub_build]Building a boat[/url]
[url=sub_dock]Docking[/url]
[/ul]"""}
	o["ch_logic"] = {"title": "Logic: the chapter", "cat": "Logic", "order": 0, "links": ["logic_rules", "logic_chip_language", "logic_examples", "dev_logic_chip", "program_words"], "body": """Sensors, rules, programs.

[ul]
[url=logic_rules]Logic rules[/url]
[url=logic_chip_language]The chip language[/url]
[url=logic_examples]Logic examples[/url]
[url=program_words]Program words[/url], the complete list
[/ul]"""}
	o["ch_sea_life"] = {"title": "Sea life: the chapter", "cat": "Sea life", "order": 0, "links": ["sea_fish", "sea_hunters", "sea_schools", "sea_caves", "sea_deep_floor"], "body": """What is edible, what is harmless and what is not.

[ul]
[url=sea_fish]Fish[/url], [url=sea_schools]schools[/url], [url=sea_crabs]crabs[/url], [url=sea_jellies]jellies[/url]
[url=sea_caves]Life in the caves[/url], [url=sea_cave_eel]the crevice eel[/url], [url=sea_warm_life]warm water life[/url]
[url=sea_haldane_life]What lives in Haldane[/url], [url=sea_deep_floor]the deep floor[/url]
[url=sea_sitter]Lantern sitter[/url], [url=sea_drover]drover[/url]
[url=sea_hunters]Living with hunters[/url]: [url=sea_courser]courser[/url], [url=sea_harker]harker[/url], [url=sea_tenant]the tenant[/url]
[/ul]"""}
	o["ch_emergencies"] = {"title": "Emergencies: the chapter", "cat": "Emergencies", "order": 0, "links": ["em_flooding", "em_no_air", "em_co2", "em_hydrogen", "em_power", "em_bends"], "body": """The first line of each tells you what to do.

[ul]
[url=em_flooding]Flooding[/url]
[url=em_no_air]Out of air[/url]
[url=em_co2]CO2 rising[/url]
[url=em_hydrogen]Hydrogen in the room[/url]
[url=em_power]Power failure[/url]
[url=em_reactor]Reactor trouble[/url]
[url=em_bends]Bends[/url]
[url=em_convulsion]Oxygen convulsion[/url]
[url=em_narcosis]Narcosis[/url]
[url=em_moon_pool_lost]Moon pool lost[/url]
[url=em_sub_trouble]Submarine trouble[/url]
[/ul]"""}
	return o
