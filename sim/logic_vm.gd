class_name LogicVM
extends RefCounted
## The chip language of the logic controller: one instruction per line, 16 registers, at most 128 lines.
## `compile(source)` returns "" or an error naming the line. `run(host, dt)` executes a slice every simulation step.
## The host (sim/devices/logic.gd) offers:
##   vm_read(device_name, key) -> float, or a String saying why not     vm_write(device_name, key, value) -> "" or why not
##   vm_group(kind) -> Array of Device                                   vm_group_read(device, key) -> float (NAN if absent)
## NAN means "no reading": every comparison with it is false and writing it does nothing.
## HELP and EXAMPLES at the bottom are data for the editor window and the handbook.

const MAX_LINES := 128
const REGS := 16
const BUDGET := 120              ## work units per 0.1 s; most instructions cost 1, device access costs 4
const DEVICE_COST := 4
const CALL_DEPTH := 16

enum Op { MOVE, READ, WRITE, TOTAL, MEAN, LEAST, MOST, WRITEALL,
	ADD, SUB, MUL, DIV, MOD, MIN, MAX, POW, ABS, FLOOR, ROUND, SQRT, SIN, CLAMP, RAND,
	LT, LE, GT, GE, EQ, NE, AND, OR, NOT, ISNAN, SELECT,
	JUMP, CALL, RET, JLT, JLE, JGT, JGE, JEQ, JNE, JZ, JNZ, JNAN,
	YIELD, SLEEP, HALT, CLOCK, HOUR }

## word -> [op, operand kinds]. r = register written, v = value, d = device, k = key, g = kind of machine, l = label
const WORDS := {
	"move": [Op.MOVE, "rv"], "read": [Op.READ, "rdk"], "write": [Op.WRITE, "dkv"],
	"total": [Op.TOTAL, "rgk"], "mean": [Op.MEAN, "rgk"], "least": [Op.LEAST, "rgk"], "most": [Op.MOST, "rgk"], "writeall": [Op.WRITEALL, "gkv"],
	"add": [Op.ADD, "rvv"], "sub": [Op.SUB, "rvv"], "mul": [Op.MUL, "rvv"], "div": [Op.DIV, "rvv"], "mod": [Op.MOD, "rvv"],
	"min": [Op.MIN, "rvv"], "max": [Op.MAX, "rvv"], "pow": [Op.POW, "rvv"], "abs": [Op.ABS, "rv"], "floor": [Op.FLOOR, "rv"],
	"round": [Op.ROUND, "rv"], "sqrt": [Op.SQRT, "rv"], "sin": [Op.SIN, "rv"], "clamp": [Op.CLAMP, "rvvv"], "rand": [Op.RAND, "r"],
	"lt": [Op.LT, "rvv"], "le": [Op.LE, "rvv"], "gt": [Op.GT, "rvv"], "ge": [Op.GE, "rvv"], "eq": [Op.EQ, "rvv"], "ne": [Op.NE, "rvv"],
	"and": [Op.AND, "rvv"], "or": [Op.OR, "rvv"], "not": [Op.NOT, "rv"], "isnan": [Op.ISNAN, "rv"], "select": [Op.SELECT, "rvvv"],
	"jump": [Op.JUMP, "l"], "call": [Op.CALL, "l"], "ret": [Op.RET, ""],
	"jlt": [Op.JLT, "vvl"], "jle": [Op.JLE, "vvl"], "jgt": [Op.JGT, "vvl"], "jge": [Op.JGE, "vvl"], "jeq": [Op.JEQ, "vvl"], "jne": [Op.JNE, "vvl"],
	"jz": [Op.JZ, "vl"], "jnz": [Op.JNZ, "vl"], "jnan": [Op.JNAN, "vl"],
	"yield": [Op.YIELD, ""], "sleep": [Op.SLEEP, "v"], "halt": [Op.HALT, ""], "clock": [Op.CLOCK, "r"], "hour": [Op.HOUR, "r"],
}
const KIND_NAMES := {"r": "a register", "v": "a value", "d": "a device", "k": "a key", "g": "a kind of machine", "l": "a label"}

