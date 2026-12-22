extends RefCounted
## Hydrogen in a room. Any machine that can spark calls `Hazards.spark(self, dt)` once per tick; above 4% H2 that is a bet it loses.
## `ignite` and `blast` are also used directly (burst tanks, reactor). Events.explosion carries joules on the game's compressed
## scale, the one the electrolyser and fuel cell use: 100 kJ hurts across a room, 500 kJ is the worst there is.

const H2_CAUTION := 0.02                  ## first warning
const H2_LIMIT := 0.04                    ## lower flammable limit in air
const H2_RICH := 0.75                     ## above this it is too rich to burn
const O2_MIN := 0.05                      ## less oxygen than this carries no flame
const HEAT_PER_MOL := 242000.0            ## J per mol H2 burned, real; warms the room
const BLAST_PER_MOL := 4900.0             ## J per mol H2 on the game scale; what the event reports
const WATER_PER_MOL := 1.8e-5             ## m3 per mol H2 burned

static var _alarms := {}                  ## alarm id -> [level, sim time of last look]

## Checks the air around a sparking machine. Returns true if the room just went up.
static func spark(dev: Device, dt: float, chance_per_s := 0.35) -> bool:
	var r := dev.room()
	if r == null or r.flooded(): return false
	var h2 := r.mix.n[Defs.Gas.H2]
	if h2 < 0.05 and _alarms.is_empty(): return false
	var x := r.mix.fraction(Defs.Gas.H2)
	watch(dev.structure, r, x)
	if x < H2_LIMIT or x > H2_RICH or r.mix.fraction(Defs.Gas.O2) < O2_MIN: return false
	if randf() > chance_per_s * dt: return false
	ignite(dev.structure, r, dev.local_pos())
	return true

## Raises and clears the hydrogen alarm of a room.
static func watch(s: Structure, r: Compartment, x: float) -> void:
	var id := "h2_%d_%d" % [s.uid, r.id]
	var was: int = _alarms[id][0] if _alarms.has(id) else 0
	var level := 2 if x >= H2_LIMIT * 0.85 else (1 if x >= H2_CAUTION else 0)
	if level < was and x > (H2_CAUTION * 0.75 if was == 1 else H2_LIMIT * 0.7): level = was      # do not chatter around a threshold
	if level > 0: _alarms[id] = [level, Sim.time]
	else: _alarms.erase(id)
	if level != was: Events.alarm.emit(id, "%s: hydrogen %.1f%%" % [r.name, x * 100.0] if level > 0 else "", level)
	for other: String in _alarms.keys():             # rooms that no longer exist cannot clear themselves
		if absf(Sim.time - float(_alarms[other][1])) > 5.0:
			_alarms.erase(other); Events.alarm.emit(other, "", 0)

## Burns the hydrogen in a room. Lean mixtures burn badly, rich ones take the hull with them. Returns the blast energy, J.
static func ignite(s: Structure, r: Compartment, at: Vector3) -> float:
	var total := r.mix.total()
	if total < 1.0: return 0.0
	var share := clampf(0.5 + (r.mix.fraction(Defs.Gas.H2) - H2_LIMIT) / 0.08, 0.5, 1.0)
	var burn := minf(r.mix.n[Defs.Gas.H2] * share, r.mix.n[Defs.Gas.O2] * 1.95)
	if burn <= 0.0: return 0.0
	var over := r.pressure() * minf(7.0, 35.0 * burn / total)
	r.mix.remove(Defs.Gas.H2, burn); r.mix.remove(Defs.Gas.O2, burn * 0.5)
	r.add_water(burn * WATER_PER_MOL, r.temp)
	var joules := burn * BLAST_PER_MOL
	# most of it leaves as noise and bent steel; the rest is a hot room, which stays survivable to repair
	r.add_heat(minf(burn * HEAT_PER_MOL * 0.25, r.heat_capacity() * 60.0))
	Events.explosion.emit(s.to_world(at), joules)
	Events.toast.emit("Hydrogen explosion in %s." % r.name, "bad")
	blast(s, r, over)
	watch(s, r, r.mix.fraction(Defs.Gas.H2))
	return joules

## A pressure wave of `over` kPa inside a room: bends plates, breaks machines. Never ruptures a sound panel outright.
static func blast(s: Structure, r: Compartment, over: float) -> void:
	for c in r.cells:
		for d in Structure.DIRS:
			var key := Structure.face_key(c, d)
			var p: Panel3 = s.panels.get(key)
			if p == null or not p.seals() or p.ruptured: continue
			var hit := minf(over / p.rating() * randf_range(0.3, 0.9), 0.85)
			if hit > 0.01: s.damage_panel(key, hit)
	for d: Device in s.devices.values():
		if d.stage != 0 and s.cell_comp.get(d.cell) == r:           # an open cage lets the wave through
			d.hp = maxf(0.0, d.hp - clampf(over / 900.0, 0.0, 1.0) * randf_range(0.3, 1.0))
