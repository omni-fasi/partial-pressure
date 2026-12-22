class_name AirPocket
extends Compartment
## Gas trapped under rock or a wreck's deck: a cave dome, a tipped hull, a bell. A diver can surface into it and take the helmet off,
## and it is a real Compartment, so breathing it uses the oxygen up and fills it with CO2. Nothing seals it: the sea holds the gas at
## ambient pressure from below, so pressure is the sea's at the gas-water line, and extra gas spills out under the lip.
## There is no Structure: `level()` and `pressure_at()` take WORLD y. Add with `Sim.add_pocket(p)`; the owner saves `to_data()`.
const CO2_DISSOLVE := 1.0 / 600.0        ## per s: the sea takes CO2 out of a pocket over about ten minutes (it is very soluble)
const SPILL := 0.6                       ## per s: how fast gas below the lip bubbles away

var centre := Vector3.ZERO               ## world x, z of the dome's middle; y unused
var radius := 2.0                        ## m, horizontal reach of the dome
var roof_y := 0.0                        ## world y of the highest point of the dome
var lip := 1.6                           ## m below the roof at which gas spills out (the deepest the air can be)
var owner_id := ""                       ## who made it, for saving
var _v := 0.0                            ## cached gas volume, refreshed by step() and when gas is added

## A pocket full of `mix_` (scaled so it fills `fill` of the space at the right pressure).
static func make(centre_: Vector3, radius_: float, roof: float, lip_: float, fractions: Array, fill := 1.0, name_ := "Air pocket") -> AirPocket:
	var p := AirPocket.new(); p.centre = centre_; p.radius = radius_; p.roof_y = roof; p.lip = lip_; p.name = name_
	p.volume = p.area() * lip_; p.temp = Ocean.temperature(roof)
	var v := p.volume * clampf(fill, 0.0, 1.0)
	p.mix = GasMix.at_pressure(fractions, Ocean.pressure(roof - v / p.area()), v, p.temp)
	p._v = v; p.water = p.volume - v
	return p

func area() -> float: return PI * radius * radius
## Is this point under the dome (in its air or in the water just below it)?
func contains(world_pos: Vector3) -> bool:
	var dx := world_pos.x - centre.x; var dz := world_pos.z - centre.z
	return dx * dx + dz * dz <= radius * radius and world_pos.y <= roof_y + 0.4 and world_pos.y >= roof_y - lip - 2.5
## World y of the water surface inside the dome.
func surface_y() -> float: return roof_y - _v / area()

# ---- Compartment, in world coordinates ---------------------------------------------------------------------------------
func flooded() -> bool: return _v < 0.02
func gas_volume() -> float: return maxf(_v, 0.001)
func pressure() -> float: return Ocean.pressure(surface_y())
func partial(gas: int) -> float: return 0.0 if flooded() else mix.partial(gas, gas_volume())
func level() -> float: return surface_y()
func surface_area() -> float: return area()
func water_depth() -> float: return lip - _v / area()
func pressure_at(y: float) -> float: return Ocean.pressure(minf(y, surface_y()))
func is_wet_at(y: float) -> bool: return y < surface_y()
func stiffness() -> float: return pressure() / gas_volume() + Defs.RHO_G / area()
func add_gas(m: GasMix) -> void: mix.merge(m); _solve()
func add_water(_m3: float, _temp_k: float) -> void: pass
func remove_water(_m3: float) -> float: return 0.0

## Gas volume follows the moles: the sea squeezes it to its own pressure at the waterline, which moves with the volume.
func _solve() -> void:
	var n := mix.total(); var t := maxf(mix.temp, 200.0)
	if n <= 1e-6: _v = 0.0; water = volume; return
	var v := n * Defs.R * t / Ocean.pressure(roof_y)
	for i in 4: v = n * Defs.R * t / Ocean.pressure(roof_y - v / area())
	_v = v; water = maxf(0.0, volume - v)

func step(dt: float) -> void:
	_solve()
	if _v > volume:                                                          # past the lip: the extra bubbles away
		var over := (_v - volume) / _v
		mix.take_fraction(minf(1.0, over + SPILL * dt * over)); vent_out = over * mix.total() / maxf(dt, 1e-3); _solve()
	else: vent_out = 0.0
	var co2: float = mix.n[Defs.Gas.CO2]
	if co2 > 0.0: mix.n[Defs.Gas.CO2] = co2 - co2 * minf(1.0, CO2_DISSOLVE * dt)
	var sea := Ocean.temperature(surface_y())
	mix.temp = lerpf(mix.temp, sea, minf(1.0, dt / 120.0)); temp = mix.temp
	_solve()

func to_data() -> Dictionary: return {"mix": mix.to_data(), "owner": owner_id, "name": name}
func from_data(d: Dictionary) -> void:
	mix = GasMix.from_data(d.mix); temp = mix.temp; _solve()
