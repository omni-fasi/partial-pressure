extends RefCounted
## What windows do with item slots: move, split, sort, describe. All of it works on Inventory and Suit directly.
const Show := preload("res://ui/widgets/show.gd")
const CAT_ORDER := ["tool", "gear", "gas", "medical", "food", "part", "material", "raw"]
const CAT_NAMES := {"tool": "Tool", "gear": "Gear", "gas": "Breathing gas", "medical": "Medical", "food": "Food", "part": "Machine part", "material": "Material", "raw": "Raw material"}

const MODS := {"watts": "Power it draws", "rate": "Moves", "output": "Power it makes", "capacity": "Holds", "thrust": "Thrust", "speed": "Speed", "noise": "Noise"}

# ---- bottles ------------------------------------------------------------------------------------------------------------
static func is_bottle(s: Dictionary) -> bool: return s.has("id") and Registry.item(s.id).has("litres")
static func bottle_mix(s: Dictionary) -> GasMix:
	var m: Array = (s.get("meta", {}) as Dictionary).get("mix", [])
	return GasMix.from_data(m) if m.size() >= 6 else GasMix.new()
static func bottle_kpa(s: Dictionary) -> float: return bottle_mix(s).pressure(float(Registry.item(s.id).get("litres", 12.0)) / 1000.0) if is_bottle(s) else 0.0
static func bottle_top(s: Dictionary) -> float: return float(Registry.item(s.get("id", "")).get("max_kpa", 23000.0))
## 0..1 for the small meter on a slot, or -1 when it has none.
static func meter(s: Dictionary) -> float:
	if s.is_empty(): return -1.0
	if is_bottle(s): return clampf(bottle_kpa(s) / bottle_top(s), 0.0, 1.0)
	if s.id == "rebreather": return clampf(float((s.get("meta", {}) as Dictionary).get("lime", Suit.LIME_MOL)) / Suit.LIME_MOL, 0.0, 1.0)
	return -1.0

# ---- moving -------------------------------------------------------------------------------------------------------------
static func accepts(id: String, only: Array) -> bool: return only.is_empty() or only.has(id)
static func space_for(inv: Inventory, s: Dictionary) -> bool:
	if not s.has("meta"): return true
	for t in inv.slots:
		if t.is_empty(): return true
	return false
## Sends a whole slot (or n of it) to another inventory. Returns how many went.
static func send(from: Inventory, index: int, to: Inventory, n := 0) -> int:
	var s := from.slots[index]
	if s.is_empty(): return 0
	var k: int = s.count if n <= 0 else mini(n, s.count)
	var left := to.add(s.id, k, s.get("meta", {})); var went := k - left
	if went > 0:
		s.count -= went
		if s.count <= 0: from.slots[index] = {}
		from.changed.emit()
	return went
static func send_all(from: Inventory, to: Inventory, only_known := false) -> int:
	var known := {}; var went := 0
	if only_known:
		for s in to.slots:
			if not s.is_empty(): known[s.id] = true
	for i in from.slots.size():
		if not from.slots[i].is_empty() and (not only_known or known.has(from.slots[i].id)): went += send(from, i, to)
	return went
## Puts n of a slot onto one particular slot: an empty one, or one with the same thing in it.
static func split_to(from: Inventory, index: int, to: Inventory, to_index: int, n: int) -> bool:
	var s := from.slots[index]; var t := to.slots[to_index]
	if s.is_empty() or n <= 0 or (from == to and index == to_index): return false
	if n >= int(s.count): from.move(index, to, to_index); return true
	if t.is_empty(): to.slots[to_index] = {"id": s.id, "count": n}; s.count -= n
	elif t.id == s.id and not t.has("meta") and not s.has("meta"):
		n = mini(n, int(Registry.item(s.id).get("stack", 50)) - int(t.count)); t.count += n; s.count -= n
		if n <= 0: return false
	else: return false
	from.changed.emit()
	if to != from: to.changed.emit()
	return true
static func first_free(inv: Inventory, from := 0) -> int:
	for i in range(from, inv.slots.size()):
		if inv.slots[i].is_empty(): return i
	return -1
## Merges stacks and orders them by kind and name, leaving the first `keep` slots (the hotbar) alone.
static func sort(inv: Inventory, keep := 0) -> void:
	var rest: Array[Dictionary] = []
	for i in range(keep, inv.slots.size()):
		var s := inv.slots[i]
		if s.is_empty(): continue
		if not s.has("meta"):
			var stack: int = Registry.item(s.id).get("stack", 50)
			for r in rest:
				if r.id == s.id and not r.has("meta") and int(r.count) < stack: var k := mini(int(s.count), stack - int(r.count)); r.count += k; s.count -= k
			if int(s.count) <= 0: continue
		rest.append(s)
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := CAT_ORDER.find(Registry.item(a.id).get("cat", "raw")); var cb := CAT_ORDER.find(Registry.item(b.id).get("cat", "raw"))
		if ca != cb: return ca < cb
		if a.id != b.id: return Registry.item_name(a.id) < Registry.item_name(b.id)
		return int(a.count) > int(b.count))
	for i in range(keep, inv.slots.size()): inv.slots[i] = rest[i - keep] if i - keep < rest.size() else {}
	inv.changed.emit()

