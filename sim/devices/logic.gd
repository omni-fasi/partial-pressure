extends Device
## Logic controller. Runs rule rows and one chip program (sim/logic_vm.gd) against every machine it can reach.
##
## Reach: everything on its data cable and on its own power circuit, the power circuits of everything on the data cable,
## and whatever shares a pipe with any of those (tanks, valves). A transformer or breaker ends a circuit; a data cable bridges it.
##
## state.source: String, the program. Call compile() after changing it.
## state.rules: Array of rows, newest last:
##   {"on": true,
##    "when": [{"dev": uid, "key": "co2", "op": ">", "value": 1.0, "band": 0.3}, ...],     all must hold
##    "then": [{"dev": uid, "key": "On", "value": 1.0}, ...],
##    "else": [same form, may be empty]}
##   `band` is the hysteresis: "co2 > 1.0 band 0.3" switches on above 1.0 and off again below 0.7.
##   The controller adds "lit" (bool) to rows and conditions so the editor can show what is true now.
const OPS := [">", "<", ">=", "<=", "=", "!="]
const RETRY := 3.0                        ## s until a program that stopped on an error is started again
const REFRESH := 1.0

var vm := LogicVM.new()
var _ids := PackedInt64Array()            ## uids in reach, oldest first
var _by_name := {}                        ## lower-case name -> uid. Uids, not references: two chips would keep each other alive
var _name_of := {}                        ## uid -> name
var _keys := {}                           ## uid -> {lower-case key: [real key, enum options | null, is_action]}
var _seen := PackedInt64Array()           ## instance ids of our nets when we last looked
var _age := INF
var _retry := 0.0
var _held := {}                           ## last value written to action controls, to press them once per rising edge
var _rule_fault := ""
var _write_t := 0.0

func _setup() -> void:
	priority = 0
	settings = {"run": true, "dial": 0.0}
	state = {"source": "", "rules": [], "out": 0.0}

func demand(port: int) -> float: return super.demand(port) if port == 0 else 0.0

# ------------------------------------------------------------------------------------------------- reach and names
func data_devices() -> Array:
	_look()
	var out := []
	for id in _ids:
		if structure.devices.has(id): out.append(structure.devices[id])
	return out
func _look() -> void:
	var moved := _age > REFRESH or _seen.size() != nets.size()
	if not moved:
		for i in nets.size():
			if nets[i] == null or nets[i].get_instance_id() != _seen[i]: moved = true
	if moved: _refresh()

## The name programs use for a machine: its label or type in lower case, "_2", "_3"... when several share it.
func device_name(d: Device) -> String:
	_look()
	return _name_of.get(d.uid, "")

func find_device(name_: String) -> Device:
	_look()
	if name_ == "self": return self
	return structure.devices.get(_by_name.get(name_, _by_name.get(slug(name_), 0)))

static func slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower().strip_edges():
		out += ch if ch.is_valid_ascii_identifier() or ch.is_valid_int() else "_"
	return out

func _refresh() -> void:
	_age = 0.0; _seen.clear()
	for n: Net in nets: _seen.append(n.get_instance_id() if n else 0)
	var found := {uid: self}
	for n: Net in nets: _collect(n, found)
	for d: Device in found.values():
		if d != self and _on_data(d):
			for i in d.nets.size():
				if d.port_type(i) == Defs.NET_POWER: _collect(d.nets[i], found)
	for d: Device in found.values():
		for i in d.nets.size():
			if d.port_type(i) == Defs.NET_GAS or d.port_type(i) == Defs.NET_WATER: _collect(d.nets[i], found)
	found.erase(uid)
	var ids := found.keys(); ids.sort()
	_ids.clear(); _by_name.clear(); _name_of.clear(); _keys.clear()
	for id in ids:
		var d: Device = found[id]
		var base := slug(d.display_name()); var n := base; var k := 2
		while _by_name.has(n) or n == "self": n = "%s_%d" % [base, k]; k += 1
		_ids.append(id); _by_name[n] = id; _name_of[id] = n

func _collect(n: Net, into: Dictionary) -> void:
	if n == null: return
	for p in n.ports: if (p[0] as Device).finished(): into[(p[0] as Device).uid] = p[0]
