extends Node
## The body and the breathing gear, played through as real dives.
var T
const SWIM := 0.5

func sea(depth: float) -> Medium:
	var m := Medium.new(); m.wet = true; m.pos = Vector3(0, -depth, 0)
	m.pressure = Ocean.pressure(-depth); m.temp = Ocean.temperature(-depth)
	return m
func room(kpa: float, fractions := [0.21, 0.79], temp := 293.0, cells := 4) -> Medium:
	var c := Compartment.new(); var l: Array[Vector3i] = []
	for i in cells: l.append(Vector3i(i, 0, 0))
	c.setup(l); c.temp = temp; c.mix = GasMix.at_pressure(fractions, kpa, c.volume, temp)
	var m := Medium.new(); m.wet = false; m.comp = c; m.pressure = c.pressure(); m.temp = temp
	return m
func bare() -> Suit:
	var s := Suit.new(); s.helmet = false; s.gear.tank = {}
	return s
func suit_with(fractions: Array, id := "bottle_small") -> Suit:
	var s := bare(); s.helmet = true; s.gear.tank = Suit.filled(id, fractions)
	return s
## Lives `seconds` in one place with this gear. Returns the time survived.
func live(b: Physiology, s: Suit, m: Medium, seconds: float, exertion := SWIM, dt := 0.25) -> float:
	var t := 0.0
	while t < seconds and not b.dead:
		var br := s.breath(m)
		b.step(dt, br, m, exertion, s.insulation()); s.consume(dt, b.breathing_lpm(), m)
		if br.source == "room" and m.comp:
			var x := b.metabolism(); var c := m.comp
			c.mix.remove(Defs.Gas.O2, x.o2 * dt); c.mix.add(Defs.Gas.CO2, x.co2 * dt); m.pressure = c.pressure()
		t += dt
	return t
func travel(b: Physiology, s: Suit, from: float, to: float, seconds: float) -> void:
	for i in int(seconds): live(b, s, sea(lerpf(from, to, (i + 0.5) / seconds)), 1.0)
func top_up(s: Suit, fractions: Array) -> void: s.gear.tank = Suit.filled("bottle_small", fractions)
func dry(b: Physiology, kpa: float, seconds: float, exertion := 0.1) -> float:
	var s := bare()
	return live(b, s, room(kpa, [0.21, 0.79], 295.0, 400), seconds, exertion)
func has(b: Physiology, id: String) -> bool: return b.warnings().any(func(w: Dictionary) -> bool: return w.id == id)
func text(b: Physiology, id: String) -> String:
	for w: Dictionary in b.warnings():
		if w.id == id: return w.text
	return ""

func run() -> void:
	Game.creative = false; Game.difficulty = "standard"
	bends(); narcosis(); oxygen(); sealed_room(); bottles(); rebreather(); hard_suit(); cold(); breath_hold(); needs(); helium(); misc()