var error := ""                                ## compile error, "" when the program is good
var fault := ""                                ## runtime error; the program has stopped
var halted := false                            ## stopped by `halt`
var pc := 0
var executed := 0                              ## instructions run in the last step, for the editor
var _mem := PackedFloat64Array()               ## 16 registers, then the constants of the program
var _code: Array[Array] = []                   ## [op, operand...]
var _lines := PackedInt32Array()               ## source line of each instruction
var _calls := PackedInt32Array()
var _sleep := 0.0
var _names := {}                               ## alias/define name -> ["reg", index] | ["dev", name] | ["num", value]
var _labels := {}

func _init() -> void: _mem.resize(REGS)

func size() -> int: return _code.size()
func current_line() -> int: return _lines[clampi(pc, 0, _lines.size() - 1)] if _lines.size() > 0 else 0
func reg(i: int) -> float: return _mem[i]
func sleeping() -> float: return maxf(0.0, _sleep)

func restart() -> void:
	pc = 0; halted = false; fault = ""; _sleep = 0.0; _calls.clear()
	for i in REGS: _mem[i] = 0.0

func snapshot() -> Dictionary:
	return {"pc": pc, "halted": halted, "sleep": _sleep, "calls": _calls.duplicate(), "regs": _mem.slice(0, REGS)}
func restore(d: Dictionary) -> void:
	if error != "" or d.is_empty(): return
	pc = clampi(d.pc, 0, _code.size()); halted = d.halted; _sleep = d.sleep; _calls = d.calls
	for i in REGS: _mem[i] = d.regs[i]

# ---------------------------------------------------------------------------------------------------- compiler
func compile(source: String) -> String:
	error = ""; _code.clear(); _lines.clear(); _names.clear(); _labels.clear()
	_mem.resize(REGS); restart()
	var text := source.split("\n")
	while text.size() > 0 and text[text.size() - 1].strip_edges() == "": text.remove_at(text.size() - 1)
	if text.size() > MAX_LINES:
		return _fail(MAX_LINES + 1, "the chip holds %d lines, this is %d" % [MAX_LINES, text.size()])
	# pass 1: names and labels, so they may be used above the line that defines them
	var todo: Array = []                       # [line number, tokens]
	for i in text.size():
		var t := _tokens(text[i])
		if t.is_empty(): continue
		if t[0] == "\"": return _fail(i + 1, "a quote is not closed")
		if t[0].ends_with(":") and t[0].length() > 1:
			var l := t[0].trim_suffix(":").to_lower()
			var bad := _name_problem(l)
			if bad != "": return _fail(i + 1, bad)
			_labels[l] = todo.size()
			t.remove_at(0)
			if t.is_empty(): continue
		var word := t[0].to_lower()
		if word == "alias" or word == "define":
			var e := _define(word, t)
			if e != "": return _fail(i + 1, e)
			continue
		if not WORDS.has(word): return _fail(i + 1, "unknown instruction '%s'" % t[0])
		todo.append([i + 1, t])
	# pass 2: operands
	for e in todo:
		var line: int = e[0]; var t: PackedStringArray = e[1]
		var w: Array = WORDS[t[0].to_lower()]; var kinds: String = w[1]
		if t.size() - 1 != kinds.length():
			return _fail(line, "'%s' takes %d operand%s, got %d" % [t[0], kinds.length(), "" if kinds.length() == 1 else "s", t.size() - 1])
		var ins: Array = [w[0]]
		for i in kinds.length():
			var o: Variant = _operand(kinds[i], t[i + 1])
			if o == null: return _fail(line, "'%s' is not %s" % [t[i + 1].trim_prefix("\""), KIND_NAMES[kinds[i]]])
			ins.append(o)
		_code.append(ins); _lines.append(line)
	return ""

func _fail(line: int, why: String) -> String:
	error = "Line %d: %s" % [line, why]
	_code.clear(); _lines.clear()
	return error

