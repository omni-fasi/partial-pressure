class_name Compartment
extends RefCounted
## A sealed set of cells sharing one atmosphere and one pool of water at the bottom.

var id := 0
var name := ""
var cells: Array[Vector3i] = []
var volume := 0.0
var mix := GasMix.new()
var temp := 288.15                ## room temperature; mix.temp follows it
var water := 0.0                  ## m3 of water on the floor
var p_full := Defs.ATM            ## pressure while completely flooded (water does not compress)
var y_min := 0
var layers := PackedInt32Array()  ## number of cells in each layer from y_min up
var ua := 0.0                     ## W/K lost through the hull
var vent_out := 0.0               ## mol/s currently escaping to the sea, for effects

func setup(cells_: Array[Vector3i]) -> void:
	cells = cells_; volume = cells.size() * Defs.CELL_VOL
	y_min = 1 << 30; var y_max := -(1 << 30)
	for c in cells:
		y_min = mini(y_min, c.y); y_max = maxi(y_max, c.y)
	layers.resize(y_max - y_min + 1); layers.fill(0)
	for c in cells: layers[c.y - y_min] += 1

func flooded() -> bool: return water >= volume * 0.985
func gas_volume() -> float: return maxf(volume - water, volume * 0.015)
func pressure() -> float:
	if flooded(): return p_full
	return mix.pressure(gas_volume()) + (Defs.VAPOUR if water > 0.01 else 0.0)
func partial(gas: int) -> float: return 0.0 if flooded() else mix.partial(gas, gas_volume())

## Local y of the water surface (bottom of the room when dry).
func level() -> float:
	var left := water; var y := y_min * Defs.CELL
	for c in layers:
		var v := c * Defs.CELL_VOL
		if left < v or v <= 0.0: return y + (left / v * Defs.CELL if v > 0.0 else 0.0)
		left -= v; y += Defs.CELL
	return y
func surface_area() -> float:
	var left := water
	for c in layers:
		if left < c * Defs.CELL_VOL: return c * Defs.FACE_AREA
		left -= c * Defs.CELL_VOL
	return layers[layers.size() - 1] * Defs.FACE_AREA
func water_depth() -> float: return level() - y_min * Defs.CELL

## Pressure at local height y, kPa, including the water column above it.
func pressure_at(y: float) -> float:
	var l := level()
	return pressure() + (Defs.RHO_G * (l - y) if y < l else 0.0)
func is_wet_at(y: float) -> bool: return y < level() and water > 0.001

## kPa of pressure rise per m3 of water let in.
func stiffness() -> float: return pressure() / gas_volume() + Defs.RHO_G / maxf(surface_area(), 1.0)

func heat_capacity() -> float:
	return mix.heat_capacity() * 1.4 + water * Defs.RHO * Defs.WATER_CP + cells.size() * 25000.0
func add_heat(joules: float) -> void:
	temp = clampf(temp + joules / heat_capacity(), 150.0, 1500.0); mix.temp = temp
func add_gas(m: GasMix) -> void:
	var c := heat_capacity(); var c2 := m.heat_capacity() * 1.4
	temp = (temp * c + m.temp * c2) / (c + c2)
	for i in Defs.GAS_COUNT: mix.n[i] += m.n[i]
	mix.temp = temp
func add_water(m3: float, temp_k: float) -> void:
	if m3 <= 0.0: return
	m3 = minf(m3, volume - water)
	var c := heat_capacity(); var c2 := m3 * Defs.RHO * Defs.WATER_CP
	temp = (temp * c + temp_k * c2) / (c + c2); mix.temp = temp
	water += m3
func remove_water(m3: float) -> float:
	var k := clampf(m3, 0.0, water); water -= k
	return k
