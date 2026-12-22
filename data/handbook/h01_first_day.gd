extends RefCounted
## First day: what to do with the first hour, the keys, and the first room step by step.
static func data() -> Dictionary:
	var o := {}
	o["fd_hour"] = {"title": "The first hour", "cat": "First day", "order": 10, "links": ["fd_lander", "fd_keys", "fd_gas_clock", "fd_first_room", "fd_order", "co2_first"], "body": """You wake in a small dry lander with air, a battery that lasts about half an hour, and a locker. The goal in the top left corner always says what to do next. This page is the same story in one piece.

[b]What you will do.[/b]
[ol type=1]
Read the air monitor, open the oxygen feed, put the helmet on and drop through the pool.
Cut some iron and copper on the reef and smelt it.
Put up a [url=dev_turbine_small]current turbine[/url]: a frame, two parts from the locker, a weld. Run a cable to the battery. Now the clock is off.
Build a room against the lander and blow the water out of it. See [url=fd_first_room]your first room[/url].
Make oxygen and lime of your own. After that nothing runs out.
[/ol]

[b]Take your time.[/b] The room keeps you alive as long as the battery does, and the [url=dev_crank]crank[/url] on the wall works for as long as you turn it. Everything you build can be taken apart again for all it cost, so try things.

[b]What goes wrong for beginners.[/b]
[ul]
Swimming with the helmet open. {key:helmet} closes it.
Staying out until the cylinder is empty. The suit says when to turn back. See [url=fd_gas_clock]your gas clock[/url].
Going up fast after a long time down. See [url=bends]the bends[/url].
Stale air. CO2 gets you before the oxygen runs out. See [url=co2_first]CO2 first[/url].
Hydrogen left in a room. See [url=hydrogen]hydrogen[/url].
[/ul]

The handbook opens with {key:pda}, the journal with {key:journal}. Every machine has a Handbook button in its window."""}
	o["fd_lander"] = {"title": "The lander", "cat": "First day", "order": 15, "links": ["fd_hour", "moon_pools", "dev_scrubber_lime", "dev_room_vent", "dev_battery_small", "dev_bottle_filler", "fd_order", "saturation", "bends"], "body": """Three cells on legs, open to the sea through a [url=moon_pools]moon pool[/url]. The seabed is at 24 m and the pool a little above it, so the room is at about 307 kPa, the same as the sea there. Dials write it as 3.07 bar: one bar is 100 kPa, about the air at the surface.

[b]The room gas is not air.[/b] Air at 307 kPa would hold 65 kPa of oxygen, and above 50 the lungs slowly burn. The lander holds 35 kPa of oxygen, 180 of nitrogen and helium for the rest, a little under a third. It is fine down here. It is not enough oxygen for the surface.

[b]What is aboard.[/b]
[ul]
An air monitor on the long wall. Read it first.
A tank of pure oxygen on a [url=dev_gas_regulator]regulator[/url]. An [url=dev_room_vent]active vent[/url] by the pool feeds it into the room and holds 35 kPa.
A [url=dev_scrubber_lime]lime scrubber[/url] against CO2, with spare cartridges.
A small [url=dev_battery_small]battery[/url]: about half an hour of lamp and scrubber, less while the smelter works. A [url=dev_crank]crank[/url] for when it is empty.
A [url=dev_fabricator]fabricator[/url] and an [url=dev_smelter]arc smelter[/url].
A [url=dev_bottle_filler]bottle station[/url]. It fills cylinders from the room, so you dive on the gas you live in: good from about 5 m down, and clear headed to about 50 m.
Locker 04, with metal, wire, pipe, a rotor and a motor for the first turbine, food, water, a medkit and flares.
[/ul]

[b]The locker pays.[/b] The builder and the machines take what they need from lockers within 25 m, so there is no need to carry metal about. {key:alt_interact} on a locker puts away everything that is not on the hotbar.

[b]Staying long.[/b] After a few days at this pressure your body is full of the gas, and swimming up becomes a decompression. See [url=saturation]living at depth[/url] and [url=bends]the bends[/url]."""}
	o["fd_keys"] = {"title": "Keys and tools", "cat": "First day", "order": 20, "links": ["fd_hour", "fd_gas_clock", "building_rules"], "body": """Move with {key:move_forward}, {key:move_left}, {key:move_back}, {key:move_right}. {key:jump} swims up, {key:crouch} swims down, {key:sprint} swims harder and uses more gas.

[table=2]
[cell][b]Key[/b]   [/cell][cell][b]What it does[/b][/cell]
[cell]{key:interact}   [/cell][cell]Use the thing you are looking at. Open a door, work a crank, open a window.[/cell]
[cell]{key:alt_interact}   [/cell][cell]The other use. Load fuel, put pockets away in a locker. With hull plate in the builder: a whole room at once.[/cell]
[cell]{key:build_menu}   [/cell][cell]Build menu.[/cell]
[cell]{key:rotate}   [/cell][cell]Rotate the part you are placing.[/cell]
[cell]{key:inventory}   [/cell][cell]Inventory. Slots 1 to 8 are the hotbar.[/cell]
[cell]{key:helmet}   [/cell][cell]Helmet on or off. Closed in the water, open in a dry room.[/cell]
[cell]{key:suit_gas}   [/cell][cell]Switch to the other cylinder.[/cell]
[cell]{key:flashlight}   [/cell][cell]Lamp.[/cell]
[cell]{key:map}   [/cell][cell]Sonar map, once you have a sonar station.[/cell]
[cell]{key:overlay}   [/cell][cell]Systems overlay: pipes, cables and gas at a glance.[/cell]
[cell]{key:journal}   [/cell][cell]Journal: the goal, places, plans and logs.[/cell]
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
	o["fd_first_room"] = {"title": "Seal and drain your first room", "cat": "First day", "order": 40, "links": ["fd_order", "dev_bilge_pump", "dev_room_vent", "dev_wall_monitor", "dev_snorkel_buoy", "moon_pools", "panel_hull", "panel_door", "em_flooding"], "body": """Build a box against the lander, give the water a way out, and blow air in. The goal takes you through it one piece at a time. This is the whole of it.

[b]1. The box.[/b] Pick steel hull plate in the build menu and press {key:alt_interact} for a whole room. Drag two cells out from the window at the lander's pool end. The room seals by itself when the last face is closed, and it is full of sea water. That is right.

[b]2. The door.[/b] Put a [url=panel_door]pressure door[/url] where the window was. Keep it shut until the room is dry: opening it now floods the lander. If that happens, go on with the steps below. The same air pushes the water out of both.

[b]3. A way out for the water.[/b] Swap one floor plate for a [url=panel_hatch]hatch[/url] and open it. Air rises, water leaves through the floor. It is a [url=moon_pools]moon pool[/url] with a lid.

[b]4. The vent.[/b] Swim in through the hatch and hang an [url=dev_room_vent]active vent[/url] high on a wall. Run a power cable to it. Hung in a flooded room it is already set to Fill room, a little above the pressure of the sea.

[b]5. The air.[/b] Stand a [url=dev_snorkel_buoy]surface buoy[/url] on the seabed outside, no deeper than 45 m. Run a gas pipe from it to the vent, and a power cable to it as well.

[b]6. Wait.[/b] Two cells are dry in about four minutes at 20 m. A buoy gives nothing in a storm.

[b]7. Make it breathable.[/b] This deep, plain air holds too much oxygen. Switch the vent off, then open the door to the lander. The two airs mix, and the lander's scrubber and oxygen feed look after both rooms.

[b]Quicker.[/b] The build menu has a Dry room under Ready-made. It costs the same materials and comes with a door, a lamp and a vent, already cabled. It comes dry, with good air in it, and joins the base by its own door.

[b]One atmosphere instead.[/b] A room can also be held at the 101 kPa of the surface: no bends, plain air is right, but the hull carries the whole sea. Leave the hatch shut and use a [url=dev_bilge_pump]bilge pump[/url] on the floor, with the vent on Fill room to 1.01 bar. Steel plate does that down to 55 m. Read [url=one_atm_vs_ambient]one atmosphere or ambient[/url] and [url=hull_ratings]hull ratings[/url] first.

[b]If it stays wet.[/b] Look at the vent: its window says what it is missing. See [url=em_not_working]why is my machine not working[/url]."""}
	o["fd_day"] = {"title": "Days, tides and sleeping", "cat": "First day", "order": 50, "links": ["tides", "dev_bed", "power_budget"], "body": """One day is 24 minutes. Sunrise to sunrise.

[b]The tide turns every 350 seconds.[/b] Flood, slack, ebb, slack. That is about four slack waters a day. At slack the current falls to a third and a turbine makes almost nothing for a minute or two. A battery carries you through. See [url=tides]tides and slack water[/url].

[b]Sleep.[/b] A [url=dev_bed]bunk[/url] skips the night, or four hours in daytime. The base keeps running while you sleep: machines, air, power, leaks. If the air goes bad, the alarm goes off or you start to lose health, you wake up. Sleep also saves the game and heals you three times faster than waking.

[b]Storms.[/b] They are forecast minutes ahead. Below 45 m the swell is not felt. A surface buoy gives no air in a storm.

[b]Light.[/b] Light halves every 38 m. Below 100 m it is dark. Light mats give nothing below about 70 m."""}
	o["fd_order"] = {"title": "What to build, in order", "cat": "First day", "order": 60, "links": ["fd_first_room", "dev_electrolyzer", "dev_scrubber_lime", "dev_wall_monitor", "dev_alarm", "dev_crank", "power_budget"], "body": """An order that works, and what the goals follow.

[b]First hour.[/b]
[ul]
A [url=dev_turbine_small]turbine[/url] on the lander's battery.
A two-cell room. See [url=fd_first_room]your first room[/url].
An [url=dev_electrolyzer]electrolyser[/url] with both outlets piped, so the hydrogen never meets the room.
A [url=dev_chem_bench]chemistry bench[/url] for lime cartridges.
[/ul]

[b]Then, in comfort.[/b]
[ul]
A [url=dev_wall_monitor]monitor[/url] and an [url=dev_alarm]alarm[/url] in the room you sleep in, and a [url=dev_bed]bunk[/url].
A [url=dev_desalinator]desalinator[/url] and a water tank. The lander's bottles do not last.
A [url=dev_galley]galley[/url] and a second [url=dev_locker]locker[/url].
A second [url=dev_battery_small]battery[/url]. The tide stops four times a day.
[/ul]

[b]Before going deep.[/b]
[ul]
A gas mixer. Trimix gets you past 60 m. See [url=trimix]trimix[/url].
A [url=dev_logic_chip]logic controller[/url] that runs the scrubbers only when the air is stale.
A second power source that does not depend on the tide.
[/ul]

Titanium starts on the slope, at about 60 m."""}
	return o
