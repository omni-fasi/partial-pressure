class_name Suit
extends RefCounted
## Everything between the diver and the sea: bottles, helmet, rebreather, insulation. Pure logic.
##
## A bottle is an item slot {id, count, meta: {"mix": GasMix.to_data()}}. Slots are shared references, so a bottle station can
## fill meta in place. A rebreather keeps the CO2 its cartridge can still take in meta.lime (mol).
##
## Open circuit: each breath leaves at the pressure around you, so ten times the depth is a tenth of the time.
## Rebreather: only burned oxygen is replaced. With an oxygen bottle in one slot and a diluent in the other it holds
## `setpoint` kPa of oxygen at any depth. With a single mixed bottle it still stretches the gas, but the oxygen in it is all you have.
## Hard suit: one atmosphere inside whatever the depth, so an air bottle lasts and nitrogen stays harmless. Rated to 600 m.

signal changed()                                  ## gear, helmet or active bottle changed

const SLOTS: Array[String] = ["tank", "tank2", "breather", "body", "feet"]
const SLOT_NAMES := {"tank": "Bottle A", "tank2": "Bottle B", "breather": "Breather", "body": "Suit", "feet": "Fins"}
const FITS := {
	"tank": ["bottle_small", "bottle_twin"], "tank2": ["bottle_small", "bottle_twin"], "breather": ["rebreather"],
	"body": ["suit_thermal", "suit_hard"], "feet": ["fins"],
}
const LIME_MOL := 90.0
const HARD_DEPTH := 600.0
const AMPOULE_BREATHS := 40.0
const BREATH_LITRES := 2.5
const LOOP_M3 := 0.008                            ## rebreather loop, m3

var helmet := false:                              ## a new suit starts open in a dry room, closed in the water
	set(on):
		_untouched = false
		if on == helmet: return
		helmet = on; _loop.fill(0.0); changed.emit()
var gear := starter_loadout()
var active_tank := "tank"
var setpoint := 70.0                              ## kPa of O2 the rebreather holds
var ampoule := 0.0                                ## breaths left in an opened ampoule; used only when nothing else is breathable
var loop_co2 := 0.0                               ## kPa, once the lime is spent
var body_lpm := 0.0                               ## what the body in this suit really breathes; Physiology.step sets both
var body_o2 := 0.0                                ## mol/s

var _untouched := true
var _loop := PackedFloat64Array([0.0, 0.0, 0.0])  ## mol of N2, He, H2 going round in the loop
var _loop_from := {}                              ## diluent bottle the loop was filled from
var _lpm := 40.0                                  ## smoothed consumption, for gas_minutes()
var _inert := PackedFloat64Array([1.0, 0.0, 0.0]) ## what the last breath was cut with, for the ampoule
var _parts := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])

## New game: base suit, one full cylinder of air on the back. Suit.new() already wears this.
static func starter_loadout() -> Dictionary:
	return {"tank": filled("bottle_small", [0.21, 0.79]), "tank2": {}, "breather": {}, "body": {}, "feet": {}}

## An item slot holding a bottle filled with these mole fractions (O2, N2, CO2, He, H2).
static func filled(id: String, fractions: Array, kpa := -1.0) -> Dictionary:
	var def := Registry.item(id)
	var top: float = def.get("max_kpa", 23000.0); var litres: float = def.get("litres", 12.0)
	return {"id": id, "count": 1, "meta": {"mix": GasMix.at_pressure(fractions, kpa if kpa >= 0.0 else top, litres / 1000.0).to_data()}}

# ---- gear ------------------------------------------------------------------------------------------------------------
static func accepts(slot_name: String, item_id: String) -> bool: return FITS.has(slot_name) and FITS[slot_name].has(item_id)
## Where an item goes, preferring an empty bottle slot. "" if it is not gear.
func slot_for(item_id: String) -> String:
	if accepts("tank", item_id): return "tank" if gear.tank.is_empty() or not gear.tank2.is_empty() else "tank2"
	for s in SLOTS:
		if accepts(s, item_id): return s
	return ""
## Puts an item slot on; returns what was there ({} if nothing, the same item if it does not fit).
func equip(slot_name: String, item: Dictionary) -> Dictionary:
	if not item.is_empty() and not accepts(slot_name, item.get("id", "")): return item
	var old: Dictionary = gear[slot_name]
	gear[slot_name] = item
	if slot_name == "breather": loop_co2 = 0.0; _loop.fill(0.0)
	_sync(); 	changed.emit()
	return old
