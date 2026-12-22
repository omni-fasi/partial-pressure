extends "res://sim/devices/_machine.gd"
## Cradle, winch and console of a small camera vehicle on 150 m of tether. The vehicle itself is a node (vehicles/rov.gd) that exists
## only while it is out; where it is, its battery, its basket and its tether live here, so they are saved with the dock.
## state.rov: "docked", "out" (on its tether), "adrift" (the tether parted: somebody has to swim out for it), "none".
## The vehicle leaves through the water round the cradle, or, from a dry room, through a moon pool in the same room.
const TETHER := 150.0                     ## m
const CAPACITY := 360000.0                ## J in the vehicle: about a quarter of an hour of flying
const CHARGE_W := 560.0
const CONSOLE_W := 60.0
const LEAVE_WITH := 0.08                  ## least charge to set out with
const COMES_HOME_AT := 0.05               ## charge at which the winch takes over
const SEAT := Vector3(0.62, 0, 1.2)       ## where the pilot stands: +Z side, looking at the console
const CRADLE := Vector3(-0.42, 0.78, 0.05)
const SPOOL := Vector3(-0.42, 1.52, -0.38)
const ROV := "res://vehicles/rov.gd"

var pilot: Node
var node: Node3D                          ## vehicles/rov.gd while the vehicle is out
var basket := Inventory.new(6, "Basket")  ## on the vehicle
var bin := Inventory.new(12, "Landing tray")
var _low := false

func _setup() -> void:
	settings = {}
	state = {"rov": "docked", "charge": CAPACITY * 0.5, "pos": Vector3.ZERO, "yaw": 0.0, "line": {}, "far": false}

func charge() -> float: return clampf(float(state.charge) / CAPACITY, 0.0, 1.0)
func is_out() -> bool: return state.rov == "out"
func rov() -> Node3D: return node if node != null and is_instance_valid(node) and not node.is_queued_for_deletion() else null

# ---- running
func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	return standby_watts() + (CHARGE_W if state.rov == "docked" and charge() < 0.999 else 0.0) + (CONSOLE_W if pilot or is_out() else 0.0)

func tick(dt: float) -> void:
	var why := fault()
	if why == "": why = power_fault()
	if why == "" and state.rov == "none": why = "No vehicle in the cradle"
	elif why == "" and state.rov == "adrift": why = "Tether parted. The vehicle is adrift"
	elif why == "" and state.rov == "docked" and _way_out().is_empty(): why = "Needs open water or a moon pool"
	status = why
	if state.rov == "docked" and on and hp > 0.0 and charge() < 1.0:
		state.charge = minf(CAPACITY, float(state.charge) + CHARGE_W * powered * dt); add_waste_heat(CHARGE_W * powered * 0.1 * dt)
	active = why == "" and (is_out() or pilot != null or charge() < 0.999)
	if state.rov == "out" or state.rov == "adrift": _ensure()
	if pilot != null and not is_instance_valid(pilot): pilot = null
	if pilot != null and not is_running():
		Events.toast.emit("The console went dark. The ROV holds where it is.", "warn"); pilot.end_control()

## Saved games come back without the node: make it as soon as there is a world to put it in.
func _ensure() -> void:
	if rov() != null or Game.world == null or not is_instance_valid(Game.world) or not Game.world.is_inside_tree(): return
	node = load(ROV).new(); node.setup(self); Game.world.add_child(node)

# ---- the way into the water
## {pos: where the vehicle comes free, points: what the tether runs through first} in structure space, or {} when it is shut in.
func _way_out() -> Dictionary:
	var r := room(); var spool := xform * SPOOL
	if r == null or r.is_wet_at((xform * CRADLE).y + 0.35) or r.flooded():
		return {"pos": xform * (CRADLE + Vector3(0, 0.25, 1.25)), "points": [spool]}
	var best := INF; var out := {}
	for c in r.cells:
		var k := Vector4i(c.x, c.y - 1, c.z, 1); var p: Panel3 = structure.panels.get(k)
		if p == null or p.type != "moonpool" or structure.cell_comp.get(c - Vector3i(0, 1, 0)) != null: continue
		var at := Structure.face_center(k); var d := at.distance_to(xform.origin)
		if d < best: best = d; out = {"pos": at + Vector3(0, -0.62, 0), "points": [spool, at + Vector3(0, 0.9, 0), at + Vector3(0, -0.1, 0)]}
	return out

