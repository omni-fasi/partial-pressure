extends Node
## The lockers of a structure as one purse: what counts, who pays, where things go. The rack, the crafting and the doors come with the stores builder.
var T
var s: Structure
func fresh() -> void: Sim.reset(Vector3(0, -40, 0)); s = Sim.base
func locker(at: Vector3, label := "") -> Device: var d := s.add_device("locker", Transform3D(Basis.IDENTITY, at)); d.settings["keep"] = label; return d

func run() -> void:
	Sim.running = false; Game.creative = false; Game.flags = {}
	_kinds(); _purse(); _near(); _stow(); _stubs()
	Sim.reset(Vector3.ZERO)

func _kinds() -> void:
	T.check(Stores.LABELS.size() == 8, "eight words"); var used := {}; var by := {}
	for id: String in Registry.items: var k := Stores.kind(id); used[k] = true; by[k] = by.get(k, []) + [id]; T.check(k in Stores.LABELS, "%s goes under %s" % [id, k])
	T.check(used.size() == 8, "every word is used: %s" % [used.keys()]); T.check(Stores.kind("no_such_thing") == "Spare", "and the unknown is spare")
	for e: Array in [["steel_plate", "Metal"], ["ore_iron", "Metal"], ["part_motor", "Parts"], ["electronics", "Electrics"], ["bottle_small", "Gas"], ["ration", "Food"], ["data_tape", "Finds"], ["welder", "Tools"]]: T.check(Stores.kind(e[0]) == e[1], "%s is %s" % [e[0], Stores.kind(e[0])])
	for k: String in by: print("  %s: %s" % [k, ", ".join(by[k])])

func _purse() -> void:
	fresh(); var pockets := Inventory.new(32); var a := locker(Vector3.ZERO); var b := locker(Vector3(3, 0, 0))
	var all := Stores.of(s); T.check(all.size() == 2 and all[0] == a.inventory(), "two lockers"); T.check(Stores.of(null).is_empty(), "no structure, no stores")
	pockets.add("steel_plate", 2); a.inventory().add("steel_plate", 3); b.inventory().add("glass", 1)
	T.check(Stores.count(pockets, all, "steel_plate") == 5 and Stores.count(null, all, "steel_plate") == 3, "counted together")
	var cost := {"steel_plate": 6, "glass": 1}; T.check(Stores.missing(pockets, all, cost) == {"steel_plate": 1}, "one short")
	T.check(not Stores.pay(pockets, all, cost) and pockets.count("steel_plate") == 2 and b.inventory().count("glass") == 1, "all or nothing")
	cost.steel_plate = 4; T.check(Stores.pay(pockets, all, cost) and pockets.count("steel_plate") == 0 and a.inventory().count("steel_plate") == 1 and b.inventory().count("glass") == 0, "pockets first")
	T.check(Stores.pay(pockets, all, {}) and Stores.missing(null, [], {"glass": 1}) == {"glass": 1}, "nothing costs nothing")
	var c := locker(Vector3(6, 0, 0)); T.check(Stores.of(s).size() == 3, "a new locker counts at once"); c.hp = 0.0; T.check(Stores.of(s).size() == 2, "a wrecked one does not")
	s.remove_device(b.uid); T.check(Stores.of(s).size() == 1, "nor one that is gone"); Sim.from_data(bytes_to_var(var_to_bytes(Sim.to_data()))); s = Sim.base; T.check(Stores.of(s).size() == 1 and Stores.of(s)[0].count("steel_plate") == 1, "the same after loading")

