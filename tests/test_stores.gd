extends Node
## The lockers of a structure as one purse: what counts, who pays, where things go. The rack, the crafting and the doors come with the stores builder.
var T
var s: Structure
func fresh() -> void: Sim.reset(Vector3(0, -40, 0)); s = Sim.base
func locker(at: Vector3, label := "") -> Device: var d := s.add_device("locker", Transform3D(Basis.IDENTITY, at)); d.settings["keep"] = label; return d

func run() -> void:
	Sim.running = false; Game.creative = false; Game.flags = {}
	_kinds(); _purse(); _near(); _stow(); _locker(); _rack(); _keep(); _stubs()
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
	T.check(Stores.near(a.world_pos() - Vector3(Stores.NEAR + 1.0, 0, 0)).is_empty() and Stores.near(a.world_pos() + Vector3(14.9, 0, 0), 15.05).size() == 1, "within reach only")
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

## Stands in for the diver: something with pockets.
class Diver extends Node:
	var inventory := Inventory.new(32)

## The locker's own two verbs: the label and "Put everything away".
func _locker() -> void:
	fresh(); var a := locker(Vector3.ZERO); var who := Diver.new(); var said: Array = []
	var f := func(text: String, _k: String) -> void: said.append(text)
	Events.toast.connect(f)
	T.check(a.use_text("alt_interact") == "Put everything away" and a.use_text("interact") == "Open" and not a.on_use(who, "interact"), "two things to do with a locker")
	T.check(a.on_use(who, "alt_interact") and said[-1].begins_with("Nothing to put away"), "empty pockets: %s" % [said])
	who.inventory.slots[2] = {"id": "welder", "count": 1}; who.inventory.slots[9] = {"id": "steel_plate", "count": 5}; who.inventory.slots[10] = {"id": "bottle_small", "count": 1, "meta": {"mix": GasMix.new().to_data()}}
	a.on_use(who, "alt_interact")
	T.check(said[-1] == "Put away 5 things in 1 locker.", "said: %s" % said[-1])
	T.check(who.inventory.slots[2].id == "welder" and who.inventory.slots[10].id == "bottle_small" and who.inventory.slots[9].is_empty(), "hotbar and bottle stay")
	a.set_control("keep", "Metal"); T.check(a.settings.keep == "Metal" and a.get_control("keep") == "Metal" and Stores.label_of(a) == "Metal", "labelled")
	a.set_control("keep", "None"); T.check(a.get_control("keep") == "None", "and unlabelled")
	a.label = "Food"; T.check(a.get_control("keep") == "Food", "an old typed name"); a.set_control("keep", "None"); T.check(a.get_control("keep") == "None", "goes when asked")
	Events.toast.disconnect(f); who.free()

func _rack() -> void:
	fresh(); var lock := locker(Vector3.ZERO); var rack := s.add_device("parts_rack", Transform3D(Basis.IDENTITY, Vector3(3, 1.2, 0)))
	T.check(rack.inventory().slots.size() == 6 and Stores.label_of(rack) == "Parts" and Stores.devices(s).size() == 2, "a rack is a store labelled Parts")
	T.check(rack.inventory().add("steel_plate", 3) == 3 and rack.inventory().is_empty(), "it takes parts only")
	var pockets := Inventory.new(32); pockets.add("glass", 1); pockets.slots[8] = {"id": "part_motor", "count": 2}; pockets.slots[9] = {"id": "steel_plate", "count": 4}
	Stores.stow(pockets, s, lock)
	T.check(rack.inventory().count("part_motor") == 2 and lock.inventory().count("steel_plate") == 4, "parts go to the hooks")
	T.check(Stores.count(null, Stores.of(s), "part_motor") == 2, "and are counted like anything else")
	var view := Visuals.create("parts_rack", rack); add_child(view)
	T.check(view._shown[0] == "part_motor:2" and view._hung[0].visible and not view._hung[1].visible, "the motor hangs on its hook")
	rack.inventory().remove("part_motor", 2); T.check(not view._hung[0].visible, "and is gone when taken"); view.free()
	var data: Dictionary = bytes_to_var(var_to_bytes(Sim.to_data())); rack.inventory().add("part_pump"); data = bytes_to_var(var_to_bytes(Sim.to_data())); Sim.from_data(data); s = Sim.base
	T.check(Stores.count(null, Stores.of(s), "part_pump") == 1, "kept through a save")

