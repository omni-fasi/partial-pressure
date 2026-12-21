extends RefCounted
## Water and heat: drinking water, keeping dry, keeping warm.
static func data() -> Dictionary:
	var o := {}
	o["water_supply"] = {"title": "Drinking water", "cat": "Water and heat", "order": 10, "links": ["dev_desalinator", "dev_tank_water", "dev_water_tap", "power_budget"], "body": """You need water as much as air, just slower. Seawater does not count.

You lose about 1.8 points of water a minute resting (out of 100), more when you work. A tap sip is worth 40 points. Under 20 you are thirsty and stop healing. At zero you take damage.

[b]Chain.[/b] A [url=dev_desalinator]desalinator[/url] makes 3.6 L a minute from sea water into a water pipe. A [url=dev_tank_water]water tank[/url] on the same pipe stores it. A [url=dev_water_tap]tap[/url] on the wall lets you drink or fill a bottle.

[b]Cost.[/b] A desalinator draws 650 W while it runs. It stops when the tanks are full. At depth the sea does part of the work: the saving is 1/6 of a percent per 10 kPa of difference between the sea and the room, up to 75%. A one-atmosphere room at 300 m uses half the power."""}
	o["heat"] = {"title": "Heat and cold", "cat": "Water and heat", "order": 20, "links": ["dev_heater", "dev_chiller", "deep_cold", "dev_algae_tank", "gas_he"], "body": """The sea is cold, and it takes your heat for nothing. Below 20 m the water falls from 20 C to 3 C.

[table=2]
[cell][b]Depth[/b]   [/cell][cell][b]Water[/b][/cell]
[cell]0 to 20 m   [/cell][cell]20 C[/cell]
[cell]60 m   [/cell][cell]16 C[/cell]
[cell]100 m   [/cell][cell]13 C[/cell]
[cell]200 m   [/cell][cell]8.5 C[/cell]
[cell]330 m   [/cell][cell]5.4 C[/cell]
[cell]500 m and deeper   [/cell][cell]4 C to 3 C[/cell]
[/table]

[b]You.[/b] The core holds 37 C. Hypothermia starts at 33 C. In the plain suit, resting:
[table=2]
[cell][b]Water[/b]   [/cell][cell][b]Time to 33 C[/b][/cell]
[cell]20 C   [/cell][cell]never: you settle near 34 C and shiver[/cell]
[cell]16 C   [/cell][cell]37 min[/cell]
[cell]10 C   [/cell][cell]16 min[/cell]
[cell]3 C   [/cell][cell]10 min[/cell]
[/table]
Swimming makes heat, so you last longer: 31 minutes at 10 C. The heated suit keeps 90% of your heat in and takes the sea out of the question. Helium breathed in cold water takes 2.2 times as much heat, and in a dry helium room up to 4 times.

[b]Rooms.[/b] Every outside face loses heat to the sea: steel 0.5 W per m2 per degree, windows 0.9, a moon pool 1.5. A two-cell room has 62 m2 of skin: 31 W per degree. At 20 C in 10 C water that is 310 W. You give off 140 W resting. A machine's waste heat counts too.
[ul]
Resistance [url=dev_heater]heater[/url]: 1 W of heat for 1 W.
[url=dev_chiller]Heat pump[/url]: 2 to 4 W of heat for each watt.
Smelter, fabricator and reactor: heat you did not ask for.
[/ul]

Rooms go cold slowly: a two-cell room has a time constant of about three quarters of an hour. Too hot (over 38 C) is as bad. The monitor warns at under 5 C and over 38 C.

Algae stop working under 6 C and over 40 C."""}
	o["dev_bilge_pump"] = {"title": "Bilge pump", "cat": "Water and heat", "order": 100, "device": "bilge_pump", "links": ["fd_first_room", "em_flooding", "power_budget", "dev_airlock_panel"], "body": """Throws floor water overboard. Slower and hungrier the deeper you are.

It runs by itself when there is water above its foot: more than 30 litres. It does not start in a dry room and idles at 8 W. At full speed it clears 90 L a second; a flooded four-cell room (62 m3) takes 12 minutes.

[b]Back pressure.[/b] What counts is how much harder the sea pushes than the room. A room at ambient pressure sees no difference and the pump runs full speed. A one-atmosphere room at 40 m has 400 kPa against it: speed falls by 40% and the draw rises by 50%, to 750 W.

[b]It lifts water, not gas.[/b] When a flooded sealed room drains, the gas space grows. With nothing to fill it the pressure falls to almost nothing. Feed the room with a vent.

[b]Status.[/b] "Floor is dry". "Water is below the pump". "Water comes in as fast as it goes out": there is a leak. "Low power".

It works when the room is flooded: it is made for this. Put it low. It is priority 0, life support."""}
	o["dev_desalinator"] = {"title": "Desalinator", "cat": "Water and heat", "order": 101, "device": "desalinator", "links": ["water_supply", "dev_tank_water", "dev_water_tap"], "body": """Seawater in, drinking water out. 3.6 L a minute for 650 W.

Deep water does part of the pushing, so it gets cheaper with depth. In a room well above the sea's pressure it saves up to three quarters.

Needs a water pipe to a tank. Without one: "No water tank on the pipe". When the tanks are full it idles: "Full tanks".

Readouts: litres a minute, water in the pipe, tank fill, and how much of the work the pressure is doing."""}
	o["dev_tank_water"] = {"title": "Water tank", "cat": "Water and heat", "order": 102, "device": "tank_water", "links": ["dev_desalinator", "dev_water_tap", "dev_reactor"], "body": """Fifteen hundred litres.

It joins the water pipe's volume and stores water. 
If it is holed it spills onto the floor: "Burst. Weld it." Status "No pipe", "Empty", "Full". Readouts: fill in percent and litres in the whole pipework.

A reactor boils its coolant from the same pipe. Do not drink it dry."""}
	o["dev_water_tap"] = {"title": "Water tap", "cat": "Water and heat", "order": 103, "device": "water_tap", "links": ["water_supply", "dev_tank_water"], "body": """Drink, or fill a bottle.

{key:interact} takes a sip of half a litre and adds 40 points of water. {key:alt_interact} fills a bottle to carry. It says "Not thirsty" over 98 points.

Status: "No water in the pipe"."""}
	o["dev_heater"] = {"title": "Heater", "cat": "Water and heat", "order": 104, "device": "heater", "links": ["heat", "dev_chiller", "power_budget"], "body": """Holds the room at a set temperature. 1200 W of resistance heat.

It eases off over the last degree, so the draw follows what the room really loses. Target 5 to 35 C.

It sparks. It will light a room of hydrogen.

[b]Status.[/b] "Warm enough" when the room is at the target. "Low power".

Heat pumps are cheaper to run: see [url=dev_chiller]heat pump[/url]."""}
	o["dev_chiller"] = {"title": "Heat pump", "cat": "Water and heat", "order": 105, "device": "chiller", "links": ["heat", "dev_heater", "power_budget"], "body": """Moves heat into the sea, or back out of it. 800 W of electricity for 1.6 to 4 times that in heat.

The wider the gap to the sea, the fewer W it moves per watt: 4 up to a 22 K difference, 1.6 at 55 K. Cooling gets one less, because the motor heat stays in the room.

[b]Modes.[/b] Auto, Heat, Cool. In auto it does nothing within 0.75 K of the target. Target 5 to 35 C.

Use it for a room with a smelter or a reactor, or to keep a big base warm for less than a resistance heater costs.

[b]Status.[/b] "At temperature". "Low power". The window shows the heat moved per watt."""}
	return o
