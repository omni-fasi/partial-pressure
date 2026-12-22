extends RefCounted
## Submarines: float, trim and blow; building a boat; docking; and the parts.
static func data() -> Dictionary:
	var o := {}
	o["sub_float"] = {"title": "Float, trim and blow", "cat": "Submarines", "order": 10, "links": ["dev_ballast_tank", "dev_helm", "dev_thruster", "sub_build", "em_sub_trouble", "hull_ratings"], "body": """A submarine floats because its sealed rooms and empty ballast tanks displace more water than the whole boat weighs. Everything else follows from that.

[b]Weight.[/b] Plates, machines (600 kg per m3 of machine) and cargo (2 kg an item). Water that gets inside counts too, and drags the boat down and to one side.

[b]Lift.[/b] The volume of every dry room, and of every ballast tank with air in it, times the density of the sea.

[b]The drydock sets it for you.[/b] When you launch, the yard melts lead into the keel so that a finished boat with dry rooms and half-full ballast tanks floats level and weightless. After that every litre is yours.

[b]Float.[/b] Weightless: it hangs where it is. The thrusters and depth hold do the rest.
[b]Sink.[/b] Flood ballast tanks. Water runs in through the valves at 0.4 m3 a second.
[b]Rise.[/b] Blow them. Compressed air from the pipe pushes the water out at 0.45 m3 a second. The air must be 30 kPa above the sea.
[b]Trim.[/b] If weight and lift are not in the same place, the boat tilts, up to 20 degrees. Fix it by moving cargo, or by changing which tanks you flood. The helm's trim pumps cancel a small imbalance by themselves.

[b]The price of depth.[/b] Every litre of water you blow out needs a litre of air at the pressure of the sea. Deeper means more gas per blow.
[table=3]
[cell][b]Depth[/b]   [/cell][cell][b]Sea[/b]   [/cell][cell][b]Full blows of one 2.5 m3 tank[/b][/cell]
[cell]30 m   [/cell][cell]403 kPa   [/cell][cell]19[/cell]
[cell]100 m   [/cell][cell]1107 kPa   [/cell][cell]6[/cell]
[cell]300 m   [/cell][cell]3118 kPa   [/cell][cell]1.8[/cell]
[cell]600 m   [/cell][cell]6134 kPa   [/cell][cell]0.5[/cell]
[/table]
That is from one 2 m3 gas tank at 100 bar, on high-pressure pipe. A 12 m3 tank gives six times as many. Plain pipe holds only 60 bar.
The helm shows "Full blows left". When it says 1, go up. Put a big air tank on the boat. With no air left the tanks pump themselves out on the battery: slow, but she comes home.

[b]Emergency blow.[/b] The helm's Emergency blow control blows every tank at once for 14 seconds. It works with no power as long as there is air.

[b]Crush.[/b] The weakest plate sets the boat's depth. The helm shows Hull margin in metres, and warns under 14. Past it the plates creak, then fail. See [url=hull_ratings]hull ratings[/url].

[b]Contact.[/b] Hitting the seabed or another boat above 1.1 m/s bends plates on both sides. Go slowly near things."""}
	o["sub_build"] = {"title": "Building a boat", "cat": "Submarines", "order": 20, "links": ["dev_sub_keel", "dev_helm", "dev_thruster", "dev_ballast_tank", "sub_float", "sub_dock"], "body": """A submarine is a small base with a motor. You build it in a drydock, on the seabed, with the same tools.

[b]1. Place a [url=dev_sub_keel]drydock marker[/url].[/b] It holds the hull in clamps 1.9 m above itself. The yard has its own cells and bottles: the boat's batteries charge to 70% and its tanks fill while it is still on the ways. A cable on the marker charges it right up.
[b]2. Build.[/b] Hull plates, a door, a window. Close every face. It is just a room.
[b]3. Fit.[/b] A [url=dev_helm]helm[/url], a [url=dev_thruster]thruster[/url] on the outside pointing fore and aft, a [url=dev_ballast_tank]ballast tank[/url] with an air pipe, and a battery. A [url=dev_sub_lamp]lamp[/url]. A gas tank for air.
[b]4. Pump out.[/b] Close the hull and the marker pumps every room dry by itself and fills it with air.
[b]5. Check.[/b] The marker shows the list: Hull sealed, Helm, Power, Thrust, Ballast, Weight. Launch when every line is green. Launching early works if you ask twice.

[b]Or pick a design.[/b] Set the marker to MINNOW or HERRING and it assembles a proven boat from your lockers: one part at a time, and it tells you what is short.
[ul]
MINNOW: one seat, two cells, steel. Good to about 75 m.
HERRING: a work boat, six cells, titanium. A drill on the bow, a cargo rack and a moon pool. Good to about 110 m.
[/ul]

[b]Rules.[/b]
[ul]
Moon pools and open hatches work on a boat. Use the pool guard to keep the sea out while diving.
Weight is the point. Titanium and composite plates weigh less than steel, and make the boat lighter to float.
Sealed volume is lift. If the check says "too heavy. Add sealed volume", add rooms.
Put the thrusters outside the hull.
[/ul]

[b]Power.[/b] A boat runs on its batteries. Moored at a base, they charge from the base's circuit."""}
	o["sub_dock"] = {"title": "Docking", "cat": "Submarines", "order": 30, "links": ["dev_dock_collar", "airlocks", "bends", "dev_helm"], "body": """Two docking collars, one on the base and one on the boat, mate. Equalise, open, walk through.

[b]Parts.[/b] A [url=dev_dock_collar]docking collar[/url] bolted around a pressure door on each. The door behind each collar is what you walk through.

[b]Approach.[/b] The collars feel each other at 7 m and pull the boat in, unless the pilot pulls harder. They line up and lock.

[b]Mating.[/b] The tunnel between them is pumped dry. The two rooms behind come to one pressure. The doors open. While mated the two circuits are joined and a moored boat charges at up to 6 kW from the base if there is power to spare.

[b]Pressure.[/b] Rooms within 45 kPa equalise by themselves. Over that, the helm or collar asks you first: equalise and open. A boat at 4 atm docked to a base at 1 atm is an airlock with no controller: equalising puts you through a 3 atm change. Mind the bends.

[b]Safety.[/b] The collar will not let you through if the gas in your blood would not like the pressure you would end up in.

[b]Casting off.[/b] Shuts both doors, then lets go."""}
	o["dev_sub_keel"] = {"title": "Drydock marker", "cat": "Submarines", "order": 100, "device": "sub_keel", "links": ["sub_build", "sub_float", "dev_helm", "dev_locker"], "body": """Starts a new submarine hull above this spot. Build on it exactly like a base, then cut it loose.

[b]Using.[/b] Place it on flat seabed with room for the hull: the marker checks the footprint and says what is in the way. The bow is towards the front of the marker.

[b]What it does.[/b]
[ul]
Holds the hull in clamps while you build.
Charges its batteries to 70% and fills its tanks, from its own cells and bottles. With a cable, up to 3 kW of shore power on top.
Tows in a boat that is dead or sunk, from anywhere. Press Haul in the nearest boat.
Pumps flooded rooms dry by itself, a few seconds after the hull is closed.
Builds one of the yard's own designs from your lockers.
Cuts the boat loose when the check list is clear.
[/ul]

[b]The list.[/b] Hull (sealed and dry), Helm, Power (a charged battery), Thrust (a thruster pushing fore and aft), Ballast (tanks with air), Weight (lead for the keel; too heavy means more sealed volume).

[b]Status.[/b] "No hull here". "Hull marked out above. Build on it". "Assembling, 40%". "Ready to launch". "Pumping Room 2 dry, 40%".

It can pull a boat within 22 m back into the clamps for repair."""}
	o["dev_helm"] = {"title": "Helm", "cat": "Submarines", "order": 101, "device": "helm", "links": ["sub_float", "dev_thruster", "dev_ballast_tank", "dev_sonar_station", "dev_drill_arm", "em_sub_trouble"], "body": """Drive from here. Sit with {key:interact}; the same key stands you up again. The boat only moves while someone sits.

[table=2]
[cell]{key:move_forward}, {key:move_back}   [/cell][cell]Ahead and astern. Pulling back cancels a cruise setting.[/cell]
[cell]{key:move_left}, {key:move_right}   [/cell][cell]Turn the boat left and right. There is no sideways: a boat turns, it does not strafe.[/cell]
[cell]{key:jump}, {key:crouch}   [/cell][cell]Climb and dive. Let go and the boat holds the depth it has.[/cell]
[cell]{key:sprint}   [/cell][cell]Full thrust. Without it the helm asks for 80%. Climb is half as fast again.[/cell]
[cell]{key:primary}   [/cell][cell]Run the drill arm, if the boat has one.[/cell]
[cell]{key:secondary}   [/cell][cell]Sonar ping. At most one every three seconds.[/cell]
[cell]{key:alt_interact}   [/cell][cell]Open the helm's settings window.[/cell]
[cell]Mouse   [/cell][cell]Look round the cabin. It does not steer.[/cell]
[/table]

The bar at the bottom of the helm screen lists the keys that apply to your boat. Moored at a base, hold a direction for a moment to cast off, or use Cast off in the window.

[b]Switches.[/b] These are also what logic sets to fly the boat.
[ul]
Hold depth: holds the depth you choose with thrusters and ballast. While you climb or dive it follows you, and it holds where you stop.
Hold heading: the same for the compass.
Cruise: a throttle from minus 100 to 100%.
Silent running: 30% thrust, half the turn and half the climb, and less noise.
Hold position when nobody steers: it stays over its spot in the current.
Trim pumps: cancels a small tilt.
Blow air into the moon pool while diving: keeps the sea out of a pool room as you go down.
Sonar ping. Emergency blow. Cast off, when docked.
[/ul]

[b]Readouts.[/b] Depth, Speed, Hull margin (m), Ballast %, Climb, Heading, Above the seabed, Nose up, List to starboard, Weakest plate ("bow window"), Blowing air and Full blows left, Net lift, Water aboard, Batteries, Thrusters, Noise.

[b]Speeds.[/b] The depth control climbs at up to 1.6 m a second. The boat turns at 24 degrees a second. Tilt stops at 20.

60 W. Under 14 m of hull margin, a warning. Under 3 m above the seabed, a warning. Under 1 full blow of air, a warning."""}
	o["dev_thruster"] = {"title": "Thruster", "cat": "Submarines", "order": 102, "device": "thruster", "links": ["dev_thruster_large", "sub_float", "dev_helm", "power_budget"], "body": """Mounts outside the hull. Pushes the way it does not face.

1500 W for 13 kN at full throttle, and 4 W on standby. Astern it is 80% as strong. The helm asks for thrust from -100% to 100%. The draw rises faster than the push: half throttle costs a little over a third of full power. A boat needs thrust fore and aft or the launch check refuses.

Thrusters are priority 2: when power is short, they are shed first, and the helm and lamps stay on. Check the batteries before you dive.

[b]Status.[/b] "Low power". "Astern". Readouts: throttle, thrust in kN, draw."""}
	o["dev_thruster_large"] = {"title": "Main drive", "cat": "Submarines", "order": 103, "device": "thruster_large", "links": ["dev_thruster", "power_budget"], "body": """For hulls that carry a crew and a grudge. 7000 W for 70 kN.

Five times the thrust of the small thruster for under five times the power. Two on a big boat. It needs a battery bank, not a battery."""}
	o["dev_ballast_tank"] = {"title": "Ballast tank", "cat": "Submarines", "order": 104, "device": "ballast_tank", "links": ["sub_float", "dev_helm", "dev_tank_gas"], "body": """Floods to sink, blows with compressed air to rise. Blowing costs more air the deeper you are.

2.5 m3. Mounts outside the hull. An air pipe goes to the low port.

[b]Modes.[/b] Helm (the pilot decides), Shut (the valves are closed and it keeps what it holds, at any depth), Flood, Blow.

[b]Blowing[/b] needs air 30 kPa above the sea. Otherwise: "Air is at 3.2 bar, the sea at 4.0 bar".

[b]Status.[/b] "Flooding". "Blowing". "Blown dry". "Full". "Pumping, out of air". "Holed. Weld it". "Valves shut".

Readouts: water in it, air pipe, sea, full blows left, air used. 120 W.

Give it a real air tank and keep the air topped up: a pump on the base's air, a bottle station on the boat. See [url=sub_float]float, trim and blow[/url]."""}
	o["dev_dock_collar"] = {"title": "Docking collar", "cat": "Submarines", "order": 105, "device": "dock_collar", "links": ["sub_dock", "panel_door", "airlocks", "circuits"], "body": """One on the base, one on the boat. Mate them, equalise, walk through.

It bolts around a pressure door from outside. It needs a pressure door behind it, or it says so. With no power it has a short reach: "No power. Short reach".

[b]Phases.[/b] Free, Mated, Open, Letting go. The boat's collar leads, the other only mirrors it.

[b]Controls.[/b] Open by itself when pressures are close (within 45 kPa). Equalise and open. Cast off.

[b]Readouts.[/b] The pressure behind this collar and behind the other, power coming in.

The shut collar holds 10500 kPa, so the door behind it never limits the boat. 50 W, up to 40 kW passed through. See [url=sub_dock]docking[/url]."""}
	o["dev_sub_lamp"] = {"title": "Hull lamp", "cat": "Submarines", "order": 106, "device": "sub_lamp", "links": ["dev_light_flood", "sea_hunters"], "body": """Forward light. 120 W, seven times a wall lamp. Brightness is in the window.

Use it below 100 m. Remember that some things come to light: see [url=sea_hunters]hunters[/url]. A silent-running boat should have its lamp off."""}
	o["dev_drill_arm"] = {"title": "Drill arm", "cat": "Submarines", "order": 107, "device": "drill_arm", "links": ["dev_locker_large", "sub_build", "power_budget"], "body": """Mines from the helm. Ore goes to the nearest cargo rack aboard. 2200 W.

Hold {key:primary} while sitting at the helm. It cuts four times as hard as a hand cutter, and reaches 2.6 m. With an outcrop in reach it eats that. Otherwise it digs the seabed under the bit at one lump every six seconds.

[b]Status.[/b] "Ready". "Cutting ilmenite". "Digging seabed". "Nothing in reach. Bring the bit to the rock". "No room in the cargo racks".

It is loud. See [url=sea_hunters]hunters[/url]. Put a cargo rack on the boat first."""}
	return o
