extends Device
## Shared behaviour of the power and gas machines: why it stopped, how gas moves, common readouts.
## A gas "end" below is a Net or a Compartment; both have `mix` and `pressure()`.

const Hazards := preload("res://sim/devices/_hazards.gd")
const RJ := 8.314462                      ## J/(mol K)
const WORK_SCALE := 120.0                 ## compressors run this much faster than real ones, like everything else here
const FRICTION := 8.0                     ## J/mol even when gas runs downhill
const PIPE_SAFE := 5500.0                 ## default outlet limit: plain pipe bursts at 6000 kPa
const GAS_LABELS: Array[String] = ["Oxygen", "Nitrogen", "Carbon dioxide", "Helium", "Hydrogen"]
const GAS_KEYS: Array[String] = ["o2", "n2", "co2", "he", "h2"]

var flow := 0.0                           ## mol/s moved in the last step
var idle := false                         ## nothing to do: draws standby power only
var _held := false                        ## reached its set pressure and waits for it to fall a little

# ---- why it stopped --------------------------------------------------------------------------------------------
## Damage, switch and flooding. "" when the machine could run.
func fault() -> String:
	if stage == 0: return Assembly.needs_text(self)
	if hp <= 0.0: return "Broken. Weld it."
	if not on: return "Switched off"
	var place: String = def.get("place", "indoor")
	if place == "indoor":
		var r := room()
		if r == null: return "Needs a dry room"
		if drowned(r): return "Under water"
	elif place == "outdoor" and room() != null: return "Needs open water"
	return ""

func drowned(r: Compartment) -> bool:
	if r.water <= 0.001: return false
	var h: float = (def.get("size", Vector3.ONE) as Vector3).y; var y := xform.origin.y
	match def.get("mount", "floor"):
		"wall": y -= h * 0.25
		"ceiling": y -= h
		_: y += minf(h * 0.35, 0.6)
	return r.flooded() or r.is_wet_at(y)

func power_fault() -> String:
	if powered >= 0.05: return ""
	for i in ports().size():
		if port_type(i) == Defs.NET_POWER: return "No power" if connected(i) else "No power cable"
	return ""

## Has `value` reached `limit`? Stays true until it falls back by `gap`, so machines do not chatter around a set point.
func reached(value: float, limit: float, gap := -1.0) -> bool:
	if gap < 0.0: gap = minf(limit * 0.03, 150.0)
	_held = value >= limit - (gap if _held else 0.05)
	return _held

## For machines where the use key works the handle: the other key opens the window.
func open_window() -> bool:
	if Game.ui == null or not Game.ui.has_method("open_device"): return false
	Game.ui.open_device(self)
	return true

func connected(i: int) -> bool:
	var n := net(i)
	return n != null and not n.lines.is_empty()

## Sets the state of a machine that cannot work. Returns true so ticks can `return` on it.
func stopped(why: String) -> bool:
	if why == "": return false
	status = why; active = false; flow = 0.0
	return true

func demand(_port: int) -> float:
	if not on or hp <= 0.0: return 0.0
	var w: float = def.get("watts", 0.0)
	return minf(w, standby_watts()) if idle else w
func standby_watts() -> float: return 8.0

## How many machines of the same kind work within `radius` metres. They share the same water or vent.
func crowd(radius: float) -> int:
	var k := 0
	for d: Device in structure.devices.values():
		if d != self and d.def.get("script", "") == def.script and d.on and d.hp > 0.0 and d.stage != 0 and d.xform.origin.distance_to(xform.origin) < radius: k += 1
	return k

static func storm_level() -> float:
	var h := Game.sys("hazards")
	return clampf(float(h.call("storm_level")), 0.0, 1.0) if h and h.has_method("storm_level") else 0.0

# ---- moving gas -----------------------------------------------------------------------------------------------
static func gas_space(e: RefCounted) -> float: return e.gas_volume() if e is Compartment else e.volume
## Pressure change per mole added, kPa/mol.
static func kpa_per_mol(e: RefCounted) -> float: return Defs.R * e.mix.temp / maxf(gas_space(e), 1e-6)

static func put(e: RefCounted, m: GasMix) -> void:
	if e is Compartment:
		var r := e as Compartment
		r.add_gas(m)
		# gas trapped under the ceiling of a full room pushes the water down and out of any opening
		if r.flooded(): r.p_full = maxf(r.p_full, r.mix.pressure(r.gas_volume()))
	else: (e as Net).mix.merge(m)