func _on_data(d: Device) -> bool:
	var mine := net_named("data")
	if mine == null: return false
	for n: Net in d.nets:
		if n == mine: return true
	return false

## [real key, enum options or null, is it a button] for a key typed in any case, or [] when the machine has no such key.
func _key(d: Device, key: String) -> Array:
	var m: Dictionary = _keys.get(d.uid, {})
	if m.is_empty():
		for k in d.logic_keys(): m[String(k).to_lower()] = [k, null, false]
		for c in d.controls():
			m[String(c.key).to_lower()] = [c.key, c.get("options") if c.type == "enum" else null, c.type == "action"]
		_keys[d.uid] = m
	return m.get(key.to_lower(), [])

func _fetch(d: Device, k: Array) -> float:
	if d == self: return _self_get(k[0])
	if k[1] is Array:
		var v: Variant = d.get_control(k[0])
		return float((k[1] as Array).find(v))
	return d.logic_get(k[0])

func _store(d: Device, k: Array, v: float) -> void:
	if k[2]:
		var id := "%d:%s" % [d.uid, k[0]]
		if v > 0.5 and _held.get(id, 0.0) <= 0.5: d.set_control(k[0], true)
		_held[id] = v
	elif d == self and k[0] == "out": state.out = v
	else:
		d.logic_set(k[0], v)
		if k[1] is Array: _keys.erase(d.uid)            # another mode may offer other controls

func _self_get(key: String) -> float:
	match key:
		"out": return state.out
		"dial": return settings.dial
	return super.logic_get(key)

# ------------------------------------------------------------------------------------------------- host interface of the chip
func vm_read(name_: String, key: String) -> Variant:
	var d := find_device(name_)
	if d == null: return "no device '%s' in reach" % name_
	var k := _key(d, key)
	if k.is_empty(): return "'%s' has no '%s'" % [name_, key]
	return _fetch(d, k)
func vm_write(name_: String, key: String, value: float) -> String:
	var d := find_device(name_)
	if d == null: return "no device '%s' in reach" % name_
	var k := _key(d, key)
	if k.is_empty(): return "'%s' has no '%s'" % [name_, key]
	_store(d, k, value)
	return ""
func vm_group(kind: String) -> Array:
	var want := slug(kind)
	return data_devices().filter(func(d: Device) -> bool: return d.def_id == want or slug(d.def.get("name", "")) == want)
func vm_group_read(d: Device, key: String) -> float:
	var k := _key(d, key)
	return NAN if k.is_empty() else _fetch(d, k)
func vm_group_write(d: Device, key: String, value: float) -> void:
	var k := _key(d, key)
	if not k.is_empty(): _store(d, k, value)

## Compiles state.source and starts it from the top. Returns "" or the error, which names the line.
func compile() -> String:
	_retry = 0.0
	return vm.compile(state.source)

# ------------------------------------------------------------------------------------------------- rules
static func new_rule() -> Dictionary: return {"on": true, "when": [], "then": [], "else": []}

func _device_of(row: Dictionary) -> Device:
	var id: Variant = row.get("dev", 0)
	if id is String: return find_device(id)
	if int(id) == uid: return self
	return structure.devices.get(int(id)) if _name_of.has(int(id)) else null

func _condition(c: Dictionary) -> bool:
	var d := _device_of(c)
	if d == null: _rule_fault = "a machine in a rule is out of reach"; return false
	var k := _key(d, c.get("key", ""))
	if k.is_empty(): _rule_fault = "%s has no '%s'" % [d.display_name(), c.get("key", "")]; return false
	var v := _fetch(d, k); var want: float = c.get("value", 0.0)
	var band: float = absf(c.get("band", 0.0)) if c.get("lit", false) else 0.0
	match c.get("op", ">"):
		">": return v > want - band
		">=": return v >= want - band
		"<": return v < want + band
		"<=": return v <= want + band
		"=": return absf(v - want) <= maxf(0.001, band)
		"!=": return absf(v - want) > 0.001
	return false