func bends() -> void:
	print("- decompression")
	var b := Physiology.new(); var s := suit_with([0.21, 0.79], "bottle_twin")
	dry(b, Defs.ATM, 5.0); live(b, s, sea(24), 720.0)
	T.check(b.safe_at(Defs.ATM), "12 minutes at 24 m is free (ratio %.2f)" % b.supersaturation(Defs.ATM))
	top_up(s, [0.21, 0.79]); live(b, s, sea(24), 480.0)
	T.check(not b.safe_at(Defs.ATM), "20 minutes at 24 m is not (ratio %.2f)" % b.supersaturation(Defs.ATM))
	T.check(b.ceiling_kpa() > Defs.ATM and b.ceiling_depth() < 12.0, "ceiling between surface and 12 m: %.1f" % b.ceiling_depth())
	dry(b, Defs.ATM, 30.0); T.check(has(b, "bends"), "stepping into 1 atm warns: " + text(b, "bends"))
	var worst := 0.0
	for i in 60: dry(b, Defs.ATM, 10.0); worst = maxf(worst, b.bends)
	print("  after 20 min at 24 m: worst bends %.2f, health %.0f" % [worst, b.health])
	T.check(worst > 0.1 and worst < 0.45 and not b.dead, "mild bends: painful, not deadly (%.2f)" % worst)
	# saturated at 3.4 bar, then one atmosphere
	b = Physiology.new(); dry(b, Ocean.pressure(-24), 5.0); T.near(b.tissue_total(2), 0.79 * (Ocean.pressure(-24) - 6.3), 3.0, "first room breathed is where you live")
	T.check(not has(b, "ceiling") and not has(b, "bends"), "living at pressure does not nag")
	var t := dry(b, Defs.ATM, 900.0); print("  saturated at 24 m, straight to 1 atm: dead after %.0f s, %s" % [t, b.cause])
	T.check(b.dead and b.cause_id == "bends" and t > 120.0 and t < 420.0, "leaving saturation kills, with minutes to react (%.0f s)" % t)
	b = Physiology.new(); dry(b, Ocean.pressure(-24), 5.0); dry(b, Defs.ATM, 60.0); var sick := b.bends
	dry(b, Ocean.pressure(-24), 300.0); T.check(sick > 0.3 and b.bends < 0.02 and not b.dead, "recompression cures it (%.2f to %.2f)" % [sick, b.bends])
	# proper decompression: ride the ceiling
	b = Physiology.new(); dry(b, Ocean.pressure(-24), 5.0); t = 0.0
	var kpa := Ocean.pressure(-24); var peak := 0.0
	while kpa > Defs.ATM + 0.5 and t < 7200.0:
		kpa = maxf(Defs.ATM, maxf(b.ceiling_kpa() * 1.03, kpa - 5.0)); dry(b, kpa, 10.0); t += 10.0; peak = maxf(peak, b.bends)
	print("  decompressing from 24 m saturation on air takes %.0f min" % (t / 60.0)); T.check(peak < 0.01 and t > 480.0 and t < 3000.0, "slow way out is clean, %.0f s" % t)
	# bounces: from a one-atmosphere base working back up the slope, and from an ambient habitat flat at the bottom
	b = Physiology.new(); s = suit_with([0.21, 0.79], "bottle_twin"); dry(b, Defs.ATM, 5.0)
	travel(b, s, 0, 40, 60.0); live(b, s, sea(40), 240.0); travel(b, s, 40, 2, 600.0); dry(b, Defs.ATM, 300.0)
	T.check(b.bends < 0.02 and b.health > 99.0, "15 minute bounce to 40 m is safe (bends %.2f)" % b.bends)
	b = Physiology.new(); s = suit_with([0.21, 0.79], "bottle_twin"); dry(b, Ocean.pressure(-24), 5.0)
	live(b, s, sea(40), 900.0); dry(b, Ocean.pressure(-24), 300.0); T.check(b.bends < 0.02 and b.health > 99.0, "and from a 24 m habitat (bends %.2f)" % b.bends)
	b = Physiology.new(); dry(b, Ocean.pressure(-24), 5.0); s = suit_with([0.6, 0.4], "bottle_twin")
	live(b, s, sea(12), 5.0, 0.0); var w := b.wait_until_safe(); T.check(w > 60.0 and w < 1800.0, "nitrox 60 at 12 m clears it in %.0f s" % w)
	top_up(s, [0.6, 0.4]); s.gear.tank2 = Suit.filled("bottle_twin", [0.6, 0.4])
	while w > 5.0:
		live(b, s, sea(12), 5.0, 0.0); w -= 5.0; top_up(s, [0.6, 0.4])
	T.near(b.supersaturation(Defs.ATM), 1.0, 0.02, "the wait is honest")
	b = Physiology.new(); dry(b, Ocean.pressure(-24), 5.0); live(b, s, sea(11), 5.0); T.check(text(b, "ceiling").begins_with("Stay below"), "ceiling is announced: " + text(b, "ceiling"))
	var hs := suit_with([0.21, 0.79]); hs.gear.body = {"id": "suit_hard", "count": 1}; live(b, hs, sea(24), 2.0); T.check(text(b, "bends").contains("hard suit"), "a hard suit is a way up too: " + text(b, "bends"))

