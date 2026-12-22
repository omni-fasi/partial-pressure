class_name Device
extends RefCounted
signal assembly_changed()             ## a part went in or out, the casing was closed, or it became a frame; its view listens
## Base class of every machine. Pure simulation, no nodes. Subclasses live in sim/devices/.
## Definition (data/devices): name, desc, category, script, size:Vector3, mount: floor|wall|ceiling|seabed|any,
## ports: [{type, name, pos:Vector3, dir:Vector3}], cost:{item:n}, watts, tier, place: indoor|outdoor|any, volume.

var uid := 0
var def_id := ""
var def: Dictionary
var structure: Structure
var xform := Transform3D.IDENTITY     ## structure-local. Floor: origin on floor, front +Z. Wall: back at z=0, grows to +Z. Ceiling: grows to -Y
var cell := Vector3i.ZERO
var on := true
var priority := 1                     ## 0 life support, 1 normal, 2 shed first
var hp := 1.0
var powered := 0.0                    ## 0..1 share of the demanded power received this step
var active := false                   ## did useful work last step (drives lights, sound, animation)
var status := ""                      ## short reason shown to the player when not working
var nets: Array = []                  ## Net per port, or null
var settings := {}                    ## player-set values; saved
var state := {}                       ## internal values; saved
var label := ""
var stage := 1                        ## Assembly.FRAME (0): not there yet for the simulation. DONE (1): a machine
var fit: Array[String] = []           ## the part in every socket, "" = empty. Change it through Assembly, or set_fit()
var weld := 0.0                       ## 0..1 of the casing's seam, frames only
var fit_order: Array[int] = []        ## sockets in the order they were filled; not saved
var _mods := {}                       ## mod() answers, until the parts change

# ---- override these -------------------------------------------------------------------------------------------
func _setup() -> void: pass                               ## defaults for settings/state
func tick(_dt: float) -> void: pass                       ## called every sim step after power is solved
func demand(_port: int) -> float:                         ## W wanted now
	return def.get("watts", 0.0) if on and hp > 0.0 else 0.0
func supply(_port: int) -> float: return 0.0              ## W this device can generate now
func on_supply_used(_port: int, _fraction: float) -> void: pass
func is_battery(_port: int) -> bool: return false
func battery_max_out(_dt: float) -> float: return 0.0     ## W
func battery_max_in(_dt: float) -> float: return 0.0      ## W
func battery_stored() -> float: return 0.0                ## J
func battery_capacity() -> float: return 0.0              ## J
func battery_apply(_joules: float) -> void: pass
func port_volume(port: int) -> float:                     ## m3 this device adds to the net on that port
	return def.get("volume", 0.0) if port == int(def.get("volume_port", 0)) and def.has("volume") else 0.01
## What the UI and logic chips can read: [{key, label, value, unit, kind?: number|text|bar|pressure|gas, min?, max?, warn?: bool}]
func readouts() -> Array: return []
## What the player and logic chips can change: [{key, label, type: toggle|slider|enum|number|action, min, max, step, unit, options}]
func controls() -> Array: return []
func set_control(key: String, value: Variant) -> void: settings[key] = value
func get_control(key: String) -> Variant: return settings.get(key)
func inventory() -> Inventory: return null                ## for lockers, fabricators...
func on_removed() -> void: pass
## Player pressed interact/alt_interact on the machine. Return true if handled; false opens the device window.
func on_use(_player: Node, _action: String) -> bool: return false
func use_text(_action: String) -> String: return "Open" if _action == "interact" else ""

# ---- parts ------------------------------------------------------------------------------------------------------
func finished() -> bool: return stage != 0
## Factor the fitted parts give for a key of their `mods` (thrust watts speed rate capacity output noise), 1.0 by default. Cheap in tick().
func mod(key: String) -> float:
	var v: Variant = _mods.get(key)
	if v == null:
		var f := 1.0
		for p in fit: if p != "": f *= float((Registry.item(p).get("mods", {}) as Dictionary).get(key, 1.0))
		_mods[key] = f; return f
	return v
func set_fit(parts: Array[String]) -> void: fit = parts; _mods.clear()

# ---- helpers ---------------------------------------------------------------------------------------------------
func wants_power(port: int) -> bool: return port_type(port) == Defs.NET_POWER and def.get("watts", 0.0) > 0.0
func set_powered(_port: int, f: float) -> void: powered = f
func is_running() -> bool: return on and hp > 0.0 and (powered > 0.3 or def.get("watts", 0.0) <= 0.0)
func ports() -> Array: return def.get("ports", [])
func port_type(i: int) -> String: return ports()[i].type
func net(i: int) -> Net: return nets[i] if i < nets.size() else null
func net_named(port_name: String) -> Net:
	for i in ports().size():
		if ports()[i].get("name", "") == port_name: return net(i)
	return null
func room() -> Compartment: return structure.cell_comp.get(cell)   ## null = open sea
func local_pos() -> Vector3: return xform.origin
func world_pos() -> Vector3: return structure.xform * xform.origin
func outside_pressure() -> float: return Ocean.pressure(world_pos().y)
func add_waste_heat(joules: float) -> void:
	var r := room()
	if r: r.add_heat(joules)
func display_name() -> String: return label if label != "" else def.get("name", def_id)

## Logic access. "On" is always available; everything else maps onto readouts and controls by key.
func logic_get(key: String) -> float:
	if key == "On": return 1.0 if on else 0.0
	if key == "Active": return 1.0 if active else 0.0
	if key == "Power": return powered
	for r in readouts():
		if r.key == key and (r.value is float or r.value is int or r.value is bool): return float(r.value)
	var v = get_control(key)
	return float(v) if v is float or v is int or v is bool else 0.0
func logic_set(key: String, value: float) -> void:
	if key == "On": on = value > 0.5; return
	for c in controls():
		if c.key == key:
			match c.type:
				"toggle": set_control(key, value > 0.5)
				"slider", "number": set_control(key, clampf(value, c.get("min", -INF), c.get("max", INF)))
				"enum":
					var o: Array = c.options
					set_control(key, o[clampi(int(value), 0, o.size() - 1)])
func logic_keys() -> Array:
	var k := ["On", "Active", "Power"]
	for r in readouts(): k.append(r.key)
	for c in controls():
		if c.type != "action" and not k.has(c.key): k.append(c.key)
	return k

func to_data() -> Dictionary:
	var inv := inventory()
	var d := {"uid": uid, "id": def_id, "xf": xform, "on": on, "pr": priority, "hp": hp, "set": settings.duplicate(true),
		"st": state.duplicate(true), "label": label, "inv": inv.to_data() if inv else []}
	if not fit.is_empty(): d["asm"] = [stage, fit.duplicate(), weld]
	return d
func from_data(d: Dictionary) -> void:
	on = d.on; priority = d.pr; hp = d.hp; label = d.label
	settings.merge(d.set, true); state.merge(d.st, true)
	if inventory() and d.inv.size() > 0: inventory().from_data(d.inv)
	var asm: Array = d.get("asm", [])     # none: from before round 4, finished with the standard parts add_device() gave it
	if asm.is_empty() or fit.is_empty(): return
	var parts := fit.duplicate(); var was: Array = asm[1]
	for i in parts.size(): parts[i] = String(was[i]) if i < was.size() else ("" if int(asm[0]) == 0 else parts[i])
	stage = int(asm[0]); weld = float(asm[2]); set_fit(parts)
	if stage == 0: active = false; status = Assembly.needs_text(self)
	assembly_changed.emit()