## Splits a line on blanks and commas. Quoted text stays one token and keeps its opening quote as a marker.
static func _tokens(line: String) -> PackedStringArray:
	var out := PackedStringArray(); var cur := ""; var quoted := false
	for ch in line:
		if quoted:
			if ch == "\"": out.append(cur); cur = ""; quoted = false
			else: cur += ch
		elif ch == "#": break
		elif ch == "\"":
			if cur != "": out.append(cur)
			cur = "\""; quoted = true
		elif ch == " " or ch == "\t" or ch == "," or ch == "\r":
			if cur != "": out.append(cur); cur = ""
		else: cur += ch
	if quoted: return PackedStringArray(["\""])
	if cur != "": out.append(cur)
	return out

func _name_problem(n: String) -> String:
	if not n.is_valid_ascii_identifier(): return "'%s' is not a usable name" % n
	if WORDS.has(n) or n == "alias" or n == "define" or _register(n) >= 0: return "'%s' is a reserved word" % n
	if _labels.has(n) or _names.has(n): return "'%s' is already used" % n
	return ""

func _define(word: String, t: PackedStringArray) -> String:
	if t.size() != 3: return "'%s' takes a name and %s" % [word, "a number" if word == "define" else "a register or device"]
	var n := t[1].to_lower(); var bad := _name_problem(n)
	if bad != "": return bad
	if word == "define":
		if not t[2].is_valid_float(): return "'%s' is not a number" % t[2]
		_names[n] = ["num", t[2].to_float()]
	elif _register(t[2]) >= 0: _names[n] = ["reg", _register(t[2])]
	else: _names[n] = ["dev", t[2].trim_prefix("\"").to_lower()]
	return ""

static func _register(s: String) -> int:
	s = s.to_lower()
	if s.length() < 2 or s[0] != "r" or not s.substr(1).is_valid_int(): return -1
	var i := s.substr(1).to_int()
	return i if i >= 0 and i < REGS else -1

func _operand(kind: String, s: String) -> Variant:
	var low := s.to_lower(); var known: Array = _names.get(low, [])
	match kind:
		"r":
			if known.size() > 0 and known[0] == "reg": return known[1]
			return _register(s) if _register(s) >= 0 else null
		"v":
			if known.size() > 0: return known[1] if known[0] == "reg" else (_constant(known[1]) if known[0] == "num" else null)
			if _register(s) >= 0: return _register(s)
			if low == "nan": return _constant(NAN)
			return _constant(s.to_float()) if s.is_valid_float() else null
		"d":
			if known.size() > 0: return known[1] if known[0] == "dev" else null
			return low.trim_prefix("\"") if _register(s) < 0 and not s.is_valid_float() else null
		"l": return _labels.get(low)
	return low.trim_prefix("\"") if not s.is_valid_float() else null       # key or kind

func _constant(v: float) -> int:
	_mem.append(v)
	return _mem.size() - 1

