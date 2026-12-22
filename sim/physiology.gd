class_name Physiology
extends RefCounted
## The diver's body. Pure logic: feed it what is breathed and what surrounds it, read back condition, screen effects and warnings.
##
## Units: health, food, water 0..100. core_temp in kelvin (310.15 = well). bends, narcosis, hpns, cns, lung, co2_load, fatigue 0..1
## with 0 = fine. o2_sat 0..1 with 1 = fine. Partial pressures in kPa.
##
## Caller, once per tick:
##   var b := suit.breath(medium)
##   physio.step(dt, b, medium, exertion, suit.insulation())     exertion: 0 rest, ~0.2 walking, ~0.5 swimming or working, 1 sprinting
##   suit.consume(dt, physio.breathing_lpm(), medium)
##   if b.source == "room" and medium.comp: apply metabolism() to the room (gas from a bottle is exhausted by the suit itself)
## health reaching 0 sets `dead`, `cause_id` and `cause` (text). Writing `health` directly is fine too: a drop shows as pain, raising it revives.
## Set `asleep` while in a bunk (time skipped by Game.skip_time counts as sleep anyway); step() accepts long dt.

const T_WELL := 310.15
const TISSUES := 3
const HALF_N2: Array[float] = [90.0, 360.0, 1200.0]   ## s. Fast, medium, slow: real 5 / 40 / 240 min, compressed
const HE_SPEED := 2.65                                ## helium moves this much faster than nitrogen
const WASHOUT := 24.0                                ## gas leaves this much faster than it came, as long as no bubbles block the way out
const EASE := 1.02                                    ## share of the ceiling a machine keeps when it brings somebody up
const M_A: Array[float] = [190.0, 100.0, 45.0]        ## tolerated tissue pressure M = A + ambient / B, kPa
const M_B: Array[float] = [0.60, 0.75, 0.92]
const LUNG_VAPOUR := 6.3                              ## kPa of the breath that is always water
const REST_O2 := 0.0112 * Defs.METABOLIC_SCALE / 60.0 ## mol/s at rest
const RQ := 0.85                                      ## CO2 out per O2 in
const CONVULSION := 18.0                              ## s
const MAX_DT := 0.5
const NARC_H2 := 0.55
const CAUSES := {
	"hypoxia": "lack of oxygen", "co2": "carbon dioxide", "cns": "an oxygen convulsion", "lung": "oxygen-burned lungs", "bends": "the bends",
	"cold": "hypothermia", "heat": "heat stroke", "hunger": "starvation", "thirst": "thirst", "crush": "the pressure", "hpns": "helium tremor",
}

var health := 100.0
var food := 80.0
var water := 80.0
var core_temp := T_WELL
var o2_sat := 1.0
var co2_load := 0.0
var narcosis := 0.0
var hpns := 0.0                    ## helium tremor
var cns := 0.0                     ## oxygen clock; convulsion at 1
var lung := 0.0
var bends := 0.0                   ## symptoms
var fatigue := 0.0
var sickness := 0.0                ## bad food
var tissues: Array[Dictionary] = []   ## fast, medium, slow: {n2, he} kPa (hydrogen counts as helium)
var asleep := false
var dead := false
var cause := ""                    ## what killed you, as text that follows "Killed by"
var cause_id := ""                 ## key of CAUSES, or "" for injuries
var convulsing := 0.0              ## seconds left

var _fresh := true                 ## first breath in a room: the body is already used to that pressure
var _ns := 1.0
var _exertion := 0.0
var _sleeping := false
var _insp := {"o2": 21.0, "n2": 75.0, "co2": 0.0, "he": 0.0, "h2": 0.0}
var _p := Defs.ATM
var _source := "room"
var _medium: Medium
var _suit: Suit
var _hp_adapt := Defs.ATM          ## pressure the nerves have got used to
var _core_rate := 0.0              ## K/s
var _cns_rate := 0.0               ## 1/s
var _sat_rate := 0.0
var _bends_rate := 0.0
var _o2_trend := 0.0               ## kPa/s, smoothed
var _co2_trend := 0.0
var _trend_age := 0.0
var _drain_total := 0.0            ## health/s lost this step
var _drain_worst := 0.0
var _drain_cause := ""
var _well_for := 0.0
var _hurt_pulse := 0.0
var _seen_health := 100.0
var _black := 0.0
var _clock := 0.0
var _fx := {"narcosis": 0.0, "hypoxia": 0.0, "co2": 0.0, "cns": 0.0, "tremor": 0.0, "cold": 0.0, "pain": 0.0, "blackout": 0.0}
var _met := {"o2": REST_O2, "co2": REST_O2 * RQ, "heat": 100.0}
var _warn: Array = []
var _warn_in := 0.0

