extends RefCounted
## Furnishings: things that make a base feel lived in. Same geometry contract as data/devices/devices.gd. No ports (the desk lamp
## has one), no upkeep, cheap, and everything comes back when taken apart. One script, one model file per family.
## "does": the one small thing some of them do (see sim/devices/decor.gd).

static func data() -> Dictionary:
	var o := {}
	var add := func(id: String, name: String, mount: String, size: Vector3, cost: Dictionary, desc: String, extra := {}) -> void:
		o["decor_" + id] = {"name": name, "cat": "decor", "script": "res://sim/devices/decor.gd", "visual": "decor/decor", "mount": mount, "size": size,
			"watts": 0.0, "tier": 0, "cost": cost, "ports": [], "desc": desc, "place": "indoor", "model": id}
		o["decor_" + id].merge(extra, true)
	# ---- sitting and working
	add.call("mess_table", "Mess table", "floor", Vector3(1.6, 0.9, 0.9), {"steel_plate": 2, "polymer": 1}, "Bolted down. The rail round the edge keeps the soup aboard.")
	add.call("bench", "Bench", "floor", Vector3(1.5, 0.48, 0.4), {"steel_plate": 1, "polymer": 1}, "Seats two, or three who like each other.")
	add.call("stool", "Stool", "floor", Vector3(0.42, 0.5, 0.42), {"steel_plate": 1}, "One seat. It does not tip if you do not make it.")
	add.call("desk", "Desk", "floor", Vector3(1.3, 0.92, 0.7), {"steel_plate": 2, "polymer": 1}, "For the log, and for elbows.")
	add.call("chair", "Chair", "floor", Vector3(0.52, 0.95, 0.55), {"steel_plate": 1, "polymer": 1}, "Has a back. A luxury below fifty metres.")
	add.call("chart_table", "Chart table", "floor", Vector3(1.6, 0.96, 1.0), {"steel_plate": 2, "glass": 1, "copper_wire": 1}, "The shelf, the slope and the trench, in pencil. Some of it is right.")
	add.call("workbench", "Workbench", "floor", Vector3(1.6, 1.1, 0.74), {"steel_plate": 3, "mechanical_parts": 1}, "A vice, a mat and the parts nobody can name.")
	# ---- storage, floor
	add.call("shelf_unit", "Shelf unit", "floor", Vector3(1.2, 1.8, 0.45), {"steel_plate": 2}, "Tins, spares and one boot. Looks only. Lockers hold things.")
	add.call("filing_cabinet", "Filing cabinet", "floor", Vector3(0.55, 1.35, 0.62), {"steel_plate": 2}, "Dive sheets, A to Z, mostly under M for miscellaneous.")
	add.call("crate_stack", "Crate stack", "floor", Vector3(1.2, 1.25, 0.75), {"polymer": 2, "steel_plate": 1}, "Lashed and stencilled. Nobody remembers what is in them.")
	add.call("gas_rack", "Cylinder rack", "floor", Vector3(1.2, 1.55, 0.42), {"steel_plate": 3}, "Spare cylinders, all empty, all polished. For show.")
	# ---- floor, soft and odd
	add.call("rug", "Rug", "floor", Vector3(1.8, 0.08, 1.2), {"kelp_fiber": 3}, "Woven kelp fibre. Warm feet, small mercy.")
	add.call("curtain", "Curtain", "floor", Vector3(1.5, 1.9, 0.2), {"steel_plate": 1, "kelp_fiber": 3}, "A rail and a length of orange canvas. Privacy, in theory.")
	add.call("potted_kelp", "Potted kelp", "floor", Vector3(0.5, 1.25, 0.5), {"kelp_fiber": 2, "polymer": 1}, "Something green that does not mind the damp.")
	add.call("fish_tank", "Fish tank", "floor", Vector3(0.9, 1.35, 0.45), {"glass": 3, "steel_plate": 1}, "Three small fish who have never had it so dry around them.", {"does": "tank"})
	add.call("helmet_stand", "Helmet on a stand", "floor", Vector3(0.55, 1.45, 0.55), {"steel_plate": 1, "glass": 1, "copper_wire": 2}, "An old hard hat helmet. Heavier than the person who wore it liked.")
	add.call("bunk_ladder", "Bunk ladder", "wall", Vector3(0.5, 1.8, 0.22), {"steel_plate": 1}, "Four rungs and two hooks. Goes by a bunk.")
	# ---- wall, tools and safety
	add.call("tool_wall", "Tool wall", "wall", Vector3(1.4, 0.95, 0.14), {"steel_plate": 2, "mechanical_parts": 1}, "Every tool on its painted shadow. The empty shadow is an accusation.")
	add.call("coat_hooks", "Coat hooks", "wall", Vector3(1.0, 1.7, 0.32), {"steel_plate": 1, "polymer": 2}, "A wet suit, a towel and a hat. Still dripping.")
	add.call("life_ring", "Life ring", "wall", Vector3(0.7, 0.72, 0.12), {"polymer": 2}, "Of no use whatever at depth. Regulations.")
	add.call("trophy_shelf", "Trophy shelf", "wall", Vector3(1.0, 0.5, 0.25), {"steel_plate": 1, "polymer": 1}, "Gains a keepsake for each plan you bring home.", {"does": "trophy"})
	# ---- wall, small things
	add.call("wall_clock", "Wall clock", "wall", Vector3(0.45, 0.45, 0.1), {"steel_plate": 1, "glass": 1, "mechanical_parts": 1}, "Keeps surface time, out of habit.", {"does": "clock"})
	add.call("radio", "Radio set", "wall", Vector3(0.62, 0.42, 0.26), {"steel_plate": 1, "electronics": 1, "copper_wire": 2}, "Music from a long way up, and plenty of static. Runs on its own cells.", {"does": "radio"})
	add.call("desk_lamp", "Desk lamp", "wall", Vector3(0.3, 0.5, 0.45), {"glass": 1, "copper_wire": 2, "steel_plate": 1}, "A brass arm lamp to hang over a desk. 8 W.",
		{"does": "lamp", "watts": 8.0, "ports": [{"type": "power", "name": "power", "pos": Vector3(0, -0.2, 0.05), "dir": Vector3.DOWN}]})
	add.call("kettle", "Kettle", "wall", Vector3(0.55, 0.5, 0.26), {"steel_plate": 1, "copper_wire": 1}, "A shelf, a kettle and two enamel mugs. Morale equipment.", {"does": "kettle"})
	add.call("books", "Bookshelf", "wall", Vector3(0.8, 0.34, 0.22), {"steel_plate": 1, "kelp_fiber": 2}, "Tide tables, a manual and a novel missing its last page.")
	add.call("ship_bell", "Ship's bell", "wall", Vector3(0.34, 0.45, 0.3), {"copper_wire": 4, "steel_plate": 1}, "Brass. Rung for meals, and for nothing at all.", {"does": "bell"})
	add.call("dartboard", "Dartboard", "wall", Vector3(0.55, 0.55, 0.1), {"kelp_fiber": 2, "steel_plate": 1}, "Three darts and a chalk score nobody disputes out loud.", {"does": "darts"})
	add.call("photo", "Framed photo", "wall", Vector3(0.44, 0.34, 0.08), {"glass": 1}, "The crew on deck, the morning before the first dive.")
	add.call("notice_board", "Notice board", "wall", Vector3(1.0, 0.75, 0.08), {"polymer": 1, "kelp_fiber": 1}, "Rotas, a lost glove notice and a drawing of a fish.")
	add.call("flag", "Flag", "wall", Vector3(1.0, 0.65, 0.08), {"kelp_fiber": 2}, "The company colours. The company did not last.")
	# ---- posters and signs
	add.call("poster_gas", "Poster: check your gas", "wall", Vector3(0.6, 0.85, 0.08), {"kelp_fiber": 1}, "Check your gas. Then check it again.")
	add.call("poster_line", "Poster: mind your line", "wall", Vector3(0.6, 0.85, 0.08), {"kelp_fiber": 1}, "Mind your line. It is the way home.")
	add.call("poster_sleep", "Poster: tired divers", "wall", Vector3(0.6, 0.85, 0.08), {"kelp_fiber": 1}, "Tired divers make short careers.")
	add.call("sign_exit", "Exit sign", "wall", Vector3(0.6, 0.22, 0.08), {"polymer": 1}, "Points at the way out, if you hang it honestly.")
	add.call("sign_hatch", "Hatch sign", "wall", Vector3(0.6, 0.22, 0.08), {"polymer": 1}, "Says hatch. There had better be one.")
	add.call("sign_o2", "Oxygen store sign", "wall", Vector3(0.55, 0.34, 0.08), {"polymer": 1}, "O2 store. No oil, no grease, no flame.")
	add.call("sign_nosmoking", "No smoking sign", "wall", Vector3(0.4, 0.48, 0.08), {"polymer": 1}, "No smoking. In a sealed room this should not need saying.")
	return o