## Drag from one slot view to another; both may be pockets, a machine or the suit. `half` moves half a stack.
static func drop(a: Control, b: Control, half: bool) -> bool:
	if a == b or a.slot().is_empty(): return false
	var s: Dictionary = a.slot()
	if a.suit and b.suit:
		if not (Suit.accepts(b.gear, s.id) and (b.slot().is_empty() or Suit.accepts(a.gear, b.slot().id))): return false
		var other: Dictionary = b.slot(); b.suit.equip(b.gear, s); a.suit.equip(a.gear, other); return true
	if b.suit:
		if not Suit.accepts(b.gear, s.id): return false
		a.inv.slots[a.index] = b.suit.equip(b.gear, s); a.inv.changed.emit(); return true
	if not accepts(s.id, b.accept) or b.take_only: return false
	if a.suit:
		var t: Dictionary = b.slot()
		if not t.is_empty() and not Suit.accepts(a.gear, t.id): return false
		b.inv.slots[b.index] = s; a.suit.equip(a.gear, t); b.inv.changed.emit(); return true
	if a.take_only and not b.slot().is_empty() and (b.slot().id != s.id or s.has("meta")): return false        # nothing may be swapped into a tray
	if not b.slot().is_empty() and not accepts(b.slot().id, a.accept): return false
	if half and int(s.count) > 1: return split_to(a.inv, a.index, b.inv, b.index, int(s.count) / 2)
	a.inv.move(a.index, b.inv, b.index)
	return true

# ---- words --------------------------------------------------------------------------------------------------------------
## Facts about one slot: [[label, value, level]].
static func facts(s: Dictionary) -> Array:
	var out := []
	if s.is_empty(): return out
	var d := Registry.item(s.id)
	if is_bottle(s):
		var m := bottle_mix(s); var p := bottle_kpa(s)
		out.append(["Pressure", "%s of %d" % [Fmt.bar(p), int(bottle_top(s) / 100.0)], 0 if p > bottle_top(s) * 0.15 else 1]); out.append(["Holds", Suit.mix_name(m.to_data()), 0])
		if m.total() > 0.01 and Suit.mix_name(m.to_data()) != "Air": out.append(["Mix", Show.mix(m), 0])
		var good := breathing_range(m)
		if good.y > 0.0: out.append(["Breathe it", ("from %d to %d m" % [int(good.x), int(good.y)] if good.x > 0.0 else "down to %d m" % int(good.y)) + (", deeper on a rebreather" if m.fraction(Defs.Gas.HE) > 0.5 else ""), 1 if good.x > 0.0 else 0])
	if s.id == "rebreather": out.append(["Soda lime", "%d%% left" % int(meter(s) * 100.0), 0 if meter(s) > 0.15 else 1])
	if float(d.get("food", 0.0)) != 0.0: out.append(["Food", "%+d" % int(d.food), 0])
	if float(d.get("water", 0.0)) != 0.0: out.append(["Water", "%+d" % int(d.water), 0 if d.water > 0.0 else 1])
	if float(d.get("sick", 0.0)) > 0.0: out.append(["Risk", "May make you sick", 1])
	if d.has("heal"): out.append(["Heals", "%d" % int(d.heal), 0])
	if d.has("power"): out.append(["Cutting power", "%.1f" % float(d.power), 0])
	if d.has("part"):
		var into := []
		for id: String in Assembly.SPECS: if Assembly.slots(id).has(d.part): into.append(Registry.device(id).name.to_lower())
		out.append(["Goes into", ", ".join(PackedStringArray(into.slice(0, 3))) + (" and more" if into.size() > 3 else ""), 0])
		for m: String in d.mods: out.append([MODS.get(m, m.capitalize()), "%+d%%" % roundi((float(d.mods[m]) - 1.0) * 100.0), 0])
		if d.get("heavy", false): out.append(["Weight", "Too heavy to swim with", 1])
	if int(d.get("stack", 1)) > 1: out.append(["Stack", "%d of %d" % [int(s.count), int(d.stack)], 0])
	return out
## Depths where the oxygen of a mix neither starves nor poisons: x to y in metres, 16 to 140 kPa. y is 0 when there is no such depth.
static func breathing_range(m: GasMix) -> Vector2:
	var o2 := m.fraction(Defs.Gas.O2)
	if o2 <= 0.0: return Vector2.ZERO
	var per := Ocean.pressure(-1.0) - Ocean.pressure(0.0)
	return Vector2(ceilf(maxf(0.0, (16.0 / o2 - Defs.ATM) / per)), floorf(maxf(0.0, (140.0 / o2 - Defs.ATM) / per)))
## Verb for using it straight from a slot, "" if it cannot be used like that.
static func verb(s: Dictionary) -> String:
	if s.is_empty(): return ""
	var d := Registry.item(s.id); var cat: String = d.get("cat", "")
	if s.id == "soda_lime": return "Load the rebreather"
	if s.id == "o2_ampoule": return "Break it"
	if cat == "food": return "Drink" if float(d.get("food", 0.0)) <= 0.0 else "Eat"
	if cat == "medical": return "Use"
	for k: String in Suit.FITS:
		if Suit.FITS[k].has(s.id): return "Fit to the suit"
	return ""
static func tip(s: Dictionary) -> String:
	if s.is_empty(): return ""
	var t := Registry.item_name(s.id)
	for f: Array in facts(s):
		if f[0] != "Stack": t += "\n%s: %s" % [f[0], f[1]]
	return t