func narcosis() -> void:
	print("- narcosis")
	var b := Physiology.new(); live(b, suit_with([0.21, 0.79]), sea(60), 90.0); print("  air at 60 m %.2f" % b.narcosis)
	T.check(b.narcosis > 0.6 and b.effects().narcosis > 0.6 and has(b, "narcosis") and b.speed_factor() < 0.95, "air at 60 m is drunk")
	b = Physiology.new(); live(b, suit_with([0.18, 0.37, 0, 0.45]), sea(60), 90.0); T.check(b.narcosis < 0.25, "trimix 18/45 fixes it (%.2f)" % b.narcosis)
	b = Physiology.new(); live(b, suit_with([0.21, 0.79]), sea(24), 90.0); T.check(b.narcosis > 0.08 and b.narcosis < 0.28, "24 m is only a hint (%.2f)" % b.narcosis)

func oxygen() -> void:
	print("- oxygen")
	var b := Physiology.new(); var s := suit_with([1.0]); live(b, s, sea(24), 10.0); T.check(text(b, "cns").contains("Convulsion in 0:"), "warns first: " + text(b, "cns"))
	var t := 10.0
	while b.convulsing <= 0.0 and t < 300.0: live(b, s, sea(24), 1.0); t += 1.0
	print("  pure O2 at 24 m convulses after %.0f s" % t); T.check(t > 15.0 and t < 60.0, "pure O2 at 24 m convulses")
	live(b, s, sea(24), 3.0); T.check(b.effects().blackout > 0.8 and b.speed_factor() < 0.1 and not b.conscious(), "near blackout")
	t = 0.0; while not b.dead and t < 900.0: live(b, s, sea(24), 1.0); t += 1.0
	T.check(t > 60.0, "and leaves time to change gas (%.0f s)" % t)
	b = Physiology.new(); live(b, suit_with([0.21, 0.79]), sea(24), 600.0); T.check(b.cns == 0.0 and b.lung < 0.05, "air at 24 m is fine for the brain")
	b = Physiology.new(); s = suit_with([1.0], "bottle_twin"); live(b, s, sea(4), 900.0, 0.0); T.check(b.convulsing <= 0.0 and b.cns < 0.6, "O2 stop at 4 m works (%.2f)" % b.cns)
	b = Physiology.new(); s = bare()
	var m := room(200.0, [0.5, 0.5], 293.0, 4000); for i in 12: b.food = 90.0; b.water = 90.0; live(b, s, m, 600.0, 0.1, 0.5)
	print("  2 h at 100 kPa O2: lung %.2f" % b.lung); T.check(b.lung > 0.3 and b.lung < 0.9 and not b.dead, "lungs burn slowly")
	# hypoxia
	b = Physiology.new(); live(b, s, room(80.0, [0.21, 0.79], 293.0, 4000), 60.0, 0.1); T.check(b.o2_sat > 0.9, "0.8 bar air is fine")
	b = Physiology.new(); live(b, s, room(101.0, [0.12, 0.88], 293.0, 4000), 120.0, 0.1); T.check(not b.dead and b.effects().hypoxia > 0.4, "12 kPa greys you out, alive")
	b = Physiology.new(); t = live(b, s, room(101.0, [0.06, 0.94], 293.0, 4000), 600.0, 0.1); T.check(b.dead and b.cause_id == "hypoxia" and t > 40.0, "6 kPa kills in %.0f s" % t)