static var _curve_sat := PackedFloat64Array([0, 0, 6, 0.05, 8, 0.15, 10, 0.32, 12, 0.62, 14, 0.86, 16, 0.95, 20, 1.0])
static var _curve_co2 := PackedFloat64Array([0.15, 0, 0.5, 0.06, 1, 0.15, 2, 0.35, 4, 0.62, 6, 0.85, 8, 1.0])
static var _curve_narc := PackedFloat64Array([200, 0, 240, 0.1, 320, 0.3, 470, 0.6, 630, 0.85, 790, 1.0])
static var _curve_cns := PackedFloat64Array([120, 0, 140, 1.0 / 1800.0, 160, 1.0 / 300.0, 200, 1.0 / 100.0, 340, 1.0 / 30.0, 600, 1.0 / 12.0])   ## clock speed, 1/s

func _init() -> void:
	_set_tissues(0.79 * (Defs.ATM - LUNG_VAPOUR), 0.0)

## Back to a healthy, rested body (respawn). Tissues take the pressure of the next room breathed in.
func reset() -> void:
	health = 100.0; _seen_health = 100.0; food = maxf(food, 50.0); water = maxf(water, 50.0); core_temp = T_WELL; o2_sat = 1.0; co2_load = 0.0
	narcosis = 0.0; hpns = 0.0; cns = 0.0; lung *= 0.5; bends = 0.0; fatigue = minf(fatigue, 0.4); sickness = 0.0; convulsing = 0.0
	dead = false; cause = ""; cause_id = ""; asleep = false; _black = 0.0; _hurt_pulse = 0.0; _well_for = 0.0; _trend_age = 0.0; _fresh = true
	_set_tissues(0.79 * (Defs.ATM - LUNG_VAPOUR), 0.0); _refresh_effects(0.0); _warn = []; _warn_in = 0.0

## Tissues of someone who has lived at `kpa` on this gas for days.
func saturate(kpa: float, n2_fraction := 0.79, he_fraction := 0.0) -> void:
	_fresh = false; _hp_adapt = kpa
	_set_tissues(n2_fraction * (kpa - LUNG_VAPOUR), he_fraction * (kpa - LUNG_VAPOUR))

func _set_tissues(n2: float, he: float) -> void:
	tissues.clear()
	for i in TISSUES: tissues.append({"n2": n2, "he": he})

# ---- one step --------------------------------------------------------------------------------------------------
func step(dt: float, breath: Dictionary, medium: Medium, exertion := 0.0, insulation := 0.4) -> void:
	if dt <= 0.0: return
	if health < _seen_health - 0.5:                                   # someone else hurt us
		_hurt_pulse = minf(1.0, _hurt_pulse + (_seen_health - health) / 35.0); _well_for = 0.0
	if dead and health > 0.0: dead = false; cause = ""; cause_id = ""
	if dead or health <= 0.0:
		dead = true; _refresh_effects(dt); return
	if Game.creative:
		_stay_well(); return
	_ns = Game.need_scale(); _sleeping = asleep or (Game.state == Game.State.PLAYING and not Sim.running)
	_exertion = clampf(exertion, 0.0, 1.0) if not _sleeping else 0.0
	_suit = breath.get("suit") as Suit
	_read_breath(dt, breath, _medium == null or _medium.comp != medium.comp)
	_medium = medium
	var left := dt
	while left > 1e-6 and not dead:
		var h := minf(left, MAX_DT); left -= h
		_drain_total = 0.0; _drain_worst = 0.0
		_oxygen(h); _carbon_dioxide(h); _narcosis_and_tremor(h); _oxygen_toxicity(h); _decompress(h)
		_temperature(h, medium, insulation); _needs(h)
		var crush: float = breath.get("crush", 0.0)
		if crush > 0.0: _drain(4.0 + crush * 60.0, "crush", h)
		_heal(h)
	_seen_health = health
	_metabolise()
	if _suit: _suit.body_lpm = breathing_lpm(); _suit.body_o2 = _met.o2
	_refresh_effects(dt)
	_warn_in -= dt
	if _warn_in <= 0.0: _warn_in = 0.25; _warn = _build_warnings()

