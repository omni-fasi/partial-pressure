extends RefCounted
## Pressure: the one real choice of the game, moon pools, airlocks, the bends, and every panel type.
static func data() -> Dictionary:
	var o := {}
	o["one_atm_vs_ambient"] = {"title": "One atmosphere or ambient", "cat": "Pressure", "order": 10, "links": ["moon_pools", "hull_ratings", "airlocks", "bends", "saturation", "narcosis"], "body": """You choose what pressure to live at. Everything else follows.

[table=3]
[cell][b][/b]   [/cell][cell][b]One atmosphere[/b]   [/cell][cell][b]Ambient pressure[/b][/cell]
[cell]Air inside   [/cell][cell]Normal air, 101 kPa   [/cell][cell]Whatever you pipe in, at sea pressure[/cell]
[cell]The hull carries   [/cell][cell]The whole ocean: 10 kPa per metre   [/cell][cell]Almost nothing[/cell]
[cell]Floor   [/cell][cell]Sealed. Hatches and airlocks   [/cell][cell]Moon pool: open to the sea[/cell]
[cell]Going outside   [/cell][cell]Airlock, then a normal dive   [/cell][cell]Swim out of the floor[/cell]
[cell]Gas   [/cell][cell]Air is fine to any depth   [/cell][cell]Needs trimix below about 30 m[/cell]
[cell]Your body   [/cell][cell]Does not soak up gas   [/cell][cell]Saturates in about four days. Going up needs hours[/cell]
[cell]Going deeper   [/cell][cell]Stronger hull   [/cell][cell]More helium[/cell]
[cell]Leaks   [/cell][cell]Breach at depth is violent   [/cell][cell]A hole lets gas out slowly[/cell]
[/table]

[b]One atmosphere.[/b] Plates, doors and windows are rated in kPa of difference. At 40 m your room is at 101 kPa and the sea outside at 504. Steel plate holds 560. See [url=hull_ratings]hull ratings[/url]. Every opening needs an [url=airlocks]airlock[/url] and every airlock costs power.

[b]Ambient.[/b] Room pressure equals sea pressure at the floor. A [url=moon_pools]moon pool[/url] stays open and the water stays in the pool, as long as you keep the room at pressure. At 30 m that is 403 kPa. On air it is poison: 318 kPa of nitrogen, 85 kPa of oxygen. You must mix a lean gas. See [url=trimix]trimix[/url].

[b]Living at ambient.[/b] Your tissues fill up to the base's pressure in a few game days. After that, every metre up is a debt. See [url=saturation]living at depth[/url]. Do not step into the sea at 1 atm from a base at 3.

[b]The usual path.[/b] Start at one atmosphere on the shelf with steel. Move to ambient at depth for the helium, titanium and cheap hull. Keep an airlock between the two."""}
	o["moon_pools"] = {"title": "Moon pools", "cat": "Pressure", "order": 20, "links": ["panel_moonpool", "one_atm_vs_ambient", "dev_room_vent", "dev_wall_monitor", "dev_airlock_panel", "em_moon_pool_lost"], "body": """A moon pool is a hole in the floor. Air sits on top of the water. It is open, so you can leave by diving through it, and the room is at the sea's pressure.

[b]The rule.[/b] The water in the pool stays where it is as long as the room's gas pressure equals the sea pressure at the floor. The air monitor reads this as Sea at floor level. Hold the pressure there and the pool is calm.
[ul]
Room pressure above the sea: air bubbles out through the pool and you lose gas.
Room pressure below the sea: water rises into the room. A puddle of 9 cm is normal.
Far below: the room floods.
[/ul]

[b]You cannot have a moon pool at one atmosphere.[/b] The sea would squash the air into a fraction of the room and flood the rest. A moon pool room must be at ambient pressure.

[b]Building one.[/b]
[ul]
Seal the room, with a moon pool plate in the floor and hull everywhere else.
Pipe in a gas that suits the depth. See [url=trimix]trimix[/url].
Put an [url=dev_room_vent]active vent[/url] in the wall, mode Fill room, target a little over the sea pressure at the floor (0.02 bar).
Hang an [url=dev_wall_monitor]air monitor[/url]. Read Sea at floor level, set the vent to match.
[/ul]

The sample program "Hold a moon pool through the tide" on the logic controller does this for you.

[b]What breaks it.[/b] A leak anywhere in the room. A flooded pipe. The gas running out. If the room fills with water, the machines in it stop. See [url=em_moon_pool_lost]moon pool lost[/url].

[b]Rooms that join.[/b] A room above a moon pool room, with an open frame or a hatch between, shares its gas and its pressure. Keep sleeping quarters on a separate loop, with a door."""}
	o["hull_ratings"] = {"title": "How deep each plate goes", "cat": "Pressure", "order": 30, "links": ["one_atm_vs_ambient", "panel_hull", "panel_hull_ti", "panel_hull_syn", "panel_window", "panel_door", "panel_door_ti", "panel_hatch_ti", "em_flooding"], "body": """A plate is rated in kPa of pressure difference. At one atmosphere inside, difference is 10.06 kPa per metre of depth.

[table=4]
[cell][b]Plate[/b]   [/cell][cell][b]Rating[/b]   [/cell][cell][b]Depth at 1 atm[/b]   [/cell][cell][b]Tier[/b][/cell]
[cell][url=panel_window]Acrylic window[/url]   [/cell][cell]460 kPa   [/cell][cell]45 m   [/cell][cell]0[/cell]
[cell][url=panel_hull]Steel hull[/url]   [/cell][cell]560 kPa   [/cell][cell]55 m   [/cell][cell]0[/cell]
[cell][url=panel_door]Door[/url], [url=panel_hatch]hatch[/url]   [/cell][cell]900 kPa   [/cell][cell]89 m   [/cell][cell]0[/cell]
[cell][url=panel_window_ti]Deep viewport[/url]   [/cell][cell]2550 kPa   [/cell][cell]253 m   [/cell][cell]1[/cell]
[cell][url=panel_hull_ti]Titanium hull[/url]   [/cell][cell]2650 kPa   [/cell][cell]263 m   [/cell][cell]1[/cell]
[cell][url=panel_door_ti]Titanium door[/url], [url=panel_hatch_ti]titanium hatch[/url]   [/cell][cell]2650 kPa   [/cell][cell]263 m   [/cell][cell]1[/cell]
[cell][url=panel_hull_syn]Composite hull[/url]   [/cell][cell]10200 kPa   [/cell][cell]1000 m   [/cell][cell]2[/cell]
[/table]

Inside a base at ambient, the difference is nothing. The difference across a 2.5 m cell is 25 kPa, from the sea at the top to the sea at the floor.

[b]Stress.[/b] The stress ratio is difference divided by rating.
[ul]
Under 0.8: nothing.
Over 0.8: the hull creaks. It is telling you.
Over 1.0: it takes damage, faster the further over.
Under 0.6 health: it leaks.
At zero: it ruptures. A hole 55% of the face, and the room fills.
[/ul]

Lower pressure inside also counts: draining a room to 1 atm at 60 m puts 603 kPa on every steel plate in it. That is over 560. Do the sum before you pump.

[b]Margins.[/b] Quakes hurt plates that already carry most of their rating. Keep 25% in hand. A submarine's helm shows a hull margin in metres: the depth you can still go before the weakest plate starts to suffer.

Steel doors and hatches are the weak link of a deep one-atmosphere base: 900 kPa is 89 m. Titanium ones match the titanium hull at 263 m. A composite hull goes deeper than any door does, so below 263 m keep the doors on the ambient side."""}
	o["bends"] = {"title": "The bends, and how to plan an ascent", "cat": "Pressure", "order": 40, "links": ["saturation", "airlocks", "narcosis", "gas_n2", "em_bends", "dev_recompression_chamber", "dev_airlock_panel"], "body": """Gas dissolves in you under pressure and comes out as bubbles if you rise too fast. The model has three tissues.

[table=3]
[cell][b]Tissue[/b]   [/cell][cell][b]Half-time[/b]   [/cell][cell][b]Role[/b][/cell]
[cell]Fast   [/cell][cell]1.5 min   [/cell][cell]Fills in a short dive. Empties fast.[/cell]
[cell]Medium   [/cell][cell]6 min   [/cell][cell]Limits most dives.[/cell]
[cell]Slow   [/cell][cell]20 min   [/cell][cell]Limits living at depth. Takes about 100 minutes to fill.[/cell]
[/table]

That is how fast gas goes in. It leaves 24 times faster, as long as you have no bubbles: bubbles block the way, and then it leaves no faster than it came. Coming up too fast costs you time as well as health.

Helium moves 2.65 times faster than nitrogen. Times here are game minutes. A day is 24.

[b]The limit.[/b] Each tissue can hold a given amount at each pressure: M = A + pressure / B. Over it, bubbles form. The suit calls it "Bubbles forming" and tells you the depth to go back to. The ratio of what you hold to what you can is the Supersaturation. Over 1.0 is trouble. Over 1.15 is serious.

[b]Symptoms.[/b] They build slowly while you are over, faster the more over you are. Under 0.45 they are pain and slow limbs. Above that you lose health. They fade on their own once you are under pressure again. Oxygen-rich gas speeds this up.

[b]No-stop times.[/b] A dive on air that you can come straight up from, with a fresh body.
[table=4]
[cell][b]Depth[/b]   [/cell][cell][b]Time[/b]   [/cell][cell][b]Depth[/b]   [/cell][cell][b]Time[/b][/cell]
[cell]10 m   [/cell][cell]no limit   [/cell][cell]30 m   [/cell][cell]10 min[/cell]
[cell]15 m   [/cell][cell]32 min   [/cell][cell]35 m   [/cell][cell]7 min[/cell]
[cell]20 m   [/cell][cell]20 min   [/cell][cell]40 m   [/cell][cell]5 min[/cell]
[cell]25 m   [/cell][cell]14 min   [/cell][cell]50 m   [/cell][cell]3 min[/cell]
[/table]
Longer than that and you owe a stop. The suit's Stay below warning tells you where, and "Clear in" how long.

[b]Dives with stops.[/b] Total ascent time, stops included, swimming up at about 1 m a second.
[table=3]
[cell][b]Dive[/b]   [/cell][cell][b]Bottom time[/b]   [/cell][cell][b]Ascent[/b][/cell]
[cell]Air, 30 m   [/cell][cell]20 min   [/cell][cell]1.0 min[/cell]
[cell]Air, 40 m   [/cell][cell]15 min   [/cell][cell]1.2 min[/cell]
[cell]Air, 40 m   [/cell][cell]30 min   [/cell][cell]2.0 min[/cell]
[cell]Trimix 17/40, 60 m   [/cell][cell]10 min   [/cell][cell]1.9 min[/cell]
[cell]Trimix 17/40, 60 m   [/cell][cell]30 min   [/cell][cell]2.7 min[/cell]
[cell]Trimix 12/58, 90 m   [/cell][cell]10 min   [/cell][cell]3.1 min[/cell]
[cell]Trimix 12/58, 90 m   [/cell][cell]20 min   [/cell][cell]3.7 min[/cell]
[/table]
That gas has to be in your cylinders. Or do the stops in a base or a boat: the time passes while you work or drive.

A cabin or base held at the pressure you dived to owes you nothing until you leave it.

[b]Plan.[/b]
[ul]
Know your depth and time before you go.
Stop where the suit says. Do not argue.
If bubbles form, go back down to the depth the suit names and wait there. Then come up again.
A hard suit keeps you at 1 atm and avoids all of this.
[/ul]

[b]Airlocks.[/b] An [url=dev_airlock_panel]airlock controller[/url] lets the pressure off only as fast as your blood allows, and shows the time left. The higher the pressure of your cabin or base, the shorter the wait. Back from 230 m it is about 2 minutes into a room at 3.4 bar."""}
	o["saturation"] = {"title": "Living at depth", "cat": "Pressure", "order": 50, "links": ["bends", "one_atm_vs_ambient", "moon_pools", "trimix", "airlocks"], "body": """If you stay at depth long enough your slowest tissue fills completely. After that, more time makes no difference to the ascent, but the ascent is as long as it is going to be.

[b]How long.[/b] Fast tissue in 8 minutes, medium in 30, slow in 100: four game days. A nap does not fill you. A week does.

[b]What it costs to leave.[/b] Time at the stops, living on air, to get from a saturated base to the surface:
[table=3]
[cell][b]Base depth[/b]   [/cell][cell][b]First ceiling[/b]   [/cell][cell][b]Total ascent[/b][/cell]
[cell]10 m   [/cell][cell]none   [/cell][cell]0[/cell]
[cell]15 m   [/cell][cell]4 m   [/cell][cell]0.7 min[/cell]
[cell]20 m   [/cell][cell]7 m   [/cell][cell]1.2 min[/cell]
[cell]30 m   [/cell][cell]14 m   [/cell][cell]2.1 min[/cell]
[cell]40 m   [/cell][cell]22 m   [/cell][cell]2.9 min[/cell]
[/table]
Deeper takes longer. In a room the suit gives the ceiling as a pressure: "Stay above 2.5 bar. Clear in 1:32". The number counts down while you wait.

[b]Staying safe.[/b] The rule of thumb: a base at 10 m on air is free to leave. Beyond that, leave through an [url=airlocks]airlock[/url]. It brings you up as fast as your blood allows.

[b]An ambient base also has to mind its own gas.[/b] The mix must be right for the depth, not just breathable: see [url=trimix]trimix[/url]. A room with a moon pool leaks. Your supply must outlast the leak."""}
	o["airlocks"] = {"title": "Airlocks", "cat": "Pressure", "order": 60, "links": ["dev_airlock_panel", "panel_door", "panel_hatch", "dev_door_actuator", "one_atm_vs_ambient", "bends"], "body": """An airlock is a small room with two doors. One door is shut when the other is open, so the pressures never meet.

[b]Building.[/b]
[ul]
A sealed room of one to four cells.
At least two doors or hatches, one to each side.
An [url=dev_airlock_panel]airlock controller[/url] on the wall. It has its own pump.
Power.
[/ul]

[b]Going out.[/b] The lock shuts both doors, floods through a valve until the pressure is the sea's, and opens the outer door. You swim away.
[b]Coming in.[/b] The lock shuts, pumps its water overboard, lets air in from your side until the pressure matches, and opens the inner door.

[b]Interlocks.[/b]
[ul]
One door at a time, if the setting is on.
It slows down for loaded blood: "Easing the pressure for your blood", with the time left. Stay on your bottle until the door opens.
It will not open with your helmet off onto water.
A leak shows as "Not getting anywhere".
The emergency release frees every lock and works without power.
[/ul]

[b]When the pressures are the same.[/b] Between a base and a moon-pool room at ambient pressure you do not need a lock. A pressure door is enough.

[b]By hand.[/b] Without a controller: close the inner door, open the hatch on the floor, let the room flood, wait, go through. To return, close the hatch and run the bilge pump. Add air with a vent. A door actuator with an interlock will refuse to open against 6 kPa or water."""}
	# ---- panels
	o["panel_hull"] = {"title": "Steel hull plate", "cat": "Building", "order": 100, "links": ["hull_ratings", "building_rules", "panel_hull_ti", "panel_window"], "panel": "hull", "body": """Welded steel. Holds a one-atmosphere room down to 55 m. The cheapest way to keep the sea out.

Rating 560 kPa. It creaks at 450. Past 560 it takes damage. Weld it and it comes back to full.

Use for: the shelf, small rooms, anywhere the sea does not push much. An ambient base can use steel at any depth, as long as it stays at ambient."""}
	o["panel_hull_ti"] = {"title": "Titanium hull plate", "cat": "Building", "order": 110, "links": ["hull_ratings", "panel_hull", "panel_hull_syn"], "panel": "hull_ti", "body": """Ribbed titanium for the slope. Good for 263 m at one atmosphere. Rating 2650 kPa.

It is the first plate that lets you build a dry room on the slope. Ilmenite starts on the slope at about 60 m; fabricators and smelters make the plate."""}
	o["panel_hull_syn"] = {"title": "Composite hull plate", "cat": "Building", "order": 120, "links": ["hull_ratings", "panel_hull_ti", "deep_tiers"], "panel": "hull_syn", "body": """Syntactic composite over titanium. Rating 10200 kPa: 1000 m at one atmosphere, which is more than the trench.

Made at the chemistry bench. Light, so it floats."""}
	o["panel_window"] = {"title": "Acrylic window", "cat": "Building", "order": 130, "links": ["hull_ratings", "panel_window_ti"], "panel": "window", "body": """Thick acrylic. Rating 460 kPa: 45 m at one atmosphere. The view costs strength.

Use windows in ambient rooms or on the shelf."""}
	o["panel_window_ti"] = {"title": "Deep viewport", "cat": "Building", "order": 140, "links": ["hull_ratings", "panel_window"], "panel": "window_ti", "body": """Conical sapphire port in a titanium ring. Rating 2550 kPa: 253 m at one atmosphere. Slightly weaker than the plate beside it."""}
	o["panel_door"] = {"title": "Pressure door", "cat": "Building", "order": 150, "links": ["airlocks", "dev_door_actuator", "hull_ratings", "em_flooding"], "panel": "door", "body": """Close it and the other side can flood without you. Rating 900 kPa: 89 m at one atmosphere.

Use {key:interact} to open. When open it is a 2 m2 hole: gas and water flow through. Close doors before you fix a leak.

A door actuator gives it a data input, with an interlock against pressure. Pairs with the airlock controller.

Doors can be locked by the airlock controller. A locked door does not open to {key:interact}. The emergency release on the airlock controller unlocks them."""}
	o["panel_hatch"] = {"title": "Floor hatch", "cat": "Building", "order": 160, "links": ["airlocks", "panel_door", "moon_pools"], "panel": "hatch", "body": """Round hatch between decks, or down into the sea. Rating 900 kPa: 89 m at one atmosphere. Open area 1 m2.

An open hatch in an ambient room works like a small moon pool. A submarine's pool guard treats it as one."""}
	o["panel_door_ti"] = {"title": "Titanium pressure door", "cat": "Building", "order": 155, "links": ["panel_door", "hull_ratings", "airlocks", "dev_door_actuator", "panel_hull_ti"], "panel": "door_ti", "body": """Bulkhead door for the slope and for boats. Rating 2650 kPa: 26 bar of difference, 263 m at one atmosphere. It matches the titanium hull plate beside it.

Cost: 3 titanium plate and 1 mechanical part. Tier 1: it needs titanium plate. It loses a little less heat than a steel door (0.55 against 0.6 W per m2 per degree).

It works like the [url=panel_door]steel door[/url]: {key:interact} opens and closes it, and when open it is a 2 m2 hole that gas and water pass through. A door actuator and an airlock controller drive it the same way. The HERRING work boat is built with one.

Use it wherever a steel door would be the weakest plate in the wall below 89 m."""}
	o["panel_hatch_ti"] = {"title": "Titanium hatch", "cat": "Building", "order": 165, "links": ["panel_hatch", "hull_ratings", "airlocks", "moon_pools", "panel_hull_ti"], "panel": "hatch_ti", "body": """Round titanium hatch in a floor. Rating 2650 kPa: 26 bar of difference, 263 m at one atmosphere. It matches the titanium hull plate.

Cost: 3 titanium plate and 1 mechanical part. Tier 1. Open area 1 m2 when open.

It works like the [url=panel_hatch]steel hatch[/url]: between decks, or down into the sea as the floor of an airlock. A door actuator opens it on command. Shut, it holds the sea back to the depth of the titanium hull around it. Open in an ambient room, it behaves as a small moon pool."""}
	o["panel_moonpool"] = {"title": "Moon pool", "cat": "Building", "order": 170, "links": ["moon_pools", "one_atm_vs_ambient", "dev_room_vent"], "panel": "moonpool", "body": """An open floor. Water stays out only while room pressure matches the sea at this depth. Open area 3.6 m2.

It has no rating because it holds nothing back. It never breaks. It never closes. See [url=moon_pools]moon pools[/url]."""}
	o["panel_frame"] = {"title": "Open frame", "cat": "Building", "order": 180, "links": ["panel_deck", "building_rules"], "panel": "frame", "body": """A bare frame. Holds nothing back and lets everything through: 5 m2 of opening.

Use it to join two rooms into one, or as scaffold. When you remove a plate that was holding the sea back, a frame stays behind so that the room floods instead of vanishing."""}
	o["panel_deck"] = {"title": "Deck grating", "cat": "Building", "order": 190, "links": ["panel_frame", "panel_ladder"], "panel": "deck", "body": """A floor you can walk on. It does not seal: air and water pass through. Use it above a bilge or between decks of the same room."""}
	o["panel_ladder"] = {"title": "Ladder opening", "cat": "Building", "order": 200, "links": ["panel_deck", "panel_hatch"], "panel": "ladder", "body": """Deck opening with a ladder. It does not seal. Use a hatch if you want to close it."""}
	return o