## Keep in stock over ten minutes: held at its number, nothing taken when something is short.
func _keep() -> void:
	fresh()
	for x in 2:
		for d in Structure.DIRS:
			var q := Vector3i(x, 0, 0) + d
			if q.x < 0 or q.x > 1 or q.y != 0 or q.z != 0: s.set_panel(Structure.face_key(Vector3i(x, 0, 0), d), "hull")
	s.rebuild_compartments()
	var room: Compartment = s.cell_comp[Vector3i.ZERO]; room.water = 0.0; room.temp = 292.0; room.mix = GasMix.air(101.3, room.volume, 292.0)
	var bat := s.add_device("battery_small", Transform3D(Basis.IDENTITY, Vector3(0.6, 0.05, 1.25)))
	var fab := s.add_device("fabricator", Transform3D(Basis.IDENTITY, Vector3(2.5, 0.05, 1.25)))
	var lock := locker(Vector3(4.4, 0.05, 1.25), "Parts"); var other := locker(Vector3(1.4, 0.05, 1.25), "Metal")
	s.add_line("power", 0, {"dev": bat.uid, "port": 0}, {"dev": fab.uid, "port": 0}, PackedVector3Array([s.port_local(bat, 0), s.port_local(fab, 0)]))
	var id := "part_motor"; var need: Dictionary = Registry.recipes[id]["in"]
	for i: String in need: other.inventory().add(i, int(need[i]) * 6)
	fab.call("set_keep", 0, id, 3)
	var steps := func(seconds: float) -> void:
		for k in int(seconds * 10): bat.state.charge = 3.5e6; Sim.step(0.1)
	steps.call(6.0); T.check(fab.status == "Keeping 3 motors", "status: %s" % fab.status)
	steps.call(600.0)
	T.check(lock.inventory().count(id) == 3 and fab.inventory().count(id) == 0, "three motors in the parts locker: %d" % lock.inventory().count(id))
	T.check(fab.status == "Keeping 3 motors" and fab.state.queue.is_empty(), "and no more: %s" % fab.status)
	for i: String in need: T.check(other.inventory().count(i) == int(need[i]) * 3, "three motors' worth of %s taken" % i)
	# short of one thing: nothing is taken
	lock.inventory().remove(id, 1)
	var first: String = need.keys()[0]; other.inventory().remove(first, other.inventory().count(first))
	var left: Array = other.inventory().to_data()
	steps.call(60.0)
	T.check(fab.status == "Stores are short of %s" % Registry.item_name(first).to_lower(), "says what is short: %s" % fab.status)
	T.check(other.inventory().to_data() == left and lock.inventory().count(id) == 2, "and takes nothing")
	fab.call("set_keep", 0, "", 0); steps.call(1.0); T.check(fab.status == "Nothing queued", "line gone: %s" % fab.status)

## What the other builders write against until these are filled.
func _stubs() -> void:
	T.check(Forecast.base(s) is Array and Forecast.power(s).has_all(["made", "used", "stored", "stored_max", "eta", "makers", "users"]), "the forecast has its shape")
	for id: String in Sets.NAMES: T.check(not Sets.plan(id).parts.is_empty(), "set %s" % id)
	T.check(Sets.plan("nothing").has_all(["cells", "lo", "hi", "parts", "cost"]) and Sets.fits(s, "nothing", Vector3i.ZERO, 0) != "" and Sets.begin(s, "nothing", Vector3i.ZERO, 0).is_empty() and Sets.kept() is Array, "unknown sets are harmless")
	var b: Node = load("res://build/builder.gd").new(); add_child(b); b.select("set", "nothing"); T.check(b.kind != "set", "and cannot be picked"); b.add_job({}); T.check(b.jobs.is_empty(), "no job, no work"); b.queue_free()
