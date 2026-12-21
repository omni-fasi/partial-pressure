extends RefCounted
## Breathing: what partial pressure is, what each gas does to you, and how to make a mix.
static func data() -> Dictionary:
	var o := {}
	o["partial_pressure"] = {"title": "Partial pressure", "cat": "Breathing", "order": 10, "links": ["co2_first", "narcosis", "oxygen_toxicity", "one_atm_vs_ambient", "gas_o2", "dev_wall_monitor"], "body": """Your body reacts to partial pressure, not to percentages. The partial pressure of a gas is its share of the mix times the total pressure.

[b]ppX = fraction of X times total pressure.[/b]

Air is 21% oxygen. At the surface the total is 101 kPa, so oxygen is 21 kPa. At 30 m the total is 403 kPa and the same air holds 85 kPa of oxygen. Nothing about the air changed. You are just breathing four times as much of it per lungful.

[b]Sea pressure.[/b] 101.3 kPa plus 10.06 kPa for every metre. A little over one atmosphere per 10 m.

[table=4]
[cell][b]Depth[/b]   [/cell][cell][b]Total[/b]   [/cell][cell][b]ppO2 in air[/b]   [/cell][cell][b]ppN2 in air[/b][/cell]
[cell]0 m   [/cell][cell]101 kPa   [/cell][cell]21   [/cell][cell]80[/cell]
[cell]10 m   [/cell][cell]202 kPa   [/cell][cell]42   [/cell][cell]159[/cell]
[cell]20 m   [/cell][cell]302 kPa   [/cell][cell]64   [/cell][cell]239[/cell]
[cell]30 m   [/cell][cell]403 kPa   [/cell][cell]85   [/cell][cell]318[/cell]
[cell]40 m   [/cell][cell]504 kPa   [/cell][cell]106   [/cell][cell]398[/cell]
[cell]60 m   [/cell][cell]705 kPa   [/cell][cell]148   [/cell][cell]557[/cell]
[cell]100 m   [/cell][cell]1107 kPa   [/cell][cell]232   [/cell][cell]875[/cell]
[/table]

[b]What matters, in kPa.[/b]
[table=3]
[cell][b]Gas[/b]   [/cell][cell][b]Number[/b]   [/cell][cell][b]What happens[/b][/cell]
[cell]Oxygen   [/cell][cell]under 10   [/cell][cell]Death.[/cell]
[cell]   [/cell][cell]12   [/cell][cell]You grey out.[/cell]
[cell]   [/cell][cell]16   [/cell][cell]Impaired. The monitor calls it thin.[/cell]
[cell]   [/cell][cell]21   [/cell][cell]Normal.[/cell]
[cell]   [/cell][cell]over 50   [/cell][cell]Lungs burn, slowly. Days, not minutes.[/cell]
[cell]   [/cell][cell]over 140   [/cell][cell]Convulsions. See [url=oxygen_toxicity]oxygen toxicity[/url].[/cell]
[cell]CO2   [/cell][cell]0.5   [/cell][cell]Stale.[/cell]
[cell]   [/cell][cell]1   [/cell][cell]Headache.[/cell]
[cell]   [/cell][cell]2   [/cell][cell]Fast breathing, blurred sight.[/cell]
[cell]   [/cell][cell]4   [/cell][cell]Collapse risk.[/cell]
[cell]   [/cell][cell]8   [/cell][cell]Unconscious.[/cell]
[cell]Nitrogen   [/cell][cell]240   [/cell][cell]Noticeable.[/cell]
[cell]   [/cell][cell]320   [/cell][cell]Mistakes.[/cell]
[cell]   [/cell][cell]470   [/cell][cell]Impaired.[/cell]
[cell]   [/cell][cell]630   [/cell][cell]Stupor.[/cell]
[/table]

The air monitor shows all of these as kPa. That is why."""}
	o["co2_first"] = {"title": "CO2 first", "cat": "Breathing", "order": 20, "links": ["room_air", "dev_scrubber_lime", "dev_algae_tank", "dev_alarm", "em_co2"], "body": """Carbon dioxide will hurt you long before the oxygen runs out. Scrub first, make oxygen second.

For every mole of oxygen you burn you breathe out 0.85 mol of CO2. A resting person uses 0.67 mol of oxygen a minute and makes 0.57 mol of CO2. Swimming or working, three times that.

In a sealed room of four cells (62.5 m3), one person resting:
[table=3]
[cell][b]CO2 reaches[/b]   [/cell][cell][b]After[/b]   [/cell][cell][b]Meanwhile oxygen is at[/b][/cell]
[cell]0.5 kPa, stale   [/cell][cell]23 minutes   [/cell][cell]20.7 kPa[/cell]
[cell]1 kPa, headache   [/cell][cell]46 minutes   [/cell][cell]20.1 kPa[/cell]
[cell]2 kPa, blurred   [/cell][cell]91 minutes   [/cell][cell]19.0 kPa[/cell]
[cell]4 kPa, collapse   [/cell][cell]3 hours   [/cell][cell]16.6 kPa[/cell]
[/table]

Oxygen would take 3.4 hours to reach 16 kPa. CO2 gives you a headache after 46 minutes. Work hard and it is a third of that. Two people, half.

[b]What to do.[/b]
[ul]
Put a [url=dev_scrubber_lime]lime scrubber[/url] in every room people stay in. A fresh cartridge takes 90 mol: about 2.6 hours of one resting person, 53 minutes of one working.
Put a [url=dev_wall_monitor]monitor[/url] and an [url=dev_alarm]alarm[/url] next to it. The alarm goes off at 1 kPa by default.
Later: an [url=dev_algae_tank]algae tank[/url] for a little, an [url=dev_scrubber_amine]amine scrubber[/url] for a lot.
[/ul]

Opening a door to a bigger room dilutes CO2, but does not remove it. Smelters and breathing in the room put it back."""}
	o["room_air"] = {"title": "How long a room lasts", "cat": "Breathing", "order": 30, "links": ["co2_first", "dev_scrubber_lime", "dev_electrolyzer", "partial_pressure"], "body": """How long a sealed room stays breathable for one resting person, and what it takes to keep it that way.

Pressure rise per mole in a room of volume V at 15 C is 2.4 / V kPa. A cell is 15.6 m3.

[table=4]
[cell][b]Cells[/b]   [/cell][cell][b]Volume[/b]   [/cell][cell][b]CO2 stale (0.5 kPa)[/b]   [/cell][cell][b]CO2 headache (1 kPa)[/b][/cell]
[cell]1   [/cell][cell]15.6 m3   [/cell][cell]6 min   [/cell][cell]11 min[/cell]
[cell]2   [/cell][cell]31 m3   [/cell][cell]11 min   [/cell][cell]23 min[/cell]
[cell]4   [/cell][cell]62.5 m3   [/cell][cell]23 min   [/cell][cell]46 min[/cell]
[cell]8   [/cell][cell]125 m3   [/cell][cell]46 min   [/cell][cell]91 min[/cell]
[/table]

[b]Per person, per minute.[/b]
[table=3]
[cell][b]Activity[/b]   [/cell][cell][b]Oxygen used[/b]   [/cell][cell][b]CO2 made[/b][/cell]
[cell]Asleep   [/cell][cell]0.54 mol   [/cell][cell]0.46 mol[/cell]
[cell]Resting   [/cell][cell]0.67 mol   [/cell][cell]0.57 mol[/cell]
[cell]Working   [/cell][cell]2.0 mol   [/cell][cell]1.7 mol[/cell]
[/table]

[b]Making oxygen.[/b] An [url=dev_electrolyzer]electrolyser[/url] at 100% makes 6 mol a minute for 1400 W: enough for 9 resting people or 3 working. At 40%, the default, it makes 2.9 mol a minute for 560 W.

[b]Removing CO2.[/b] A cartridge in a lime scrubber holds 90 mol. An amine scrubber moves up to 7 mol a minute and never runs out.

[b]Heat.[/b] A person gives off 140 W resting. A room with no heater and no thermal mass gets warm."""}
	o["hydrogen"] = {"title": "Hydrogen", "cat": "Breathing", "order": 40, "links": ["gas_h2", "dev_electrolyzer", "dev_sea_vent", "dev_fuel_cell", "em_hydrogen"], "body": """Hydrogen burns between 4% and 75% of a room, if there is oxygen and something to light it. The electrolyser makes it by the kilogram.

An [url=dev_electrolyzer]electrolyser[/url] makes two moles of hydrogen for every one of oxygen. If its hydrogen outlet has no pipe on it, the gas goes straight into the room. The window says so in orange.

[b]What lights it.[/b] Anything electrical that sparks: the crank, the electrolyser, the fuel cell, heaters, the bottle station, the reactor. The chance rises with every minute it sits in the flammable range. Above 4% it is a bet you lose.

[b]What it does.[/b] The room burns what it can. A pressure wave bends every plate and breaks machines. The heat stays, so the room is survivable, if you were not in it. A burn at 5% bends plates and breaks machines. Richer mixes do worse.

[b]Warnings.[/b] 2% is a caution. 3.4% is danger. The monitor, alarm and console all say so, and your suit warns you.

[b]What to do.[/b]
[ul]
Pipe both outlets. Always.
Burn it usefully in a [url=dev_fuel_cell]fuel cell[/url]. Half of the electrolyser's energy comes back as power and drinking water.
Or dump it with a [url=dev_sea_vent]overboard vent[/url] on a wall facing the sea, when the pipe is above sea pressure.
Store it in a tank, outdoors.
[/ul]

Hydrogen is also narcotic and cools you faster. It is not breathable here. The bottle station marks any hydrogen mix "Do not breathe it"."""}
	o["narcosis"] = {"title": "Nitrogen narcosis", "cat": "Breathing", "order": 50, "links": ["trimix", "partial_pressure", "gas_n2", "em_narcosis"], "body": """Nitrogen above 240 kPa makes you stupid. Above 470 it makes you dangerous. Air gets there at 20 m and 49 m.

[table=3]
[cell][b]ppN2[/b]   [/cell][cell][b]On air at[/b]   [/cell][cell][b]Effect[/b][/cell]
[cell]240 kPa   [/cell][cell]20 m   [/cell][cell]Noticeable. Colours go odd.[/cell]
[cell]320 kPa   [/cell][cell]30 m   [/cell][cell]Mistakes. The monitor calls a room this a caution.[/cell]
[cell]470 kPa   [/cell][cell]49 m   [/cell][cell]Impaired. Danger.[/cell]
[cell]630 kPa   [/cell][cell]69 m   [/cell][cell]Stupor.[/cell]
[/table]

Narcosis builds in about 20 seconds and clears in about 10 after you rise. CO2 makes it worse, by up to 30%.

It slows your swimming and shakes your sight. At the worst it blacks you out.

[b]Cure.[/b] Breathe something with less nitrogen. Replace it with helium: [url=trimix]trimix[/url]. A bottle's description says how far you can go with a clear head ("clear head to 49 m"). Helium has no narcosis at all.

[b]Rooms.[/b] An ambient-pressure base at 30 m on air is a narcotic room. Use less nitrogen and more helium in the supply, or live at one atmosphere."""}
	o["oxygen_toxicity"] = {"title": "Oxygen toxicity", "cat": "Breathing", "order": 60, "links": ["trimix", "partial_pressure", "gas_o2", "em_convulsion"], "body": """Oxygen above 140 kPa will convulse you. The deeper you go, the leaner the mix has to be.

A clock runs whenever you breathe more than 120 kPa of oxygen. When it reaches the end you convulse for 18 seconds. You cannot move and you lose about 25 health. Away from rich gas it winds back with a half-life of four minutes.

[table=4]
[cell][b]ppO2[/b]   [/cell][cell][b]Clock, resting[/b]   [/cell][cell][b]Clock, swimming[/b]   [/cell][cell][b]Air to[/b][/cell]
[cell]under 120   [/cell][cell]none   [/cell][cell]none   [/cell][cell]47 m[/cell]
[cell]140   [/cell][cell]50 min   [/cell][cell]30 min   [/cell][cell]56 m[/cell]
[cell]160   [/cell][cell]8 min   [/cell][cell]5 min   [/cell][cell]66 m[/cell]
[cell]200   [/cell][cell]2.8 min   [/cell][cell]1.7 min   [/cell][cell]85 m[/cell]
[cell]340   [/cell][cell]50 s   [/cell][cell]30 s   [/cell][cell]151 m[/cell]
[/table]

Hard work and CO2 make it run up to three times as fast. Do not sprint on a rich mix. The suit shows the time left: "Oxygen too rich. Convulsion in 4 min".

[b]Rules.[/b]
[ul]
Aim for 120 kPa at the bottom of any dive. 140 is the limit, not the target.
Pure oxygen is for 4 m and for ampoules.
A mix has a range. The bottle station tells you: "Good for 3 to 106 m".
[/ul]

[b]Lungs.[/b] Above 50 kPa lungs wear slowly: at 100 kPa it takes about six game days to hurt. At 55 kPa it takes over a month. Your suit says "Lungs sore" when it matters. Sleep in lean air."""}
	o["trimix"] = {"title": "Mixing trimix", "cat": "Breathing", "order": 70, "links": ["dev_gas_mixer", "dev_gas_filter", "dev_bottle_filler", "heliox", "narcosis", "oxygen_toxicity", "hpns", "gas_he"], "body": """Trimix is oxygen, helium and nitrogen. Choose the oxygen for toxicity and the nitrogen for narcosis. Helium fills the rest.

[b]Rules.[/b]
[ul]
Oxygen: 120 kPa at the bottom, never over 140.
Nitrogen: under 300 kPa for a clear head. Under 240 for good work.
Past 150 m (1600 kPa) keep at least 7% nitrogen. It stops the helium tremor.
Name: "Trimix 17/40" means 17% oxygen, 40% helium, the rest nitrogen.
[/ul]

[b]The table.[/b] Shares are what to feed the mixers: percent air, pure oxygen, pure helium.
[table=7]
[cell][b]Depth[/b]   [/cell][cell][b]Name[/b]   [/cell][cell][b]N2 %[/b]   [/cell][cell][b]Air[/b]   [/cell][cell][b]+O2[/b]   [/cell][cell][b]+He[/b]   [/cell][cell][b]Good from[/b][/cell]
[cell]45 m   [/cell][cell]Trimix 22/24   [/cell][cell]54   [/cell][cell]68   [/cell][cell]8   [/cell][cell]24   [/cell][cell]surface[/cell]
[cell]60 m   [/cell][cell]Trimix 17/40   [/cell][cell]43   [/cell][cell]54   [/cell][cell]6   [/cell][cell]40   [/cell][cell]surface[/cell]
[cell]90 m   [/cell][cell]Trimix 12/58   [/cell][cell]30   [/cell][cell]38   [/cell][cell]4   [/cell][cell]58   [/cell][cell]3 m[/cell]
[cell]120 m   [/cell][cell]Trimix 9/68   [/cell][cell]23   [/cell][cell]29   [/cell][cell]3   [/cell][cell]68   [/cell][cell]8 m[/cell]
[cell]150 m   [/cell][cell]Trimix 7/74   [/cell][cell]19   [/cell][cell]24   [/cell][cell]2   [/cell][cell]74   [/cell][cell]13 m[/cell]
[cell]200 m   [/cell][cell]Trimix 6/80   [/cell][cell]14   [/cell][cell]18   [/cell][cell]2   [/cell][cell]80   [/cell][cell]16 m[/cell]
[cell]250 m   [/cell][cell]Trimix 5/84   [/cell][cell]11   [/cell][cell]14   [/cell][cell]2   [/cell][cell]84   [/cell][cell]22 m[/cell]
[cell]330 m   [/cell][cell]Trimix 4/87   [/cell][cell]9   [/cell][cell]11   [/cell][cell]2   [/cell][cell]87   [/cell][cell]30 m[/cell]
[/table]
The shares are rounded. The oxygen at the bottom is within 10 kPa of 120.

The three share columns add up to 100. A mix is clear-headed about 5 m below the depth in its row. Mixes shallower than "good from" are too thin to breathe. Carry a travel mix in the other cylinder and change with {key:suit_gas}.

[b]Making it.[/b] A [url=dev_gas_mixer]gas mixer[/url] blends two pipes at a ratio. You have three gases, so use two mixers.
[ul]
Mixer one: oxygen and helium. Share of A = O2 share / (O2 + He).
Mixer two: air as A, the output of mixer one as B. Share of A = the air share in the table.
[/ul]
Example for 60 m: mixer one at 13% (6 of 46), mixer two at 54%. The mixer moves nothing if its inlets cannot give the ratio, so fill the two pipes first.

[b]Where the pieces come from.[/b] Air from a [url=dev_snorkel_buoy]surface buoy[/url]. Oxygen from an [url=dev_electrolyzer]electrolyser[/url]. Helium from a [url=dev_vent_collector]vent collector[/url] through a [url=dev_gas_filter]gas filter[/url].

[b]Then.[/b] Run the mix pipe into a [url=dev_bottle_filler]bottle station[/url] and fill. Read what the station says before you dive."""}
	o["heliox"] = {"title": "Heliox", "cat": "Breathing", "order": 80, "links": ["trimix", "hpns", "gas_he", "deep_cold", "rebreather"], "body": """Heliox is oxygen and helium and no nitrogen. Use it when nitrogen stops being an option. Expect tremor, cold and no air for the first metres.

Oxygen at 120 kPa at the bottom:
[table=4]
[cell][b]Depth[/b]   [/cell][cell][b]Oxygen %[/b]   [/cell][cell][b]Good from[/b]   [/cell][cell][b]Good to[/b][/cell]
[cell]330 m   [/cell][cell]3.5   [/cell][cell]35 m   [/cell][cell]387 m[/cell]
[cell]450 m   [/cell][cell]2.6   [/cell][cell]51 m   [/cell][cell]527 m[/cell]
[cell]600 m   [/cell][cell]2.0   [/cell][cell]71 m   [/cell][cell]702 m[/cell]
[cell]800 m   [/cell][cell]1.5   [/cell][cell]98 m   [/cell][cell]935 m[/cell]
[cell]960 m   [/cell][cell]1.2   [/cell][cell]119 m   [/cell][cell]1122 m[/cell]
[/table]

You cannot breathe it above "good from". You need a travel gas, a second cylinder or a rebreather with a separate oxygen bottle.

[b]Costs.[/b]
[ul]
Helium carries heat away. In water you lose about 2.2 times as much as on air, in a dry room up to 4 times. Wear a heated suit.
Over 1600 kPa total, helium shakes you. Nitrogen at 7% or more of the mix cuts the shake by 80%. At 600 m that is 430 kPa of nitrogen, which is narcotic. There is no perfect answer.
[/ul]

The hard suit stops at 600 m. Below that, use a submarine. See [url=hard_suit]the hard suit[/url]."""}
	o["cylinders"] = {"title": "Cylinders and bottle stations", "cat": "Breathing", "order": 90, "links": ["dev_bottle_filler", "fd_gas_clock", "rebreather", "trimix"], "body": """A cylinder is an item with a mix inside it. Two sizes: 12 L and a 24 L twin set. Both fill to 230 bar.

A 12 L at 230 bar holds about 2700 litres of surface gas. A twin set, 5400. See [url=fd_gas_clock]your gas clock[/url] for how long that lasts.

The regulator needs a little more pressure than the water outside. A cylinder that falls to ambient pressure plus 1 kPa is empty at that depth, even if it still holds gas. It works again higher up.

You wear two cylinders, Bottle A and Bottle B, and swap with {key:suit_gas}. The suit names what is in each: Air, Nitrox 32, Trimix 18/45, Heliox 10, Oxygen. A mix with more than 1% CO2 shows as Foul.

[b]Filling.[/b] A [url=dev_bottle_filler]bottle station[/url] fills a cylinder from a gas pipe. It takes whatever is in the pipe. It tells you the depth range of the pipe gas and of the cylinder. It marks a mix with hydrogen or more than 1% CO2 "Do not breathe it".

Mixed gas in a cylinder stays mixed. If you top up a half-empty trimix cylinder with air you have made a different gas, and the station tells you the new depth range after. Check it.

[b]Ampoule.[/b] An oxygen ampoule is 40 breaths for when everything else is gone. It is not a plan."""}
	o["gas_sources"] = {"title": "Where gas comes from", "cat": "Breathing", "order": 100, "links": ["dev_snorkel_buoy", "dev_electrolyzer", "dev_vent_collector", "dev_gas_filter", "gas_o2", "gas_n2", "gas_he"], "body": """Five gases. Three are easy.

[table=3]
[cell][b]Gas[/b]   [/cell][cell][b]Source[/b]   [/cell][cell][b]Notes[/b][/cell]
[cell]Oxygen   [/cell][cell][url=dev_electrolyzer]Electrolyser[/url]   [/cell][cell]From sea water, with electricity. Makes hydrogen too.[/cell]
[cell]Nitrogen   [/cell][cell][url=dev_snorkel_buoy]Surface buoy[/url] and a [url=dev_gas_filter]filter[/url]   [/cell][cell]Air, with the oxygen taken out.[/cell]
[cell]Air   [/cell][cell][url=dev_snorkel_buoy]Surface buoy[/url]   [/cell][cell]To 45 m, in calm weather.[/cell]
[cell]CO2   [/cell][cell][url=dev_scrubber_amine]Amine scrubber[/url], [url=dev_vent_collector]vents[/url]   [/cell][cell]A waste. Dump it with an overboard vent.[/cell]
[cell]Helium   [/cell][cell][url=dev_vent_collector]Vent gas collector[/url]   [/cell][cell]25% of what a vent gives. Filter it out.[/cell]
[cell]Hydrogen   [/cell][cell][url=dev_electrolyzer]Electrolyser[/url], [url=dev_vent_collector]vents[/url]   [/cell][cell]Fuel for a [url=dev_fuel_cell]fuel cell[/url].[/cell]
[/table]

A vent collector's gas is 45% CO2, 25% helium, 16% hydrogen and 14% nitrogen. Take the helium out with a gas filter set to He. What is left leaves by the other port: pass it through another filter for hydrogen, then dump the CO2 overboard."""}
	o["gas_o2"] = {"title": "Oxygen", "cat": "Breathing", "order": 110, "links": ["partial_pressure", "oxygen_toxicity", "dev_electrolyzer", "room_air"], "body": """Oxygen: 16 to 50 kPa for living, 120 kPa as a ceiling for diving, 140 kPa as a wall.

You use 0.67 mol a minute resting, 2 swimming. An electrolyser makes it from sea water at 14 kJ per mol.

Hydrogen needs 5% oxygen to burn. Below that it only sits there.

See [url=partial_pressure]partial pressure[/url] for the numbers and [url=oxygen_toxicity]oxygen toxicity[/url] for the limit."""}
	o["gas_n2"] = {"title": "Nitrogen", "cat": "Breathing", "order": 120, "links": ["narcosis", "bends", "gas_sources"], "body": """Nitrogen does nothing for you. It is narcotic above 240 kPa and it is what makes the bends.

It is 79% of air. Your body soaks it up at depth and gives it back slowly on the way up. See [url=bends]the bends[/url].

Pure nitrogen is useful as a filler gas for lean mixes. Take it out of air with a gas filter set to N2: the filtered port gives nitrogen, the rest port gives oxygen."""}
	o["gas_co2"] = {"title": "Carbon dioxide", "cat": "Breathing", "order": 130, "links": ["co2_first", "dev_scrubber_lime", "dev_scrubber_amine", "dev_algae_tank"], "body": """Carbon dioxide: the one that gets you first. Keep it under 0.5 kPa. At 1 you have a headache. At 4 you collapse.

You make 0.57 mol a minute resting and 1.7 working. Smelters make more. Vents and some volcanic seeps leak it into rooms with open floors.

See [url=co2_first]CO2 first[/url]."""}
	o["gas_he"] = {"title": "Helium", "cat": "Breathing", "order": 140, "links": ["trimix", "heliox", "hpns", "dev_vent_collector", "deep_cold"], "body": """Helium makes deep diving possible. It does not make you narcotic. It does make you cold and shaky.

It moves through your body 2.65 times as fast as nitrogen, so you absorb it quickly and shed it quickly. Decompression on heliox is shorter, but not short.

It only comes from vents. A vent collector gives about 25% helium by mole. Spend it carefully: a 12 L cylinder of trimix 7/74 holds about 2000 L of it.

See [url=trimix]trimix[/url] and [url=heliox]heliox[/url]."""}
	o["gas_h2"] = {"title": "Hydrogen gas", "cat": "Breathing", "order": 150, "links": ["hydrogen", "dev_electrolyzer", "dev_fuel_cell", "em_hydrogen"], "body": """Hydrogen: fuel, and an explosion waiting for a spark. Never leave it loose.

Flammable from 4% to 75% of the air in a room, with at least 5% oxygen. A burn bends plates and wrecks machines.

It is made by the electrolyser at twice the rate of oxygen. A fuel cell turns it back into power. See [url=hydrogen]hydrogen[/url]."""}
	return o