func _near() -> void:
	fresh(); var a := locker(Vector3.ZERO); var other := Sim.add_structure("base", "Outpost", Transform3D(Basis.IDENTITY, Vector3(30, -40, 0)))
	var b := other.add_device("locker", Transform3D.IDENTITY)
	T.check(Stores.near(a.world_pos() + Vector3(5, 0, 0)) == [a.inventory()] and Stores.near(b.world_pos() - Vector3(5, 0, 0)) == [b.inventory()], "the nearest locker decides")
	T.check(Stores.near(a.world_pos() + Vector3(15, 0, 0)).is_empty() and Stores.near(a.world_pos() + Vector3(14.9, 0, 0), 15.05).size() == 1, "within reach only")
	for d in Structure.DIRS: other.set_panel(Structure.face_key(Vector3i(6, 0, 0), d), "hull")
	Sim.step(0.1); var inside := other.to_world(Structure.cell_center(Vector3i(6, 0, 0)))
	T.check(Sim.sample(inside).structure == other and Stores.near(inside, 1.0) == [b.inventory()], "inside a hull all of its lockers count")

func _stow() -> void:
	fresh(); var pockets := Inventory.new(32); var has := locker(Vector3.ZERO); var metal := locker(Vector3(3, 0, 0), "Metal"); var at := locker(Vector3(6, 0, 0))
	has.inventory().add("glass", 1); var seen: Array = []; var f := func(n: int, l: int) -> void: seen.append([n, l])
	Events.stowed.connect(f)
	pockets.slots[0] = {"id": "steel_plate", "count": 7}; pockets.slots[8] = {"id": "steel_plate", "count": 10}; pockets.slots[9] = {"id": "glass", "count": 5}; pockets.slots[20] = {"id": "ration", "count": 2}; pockets.slots[31] = {"id": "bottle_small", "count": 1}
	var r := Stores.stow(pockets, s, at)
	T.check(r == {"moved": 17, "lockers": 3} and seen == [[17, 3]], "put away: %s" % r)
	T.check(has.inventory().count("glass") == 6 and metal.inventory().count("steel_plate") == 10 and at.inventory().count("ration") == 2, "with its like, under its label, else here")
	T.check(pockets.slots[0].count == 7 and pockets.count("bottle_small") == 1 and pockets.slots[8].is_empty(), "hotbar and bottles stay")
	T.check(Stores.stow(pockets, s, at) == {"moved": 0, "lockers": 0} and seen.size() == 1, "nothing left, nothing said")
	metal.label = "Food"; metal.settings.keep = ""; T.check(Stores.label_of(metal) == "Food" and Stores.label_of(at) == "", "an old name that is one of the words is a label")
	# too much for the lockers stays in the pockets, and nothing is lost
	fresh(); at = locker(Vector3.ZERO); var slots := at.inventory().slots.size(); pockets = Inventory.new(32); var big := int(Registry.item("steel_plate").stack)
	for i in slots - 1: at.inventory().add("ore_iron", int(Registry.item("ore_iron").stack))
	for i in range(8, 12): pockets.slots[i] = {"id": "steel_plate", "count": big}
	r = Stores.stow(pockets, s, at); T.check(r.moved == big and pockets.count("steel_plate") == big * 3 and at.inventory().count("steel_plate") == big, "a full locker: %s" % r)
	Events.stowed.disconnect(f)

## What the other builders write against until these are filled.
func _stubs() -> void:
	T.check(Forecast.base(s) is Array and Forecast.power(s).has_all(["made", "used", "stored", "stored_max", "eta", "makers", "users"]), "the forecast has its shape")
	for id: String in Sets.NAMES: T.check(not Sets.plan(id).parts.is_empty(), "set %s" % id)
	T.check(Sets.plan("nothing").has_all(["cells", "lo", "hi", "parts", "cost"]) and Sets.fits(s, "nothing", Vector3i.ZERO, 0) != "" and Sets.begin(s, "nothing", Vector3i.ZERO, 0).is_empty() and Sets.kept() is Array, "unknown sets are harmless")
	var b: Node = load("res://build/builder.gd").new(); add_child(b); b.select("set", "nothing"); T.check(b.kind != "set", "and cannot be picked"); b.add_job({}); T.check(b.jobs.is_empty(), "no job, no work"); b.queue_free()
