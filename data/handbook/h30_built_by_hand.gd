extends RefCounted
## Built by hand: frames and parts, stores, your own boat, what wrecks give (docs/ROUND4.md). Short pages, one job each.
static func data() -> Dictionary:
	var o := {}
	o["fd_built_by_hand"] = {"title": "Built by hand", "cat": "First day", "order": 35, "links": ["hand_parts", "hand_stores", "hand_salvage", "hand_boat", "fd_hour"], "body": """A big machine goes down as an open frame. You put the parts in and weld it shut.

[ul]
Pick the machine in the build menu and place it. A steel frame stands there with amber shapes where the parts go.
Hold a part, look at the frame and click. Any order.
Take the welder and hold it on the frame for a few seconds. The casing closes and the machine starts.
[/ul]

[b]In a hurry.[/b] Hold the button when you place it and the machine is built whole, for exactly the same materials. Settings, Game, Quick building makes that the normal click.

[b]Nothing is lost.[/b] With empty hands, the second use takes the last part back out of a frame. The take-apart tool gives back the frame and every part.

Turbines, the electrolyser, smelter, fabricators, battery bank, reactor, thrusters, ballast tank and helm are built this way. Everything else is one click. See [url=hand_parts]machine parts[/url]."""}
	o["hand_parts"] = {"title": "Machine parts", "cat": "Building", "order": 30, "links": ["fd_built_by_hand", "dev_fabricator", "hand_salvage"], "body": """Eight kinds of part, all made at the fabricator.

[ul]
Motor: turbines, fabricators, thrusters.
Gearbox: large turbine, fabricators, thrusters.
Propeller: thrusters.
Pump: electrolyser, smelter, reactor, ballast tank.
Switchboard: electrolyser, smelter, fabricators, battery bank, reactor, helm.
Cell pack: battery bank.
Rotor: turbines.
Gauge cluster: precision fabricator, reactor, ballast tank, helm.
[/ul]

Looking at an unfinished frame always says what it still needs. A finished machine takes a better part too: hold it, look at the machine and hold the button. The old part comes back to you."""}
	o["hand_salvage"] = {"title": "Parts from wrecks", "cat": "Deep", "order": 60, "links": ["hand_parts", "finds_wrecks", "hand_boat"], "body": """Six parts lie on wrecks that are better than anything you can make. There is one of each in the world.

[ul]
Trawler gearbox: less power for the same work.
Lander cell pack: a battery bank holds half as much again.
Dive ship pump: an electrolyser, smelter or ballast tank works half as fast again.
Brass propeller: more push from a thruster, and quieter.
Winch motor: a stronger thruster or a quicker fabricator, a little thirsty.
Aircraft propeller: a turbine makes nearly a third more.
[/ul]

Hold {key:interact} on the part to unbolt it. A small one goes in your pockets. A heavy one hangs loose like a crate: put a lift bag on it and tow it home, or stop a boat with a locker close beside it and take it in."""}
	o["hand_stores"] = {"title": "Putting things away", "cat": "Building", "order": 31, "links": ["fd_built_by_hand", "dev_locker", "dev_parts_rack", "dev_fabricator"], "body": """One key empties your pockets into the lockers. Look at a locker and press {key:alt_interact}.

[ul]
The hotbar, what you wear and your bottles stay with you.
Things go to a locker that already holds the same, then to one labelled for them, then to the one you are at.
Labels are one of eight words: Metal, Parts, Electrics, Gas, Food, Finds, Tools, Spare.
The fabricator, the builder and the boat yard use your pockets first, then the lockers of the base.
[/ul]

Nothing ever has to be sorted by hand. For parts there is also the [url=dev_parts_rack]parts rack[/url]."""}
	o["hand_boat"] = {"title": "Your first boat", "cat": "Submarines", "order": 25, "links": ["sub_build", "dev_sub_keel", "dev_helm", "dev_thruster", "hand_parts"], "body": """The board on the drydock marker shows what the boat still lacks. Green all down means she can be launched.

[ul]
Thrusters are built like any big machine: motor, gearbox, propeller, weld.
Close the hull and the yard pumps her dry and charges her by itself.
After launch, sit down at the helm and hold {key:primary} to start her.
A sea trial runs by itself the first time: full ahead, half a turn, ten metres down, stop. The helm then says what is wrong, if anything.
Give her a name at the helm. It goes on the bow.
[/ul]

[b]If the trial complains.[/b] Pulls to one side: the thrusters are not even across the middle. Heavy or light: check the ballast air. Short legs: fit a battery bank. Slow: more thrust or less hull."""}
	o["dev_parts_rack"] = {"title": "Parts rack", "cat": "Building", "order": 32, "device": "parts_rack", "links": ["hand_stores", "hand_parts"], "body": """Six hooks on the wall for machine parts. Each part hangs there where you can see it.

[ul]
It counts as a locker labelled Parts.
Put everything away sends parts to it.
The fabricator and the builder take parts from it.
[/ul]

Lockers still take parts too. See [url=hand_stores]putting things away[/url]."""}
	return o