# ---- people
func use_text(action: String) -> String:
	if action != "interact": return "Console"
	match state.rov:
		"none": return "Put the vehicle in the cradle" if _has_spare(Game.player) else ""
		"adrift": return ""
	return "Take the controls" if is_out() else "Fly the ROV"
static func _has_spare(who: Node) -> bool: return who != null and is_instance_valid(who) and who.get("inventory") is Inventory and (who.get("inventory") as Inventory).count("rov") > 0

func on_use(player: Node, action: String) -> bool:
	if action != "interact": return open_window()
	if state.rov == "none" or state.rov == "adrift":
		if _has_spare(player):
			(player.get("inventory") as Inventory).remove("rov"); _forget_node(); state.rov = "docked"; state.charge = maxf(float(state.charge), CAPACITY * 0.25); Sfx.play("hatch", world_pos())
			Events.toast.emit("The vehicle is in the cradle.", "good")
		elif state.rov == "adrift" and rov(): Events.toast.emit("The ROV is adrift, %d m away and %s down. Its strobe is on." % [int(world_pos().distance_to(node.global_position)), Fmt.depth(node.global_position.y)], "warn")
		else: Events.toast.emit("The cradle is empty. Bring the vehicle back, or make another at the fabricator.", "warn")
		return true
	if not player.has_method("begin_control"): return false
	var why := fault()
	if why == "" and not is_running(): why = power_fault() if power_fault() != "" else "Not enough power"
	if why == "" and state.rov == "docked": why = _why_not_launch()
	if why != "": Events.toast.emit(why + ".", "warn"); return true
	if pilot != null and is_instance_valid(pilot) and pilot != player: return true
	if state.rov == "docked": launch()
	if rov() == null: Events.toast.emit("No picture from the vehicle.", "warn"); return true
	pilot = player; node.reeling = false
	player.begin_control(self, structure.xform * xform * Transform3D(Basis.IDENTITY, SEAT))
	node.take_over(true)
	return true

func _why_not_launch() -> String:
	if _way_out().is_empty(): return "It needs open water, or a moon pool in this room"
	if charge() < LEAVE_WITH: return "The ROV is still charging, %d%%" % int(charge() * 100.0)
	return ""

func launch() -> bool:
	var way := _way_out()
	if way.is_empty() or state.rov != "docked" or Game.world == null: return false
	var line: Array = []
	for p: Vector3 in way.points: line.append(structure.xform * p)
	var f: Vector3 = structure.xform.basis * xform.basis * Vector3.BACK
	state.rov = "out"; state.far = false; state.pos = structure.xform * (way.pos as Vector3); state.yaw = atan2(-f.x, -f.z); state.line = {"start": line}; _low = false
	_ensure(); Sfx.play("hatch", world_pos())
	return rov() != null

## Player.begin_control feeds this every physics tick.
func uses_look() -> bool: return true
func control(input: Dictionary, dt: float) -> void:
	if rov() == null: return
	node.steer(input, dt)
	if Input.is_action_just_pressed("alt_interact") and not _ui_open(): reel(not node.reeling)
static func _ui_open() -> bool: return Game.ui != null and is_instance_valid(Game.ui) and Game.ui.has_method("is_open") and bool(Game.ui.is_open())

func released(player: Node) -> void:
	pilot = null
	if rov(): node.take_over(false)
	_hand_over(player)

## What came home goes straight into the pilot's pockets; what does not fit waits in the tray.
func _hand_over(player: Node) -> void:
	if state.rov != "docked" or bin.is_empty() or player == null or not (player.get("inventory") is Inventory): return
	var inv: Inventory = player.get("inventory"); var short := false
	for i in bin.slots.size():
		var s := bin.slots[i]
		if s.is_empty(): continue
		var left := inv.add(s.id, s.count, s.get("meta", {}))
		if left < int(s.count): Events.item_gained.emit(s.id, int(s.count) - left)
		if left > 0: s.count = left; short = true
		else: bin.slots[i] = {}
	bin.changed.emit()
	if short: Events.toast.emit("Pockets full. The rest is in the landing tray.", "warn")