func sealed_room() -> void:
	print("- sealed 4-cell room")
	var b := Physiology.new(); var s := bare(); var m := room(Defs.ATM)
	var marks := {}; var t := 0.0; var told := ""; var predicted := -1.0
	while not b.dead and t < 40000.0:
		b.food = 80.0; b.water = 80.0; b.fatigue = 0.0                      # this one is about the air
		t += live(b, s, m, 10.0, 0.4, 0.5)
		var co2 := m.partial(Defs.Gas.CO2)
		for k: float in [0.5, 1.0, 2.0, 4.0]:
			if co2 >= k and not marks.has(k): marks[k] = t
		if predicted < 0.0 and co2 > 2.5:
			for w: Dictionary in b.warnings():
				if w.id == "co2" and w.eta > 0.0: predicted = t + w.eta; told = w.text
	print("  minutes to 0.5/1/2/4 kPa: %s, dead at %.0f by %s with %.1f kPa O2, %.1f CO2" % [marks.values().map(func(x: float) -> int: return int(x / 60.0)), t / 60.0, b.cause, m.partial(0), m.partial(2)])
	T.check(b.dead and b.cause_id == "co2" and m.partial(Defs.Gas.O2) > 12.0, "CO2 kills before O2 runs out")
	# walking through a door is not a trend
	var c := Physiology.new(); live(c, s, room(Defs.ATM, [0.21, 0.79], 293.0, 400), 20.0); live(c, s, room(Defs.ATM, [0.19, 0.79, 0.02], 293.0, 400), 6.0); T.check(text(c, "co2") == "CO2 high", "no false alarm from a doorway: " + text(c, "co2"))
	T.check(marks[1.0] > 600.0 and marks[1.0] < 2400.0, "headache within 10 to 40 minutes")
	print("  told: ", told); T.near(predicted, marks[4.0], 60.0, "CO2 countdown is honest")

func bottles() -> void:
	print("- open circuit")
	for e: Array in [[24.0, 12.0, 18.0], [200.0, 1.0, 4.0]]:
		var s := suit_with([0.21, 0.79] if e[0] < 100.0 else [0.1, 0.3, 0, 0.6]); var m := sea(e[0]); var b := Physiology.new()
		live(b, s, m, 20.0); var guess := s.gas_minutes(m) + 20.0 / 60.0; var t := 20.0
		while s.breath(m).source == "tank" and t < 4000.0: live(b, s, m, 1.0); b.health = 100.0; t += 1.0
		print("  12 L at %d m: %.1f min swimming" % [e[0], t / 60.0]); T.check(t / 60.0 > e[1] and t / 60.0 < e[2], "bottle life at %d m" % e[0]); T.near(guess, t / 60.0, 1.0, "gas_minutes is honest")
		T.near(s.bottle_kpa("tank"), m.pressure, 30.0, "regulator stops at ambient")
	var s := suit_with([0.21, 0.79]); var m := sea(24); s.gear.tank2 = Suit.filled("bottle_small", [0.32, 0.68])
	T.check(s.bottle_name("tank") == "Air" and s.bottle_name("tank2") == "Nitrox 32", "mix names"); T.near(s.bottle_fraction("tank"), 1.0, 0.001, "full")
	T.check(s.switch_tank() and s.active_tank == "tank2" and absf(s.breath(m).o2 - 0.32 * m.pressure) < 0.5, "switching changes the breath")
	s.gear.tank2 = Suit.filled("bottle_small", [0.32, 0.68], 100.0); var b := Physiology.new(); b.step(0.1, s.breath(m), m, 0.5, 0.4)
	T.check(s.breath(m).source == "none" and has(b, "gas") and text(b, "gas").contains("Switch"), "empty bottle says what to do: " + text(b, "gas"))
	var inv := Inventory.new(4); inv.add("o2_ampoule", 1); T.check(s.use_ampoule(inv) and inv.count("o2_ampoule") == 0 and s.breath(m).via == "ampoule", "ampoule bails out")
	b = Physiology.new(); var t := 0.0
	while s.ampoule > 0.0 and t < 1000.0: live(b, s, m, 1.0); t += 1.0
	print("  ampoule lasts %.0f s swimming" % t); T.check(t > 70.0 and t < 240.0 and b.o2_sat > 0.95 and b.cns < 0.1, "ampoule buys a couple of minutes")
	# exhaust and slot references
	var r := room(Defs.ATM); s = suit_with([0.21, 0.79]); var before := r.comp.mix.total(); var slot: Dictionary = s.gear.tank; var full: float = slot.meta.mix[1]
	live(Physiology.new(), s, r, 60.0, 0.1); T.check(r.comp.mix.total() > before + 1.0 and r.comp.mix.n[2] > 0.1, "bottle gas ends up in the room, CO2 too"); T.check(slot.meta.mix[1] < full, "bottle slot changes in place")
	s.gear.tank = {}; T.check(s.breath(r).source == "room", "helmet without gas opens to a dry room")
	var fresh := Suit.new(); T.check(not fresh.helmet and fresh.breath(r).source == "room" and Suit.new().breath(m).source == "tank", "a new suit is loaded, open indoors, closed in the sea")
	T.check(Suit.starter_loadout().tank.id == "bottle_small" and s.slot_for("bottle_twin") == "tank" and s.slot_for("fins") == "feet" and s.slot_for("ration") == "", "slots")
	T.check(not s.equip("body", {"id": "fins", "count": 1}).is_empty() and s.equip("feet", {"id": "fins", "count": 1}).is_empty() and s.speed_factor() > 1.1, "equip refuses what does not fit")