func unequip(slot_name: String) -> Dictionary: return equip(slot_name, {})

func other_tank() -> String: return "tank2" if active_tank == "tank" else "tank"
## Breathe from the other bottle. False when there is none.
func switch_tank() -> bool:
	if gear[other_tank()].is_empty(): return false
	active_tank = other_tank(); _loop.fill(0.0); changed.emit()
	return true

func has_rebreather() -> bool: return gear.breather.get("id", "") == "rebreather"
func is_hard() -> bool: return gear.body.get("id", "") == "suit_hard"
## 0..1 for Physiology.step.
func insulation() -> float:
	match gear.body.get("id", ""):
		"suit_hard": return 0.94
		"suit_thermal": return 0.9
	return 0.4
func speed_factor() -> float:
	var f := 1.18 if gear.feet.get("id", "") == "fins" else 1.0
	if is_hard(): f *= 0.62
	for s in ["tank", "tank2"]:
		if gear[s].get("id", "") == "bottle_twin": f *= 0.95
	return f

# ---- bottles ---------------------------------------------------------------------------------------------------------
func bottle_volume(slot_name: String) -> float: return float(Registry.item(gear[slot_name].get("id", "")).get("litres", 0.0)) / 1000.0
## The raw [o2, n2, co2, he, h2, temp] array of a bottle, or an empty array.
func _raw(slot_name: String) -> Array:
	var meta: Dictionary = gear[slot_name].get("meta", {})
	return meta.get("mix", [])
func bottle_kpa(slot_name: String) -> float:
	var a := _raw(slot_name)
	if a.is_empty(): return 0.0
	return (a[0] + a[1] + a[2] + a[3] + a[4]) * Defs.R * a[5] / maxf(bottle_volume(slot_name), 1e-4)
## 0..1 of the rated pressure.
func bottle_fraction(slot_name: String) -> float: return bottle_kpa(slot_name) / float(Registry.item(gear[slot_name].get("id", "")).get("max_kpa", 23000.0))
func bottle_share(slot_name: String, gas: int) -> float:
	var a := _raw(slot_name)
	if a.is_empty(): return 0.0
	var t: float = a[0] + a[1] + a[2] + a[3] + a[4]
	return a[gas] / t if t > 1e-6 else 0.0
## What divers call it: Air, Nitrox 32, Trimix 18/45, Heliox 10, Oxygen.
func bottle_name(slot_name: String) -> String: return mix_name(_raw(slot_name))
static func mix_name(a: Array) -> String:
	if a.is_empty(): return "Empty"
	var t: float = a[0] + a[1] + a[2] + a[3] + a[4]
	if t < 0.01: return "Empty"
	var o2 := roundi(a[0] / t * 100.0); var n2 := roundi(a[1] / t * 100.0); var he := roundi(a[3] / t * 100.0); var h2 := roundi(a[4] / t * 100.0)
	if a[2] / t > 0.01: return "Foul, %d%% CO2" % roundi(a[2] / t * 100.0)
	if h2 >= 1: return "Hydrox %d/%d" % [o2, h2] if he < 1 else "Hydreliox %d/%d/%d" % [o2, he, h2]
	if o2 >= 97: return "Oxygen"
	if he >= 1: return "Trimix %d/%d" % [o2, he] if n2 >= 1 else "Heliox %d" % o2
	if o2 >= 20 and o2 <= 22: return "Air"
	return "Nitrox %d" % o2 if o2 > 22 else "Lean mix, %d%% O2" % o2

## Pressure breathed at: the sea around you, or one atmosphere in a closed hard suit.
func inner_pressure(medium: Medium) -> float: return Defs.ATM if helmet and is_hard() else medium.pressure
func _usable(slot_name: String, p: float) -> bool: return bottle_kpa(slot_name) > p + 1.0
## mol a regulator can still deliver at pressure p.
func _usable_mol(slot_name: String, p: float) -> float:
	var a := _raw(slot_name)
	return maxf(0.0, bottle_kpa(slot_name) - p) * bottle_volume(slot_name) / (Defs.R * a[5]) if not a.is_empty() else 0.0
func _draw(slot_name: String, mol: float) -> void:
	var a := _raw(slot_name)
	if a.is_empty() or mol <= 0.0: return
	var t: float = a[0] + a[1] + a[2] + a[3] + a[4]
	var f := maxf(0.0, 1.0 - mol / maxf(t, 1e-9))
	for i in Defs.GAS_COUNT: a[i] *= f

