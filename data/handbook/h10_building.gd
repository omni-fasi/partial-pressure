extends RefCounted
## Building: the grid, rooms, lines, and how to read a pipe network.
static func data() -> Dictionary:
	var o := {}
	o["building_rules"] = {"title": "Building rules", "cat": "Building", "order": 10, "links": ["fd_first_room", "reading_networks", "hull_ratings", "panel_hull", "panel_frame", "circuits"], "body": """The builder places hull, machines, pipes and cable. Select with {key:build_menu}, rotate with {key:rotate}. The prompt at the top says why a place is not allowed.

[b]The grid.[/b] A cell is 2.5 m a side: 15.6 m3 of air. Panels sit on the faces between cells. A room is any group of cells with every face between it and the outside sealed. The moment it closes, it becomes a room with its own gas, pressure, temperature and water.

[b]New rooms are full of sea water.[/b] That is right. Close the last face, then drain and fill it. See [url=fd_first_room]seal and drain your first room[/url].

[b]Taking a plate out.[/b] If the plate was holding the sea back, an open frame is left behind so the room floods instead of vanishing. Take the plates out of a room that is full of air and gas and water go where they like. Work from the outside in.

[b]Machines.[/b] Each machine has a mount: on a floor, on a wall, from a ceiling, on the seabed. And a place: inside a dry room, outdoors in open water, or either. A machine inside a room stops when the water reaches it: "Under water". Outdoor machines say "Needs open water" if you put them in a room.

[b]Lines.[/b] Cables and pipes join ports on machines. They route themselves around obstacles. Pick a port, then another. A branch is a tee on an existing line.
[table=3]
[cell][b]Line[/b]   [/cell][cell][b]Carries[/b]   [/cell][cell][b]Limit[/b][/cell]
[cell]Power cable   [/cell][cell]5 kW   [/cell][cell]over it four seconds and the weakest one burns[/cell]
[cell]Heavy cable   [/cell][cell]50 kW   [/cell][cell][/cell]
[cell]Gas pipe   [/cell][cell]gas   [/cell][cell]bursts at 6000 kPa[/cell]
[cell]High-pressure pipe   [/cell][cell]gas   [/cell][cell]30000 kPa[/cell]
[cell]Water pipe   [/cell][cell]fresh water   [/cell][cell]6000 kPa[/cell]
[cell]Data cable   [/cell][cell]readings, commands   [/cell][cell]no power[/cell]
[/table]
A pipe holds 20 litres to the metre. A long run of pipe takes a while to fill and holds gas you do not want to lose.

[b]Refunds.[/b] Removing a plate, a machine or a line gives back everything you paid. Experiment.

[b]Repairs.[/b] The welder repairs hull, machines and lines. A plate under 60% health leaks. A broken cable is a gap. A tank that burst stays open until welded.

[b]Tips.[/b]
[ul]
Doors between every two rooms. They are the only thing between a leak and the rest of the base.
Valves on gas branches. A regulator at the store.
One thing per room: a smelter, a bunk, an electrolyser.
Build the monitor and alarm first.
Leave a gap along one wall for pipes. They are easier to reach than to route.
[/ul]"""}
	o["reading_networks"] = {"title": "Reading a pipe network", "cat": "Building", "order": 20, "links": ["dev_console", "dev_gas_valve", "dev_gas_regulator", "dev_gas_pump", "dev_tank_gas", "em_not_working"], "body": """Everything joined by one line type is one network. A network has one pressure, one mix and one volume. It does not matter where in the network you measure.

[b]Gas.[/b] The pressure is moles times temperature over volume. The volume is the pipes plus every tank and machine on it. Add a tank and the same gas spreads thinner. Two networks joined by an open valve become one.

[b]Flow.[/b] High to low, through whatever opening there is. Valves have a 40 cm2 hole. A regulator lets gas through until the outlet reaches its setting. A pump takes gas from one network and puts it in another, uphill. A passive vent joins a network to a room.

[b]Reading it.[/b] Three tools.
[ul]
{key:overlay} shows pipes, cables and gas in colour across the base.
The [url=dev_console]station console[/url] lists every pipe and tank: pressure, limit and fill.
Every machine's window shows the pressure of each pipe it touches, with a bar.
[/ul]

[b]Trace it.[/b] When something is wrong:
[ol type=1]
Find the machine that complains. Read its pipe pressure.
Is the pressure zero or low? Follow the pipe backwards. At each tee, at each valve, look at the pressure on both sides. The valve where it falls is the problem.
Is it high? Something downstream is shut or full. Look for "Pipe is full" and "Full tanks".
Is the mix wrong? The mixer, filter and bottle station list the percentages. A wrong mix in a tank stays wrong.
[/ol]

[b]Common faults.[/b]
[ul]
Valve on the wrong side of a tank.
A regulator the wrong way round: it only lets gas through from in to out.
Two networks you thought were separate because a tee joins them.
Same pipe on both sides: a pump or valve with both ports on one network says so.
A pipe pushed over its limit. It bursts and puts 60% of the gas into the nearest room.
[/ul]

[b]Water pipes[/b] follow the same rules with litres instead of moles. [b]Power cables[/b] are one circuit: see [url=circuits]circuits and priority[/url]."""}
	return o
