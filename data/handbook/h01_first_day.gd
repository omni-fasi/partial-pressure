extends RefCounted
## First day: what to do with the first hour, the keys, and a room built and drained step by step.
static func data() -> Dictionary:
	var o := {}
	o["fd_hour"] = {"title": "The first hour", "cat": "First day", "order": 10, "links": ["fd_lander", "fd_keys", "fd_gas_clock", "fd_first_room", "fd_order", "co2_first"], "body": """You have one cylinder of air, a builder and a few minutes of thinking time. Use them.

[b]What is going to happen.[/b] You will build a room on the seabed, pump the sea out of it, fill it with air and live in it. Everything that keeps you alive there is a machine, and every machine needs power. Power comes from the tide. The tide stops four times a day.

[b]What kills beginners.[/b]
[ul]
Carbon dioxide. Not oxygen. See [url=co2_first]CO2 first[/url].
Swimming too deep on air. See [url=narcosis]narcosis[/url].
Surfacing too fast after a long time deep. See [url=bends]the bends[/url].
Building a room and flooding it by taking out the wrong wall.
Leaving hydrogen in the room. See [url=hydrogen]hydrogen[/url].
[/ul]

[b]What to do now.[/b]
[ul]
Read [url=fd_lander]the lander[/url] you wake up in, and [url=fd_gas_clock]your gas clock[/url]. They take a minute each.
Stay on the shelf, shallower than 20 m, when you dive on air. The lander sits a little deeper, at about 24 m, which is why its room is not air.
Mine iron, copper, sand and coral lime. Salvage helps.
Follow [url=fd_order]what to build, in order[/url].
[/ul]

The handbook opens with {key:pda}. Every machine you look at has a Handbook button in its window."""}
	o["fd_lander"] = {"title": "The lander", "cat": "First day", "order": 15, "links": ["fd_hour", "moon_pools", "dev_scrubber_lime", "dev_room_vent", "dev_battery_small", "dev_bottle_filler", "fd_order", "saturation", "bends"], "body": """You start in the lander: three cells on legs, open to the sea through a [url=moon_pools]moon pool[/url], at the sea's pressure. At 24 m that is 343 kPa. Your air monitor is on the long wall above the battery. Read it first.

[b]The room gas is not air.[/b] Air at 343 kPa would hold 72 kPa of oxygen and 271 of nitrogen. The lander holds 35 kPa of oxygen, 180 of nitrogen and the rest helium: about 10% oxygen, 53% nitrogen and 37% helium. That is fine to breathe at this depth, and it is not breathable at the surface.

[b]What is aboard.[/b]
[ul]
A [url=dev_scrubber_lime]lime scrubber[/url] with three cartridges: one in use, two spare. About 270 mol of CO2, about eight hours for one person at rest.
A tank of pure oxygen on a [url=dev_gas_regulator]regulator[/url], and an [url=dev_room_vent]active vent[/url] in Hold oxygen mode that keeps the room at 35 kPa of oxygen.
A small [url=dev_battery_small]battery[/url]: about 35 minutes of the lander idling at normal difficulty, less while the smelter works. It is the clock. A [url=dev_crank]crank[/url] on the wall makes 250 W when everything else is off.
A lamp, a [url=dev_fabricator]fabricator[/url], an [url=dev_smelter]arc smelter[/url] and a locker.
A [url=dev_bottle_filler]bottle station[/url] that fills cylinders from the room itself, so what you carry out is the same gas you breathe in: a mix that is good from about 5 m to about 125 m, clear headed to about 50 m.
[/ul]

The locker holds steel plate, copper wire, pipe, a few parts, soda lime, rations, water, a medkit and flares: enough for a turbine and a cable to it. After that you mine.

[b]First steps.[/b] Put the helmet on before you drop through the pool. Cut ore on the reef, smelt it, build a [url=dev_turbine_small]turbine[/url] and cable it to the battery. Then a room of your own: see [url=fd_order]what to build, in order[/url].

[b]Staying long.[/b] The lander is at ambient pressure, so after a few days your body is full of its gas. Swimming up from here is a decompression. See [url=saturation]living at depth[/url] and [url=bends]the bends[/url]."""}
	o["fd_keys"] = {"title": "Keys and tools", "cat": "First day", "order": 20, "links": ["fd_hour", "fd_gas_clock", "building_rules"], "body": """Move with {key:move_forward}, {key:move_left}, {key:move_back}, {key:move_right}. {key:jump} swims up, {key:crouch} swims down, {key:sprint} swims harder and uses more gas.

[table=2]
[cell][b]Key[/b]   [/cell][cell][b]What it does[/b][/cell]
[cell]{key:interact}   [/cell][cell]Use the thing you are looking at. Open a door, work a crank, open a window.[/cell]
[cell]{key:alt_interact}   [/cell][cell]The other use. Usually details, or load fuel.[/cell]
[cell]{key:build_menu}   [/cell][cell]Build menu.[/cell]
[cell]{key:rotate}   [/cell][cell]Rotate the part you are placing.[/cell]
[cell]{key:inventory}   [/cell][cell]Inventory. Slots 1 to 8 are the hotbar.[/cell]
[cell]{key:helmet}   [/cell][cell]Helmet on or off. Closed in the water, open in a dry room.[/cell]
[cell]{key:suit_gas}   [/cell][cell]Switch to the other cylinder.[/cell]
[cell]{key:flashlight}   [/cell][cell]Lamp.[/cell]
[cell]{key:map}   [/cell][cell]Sonar map, once you have a sonar station.[/cell]
[cell]{key:overlay}   [/cell][cell]Systems overlay: pipes, cables and gas at a glance.[/cell]
[cell]{key:pda}   [/cell][cell]This handbook.[/cell]
[cell]{key:quicksave}   [/cell][cell]Quick save.[/cell]
[/table]

[b]Tools.[/b] The builder places hull, machines, pipes and cable and removes them again with a full refund. The welder repairs hull, machines and lines. The scanner reads gas, water, creatures and wreckage. The rock cutter breaks ore out of the seabed.

Look at a machine for its prompt. It lists what each key will do."""}
	o["fd_gas_clock"] = {"title": "Your gas clock", "cat": "First day", "order": 30, "links": ["cylinders", "fd_hour", "narcosis", "em_no_air"], "body": """A 12 L cylinder lasts 10 to 136 minutes. It depends on depth and effort. Learn the table once.

Gas is used at ambient pressure. Ten metres down you breathe twice as much gas per breath as at the surface.

[table=5]
[cell][b]Depth[/b]   [/cell][cell][b]Pressure[/b]   [/cell][cell][b]Resting[/b]   [/cell][cell][b]Swimming[/b]   [/cell][cell][b]Notes[/b][/cell]
[cell]Surface   [/cell][cell]1.0 atm   [/cell][cell]136 min   [/cell][cell]50 min   [/cell][cell][/cell]
[cell]10 m   [/cell][cell]2.0 atm   [/cell][cell]68 min   [/cell][cell]25 min   [/cell][cell][/cell]
[cell]20 m   [/cell][cell]3.0 atm   [/cell][cell]46 min   [/cell][cell]17 min   [/cell][cell]narcosis starts[/cell]
[cell]30 m   [/cell][cell]4.0 atm   [/cell][cell]34 min   [/cell][cell]13 min   [/cell][cell][/cell]
[cell]40 m   [/cell][cell]5.0 atm   [/cell][cell]27 min   [/cell][cell]10 min   [/cell][cell]one third is your reserve[/cell]
[/table]

The suit warns when the gas is getting short and says how many minutes are left. Believe it. Turn back at two thirds of what you started with, not at empty. Swimming back up against a current takes more than swimming down did.

A bottle station refills a cylinder from a pipe. A spare cylinder in the second slot costs nothing to carry."""}
	o["fd_first_room"] = {"title": "Seal and drain your first room", "cat": "First day", "order": 40, "links": ["fd_order", "dev_bilge_pump", "dev_room_vent", "dev_wall_monitor", "dev_snorkel_buoy", "moon_pools", "panel_hull", "panel_door", "em_flooding"], "body": """Build a sealed room, pump it dry, fill it with air. Eight steps. Do them in order.

[b]1. Pick the spot.[/b] Flat seabed in 10 to 40 m. A room is made of 2.5 m cells. Start with two cells side by side, 5 m by 2.5 m by 2.5 m, about 31 m3 of air.

[b]2. Close every face.[/b] Hull plates on the floor, the ceiling and all sides. Put one [url=panel_door]pressure door[/url] where you will walk in. Keep it shut. The room seals by itself the moment the last face is closed.

[b]3. The room is now full of sea water.[/b] That is correct. A newly sealed room starts flooded. It is a sealed bottle of water at the pressure of the sea.

[b]4. Power.[/b] Put a [url=dev_turbine_small]current turbine[/url] in open water and a [url=dev_battery_small]battery[/url] anywhere. Run power cable to the room. Machines inside the room cannot work while their own spot is under water.

[b]5. Air.[/b] Gas has to come from somewhere. Put a [url=dev_snorkel_buoy]surface buoy[/url] outside (it gives real air down to 45 m), or fill a [url=dev_tank_gas]gas tank[/url] from your cylinders. Run a gas pipe into the room to a [url=dev_room_vent]active vent[/url] on the wall. Set its mode to Fill room and its target to 101 kPa.

[b]6. Pump.[/b] A [url=dev_bilge_pump]bilge pump[/url] on the floor throws the water overboard. It only reaches water above its foot, so stand it on the floor. Draining a room full of water pulls its pressure down towards nothing. The vent has to put air in as fast as the pump takes water out. Watch the monitor.

[b]7. Check.[/b] Hang an [url=dev_wall_monitor]air monitor[/url]. It says Breathable when the oxygen is 16 to 50 kPa, CO2 under 1 kPa and the floor is dry. Wait for that word.

[b]8. Walk in.[/b] The inside is at 101 kPa and the sea outside is at 200 to 500. The door will hold 900 kPa of difference, about 89 m. If you went deeper than 55 m the steel hull plates will not, so read [url=hull_ratings]hull ratings[/url] first.

[b]If something is wrong.[/b] Water coming in as fast as it goes out means a leak: look for a plate that creaks. Pressure that will not rise means the vent is starved. Read [url=em_not_working]why is my machine not working[/url].

[b]The other way.[/b] A moon pool lets you leave the floor open and skips the pump. See [url=moon_pools]moon pools[/url]. It costs you your choice of pressure."""}
	o["fd_day"] = {"title": "Days, tides and sleeping", "cat": "First day", "order": 50, "links": ["tides", "dev_bed", "power_budget"], "body": """One day is 24 minutes. Sunrise to sunrise.

[b]The tide turns every 350 seconds.[/b] Flood, slack, ebb, slack. That is about four slack waters a day. At slack the current falls to a third and a turbine makes almost nothing for a minute or two. A battery carries you through. See [url=tides]tides and slack water[/url].

[b]Sleep.[/b] A [url=dev_bed]bunk[/url] skips the night, or four hours in daytime. The base keeps running while you sleep: machines, air, power, leaks. If the air goes bad, the alarm goes off or you start to lose health, you wake up. Sleep also saves the game and heals you three times faster than waking.

[b]Storms.[/b] They are forecast minutes ahead. Below 45 m the swell is not felt. A surface buoy gives no air in a storm.

[b]Light.[/b] Light halves every 38 m. Below 100 m it is dark. Light mats give nothing below about 70 m."""}
	o["fd_order"] = {"title": "What to build, in order", "cat": "First day", "order": 60, "links": ["fd_first_room", "dev_electrolyzer", "dev_scrubber_lime", "dev_wall_monitor", "dev_alarm", "dev_crank", "power_budget"], "body": """An order that works. Do not skip the boring parts.

[b]Ahead of anything.[/b]
[ul]
A [url=dev_crank]crank[/url]. It is cheap. It is the thing you reach for when everything else is off.
A [url=dev_wall_monitor]monitor[/url] and an [url=dev_alarm]alarm[/url] in every room you sleep in.
[/ul]

[b]Day one.[/b]
[ul]
A two-cell room. See [url=fd_first_room]seal and drain your first room[/url].
A [url=dev_turbine_small]turbine[/url] and a [url=dev_battery_small]battery[/url].
A [url=dev_scrubber_lime]lime scrubber[/url] and spare cartridges. CO2 is the first thing to kill you.
A [url=dev_electrolyzer]electrolyser[/url] with its outlets piped, so the hydrogen never meets the room.
[/ul]

[b]Day two.[/b]
[ul]
A [url=dev_fabricator]fabricator[/url], a [url=dev_smelter]smelter[/url] and a [url=dev_chem_bench]chemistry bench[/url].
A [url=dev_desalinator]desalinator[/url] and a water tank. You need water as much as air.
A [url=dev_galley]galley[/url] and a [url=dev_locker]locker[/url].
[/ul]

[b]Week one.[/b]
[ul]
A [url=dev_bottle_filler]bottle station[/url] and a gas mixer. Trimix gets you past 60 m. See [url=trimix]trimix[/url].
A [url=dev_logic_chip]logic controller[/url] that runs the scrubbers only when the air is stale.
A second power source that does not depend on the tide.
[/ul]

Then go deeper. Titanium starts on the slope, at about 60 m."""}
	return o