# ---- breathing -------------------------------------------------------------------------------------------------------
enum { NONE, ROOM, OPEN, LOOP, SEMI, AMPOULE }     ## SEMI: a rebreather living off one mixed bottle

## Which gas path is in use here.
func _path(medium: Medium) -> int:
	var p := inner_pressure(medium)
	var path := NONE
	if helmet:
		if has_rebreather() and _oxygen_slot(p) != "": path = LOOP
		elif _usable(active_tank, p): path = SEMI if has_rebreather() else OPEN
	# A helmet with no gas has a valve that opens to a dry room; a bare head just breathes.
	if path == NONE and not medium.wet: path = ROOM
	if ampoule > 0.0 and (path == NONE or not _fit_to_breathe(path, medium, p)): path = AMPOULE
	return path
func _fit_to_breathe(path: int, medium: Medium, p: float) -> bool:
	var o2 := 0.0; var co2 := loop_co2 if path == LOOP or path == SEMI else 0.0
	match path:
		ROOM: o2 = medium.partial(Defs.Gas.O2) if medium.comp else Defs.ATM * 0.21; co2 = medium.partial(Defs.Gas.CO2)
		LOOP: o2 = _loop_parts(p, false)[0]
		_: o2 = bottle_share(active_tank, Defs.Gas.O2) * p; co2 += bottle_share(active_tank, Defs.Gas.CO2) * p
	return o2 >= 15.0 and o2 <= 160.0 and co2 < 4.0

func _oxygen_slot(p: float) -> String:
	for s: String in [other_tank(), active_tank]:
		if bottle_share(s, Defs.Gas.O2) >= 0.8 and _usable(s, p): return s
	return ""
func _diluent_slot(p: float) -> String:
	for s: String in [active_tank, other_tank()]:
		if bottle_share(s, Defs.Gas.O2) < 0.8 and _usable(s, p): return s
	return ""

## Closed loop at pressure p: [O2, N2, He, H2] in kPa. With `draw` the diluent for a descent is really taken and the excess of an ascent let go.
func _loop_parts(p: float, draw: bool) -> PackedFloat64Array:
	var rt := Defs.R * 300.0 / LOOP_M3                            # kPa per mol in the loop
	var want := maxf(0.0, p - minf(setpoint, p * 0.5))            # inert gas needed to fill the lungs at this depth
	var n2 := _loop[0] * rt; var he := _loop[1] * rt; var h2 := _loop[2] * rt
	var have := n2 + he + h2
	if have > want:
		var f := want / have
		n2 *= f; he *= f; h2 *= f; have = want
	elif have < want:
		var dil := _diluent_slot(p)
		if dil != "":
			var inert := maxf(1.0 - bottle_share(dil, Defs.Gas.O2) - bottle_share(dil, Defs.Gas.CO2), 0.01)
			var add := want - have
			if draw: _draw(dil, add / rt / inert)
			n2 += add * bottle_share(dil, Defs.Gas.N2) / inert; he += add * bottle_share(dil, Defs.Gas.HE) / inert; h2 += add * bottle_share(dil, Defs.Gas.H2) / inert
			have = want
	if draw: _loop[0] = n2 / rt; _loop[1] = he / rt; _loop[2] = h2 / rt
	_parts[0] = maxf(0.0, p - have); _parts[1] = n2; _parts[2] = he; _parts[3] = h2
	return _parts
## Gear is a plain dictionary others may write to: notice a bottle that was swapped or taken.
func _sync() -> void:
	if gear[active_tank].is_empty() and not gear[other_tank()].is_empty(): active_tank = other_tank()
	if not has_rebreather(): return
	var dil := _diluent_slot(0.0)
	if dil != "" and not is_same(gear[dil], _loop_from): _loop_from = gear[dil]; _loop.fill(0.0)

