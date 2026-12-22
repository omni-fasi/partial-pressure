extends RefCounted
## The lander: three cells on legs, open to the sea through a moon pool, held at the pressure of the water at its floor.
## Enough for the first half hour: a small battery, one lamp, a lime scrubber, oxygen on a regulator, a fabricator, a smelter,
## a bottle station that breathes the room, and a locker. The battery is the clock: it runs the lamp and the scrubber for about
## half an hour of doing nothing, less when the smelter works. A turbine and an electrolyser are the way out.
##   build(structure)     lays it into the base grid (new game only)
##   spawn_point()        world position the diver starts on
##   spawn_transform()    same, looking at the pool with the air monitor on the right
const V := preload("res://build/structure_view.gd")
const Router := preload("res://build/line_router.gd")

const CELLS: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(2, 1, 0)]
const ROOM := "Lander"
const PP_O2 := 35.0                 ## kPa: comfortably above 16, well below the 50 where lungs start to suffer
const PP_N2 := 180.0                ## kPa: under 200, so no narcosis at home
const TEMP := 292.0
const O2_TANK_KPA := 900.0          ## pure oxygen in two cubic metres: about 740 mol, weeks of breathing, a few bottle fills
const O2_LINE_KPA := 600.0          ## regulator outlet, comfortably above room pressure
const CHARGE := 0.42e6              ## J at normal difficulty: about 35 minutes of the lander idling
const LIME := 3                     ## cartridges in the scrubber: one in use, two spare; about 270 mol of CO2
## Enough for a current turbine and a cable to it; the electrolyser and everything after it wants a few minutes of mining.
const LOCKER := {
	"part_rotor": 1, "part_motor": 1,      ## the first turbine's two parts, so the first assembly asks for no fabricator
	"steel_plate": 4, "copper_wire": 24, "pipe": 8, "mechanical_parts": 2, "electronics": 1, "glass": 2,
	"soda_lime": 2, "ration": 4, "water_bottle": 4, "medkit": 1, "flare": 2,
}

## Mole fractions (O2, N2, CO2, He, H2) for a room at `kpa`: fixed oxygen and nitrogen partial pressures, helium makes up the rest.
## Shallower than the nitrogen allows, it is plain nitrox.
static func mix_for(kpa: float) -> Array:
	var o2 := minf(PP_O2, kpa * 0.5); var n2 := minf(PP_N2, kpa - o2); var he := maxf(0.0, kpa - o2 - n2)
	return [o2 / kpa, n2 / kpa, 0.0, he / kpa, 0.0]

