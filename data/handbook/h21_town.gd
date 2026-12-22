extends RefCounted
## Haldane, the sunken town: what is there, how its power comes back, the gassed rooms, and the forward base in dormitory A.
static func data() -> Dictionary:
	var o := {}
	o["town_haldane"] = {"title": "Haldane", "cat": "Deep", "order": 270, "links": ["town_power", "town_gas", "town_base", "finds_plans"], "body": """Northline Mining's town for its divers, built in 1971 on the plain at the foot of the slope, about 250 m down. In April 1976 the north well blew gas up through the power house floor. The town was closed and left that August. The sea has had it since.

Eight modules stand on legs over the silt. Two dormitories, the mess hall, the workshop and the power house stand along a tram tube; administration, the materials lab and the dock office stand apart from it. There is a broken greenhouse and a dry dock with the wreck of the town tender. Loose modules lie where the blowout or the years left them.

[b]Getting about.[/b] Nobody walked here. Divers pulled themselves along hand lines, and most of the stakes still stand. A board on a stake names the module its line leads to.

[b]Finding it.[/b] Look for the power house stack: a red strobe that KESTREL's crew hung on it flashes every three seconds, high over the plain. With the power back, the few lamps that still work stain the water and show from a long way off.

[b]What is worth the trip.[/b] Drawings in three plan chests: the remote vehicle (workshop), the seabed reactor (power house) and syntactic composite (materials lab). Data tapes in lockers, desks and the records room. Wire, parts and electronics in the stores. Salvage everywhere.

Most of the town is flooded. A few upper floors still hold gas. Read [url=town_gas]Gas in the old rooms[/url] before you put your head into one."""}
	o["town_power"] = {"title": "Haldane's power", "cat": "Deep", "order": 271, "links": ["town_haldane", "dev_breaker", "dev_door_actuator", "dev_battery_bank"], "body": """The power house ran on hot water from the south well. KESTREL's crew took parts out of the turbine set for their own pumps, so it needs mending.

[b]1. The well valve.[/b] On the well head east of the power house. Open it and hot water reaches the turbine set.
[b]2. The turbine set.[/b] Three repairs, in any order you have the stock for:
[table=2]
[cell]Main bearing   [/cell][cell]4 mechanical parts[/cell]
[cell]Exciter board   [/cell][cell]2 electronics[/cell]
[cell]Stator windings   [/cell][cell]6 copper wire[/cell]
[/table]
Mended and fed, it makes about 8 kW into the plant battery. The power house lights come on first.
[b]3. The main cable.[/b] It runs from the power house along the lane between the modules, on low trestles. A mast came down on it and burnt it through. Follow the cable to the mast and weld it, or nothing beyond gets power.
[b]4. Breakers.[/b] Every building has its own breaker outside, beside its way in, all left open in 1976. Close one and whatever lamps that building has left come on. The one on the power house runs the outside lamps and the tram tube.

With power, the materials lab's door actuator lets go of its door and opens it."""}
	o["town_gas"] = {"title": "Gas in the old rooms", "cat": "Deep", "order": 272, "links": ["room_air", "em_co2", "em_hydrogen", "town_base"], "body": """When the town flooded, some upper floors kept a bubble under the ceiling. You get in from the flooded floor below, up a ladder through an open hatch. The readout of the air around you shows the room as soon as your head is out of the water.

[table=3]
[cell][b]Room[/b]   [/cell][cell][b]What is in it[/b]   [/cell][cell][b]Breathable[/b][/cell]
[cell]Dormitory A, upper floor   [/cell][cell]Old heliox, thin and stale   [/cell][cell]No. Oxygen too low[/cell]
[cell]Dormitory B, upper floor   [/cell][cell]Well gas thinned with air   [/cell][cell]No. CO2 kills in a few breaths[/cell]
[cell]Records room, administration   [/cell][cell]The north well's gas: CO2, helium, hydrogen   [/cell][cell]No. Nothing to breathe, and it burns[/cell]
[/table]

Keep the helmet on. Nothing in these rooms needs it off. Do not weld or cut in the records room: the hydrogen is well past the point where a spark matters."""}
	o["town_base"] = {"title": "A base in dormitory A", "cat": "Deep", "order": 273, "links": ["town_power", "dev_room_vent", "dev_gas_regulator", "dev_tank_gas_large", "heliox"], "body": """KESTREL's crew set up dormitory A's upper floor as a place to sleep near the town. Two room vents on the wall are fed from a heliox bank outside through a regulator. There are bunks, a locker of stores, a lime scrubber, an air monitor and a floor pump.

[b]Before the gas.[/b] One window upstairs is torn. While it is open, gas blown into the room leaves through it and the bank empties into the sea. Weld the window first.
[b]Power.[/b] Get the power house running and close dormitory A's breaker. The vents start at once: they push the water down through the floor hatch until the room is dry to the floor. It takes a while.
[b]Then.[/b] Shut the floor hatch once the water is down, run the floor pump for what is left, and keep an eye on the CO2: the scrubber needs soda lime.

The bank holds enough to blow the room dry about once and a half. Do not waste it."""}
	return o