## What the next breath holds. source: room | tank | none; kPa inspired; pressure is what the body feels.
## Extra keys: via (open, loop, semi, ampoule, room, none), crush (share over the hard suit's rating), suit.
func breath(medium: Medium) -> Dictionary:
	if _untouched and medium.wet: helmet = true
	_untouched = false; _sync()
	var p := inner_pressure(medium)
	var b := {"source": "none", "via": "none", "o2": 0.0, "n2": 0.0, "co2": 0.0, "he": 0.0, "h2": 0.0, "pressure": p, "crush": _overdepth(medium), "suit": self}
	match _path(medium):
		ROOM:
			p = medium.pressure; b.source = "room"; b.via = "room"; b.pressure = p; b.crush = 0.0
			if medium.comp:
				b.o2 = medium.partial(Defs.Gas.O2); b.n2 = medium.partial(Defs.Gas.N2); b.co2 = medium.partial(Defs.Gas.CO2)
				b.he = medium.partial(Defs.Gas.HE); b.h2 = medium.partial(Defs.Gas.H2)
			else: b.o2 = p * 0.21; b.n2 = p * 0.7896; b.co2 = p * 0.0004
		OPEN, SEMI:
			b.source = "tank"; b.via = "semi" if has_rebreather() else "open"
			b.o2 = bottle_share(active_tank, Defs.Gas.O2) * p; b.n2 = bottle_share(active_tank, Defs.Gas.N2) * p
			b.co2 = bottle_share(active_tank, Defs.Gas.CO2) * p + (loop_co2 if has_rebreather() else 0.0)
			b.he = bottle_share(active_tank, Defs.Gas.HE) * p; b.h2 = bottle_share(active_tank, Defs.Gas.H2) * p
		LOOP:
			var l := _loop_parts(p, false)
			b.source = "tank"; b.via = "loop"; b.o2 = l[0]; b.n2 = l[1]; b.he = l[2]; b.h2 = l[3]; b.co2 = loop_co2
		AMPOULE:
			# Metered into whatever inert gas is still in the mask, so it is safe at any depth.
			var rest := maxf(0.0, p - minf(p, 60.0))
			b.source = "tank"; b.via = "ampoule"; b.o2 = p - rest
			b.n2 = rest * _inert[0]; b.he = rest * _inert[1]; b.h2 = rest * _inert[2]
	return b

## Takes dt seconds of breathing out of the gear, at least what the body inside needs. Returns mol of gas let out into the water or room, for bubbles.
## Exhaust in a room goes into the room's air, CO2 included.
func consume(dt: float, litres_per_min: float, medium: Medium) -> float:
	if dt <= 0.0 or Game.creative: return 0.0
	_sync(); litres_per_min = maxf(litres_per_min, body_lpm)
	_lpm += (litres_per_min - _lpm) * (1.0 - exp(-dt / 8.0))
	var p := inner_pressure(medium)
	var path := _path(medium)
	var spent := false                                            # loop running without lime
	var out := 0.0
	var o2_mol := (body_o2 if body_o2 > 0.0 else _oxygen_need(litres_per_min)) * dt
	match path:
		OPEN:
			var a := _raw(active_tank)
			out = minf(_open_flow(litres_per_min, p, a[5]) * dt, _usable_mol(active_tank, p))
			_exhale(out, o2_mol, medium, a); _draw(active_tank, out)
		SEMI:
			var a := _raw(active_tank)
			var used := minf(_semi_flow(litres_per_min, p, a) * dt, _usable_mol(active_tank, p))
			out = maxf(0.0, used - o2_mol); _draw(active_tank, used); spent = not _absorb(o2_mol * Physiology.RQ)
		LOOP:
			_loop_parts(p, true)
			_draw(_oxygen_slot(p), o2_mol); spent = not _absorb(o2_mol * Physiology.RQ)
		AMPOULE: ampoule = maxf(0.0, ampoule - litres_per_min / BREATH_LITRES / 60.0 * dt)
	# Without lime a loop turns on you in about two minutes.
	if spent: loop_co2 = minf(loop_co2 + 0.045 * o2_mol / (Physiology.REST_O2 * 3.0), 12.0)
	else: loop_co2 = maxf(0.0, loop_co2 - 0.4 * dt)
	if path != AMPOULE and path != NONE: _remember(breath_inert(path, medium))
	return out

func breath_inert(path: int, medium: Medium) -> PackedFloat64Array:
	match path:
		ROOM: return PackedFloat64Array([medium.partial(Defs.Gas.N2), medium.partial(Defs.Gas.HE), medium.partial(Defs.Gas.H2)]) if medium.comp else PackedFloat64Array([1.0, 0.0, 0.0])
		LOOP: return PackedFloat64Array([_loop[0], _loop[1], _loop[2]])
	return PackedFloat64Array([bottle_share(active_tank, Defs.Gas.N2), bottle_share(active_tank, Defs.Gas.HE), bottle_share(active_tank, Defs.Gas.H2)])