func _read_breath(dt: float, b: Dictionary, moved: bool) -> void:
	var src: String = b.get("source", "none")
	var p: float = b.get("pressure", _p)
	if src != "none":
		var o2: float = b.get("o2", 0.0); var co2: float = b.get("co2", 0.0)
		if moved or src != _source or absf(p - _p) > 0.02 * p + 1.0 or absf(co2 - float(_insp.co2)) > 0.08 or absf(o2 - float(_insp.o2)) > 0.4:
			_trend_age = 0.0; _o2_trend = 0.0; _co2_trend = 0.0      # another room, a door, a new bottle: the old trend says nothing
		else:
			var k := 1.0 - exp(-dt / 12.0)
			_o2_trend += ((o2 - float(_insp.o2)) / dt - _o2_trend) * k
			_co2_trend += ((co2 - float(_insp.co2)) / dt - _co2_trend) * k
			_trend_age += dt
		_insp.o2 = o2; _insp.co2 = co2
		_insp.n2 = b.get("n2", 0.0); _insp.he = b.get("he", 0.0); _insp.h2 = b.get("h2", 0.0)
	_source = src; _p = maxf(p, 1.0)
	if _fresh and src == "room":
		saturate(_p, float(_insp.n2) / _p, (float(_insp.he) + float(_insp.h2)) / _p)

func _oxygen(dt: float) -> void:
	var target := 0.0 if _source == "none" else _curve(_curve_sat, float(_insp.o2) * (1.0 - 0.35 * lung))
	var d := target - o2_sat
	# Falling: about 35 s of a held breath until grey, 70 s until death when swimming. Rising: three good breaths.
	var rate := maxf(d * 0.08, -(0.7 + 0.6 * _exertion) / 80.0) if d < 0.0 else minf(d * 0.5, 0.14)
	o2_sat = clampf(o2_sat + rate * dt, 0.0, 1.0); _sat_rate = rate
	if o2_sat < 0.45: _drain((0.45 - o2_sat) / 0.45 * 9.0, "hypoxia", dt)

func _carbon_dioxide(dt: float) -> void:
	if _source == "none": co2_load = minf(co2_load + dt * (0.7 + 0.6 * _exertion) / 110.0, maxf(co2_load, 0.8))
	else:
		var target := _curve(_curve_co2, _insp.co2)
		co2_load += (target - co2_load) * (1.0 - exp(-dt / (20.0 if target > co2_load else 14.0)))
	if co2_load > 0.62: _drain((co2_load - 0.62) / 0.38 * 3.5, "co2", dt)

func _narcosis_and_tremor(dt: float) -> void:
	var n2 := 0.0; var he := 0.0; var h2 := 0.0
	if _source != "none": n2 = _insp.n2; he = _insp.he; h2 = _insp.h2
	else: n2 = tissues[0].n2; he = tissues[0].he                      # holding a breath does not sober you up
	var target := clampf(_curve(_curve_narc, n2 + NARC_H2 * h2) * (1.0 + 0.3 * co2_load), 0.0, 1.0)
	narcosis += (target - narcosis) * (1.0 - exp(-dt / (18.0 if target > narcosis else 9.0)))
	# HPNS: depth plus compression speed, softened by a little nitrogen or hydrogen.
	_hp_adapt += (_p - _hp_adapt) * _half(dt, 150.0)
	var shake := 0.0
	if _p > 1600.0:
		shake = pow(clampf((_p - 1600.0) / 6500.0, 0.0, 1.0), 0.8) + clampf((_p - _hp_adapt) / 2500.0, 0.0, 0.5)
		shake *= smoothstep(0.35, 0.6, he / _p) * (1.0 - 0.8 * clampf(maxf(n2 / _p / 0.07, h2 / _p / 0.25), 0.0, 1.0))
	hpns += (clampf(shake, 0.0, 1.0) - hpns) * (1.0 - exp(-dt / 10.0))
	if hpns > 0.9: _drain(0.4, "hpns", dt)

func _oxygen_toxicity(dt: float) -> void:
	var o2: float = _insp.o2 if _source != "none" else 0.0
	_cns_rate = _curve(_curve_cns, o2) * (0.6 + 0.8 * _exertion + 0.6 * smoothstep(0.2, 0.6, co2_load)) * lerpf(1.0, _ns, 0.5)
	if convulsing > 0.0:
		convulsing -= dt; _drain(1.4, "cns", dt)
		if convulsing <= 0.0: convulsing = 0.0; cns = 0.55
	elif _cns_rate > 0.0:
		cns += _cns_rate * dt
		if cns >= 1.0: cns = 1.0; convulsing = CONVULSION
	else: cns *= 1.0 - _half(dt, 240.0)
	# Pulmonary dose: hours above half a bar, not minutes.
	if o2 > 50.0: lung = minf(1.0, lung + pow((o2 - 50.0) / 50.0, 0.83) * dt / 10000.0 * _ns)
	else: lung *= 1.0 - _half(dt, 1800.0)
	if lung > 0.8: _drain((lung - 0.8) * 0.5, "lung", dt)

