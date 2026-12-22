extends RefCounted
## Deep: what changes below the shelf, and the gear that gets you through it.
static func data() -> Dictionary:
	var o := {}
	o["deep_tiers"] = {"title": "Three tiers of depth", "cat": "Deep", "order": 10, "links": ["trimix", "heliox", "hull_ratings", "hard_suit", "rebreather", "dev_thermo_vent", "dev_vent_collector"], "body": """Each tier brings a new problem and a new answer. The rules do not just get harder, they change.

[table=4]
[cell][b]Tier[/b]   [/cell][cell][b]Depth[/b]   [/cell][cell][b]New problem[/b]   [/cell][cell][b]New answer[/b][/cell]
[cell]Shelf   [/cell][cell]15 to 60 m   [/cell][cell]Air, CO2, slack tide   [/cell][cell]Turbine, battery, electrolyser, lime scrubber, moon pool[/cell]
[cell]Slope and vents   [/cell][cell]60 to 330 m   [/cell][cell]Crush, narcosis, cold, dark   [/cell][cell]Titanium, trimix, heated suit, rebreather, submarine, vent power, helium[/cell]
[cell]Wall and trench   [/cell][cell]330 to 960 m   [/cell][cell]Helium tremor, crushing load, things that hunt   [/cell][cell]Composite, heliox, hard suit, reactor, big submarine[/cell]
[/table]

[b]At 60 m.[/b] Air is poison and steel is at its limit. Mix trimix, build with titanium, or go ambient. Ilmenite, the ore for titanium, starts here on the slope.
[b]At 120 m.[/b] There is almost no light. Everything you build needs power from somewhere other than the sun.
[b]At 150 m.[/b] Helium starts to shake you. Keep 7% nitrogen in the mix.
[b]At 260 m.[/b] Titanium plate is at its limit at one atmosphere. Use an ambient base or composite.
[b]At 330 m.[/b] The trench wall begins. Composite, heliox and the things that hunt.
[b]At 600 m.[/b] The hard suit crushes. Only a submarine or a base goes deeper.
[b]At 900 m.[/b] Station KESTREL. Whatever it is you came to find, it has been quiet for a long time.

[b]Pressure at each depth.[/b]
[table=3]
[cell][b]Depth[/b]   [/cell][cell][b]Pressure[/b]   [/cell][cell][b]Water[/b][/cell]
[cell]100 m   [/cell][cell]1107 kPa, 11 atm   [/cell][cell]13 C[/cell]
[cell]330 m   [/cell][cell]3420 kPa, 34 atm   [/cell][cell]5 C[/cell]
[cell]600 m   [/cell][cell]6134 kPa, 61 atm   [/cell][cell]4 C[/cell]
[cell]960 m   [/cell][cell]9754 kPa, 96 atm   [/cell][cell]3 C[/cell]
[/table]

Gas bought at depth is gas bought at pressure. Every breath at 330 m costs 34 breaths worth of surface gas, so the tank empties 34 times faster. A rebreather fixes that."""}
	o["hpns"] = {"title": "Helium tremor", "cat": "Deep", "order": 20, "links": ["heliox", "trimix", "gas_he", "narcosis"], "body": """Below 150 m a mix with a lot of helium shakes you. The nervous system does not like being squeezed.

[b]What it is.[/b] Above 1600 kPa total pressure (149 m), when helium is more than a third of what you breathe, you start to tremble. It grows with depth and with how fast you got there, and shows on the screen. Past 0.9 you take damage.

[b]What helps.[/b]
[ul]
Seven percent nitrogen in the mix softens it by 80%. That is the trimix rule at 150 m and deeper.
Going down slowly. Your body adapts with a half-time of two and a half minutes. Faster than that and it is worse.
Hydrogen helps too, and burns. Do not.
[/ul]

[b]What does not help.[/b] A hard suit does: you are at 1 atm inside. It is the only clean fix.

[b]Cost.[/b] The nitrogen you add is narcotic. At 600 m, 7% is 430 kPa. See [url=narcosis]narcosis[/url]. There is no right answer below 400 m, only a least bad one: the game gives you a hard suit for that reason.

The suit warns at 25%: "Helium tremor. Rest, or add a little nitrogen"."""}
	o["rebreather"] = {"title": "Rebreather", "cat": "Deep", "order": 30, "links": ["cylinders", "trimix", "dev_chem_bench", "gas_o2", "fd_gas_clock"], "body": """Recycles your breath through soda lime. Depth stops costing gas.

An open-circuit regulator throws every breath into the sea at ambient pressure, so at 30 m it uses four times as much as at the surface. A rebreather scrubs the CO2 out of your breath, tops up the oxygen you burned, and keeps the rest of the gas going round. At any depth you use only the 0.7 mol a minute you burn.

[b]Fitting.[/b] The breather slot. It takes one soda lime cartridge (90 mol of CO2). It is made at the fabricator, with a cartridge in it.

[b]Two cylinders (closed circuit).[/b] Put an oxygen cylinder (80% or more oxygen) in one slot and a diluent in the other: air or trimix. The loop holds a constant oxygen level, 70 kPa, at any depth. The diluent is only drawn on when you go down to fill your lungs. This is the right way to dive trimix.

[b]One cylinder (semi-closed).[/b] A single mixed bottle stretches a long way but the oxygen in it is all you have, and the loop's oxygen level follows the bottle.

[b]Limits.[/b]
[ul]
When the lime is spent the CO2 builds up in the loop. The suit warns: "CO2 high". Swap in a fresh cartridge. Do not wait.
An empty oxygen bottle is a blackout. Watch both.
A rebreather does not change decompression. The tissues still load.
[/ul]

[b]Gas minutes.[/b] The HUD gives the time left for oxygen or for lime, whichever ends first."""}
	o["hard_suit"] = {"title": "Hard suit", "cat": "Deep", "order": 40, "links": ["bends", "hpns", "deep_cold", "deep_tiers", "dev_fabricator_mk2"], "body": """One atmosphere, walking. To 600 m.

A rigid armoured suit that keeps you at 101 kPa whatever the sea does. Nitrogen is harmless in it and so is helium. You do not get the bends, because your body is never under pressure. An air cylinder lasts like it does at the surface.

[b]Costs.[/b]
[ul]
You move at 62% of normal speed.
It is rated to 600 m. Past that you take crush damage, 4 health a second and rising.
It is warm: it keeps 94% of your heat in.
It needs a precision fabricator, and composite, titanium, rated electronics and sapphire glass.
[/ul]

[b]Taking it off.[/b] Your tissues never load inside it, so you can step out into a one-atmosphere room at once. If you took the suit off in the sea, you are at the sea's pressure and everything above applies again.

It is the answer to the trench for anything that is not a long stay. It is not an answer to the question of what lives there."""}
	o["deep_cold"] = {"title": "Cold at depth", "cat": "Deep", "order": 50, "links": ["heat", "gas_he", "heliox", "dev_heater", "dev_chiller"], "body": """Under 60 m the water is under 16 C, and under 330 m it is under 6.

The plain suit gives up its heat in minutes. See [url=heat]heat and cold[/url] for the numbers. The heated suit keeps 90% in. You need it on the slope.

[b]Helium makes it worse.[/b] Helium carries heat away: 2.2 times as fast in water, up to 4 times in a dry room full of it. A helium room at 20 C feels like water. Heat it to 28 C.

[b]Shivering.[/b] Under 36 C the core shivers, which makes more heat and shakes your hands. Under 33 you take damage.

[b]Rooms.[/b] A deep base's biggest bill is heating. Windows and moon pools lose three times as much as steel plate. Put a heat pump on it. See [url=dev_chiller]heat pump[/url]."""}
	o["vent_helium"] = {"title": "Helium from vents", "cat": "Deep", "order": 60, "links": ["dev_vent_collector", "dev_gas_filter", "gas_he", "dev_thermo_vent", "dev_tank_gas_large"], "body": """Helium is not made. It is found, and only at vents.

[b]Plan.[/b]
[ol type=1]
Find a vent with the scanner or the sonar. They are on the slope and the plains.
Put a [url=dev_vent_collector]vent gas collector[/url] on it and a [url=dev_thermo_vent]vent generator[/url] next to it. The vent is worth it twice.
Pipe the collector's gas to a [url=dev_gas_filter]gas filter[/url] set to He. Helium out of the filtered port into a large gas tank. Everything else out of the other: through a hydrogen filter to burn, and a sea vent for the CO2.
Pump the helium to 100 bar and keep it outside.
[/ol]

[b]Rate.[/b] A whole vent gives 10 mol a second of gas. A quarter is helium: 2.5 mol a second, 150 mol a minute. A 12 m3 tank at 100 bar holds about 50000 mol of helium: five and a half hours at that rate. Sleep skips the wait.

[b]Warnings.[/b] The gas is 45% CO2 and 16% hydrogen. Never in a room. A vent can belch: "a vent grumbles before it vents". Rooms with an open floor near a vent can get a plume of CO2."""}
	return o