func _remember(v: PackedFloat64Array) -> void:
	var t := v[0] + v[1] + v[2]
	if t < 1e-9: return
	for i in 3: _inert[i] = v[i] / t

func _open_flow(lpm: float, p: float, temp: float) -> float: return p * lpm / 60000.0 / (Defs.R * temp)    ## mol/s
## Metabolic oxygen (mol/s) behind a breathing rate, undoing Physiology.lpm_for().
func _oxygen_need(lpm: float) -> float:
	var ns := Game.need_scale()
	return Physiology.REST_O2 * Physiology.met(clampf((lpm / ns - 20.0) / 68.0, 0.0, 1.2)) * ns
func _semi_flow(lpm: float, p: float, a: Array) -> float:
	var t: float = maxf(a[0] + a[1] + a[2] + a[3] + a[4], 1e-9)
	return minf(_open_flow(lpm, p, a[5]), _oxygen_need(lpm) / maxf(a[0] / t, 0.01))
func _exhale(mol: float, o2_used: float, medium: Medium, a: Array) -> void:
	var c := medium.comp
	if c == null or c.flooded() or mol <= 0.0: return
	var t: float = maxf(a[0] + a[1] + a[2] + a[3] + a[4], 1e-9)
	var burned := minf(o2_used, a[0] / t * mol)
	c.mix.n[0] += a[0] / t * mol - burned; c.mix.n[1] += a[1] / t * mol; c.mix.n[2] += a[2] / t * mol + burned * Physiology.RQ
	c.mix.n[3] += a[3] / t * mol; c.mix.n[4] += a[4] / t * mol

# ---- soda lime, ampoule ------------------------------------------------------------------------------------------------
## mol of CO2 the fitted cartridge can still take.
func lime() -> float:
	if not has_rebreather(): return 0.0
	var meta: Dictionary = gear.breather.get("meta", {})
	return meta.get("lime", LIME_MOL)
func _absorb(co2: float) -> bool:
	var left := lime()
	if left <= 0.0: return false
	if not gear.breather.has("meta"): gear.breather.meta = {}
	gear.breather.meta.lime = maxf(0.0, left - co2)
	return true
## Swaps in a fresh cartridge from an inventory. False if there is none, or the old one is still nearly full.
func fit_cartridge(from: Inventory) -> bool:
	if not has_rebreather() or lime() > LIME_MOL * 0.9 or not from.remove("soda_lime", 1): return false
	if not gear.breather.has("meta"): gear.breather.meta = {}
	gear.breather.meta.lime = LIME_MOL; loop_co2 = 0.0; changed.emit()
	return true
## Breaks an oxygen ampoule: forty breaths, spent only while nothing better is there. Takes one from `from` if given.
func use_ampoule(from: Inventory = null) -> bool:
	if from != null and not from.remove("o2_ampoule", 1): return false
	ampoule += AMPOULE_BREATHS
	return true
## Respawn mercy: gas that is safe at this depth, enough to get somewhere.
func emergency_fill(medium: Medium) -> void:
	helmet = true; _sync()
	var p := inner_pressure(medium)
	if _path(medium) in [OPEN, LOOP, SEMI] and _fit_to_breathe(_path(medium), medium, p) and gas_minutes(medium) > 5.0: return
	var id: String = gear[active_tank].get("id", "bottle_small")
	var o2 := clampf(40.0 / p, 0.005, 0.21); var n2 := minf(1.0 - o2, 270.0 / p)
	gear[active_tank] = filled(id, [o2, n2, 0.0, 1.0 - o2 - n2]); ampoule = maxf(ampoule, AMPOULE_BREATHS); loop_co2 = 0.0; changed.emit()