func _decompress(dt: float) -> void:
	if _source != "none":
		var wetf := maxf(0.0, _p - LUNG_VAPOUR) / _p
		var n2: float = _insp.n2 * wetf
		var he: float = (float(_insp.he) + float(_insp.h2)) * wetf
		var clear := supersaturation() <= 1.0
		for i in TISSUES:
			var t := tissues[i]
			t.n2 = exchange(t.n2, n2, HALF_N2[i], dt, clear); t.he = exchange(t.he, he, HALF_N2[i] / HE_SPEED, dt, clear)
	var r := supersaturation()
	if r > 1.0:
		# Worse violations grow faster and further: a minute too long is an aching elbow, leaving saturation is fatal.
		var worst := clampf((r - 1.0) * 3.2, 0.15, 1.0)
		_bends_rate = (0.0004 + 0.015 * (r - 1.0)) * lerpf(1.0, _ns, 0.5) if bends < worst else 0.0
	else:
		_bends_rate = -(0.0006 + 0.008 * clampf((0.98 - r) / 0.2, 0.0, 1.0)) * (1.0 + clampf(float(_insp.o2) / 150.0, 0.0, 1.0))
	bends = clampf(bends + _bends_rate * dt, 0.0, 1.0)
	if bends > 0.45: _drain((bends - 0.45) * 1.4, "bends", dt)

func _temperature(dt: float, medium: Medium, insulation: float) -> void:
	var he: float = (float(_insp.he) + 0.8 * float(_insp.h2)) / _p if _source != "none" else 0.0
	var skin := 1.0 - clampf(insulation, 0.0, 0.97)
	var u := 0.0375 * (1.0 + 1.2 * he)                                # K/min per K of difference, in water
	if not medium.wet:
		var room_he := 0.0
		if medium.comp: room_he = (medium.partial(Defs.Gas.HE) + medium.partial(Defs.Gas.H2)) / maxf(medium.pressure, 1.0)
		u = 0.0075 * (1.0 + 3.0 * room_he) * pow(clampf(medium.pressure / Defs.ATM, 0.1, 100.0), 0.4)
	var net := 0.39 * (0.8 + 0.6 * _exertion) - u * (core_temp - medium.temp) * skin   # K/min
	if net < 0.0: _core_rate = net * lerpf(1.0, _ns, 0.6) / 60.0
	elif core_temp < T_WELL: _core_rate = minf(net * 2.2, 1.0) / 60.0
	elif medium.temp > 313.0: _core_rate = (medium.temp - 313.0) * (0.0018 if medium.wet else 0.0006) * (1.0 - 0.5 * insulation)
	else: _core_rate = -0.01 if core_temp > T_WELL + 0.01 else 0.0    # sweat it off
	var before := core_temp
	core_temp = clampf(core_temp + _core_rate * dt, 293.0, 316.0)
	if (before - T_WELL) * (core_temp - T_WELL) < 0.0: core_temp = T_WELL
	if core_temp < 306.15: _drain((306.15 - core_temp) * 0.3, "cold", dt)
	if core_temp > 313.15: _drain((core_temp - 313.15) * 0.8, "heat", dt)

func _needs(dt: float) -> void:
	var work := (0.75 + 0.5 * _exertion) * _ns * (0.4 if _sleeping else 1.0)
	var shiver := 1.4 if core_temp < 309.0 else 1.0
	food = maxf(0.0, food - 1.7 / 60.0 * work * shiver * dt)
	water = maxf(0.0, water - 2.4 / 60.0 * work * dt)
	fatigue = clampf(fatigue + dt * (-1.0 / 420.0 if _sleeping else (0.7 + 0.6 * _exertion) * _ns / 3600.0), 0.0, 1.0)
	if sickness > 0.0:
		sickness = maxf(0.0, sickness - dt / 90.0)
		water = maxf(0.0, water - 0.12 * dt); food = maxf(0.0, food - 0.08 * dt)
	if food <= 0.0: _drain(0.12, "hunger", dt)
	if water <= 0.0: _drain(0.2, "thirst", dt)

func _drain(per_s: float, why: String, dt: float) -> void:
	var r := per_s * lerpf(1.0, _ns, 0.6)
	_drain_total += r
	if r > _drain_worst: _drain_worst = r; _drain_cause = why
	health -= r * dt
	if health <= 0.0: health = 0.0; dead = true; cause_id = _drain_cause; cause = CAUSES[_drain_cause]

func _heal(dt: float) -> void:
	_well_for = _well_for + dt if _drain_total <= 0.0 else 0.0
	if dead or _well_for < 6.0 or food < 20.0 or water < 20.0: return
	health = minf(100.0, health + 0.12 * (3.0 if _sleeping else 1.0) * (1.0 - 0.6 * lung) / _ns * dt)