func rebreather() -> void:
	print("- rebreather")
	var s := suit_with([0.1, 0.3, 0, 0.6]); s.gear.tank2 = Suit.filled("bottle_small", [1.0]); s.gear.breather = {"id": "rebreather", "count": 1}
	var b := Physiology.new(); var m := sea(200); b.saturate(m.pressure, 0.3, 0.6); live(b, s, m, 60.0); var br := s.breath(m)
	T.near(br.o2, 70.0, 0.5, "loop holds its oxygen at 200 m"); T.near(br.o2 + br.n2 + br.he + br.co2, m.pressure, 5.0, "partials add up"); T.check(br.via == "loop" and br.he > br.n2 and b.o2_sat > 0.99, "diluent fills the rest")
	print("  loop at 200 m: %.0f min, at 24 m: %.0f min, open circuit %.1f min" % [s.gas_minutes(m), s.minutes_at(Ocean.pressure(-24)), s.minutes_at(m.pressure) * 0.0 + suit_with([0.1, 0.3, 0, 0.6]).minutes_at(m.pressure, 54.0)])
	T.check(s.gas_minutes(m) > 30.0 and s.gas_minutes(m) < 90.0, "depth stops costing gas"); T.check(s.minutes_at(Ocean.pressure(-24)) < s.gas_minutes(m) * 1.4, "and it is about the same shallow")
	var used := Suit.LIME_MOL - s.lime(); T.check(used > 1.0 and used < 3.0, "lime is used: %.1f mol a minute" % used)
	s.gear.breather.meta.lime = 0.0; b.food = 90.0; var t := live(b, s, m, 600.0); print("  without lime: %.0f s" % t); T.check(b.dead and b.cause_id == "co2" and t > 90.0, "spent lime kills by CO2, with warning (%s)" % text(b, "lime"))
	var inv := Inventory.new(4); inv.add("soda_lime", 2); T.check(s.fit_cartridge(inv) and inv.count("soda_lime") == 1 and s.lime() == Suit.LIME_MOL and not s.fit_cartridge(inv), "new cartridge")
	# one bottle of air: never worse than open circuit
	s = suit_with([0.21, 0.79]); var open := s.minutes_at(Ocean.pressure(-40), 54.0); s.gear.breather = {"id": "rebreather", "count": 1}
	T.check(s.minutes_at(Ocean.pressure(-40), 54.0) >= open - 0.01 and s.breath(sea(40)).via == "semi", "single bottle still works")

func hard_suit() -> void:
	print("- hard suit")
	var s := suit_with([0.21, 0.79]); s.gear.body = {"id": "suit_hard", "count": 1}; var m := sea(500); var b := Physiology.new()
	dry(b, Defs.ATM, 5.0); live(b, s, m, 600.0)
	T.check(b.health > 99.0 and b.narcosis < 0.01 and b.safe_at(Defs.ATM) and b.core_temp > 309.0, "500 m for ten minutes on air, one atmosphere inside"); T.check(s.gas_minutes(m) > 20.0, "gas lasts: %.0f min left" % s.gas_minutes(m))
	b.step(0.3, s.breath(sea(570)), sea(570), 0.5, s.insulation()); T.check(has(b, "crush") and b.health > 99.0, "warns near 600: " + text(b, "crush"))
	var t := live(b, s, sea(630), 600.0); T.check(b.dead and b.cause_id == "crush" and t > 8.0, "past 600 m it folds (%.0f s)" % t)

