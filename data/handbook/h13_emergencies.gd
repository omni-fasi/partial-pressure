extends RefCounted
## Emergencies: first line says what to do. Read them before you need them.
static func data() -> Dictionary:
	var o := {}
	o["em_not_working"] = {"title": "Why is my machine not working", "cat": "Emergencies", "order": 5, "links": ["dev_console", "power_budget", "reading_networks", "circuits", "logic_rules"], "body": """Look at the machine. It says why, in one line, on its own window.

Every machine sets a status when it cannot work. It is the first thing to read. A status that sounds calm ("Warm enough", "Holding pressure", "Floor is dry", "Full") is not a fault: the machine has nothing to do.

[table=3]
[cell][b]It says[/b]   [/cell][cell][b]It means[/b]   [/cell][cell][b]Do this[/b][/cell]
[cell]No power cable   [/cell][cell]The power port has no cable   [/cell][cell]Run a cable.[/cell]
[cell]No power   [/cell][cell]The circuit has nothing to give   [/cell][cell]Look at the circuit on the console. [url=em_power]Power failure[/url].[/cell]
[cell]Low power   [/cell][cell]It gets less than it asks   [/cell][cell]Add supply or shed load. [url=power_budget]Budget[/url].[/cell]
[cell]Switched off   [/cell][cell]The On switch is off   [/cell][cell]Switch it on. Check logic rules: a rule may be switching it off.[/cell]
[cell]Broken. Weld it.   [/cell][cell]No health left   [/cell][cell]Weld it.[/cell]
[cell]Needs a dry room   [/cell][cell]An indoor machine in the open sea   [/cell][cell]Move it into a room.[/cell]
[cell]Under water   [/cell][cell]The room is wet where it stands   [/cell][cell]Drain the room. [url=em_flooding]Flooding[/url].[/cell]
[cell]Needs open water   [/cell][cell]An outdoor machine in a room   [/cell][cell]Put it outside.[/cell]
[cell]No gas pipe, No water pipe   [/cell][cell]The port has no line   [/cell][cell]Run one.[/cell]
[cell]Pipe is empty, No hydrogen, No oxygen   [/cell][cell]Nothing arrives   [/cell][cell]Follow the pipe back. [url=reading_networks]Reading a network[/url].[/cell]
[cell]Pipe is full, Full tanks, Tray is full   [/cell][cell]Nowhere for the output to go   [/cell][cell]Empty it, or raise the limit.[/cell]
[cell]Cartridge spent, No cartridge   [/cell][cell]Scrubber is out of lime   [/cell][cell]Load one with {key:alt_interact}.[/cell]
[cell]Same pipe on both sides   [/cell][cell]Both ports are on one network   [/cell][cell]Cut the loop.[/cell]
[cell]Slack water   [/cell][cell]The tide is turning   [/cell][cell]Wait, or use a battery.[/cell]
[cell]No vent under it   [/cell][cell]Not within 6 m of a vent   [/cell][cell]Move it.[/cell]
[cell]Interlock: ...   [/cell][cell]A door will not open against pressure or water   [/cell][cell]Equalise first.[/cell]
[/table]

[b]Still stuck.[/b]
[ol type=1]
Open the [url=dev_console]console[/url]: it lists every machine with a problem.
Check the controls. A limit slider set too low stops a pump. "Stop when the pipe reaches 200 kPa" does what it says.
Check the logic controller. A rule re-asserts its outputs once a second, so a machine you switch on by hand is switched off again.
Check the label: a program that names a machine by type finds the wrong one if you have two.
Read the pipe pressure on both sides.
[/ol]"""}
	o["em_flooding"] = {"title": "Flooding", "cat": "Emergencies", "order": 10, "links": ["dev_bilge_pump", "panel_door", "dev_alarm", "hull_ratings", "dev_door_actuator", "em_moon_pool_lost"], "body": """Shut the door. Then find out where it is coming from.

[b]First ten seconds.[/b]
[ol type=1]
Get to the dry side of the nearest door and close it. {key:interact}.
Close your helmet if the water is rising: {key:helmet}. Switch to your cylinder if the air is going: {key:suit_gas}.
Do not open a door onto water. A door actuator's interlock refuses; leave it on.
[/ol]

[b]Where.[/b] A plate under 60% health leaks. A plate at zero is a hole 55% of its face. Plates over their rating creak first: listen. The alarm says "Water on the floor". The console shows which room.

[b]Stop it.[/b]
[ul]
A weld on a plate that is still there.
Rebuild a plate that is gone.
Close the doors on every side, so the sea has one room to fill and not the base.
[/ul]

[b]Pump.[/b] A [url=dev_bilge_pump]bilge pump[/url] throws water overboard. Against a deep sea it is slow and hungry. "Water comes in as fast as it goes out" means the hole is bigger than the pump.

[b]A flooded room is at the sea's pressure.[/b] If you stayed in it you breathed gas at that pressure. Check for the bends. See [url=bends]the bends[/url].

[b]After.[/b] Refill with air and drain, as for a first room. Machines that were under water are fine once dry. Electrics can be shorted: weld whatever says "Broken".

[b]Prevention.[/b] An alarm in every room. Doors on every room. Never leave a plate at more than 80% of its rating."""}
	o["em_no_air"] = {"title": "Out of air", "cat": "Emergencies", "order": 20, "links": ["fd_gas_clock", "cylinders", "rebreather", "bends", "dev_snorkel_buoy"], "body": """Switch cylinder with {key:suit_gas}. Then go up. Both, now.

[b]In order.[/b]
[ol type=1]
Switch to the other cylinder. A bottle that falls to ambient pressure stops delivering at that depth, even with gas in it. It works again higher up.
Go up. Gas lasts longer shallow.
If you are in a base at ambient pressure, the room has gas. Take your helmet off.
Break an oxygen ampoule: 40 breaths, spent only when nothing else works.
Swim to the nearest dry room, buoy hose or pipe.
[/ol]

[b]If it is all gone.[/b] You can hold your breath for about 35 seconds before you grey out and 70 before you die, if swimming. Less if you are working hard. CO2 gets you before oxygen.

[b]The bends versus the drowning.[/b] Take the bends. They can be fixed. Go up fast, then go back down to the depth the suit names, and wait.

[b]Prevention.[/b] Turn back at two-thirds. Carry a second cylinder. A [url=dev_bottle_filler]bottle station[/url] on the base. A spare gas bottle in the locker by the moon pool."""}
	o["em_co2"] = {"title": "CO2 rising", "cat": "Emergencies", "order": 30, "links": ["co2_first", "dev_scrubber_lime", "dev_alarm", "dev_algae_tank", "dev_room_vent"], "body": """Close your helmet and breathe from the cylinder. Then fix the room.

You know it by a headache, fast breathing, blurred sight. By the time you have a headache you are at 1 kPa. At 4 you can collapse. At 8 you are out.

[b]Do.[/b]
[ol type=1]
{key:helmet} closes your helmet. In a dry room your cylinder gives clean gas.
Walk to a room with better air and shut the door behind you.
Look at the lime scrubber. "Cartridge spent": load one with {key:alt_interact}. "Switched off": switch it on. "No power": see [url=em_power]power failure[/url].
Open the doors to a bigger room if you have one. It dilutes. It does not fix.
Run the scrubber fan at 100%.
[/ol]

[b]Do not[/b] sleep in it. The bunk refuses over 1 kPa, which is why.

[b]Find out why.[/b] Too many people for one scrubber. A smelter in the room. The scrubber's cartridge ran out while you were asleep. Fix it with a logic rule and an alarm. See [url=co2_first]CO2 first[/url]."""}
	o["em_hydrogen"] = {"title": "Hydrogen in the room", "cat": "Emergencies", "order": 40, "links": ["hydrogen", "dev_electrolyzer", "dev_alarm", "dev_sea_vent"], "body": """Do not touch anything electrical. Leave and shut the door.

The room is dangerous from 4%. The alarm calls it at 2% and 3.4%. A spark does not wait.

[b]Do.[/b]
[ol type=1]
Walk out. Do not run a crank, do not switch a light.
Close the door behind you.
From outside the room, switch off the circuit that feeds it, at a breaker or the transformer. Every machine that sparks stops.
Open a door to a big, well-aired room, and keep the gas moving away.
Wait for the monitor to read below 2%. Then go in.
[/ol]

[b]Cause.[/b] Almost always an electrolyser with an open hydrogen outlet, or a pipe that burst. Pipe both outlets. See [url=hydrogen]hydrogen[/url].

[b]If it goes off.[/b] The wave bends every plate and breaks machines. The room is hot. Check the hull, weld what is broken, and look for leaks before anything else."""}
	o["em_power"] = {"title": "Power failure", "cat": "Emergencies", "order": 50, "links": ["power_budget", "tides", "dev_crank", "dev_battery_small", "circuits", "dev_console"], "body": """Crank. Then work out what happened.

[b]Now.[/b]
[ol type=1]
Walk to the crank. Hold {key:interact}. 250 W keeps the monitor, the alarm, a lamp and a scrubber going.
Check the console: supply, demand, battery.
Switch off whatever you do not need. Fabricators, smelters, heaters, miners.
[/ol]

[b]Why.[/b]
[ul]
Slack water. A turbine makes almost nothing for a minute or two. A battery should cover it.
The battery is empty or too small. See [url=power_budget]power budgeting[/url].
A cable burned out from overload: look for a gap in the line. Heavy cable carries 50 kW.
A breaker tripped: "Tripped. Too much load".
A generator is broken or in the wake of another.
No fuel: a reactor out of pellets or a fuel cell out of hydrogen.
[/ul]

[b]Priority.[/b] When power is short, life support is served first and the thrusters last. Put the monitor, the scrubber and the bilge pump on the circuit you protect.

[b]Prevention.[/b] A battery with a reserve. A rule that sheds load at 25%. A second source."""}
	o["em_reactor"] = {"title": "Reactor trouble", "cat": "Emergencies", "order": 60, "links": ["dev_reactor", "dev_tank_water", "power_budget"], "body": """Scram it. Then find out why it is hot.

[b]Scram.[/b] The Scram control on the reactor's window drops the rods. It holds until the core is under 560 K.

[b]Why hot.[/b]
[ul]
"No coolant": the water pipe is empty. A reactor boils about 6 L a minute at full power. Refill the tank. Check the pump.
"Core is overheating" above 620 K, with the alarm on. Lower the rod limit, or turn on "Follow the load".
[/ul]

[b]If it scrams on its own[/b] at 680 K, the shock cracks the core a little. Weld it.

[b]If it goes over 850 K[/b] the core is being destroyed. Leave. A ruined core takes the room with it.

A ruined core can be welded and refuelled."""}
	o["em_bends"] = {"title": "Bends", "cat": "Emergencies", "order": 70, "links": ["bends", "dev_recompression_chamber", "saturation", "airlocks", "dev_airlock_panel"], "body": """Go back down. To the depth the suit says. Then wait.

The suit says "Bubbles forming. Go down to 22 m". In a room it says "Recompress to 2.6 bar".

[b]Do.[/b]
[ol type=1]
Go down to the depth or pressure it names, at once.
Wait there until the warning stops.
Come up again, a little at a time. Stay under the ceiling it shows: "Stay below 12 m. Clear in 4:20".
[/ol]

A medkit does nothing for the bends. Pain and slow limbs fade by themselves once you are under pressure. Oxygen-rich gas speeds it up.

If you are in an ambient base, you are under pressure. Staying is the treatment. Do not leave through the moon pool.

[b]Prevention.[/b] Know your no-stop times. Carry a second cylinder for stops. Never step from an ambient base into a one-atmosphere room without time at the stops. See [url=bends]the bends[/url]."""}
	o["em_convulsion"] = {"title": "Oxygen convulsion", "cat": "Emergencies", "order": 80, "links": ["oxygen_toxicity", "trimix", "cylinders"], "body": """If the suit says "Oxygen too rich. Convulsion in 4:12", change gas or go shallower. Now.

Convulsions last 18 seconds. You cannot move and you lose about 25 health.

[b]Do.[/b]
[ol type=1]
{key:suit_gas}: switch to a leaner cylinder.
Go shallower. Every 10 m is 100 kPa less.
Stop working. Stop sprinting. Rest.
Check the mix you filled. A cylinder marked "good to 56 m" is not good to 80.
[/ol]

The clock winds back slowly once the gas is lean. After a convulsion it is at 55%: you are twitchy. See [url=oxygen_toxicity]oxygen toxicity[/url]."""}
	o["em_narcosis"] = {"title": "Narcosis", "cat": "Emergencies", "order": 90, "links": ["narcosis", "trimix", "cylinders"], "body": """Go shallower or change to a leaner gas. It clears in about ten seconds.

The suit says "Nitrogen narcosis" at 28% and "Badly narcosed" at 70%. By the time you notice, you are slow and your sight is wrong. Do not make a decision down here. Swim up.

If you are in a base on air at 30 m, it is the room: the monitor says "Nitrogen 320 kPa, narcotic". Change the supply. See [url=narcosis]nitrogen narcosis[/url] and [url=trimix]trimix[/url]."""}
	o["em_moon_pool_lost"] = {"title": "Moon pool lost", "cat": "Emergencies", "order": 100, "links": ["moon_pools", "dev_room_vent", "dev_wall_monitor", "em_flooding"], "body": """Add gas. The water is rising because the room is below the sea pressure.

Read the monitor: the room's pressure against Sea at floor level. If the room is lower, the water rises in the pool and then in the room.

[b]Why.[/b]
[ul]
The gas supply ran out or the vent stopped. Read the vent.
A leak: another opening, a damaged plate. "Gas is escaping into the sea".
A door left open to an unpressurised room.
[/ul]

[b]Do.[/b]
[ol type=1]
Switch the vent to Fill room and set the target a couple of kPa over the sea pressure at the floor.
If the supply is empty, fill the pipe from a cylinder with a bottle station in Empty into the room mode.
If the water is already at your feet, get to a higher room or close a door.
[/ol]

When gas goes in, the water is pushed back out through the pool. Machines that were under water start again when dry. A flooded room is just a room. See [url=em_flooding]flooding[/url]."""}
	o["em_sub_trouble"] = {"title": "Submarine trouble", "cat": "Emergencies", "order": 110, "links": ["sub_float", "dev_helm", "dev_ballast_tank", "dev_sub_keel"], "body": """Blow the ballast. Then think.

The helm's Emergency blow empties every tank for 14 seconds. It works with no power as long as there is air.

[table=3]
[cell][b]Trouble[/b]   [/cell][cell][b]Look at[/b]   [/cell][cell][b]Do[/b][/cell]
[cell]Sinking, no control   [/cell][cell]Net lift, Water aboard   [/cell][cell]Emergency blow.[/cell]
[cell]Hull margin under zero   [/cell][cell]Weakest plate   [/cell][cell]Go up now. Slow down.[/cell]
[cell]Flooding   [/cell][cell]Water aboard, tilt   [/cell][cell]Close doors. Pump. Blow.[/cell]
[cell]No power   [/cell][cell]Batteries   [/cell][cell]Blow. Shed load. Moor and charge.[/cell]
[cell]No air for blowing   [/cell][cell]Full blows left   [/cell][cell]You are where you are. Wait for a rescue.[/cell]
[cell]Stuck on the seabed   [/cell][cell]Above the seabed   [/cell][cell]Blow a little, back off.[/cell]
[cell]Something large near   [/cell][cell]Sonar contacts   [/cell][cell]Silent running. Engines off.[/cell]
[/table]

At depth, one blow costs a great deal of air. See [url=sub_float]float, trim and blow[/url]. A boat that is lost can be pulled back into the drydock clamps from the marker."""}
	return o
