extends RefCounted
## The three machines that go looking for you, or put you right afterwards: ROV dock, sonar mast, recompression chamber.
static func data() -> Dictionary:
	var o := {}
	o["explore_machines"] = {"title": "Exploring from the base", "cat": "Machines", "order": 150, "links": ["dev_sonar_mast", "dev_rov_dock", "dev_recompression_chamber", "gear_way_home", "prog_blueprints"], "body": """Three big machines make far trips shorter and safer. Each needs a blueprint.

[ul]
[url=dev_sonar_mast]Sonar mast[/url]: where to go. Finds wrecks, caves and caches by itself and puts them on the map.
[url=dev_rov_dock]ROV dock[/url]: what is there. Send a camera first, in water you cannot stand yet.
[url=dev_recompression_chamber]Recompression chamber[/url]: the way back. Treats the bends in minutes.
[/ul]

Build the mast first if you do not know where to go, the chamber first if you keep coming home aching."""}
	o["dev_rov_dock"] = {"title": "ROV dock", "cat": "Machines", "order": 151, "device": "rov_dock", "links": ["explore_machines", "moon_pools", "dev_sonar_mast", "making_things"], "body": """A camera with lamps, a claw and a basket, on 150 m of tether. Pressure, cold and bad water mean nothing to it, and it fits where you do not.

[b]Setting up[/b]
Stand it on the seabed, or in a room with a moon pool. It charges in its cradle at 560 W. A full battery flies for a quarter of an hour, half that at full thrust.

[b]Flying[/b]
{key:interact} takes the controls and hands them back. Steer with the mouse and the swimming keys.
[ul]
{key:primary}, held: claw. Loose items, open cases, notes, ore. Six slots in the basket.
{key:secondary}, held: scan, up to 14 m.
{key:alt_interact}: the winch reels it in along its tether.
[/ul]
Fly up to the dock or let the winch do it. The catch goes into your pockets, and what does not fit into the landing tray. Sealed plans need a diver.

[b]The tether[/b]
It wraps round rock, and every bend costs length. The console warns when it is taut. Full thrust against a taut tether parts it in a few seconds.

A lost ROV sinks and blinks. Its mark is on your compass. Swim out, pick it up, and put it back in the cradle. If it lies too deep, the fabricator makes another.

With a low battery the winch brings it home by itself, if the dock has power."""}
	o["dev_sonar_mast"] = {"title": "Sonar mast", "cat": "Machines", "order": 152, "device": "sonar_mast", "links": ["explore_machines", "dev_sonar_station", "dev_rov_dock", "prog_blueprints"], "body": """Listens to the seabed 600 m round. 400 W. Stands on open seabed, seven metres tall.

Every 30 seconds it sweeps once, and the nearest three places you do not know yet go on the map as a question mark in a ring. The next three follow with the next sweep. When a sweep is silent, there is nothing new in range.

{key:alt_interact} at its cabinet opens the map.

It hears that something is there, not what is inside. Go and look, or send the [url=dev_rov_dock]ROV[/url]. A second mast 800 m on hears the next stretch."""}
	o["dev_recompression_chamber"] = {"title": "Recompression chamber", "cat": "Pressure", "order": 153, "device": "recompression_chamber", "links": ["bends", "em_bends", "saturation", "explore_machines"], "body": """For one diver with the bends. Pressure squeezes the bubbles small, then comes off slowly enough for the gas to leave through your lungs.

[b]It needs[/b]
[ul]
A dry room.
Power: 300 W while pressing, 140 W after that.
Air or oxygen on the gas pipe, at any pressure. Oxygen works faster. Air reaches deeper, for bad cases.
[/ul]

[b]Treatment[/b]
Lie down with {key:interact}. The chamber reads your tissues and sets the pressure and the stops. The stairs on the panel are the way up, with the minutes on each step. A light case takes a minute or two. The deeper and longer you were down, the longer it takes.

Hold {key:primary} to doze: time runs fast until you let go, and stops by itself if anything goes wrong.

[b]Getting out early[/b]
The first press warns, the second opens the hatch. Whatever is still in your blood comes out as bubbles.

If the power fails the pressure is held, but nothing cleans the air. Fix the power, or get out in good time."""}
	return o