## One gas in one tissue, `dt` seconds on towards what is breathed. Out goes WASHOUT times faster than in while the body is
## `clear` of bubbles; bubbles hold it back, so coming up too fast costs time as well as health.
static func exchange(held: float, breathed: float, half_time: float, dt: float, clear: bool) -> float:
	return held + (breathed - held) * _half(dt, half_time / WASHOUT if clear and breathed < held else half_time)

func _stay_well() -> void:
	health = 100.0; _seen_health = 100.0; dead = false; cause = ""; food = 100.0; water = 100.0; core_temp = T_WELL; o2_sat = 1.0; co2_load = 0.0; narcosis = 0.0; hpns = 0.0
	cns = 0.0; lung = 0.0; bends = 0.0; fatigue = 0.0; sickness = 0.0; convulsing = 0.0; _black = 0.0; _hurt_pulse = 0.0; _fresh = true
	for k: String in _fx: _fx[k] = 0.0
	_warn.clear()

# ---- things done to the body -------------------------------------------------------------------------------------
func damage(amount: float, why: String) -> void:
	if dead or amount <= 0.0 or Game.creative: return
	health -= amount; _seen_health = health; _well_for = 0.0; _hurt_pulse = minf(1.0, _hurt_pulse + amount / 35.0)
	if health <= 0.0: health = 0.0; dead = true; cause = why

func heal(amount: float) -> void:
	if not dead: health = clampf(health + amount, 0.0, 100.0)

## `def` is an item definition with food, water and maybe sick (chance).
func eat(def: Dictionary) -> void:
	food = clampf(food + float(def.get("food", 0.0)), 0.0, 100.0)
	water = clampf(water + float(def.get("water", 0.0)), 0.0, 100.0)
	if randf() < float(def.get("sick", 0.0)): sickness = 1.0

## Opens an oxygen ampoule in the mask (see Suit.use_ampoule).
func ampoule() -> void:
	if _suit: _suit.use_ampoule()
	o2_sat = minf(1.0, o2_sat + 0.15)

# ---- reading the body ----------------------------------------------------------------------------------------------
## Litres of gas moved per minute, at whatever pressure is breathed.
func breathing_lpm() -> float: return lpm_for(_exertion) * (1.0 + 1.3 * co2_load + (0.2 if core_temp < 309.0 else 0.0) + 0.3 * lung)
static func lpm_for(exertion: float) -> float: return (20.0 + 68.0 * exertion) * Game.need_scale()
## Metabolic rate: 1 at rest, 3 swimming, 6 flat out.
static func met(exertion: float) -> float: return 1.0 + 3.0 * exertion + 2.0 * exertion * exertion

## mol/s of O2 taken and CO2 given, W of heat.
func metabolism() -> Dictionary: return _met
func _metabolise() -> void:
	var m := met(_exertion) * (0.8 if _sleeping else 1.0)
	_met.o2 = REST_O2 * m * _ns; _met.co2 = REST_O2 * m * RQ * _ns; _met.heat = 80.0 + 60.0 * m

func tissue_total(i: int) -> float: return float(tissues[i].n2) + float(tissues[i].he)
## Tissue pressure over what it tolerates at this ambient pressure. Above 1 bubbles form.
func supersaturation(ambient := -1.0) -> float:
	var p := ambient if ambient > 0.0 else _p
	var r := 0.0
	for i in TISSUES: r = maxf(r, tissue_total(i) / (M_A[i] + p / M_B[i]))
	return r
## Lowest ambient pressure that is safe right now, kPa. 0 when there is no limit.
func ceiling_kpa() -> float:
	var c := 0.0
	for i in TISSUES: c = maxf(c, (tissue_total(i) - M_A[i]) * M_B[i])
	return c
## The same as a depth below the sea surface, m. 0 = free to surface.
func ceiling_depth() -> float: return maxf(0.0, (ceiling_kpa() - Defs.ATM) / Defs.RHO_G)
func safe_at(kpa: float) -> bool: return supersaturation(kpa) <= 1.0
## Seconds to wait here, on this gas, until `kpa` is safe. 0 = now, -1 = it never will be at this pressure.
func wait_until_safe(kpa := Defs.ATM) -> float:
	if safe_at(kpa): return 0.0
	var wetf := maxf(0.0, _p - LUNG_VAPOUR) / _p
	var n2: float = _insp.n2 * wetf
	var he: float = (float(_insp.he) + float(_insp.h2)) * wetf
	var fizz := 0.0                                                    # with bubbles, first the slow wait until they stop blocking
	if supersaturation() > 1.0:
		fizz = _wait(tissues, _p, n2, he, false)
		if fizz < 0.0: return -1.0
	var held: Array = tissues
	if fizz > 0.0:
		held = []
		for i in TISSUES: held.append({"n2": exchange(tissues[i].n2, n2, HALF_N2[i], fizz, false), "he": exchange(tissues[i].he, he, HALF_N2[i] / HE_SPEED, fizz, false)})
	var rest := _wait(held, kpa, n2, he, true)
	return -1.0 if rest < 0.0 else fizz + rest
