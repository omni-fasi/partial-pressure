extends "res://sim/devices/_machine.gd"
## Rock drill on the bow. The pilot holds the trigger; ore goes into any cargo rack or locker aboard. With an outcrop in reach it
## eats that, otherwise it digs whatever the seabed under the bit is made of.
const TIP := Vector3(0, -0.06, 1.7)
const REACH := 2.6
const POWER := 4.0                             ## times a hand cutter
const DIG := 6.0                               ## s per lump of plain seabed

var trigger := false                           ## held by the pilot, set by SubBody

var _bit := {}                                 ## where the bit is digging, for effects
var _stuck := {}                                ## item -> count that found no room
var _t := 0.0

func _setup() -> void: state = {"progress": 0.0, "mined": 0}
func demand(_port: int) -> float: return 0.0 if not on or hp <= 0.0 else (float(def.watts) if trigger else 6.0)

func tick(dt: float) -> void:
	active = false
	var why := fault()
	if why == "" and structure.kind != "sub": why = "Needs a submarine"
	if why == "": why = power_fault()
	if stopped(why): return
	var boat := SubBody.of(structure)
	if boat: _unload(boat)
	if not _stuck.is_empty(): status = "No room in the cargo racks"; return
	if not trigger: status = "Ready"; return
	var tip := structure.xform * (xform * TIP); var got := {}
	var field := Game.sys("resources"); var rock: Dictionary = field.call("nearest", tip, REACH) if field and field.has_method("nearest") else {}
	var node: Variant = rock.get("node")
	if node is Node and is_instance_valid(node) and node.has_method("mine"):
		got = node.call("mine", POWER * powered * dt); _bit = {"pos": (node as Node3D).global_position}; status = "Cutting %s" % Registry.item_name(rock.get("item", "")).to_lower()
	else:
		var way := (structure.xform.basis * xform.basis).z; var at := tip + way * 0.5
		if minf(tip.y - WorldGen.height(tip.x, tip.z), at.y - WorldGen.height(at.x, at.z)) > 1.1: status = "Nothing in reach. Bring the bit to the rock"; return
		state.progress += dt * powered / DIG; _bit = {"pos": at}; status = "Digging seabed"
		if state.progress >= 1.0: state.progress = 0.0; got = {_pick(WorldGen.ore_table(at.x, at.z)): 1}
	active = true
	_t -= dt
	if _t <= 0.0:
		_t = 0.35; var fx := Game.sys("fx")
		if fx and fx.has_method("burst"): fx.burst("silt", _bit.pos, Vector3.UP, 0.8)
	for id: String in got: _stuck[id] = int(_stuck.get(id, 0)) + int(got[id]); state.mined += int(got[id]); Events.item_gained.emit(id, int(got[id]))
	if boat and not _stuck.is_empty(): _unload(boat)

func _unload(boat: SubBody) -> void:
	for id: String in _stuck.keys():
		var left := boat.stow(id, _stuck[id])
		if left > 0: _stuck[id] = left
		else: _stuck.erase(id)

static func _pick(table: Dictionary) -> String:
	var sum := 0.0
	for id in table: sum += table[id]
	var x := randf() * sum
	for id: String in table:
		x -= table[id]
		if x <= 0.0: return id
	return table.keys()[0]

func readouts() -> Array:
	return [row("mined", "Brought up", state.mined, ""), row("draw", "Power drawn", demand(0) * powered, "W")]
