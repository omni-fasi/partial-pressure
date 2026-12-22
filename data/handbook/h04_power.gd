extends RefCounted
## Power: budgeting, the tide, circuits, and every generator and store.
static func data() -> Dictionary:
	var o := {}
	o["power_budget"] = {"title": "Power budgeting", "cat": "Power", "order": 10, "links": ["tides", "circuits", "dev_turbine_small", "dev_battery_small", "dev_battery_bank", "dev_electrolyzer", "em_power"], "body": """Add up what you use, add up what you make, and look at the worst minute, not the average.

[b]Four numbers.[/b]
[ul]
Average load: what the base draws over a day.
Peak load: everything on at once.
Average supply: what the generators make over a day.
Worst supply: what they make at the bottom of the tide.
[/ul]
A battery covers the gap between the last two and the first two. Its size is energy. Its rate is power. Both must be enough.

[b]A worked example.[/b] One person in a two-cell room, a fabricator, a smelter and a heater.
[table=4]
[cell][b]Load[/b]   [/cell][cell][b]Watts[/b]   [/cell][cell][b]Share of the time[/b]   [/cell][cell][b]Average[/b][/cell]
[cell]Electrolyser, one person's oxygen   [/cell][cell]120   [/cell][cell]100%   [/cell][cell]120[/cell]
[cell]Lime scrubber   [/cell][cell]90   [/cell][cell]100%   [/cell][cell]90[/cell]
[cell]Monitor, alarm, logic controller   [/cell][cell]45   [/cell][cell]100%   [/cell][cell]45[/cell]
[cell]Three wall lamps   [/cell][cell]75   [/cell][cell]100%   [/cell][cell]75[/cell]
[cell]Fabricator   [/cell][cell]1100   [/cell][cell]20%   [/cell][cell]220[/cell]
[cell]Arc smelter   [/cell][cell]2400   [/cell][cell]10%   [/cell][cell]240[/cell]
[cell]Heater   [/cell][cell]1200   [/cell][cell]25%   [/cell][cell]300[/cell]
[cell][b]Total[/b]   [/cell][cell][b]5030 at peak[/b]   [/cell][cell]   [/cell][cell][b]1090[/b][/cell]
[/table]

A small turbine in an open site makes about 950 W on average over a day, out of 1600 rated. It spends about 30% of the time under 400 W. At the bottom of each slack it makes 70 to 100 W for a minute or two.

[b]Supply.[/b] Two turbines: 1900 W average, 3200 W at best, about 150 W at slack.
[b]Energy.[/b] 1100 W through a two-minute slack is 130 kJ, 4% of one battery. Energy is not the problem.
[b]Rate.[/b] At slack with everything on you would draw 5030 W from a supply of 150. That is 4880 W from batteries. One small battery gives 3000 W. Two give 6000. Buy two, or one battery bank (12 kW).
[b]Peak at full tide.[/b] 5030 minus 3200 is 1830 W from the battery for as long as it lasts: 33 minutes on one small battery.

[b]Rules of thumb.[/b]
[ul]
Supply averaged over a day should be 1.3 times average load.
Battery energy: peak deficit times the longest peak you expect.
Battery rate: peak load minus worst supply.
Put big loads on a logic rule that shuts them off when the battery is low. See [url=logic_examples]shedding load[/url].
Add a [url=dev_crank]crank[/url] anyway.
[/ul]

[b]Oxygen costs power.[/b] A resting person needs 120 to 160 W of electrolysis, always. Working, three times that. This is the biggest steady load in a small base. See [url=room_air]how long a room lasts[/url]."""}
	o["tides"] = {"title": "Tides and slack water", "cat": "Power", "order": 20, "links": ["power_budget", "dev_turbine_small", "dev_turbine_large", "dev_battery_small", "fd_day"], "body": """The tide turns every 350 seconds. Flood, slack, ebb, slack. About four slacks a day.

[b]The current.[/b] It swings from about a quarter of its top speed at slack to 1.3 m/s at the strongest, with gusts on top. A turbine needs 0.2 m/s to start and 0.85 m/s to reach its rating. Power goes with the cube of the speed.

[table=2]
[cell][b]Current at the rotor[/b]   [/cell][cell][b]Small turbine makes[/b][/cell]
[cell]under 0.2 m/s   [/cell][cell]nothing[/cell]
[cell]0.3 m/s   [/cell][cell]70 W[/cell]
[cell]0.5 m/s   [/cell][cell]325 W[/cell]
[cell]0.7 m/s   [/cell][cell]890 W[/cell]
[cell]0.85 m/s and up   [/cell][cell]1600 W (rated)[/cell]
[/table]

[b]Where you put it matters.[/b]
[ul]
A ridge speeds the water up by up to 25%. A hollow slows it by up to 20%.
Another turbine within 8 m takes some of the flow: each neighbour costs about 12%.
A storm adds 15%.
[/ul]
The turbine's window shows the Site and the current.

[b]Planning.[/b] Do the big jobs in the middle of the flood.

[b]Other sources.[/b] A vent generator does not care about the tide. A fuel cell burns what you stored. See [url=dev_thermo_vent]vent generator[/url] and [url=dev_fuel_cell]fuel cell[/url]."""}
	o["circuits"] = {"title": "Circuits, cables and priority", "cat": "Power", "order": 30, "links": ["power_budget", "dev_transformer", "dev_breaker", "dev_battery_small", "reading_networks"], "body": """Everything joined by cable is one circuit. A circuit balances its supply against its demand every tenth of a second.

[b]Cables.[/b] Plain cable carries 5 kW. Heavy cable carries 50 kW. The thinnest cable in a circuit decides. Ask for more and nothing burns: the machines that can wait get less, the air does not. Lay heavy cable, or split the circuit.

[b]Short of power.[/b] Machines are served in priority order. Life support first (priority 0): scrubbers, vents, bilge pumps, monitors, alarms, door and airlock controllers, logic controllers. Then normal. Then the machines that can wait (priority 2): thrusters, fabricators, smelters and the seabed miner, the first to be shed. A machine that gets half of what it asks for runs at half speed, and the window says "Low power".

[b]Batteries.[/b] They charge when there is a surplus and discharge when there is a deficit. They lose 5% going in. A battery on its own is a circuit with no source. In a base the last 5% is kept from the machines that can wait, so the air and the lamps run on.

[b]Splitting.[/b] A [url=dev_transformer]transformer[/url] feeds a second circuit from the first, one way, up to a limit. A [url=dev_breaker]breaker[/url] joins two circuits and trips if too much goes through.

[b]Data cable[/b] carries no power. It joins monitors, alarms and actuators to a logic controller.

[b]Heat.[/b] Machines warm their rooms. Batteries and transformers give off the 5% and 3% they lose."""}
	o["dev_battery_small"] = {"title": "Battery", "cat": "Power", "order": 40, "device": "battery_small", "links": ["dev_battery_bank", "power_budget", "tides", "circuits"], "body": """Stores 1 kWh and gives up to 3 kW. Buys you time when the tide goes slack.

It charges when the circuit has spare power and discharges when it has not. 5% is lost on the way in, as heat.

[b]Controls.[/b]
[ul]
Mode: Automatic, Charge only, Discharge only.
Hold in reserve: the percentage it will not give up, so it is there for the next emergency.
[/ul]
[b]Readouts.[/b] Charge, stored energy, flow in watts, and "Empty in 12:04" or "Full in 3:20" for the whole circuit.

[b]Status.[/b] "No cable". "Empty". "Holding its reserve".

Damage costs capacity. At half health it holds three quarters as much. Weld it. It works under water."""}
	o["dev_battery_bank"] = {"title": "Battery bank", "cat": "Power", "order": 41, "device": "battery_bank", "links": ["dev_battery_small", "power_budget"], "body": """Stores 8 kWh and gives up to 12 kW. The same machine as the small battery, eight times the store and four times the rate.

It is the answer to "my slack-water load is more than 3 kW". See [url=dev_battery_small]battery[/url] for modes and the reserve, and [url=power_budget]power budgeting[/url] for the sums."""}
	o["dev_crank"] = {"title": "Emergency crank", "cat": "Power", "order": 42, "device": "crank", "links": ["power_budget", "em_power", "circuits"], "body": """Hold {key:interact} to make 250 W. For the day everything is off.

It spins up in about half a second, and the flywheel carries on for a second or two after you let go. It must be within 3 m of you. It works under water, which is when you most need it.

It makes sparks. Do not turn it in a room with hydrogen in it. See [url=hydrogen]hydrogen[/url].

250 W runs a monitor, an alarm, a few lamps and a lime scrubber. It will not run a fabricator."""}
	o["dev_turbine_small"] = {"title": "Current turbine", "cat": "Power", "order": 43, "device": "turbine_small", "links": ["tides", "power_budget", "dev_turbine_large", "dev_battery_small"], "body": """Turns with the tide. 1600 W at 0.85 m/s, a fifth of that at 0.5 m/s. Four slack waters a day, so own a battery.

It stands on the seabed in open water. Put it where the current is: a ridge, not a hollow. Keep turbines 8 m apart, or each takes from the next.

[b]Status.[/b] "Slack water" when the current is under 0.2 m/s or the output under 5%. "In the wake of its neighbours" when there are too many nearby. "Needs open water" in a room.

Readouts: Current, Output, Site, kWh made.

See [url=tides]tides and slack water[/url] for the table."""}
	o["dev_turbine_large"] = {"title": "Tidal turbine", "cat": "Power", "order": 44, "device": "turbine_large", "links": ["dev_turbine_small", "tides", "power_budget"], "body": """Wide blades, high mast. 7 kW at 0.85 m/s. Over a day about 4 kW.

The same rules as the small one: cut-in at 0.2 m/s, cubic power, wake of neighbours. It makes a lot more at slack than the small one: about 300 W.

It is heavy. Titanium and rated electronics. Worth it past the first week."""}
	o["dev_solar_mat"] = {"title": "Light mat", "cat": "Power", "order": 45, "device": "solar_mat", "links": ["power_budget", "fd_day"], "body": """Seabed photovoltaics. Up to 900 W just under the surface at noon. A doormat below.

The water eats the light, and then it eats it again, so output goes with the square of the light that arrives.
[table=2]
[cell][b]Depth[/b]   [/cell][cell][b]Best output (noon)[/b][/cell]
[cell]5 m   [/cell][cell]750 W[/cell]
[cell]10 m   [/cell][cell]630 W[/cell]
[cell]20 m   [/cell][cell]435 W[/cell]
[cell]30 m   [/cell][cell]300 W[/cell]
[cell]50 m   [/cell][cell]145 W[/cell]
[cell]70 m   [/cell][cell]"Too deep for daylight"[/cell]
[/table]
Multiply by the sun: nothing at night, a storm cuts it by 60%.

It adds power on the shelf at the hours the tide is weak. It does not help at night. Pair it with a battery."""}
	o["dev_thermo_vent"] = {"title": "Vent generator", "cat": "Power", "order": 46, "device": "thermo_vent", "links": ["power_budget", "dev_vent_collector", "deep_tiers"], "body": """Sits on a hydrothermal vent and never sleeps. 12 kW, steady, minus 3% of ripple.

It must be within 6 m of a vent. The nearer to the middle the more of the vent it catches (45% to 100%). Two generators on one vent share it: each takes 1 / (1 + 0.6 per neighbour).

[b]Status.[/b] "No vent under it". "Sharing the vent".

Vents are scattered over the slope. Find them with the scanner or the sonar. No sunlight, and the gas they leak is useful: see [url=dev_vent_collector]vent collector[/url]."""}
	o["dev_fuel_cell"] = {"title": "Fuel cell", "cat": "Power", "order": 47, "device": "fuel_cell", "links": ["hydrogen", "dev_electrolyzer", "power_budget", "dev_battery_small"], "body": """Hydrogen and oxygen in, power and water out. Up to 3 kW.

It turns the electrolyser's waste back into power. Half of what the electrolyser used comes back: 3530 J per mole of hydrogen. At full output it burns 0.85 mol of hydrogen a second.

[b]Pipes.[/b] Hydrogen on the left, oxygen on the right and a water pipe. Without a water pipe the water goes onto the floor.

[b]Controls.[/b] Output limit. And "Run when batteries are below": it waits until the circuit's batteries fall below that. Set it to 30% and it will cover your slack waters.

[b]Status.[/b] "No hydrogen pipe". "No oxygen pipe". "No hydrogen". "No oxygen". "Waiting for the batteries to run low". "Ready. Nothing needs it."

It can spark. Do not leave hydrogen loose in the room."""}
	o["dev_reactor"] = {"title": "Seabed reactor", "cat": "Power", "order": 48, "device": "reactor", "links": ["power_budget", "em_reactor", "dev_battery_bank", "deep_tiers"], "body": """25 kW. Wants coolant water and respect.

A small boiling-water pile. Control rods set how hot it runs. Coolant carries the heat away; a third becomes power. One fuel pellet is an hour at full power. It takes four.

[b]Setting up.[/b]
[ul]
Water pipe to the coolant port, from a tank with plenty of water. At full power it boils off about 6 L a minute.
Fuel: stand next to it and press {key:alt_interact}.
Set the Rod limit. Leave "Follow the load" on: the reactor then only makes what the circuit wants.
[/ul]

[b]Temperatures.[/b]
[table=2]
[cell]480 K, 207 C   [/cell][cell]Coolant starts to flow.[/cell]
[cell]620 K   [/cell][cell]Alarm.[/cell]
[cell]680 K   [/cell][cell]Scram: the rods drop. The core is damaged by the shock.[/cell]
[cell]850 K   [/cell][cell]The core is being destroyed.[/cell]
[/table]
Without coolant it heats quickly. The interlock drops the rods if it still works. A ruined core explodes, wrecks the room, and can be welded and refuelled.

[b]Scram.[/b] The Scram toggle drops the rods. It will not reset until the core is under 560 K.

See [url=em_reactor]reactor trouble[/url]."""}
	o["dev_transformer"] = {"title": "Transformer", "cat": "Power", "order": 49, "device": "transformer", "links": ["dev_breaker", "circuits", "power_budget"], "body": """Feeds a second circuit from the first, one way, up to a limit you set (100 to 20000 W).

Use it to keep life support on its own circuit, so a short on the factory side cannot touch it. The second circuit has its own cables, generators and batteries; the transformer tops it up from the first.

It loses 3%, as heat. A transformer is switched with {key:alt_interact}. Both ports need cable. Both sides must be different circuits, or it says "Same circuit on both sides".

Status: "At its limit", "Input side has no power", "Nothing to carry"."""}
	o["dev_breaker"] = {"title": "Breaker", "cat": "Power", "order": 50, "device": "breaker", "links": ["dev_transformer", "circuits"], "body": """A switch between two circuits. It passes power both ways and trips if more than its limit goes through for 1.5 seconds. Up to 50 kW.

{key:interact} opens and closes it. Use it to join a base to a generator that you want to cut off, or to isolate a section. Its window has the limit.

Status: "Open circuit" when you opened it, "Tripped. Too much load" when it did."""}
	return o