static func build(s: Structure) -> void:
	if s == null: return
	for c in CELLS:
		for d in Structure.DIRS:
			if not CELLS.has(c + d): s.set_panel(Structure.face_key(c, d), "hull")
	s.set_panel(_f(0, Vector3i.DOWN), "moonpool")
	s.set_panel(_f(0, Vector3i.LEFT), "window")
	s.set_panel(_f(2, Vector3i(0, 0, -1)), "window")
	s.rebuild_compartments()
	var floor_y: float = s.to_world(Vector3(0, CELLS[0].y * Defs.CELL, 0)).y
	var kpa := Ocean.pressure(floor_y)                      # the pool surface sits exactly at the floor
	var room: Compartment = s.cell_comp.get(CELLS[0])
	if room:
		room.name = ROOM; room.water = 0.0; room.temp = TEMP
		room.mix = GasMix.at_pressure(mix_for(kpa), kpa, room.gas_volume(), TEMP)

	# --- A: the pool cell. Scrubber and crank on the north wall, oxygen on the south wall.
	var scrub := _dev(s, "scrubber_lime", _f(0, Vector3i(0, 0, -1)), 1, -0.5, -0.05)
	var crank := _dev(s, "crank", _f(0, Vector3i(0, 0, -1)), 1, 0.62, -0.15)
	var reg := _dev(s, "gas_regulator", _f(0, Vector3i(0, 0, 1)), -1, 0.62, 0.4)
	var vent := _dev(s, "room_vent", _f(0, Vector3i(0, 0, 1)), -1, -0.3, 0.4)
	# --- B: living. Locker and battery north, fabricator south, the lamp and the air monitor.
	var locker := _dev(s, "locker", _f(1, Vector3i.DOWN), 1, -0.62, 0.93)
	var bat := _dev(s, "battery_small", _f(1, Vector3i.DOWN), 1, 0.5, 0.95)
	var mon := _dev(s, "wall_monitor", _f(1, Vector3i(0, 0, -1)), 1, 0.5, 0.42)
	var fab := _dev(s, "fabricator", _f(1, Vector3i.DOWN), 1, 0.0, -0.75, 2)
	var lamp := _dev(s, "light_ceiling", _f(1, Vector3i.UP), -1, 0.0, 0.0)
	# --- C: workshop. Smelter against the end wall, oxygen tank north, bottle station south with its intake above it.
	var smelt := _dev(s, "smelter", _f(2, Vector3i.DOWN), 1, 0.6, 0.0, 3)
	var tank := _dev(s, "tank_gas", _f(2, Vector3i.DOWN), 1, -0.68, 0.72)
	var filler := _dev(s, "bottle_filler", _f(2, Vector3i.DOWN), 1, -0.72, -0.88, 2)
	var intake := _dev(s, "passive_vent", _f(2, Vector3i(0, 0, 1)), -1, 0.72, 0.86)
	for d: Device in [crank, reg, vent, locker, bat, mon, fab, lamp, smelt, tank, filler, intake, scrub]:
		if d == null: return                               # missing definition: leave the shell rather than half a wiring job
	_furnish(s)
	for d: Device in [lamp, mon, scrub, vent, fab, smelt, filler, crank]: _link(s, "power", bat, 0, d, 0)
	_link(s, "gas", tank, 0, reg, 0); _link(s, "gas", reg, 1, vent, 1); _link(s, "gas", intake, 0, filler, 1)
	s.rebuild_nets()

	tank.label = "Oxygen"; vent.label = "Oxygen feed"; filler.label = "Bottles (room gas)"
	var tn := tank.net(0)
	if tn: tn.mix = GasMix.at_pressure([1.0, 0.0, 0.0, 0.0, 0.0], O2_TANK_KPA, tn.volume, TEMP)
	var ln := reg.net(1)
	if ln: ln.mix = GasMix.at_pressure([1.0, 0.0, 0.0, 0.0, 0.0], O2_LINE_KPA, ln.volume, TEMP)
	var fn := filler.net(1)
	if fn: fn.mix = GasMix.at_pressure(mix_for(kpa), kpa, fn.volume, TEMP)
	reg.set_control("target", O2_LINE_KPA)
	vent.set_control("mode", "Hold oxygen"); vent.set_control("o2_target", PP_O2); vent.set_control("target", floorf(kpa))
	filler.set_control("target_kpa", 20000.0)
	bat.state.charge = CHARGE / maxf(Game.need_scale(), 0.3)
	var lime := scrub.inventory()                          # the scrubber takes its first cartridge from here, the rest wait as spares
	if lime: lime.add("soda_lime", LIME)
	var inv := locker.inventory()
	if inv:
		for id: String in LOCKER: inv.add(id, LOCKER[id])
		inv.add("bottle_small", 1, Suit.filled("bottle_small", mix_for(kpa), 20000.0).meta)

## Somebody lives here: a jacket by the pool, mugs, a photo of the crew, a few books and the company flag. All on the walls,
## the floor is too tight for a bunk. New games only, like everything in build().
static func _furnish(s: Structure) -> void:
	_dev(s, "decor_coat_hooks", _f(0, Vector3i(0, 0, 1)), -1, -1.1, -0.25)
	_dev(s, "decor_kettle", _f(0, Vector3i(0, 0, -1)), 1, 1.17, -0.05)
	_dev(s, "decor_photo", _f(1, Vector3i(0, 0, -1)), 1, 1.03, 0.4)
	_dev(s, "decor_books", _f(1, Vector3i(0, 0, 1)), -1, 0.0, 0.86)
	_dev(s, "decor_flag", _f(2, Vector3i(0, 0, 1)), -1, -0.45, 0.32)

static func _f(i: int, d: Vector3i) -> Vector4i: return Structure.face_key(CELLS[i], d)
static func _dev(s: Structure, id: String, key: Vector4i, side: int, u: float, v: float, turns := 0) -> Device:
	if Registry.device(id).is_empty(): return null
	return s.add_device(id, V.mount(key, side, u, v, turns))
static func _link(s: Structure, type: String, a: Device, ap: int, b: Device, bp: int) -> void:
	var pts := Router.new().route(s, s.port_local(a, ap), s.port_dir(a, ap), s.port_local(b, bp), s.port_dir(b, bp), 0.04)
	if pts.size() < 2: pts = PackedVector3Array([s.port_local(a, ap), s.port_local(b, bp)])
	s.add_line(type, 0, {"dev": a.uid, "port": ap}, {"dev": b.uid, "port": bp}, pts)

## The living cell, at its workshop end, on the floor, in world space.
static func spawn_point() -> Vector3:
	var local := Structure.cell_center(CELLS[1]) + Vector3(1.12, -Defs.CELL * 0.5, 0.27)
	if Sim.base: return Sim.base.to_world(local)
	return Vector3(local.x, WorldGen.height(0.0, 0.0) + 1.0 + local.y, local.z)
## Looking down the room: the pool, the sea in the window, and the air monitor on the right, the first thing to read.
static func spawn_transform() -> Transform3D:
	var b := (Sim.base.xform.basis.orthonormalized() if Sim.base else Basis.IDENTITY) * Basis(Vector3.UP, deg_to_rad(75.0))
	return Transform3D(b, spawn_point())