func cold() -> void:
	print("- cold")
	var b := Physiology.new(); b.food = 100.0; b.water = 100.0
	var idle := func(depth: float, id: String, he: float, minutes: float) -> Physiology:
		var s := bare(); var m := sea(depth); var p := Physiology.new()
		if id != "": s.gear.body = {"id": id, "count": 1}
		var gas := {"source": "tank", "o2": 50.0, "n2": m.pressure * (1.0 - he) - 50.0, "he": m.pressure * he, "co2": 0.0, "h2": 0.0, "pressure": m.pressure}
		var t := 0.0
		while t < minutes * 60.0: p.health = 100.0; p.convulsing = 0.0; p.step(0.5, gas, m, SWIM, s.insulation()); t += 0.5
		return p
	var a: Physiology = idle.call(24.0, "", 0.0, 15.0); T.check(a.core_temp > 309.5, "base suit is fine at 24 m (%.1f C)" % (a.core_temp - 273.15))
	a = idle.call(200.0, "", 0.0, 10.0); print("  base suit, 200 m, 10 min: %.1f C, %s" % [a.core_temp - 273.15, text(a, "cold")]); T.check(a.core_temp < 308.6 and a.effects().cold > 0.1 and has(a, "cold"), "base suit is not at 200 m")
	var he: Physiology = idle.call(200.0, "", 0.6, 10.0); T.check(he.core_temp < a.core_temp - 0.8, "helium is colder")
	a = idle.call(400.0, "suit_thermal", 0.85, 30.0); T.check(a.core_temp > 309.5, "heated suit holds at 400 m on trimix (%.1f C)" % (a.core_temp - 273.15))
	a = idle.call(200.0, "", 0.6, 60.0); T.check(a.core_temp < 305.0 and a.speed_factor() < 0.7, "an hour is fatal territory")
	b.core_temp = 307.0; dry(b, Defs.ATM, 480.0); T.check(b.core_temp > 309.5, "a warm room fixes it in minutes (%.1f C)" % (b.core_temp - 273.15))

func breath_hold() -> void:
	print("- breath hold")
	var b := Physiology.new(); var s := bare(); var m := sea(5); var t := 0.0; var grey := -1.0
	while not b.dead and t < 300.0:
		live(b, s, m, 0.5); t += 0.5
		if grey < 0.0 and b.effects().hypoxia > 0.4: grey = t
	print("  grey at %.0f s, dead at %.0f s" % [grey, t]); T.check(grey > 20.0 and t - grey > 25.0 and t < 110.0 and b.cause_id == "hypoxia", "fair window between grey and dead")
	b = Physiology.new(); live(b, s, m, 45.0); T.check(not b.dead and b.effects().blackout > 0.2, "45 s is nearly too long"); dry(b, Defs.ATM, 15.0); T.check(b.o2_sat > 0.95 and b.effects().blackout < 0.1, "a few breaths bring you back")

func needs() -> void:
	print("- needs")
	var b := Physiology.new(); b.food = 100.0; b.water = 100.0; dry(b, Defs.ATM, Defs.DAY_LENGTH, 0.3); print("  after a day: food %.0f water %.0f fatigue %.2f" % [b.food, b.water, b.fatigue])
	T.check(b.food > 40.0 and b.food < 75.0 and b.water > 25.0 and b.water < 65.0 and b.fatigue > 0.2 and b.fatigue < 0.6, "a day costs a couple of meals")
	b.eat(Registry.item("cooked_fish")); T.check(b.food > 78.0, "fish feeds"); b.health = 50.0; b.water = 90.0; dry(b, Defs.ATM, 300.0); T.check(b.health > 75.0, "heals when well (%.0f)" % b.health)
	b.asleep = true; dry(b, Defs.ATM, 300.0); T.check(b.fatigue < 0.05, "sleep rests"); b.asleep = false
	b.water = 0.0; b.health = 100.0; dry(b, Defs.ATM, 60.0); T.check(b.health < 95.0 and b.health > 70.0 and has(b, "water"), "thirst is slow")
	Game.difficulty = "relaxed"; var r := Physiology.lpm_for(0.5); Game.difficulty = "hard"; T.check(Physiology.lpm_for(0.5) > r * 2.0, "difficulty scales"); Game.difficulty = "standard"