## Flow through a hole of `area` m2, mol/s (choked above about 2:1).
static func orifice(p_from: float, p_to: float, area: float, m: GasMix) -> float:
	if p_from <= p_to: return 0.0
	return 0.6 * area * p_from * 1000.0 / sqrt(m.molar_mass() * RJ * m.temp) * minf(1.0, sqrt((p_from - p_to) / p_from) * 1.4)

## Lets gas run from high to low pressure. Returns moles moved, + means a to b. Set one_way to never flow back.
static func equalise(a: RefCounted, b: RefCounted, area: float, dt: float, one_way := false, b_max := INF) -> float:
	var pa: float = a.pressure(); var pb: float = b.pressure()
	var dp := absf(pa - pb)
	if dp < 0.05 or (one_way and pb >= pa): return 0.0
	var from := a if pa > pb else b; var to := b if pa > pb else a
	var n := minf(orifice(maxf(pa, pb), minf(pa, pb), area, from.mix) * dt, 0.5 * dp / (kpa_per_mol(from) + kpa_per_mol(to)))
	if b_max < INF: n = minf(n, maxf(0.0, b_max - pb) / kpa_per_mol(b))
	if n <= 1e-9: return 0.0
	put(to, from.mix.take(n))
	return n if to == b else -n

## Releases gas into the sea if its pressure beats the water. Returns moles lost.
func overboard(from: RefCounted, area: float, dt: float, above := 0.0) -> float:
	var sea := maxf(outside_pressure(), above); var p: float = from.pressure()
	if p <= sea + 0.05: return 0.0
	var n := minf(orifice(p, outside_pressure(), area, from.mix) * dt, 0.5 * (p - sea) / kpa_per_mol(from))
	from.mix.take(n)
	return n

## J per mole to push gas from one pressure to another.
static func work(p_from: float, p_to: float, temp: float) -> float:
	return maxf(0.0, RJ * temp * log(maxf(p_to, 0.5) / maxf(p_from, 0.5))) / WORK_SCALE + FRICTION

## Pumps gas with `watts`. swept = m3/s the rotor displaces, most = mol/s limit. Stops at to_max and from_min (kPa). Returns moles.
static func pump(from: RefCounted, to: RefCounted, watts: float, swept: float, most: float, dt: float, to_max := INF, from_min := 0.0) -> float:
	var pf: float = from.pressure(); var pt: float = to.pressure()
	var n: float = minf(from.mix.total(), maxf(0.0, pf - from_min) / kpa_per_mol(from))
	n = minf(n, maxf(0.0, to_max - pt) / kpa_per_mol(to))
	var rate := minf(most, swept * from.mix.total() / maxf(gas_space(from), 1e-6))
	n = minf(n, minf(rate, watts / work(pf, pt, from.mix.temp)) * dt)
	if n <= 1e-9: return 0.0
	put(to, from.mix.take(n))
	return n

# ---- readouts --------------------------------------------------------------------------------------------------
static func row(key: String, label_: String, value: Variant, unit := "", kind := "number", extra := {}) -> Dictionary:
	var d := {"key": key, "label": label_, "value": value, "unit": unit, "kind": kind}
	d.merge(extra)
	return d
static func kpa_row(key: String, label_: String, e: RefCounted, extra := {}) -> Dictionary:
	return row(key, label_, e.pressure() if e else 0.0, "kPa", "pressure", extra)
## One row per gas that is really there.
static func gas_rows(m: GasMix, prefix := "", tail := "") -> Array:
	var out := []
	for i in Defs.GAS_COUNT:
		var x := m.fraction(i)
		if x > 0.0005: out.append(row(prefix + GAS_KEYS[i], GAS_LABELS[i] + tail, x * 100.0, "%", "number", {"min": 0.0, "max": 100.0}))
	return out
## Matches an enum value given by name, prefix or index.
static func pick(options: Array, value: Variant, fallback: Variant) -> Variant:
	if value is int or value is float: return options[clampi(int(value), 0, options.size() - 1)]
	var v := String(value).to_lower()
	for o in options:
		if String(o).to_lower() == v: return o
	for o in options:
		if v != "" and (String(o).to_lower().begins_with(v) or v.begins_with(String(o).to_lower().get_slice(" ", 0))): return o
	return fallback
static func slider(key: String, label_: String, lo: float, hi: float, step: float, unit := "") -> Dictionary:
	return {"key": key, "label": label_, "type": "slider", "min": lo, "max": hi, "step": step, "unit": unit}