# ---------------------------------------------------------------------------------------------------- runtime
func run(host: Object, dt: float) -> void:
	executed = 0
	if error != "" or fault != "" or halted or _code.is_empty(): return
	if _sleep > 0.0:
		_sleep -= dt
		if _sleep > 1e-6: return
	var left := maxi(BUDGET, int(BUDGET * dt / Defs.SIM_DT))
	while left > 0:
		if pc >= _code.size(): pc = 0; return            # the end of the program is an implicit yield and restart
		var c: Array = _code[pc]
		pc += 1; left -= 1; executed += 1
		match c[0]:
			Op.MOVE: _mem[c[1]] = _mem[c[2]]
			Op.READ:
				left -= DEVICE_COST
				var v: Variant = host.vm_read(c[2], c[3])
				if v is String: _stop(v); return
				_mem[c[1]] = v
			Op.WRITE:
				left -= DEVICE_COST
				if not is_nan(_mem[c[3]]):
					var why: String = host.vm_write(c[1], c[2], _mem[c[3]])
					if why != "": _stop(why); return
			Op.TOTAL, Op.MEAN, Op.LEAST, Op.MOST:
				var g: Array = host.vm_group(c[2]); left -= DEVICE_COST * g.size()
				_mem[c[1]] = _reduce(host, c[0], g, c[3])
			Op.WRITEALL:
				var g: Array = host.vm_group(c[1]); left -= DEVICE_COST * g.size()
				if not is_nan(_mem[c[3]]):
					for d in g: host.vm_group_write(d, c[2], _mem[c[3]])
			Op.ADD: _mem[c[1]] = _mem[c[2]] + _mem[c[3]]
			Op.SUB: _mem[c[1]] = _mem[c[2]] - _mem[c[3]]
			Op.MUL: _mem[c[1]] = _mem[c[2]] * _mem[c[3]]
			Op.DIV: _mem[c[1]] = _mem[c[2]] / _mem[c[3]] if _mem[c[3]] != 0.0 else NAN
			Op.MOD: _mem[c[1]] = fposmod(_mem[c[2]], _mem[c[3]]) if _mem[c[3]] != 0.0 else NAN
			Op.MIN: _mem[c[1]] = minf(_mem[c[2]], _mem[c[3]])
			Op.MAX: _mem[c[1]] = maxf(_mem[c[2]], _mem[c[3]])
			Op.POW: _mem[c[1]] = pow(_mem[c[2]], _mem[c[3]])
			Op.ABS: _mem[c[1]] = absf(_mem[c[2]])
			Op.FLOOR: _mem[c[1]] = floorf(_mem[c[2]])
			Op.ROUND: _mem[c[1]] = roundf(_mem[c[2]])
			Op.SQRT: _mem[c[1]] = sqrt(_mem[c[2]]) if _mem[c[2]] >= 0.0 else NAN
			Op.SIN: _mem[c[1]] = sin(_mem[c[2]])
			Op.CLAMP: _mem[c[1]] = clampf(_mem[c[2]], _mem[c[3]], _mem[c[4]])
			Op.RAND: _mem[c[1]] = randf()
			Op.LT: _mem[c[1]] = float(_mem[c[2]] < _mem[c[3]])
			Op.LE: _mem[c[1]] = float(_mem[c[2]] <= _mem[c[3]])
			Op.GT: _mem[c[1]] = float(_mem[c[2]] > _mem[c[3]])
			Op.GE: _mem[c[1]] = float(_mem[c[2]] >= _mem[c[3]])
			Op.EQ: _mem[c[1]] = float(_same(_mem[c[2]], _mem[c[3]]))
			Op.NE: _mem[c[1]] = float(not _same(_mem[c[2]], _mem[c[3]]))
			Op.AND: _mem[c[1]] = float(_true(_mem[c[2]]) and _true(_mem[c[3]]))
			Op.OR: _mem[c[1]] = float(_true(_mem[c[2]]) or _true(_mem[c[3]]))
			Op.NOT: _mem[c[1]] = float(not _true(_mem[c[2]]))
			Op.ISNAN: _mem[c[1]] = float(is_nan(_mem[c[2]]))
			Op.SELECT: _mem[c[1]] = _mem[c[3]] if _true(_mem[c[2]]) else _mem[c[4]]
			Op.JUMP: pc = c[1]
			Op.CALL:
				if _calls.size() >= CALL_DEPTH: _stop("calls nested deeper than %d" % CALL_DEPTH); return
				_calls.append(pc); pc = c[1]
			Op.RET:
				if _calls.is_empty(): _stop("'ret' without 'call'"); return
				pc = _calls[_calls.size() - 1]; _calls.resize(_calls.size() - 1)
			Op.JLT: if _mem[c[1]] < _mem[c[2]]: pc = c[3]
			Op.JLE: if _mem[c[1]] <= _mem[c[2]]: pc = c[3]
			Op.JGT: if _mem[c[1]] > _mem[c[2]]: pc = c[3]
			Op.JGE: if _mem[c[1]] >= _mem[c[2]]: pc = c[3]
			Op.JEQ: if _same(_mem[c[1]], _mem[c[2]]): pc = c[3]
			Op.JNE: if not _same(_mem[c[1]], _mem[c[2]]): pc = c[3]
			Op.JZ: if not _true(_mem[c[1]]): pc = c[2]
			Op.JNZ: if _true(_mem[c[1]]): pc = c[2]
			Op.JNAN: if is_nan(_mem[c[1]]): pc = c[2]
			Op.YIELD: return
			Op.SLEEP:
				_sleep = clampf(_mem[c[1]], 0.0, 86400.0) if not is_nan(_mem[c[1]]) else 0.0
				return
			Op.HALT: halted = true; pc -= 1; return
			Op.CLOCK: _mem[c[1]] = Sim.time
			Op.HOUR: _mem[c[1]] = Game.day_phase() * 24.0

