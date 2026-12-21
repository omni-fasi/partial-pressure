class_name GasMix
extends RefCounted
## A quantity of gas in moles, with one temperature. It has no volume: pass the volume in to get a pressure.

var n := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0])
var temp := 288.15

static func make(o2 := 0.0, n2 := 0.0, co2 := 0.0, he := 0.0, h2 := 0.0, temp_k := 288.15) -> GasMix:
	var m := GasMix.new()
	m.n = PackedFloat64Array([o2, n2, co2, he, h2]); m.temp = temp_k
	return m

## A mix given by mole fractions, sized to reach `kpa` in `volume`.
static func at_pressure(fractions: Array, kpa: float, volume: float, temp_k := 288.15) -> GasMix:
	var m := GasMix.new(); m.temp = temp_k
	var tot := kpa * volume / (Defs.R * temp_k)
	var s := 0.0
	for f in fractions: s += f
	for i in mini(fractions.size(), Defs.GAS_COUNT): m.n[i] = tot * fractions[i] / s
	return m

static func air(kpa: float, volume: float, temp_k := 288.15) -> GasMix:
	return at_pressure([0.21, 0.7896, 0.0004, 0.0, 0.0], kpa, volume, temp_k)

func total() -> float: return n[0] + n[1] + n[2] + n[3] + n[4]
func pressure(volume: float) -> float: return total() * Defs.R * temp / maxf(volume, 1e-6)
func partial(gas: int, volume: float) -> float: return n[gas] * Defs.R * temp / maxf(volume, 1e-6)
func fraction(gas: int) -> float:
	var t := total()
	return n[gas] / t if t > 1e-9 else 0.0
func molar_mass() -> float:
	var t := total()
	if t < 1e-9: return 0.029
	var m := 0.0
	for i in Defs.GAS_COUNT: m += n[i] * Defs.GAS_MASS[i]
	return m / t
func heat_capacity() -> float:
	var c := 0.0
	for i in Defs.GAS_COUNT: c += n[i] * Defs.GAS_CV[i]
	return c

func add(gas: int, moles: float, temp_k := -1.0) -> void:
	if moles <= 0.0: return
	if temp_k > 0.0:
		var c := heat_capacity(); var c2 := moles * Defs.GAS_CV[gas]
		temp = (temp * c + temp_k * c2) / maxf(c + c2, 1e-9)
	n[gas] += moles

## Removes up to `moles` of one gas; returns how much was removed.
func remove(gas: int, moles: float) -> float:
	var k := clampf(moles, 0.0, n[gas]); n[gas] -= k
	return k

func add_heat(joules: float) -> void:
	var c := heat_capacity()
	if c > 1e-6: temp = clampf(temp + joules / c, 80.0, 3000.0)

## Splits off `moles` with this mix's composition.
func take(moles: float) -> GasMix:
	var out := GasMix.new(); out.temp = temp
	var t := total()
	if t < 1e-12 or moles <= 0.0: return out
	var f := minf(1.0, moles / t)
	for i in Defs.GAS_COUNT:
		out.n[i] = n[i] * f; n[i] -= out.n[i]
	return out

func take_fraction(f: float) -> GasMix: return take(total() * clampf(f, 0.0, 1.0))

func merge(o: GasMix) -> void:
	var c := heat_capacity(); var c2 := o.heat_capacity()
	if c + c2 > 1e-9: temp = (temp * c + o.temp * c2) / (c + c2)
	for i in Defs.GAS_COUNT: n[i] += o.n[i]

func scaled(f: float) -> GasMix:
	var out := GasMix.new(); out.temp = temp
	for i in Defs.GAS_COUNT: out.n[i] = n[i] * f
	return out
func copy() -> GasMix: return scaled(1.0)
func clear() -> void:
	for i in Defs.GAS_COUNT: n[i] = 0.0

func to_data() -> Array: return [n[0], n[1], n[2], n[3], n[4], temp]
static func from_data(d: Array) -> GasMix: return GasMix.make(d[0], d[1], d[2], d[3], d[4], d[5])