func helium() -> void:
	print("- helium tremor")
	var m := sea(400); var gas := {"source": "tank", "o2": 50.0, "n2": 0.0, "he": m.pressure - 50.0, "co2": 0.0, "h2": 0.0, "pressure": m.pressure}
	var a := Physiology.new(); a.saturate(m.pressure, 0.0, 0.95)
	for i in 120: a.step(0.5, gas, m, 0.0, 0.9)
	var plain := a.hpns; gas.n2 = m.pressure * 0.06; gas.he -= gas.n2
	for i in 200: a.step(0.5, gas, m, 0.0, 0.9)
	print("  heliox %.2f, with 6%% nitrogen %.2f" % [plain, a.hpns]); T.check(plain > 0.25 and a.hpns < plain * 0.5 and a.narcosis < 0.35, "a little nitrogen steadies the hands")
	var fast := Physiology.new(); for i in 60: fast.step(0.5, gas.merged({"n2": 0.0, "he": m.pressure - 50.0}, true), m, 0.0, 0.9)
	T.check(fast.hpns > plain, "dropping fast is worse (%.2f)" % fast.hpns)

func misc() -> void:
	print("- saving, creative, cost")
	var b := Physiology.new(); var s := suit_with([0.21, 0.79]); live(b, s, sea(40), 300.0); b.damage(12.0, "bite")
	var c := Physiology.new(); c.from_data(bytes_to_var(var_to_bytes(b.to_data()))); var s2 := Suit.new(); s2.from_data(bytes_to_var(var_to_bytes(s.to_data())))
	T.near(c.supersaturation(), b.supersaturation(), 1e-6, "tissues survive a save"); T.near(c.health, b.health, 1e-6, "health too"); T.near(s2.bottle_kpa("tank"), s.bottle_kpa("tank"), 0.001, "and the bottle")
	b.damage(500.0, "something with teeth"); T.check(b.dead and b.cause == "something with teeth", "death has a name"); b.reset(); T.check(not b.dead and b.health == 100.0, "respawn")
	b.health -= 20.0; b.step(0.1, s.breath(sea(24)), sea(24), 0.0, 0.4); T.check(b.effects().pain > 0.1, "an injury from outside hurts"); b.health = 0.0; b.step(0.1, s.breath(sea(24)), sea(24)); b.health = 12.0; b.step(0.1, s.breath(sea(24)), sea(24)); T.check(not b.dead, "raised health revives")
	for d: float in [24.0, 300.0]:
		var e := bare(); e.emergency_fill(sea(d)); var br := e.breath(sea(d)); b = Physiology.new(); live(b, e, sea(d), 40.0); T.check(br.source == "tank" and b.health > 99.0 and b.narcosis < 0.3, "emergency gas is safe at %d m (%s)" % [d, e.bottle_name("tank")])
	var g := Suit.new(); g.gear.tank = Suit.filled("bottle_small", [0.21, 0.79]); var n0: float = g.bottle_kpa("tank"); b = Physiology.new(); b.step(1.0, g.breath(sea(24)), sea(24), 0.5); g.consume(1.0, 1.0, sea(24)); T.near((n0 - g.bottle_kpa("tank")) * 0.012, Ocean.pressure(-24) * Physiology.lpm_for(0.5) / 60000.0, 0.02, "a body breathes what it needs")
	Game.creative = true; live(b, s, sea(900), 60.0); T.check(b.health == 100.0 and b.warnings().is_empty(), "creative needs nothing"); Game.creative = false
	b = Physiology.new(); s = suit_with([0.21, 0.79]); var m := sea(24); var us := Time.get_ticks_usec(); live(b, s, m, 40.0, 0.5, 1.0 / 60.0)
	var each := (Time.get_ticks_usec() - us) / 2400.0; print("  %.0f us per tick" % each); T.check(each < 200.0, "cheap enough")
