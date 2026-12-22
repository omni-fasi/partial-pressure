extends RefCounted
## Machine parts (docs/ROUND4.md, 4A and 4C). part: the socket type it fits. mods: factors the machine that holds it is multiplied by
## (thrust, watts, speed, rate, capacity, output; noise is for the ear only). heavy: too big for a diver, floats home under a lift bag.
## A standard part has the id "part_" + type (Assembly.standard) and no mods. The other six are salvage: one of each in a world, no recipe.
static func data() -> Dictionary:
	var o := {}
	var add := func(id: String, name: String, type: String, color: String, desc: String, mods := {}, heavy := false) -> void:
		o[id] = {"name": name, "cat": "part", "part": type, "mods": mods, "heavy": heavy, "stack": 4 if id == "part_" + type else 1, "color": color, "desc": desc}
	add.call("part_motor", "Motor", "motor", "c8743a", "Turns power into turning, or the other way round.")
	add.call("part_gearbox", "Gearbox", "gearbox", "7f8890", "Fast and weak goes in, slow and strong comes out.")
	add.call("part_propeller", "Propeller", "propeller", "a9b2b8", "Three steel blades on a hub.")
	add.call("part_pump", "Pump", "pump", "4f8a94", "Moves gas or water. Which one is up to the machine around it.")
	add.call("part_board", "Switchboard", "board", "d9d2bf", "Relays, fuses and busbars on one plate.")
	add.call("part_cells", "Cell pack", "cells", "e2b13c", "Four battery cells strapped in a steel tray.")
	add.call("part_rotor", "Rotor", "rotor", "b8b09c", "Blades for a turbine.")
	add.call("part_gauges", "Gauge cluster", "gauges", "e8dfc8", "Three brass gauges. Needles, no batteries.")
	add.call("part_gearbox_trawler", "Trawler gearbox", "gearbox", "8a5a3c", "Cut for hauling nets. Wastes far less than a new one.", {"watts": 0.8})
	add.call("part_cells_lander", "Lander cell pack", "cells", "d8c25a", "Survey issue. Holds half as much again.", {"capacity": 1.5})
	add.call("part_pump_dive", "Dive ship pump", "pump", "3f7a8c", "Kept divers alive once. Moves half as much again.", {"rate": 1.5})
	add.call("part_propeller_brass", "Brass propeller", "propeller", "c9a24a", "Cast and hand filed. Pushes harder and runs quieter.", {"thrust": 1.2, "noise": 0.7}, true)
	add.call("part_motor_winch", "Winch motor", "motor", "b0502e", "Lifted wrecks for a living. Strong and a little thirsty.", {"thrust": 1.35, "speed": 1.3, "watts": 1.1}, true)
	add.call("part_rotor_aircraft", "Aircraft propeller", "rotor", "8f979c", "Shaped for thinner stuff. Good in a slow tide.", {"output": 1.3}, true)
	return o
