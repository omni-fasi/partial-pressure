extends RefCounted
## Breathing: the machines that make, clean, move, mix and store gas.
static func data() -> Dictionary:
	var o := {}
	o["dev_electrolyzer"] = {"title": "Electrolyser", "cat": "Breathing", "order": 200, "device": "electrolyzer", "links": ["hydrogen", "room_air", "dev_fuel_cell", "dev_sea_vent", "gas_o2", "gas_h2", "power_budget"], "body": """Splits sea water into oxygen and twice as much hydrogen. Oxygen for you, hydrogen for the problem you will have later.

[b]Output.[/b] 0.1 mol of oxygen a second at 100%, for 1400 W. Slower is more efficient: at 40% it makes 0.048 mol a second for 560 W. One resting person needs 0.011. Set the rate to match.

[b]Pipes.[/b] Oxygen on the right, hydrogen on the left. A port without a pipe empties into the room. For oxygen that is fine. For hydrogen it is the beginning of a bad day. The window shows the outlet in orange. See [url=hydrogen]hydrogen[/url].

[b]Controls.[/b] Rate (0 to 100%). Stop when a pipe reaches (200 to 20000 kPa): it idles when a tank is full, drawing 8 W.

[b]Readouts.[/b] Oxygen and hydrogen made, "Enough for 2.5 people working", pipe pressures, hydrogen in the room.

[b]Status.[/b] "Hydrogen pipe is full". "Oxygen pipe is full". "Set to zero". "Low power". "Hydrogen is going into the room". "Needs a dry room"; "Under water".

A good pair: a tank for oxygen, a tank outdoors for hydrogen, a [url=dev_fuel_cell]fuel cell[/url] to burn what is in it."""}
	o["dev_scrubber_lime"] = {"title": "Lime scrubber", "cat": "Breathing", "order": 210, "device": "scrubber_lime", "links": ["co2_first", "dev_scrubber_amine", "dev_algae_tank", "dev_chem_bench", "dev_wall_monitor", "em_co2"], "body": """Pulls CO2 out of the room into a soda lime cartridge. Cartridges run out.

A fan pushes room air through the cartridge. One cartridge holds 90 mol of CO2. Spares wait in two slots behind it and swap in by themselves.

[b]How long.[/b] A resting person makes 0.57 mol a minute. One cartridge lasts them 2.6 hours. If they work, 53 minutes. Three people working: 18 minutes. It slows when the cartridge is under 12% and in cold air.

[b]Loading.[/b] Look at it and press {key:alt_interact} to load a cartridge from your pockets. The window shows the cartridge, the spares and how long they last.

[b]Making cartridges.[/b] Two pieces of coral lime baked at the [url=dev_chem_bench]chemistry bench[/url]. The spent one is chalk.

[b]Controls.[/b] Fan speed, 20% to 100%. A slower fan saves a little power. Readouts: cartridge left, spares, mol per minute, time left, CO2 in the room.

[b]Status.[/b] "Cartridge nearly spent". "Cartridge spent". "No cartridge".

Run it from a logic rule: on above 0.6 kPa, off below 0.25. See [url=logic_examples]examples[/url]."""}
	o["dev_scrubber_amine"] = {"title": "Amine scrubber", "cat": "Breathing", "order": 211, "device": "scrubber_amine", "links": ["co2_first", "dev_scrubber_lime", "gas_co2", "dev_sea_vent"], "body": """Regenerative. Boils captured CO2 into a pipe instead of a cartridge. Never spent, but hungry.

Up to 0.12 mol a second: 7 mol a minute, the CO2 of twelve resting people. It draws 900 W at full load and less when the air is clean.

[b]Pipe.[/b] The CO2 comes out on the right. Take it to a tank, or to an [url=dev_sea_vent]overboard vent[/url]. If the pipe is full it stops: set "Stop when the pipe reaches" and make sure there is somewhere for the gas to go.

[b]Controls.[/b] Scrub down to (0.05 to 1 kPa). Stop when the pipe reaches.

[b]Status.[/b] "Low power". "No pipe on the CO2 outlet". "CO2 pipe is full". "Holding. Air is clean enough". Readouts show the CO2 in the room, the rate, the pipe, and the total captured."""}
	o["dev_room_vent"] = {"title": "Active vent", "cat": "Breathing", "order": 220, "device": "room_vent", "links": ["fd_first_room", "moon_pools", "dev_gas_pump", "dev_passive_vent", "gas_sources"], "body": """Moves gas between a pipe and the room, up to the pressure you set.

[table=2]
[cell][b]Mode[/b]   [/cell][cell][b]What it does[/b][/cell]
[cell]Fill room   [/cell][cell]Blows gas from the pipe into the room until it reaches Fill up to.[/cell]
[cell]Empty room   [/cell][cell]Sucks the room into the pipe down to Empty down to, or until the pipe is full.[/cell]
[cell]Hold oxygen   [/cell][cell]Tops up gas from the pipe to keep the oxygen at the level you set, in kPa.[/cell]
[cell]Off   [/cell][cell]Does nothing.[/cell]
[/table]

180 W, a big slow fan. Hung in a flooded room it starts on Fill room, set a little above the pressure of the sea, which is what drives the water out.

[b]Status.[/b] "Holding pressure" when the room is at its target. "Ready. Mode is off". "No gas pipe". "Pipe is empty". "Pipe is full" and "At its set pressure" when emptying. "No oxygen in the pipe". "Gas is escaping into the sea": the room has a hole or a moon pool and you are paying for it. "Nothing moves".

Use it to drain a first room, to hold a moon pool, to top up oxygen and to bleed a room. It can spark: do not use it in a room with hydrogen in it.

Note: pressure is the total. In Hold oxygen mode you set only oxygen, so a pipe of pure oxygen is best."""}
	o["dev_passive_vent"] = {"title": "Passive vent", "cat": "Breathing", "order": 221, "device": "passive_vent", "links": ["dev_room_vent", "dev_gas_valve"], "body": """A hole with a grille. Pipe and room equalise. No power.

Gas flows from whichever is higher until they match. It cannot push uphill, so it will not fill a room beyond the pipe's pressure and it will not drain one below it. In a pipe it is a leak you chose.

Shutter closed means it does nothing.

[b]Status.[/b] "Pipe and room are even". "Waiting. The sea pushes harder than the pipe" when it is outside. "Shutter is closed". "Under water" when the room is flooded: then it can only blow out."""}
	o["dev_gas_pump"] = {"title": "Gas pump", "cat": "Breathing", "order": 222, "device": "gas_pump", "links": ["dev_gas_regulator", "dev_tank_gas", "dev_bottle_filler", "power_budget"], "body": """Compressor between two pipes. Pushes gas one way, uphill in pressure.

The steeper the climb, the more power each mole costs. It draws a base of 25 W and rises to 350 W at most.

[b]Controls.[/b] Outlet pressure (up to 20000 kPa), speed, and "Leave in the inlet": it stops when the inlet falls to that pressure, so a tank is never pumped dry.

[b]Pipe safety.[/b] Plain gas pipe bursts at 6000 kPa. Do not set the outlet above that unless you have high-pressure pipe (rated 30000 kPa).

Status: "Low power", "No pipe on the inlet", "No pipe on the outlet", "Holding outlet pressure", "Waiting for gas at the inlet". The Draw readout shows what it costs now."""}
	o["dev_gas_valve"] = {"title": "Valve", "cat": "Breathing", "order": 223, "device": "gas_valve", "links": ["dev_gas_regulator", "dev_passive_vent", "reading_networks"], "body": """Open or shut. That is all.

Use {key:interact} on it, or let a logic controller turn it. Flow follows pressure, high to low, through a 40 cm2 hole.

[b]Status.[/b] "Shut". "Pipe on one side only". "Same pipe on both sides". "Nothing flows. Both sides are even".

Put a valve on every branch you will want to work on, and between a gas store and the base."""}
	o["dev_gas_regulator"] = {"title": "Regulator", "cat": "Breathing", "order": 224, "device": "gas_regulator", "links": ["dev_gas_valve", "dev_tank_gas", "dev_gas_pump"], "body": """Lets gas through until the outlet reaches a set pressure. It never lets it come back.

Use it between a high-pressure tank and a low-pressure supply pipe. Set the outlet to the pressure you want in the pipe and everything downstream sees that, however full the tank is.

[b]Control.[/b] Outlet pressure, up to 20000 kPa. No power.

[b]Status.[/b] "Holding outlet pressure". "Inlet pressure is too low". "No pipe on the inlet"."""}
	o["dev_gas_mixer"] = {"title": "Gas mixer", "cat": "Breathing", "order": 225, "device": "gas_mixer", "links": ["trimix", "heliox", "dev_gas_filter", "dev_bottle_filler", "gas_sources"], "body": """Blends two gases by ratio. How trimix gets made.

Two inlets, A and B, and one outlet. The ratio is the share of A in moles, 0 to 100%. The ratio is exact or nothing moves: if one inlet is empty or too low it waits. A wrong breathing mix is worse than none.

[b]Control.[/b] Share of A (0.1% steps) and outlet pressure. 200 W.

[b]Three gases.[/b] Chain two mixers. See [url=trimix]trimix[/url] for the shares by depth.

[b]Always.[/b] Check the mix with the bottle station before you dive. It tells you the depth range.

[b]Status.[/b] "Low power", "No pipe on inlet A" or "B", "Inlet A is empty", "Outlet runs back to an inlet", "Holding outlet pressure". Readouts: A, B and outlet pressure, flow, and the gases in the outlet."""}
	o["dev_gas_filter"] = {"title": "Gas filter", "cat": "Breathing", "order": 226, "device": "gas_filter", "links": ["gas_sources", "dev_vent_collector", "trimix", "dev_gas_mixer"], "body": """Takes one gas out of a mixture. A membrane stack: the gas you choose leaves by the Filtered port, everything else by the Rest port.

[b]Control.[/b] Take out: O2, N2, CO2, He or H2. Stop when a pipe reaches.

[b]Uses.[/b]
[ul]
Helium out of a vent collector's gas. Set it to He.
Nitrogen out of air. Set it to N2. The rest is oxygen.
CO2 out of a room's air, into a pipe, before you throw it away.
[/ul]

500 W. It cannot take out what is not there: "No He in the mix". Other status: "Filtered pipe is full", "Rest pipe is full", "No pipe on the filtered outlet"."""}
	o["dev_tank_gas"] = {"title": "Gas tank", "cat": "Breathing", "order": 227, "device": "tank_gas", "links": ["dev_tank_gas_large", "dev_gas_regulator", "hydrogen", "reading_networks"], "body": """Two cubic metres. Rated to 200 bar (20000 kPa).

It adds its volume to the pipe it is on and does nothing else. Pressure times volume is what it holds: at 100 bar it holds about 200000 litres of surface gas. A 12 L cylinder holds 2700.

Over its rated pressure it warns: "Over its rated pressure". Past that it loses health, and at zero it bursts with a blast that hurts the room. A burst tank stays open until you weld it. Keep full tanks outdoors and the pump's outlet limit under 20000 kPa.

Status: "Empty", "No pipe". Readouts: pressure, moles, temperature, and the gases inside."""}
	o["dev_tank_gas_large"] = {"title": "Large gas tank", "cat": "Breathing", "order": 228, "device": "tank_gas_large", "links": ["dev_tank_gas", "hydrogen"], "body": """Twelve cubic metres, outdoors where a burst is only sad.

Six times the volume of the small tank and it stands on the seabed. This is where you keep hydrogen, bulk helium and the compressed air for ballast. The same pressure limits: 20000 kPa."""}
	o["dev_sea_vent"] = {"title": "Overboard vent", "cat": "Breathing", "order": 229, "device": "sea_vent", "links": ["hydrogen", "dev_scrubber_amine", "gas_co2"], "body": """Dumps a pipe into the sea when its pressure beats the water outside. Mount it on an outer wall.

A relief valve through the hull. Gas goes out when it can beat the sea. The sea never comes in.

[b]Control.[/b] Open or shut, and "Only above" (kPa): it holds until the pipe is over that.

[b]Uses.[/b] Throw away CO2 from an amine scrubber. Burn off hydrogen you cannot use. Vent a pipe that has gone bad. Set Only above to a safe margin over the sea so it does not eat your good gas.

[b]Status.[/b] "No sea behind this wall". "Waiting. The sea pushes harder than the pipe". "Waiting for pressure". "Nothing in the pipe". Bubbles are a signal to creatures."""}
	o["dev_snorkel_buoy"] = {"title": "Surface buoy", "cat": "Breathing", "order": 230, "device": "snorkel_buoy", "links": ["fd_first_room", "gas_sources", "em_no_air", "tides"], "body": """A float, a hose and a compressor. Real air, down to 45 m, when the weather allows.

The hose is 45 m long. Deeper than that it stops. 600 W for up to 18 mol of air a second, less into a high pressure: two cells of flooded room at 20 m are dry in about four minutes.

[b]Control.[/b] Pipe pressure (100 to 5000 kPa).

[b]Weather.[/b] In rough weather the surface is no use: "Rough surface", and in a storm "Storm. The float is under" and it stops. Storms are forecast minutes ahead. Fill a tank before.

[b]Readout.[/b] Hose length used, how much air is coming, and the surface state: Calm, Rough, Storm.

This is the cheapest source of nitrogen and the only one of air. Put it outside and pipe to the room."""}
	o["dev_vent_collector"] = {"title": "Vent gas collector", "cat": "Breathing", "order": 231, "device": "vent_collector", "links": ["gas_sources", "dev_gas_filter", "gas_he", "dev_thermo_vent", "hydrogen"], "body": """Traps gas from a vent: CO2, hydrogen and the helium you came for. Filter it.

It must be within 6 m of a vent. Up to 10 mol a second from a whole vent. The gas arrives at sea pressure, so shallow pipes fill themselves.

[b]What comes out.[/b] 45% CO2, 25% helium, 16% hydrogen, 14% nitrogen. No oxygen. Never breathe it.

[b]What to do.[/b] Pipe to a gas filter set to He. Keep the helium in a tank. Send the rest to another filter for hydrogen, and dump the CO2.

[b]Status.[/b] "Sharing the vent": two collectors split a vent. Readouts: gas caught, helium per minute, vent covered, total.

400 W."""}
	o["dev_bottle_filler"] = {"title": "Bottle station", "cat": "Breathing", "order": 232, "device": "bottle_filler", "links": ["cylinders", "trimix", "dev_gas_mixer", "gas_sources"], "body": """Fills your cylinder with whatever is in the pipe. Whatever is in the pipe.

[b]Using.[/b] Look at it and press {key:alt_interact}. It connects the emptiest cylinder you carry or wear and holds it by a hose 4.5 m long. Walk off and it lets go. Press again to disconnect.

[b]Controls.[/b] Mode: Fill, or Empty into the room. Fill to (up to 230 bar).

[b]What it tells you.[/b] The pipe's oxygen and what depth range the pipe gas is good for ("3 to 106 m, clear head to 96 m"). The cylinder's pressure and its own range. "Hydrogen in the mix. Do not breathe it". "CO2 in the mix". "No oxygen in the mix".

Read the range before you put it on your back. A range of 3 to 106 m means 3 m or more, because it is too thin to breathe above that.

700 W. It makes sparks: not in a hydrogen room. It stops at "Full. Disconnect the cylinder"."""}
	return o