## Seconds until every tissue of `held` fits under `kpa` while breathing n2 and he. -1 = never.
static func _wait(held: Array, kpa: float, n2: float, he: float, clear: bool) -> float:
	var longest := 0.0
	for i in TISSUES:
		var limit := M_A[i] + kpa / M_B[i]
		if float(held[i].n2) + float(held[i].he) <= limit: continue
		if n2 + he >= limit - 0.5: return -1.0
		var lo := 0.0; var hi := HALF_N2[i] * 8.0
		for k in 14:
			var t := (lo + hi) * 0.5
			var left := exchange(held[i].n2, n2, HALF_N2[i], t, clear) + exchange(held[i].he, he, HALF_N2[i] / HE_SPEED, t, clear)
			if left > limit: lo = t
			else: hi = t
		longest = maxf(longest, hi)
	return longest

## Seconds to come up from here to `kpa`, following the ceiling down on this same gas (a loop keeps its oxygen, a bottle its mixture). 0 = nothing holds you, -1 = over an hour.
func ease_time(kpa: float) -> float:
	const H := 2.0
	var loop: bool = _suit != null and _suit.helmet and _suit.has_rebreather(); var o2: float = _insp.o2 if loop else 0.0
	var share := 1.0 / maxf(_p - o2, 1.0); var n2: float = _insp.n2 * share; var he: float = (float(_insp.he) + float(_insp.h2)) * share
	var a := PackedFloat64Array(); var b := PackedFloat64Array(); var p := _p; var t := 0.0
	for i in TISSUES: a.append(tissues[i].n2); b.append(tissues[i].he)
	while t < 3600.0:
		var c := 0.0
		for i in TISSUES: c = maxf(c, (a[i] + b[i] - M_A[i]) * M_B[i])
		if c <= kpa: return t
		p = clampf(c * EASE, kpa, p); var wet := maxf(0.0, p - o2 - LUNG_VAPOUR)
		for i in TISSUES: a[i] = exchange(a[i], n2 * wet, HALF_N2[i], H, true); b[i] = exchange(b[i], he * wet, HALF_N2[i] / HE_SPEED, H, true)
		t += H
	return -1.0

func is_breathing() -> bool: return _source != "none"
func conscious() -> bool: return not dead and convulsing <= 0.0 and _black < 0.9

## 0..1 strengths for the screen. The same dictionary every call: read it, do not keep it.
func effects() -> Dictionary: return _fx
func _refresh_effects(dt: float) -> void:
	_clock = fmod(_clock + dt, 1000.0)
	_hurt_pulse = maxf(0.0, _hurt_pulse - dt * 0.8)
	var cold := 1.0 - smoothstep(304.0, 309.4, core_temp)
	var waves := 0.75 + 0.25 * sin(_clock * 1.7)                       # consciousness comes and goes before it goes
	var black := maxf(1.0 - smoothstep(0.25, 0.62, o2_sat), smoothstep(0.66, 1.0, co2_load)) * waves
	black = maxf(black, smoothstep(0.9, 1.0, narcosis) * 0.7 * waves)
	if o2_sat < 0.28 or co2_load > 0.97: black = 1.0
	if convulsing > 0.0: black = 0.96
	if dead: black = 1.0
	_black += (black - _black) * (1.0 - exp(-dt * 3.0))
	_fx.narcosis = maxf(narcosis, sickness * 0.35)
	_fx.hypoxia = 1.0 - smoothstep(0.4, 0.93, o2_sat)
	_fx.co2 = co2_load
	_fx.cns = 1.0 if convulsing > 0.0 else smoothstep(0.25, 1.0, cns)
	_fx.tremor = 1.0 if convulsing > 0.0 else maxf(hpns, cold * (1.0 - cold) * 1.4)   # shivering stops when it gets serious
	_fx.cold = cold
	_fx.pain = clampf(maxf(_hurt_pulse, smoothstep(0.05, 0.9, bends)) + smoothstep(40.0, 5.0, health) * 0.3, 0.0, 1.0)
	_fx.blackout = clampf(_black, 0.0, 1.0)