# ---- the winch
## Starts or stops winding the vehicle in along its tether. Works with a flat battery, and without anybody at the console.
func reel(go: bool) -> String:
	if rov() == null or not is_out(): return "Nothing on the winch"
	if go and not is_running(): Events.toast.emit("No power for the winch.", "warn"); return "No power for the winch"
	node.reeling = go; Sfx.play("relay", world_pos())
	return ""

## The vehicle is back at the dock.
func come_home() -> void:
	state.rov = "docked"; _forget_node()
	var got: Array[String] = []
	for i in basket.slots.size():
		var s := basket.slots[i]
		if s.is_empty(): continue
		got.append("%s%s" % [Registry.item_name(s.id), " x %d" % s.count if s.count > 1 else ""]); basket.move(i, bin)
	Sfx.play("ui_good", world_pos()); Sfx.play("hatch", world_pos())
	Events.toast.emit("The ROV brought home: %s." % ", ".join(PackedStringArray(got)) if not got.is_empty() else "The ROV is back in its cradle.", "good" if not got.is_empty() else "info")
	if pilot and is_instance_valid(pilot): pilot.end_control()

## The tether broke.
func parted() -> void:
	state.rov = "adrift"
	Events.toast.emit("The tether has parted. Swim out and bring the ROV home. Its strobe is on.", "bad"); Sfx.play("creak_big", world_pos())
	if pilot and is_instance_valid(pilot): pilot.end_control()
## A diver has picked the vehicle up.
func collected() -> void: state.rov = "none"; node = null

func _forget_node() -> void:
	if rov(): node.queue_free()
	node = null
func on_removed() -> void:
	if pilot and is_instance_valid(pilot) and pilot.has_method("end_control"): pilot.end_control()
	if rov() and is_out():                      # the cradle goes back into the pockets, and the vehicle with it: only its catch stays out there
		for s in basket.slots: if not s.is_empty(): ItemDrop.spawn(s.id, s.count, node.global_position, Vector3.ZERO, s.get("meta", {}))
	_forget_node()

## Battery use of the vehicle, J. Returns false when it is flat.
func spend(joules: float) -> bool:
	if Game.creative: return true
	state.charge = maxf(0.0, float(state.charge) - joules)
	if not _low and charge() <= COMES_HOME_AT and is_out():
		_low = true
		if is_running(): node.reeling = true; Events.toast.emit("ROV battery low. The winch is bringing it home.", "warn")
		else: Events.toast.emit("ROV battery low, and no power for the winch.", "bad")
	return float(state.charge) > 0.0

# ---- window, logic
func inventory() -> Inventory: return bin
func set_control(key: String, value: Variant) -> void:
	if key == "reel": reel(true)
	else: super.set_control(key, value)
func controls() -> Array: return [{"key": "reel", "label": "Reel it in", "type": "action"}] if is_out() else []
func readouts() -> Array:
	var n := rov(); var out := is_out() and n != null; var where := "In the cradle"
	match state.rov:
		"none": where = "Cradle empty"
		"adrift": where = "Adrift, tether parted"
		"out": where = "Coming home" if out and n.reeling else "Out"
	var used := 0
	for s in basket.slots: used += int(not s.is_empty())
	return [row("where", "Vehicle", where, "", "text", {"warn": state.rov == "adrift"}),
		row("charge", "Battery", charge() * 100.0, "%", "bar", {"min": 0.0, "max": 100.0, "warn": charge() < 0.15}),
		row("tether", "Tether out", n.tether_out() if out else 0.0, "m", "number", {"min": 0.0, "max": TETHER, "warn": out and n.tether_out() > TETHER * 0.9}),
		row("depth", "Depth", maxf(0.0, -n.global_position.y) if n else maxf(0.0, -world_pos().y), "m"),
		row("basket", "In the basket", used, "")]

# ---- saving
func to_data() -> Dictionary:
	if rov(): node.store()
	state["basket"] = basket.to_data()
	return super.to_data()
func from_data(d: Dictionary) -> void:
	super.from_data(d)
	if state.get("basket") is Array and not (state.basket as Array).is_empty(): basket.from_data(state.basket)
	_low = charge() <= COMES_HOME_AT
