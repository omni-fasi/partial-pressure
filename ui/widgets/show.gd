extends RefCounted
## Turns numbers into text the same way everywhere, and knows which values are good or bad to breathe.

## Colour bands: [upper edge, level]. level 0 fine, 1 caution, 2 danger. Position on a gauge is piecewise linear between the marks.
const BANDS := {
	"o2": {"marks": [0.0, 12.0, 16.0, 50.0, 140.0, 200.0], "at": [0.0, 0.14, 0.24, 0.62, 0.86, 1.0], "levels": [2, 1, 0, 1, 2]},
	"co2": {"marks": [0.0, 0.5, 2.0, 4.0, 8.0], "at": [0.0, 0.30, 0.60, 0.80, 1.0], "levels": [0, 1, 1, 2]},
	"n2": {"marks": [0.0, 240.0, 470.0, 800.0], "at": [0.0, 0.5, 0.78, 1.0], "levels": [0, 1, 2]},
}
const GAS_LEVEL_H2 := 0.04

static func level(gas: String, kpa: float) -> int:
	var b: Dictionary = BANDS[gas]
	for i in b.levels.size():
		if kpa < b.marks[i + 1]: return b.levels[i]
	return b.levels[-1]
static func along(gas: String, kpa: float) -> float:
	var b: Dictionary = BANDS[gas]; var m: Array = b.marks
	for i in range(1, m.size()):
		if kpa <= m[i]: return lerpf(b.at[i - 1], b.at[i], (kpa - m[i - 1]) / (m[i] - m[i - 1]))
	return 1.0

## Partial pressure: two decimals while it is small, because CO2 lives there.
static func pp(kpa: float) -> String: return "%.2f" % kpa if kpa < 1.0 else ("%.1f" % kpa if kpa < 100.0 else "%d" % int(kpa))
static func bar(kpa: float) -> String: return "%.2f" % (kpa / 100.0) if kpa < 2000.0 else "%.1f" % (kpa / 100.0)
static func minutes(m: float) -> String: return "%d" % int(m) if m >= 10.0 else Fmt.time(maxf(m, 0.0) * 60.0)
static func plain(v: float) -> String:
	if is_equal_approx(v, roundf(v)) and absf(v) < 1e6: return "%d" % int(roundf(v))
	return "%.2f" % v if absf(v) < 10.0 else ("%.1f" % v if absf(v) < 100.0 else "%d" % int(roundf(v)))

## [number, unit] of a readout row.
static func parts(r: Dictionary) -> Array:
	var v: Variant = r.get("value"); var unit := String(r.get("unit", ""))
	if v is bool: return ["Yes" if v else "No", ""]
	if not (v is float or v is int): return [str(v), ""]
	var f := float(v)
	if is_inf(f) or is_nan(f): return ["-", ""]
	match unit:
		"kPa": return [bar(f), "bar"] if r.get("kind", "") == "pressure" else [pp(f), "kPa"]
		"W": return ["%d" % int(roundf(f)), "W"] if absf(f) < 1000.0 else ["%.2f" % (f / 1000.0), "kW"]
		"J": return ["%.2f" % (f / 3.6e6), "kWh"]
		"K": return ["%.1f" % Defs.k_to_c(f), "°C"]
		"°C": return ["%.1f" % f if absf(f) < 100.0 else "%d" % int(f), "°C"]
		"s": return [Fmt.time(f), ""]
		"%": return ["%.1f" % f if absf(f) < 10.0 and f != 0.0 else "%d" % int(roundf(f)), "%"]
		"L": return ["%d" % int(f), "L"] if absf(f) >= 10.0 or f == 0.0 else ["%.1f" % f, "L"]
	return [str(v) if v is int else plain(f), unit]
static func numeric(r: Dictionary) -> bool:
	return (r.get("value") is float or r.get("value") is int) and r.get("kind", "number") != "text" and not is_inf(float(r.value))

const SHORT: Array[String] = ["O2", "N2", "CO2", "He", "H2"]
## "21% O2, 79% N2": everything above half a percent.
static func mix(m: GasMix, most := 3) -> String:
	var rows := []
	for i in Defs.GAS_COUNT:
		var x := m.fraction(i)
		if x > 0.005: rows.append([x, "%d%% %s" % [roundi(x * 100.0), SHORT[i]]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return ", ".join(PackedStringArray(rows.slice(0, most).map(func(a: Array) -> String: return a[1])))

static func devices() -> Array[Device]:
	var out: Array[Device] = []
	for s: Structure in Sim.structures.values():
		for d: Device in s.devices.values(): if d.finished(): out.append(d)
	return out
## What a net carries, in one line.
static func net_line(n: Net) -> String:
	if n == null or n.lines.is_empty(): return "Not connected"
	match n.type:
		"power":
			var t := "%s of %s wanted" % [Fmt.watts(n.delivered), Fmt.watts(n.demand)] if n.demand > n.delivered + 1.0 else "%s used of %s made" % [Fmt.watts(n.delivered), Fmt.watts(n.supply)]
			return t + (", battery %d%%" % int(100.0 * n.stored / n.stored_max) if n.stored_max > 0.0 else "")
		"gas": return "Empty" if n.pressure() < 1.0 else "%s, %s" % [Fmt.bar(n.pressure()), mix(n.mix, 2)]
		"water": return "%d L, %d%% full" % [int(n.water * 1000.0), int(n.fill() * 100.0)]
	var k := 0
	for p in n.ports: k += 1
	return "%d machines on the cable" % k