## Multiplier for swimming, walking and working.
func speed_factor() -> float:
	if dead: return 0.0
	if convulsing > 0.0: return 0.05
	var f := 1.0 - 0.35 * float(_fx.hypoxia)
	f *= 1.0 - 0.3 * co2_load
	f *= 1.0 - 0.25 * narcosis
	f *= 1.0 - 0.6 * bends
	f *= 1.0 - 0.4 * float(_fx.cold)
	f *= 1.0 - 0.25 * hpns
	f *= 1.0 - 0.3 * smoothstep(0.65, 1.0, fatigue)
	if food < 10.0 or water < 10.0: f *= 0.85
	return clampf(f * (1.0 - 0.6 * _black), 0.1, 1.0)

# ---- warnings --------------------------------------------------------------------------------------------------------
## [{id, text, level, eta}] worst first. level 1 caution, 2 danger. eta in seconds until it matters, -1 when unknown;
## the text already says it. Refreshed four times a second.
func warnings() -> Array: return _warn

func _build_warnings() -> Array:
	var w := []
	if _source == "none":
		if o2_sat < 0.45: _say(w, "o2", "Blacking out. Breathe", 2)
		else: _say(w, "o2", "No gas. Blackout in %s", 2, (o2_sat - 0.45) / maxf(-_sat_rate, 0.001), 600.0)
	else: _air_warnings(w)
	_pressure_warnings(w)
	_condition_warnings(w)
	if _suit and _medium: w.append_array(_suit.warnings(_medium))
	w.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.level != b.level: return a.level > b.level
		return (a.eta if a.eta >= 0.0 else 1e6) < (b.eta if b.eta >= 0.0 else 1e6))
	return w

## `text` may hold one %s for the time left; without a usable eta its last sentence is dropped.
func _say(w: Array, id: String, text: String, level: int, eta := -1.0, longest := 1800.0) -> void:
	if eta > longest or eta < 0.0: eta = -1.0
	if text.contains("%s"): text = text % Fmt.time(eta) if eta >= 0.0 else text.get_slice(". ", 0)
	w.append({"id": id, "text": text, "level": level, "eta": eta})

## Seconds until `value` reaches `limit` at the present trend, or -1.
func _eta(value: float, limit: float, trend: float) -> float:
	if _trend_age < 5.0: return -1.0
	var rate := trend / (1.0 - exp(-_trend_age / 12.0))              # the average started from zero; undo that
	if absf(rate) < 1e-6 or (limit - value) * rate <= 0.0: return -1.0
	return (limit - value) / rate

func _air_warnings(w: Array) -> void:
	var o2: float = _insp.o2; var co2: float = _insp.co2
	var bottled := _source == "tank"
	var to4 := _eta(co2, 4.0, _co2_trend)
	if co2 >= 6.0: _say(w, "co2", "CO2 deadly. Get to clean air", 2)
	elif co2 >= 4.0: _say(w, "co2", "CO2 critical. Unconscious in %s", 2, _eta(co2, 8.0, _co2_trend))
	elif co2 >= 2.0: _say(w, "co2", "CO2 high. Dangerous in %s" if to4 >= 0.0 else "CO2 high", 2 if to4 >= 0.0 and to4 < 120.0 else 1, to4)
	elif co2 >= 0.5: _say(w, "co2", "CO2 dangerous in %s" if to4 >= 0.0 and to4 <= 1800.0 else "Air is stale. CO2 rising" if _co2_trend > 1e-5 else "Air is stale", 1, to4)
	elif to4 >= 0.0 and to4 < 600.0: _say(w, "co2", "CO2 dangerous in %s", 1, to4)
	var to12 := _eta(o2, 12.0, _o2_trend)
	if o2 < 12.0: _say(w, "o2", "This mix cannot keep you conscious here" if bottled else "Oxygen too low to stay conscious", 2)
	elif o2 < 16.0: _say(w, "o2", "Mix too thin at this depth" if bottled else "Oxygen low. Blackout in %s", 2 if to12 >= 0.0 and to12 < 120.0 else 1, -1.0 if bottled else to12)
	elif not bottled and to12 >= 0.0 and to12 < 600.0: _say(w, "o2", "Oxygen falling. Blackout in %s", 1, to12)
	elif _medium and _medium.comp and _source == "room" and float(_insp.h2) / _p > 0.04 and o2 / _p > 0.05: _say(w, "h2", "Hydrogen in the room. No sparks", 2)