func _stop(why: String) -> void:
	pc -= 1; fault = "Line %d: %s" % [current_line(), why]

static func _true(v: float) -> bool: return absf(v) > 1e-9 and not is_nan(v)
static func _same(a: float, b: float) -> bool: return a == b or absf(a - b) <= 1e-6 * maxf(1.0, absf(a))

func _reduce(host: Object, op: int, group: Array, key: String) -> float:
	var sum := 0.0; var lo := INF; var hi := -INF; var n := 0
	for d in group:
		var v: float = host.vm_group_read(d, key)
		if is_nan(v): continue
		sum += v; lo = minf(lo, v); hi = maxf(hi, v); n += 1
	if op == Op.TOTAL: return sum
	if n == 0: return NAN
	return sum / n if op == Op.MEAN else (lo if op == Op.LEAST else hi)

# ---------------------------------------------------------------------------------------------------- data for the editor and the handbook
## [what you type, what it does]
const HELP := [
	["# text", "A comment. Everything after # is ignored."],
	["name:", "A label to jump to."],
	["alias name r3", "Gives a register a name."],
	["alias name \"Air monitor\"", "Gives a machine a short name. Machines are known by their label, or by type: air_monitor, active_vent_2."],
	["define NAME 21.5", "Names a number."],
	["read r0 mon co2", "Reads a value from a machine. Every machine has On, Active and Power. No reading gives nan."],
	["write vent target r0", "Sets a value on a machine. On is 1 or 0. Modes count from 0. Writing nan does nothing."],
	["mean r0 battery charge", "Average over every machine of one kind. Also total, least and most."],
	["writeall wall_lamp On 0", "Sets the same value on every machine of one kind."],
	["move r0 5", "Puts a value in a register."],
	["add r0 r1 2", "r0 = r1 + 2. Also sub, mul, div, mod, min, max, pow."],
	["abs r0 r1", "Also floor, round, sqrt, sin (radians), not."],
	["clamp r0 r1 0 100", "Keeps r1 between two limits."],
	["gt r0 r1 5", "1 if true, else 0. Also lt, le, ge, eq, ne, and, or, isnan."],
	["select r0 r1 10 20", "10 if r1 is true, else 20."],
	["jump name", "Goes to a label."],
	["jgt r0 5 name", "Goes there if r0 > 5. Also jlt, jle, jge, jeq, jne. Never jumps on nan."],
	["jz r0 name", "Goes there if r0 is 0. Also jnz (not 0) and jnan (no reading)."],
	["call name", "Runs a subroutine that ends with ret."],
	["sleep 2", "Waits that many seconds."],
	["yield", "Waits for the next tick, a tenth of a second."],
	["halt", "Stops the program."],
	["clock r0", "Seconds since the start. hour r0 gives the time of day, 0 to 24. rand r0 gives 0 to 1."],
	["read r0 self dial", "The dial on the controller itself. write self out r0 shows a number for people and other controllers."],
]