# ---- reading it -----------------------------------------------------------------------------------------------------------
## Minutes of gas in the bottle in use at this pressure and the present breathing rate (rebreather: oxygen or lime, whichever ends first).
func gas_minutes(medium: Medium) -> float: return minutes_at(medium.pressure if not is_hard() else Defs.ATM)
func minutes_at(p: float, lpm := -1.0) -> float:
	var rate := lpm if lpm > 0.0 else maxf(_lpm, 10.0)
	var o2 := _oxygen_need(rate)
	if has_rebreather():
		var minutes := lime() / (o2 * Physiology.RQ) / 60.0
		var ox := _oxygen_slot(p)
		if ox != "": return minf(minutes, _usable_mol(ox, p) / o2 / 60.0)
		var m := _raw(active_tank)
		return minf(minutes, _usable_mol(active_tank, p) / maxf(_semi_flow(rate, p, m), 1e-9) / 60.0) if not m.is_empty() else 0.0
	var a := _raw(active_tank)
	return _usable_mol(active_tank, p) / maxf(_open_flow(rate, p, a[5]), 1e-9) / 60.0 if not a.is_empty() else 0.0
## The same for the bottle not in use.
func spare_minutes(medium: Medium) -> float:
	var a := _raw(other_tank()); var p := inner_pressure(medium)
	return _usable_mol(other_tank(), p) / maxf(_open_flow(maxf(_lpm, 10.0), p, a[5]), 1e-9) / 60.0 if not a.is_empty() else 0.0

## Share of pressure beyond the hard suit's rating, 0 while inside it.
func _overdepth(medium: Medium) -> float: return maxf(0.0, medium.pressure / hard_limit_kpa() - 1.0) if is_hard() and helmet else 0.0
static func hard_limit_kpa() -> float: return Defs.ATM + Defs.RHO_G * HARD_DEPTH

## Same shape as Physiology.warnings(), which already includes these.
func warnings(medium: Medium) -> Array:
	var w := []
	var path := _path(medium)
	var p := inner_pressure(medium)
	if path == AMPOULE: _say(w, "ampoule", "On the ampoule. %d breaths" % ceili(ampoule), 2)
	if (path == NONE or path == AMPOULE) and medium.wet:
		if not helmet: _say(w, "gas", "Helmet is off", 2)
		elif _usable(other_tank(), p): _say(w, "gas", "Bottle empty. Switch to the other one", 2)
		else: _say(w, "gas", "Bottles empty", 2)
	elif path == ROOM and helmet: _say(w, "gas", "No gas. Helmet valve open to the room", 1)
	elif path == OPEN or path == SEMI or path == LOOP:
		var s := gas_minutes(medium) * 60.0
		var lime_first := path != OPEN and lime() / maxf(_oxygen_need(_lpm) * Physiology.RQ, 1e-9) <= s + 1.0
		if path != OPEN and lime() <= 0.0: _say(w, "lime", "Soda lime spent. Come off the loop", 2)
		elif s < 240.0: _say(w, "lime" if lime_first else "gas", ("Soda lime spent in %s" if lime_first else "Oxygen empty in %s" if path == LOOP else "Bottle empty in %s") % Fmt.time(s), 2 if s < 75.0 else 1, s)
		if path == LOOP and _diluent_slot(p) == "" and _loop_parts(p, false)[0] > 140.0: _say(w, "diluent", "No diluent. The loop is filling with oxygen", 2)
	if is_hard() and helmet:
		var d := (medium.pressure - Defs.ATM) / Defs.RHO_G
		if d > HARD_DEPTH: _say(w, "crush", "Hard suit past its depth. Go up", 2)
		elif d > HARD_DEPTH * 0.92: _say(w, "crush", "Hard suit near its limit, %d of %d m" % [int(d), int(HARD_DEPTH)], 1)
	return w
func _say(w: Array, id: String, text: String, level: int, eta := -1.0) -> void: w.append({"id": id, "text": text, "level": level, "eta": eta})

func to_data() -> Dictionary:
	return {"helmet": helmet, "gear": gear.duplicate(true), "active": active_tank, "setpoint": setpoint, "ampoule": ampoule, "loop_co2": loop_co2, "loop": _loop.duplicate(), "inert": _inert.duplicate()}
func from_data(d: Dictionary) -> void:
	helmet = d.get("helmet", true); _untouched = false; active_tank = d.get("active", "tank"); setpoint = d.get("setpoint", 70.0)
	ampoule = d.get("ampoule", 0.0); loop_co2 = d.get("loop_co2", 0.0)
	var g: Dictionary = d.get("gear", {})
	for s in SLOTS: gear[s] = g.get(s, {}).duplicate(true)
	if d.has("loop"): _loop = d.loop.duplicate()
	if d.has("inert"): _inert = d.inert.duplicate()
	var dil := _diluent_slot(0.0)
	_loop_from = gear[dil] if dil != "" else {}
	changed.emit()