func _pressure_warnings(w: Array) -> void:
	if convulsing > 0.0: _say(w, "cns", "Convulsion", 2)
	elif _cns_rate > 0.0:
		var left := (1.0 - cns) / _cns_rate
		if left < 900.0 or cns > 0.3: _say(w, "cns", "Oxygen too rich. Convulsion in %s", 2 if left < 120.0 else 1, left)
	elif cns > 0.5: _say(w, "cns", "Lips twitching. Stay off rich gas", 1)
	var ceil_kpa := ceiling_kpa()
	var in_water := _medium != null and _medium.in_sea()
	var where := "%d m" % ceili(ceiling_depth() + 0.5) if in_water else Fmt.bar(ceil_kpa * 1.03)
	if supersaturation() > 1.0:
		if _suit and _suit.is_hard() and _suit.helmet: where = ""           # going deeper changes nothing in there
		_say(w, "bends", "Bubbles forming. Leave the hard suit, under pressure" if where == "" else ("Bubbles forming. Go down to %s" if in_water else "Bubbles forming. Recompress to %s") % where, 2 if bends > 0.25 or supersaturation() > 1.15 else 1)
	elif bends > 0.05: _say(w, "bends", "Bends. Stay under pressure", 2 if bends > 0.45 else 1)
	elif ceil_kpa > Defs.ATM and _p < ceil_kpa * 1.3 and _off_gassing():
		var t := wait_until_safe()
		_say(w, "ceiling", ("Stay below %s" if in_water else "Stay above %s") % where + (". Clear in %s" % Fmt.time(t) if t > 0.0 else ""), 1)
	if narcosis > 0.7: _say(w, "narcosis", "Badly narcosed. Go shallower or change gas", 2)
	elif narcosis > 0.28: _say(w, "narcosis", "Nitrogen narcosis", 1)
	if hpns > 0.25: _say(w, "hpns", "Helium tremor. Rest, or add a little nitrogen", 2 if hpns > 0.75 else 1)
	if lung > 0.3: _say(w, "lung", "Lungs sore. Oxygen above 50 kPa for too long", 2 if lung > 0.7 else 1)

## True once some tissue holds more gas than the sea outside: a real ascent, not just living deep.
func _off_gassing() -> bool:
	for i in TISSUES:
		if tissue_total(i) > _p: return true
	return false

func _condition_warnings(w: Array) -> void:
	var c := core_temp
	if c < 306.15: _say(w, "cold", "Hypothermia. Get warm", 2)
	elif c < 308.15: _say(w, "cold", "Shivering badly. Hypothermia in %s" if _core_rate < 0.0 else "Shivering badly", 2 if _core_rate < 0.0 else 1, (c - 306.15) / maxf(-_core_rate, 1e-6))
	elif c < 309.4 and _core_rate < 0.0: _say(w, "cold", "Losing heat. Hypothermia in %s", 1, (c - 306.15) / maxf(-_core_rate, 1e-6))
	elif c > 311.2: _say(w, "heat", "Overheating", 2 if c > 312.6 else 1)
	if water <= 0.0: _say(w, "water", "Dehydrated", 2)
	elif water < 20.0: _say(w, "water", "Thirsty", 1)
	if food <= 0.0: _say(w, "food", "Starving", 2)
	elif food < 20.0: _say(w, "food", "Hungry", 1)
	if fatigue > 0.8: _say(w, "fatigue", "Exhausted. Sleep", 1)
	if sickness > 0.0: _say(w, "sick", "That fish was a mistake", 1)

# ---- helpers, saving ---------------------------------------------------------------------------------------------------
static func _half(dt: float, half_time: float) -> float: return 1.0 - pow(2.0, -dt / half_time)

## Piecewise linear through x0,y0,x1,y1...; flat outside.
static func _curve(c: PackedFloat64Array, x: float) -> float:
	if x <= c[0]: return c[1]
	for i in range(2, c.size(), 2):
		if x <= c[i]: return lerpf(c[i - 1], c[i + 1], (x - c[i - 2]) / (c[i] - c[i - 2]))
	return c[c.size() - 1]

const SAVED: Array[String] = ["health", "food", "water", "core_temp", "o2_sat", "co2_load", "narcosis", "hpns", "cns", "lung", "bends", "fatigue", "sickness", "convulsing", "dead", "cause", "cause_id", "_hp_adapt", "_fresh", "_p"]
func to_data() -> Dictionary:
	var d := {"tissues": tissues.duplicate(true)}
	for k in SAVED: d[k] = get(k)
	return d
func from_data(d: Dictionary) -> void:
	for k in SAVED:
		if d.has(k): set(k, d[k])
	if d.has("tissues"): tissues.assign(d.tissues.duplicate(true))
	_seen_health = health; _trend_age = 0.0; _warn_in = 0.0; _refresh_effects(1.0)