func _apply(list: Array, edge: bool) -> void:
	for a: Dictionary in list:
		var d := _device_of(a)
		if d == null: _rule_fault = "a machine in a rule is out of reach"; continue
		var k := _key(d, a.get("key", ""))
		if k.is_empty(): _rule_fault = "%s has no '%s'" % [d.display_name(), a.get("key", "")]; continue
		var v: float = a.get("value", 0.0)
		if k[2]:
			if edge: d.set_control(k[0], true)
		elif edge or absf(_fetch(d, k) - v) > 0.0001: _store(d, k, v)

func _run_rules() -> void:
	if _write_t <= 0.0: _rule_fault = ""
	for r: Dictionary in state.rules:
		if not r.get("on", true): continue
		var when: Array = r.get("when", [])
		if when.is_empty(): r.lit = false; continue
		var all := true
		for c: Dictionary in when:
			c.lit = _condition(c)
			all = all and c.lit
		var edge: bool = r.get("lit") != all
		r.lit = all
		# Rows hold their outputs, but only touch them once a second so two rows never make a relay chatter.
		if edge or _write_t <= 0.0: _apply(r.get("then", []) if all else r.get("else", []), edge)

## One line of plain text for a row, for lists and the handbook.
func rule_text(r: Dictionary) -> String:
	var one := func(x: Dictionary, op: String) -> String:
		var d := _device_of(x)
		return "%s.%s %s %s" % [d.display_name() if d else "?", x.get("key", "?"), op, String.num(x.get("value", 0.0), 3).trim_suffix(".0")]
	var a := []; var b := []; var e := []
	for c: Dictionary in r.get("when", []): a.append(one.call(c, c.get("op", ">")))
	for t: Dictionary in r.get("then", []): b.append(one.call(t, "="))
	for t: Dictionary in r.get("else", []): e.append(one.call(t, "="))
	return "If %s then %s%s" % [" and ".join(a), ", ".join(b), " else " + ", ".join(e) if e.size() > 0 else ""]

# ------------------------------------------------------------------------------------------------- device
func tick(dt: float) -> void:
	active = false
	if not on: status = "Switched off"; return
	if powered < 0.3: status = "No power"; return
	_age += dt; _write_t -= dt
	_look()
	_run_rules()
	if _write_t <= 0.0: _write_t = 1.0
	if settings.run and vm.size() > 0:
		if vm.fault != "":
			_retry += dt
			if _retry >= RETRY: _retry = 0.0; vm.restart()
		else: vm.run(self, dt)
	active = (settings.run and vm.size() > 0 and vm.fault == "" and not vm.halted) or not state.rules.is_empty()
	if vm.error != "": status = vm.error
	elif settings.run and vm.fault != "": status = vm.fault
	elif _rule_fault != "": status = _rule_fault.left(1).to_upper() + _rule_fault.substr(1)
	elif vm.size() == 0 and state.rules.is_empty(): status = "Nothing to run"
	elif settings.run and vm.halted: status = "Program finished" if state.rules.is_empty() else ""
	else: status = ""

func readouts() -> Array:
	return [
		{"key": "machines", "label": "Machines in reach", "value": _ids.size(), "unit": ""},
		{"key": "rows", "label": "Rules", "value": state.rules.size(), "unit": ""},
		{"key": "line", "label": "Program line", "value": vm.current_line() if vm.size() > 0 else 0, "unit": ""},
		{"key": "out", "label": "Output", "value": state.out, "unit": ""},
	]
func controls() -> Array:
	return [
		{"key": "run", "label": "Run program", "type": "toggle"},
		{"key": "dial", "label": "Dial, for your programs", "type": "number", "min": -10000.0, "max": 10000.0, "step": 0.1, "unit": ""},
		{"key": "restart", "label": "Restart program", "type": "action"},
	]
func set_control(key: String, value: Variant) -> void:
	if key == "restart": _retry = 0.0; vm.restart()
	else: super.set_control(key, value)

func to_data() -> Dictionary:
	state.vm = vm.snapshot()
	return super.to_data()
func from_data(d: Dictionary) -> void:
	super.from_data(d)
	compile(); vm.restore(state.get("vm", {}))
