extends RefCounted
## Sea life: what lives where, what is food, what hunts, and what to do about it.
static func data() -> Dictionary:
	var o := {}
	o["sea_fish"] = {"title": "Fish", "cat": "Sea life", "order": 10, "links": ["dev_galley", "sea_schools", "sea_hunters", "fd_hour"], "body": """Four fish you can eat. The scanner names them and the handbook remembers them.

[table=4]
[cell][b]Fish[/b]   [/cell][cell][b]Where[/b]   [/cell][cell][b]Food[/b]   [/cell][cell][b]Note[/b][/cell]
[cell]Rust perch   [/cell][cell]Shelf, in the weed   [/cell][cell]1 meal   [/cell][cell]Trusts anything that moves slowly. A mistake.[/cell]
[cell]Ledge bass   [/cell][cell]Shelf, slope   [/cell][cell]2 meals   [/cell][cell]Keeps one ledge and patrols it. Comes over to look at lamps.[/cell]
[cell]Sail ray   [/cell][cell]Shelf, slope   [/cell][cell]3 meals   [/cell][cell]Nearly three metres across and afraid of everything. Glides on the tide.[/cell]
[cell]Rattail   [/cell][cell]Slope to trench   [/cell][cell]1 meal   [/cell][cell]Hangs head down over the mud and waits for things to die. Watery, but food.[/cell]
[/table]

Spear them with the speargun. Raw fish is 10 points of food and a one-in-three chance of being sick. Cook it in a [url=dev_galley]galley[/url]: 38 points. A bass is worth two."""}
	o["sea_schools"] = {"title": "Schools", "cat": "Sea life", "order": 20, "links": ["sea_fish", "sea_hunters"], "body": """Hundreds of small fish that move as one. They are not food and not a threat.

[b]Shelf shiner.[/b] Swims in hundreds. When the school balls up and goes quiet, look behind you.
[b]Reef chromis.[/b] Sleeps in the coral, argues all day.
[b]Lampfish.[/b] Each one carries its own light, so that from below there is no shadow. Common on the plain and in the trench.

Schools are the most reliable sign of what else is near. They bolt before a hunter arrives."""}
	o["sea_crabs"] = {"title": "Crabs", "cat": "Sea life", "order": 30, "links": ["dev_thermo_vent", "dev_vent_collector"], "body": """Two crabs, one useful. Neither is a danger to you.

[b]Ballast crab.[/b] Wedges itself under rocks when the tide runs. Mostly shell. Not worth the work.
[b]Vent crab.[/b] Blind. Feels heat through its back and stays on the right side of boiling. Where it stops, so should you.

Vent crabs are the cheapest vent finder there is. Where they gather, the water is warm. Follow them to a place for a [url=dev_thermo_vent]generator[/url]."""}
	o["sea_jellies"] = {"title": "Jellies", "cat": "Sea life", "order": 40, "links": ["sea_hunters"], "body": """Two jellies. You can ignore one and should go around the other.

[b]Bell jelly.[/b] Drifts with the tide. Its sting does not reach through a suit.
[b]Crown jelly.[/b] Flashes when something touches it, to call whatever eats the thing that touched it. Go around.

The crown jelly is not dangerous. The thing it calls is."""}
	o["sea_sitter"] = {"title": "Lantern sitter", "cat": "Sea life", "order": 50, "links": ["sea_hunters", "dev_light_flood"], "body": """Sits on the bottom and lets dinner come to the light. A small green light that does not move is not a lamp. Keep three metres off.

60 health. One meal, if you can get it. Found on the plain, the wall and the trench.

Do not swim to a light you did not put there."""}
	o["sea_drover"] = {"title": "Drover", "cat": "Sea life", "order": 60, "links": ["sea_hunters", "dev_sonar_station"], "body": """Twenty-six metres of filter. Heard minutes before it is seen. Follows the slope between feeding grounds and does not mind company.

5000 health, no interest in you. Do not park a submarine across its path. Do not put a base on the slope where it walks. The sonar hears it long before you do."""}
	o["sea_courser"] = {"title": "Grey courser", "cat": "Sea life", "order": 70, "links": ["sea_hunters", "dev_light_flood", "dev_sub_lamp"], "body": """Curious first, hungry second. Circles closer each round. Shine a lamp in its face or hit it, and it leaves.

Nearly three metres. 150 health. It is a threat to divers and hulls.

[b]What to do.[/b] Carry a lamp. Do not wait for it to get close. A flare is better than a lamp. A speargun is better than neither. Four meals on one, if it comes to that."""}
	o["sea_harker"] = {"title": "Harker", "cat": "Sea life", "order": 80, "links": ["sea_hunters", "dev_auto_miner", "dev_thruster", "dev_light_flood"], "body": """No eyes. Two drums behind the jaw. Comes to tools, engines, running machines and warm lamps. A still diver in the dark is not there. Will not cross a burning flare.

280 health. It hunts by sound. A cutter, a scooter, a drill arm, a thruster at full, a miner left running, all of them call it.

[b]What to do.[/b]
[ul]
Stop. Silence your tools, drop your lamp, hold still. It loses you.
Light a flare between you and it. It will not cross.
In a boat: silent running. Engines off.
Do not run a miner or floodlight at a site you cannot see from inside.
[/ul]"""}
	o["sea_tenant"] = {"title": "The tenant", "cat": "Sea life", "order": 90, "links": ["sea_hunters", "dev_helm", "deep_tiers"], "body": """Length not established. The lamps along its side go out before it strikes. Stopping the engines has worked. It was here before the station.

6000 health. You cannot fight it. You can stop making noise.

Do not go looking."""}
	o["sea_hunters"] = {"title": "Living with hunters", "cat": "Sea life", "order": 100, "links": ["sea_courser", "sea_harker", "sea_tenant", "sea_drover", "sea_sitter", "sea_jellies", "dev_sonar_station", "dev_helm"], "body": """Most of the sea ignores you. A few things do not.

[b]They notice noise and light.[/b] Every machine you run makes some. Tools, scooters and engines make most. A warm lamp in the dark is a signal flare. A still diver with no light is nobody.

[table=3]
[cell][b]Thing[/b]   [/cell][cell][b]Notices[/b]   [/cell][cell][b]Counter[/b][/cell]
[cell][url=sea_courser]Courser[/url]   [/cell][cell]You, up close   [/cell][cell]Lamp in its face, a flare, a hit[/cell]
[cell][url=sea_harker]Harker[/url]   [/cell][cell]Tools, engines, running machines, warm lamps   [/cell][cell]Stop. Flare. Silent running[/cell]
[cell][url=sea_tenant]The tenant[/url]   [/cell][cell]Engines   [/cell][cell]Stop them[/cell]
[cell][url=sea_sitter]Sitter[/url]   [/cell][cell]Things that come to its light   [/cell][cell]Keep three metres off[/cell]
[cell][url=sea_drover]Drover[/url]   [/cell][cell]Nothing   [/cell][cell]Stay out of its way[/cell]
[/table]

[b]Hull.[/b] A hunter rams a hull: it damages the nearest outer plates. Keep spare plates, a welder and the doors shut.

[b]Boats.[/b] Silent running cuts noise, and some thrust. Use it when the sonar shows something large and slow near you. See [url=dev_helm]helm[/url].

[b]Flares.[/b] A flare burns for two minutes. Some things dislike it. Carry five.

[b]Warning.[/b] The sonar hears hunters. A passive station hears them without being heard. See [url=dev_sonar_station]sonar station[/url]."""}
	return o