## Programs that work as they are with unlabelled machines, unless `note` says otherwise.
const EXAMPLES := [
	{"id": "keep_oxygen", "title": "Keep the oxygen level", "needs": ["wall_monitor", "room_vent"],
		"note": "Put the active vent on a pipe of pure oxygen.",
		"source": """# Tops up oxygen from a pipe of pure oxygen.
alias mon air_monitor
alias vent active_vent
define WANT 21.5
define LOW 20.5
define HIGH 22.5
  read r0 mon o2
  read r1 mon pressure
  jnan r0 wait          # dead sensor: change nothing
  jgt r0 HIGH shut
  jgt r0 LOW wait
  sub r2 WANT r0        # kPa of oxygen missing
  add r2 r2 r1          # so fill the room that much higher
  write vent mode 0
  write vent target r2
  write vent On 1
  jump wait
shut:
  write vent On 0
wait:
  sleep 1
"""},
	{"id": "scrub_co2", "title": "Scrub CO2 on demand", "needs": ["wall_monitor", "scrubber_lime"],
		"note": "Saves power and cartridges. An alarm on the same cable goes off above 2 kPa.",
		"source": """# Runs every lime scrubber only while the air is stale.
alias mon air_monitor
define START 0.6
define STOP 0.25
define BAD 2
  read r0 mon co2
  jnan r0 run           # cannot see: assume the worst
  gt r1 r0 BAD
  writeall alarm trip r1
  jgt r0 START run
  jge r0 STOP wait
  writeall lime_scrubber On 0
  jump wait
run:
  writeall lime_scrubber On 1
wait:
  sleep 1
"""},
	{"id": "shed_load", "title": "Shed load on low battery", "needs": ["battery_small", "light_wall"],
		"note": "Keep the controller itself on high priority.",
		"source": """# Turns off what can wait when the batteries run down.
alias shed r15          # 1 while things are switched off
define LOW 25
define FULL 60
  mean r0 battery charge
  jnan r0 wait          # no battery on this circuit
  jlt r0 LOW cut
  jlt r0 FULL wait
  jz shed wait
  move shed 0
  call set
  jump wait
cut:
  move shed 1
  call set
wait:
  sleep 2
  jump done
set:
  not r1 shed
  writeall wall_lamp On r1
  writeall ceiling_lamp On r1
  writeall floodlight On r1
  writeall heater On r1
  writeall fabricator On r1
  writeall arc_smelter On r1
  ret
done:
"""},
	{"id": "moon_pool", "title": "Hold a moon pool through the tide", "needs": ["wall_monitor", "room_vent"],
		"note": "The monitor and the vent hang in the moon pool room. The vent needs a breathable mix in its pipe.",
		"source": """# Follows the sea at floor level so the pool stays put.
# Too much gas bubbles out on its own; too little lets the water in.
alias mon air_monitor
alias vent active_vent
define GAP 0.4          # kPa: 4 cm of water
  read r0 mon sea
  read r1 mon pressure
  jnan r0 wait
  sub r2 r0 r1          # what is missing
  write self out r2
  gt r3 r2 15           # losing badly
  writeall alarm trip r3
  jlt r2 0.1 shut
  jlt r2 GAP wait
  add r0 r0 2
  write vent mode 0
  write vent target r0
  write vent On 1
  jump wait
shut:
  write vent On 0
wait:
  sleep 0.5
"""},
	{"id": "airlock_safety", "title": "Airlock safety", "needs": ["door_actuator", "door_actuator", "wall_monitor"],
		"note": "Label the two door actuators Inner door and Outer door. The monitor hangs between them.",
		"source": """# Never two doors open, and never the inner one on water.
alias inner "Inner door"
alias outer "Outer door"
alias mon air_monitor
  read r0 inner is_open
  read r1 outer is_open
  read r2 mon water     # cm on the floor of the lock
  jz r0 fine            # inner door shut: nothing to guard
  jnz r1 both
  jlt r2 10 fine
  write inner open 0
  jump warn
both:
  write outer open 0
warn:
  writeall alarm trip 2
  sleep 3
  jump end
fine:
  writeall alarm trip 0
end:
"""},
]
